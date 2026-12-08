# 蓄積系データレイク (ライブ層 + 日次・月次 Parquet + DuckDB 分析)

定期的な計測・ログ・イベントを継続蓄積し、後から推移を集計するデータ配置パターン。常駐 DB プロセスを持たずファイル配置だけで運用し、記録が増えても容量とクエリ時間を抑える。

```mermaid
flowchart LR
    W["書き手 (flock 排他)"] -->|"JSONL → read_json → tmp → fsync → rename"| S["lake/scans/<table>/<id>.parquet"]
    S -->|"日次 compaction (zstd 19, ORDER BY key, id)"| D["lake/daily/<table>/YYYY-MM-DD.parquet"]
    D -->|"月次 compaction (zstd 19)"| M["lake/monthly/<table>/YYYY-MM.parquet"]
    W -.->|"毎回原子更新"| MF["lake/manifest.json"]
    S --> R1["CLI 集計 (duckdb -no-init -bail -json)"]
    D --> R1
    M --> R1
    MF -.->|"ファイル一覧取得"| R2["ブラウザ集計 (DuckDB-WASM)"]
    S -->|"HTTP Range (404 時は再取得)"| R2
    D --> R2
    M --> R2
```

## ディレクトリ構成

```
<app_data_dir>/                    # アプリのデータディレクトリ (${XDG_DATA_HOME:-~/.local/share}/<app>)
  lake/                            # データレイク。外部公開・symlink 対象にする単位
    scans/<表>/<id>.parquet        # 1 回の記録 = 1 ファイル (ライブ層)
    daily/<表>/YYYY-MM-DD.parquet  # 完了した日単位の compaction 済みファイル
    monthly/<表>/YYYY-MM.parquet   # 完了した月単位の compaction 済みファイル
    manifest.json                  # 層 × 表のファイル一覧 (glob できない読み手向け)
  <名前>.lock                       # 排他ロック。lake 外に置く
  staging.tmp/  spill.tmp/         # 書き出し前の一時ファイルとスピル先。lake 外に置く
```

- **必ず `lake/` を 1 段切る**: アプリのデータディレクトリ直下にはロックファイル・一時置き場・将来の別データが並ぶため、Parquet 群だけを切り出せる (例: ダッシュボードの `data` から symlink 1 本で繋ぐ) 構造にしておく。初期状態で直下に他ファイルがなくても最初から切る
- **階層は「層 → 表」**: `lake/` 配下は最上位を層、その下を表で分ける。全期間は `read_parquet('<lake>/*/<表>/*.parquet')` の 1 式で読め、compaction の滞留も `ls` で把握できる
- **間引きは不要**: 過去分は 1 年あたり月次 12 ファイルに収まり十分小さいため、古いデータを粗く間引いて情報を落とす必要はない
- **1 ファイル 1 表**: Parquet の制約に合わせ表ごとにファイルを分け、全表に共通の記録 `id` 列を持たせて結合する
- **`manifest.json` の更新**: ファイルの書き出し・compaction のたびに一時名 → `fsync` → `rename` で原子的に更新する

## ライブ層の選び方

分析クエリは常に Parquet を読む前提で、ライブ層は書き込み特性に合わせて選ぶ。

- **1 回の計測の最後にまとめて書く場合** (定期計測など): 直接 `scans/` へ Parquet を書き出す。途中で異常終了しても「その回の記録がない」だけで破損状態を残さない
- **イベントを逐次追記する場合** (1 行ずつ届くログ等): Parquet は追記不可 (全書き直しのみ) のため、ライブ層に SQLite または追記 JSONL を使い、区切りで Parquet へ書き出す。ただし読み手がライブ層と Parquet の 2 箇所を跨ぐ境界処理が必要になり、DuckDB から SQLite を読むには `sqlite` 拡張のネットワーク取得や自動読み込み設定が絡むため、避けられるなら DuckDB から SQLite を読む構成を避ける

## Compaction (日次・月次) と圧縮設計

