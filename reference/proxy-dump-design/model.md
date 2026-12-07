# 一時ダンプの目的・データモデル・状態遷移

proxy (gateway・ロードバランサ・中継) を通過する通信を、upstream の挙動調査やクライアント側記録との突き合わせのために**一定期間だけ**ファイル保存する機能の設計パターン。常設の観測 (metrics / events / OTel) とは別物として扱い、検索や集計などの常設機能は持たせない。

## 核となる 3 要件

- **一時的**: `start` で開始し必ず時限で終了する。設定ファイルに書いて常設にしない (消し忘れが常設化するのを防ぐ)
- **外部から on / off**: `start` / `stop` API (HTTP に書き込み系を置かない構成では CLI + 制御ソケット) で制御し、タイマーは proxy プロセス内に持つ。「ダンプ中」をディスクに永続化して再起動を跨がない
- **自動片付け**: 保存ディレクトリは一定時間 (`dump_cleanup_ttl`) 経過後に自動削除される ([capacity](capacity.md))

## 実装原則: 中継本体を阻害しない

ダンプは proxy 本来機能への任意アドオンであり、中継に影響を与えないことを最優先する。

- **透過性**: ダンプ有効時も中継の振る舞い (ヘッダ・本文・順序・タイミング・エラー応答) を変えない。本文は複製して観測し、本体ストリームのバイト列を改変しない
- **同期ブロッキング禁止**: 書き込みはバッファ経由で別タスクへ逃がし、中継経路上で disk I/O やロック待ちを発生させない。待機する場合も上限を設け、溢れたらダンプ側を停止する (`lagged` / `error`)。active なダンプがない間は atomic load 1 回で即座にスキップし本文コピーも行わない ([capacity](capacity.md))
- **障害分離**: ディレクトリ作成失敗・ディスク書き込み失敗・変換エラーなどダンプ側の失敗は該当ダンプを `reason: "error"` で停止してログ記録するのみとし、中継は継続する。ダンプ処理から本体へ `?` でエラーを伝播させない

```mermaid
flowchart LR
    C["Client"] -->|"生 request"| P["Proxy 中継本体"]
    P -.->|"非同期複製 (書換前)"| W["Dump Writer (別タスク / 上限付きバッファ)"]
    P -->|"attempt 1..N"| U["Upstream"]
    U -->|"生 response"| P
    P -.->|"非同期複製 (全試行)"| W
    P -->|"採用応答 (adopted)"| C
    W -->|"上限・期限検査"| FS["dump/<dump_id>/ (index.jsonl + meta/body)"]
```

## 系列 (dump) と `dump_id`

1 回の `start` が 1 dump に対応する。UUIDv7 の `dump_id` を発行し、停止条件に達するか `stop` が呼ばれるまで一致した request / response を `dump/{dump_id}/` へ保存する ([files](files.md))。UUIDv7 により `ls` が開始時刻順になり同時開始でも衝突しない。

各 dump は互いに独立しており、同じ条件で期間が重複する複数 dump を同時に走らせてよい。重複期間中の 1 request は該当するすべての active dump へ書かれ、それぞれに計数される。延長は新規 `start`、短縮は `stop` で賄い、置き換えや 1 件制限は設けない。

## 保存対象

| 対象 | 保存する形 |
|---|---|
| request | proxy がクライアントから受信した形 (書き換え前) |
| response | upstream から受信した形 (書き換え前)。圧縮は既定で未展開のまま ([files](files.md) の `store`) |

proxy が upstream へ送った書き換え後 request は保存しない。クライアント側記録との突き合わせ対象は受信時の生データであり、書き換え結果は response から確認できるためである (本文を 2 系統残すと容量も計数も倍増する)。proxy が加えた変更を残したい場合は、メタ JSON の `rewrites` (任意) に差分として記録する ([files](files.md))。

## 試行 (attempts)

upstream を切り替えてリトライする proxy / LB では、1 request に対して複数の upstream 応答が発生し得る。すべての試行を保存する。

- 試行番号は 1 始まりで **proxy の送信ループが採番**する。経路名から推定しない (同一経路名が設定に重複し得るため)
- 試行ごとに response のメタ JSON と body を保存する ([files](files.md))。前の試行を削除せず使用量からも差し引かない (proxy は先行応答を保持したまま次を試行し、後続応答を捨てて先行応答を返す場合がある)
- クライアントへ返した試行番号を `adopted` で示す。proxy 自身が生成したエラー応答等を返した場合は `adopted: null`、upstream 応答が 0 件なら試行ファイルも 0 件とする

## 一致条件

`start` 時にダンプ対象 request の一致条件を指定する。

- **最低 1 軸の指定を必須**とする (無条件ダンプを禁止)
- プロダクトに面 (tenant / namespace) がある場合は**面の指定を必須**とし、面をまたぐダンプを禁止する (別面のデータが混入する事故を防ぐ)。複数面を採りたい場合は面ごとに `start` する
- どの dump へ書くかは request 受信時点で決定する。処理途中から開始した dump にはその request を含めない

## 状態と停止理由

```mermaid
stateDiagram-v2
    [*] --> active : start (UUIDv7 発行)
    active --> stopped : timeout / max_bytes / total_limit / fs_min_free / stop / disconnected / lagged / error
    stopped --> [*] : dump_cleanup_ttl 経過 / prune (persist:false は停止時即削除)
```

| 状態 | 説明 |
|---|---|
| `active` | 書き込み待ちまたは書き込み中。一致する request が未着でも `active` |
| `stopped` | 終端状態。一度 `stopped` になった dump は空き容量が回復しても再開しない |

| `reason` | 停止条件 |
|---|---|
| `timeout` | `timeout` に到達 |
| `max_bytes` | 該当 dump の `max_bytes` に到達 |
| `total_limit` | active 全体の実使用量が `dump_max_total_bytes` に到達 |
| `fs_min_free` | 書き込みにより fs 空き容量が `dump_fs_min_free` を下回る |
| `stop` | `stop` API 呼び出し (`prune` による active dump 停止も含む) |
| `disconnected` | follow モードの接続が切断された |
| `lagged` | follow モードの購読者が遅く送信バッファが溢れた |
| `error` | ダンプ側の失敗 (書き込みエラー等)。中継本体は継続 |

停止後は進行中のストリーム応答も含めて一切書き込まない。判定タイミングと途中打ち切り (`truncated`) は [capacity](capacity.md)、follow モードは [api](api.md) を参照。

## 適用例

`kawaz/llm-gateway` の DR-0038 が最初の適用先である。1 request 本文が 500 KB 前後 (稼働時実測で中央値 554 KB、最大 2.6 MB、応答中央値 18 KB) あるため、`max_bytes` 既定値を 200 MiB 程度に置いている。follow モードの背圧制御 (`lagged` 切断) は、先行実装の購読 API で「読み取りを止めた購読者が最大バックログ件数分の本文をプロセスメモリに滞留させたまま切断されない」実測を根拠としている。

## 未決

- 一致条件の文法 (軸の種類、複数軸の組み合わせ方)
