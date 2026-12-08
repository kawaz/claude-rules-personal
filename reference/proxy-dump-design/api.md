# API: start / stop / list / prune・follow モード・labels

書き込み系エンドポイントを HTTP に置かない構成の proxy では、同等の操作を CLI + 制御ソケット (`dump start` / `dump stop` / `dump list` / `dump prune`) で提供する。

レスポンスの命名規約: サイズはバイト整数で `_bytes` 接尾辞を付ける。時刻・期間は**アプリの既存慣習に合わせる** (Unix ms 整数で統一済みなら `_ms`、RFC3339 ならそれ)。lib + CLI + UI を単一パッケージで設計する場合は `_ms` の epoch 整数 (タイムゾーンや秒/ms の曖昧さがなくソート・差分が自明) に統一し、可読用の RFC3339 を接尾辞なしの別フィールド (例: `started_at`) で併記してよい。同一時刻を 2 フィールドに出す際は必ず単一の値から導出する (別々に取得するとドリフトする)。

## `POST dump/start`

| フィールド | 型 | 必須 | 説明 |
|---|---|---|---|
| (一致条件) | | 必須 | ダンプ対象 request の一致条件 ([model](model.md)) |
| `timeout` | duration | 任意 | 省略時は `dump_default_timeout`。`dump_max_timeout` 超過は拒否 |
| `max_bytes` | integer | 任意 | 省略時は `dump_default_max_bytes` |
| `store` | `"raw"` / `"decoded"` | 任意 | 既定 `raw` ([files](files.md)) |
| `follow` | bool | 任意 | 接続を維持してイベントをストリーミング配信 (後述) |
| `embed` | `"bodies"` | 任意 | follow 時にメタ JSON と body も同梱 (後述) |
| `persist` | bool | 任意 | 既定 `true`。`false` は `follow` + `embed` 時のみ許可 (後述) |
| `labels` | map | 任意 | 任意の key-value マップ (後述) |

応答には `dump_id`、既定値補完後の適用パラメータ、および開始時点の並列度・容量スナップショットを返す。容量情報は重複ダンプ等の検知に使う参考値であり書き込み保証ではない。既存 dump の一覧は含めず件数と合計値のみ返す。

```json
{
  "dump_id": "0192f3a1-7c00-7abc-8def-0123456789ab",
  "timeout_ms": 300000,
  "max_bytes": 5242880,
  "store": "raw",
  "labels": { "owner": "kawaz", "memo": "pr1234" },
  "started_at": "2026-10-21T00:52:00Z",
  "expires_at": "2026-10-21T00:57:00Z",
  "delete_after": "2026-10-23T00:52:00Z",
  "concurrency": { "limit": 16, "active": 4 },
  "storage": {
    "active_used_bytes": 3145728,
    "active_requested_bytes": 20971520,
    "total_available_bytes": 2144337920,
    "total_limit_bytes": 2147483648,
    "fs_min_free_bytes": 1073741824,
    "fs_free_bytes": 53687091200,
    "fs_checked_at": "2026-10-21T00:51:30Z"
  }
}
```

| フィールド | 説明 |
|---|---|
| `expires_at` | `started_at + timeout`。時限停止時刻 |
| `delete_after` | `started_at + dump_cleanup_ttl`。自動削除時刻 |
| `concurrency.limit` | `dump_max_concurrency` |
| `concurrency.active` | active な dump 数 (今回開始分を含む) |
| `storage.active_used_bytes` | active な dump の現時点の実使用量合計 |
| `storage.active_requested_bytes` | active な dump の `max_bytes` 合計 (今回分含む、参考値) |
| `storage.total_available_bytes` | 実効の全体上限。`max(0, min(total_limit_bytes, fs_free_bytes − fs_min_free_bytes))` |
| `storage.total_limit_bytes` | 設定上の全体上限 (`dump_max_total_bytes`) |
| `storage.fs_min_free_bytes` | `dump_fs_min_free` |
| `storage.fs_free_bytes` | 保存先 fs の空き容量 (キャッシュ値) |
| `storage.fs_checked_at` | `fs_free_bytes` 計測時刻 |

`active_requested_bytes > total_available_bytes` であれば「全 dump が上限まで書き込むと途中で停止する」兆候として読み取れる。

## `POST dump/stop`

