# git 専用リポの worktree 構成と PR 手順 (git bare + worktree 方式)

適用: `.jj` が存在しないリポジトリ。`.jj` がある場合は reference の `vcs/jj-colocate-setup` (新標準) または `vcs/jj-bare-workspace-setup` (旧方式) に従う。

## ディレクトリ構成

```text
~/.local/share/repos/{host}/{org-user}/{repo}/
  .git/           # bare repository (上位リポジトリ探索の打ち止め役も兼ねる)
  .envrc          # リポジトリ共通の環境設定
  .claude/        # リポジトリ共通の個人用 Claude 設定 (git 管理外)
  {main}/         # メインブランチの worktree
  {worktree}/     # 作業用 worktree
```

リポジトリ親 (`{repo}/`) を共有設定の置き場とし、各 worktree をその直下に兄弟として並べる。リポ直下に `.git` (bare) があることで上位 `.git` への探索が打ち止めになり事故を防げる。bare のためリポ直下で `git status` を実行しても作業ツリーとしては機能しない。

## ブランチ命名

`feature/`・`refactor/`・`fix/`・`docs/` プレフィックスを使う。

## Worktree

リポジトリ親ディレクトリ直下に worktree として作成する。作成後はフルパスを省略せず報告する。

命名規約: `{種別}{番号}-{ブランチ名}`

- Issue 起点: `1234-feature-xxx`
- PR 引き継ぎ: `pr1234-feature-xxx`
- レビュー: `review1234-xxx`
- ローカル作業: `wip-xxx`

worktree の作業ディレクトリ内からリポジトリ親を特定するコマンド:

```bash
REPO_ROOT=$(git rev-parse --git-common-dir | sed 's|/\.git$||')
```

## PR

### `pr-base` ブランチ (初回のみ作成)

リポジトリ親で実行する:

```bash
git branch pr-base origin/HEAD
TREE=$(git rev-parse pr-base^{tree})
COMMIT=$(git commit-tree "$TREE" -p pr-base -m "chore: PR番号取得用")
git update-ref refs/heads/pr-base "$COMMIT"
```

### 新規 PR

```bash
git fetch origin
git update-ref refs/heads/pr-base origin/HEAD
git push origin pr-base:{branch}
gh pr create --repo {owner}/{repo} --head {branch} --title "..." --body "..."
# 取得した PR 番号で worktree を作成
```

### wip → PR 昇格

`git branch -m` → `git push -u` → `gh pr create` → `git worktree move` の順に進める。

**注意**: `git worktree move` 後に cwd が消失するため、move 実行前に新パス (フルパス) を案内しておく。

### push 後

PR の URL を表示する。ブランチ名の数字は Issue 番号の可能性があるため `gh pr` で確認する。

## コミット

pre-commit フックで自動修正が入った場合は、差分を確認して問題なければ自動で amend する。
