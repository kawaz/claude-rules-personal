# エコシステムレビュー指摘 — kuu / kuu.mbt

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 評価 (9/10、`kuu-v0` / `slice` ブランチも取得)

エコシステム最大のプロジェクト（commits 1,369 + 925 + 494、DR 140 + MDR 6 + v0 の 61）。趣味プロジェクトで v1 未リリース。構成は **spec-as-core** であり、`kawaz/kuu` が仕様（DESIGN 1,622 行 / REFERENCE 933 行 / LOWERING 506 行 / CONFORMANCE 321 行 / PIPELINE / VISION）、JSON schema、conformance fixture 454 ファイル（query 別: parse 315 / definition_error 65 / complete 32 / lower 24 / help 18）、および real-cli corpus（brew / curl / docker / dd / cut / die 等の実 CLI を定義で再現）を持つ。`kuu.mbt` は「fixture を pass すること = 移植の定義」で作る参照実装（MoonBit 75k 行、うちテスト 32k 行）であり、README に conformance green（`decoded=317` / `733 cases` / `0 mismatches`、spec pin `b44a650b`）が明記されている。

v1.0.0 の条件は「5 プロファイル全 green」（DR-113 §9）であり、green の規範（全 decode / 全 case / `skipped=0` / `mismatch=0` / spec commit pin）が CONFORMANCE §0.1 に定義されている。VISION は「v0 からの再出発」を 07-14 の kawaz 発言引用で記し、v0（3 月、combinator パーサ、DR 61）と slice（7 月上旬、垂直スライス PoC）をブランチとしてアーカイブして README から辿れるようにしている。定義 JSON さえあればバイナリ無しで引数パース・補完・ヘルプが再現される独立コマンド「幻影コマンド」が構想の核である。

## 指摘一覧

### K-1 (訂正) conformance の pass 状況は README に既にある

- v1 で挙げた「fixture の pass 件数を README に出す」は既に達成されていた（green、`decoded=317`）ため訂正した。
- 残る小さな指摘: `decoded=317` は parse-core 主体であり、5 プロファイル（parse-core / lowering / definition-error / completion / help）のうちどれが green かが README からは読み取れない。v1.0.0 条件が「5 つ全 green」であるため、CONFORMANCE §0 の表に「kuu.mbt の現況」列を足すか、README の Status に 5 行の進捗表を置くべきである。

### K-2 ★1 open issue 36 本の大半が 8/16〜17 の棚卸し起票

- 指摘: 36 本のうち 20 本が 08-16〜17 の 2 日間で起票され、その直後に停止している（最終コミットは 08-17 の「stale issue 棚卸し」）。棚卸しで見えた残作業がそのまま凍結された状態だが、趣味プロジェクトのため優先度は kawaz 次第であり、再開時に着手点が分かる状態には整っている。
- 修正案: 再開時は K-1 の 5 プロファイル表を先に埋め、green でないプロファイルに紐づく issue から v1.0.0 条件に直結する順で着手する。それ以外の 08-16 起票分には v1.0 後回しの印を INDEX に付ける。

### K-3 ★1 `kuu-cli` 構想と他リポジトリの CLI パーサの接続

- 指摘: VISION §3 の「幻影コマンド」は、`stable-which`（SW-1: 手書きパーサ 266 行）や `bump-semver`（cobra）の CLI を `app.json` 1 つで `kuu-cli` 経由に置き換える構想であり、SW-1 の「kuu が使える段階になったら」の受け皿になる。real-cli corpus には `die.json` が既にある（`die` の定義を kuu で再現済み）。しかし `kuu-cli` リポジトリ（07-15〜08-02、134 commits）の実装状態が VISION から読み取れない。
- 修正案: VISION §3 か ROADMAP に `kuu-cli` リポジトリの現況（どこまで動くか）を 1 行追記し、`die` や `stable-which` を「幻影コマンド」の最初の適用先として corpus と対にする。
