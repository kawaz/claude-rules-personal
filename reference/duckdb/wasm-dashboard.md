# DuckDB-WASM ダッシュボード (artifacts 配置 + ブラウザ集計)

[data-lake](data-lake.md) に蓄積した Parquet を、集計サーバを立てずにブラウザ内の DuckDB-WASM で可視化する構成。配置と配信は [artifacts/workspace](../artifacts/workspace.md) (artifacts workspace + caddy-app-proxy) に乗る。

## ディレクトリ構成

```
<repo>/main/dashboard/            # ソース (版管理対象)
  package.json  build.ts  index.html  src/*.ts
<repo>/artifacts/dashboard/       # ビルド成果物 (版管理外)。https://artifacts-<owner>-<repo>.<host>.tmpspace.net/dashboard/
  index.html  app.js  styles.css
  data -> <app_data_dir>/lake     # データレイクへの symlink 1 本
```

- ソースは `main` で管理し、ビルド成果物だけを `artifacts/` へ配置する。型検査・lint・テスト・ビルド・配置を `justfile` レシピ 1 本にまとめる
- 成果物差し替え時は前回出力から不要ファイルを掃除するが、**`data/` は削除対象外**とし、ビルド出力に `data/` が含まれた場合は symlink 上書き防止のため停止する。`index.html` は最後に配置する (新 `index.html` が旧 `app.js` を読む瞬間を作らないため)
- アセット URL は `app.js?v=<hash>` でキャッシュバスティングする (reference の `webui-structure`)

## `data` は symlink で配信する

`artifacts/` の一般規約は「symlink を置かない (`file_server` が追って配信してしまう)」だが、ダッシュボードの `data` は**記録の配信自体が目的**のため意図的に symlink を置く (複製方式だと同期機構が必要になり実体と乖離する)。

- 繋ぐ対象は `lake/` のみに限る。アプリのデータディレクトリ全体を公開するとロックファイル・一時置き場・他データまで露出する ([data-lake](data-lake.md) で `lake/` を 1 段切る理由)
- Caddy の `file_server` は symlink 先にも 200 を返し、HTTP Range リクエストにも 206 で応答するため、CORS 許可の別サブドメインは不要

## 対象ファイル一覧の取得

DuckDB-WASM は HTTP 越しに glob (`*.parquet`) できないため、ファイル一覧を別途取得して 1 件ずつ登録する。

- 書き手が更新する `lake/manifest.json` ([data-lake](data-lake.md)) を取得し、valibot 等のスキーマ検証を通してから使う (reference の `typescript/_index.md`)。HTTP サーバ固有のディレクトリ一覧 JSON には依存しない
- `manifest.json` 未作成時 (初回計測前) は、その旨が分かる表示にする
- `manifest.json` 取得〜Parquet 取得の間に compaction が元ファイルを削除する場合がある (ブラウザからはロック取得不可)。404 発生時は `manifest.json` を再取得して 1 回だけリトライする
- compaction 途中クラッシュ等で同一記録が 2 ファイルに重複している場合があるため、CLI 側と同じ規則で記録 `id` による重複除去を行う

## DuckDB-WASM の初期化と CDN キャッシュ共有

```ts
import * as duckdb from "@duckdb/duckdb-wasm";

const bundle = await duckdb.selectBundle(duckdb.getJsDelivrBundles());
// 別 origin の worker は直接起動できないため、importScripts するだけの worker を Blob URL で生成
const workerUrl = URL.createObjectURL(
  new Blob([`importScripts(${JSON.stringify(bundle.mainWorker)});`], { type: "text/javascript" }),
);
const db = new duckdb.AsyncDuckDB(new duckdb.ConsoleLogger(), new Worker(workerUrl));
await db.instantiate(bundle.mainModule, bundle.pthreadWorker);
URL.revokeObjectURL(workerUrl);

const conn = await db.connect();
await conn.query("SET autoinstall_known_extensions = false; SET autoload_known_extensions = false");
await conn.query("LOAD parquet"); // DuckDB-WASM には Parquet 読み込みが組み込まれていない
// 各ファイルを db.registerFileURL(name, url, duckdb.DuckDBDataProtocol.HTTP, false) で登録してから
// read_parquet([...names], union_by_name = true) で読む
```

- **jsDelivr CDN から固定バージョンを読む**: `getJsDelivrBundles()` はパッケージ自身のバージョンで URL を組み立てるため、`package.json` で `@duckdb/duckdb-wasm` を exact 指定にする
- **全ダッシュボードでバージョンを統一する**: ブラウザの HTTP キャッシュはサイト (スキーム + 登録ドメイン) 単位で分離されるが、artifacts ページはすべて `tmpspace.net` (Public Suffix List 外) 配下のため、URL が一致すれば**リポジトリをまたいでキャッシュを 1 つに共有**できる (リポジトリごとに同梱すると各数十 MB が重複キャッシュされる)。バージョン更新時は全ダッシュボードを一斉に上げる。現行固定版は `1.33.1-dev57.0` (2026-11-13 時点の npm `latest`、内包 DuckDB v1.5.4)
- `LOAD parquet` は `extensions.duckdb.org` から拡張を取得するため、外部通信先は jsDelivr と合わせて 2 箇所になる
- **転送量と起動時間の目安**: WASM が Brotli 圧縮で約 6 MB (展開後 36 MB)、worker 約 160 KB、parquet 拡張 約 520 KB。データ 1 MB 程度で初回表示までキャッシュなし約 2 秒、キャッシュあり 1 秒前後

## 集計規則を CLI と同期する

CLI (`report` 等) と同じ集計をダッシュボードでも出すと実装が 2 箇所に分散する。ダッシュボード側にも CLI テストと同一の入力・期待値テストを置き、規則変更時は両方を同一変更で更新する。
