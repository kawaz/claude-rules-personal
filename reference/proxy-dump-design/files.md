# 保存ファイル構成と `index.jsonl`

```
dump/{dump_id}/
  index.jsonl
  {ts}-{seq}.request.json
  {ts}-{seq}.request.body
  {ts}-{seq}.{attempt}.response.json
  {ts}-{seq}.{attempt}.response.body
```

1 リクエストごとに独立したファイル組として保存する。単一の JSONL へ本文まで追記すると JSON 文字列エスケープが必要になり特定 1 件だけを開けなくなる。1 dump あたり数百〜千ファイルになり得る点は、`index.jsonl` を索引としてファイル名を辿ることで吸収する。

## メタ JSON と body の分離

- `*.request.json` / `*.response.json` には status・headers 等のメタデータを記録し、書き込み後は変更しない
- body はストリーム型か否かに関わらず常に `*.body` に生バイトで別保存する。ストリーム型かは JSON 側フラグで表す
- **ファイル名は JSON 側から参照する** (`body_file` 等)。拡張子で内容種別を表現せず (MIME ごとの拡張子表を持つと仕様が肥大化する)、種別判定は JSON 側の `content-type` を使う
- response のメタ JSON と body は試行ごとに 1 組 (`{attempt}` は 1 始まり、[model](model.md))
- 認証系ヘッダはメタ JSON にも含めない ([capacity](capacity.md))

## `seq` (request ID)

`{ts}-{seq}` の `seq` には **proxy の request 通し番号をそのまま使用**し、`*.request.json` と `index.jsonl` にも記録する。proxy の events / stats / log と同一番号で突き合わせられる (タイムスタンプ照合は並行 request で取り違える恐れがあるため使わない)。同一 `ts` の複数 request も `seq` で一意に分かれる。

## 圧縮データの保存方式 (`store`)

`start` の `store: "raw" | "decoded"` (既定 `raw`) で指定し、メタ JSON に通信上の `content-encoding` と `body_stored` を記録する。

- `raw`: `Content-Encoding` を展開せず圧縮バイト列のまま保存する。`max_bytes` や全体上限の計数が通信サイズと一致し、decompression bomb のリスクもない。展開は閲覧 UI や CLI など読み手の責務とし、読み手側で展開後サイズ上限を設ける
- `decoded`: 展開して保存する。計数は展開後のディスク書き込みバイト数とし、展開後の write 位置で上限判定する ([capacity](capacity.md))

## 書き換え差分の記録 (`rewrites`、任意)

本体は受信時の生の形のまま残しつつ、proxy が加えた変更を `*.request.json` / `*.response.json` の `rewrites` に記録できる。

- ヘッダ: `{op: "set" | "add" | "remove", name, value?}` の配列で構造化する
- body: アプリ固有の自由な JSON (形式は規定しない。例: `{"cache_control_ttl": "1h"}`)

## 書き込みタイミング

- `*.request.json` / `*.response.json` はヘッダが揃った時点で書き出し、以後更新しない。`rewrites` を含める場合は送信形が確定した時点 (request は upstream 送信直前、response は upstream ヘッダ受信後にクライアント返却形を決めた直後) で書き出す
- `*.body` はチャンク到着ごとに逐次追記する (チャンク単位の容量判定は [capacity](capacity.md))
- リクエスト到来の事実自体は `index.jsonl` の最初のイベントが担うため、メタ JSON の書き出しが多少遅れても記録漏れは起きない

## `index.jsonl`

dump の進行を時系列で追記する**軽量メタデータ専用のイベントログ**。ヘッダや本文は含めず、該当ファイル名のみ指す。条件一致する request が 0 件だった dump でも `index.jsonl` は作成する。follow モード ([api](api.md)) はこの各行をそのままストリーム配信する。

レイテンシ要因の切り分けのためイベントを時刻点ごとに分割する (1 request あたり複数行)。各イベントは `ts` を持ち、区間を閉じるイベントは直前の対応イベントからの `duration_ms` を併記する。

| `event` | 時刻点 | 主なフィールド |
|---|---|---|
| `start` | dump 開始 | 適用パラメータ、`labels` |
| `request_headers` | クライアントからヘッダ受信完了 | `seq`、メタ JSON ファイル名、照合用の軽量項目 |
| `request_body_end` | クライアントから body 受信完了 | `bytes`、`duration_ms` |
| `upstream_connect` | upstream 接続 (試行ごと) | `attempt` |
| `upstream_headers` | upstream からの first byte (試行ごと) | `attempt`、`status`、メタ JSON ファイル名、stream フラグ、`duration_ms` |
| `upstream_body_end` | upstream から body 受信完了 (試行ごと) | `attempt`、`bytes`、`truncated`、`duration_ms` |
| `upstream_close` | upstream の transport close (試行ごと) | `attempt`、`duration_ms` |
| `response_headers_sent` | クライアントへヘッダ送信完了 | `adopted` (採用した試行番号、proxy 自前応答は `null`) |
| `response_body_end` | クライアントへ body 送信完了 | `bytes`、`duration_ms` |
| `transport_close` | クライアント側の transport close | `duration_ms` |
| `stop` | dump 停止 | `reason`、`stopped_at`、`bytes_written` |

- 完了情報はメタ JSON を書き直さずイベント追記で表す。`upstream_headers` があって `upstream_body_end` がない試行は「書き込み中」または「異常終了」と判別できる
- 上限打ち切り時は `upstream_body_end` に `truncated: true` を記録してから `stop` を書き、以降は追記しない
- `adopted` をクライアント向けイベント側に置くのは、採用試行が確定するのが返却時点であり試行メタ JSON 書き出し時点では未定なため ([model](model.md))

## flush 規則

イベントは request / response の完了を待たず、**発生時に書き込みバッファへ積み、1 秒以内に必ずディスクへ追記する** (時間または件数トリガーで flush)。完了時にまとめて書く設計だと、未完了のままクラッシュした request の存在記録が消えてしまう。最初のイベント (`request_headers`) が残っていれば到達事実と停止段階を追跡できる。

## 未決

- `{ts}` の書式
- 各イベントの厳密なフィールド定義 (上表は主要項目のみ)
- メタ JSON におけるヘッダ表現 (キー → 値の map か、同名ヘッダを保持する配列か)
