# justfile の recipe 設計

各リポのタスクランナーは **`justfile`** を標準とし、`kawaz/bump-semver` の `justfile` を基準実装とする。新規リポで書く時は、言語やカテゴリが異なるものも含めてアクティブな kawaz リポの `justfile` を最低 5 つ読み、共通パターンと新しい良パターンを取り入れる。

```bash
ls -lt ~/.local/share/repos/github.com/kawaz/*/main/justfile | head
```

## 標準 recipe と push 順序

`bump-semver` や `session-analysis` などの `justfile` には、概ね次の recipe が並ぶ。

- `ci` — lint + test
- `check-outdated-translations` — 翻訳の commit-lag 検出 (`bump-semver vcs outdated`)
- `check-version-bumped` — プロダクトコード変更時に version 進行を要求 (paths でフィルタ)
- `bump-version` — `bump-semver --write` で version file 更新 + `jj commit`
- `ensure-clean` — working tree が clean であるか検証
- `push` — 上記の gate を deps に並べ、`bump-semver vcs push` を実行

**mutating lint と `ensure-clean` の順序**: `ci` が `gofmt -w` などでツリーを書き換えるリポでは、`ensure-clean` を `ci` の**後**に置く (`bump-semver` では `check-outdated-translations` の推移的依存として `ci` 後に走る)。`prettier --check` / `cargo fmt --check` / `oxfmt --check` など非破壊 lint のみのリポは、`push` の先頭で `ensure-clean` を実行してよい。

## recipe の本文はコマンドの列挙と依存で組む

recipe は「1 行 1 コマンドの列挙」と `deps` の連鎖で組む。shebang (`#!/usr/bin/env bash`) 付きのスクリプト本文や、`if`・ループ・パイプの複雑な組み立ては recipe に書かない。条件分岐や複数段の処理が必要なら**コマンド側** (kawaz 製 CLI の subcommand、または `scripts/` 配下の実行ファイル) に切り出し、recipe からは 1 行で呼ぶ (例: `check-version-bumped` は `bump-semver vcs ...` を呼ぶ)。

justfile の役割は「何をどの順に走らせるか」を一覧できることにあり、中にスクリプトが肥大化すると依存の全体像が追いにくくなる。

## just 変数は使わない

just の変数 (`name := value`) は文字列しか扱えず、shell 内への展開で quote 問題を起こしやすい。値の受け渡しは **`set positional-arguments` を有効にした positional argument** (`$1` / `"$@"`) 経由にする。

- リスト値 (`bump-trigger-paths` など) は recipe の dependency 引数渡しで表現する:
  ```just
  check-version-bumped: (_check-version-bumped "src/" "go.mod" "go.sum")
  _check-version-bumped *target_paths:
      if ! bump-semver vcs diff -q main@origin -- "$@" ...; then ...
  ```
- shell 内で動的に値を取得したい場合は、just 変数を介さず shell ネイティブの `$(...)` を直接書く:
  ```just
  push:
      @echo "[hint] ... --sha $(bump-semver vcs get commit-id --rev main) ..."
  ```

## バージョン bump recipe

- recipe 名は `bump-version`、引数 `level` は `patch` / `minor` / `major` (既定は `patch`) とする。
- `kawaz/tap/bump-semver` を 1 行で呼び、`--write --no-hint` で version file を書き換え、返ってきた新バージョンを `jj commit -m "Release v..."` に渡す。
- bump 対象ファイルは各リポで指定する (`bump-semver` が basename から形式を自動判定する。`VERSION` / `Cargo.toml` / `*.json` の複数一括指定が可能で、バージョン不一致時はエラー停止する)。
- 言語固有の追従処理 (例: Rust で `Cargo.lock` を更新するための `cargo check`) は `bump-semver --write` の直後、`jj commit` の前に挟み、同一 change で確定する。

## push 時の version bump 漏れ検出

プロダクトコードに変更があるのに version が `main@origin` から進んでいない場合、push を止める gate として `check-version-bumped` を `push` の deps に組み込む。

- 検出対象 (trigger paths) は recipe 側のロジックで絞り込み、docs や justfile のみの変更は除外する。
- trigger paths に差分がない push は自動で素通りするため、`push-without-bump` のようなバイパス用 recipe は作らない (プロダクトコード変更時は必ずリリースするという不変条件を守るため)。具体的な実装は `kawaz/bump-semver` の `justfile` を参照する。

## worktree からの push gate (sync / promote / push)

worktree (git linked worktree / jj secondary workspace) で作業した change を default branch へ合流させずに push するのを防ぐ gate。`bump-semver` v0.40.0+ の `vcs sync` / `vcs promote` / `vcs is on-default-branch` (DR-0038) を使い、jj / git の差異を justfile に隠蔽する。

- `push` の deps 先頭に `check-on-default-branch` を置く。
- `sync` (`vcs sync --onto <default>@origin`) と `promote` (`vcs promote`) は、AI・人間の双方が直接叩くため `[private]` にせず公開 recipe として並べる。
- gate の判定条件は **`vcs is on-default-branch` の反転**を使う。**`vcs is worktree` は使ってはいけない** — git bare + jj workspace 方式では `main/` 自体が secondary workspace のため、`main` 上でも true を返して正常な push を誤ブロックする (DR-0038 Adoption pattern)。
- `vcs is` は条件不成立時に stderr へ何も出力しない (`compare` と同じ挙動) ため、案内メッセージは **justfile 側で `printf >&2`** して出す。

recipe の実体と導入手順は `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/docs-authoring/templates/runbooks/worktree-workflow.template.md`、実装例は `claude-rules-personal` 自身の `justfile` を参照する。

## リリース artifact の有無による扱い

配布 artifact (tag + GitHub Release で配るバイナリやライブラリ等) を作るリポは `.github/workflows/release.yml` (または相当する workflow) を持ち、push を契機に tag と Release を自動作成する (詳細は reference の `justfile/release-pipeline`)。

artifact を作らないリポ (release workflow を持たないリポ) では、`push` の成功をもってリリース完了とみなし、tag や Release の生成を待たない。ただし lint CI や security scan など他用途の workflow がある場合は通常通り watch する。
