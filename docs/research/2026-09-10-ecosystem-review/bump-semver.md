# エコシステムレビュー指摘 — bump-semver

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9、depth 350)

350 コミット、DR 43 本、テスト関数 861 件、Go 約 40k 行（`src/` 単一 `package main` 110 ファイル）。名前は `bump-semver` だが、実体は「タスクランナーに書くと数十行のスクリプトになる定型処理を 1 行にする共通レイヤ」である。version bump / compare に加えて、`vcs` サブコマンド群（git / jj 吸収、DR-0020）、`glob:` 入力（DR-0024）、glob-backref の言語非依存仕様（DR-0028）、翻訳ペアの commit-lag 検出（`vcs outdated`、DR-0027）を備える。

全リポジトリの justfile がこれを dogfood しており、`push` レシピは「依存タスクにゲートを並べて `bump-semver vcs push` を 1 行叩く」形に収束している。レシピ内を数行に保ち依存関係で構成する当初の動機はほぼ達成されている。DR-0034（`vcs diff -- --output=<path>` で任意ファイル書き込みが成立していた引数インジェクションの実害解消）と DR-0035（all-or-nothing + atomic write）は、内部ツールとしてここまで詰めた好例である。8/1 以降は停止中。

## 指摘一覧

### B-1 (削除) 既知バグは解決済み

- v1 では「`vcs commit` が存在しないパスを黙って落とす」点を挙げたが、DR-0037（デフォルト反転）と 8/1 の `--allow-nonexistent-path` hint 修正で解決済みのため取り下げた。

### B-2 ★1 名前と実態の乖離 (裁定済み: (b) 改名せず README を直す)

- 指摘: 43 本の DR のうち version bump 本体に関するものは前半 20 本弱で、後半は `vcs`・`glob`・`outdated`・worktree・repository slug といった「タスクランナーの共通レイヤ」の話である。README の 1 行目「semver 文字列を取得・bump・比較するための、絞り込まれた CLI」は実態の 3 分の 1 しか表していない。`stable-which` が DR-0013 でモジュール名と実態の乖離を解消したのと同じ状況がツール名で起きている。
- 修正案 (裁定待ち): (a) 改名する（候補は crates.io / npm / PyPI / GitHub / Homebrew formula 名の衝突確認とセットで別途検討し、全リポジトリの justfile と tap に焼き込まれている旧名は alias バイナリとして残す）。(b) 改名せず README の 1 行目を「タスクランナーの定型処理 (version / vcs / glob / 翻訳ペア) を 1 行にする CLI」へ書き換え、名前は歴史として受け入れる。動機が「苛つきを全部閉じ込める」ことなら、(b) で名前より説明を直す方が低コストである。

### B-3 ★2 justfile の canonical が 3 箇所に分かれている

- 指摘: 「bump-semver の justfile が canonical」と記載されている場所が、(1) bump-semver の `docs/runbooks/justfile-pattern-audit.md`、(2) rules-personal の `reference/justfile/recipes.md`、(3) 各リポジトリの justfile 冒頭コメントの 3 箇所に分散している。(1) には「`docs-structure` rule で定められている」とあるが、その rule は当日 `reference/docs-authoring/` と `reference/justfile/` へ移設済みで参照切れになっている。また (1) の手順（`ls -lt` で mtime 順に読み diff を確認、発見種別ごとの対応表）は他リポジトリの justfile を監査する手順なので、bump-semver 固有の runbook ではなく rules-personal の fleet-audit runbook の一部として扱うべき内容である。
- 修正案: 実体（bump-semver の justfile）と記述（`reference/justfile/recipes.md`）の 2 層に整理し、(1) は rules-personal の `docs/runbooks/fleet-audit.md` の justfile 節へ移す。bump-semver 側には「canonical justfile はこのリポジトリの `justfile`。監査手順は rules-personal の fleet-audit」と 1 行だけ残す。

### B-4 ★1 他リポジトリの運用に直結する open issue 2 本

- 指摘: `2026-07-28 check-on-default-branch-gate-false-no-hint`（ゲートが false の時に hint が出ない）と `2026-07-29 justfile-on-success-release-list-help-broken`（`just --list` の説明が崩れる、llm-gateway のフラグで追記あり）は全リポジトリの `push` / `watch` レシピに影響するが、8/1 から止まっている。
- 修正案: いずれも小規模なため、次に bump-semver を触る際にまとめて修正する。hint の件は rules-personal の justfile の `check-on-default-branch` が自前で `printf` の hint を持っている（bump-semver 側が出さないため各リポジトリで書いている）実例があり、bump-semver 側で出力すれば各リポジトリの `[script]` レシピを消せる。

### B-5 (確定: 現状維持) `src/` 単一 `package main` 110 ファイル 40k 行

- 指摘: DR-0036 で `internal/` 分割を見送り、再検討トリガを「`vcs` 系を別ツールとして切り出す需要」「ビルド / テスト時間」と定めている。40k 行・110 ファイルが単一パッケージなのは Go としては珍しい規模であり、B-2 で改名や `vcs` 分離を選ぶなら再検討トリガに該当する。
- 修正案: B-2 の裁定に従属する。(a) を選ぶなら DR-0036 を同時に再検討し、(b) なら現状維持とする。
