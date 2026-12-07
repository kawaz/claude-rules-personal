# proxy-dump-design

proxy・gateway・ロードバランサに実装する「通信の一時ダンプ」(時限と容量上限つきで request / response を保存し一定時間後に自動削除する仕組み) の設計パターン。新規設計時は 4 本すべてを読み、実装・レビュー時は該当箇所を参照する。

- [model](model.md) — 目的、保存対象 (生 request / 生 response / 試行)、一致条件、状態と停止理由、適用例。
  通信をダンプしたい, request を残す, upstream が何を返したか, 試行, attempt, adopted
- [capacity](capacity.md) — 設定キー、容量と並列度 (申告値と実使用量)、判定位置、クリーンアップ、保存先の権限。
  max_bytes, fs 空き容量, 上限で止める, 48h で消す, truncated, 700 / 600
- [files](files.md) — ディレクトリ構成、メタ JSON と body の分離、圧縮保存、rewrites、`index.jsonl`、flush 規則。
  index.jsonl, response.body, content-encoding, decoded, rewrites, seq, duration_ms
- [api](api.md) — start / stop / list / prune、follow モード (embed / persist)、labels。
  dump start, follow, SSE で流す, lagged, labels, prune