- **起動タイミング**: 別の定期ジョブに分けず、**書き手の記録処理の末尾**に「完了した日・月があれば compaction する」処理を組み込む。毎日実行されるジョブなら、月次 compaction は実質その月の初回記録時に走る
- **時刻の基準**: 日・月の区切りはローカル時刻 (人間が「何日の分」と認識する単位であり launchd の起動基準でもある)、レコード内のタイムスタンプは UTC で保持する
- **圧縮設定**: 強めの zstd 圧縮を使う (`COPY (...) TO '<file>' (FORMAT parquet, COMPRESSION zstd, COMPRESSION_LEVEL 19)`)

**圧縮率を決める最大の要因はファイル内の並び順**である。同一キー (パス等) の行を隣接させ、その中を時系列順に並べる (`ORDER BY <キー>, <id>`)。計測をまたいで値が変化しにくい列では、列単位の辞書・差分圧縮が強く効く。

| 格納・並び順 (ディレクトリ容量計測、1 回 約 1.7 万行の実データを基に 170 回分を模擬。毎回 1 割の行が変化する想定) | サイズ |
|---|---|
| SQLite (パス文字列は別表で正規化) | 約 1.1 GB (1 回 約 6.5 MB の実測を 170 回分に積算) |
| Parquet zstd 19、キー順 (`ORDER BY key, id`) | 2.8 MB |
| Parquet zstd 19、記録順 | 16 MB |

実データでは 1 回分 0.2 MB、1 日 4 回分の日次 compaction で 0.32 MB、1 年分を模擬した月次 12 ファイル合計で 18 MB となった。

## 耐障害手順 (クラッシュセーフ)

1. compaction 結果を一時名 (`<name>.parquet.tmp`) で書き出す
2. `fsync` してから `rename` で正式ファイル名へ配置する
3. 元ファイルを削除する

手順 2 と 3 の間で異常終了すると同一記録が元ファイルと compaction 後ファイルの両方に残る。**読み手は必ず記録 `id` で重複除去**し (同一 `id` の行内容は同一)、次回の compaction でも既存 compaction ファイルを含めて `id` で重複除去してから書き出す。`.tmp` ファイルは読み込み対象から除外する。

## 記録 `id` の採番

DB の autoincrement に頼らず**既存ファイルを読まずに一意決定できる値**を使う。記録開始時刻 (UTC の Unix 秒) を基本とし、前回払い出した `id` 以下になった場合 (同一秒内の連続実行や時計の巻き戻り) は `前回 id + 1` とする。前回の `id` は書き手の排他ロックファイル内に保持する。

## 排他制御

- **書き手同士**: 記録と compaction 全体を単一の `flock` 内で実行する。2 つ目の書き手は待たずにエラー終了する (定期実行の重複回はスキップしてよい)
- **元ファイル削除と読み手**: 読み手のファイル列挙から open の間に compaction が元ファイルを消すと読み込み失敗する。削除側は排他ロック、読み手は共有ロックを取る。ロックを取れない読み手 (ブラウザからの HTTP 取得等) は 404 発生時に `manifest.json` を再取得してリトライする

## スキーマ進化 (列の追加)

読み込みは常に名前解決 (`read_parquet(..., union_by_name = true)`) を使う。列を追加しても旧ファイルはそのまま読め、未存在列は `NULL` になるためスキーマバージョン管理は不要。列の意味変更や廃止が必要な場合は新しい列を追加する。

## DuckDB の組み込み方針

**既定は `duckdb` CLI の子プロセス呼び出し**とする (書き出し・compaction・分割・集計すべて)。実装言語に依存せず同じ SQL と回避策を使い回せ、単純な表であれば CLI で十分高速である。

- **ライブラリ埋め込みの判断基準**: 行ごとに独自ロジックを挟むなど CLI では書きにくく、ライブラリ側が明確に有利な場合のみ採用する
  - **Rust `duckdb` crate**: API は `rusqlite` と同型 (`Connection` / `prepare` / `query_map`、行投入は `Appender`) だが Parquet 操作は結局 SQL 文字列になる。`features = ["bundled"]` は DuckDB の C++ ソースをビルドするためバイナリが約 45 MB 増加し、初回ビルドに数分、ビルドディレクトリが debug / test / release ごとに各 3 GB 超を消費する。バージョン番号に DuckDB の版が埋め込まれており (`1.10506.1` = DuckDB 1.5 系、`1.20000.1` = 2.0)、`"1.10506.1"` 指定だと Cargo のキャレット規約で DuckDB メジャー版が上がってしまうため `~1.10506.1` のように固定する
  - **TypeScript DuckDB-WASM**: ブラウザ環境では唯一の選択肢 ([wasm-dashboard](wasm-dashboard.md))。ローカル (bun / Node) ではファイル読み込みが煩雑なため CLI を使う
