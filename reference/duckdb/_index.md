# DuckDB

- [data-lake](data-lake.md) — 定期計測・ログを蓄積して推移を集計するデータレイク設計 (ライブ層 + 日次・月次 zstd Parquet、DuckDB CLI 運用)。
  データを溜める, 時系列, 計測の記録, ログを貯める, Parquet, zstd, 日次, 月次, まとめ直し, compaction, 間引き, read_parquet, union_by_name, SQLite が大きい, データレイク, lake ディレクトリ, データディレクトリの構成, 外に切り出す, duckdb CLI, -no-init, duckdbrc, -bail, read_json, UBIGINT が文字列, temp_directory, duckdb crate, Appender, 子プロセス
- [wasm-dashboard](wasm-dashboard.md) — 蓄積した Parquet をブラウザ上の DuckDB-WASM で集計し artifacts へ配置する構成 (data symlink、manifest、CDN バージョン統一)。
  ダッシュボード, DuckDB-WASM, duckdb-wasm, ブラウザで集計, artifacts に置く, data の symlink, jsDelivr, getJsDelivrBundles, Blob URL の worker, LOAD parquet, read_parquet is not in the catalog, glob できない, manifest.json, キャッシュの共有, 版を揃える