指定した dump を timeout や容量上限を待たずに停止する。リクエストは `{ "dump_id": "…" }`。冪等とし、既に `stopped` の dump に対してもエラーにせず現在状態を返す (既に別理由で停止済みなら `reason` は元の停止理由のまま)。

```json
{ "dump_id": "…", "state": "stopped", "reason": "stop", "stopped_at": "2026-10-21T00:55:12Z", "bytes_written": 1048576 }
```

## `list` / `prune`

終了済み・削除待ちを含む dump 一覧を返す `list` と、dump を削除する `prune` を備える (管理や閲覧 UI 構築用)。

- `list` / `prune` は共通のセレクタを受ける: `labels` に対する `owner=kawaz`、`pr!=1234`、`owner` (キー存在)
- `prune` は `dump_id` またはセレクタの指定を**必須**にする (無指定での全削除を防ぐ)。`active` な dump を対象に含む場合は `stop` (`reason: "stop"`) してから削除し、応答に削除済み `dump_id` 一覧を返す

## `follow` (ストリーミング) モード

`start` に `follow: true` を指定すると単発応答ではなく接続を維持し、`index.jsonl` へ追記されるイベントをそのまま流す (SSE または NDJSON)。クライアント切断時は `reason: "disconnected"` で dump を停止し、timeout や上限到達時は `stop` イベントを送出してから接続を閉じる。

- **follow 時もファイルは常に書く** (`persist: false` の場合は後述の一時スプール): dump の意味を変えず、接続側はビューとして扱う。容量計数はファイル書き込み規則に従う ([capacity](capacity.md))
- **`embed: "bodies"`**: メタ JSON と body をイベントへ同梱する。未指定時はファイル名のみ流し、HTTP 一般形では `GET dump/{dump_id}/{file}` で取得する。`embed` で送る本文もファイル書き込み計数の範囲内とし、書き込めない本文は流さない
- **背圧制御**: 遅い購読者によって proxy を停滞させない。送信バッファが溢れたら接続を切断し `reason: "lagged"` で dump を停止する (滞留した購読者がプロセスメモリに本文を抱え続ける事故を防ぐ)
- HTTP 書き込み系を持たない構成では、CLI (`dump start --follow`) が制御ソケット越しに標準出力へイベントを流し、`Ctrl-C` で停止する形が同義になる

### `persist`

`persist` (既定 `true`) でディスク保持の有無を指定する。`persist: false` は `follow` + `embed` の組み合わせ時のみ許可し、それ以外は `start` で拒否する (保存も配信もされない dump は無意味なため)。

| 組み合わせ | 挙動 |
|---|---|
| `follow` のみ | ディスク保存しつつメタイベントのみ配信 (本文はファイルから取得) |
| `follow` + `embed` | ディスク保存しつつ本文も同梱して配信 |
| `follow` + `embed` + `persist: false` | ストリーミング配信のみ (終了後に残さない) |

`persist: false` ではサーバ側ディスクは一時スプールとしてのみ使う。本文ファイルは容量判定を通して書き出し、接続へ送信完了後に削除する。`index.jsonl` も配信済みのため停止時にディレクトリごと削除し、`dump_cleanup_ttl` による保持は行わない。計数は、全体実使用量については書き込み時に加算・削除時に減算し、dump 個別の `max_bytes` は累計 (削除しても戻さず「その dump で流せる総量」の上限) とする。

## `labels`

dump に任意の key-value を付与し `list` / `prune` で絞り込むためのラベル。キーの意味は仕様で固定せず利用者に委ねる (複数メンバーが共有 LB 等でダンプを取る環境で `owner` による自前抽出・削除に使える)。

- `start` の `labels` に任意の map (例: `{"owner": "kawaz", "memo": "pr1234"}`) を渡す。set ではなく key-value にすることで空値による set 表現も包含し、Kubernetes / Docker / クラウド資源と語彙を揃える
- `start` イベントおよび `start` 応答に含まれる。キーと値には長さ上限 (例: 63 文字) と許可文字種 (英数字・`-`・`_`・`.`) を設ける
- `index.jsonl` に平文保存されるため秘密情報を入れない

## 未決

- 並列度上限到達時の `start` エラー形式 (HTTP status・応答スキーマ)
- `list` / `prune` のエンドポイントおよび応答スキーマ
- `follow` のプロトコル形式 (SSE か NDJSON か) と `GET dump/{dump_id}/{file}` の仕様
- `labels` の長さ上限と許可文字種の確定値