- **CLI パス解決**: `<APP>_DUCKDB` (絶対パス) を優先し、未指定時は `PATH` から探索する。launchd / systemd 起動ジョブはシェル `PATH` を持たないため、登録時に解決した絶対パスを unit へ固定する (reference の `cli-design/daemon-subcommands` と同じ方式)

### CLI 呼び出し規約

```
duckdb -no-init -bail -json < <SQL>
```

- **`-no-init`**: ユーザの `~/.duckdbrc` を無視する (`.thousand_sep` や `.mode` で出力形式が崩れてパースが壊れるのを防ぐ)。テストでは書式を変える rc を一時 `HOME` に置いて読まれないことを検証する
- **`-bail`**: 省略するとエラー発生後も後続 SQL が実行されてしまう
- **`-json`**: 結果を JSON 配列で受け呼び出し側でスキーマ検証する。**`UBIGINT` は文字列 (`"42"`) で返る** (`BIGINT` は数値) ため、整数列は数値・文字列の両方を受理する
- SQL はコマンド引数ではなく標準入力で渡す。SQL・出力とも大きい場合はデッドロック (パイプ詰まり) を防ぐため標準入力への書き込みを別スレッドで行う
- 各 SQL の先頭に次の設定を付ける:

  ```sql
  SET threads = 1;                             -- zstd 19 compaction での CPU 占有を防止 (読み取り専用の対話処理では省略可)
  SET autoinstall_known_extensions = false;    -- 実行時の拡張ネットワーク取得を禁止
  SET autoload_known_extensions = false;
  SET temp_directory = '<app_data_dir>/spill.tmp'; -- メモリ DB の既定 (cwd の .tmp) を回避
  ```

- `json` と `parquet` 拡張は CLI に静的リンクされているため、自動読み込みを無効にしても利用できる
- パッケージマネージャ経由で CLI バージョンが更新され得るため、使用バージョンを記録し想定とメジャー・マイナーが異なれば警告を出す (Parquet 形式自体は安定しているため停止までは不要)

### 呼び出し側から CLI へ行を渡す方法

行を一時 JSON Lines ファイルへ書き出し、`read_json` で**列型を明示指定**して読み込む。型自動推定は大きな整数・全 NULL 列・パス内の特殊文字で誤判定するため使わない。

```sql
COPY (SELECT id, path, bytes, files
      FROM read_json('<staging>/sizes.jsonl', format = 'newline_delimited', auto_detect = false,
                     columns = {id: 'BIGINT', path: 'VARCHAR', bytes: 'UBIGINT', files: 'UBIGINT'})
      ORDER BY path, id)
  TO '<lake>/<層>/<表>/<name>.parquet.tmp' (FORMAT parquet, COMPRESSION zstd, COMPRESSION_LEVEL 19);
```

- `read_json` は行に欠けたキーを**暗黙に `NULL`** とし、小数 (`1.5`) を `BIGINT` へ**暗黙に丸める** (`2`)。書き手バグの混入を防ぐため、往復テスト (改行・タブ・制御文字・引用符・バックスラッシュ・合成文字・U+2028・整数境界値・NULL 列を含め、書き出した値が Parquet から同一値で読める検証) を用意する
- 一時ファイルはアプリのデータディレクトリ内 (`lake/` 外、書き出し先と同一ファイルシステム) に配置し処理後に削除する

### 処理時間の目安

1 回 約 1.7 万行の書き出し (4 表) が約 1 秒、1 日分 (7 回分) の compaction が約 1 秒 (CLI 起動 1 回 数十 ms を含む)。読み取り集計は CLI 数回起動で 0.2 秒前後。
