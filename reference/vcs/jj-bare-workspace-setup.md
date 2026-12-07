# jj bare + workspace 方式のセットアップと運用 (旧方式)

適用: リポ直下に `.jj` が実体としてあり、`main/.git` が無いリポ。`{repo}/main/.git` がディレクトリ (colocate) なら reference の `vcs/jj-colocate-setup` (新標準)、`.jj` も無いリポは reference の `vcs/git-worktree-setup` に従う。

**新規リポジトリは本方式で作らない** (新標準の `jj-colocate-setup` を使う)。ここは既存の bare + jj workspace 方式リポを扱うための手順。

## 用語対応 (git → jj)

| git 用語 | jj 用語 |
|---|---|
| branch | bookmark |
| worktree | workspace |

方式名: git bare + worktree 方式 (git 専用リポ) / git bare + jj workspace 方式 (本方式)。

## ディレクトリ構成

適用対象は、本方式で作られた `github.com/<owner>/*` のリポジトリ。

```text
~/.local/share/repos/{host}/{org-user}/{repo}/
  .git/          # git bare repository
  .jj/           # jj 実体 (default@ workspace)
  ./             # default@ workspace
  {main}/        # メインワークスペース
  {workspace}/   # 追加ワークスペース
  .envrc         # (任意) direnv で workspace 横断の環境変数管理
```

リポ直下に `.git` (bare) と `.jj` を置く利点:

- 上位ディレクトリへの `.git` / `.jj` 探索を打ち止めでき、上位リポへの誤操作を防げる。
- リポ直下から直接 `jj workspace add` を実行できる。
- git が bare のため、リポ直下では作業ツリーとして機能しない。

## セットアップ

`jj git init` 直後に `jj new -r 'root()'` で `default` workspace の working copy を空にしておく。`default` workspace の `.jj` はリポ直下で上位リポへの誤操作を防ぐガードになるため削除してはならない。

### 新規リポジトリ作成

```bash
(cd "$REPO_PARENT" && git init --bare .git && jj git init --git-repo .git && jj commit -m "Initial empty commit" && jj workspace add main)
```

### 既存リポジトリの clone

```bash
(cd "$REPO_PARENT" && git clone --bare <url> .git && git --git-dir=.git config --add remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' && git --git-dir=.git config remote.origin.tagOpt --tags && jj git init --git-repo .git && jj workspace add {main} && jj new -r 'root()')
```

**`tagOpt --tags` を入れる理由**: `jj git fetch` は内部で git の fetch refspec と `tagOpt` を参照する。標準の `+refs/heads/*:...` だけでは**tag が自動取得されない** (jj 0.41 で確認。下記トラブルシューティング参照)。bare git に `tagOpt` を設定しておけば、`jj git fetch` 1 回で tag も取得される。

### fork して clone

他者リポジトリを fork してからセットアップする場合:

```bash
gh repo fork {owner}/{repo} --clone=false
(cd "$REPO_PARENT" && git clone --bare https://github.com/{user}/{repo}.git .git && git --git-dir=.git config --add remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*' && git --git-dir=.git config remote.origin.tagOpt --tags && jj git init --git-repo .git && jj new -r 'root()' && jj workspace add {main})
jj -R "$REPO_PARENT/{main}" git remote add upstream https://github.com/{owner}/{repo}.git
jj -R "$REPO_PARENT/{main}" git fetch --remote upstream
```

### colocate 方式 (本方式では使用しない)

```bash
jj git clone <url> "$REPO_PARENT/{main-branch}"
```

jj 側の制限として `--git-repo` と `--colocate` は併用できないため、本方式とは両立しない (colocate を使うリポは reference の `vcs/jj-colocate-setup` が正本)。

## ワークスペース

### 作成

```bash
# repo 直下 (default workspace) から
jj workspace add {name}
# 子ワークスペース内から
jj workspace add ../{name}
```

- 命名規約: `{pr_iss_no}-feature-xxx`、`review1234-xxx`、`wip-xxx`。
- 作成後はフルパスを省略せず報告する。

### 削除

```bash
jj workspace forget {name}
rm -rf "$REPO_PARENT/{name}"
```

## bookmark

- 命名規約: `feature/`・`refactor/`・`fix/`・`docs/` プレフィックス。
- bookmark は自動移動しないため、push 前に明示的に設定する:

```bash
jj bookmark set feature/xxx -r @
```

## PR

### 新規 PR

メインワークスペースで実行し、PR 番号を先に取得してワークスペース名に使う:

```bash
# 現在の位置にタグを付ける (後で戻れるようにする)
cur_tag="cur_tag.$(date +%s).$$"
jj tag set "$cur_tag"
# PR 番号取得用の空コミットを作る
jj git fetch
jj new main@origin -m "chore: PR番号取得用空コミット"
jj bookmark set {branch}
jj git push --bookmark {branch}
gh pr create --head {branch} --title "..." --body "..."
# PR 番号でワークスペース作成
jj workspace add ../{PR番号}-{branch}
# @ を元コミットへ戻す
jj new main@origin
jj tag delete "$cur_tag"
```

### wip → PR 昇格

```bash
jj bookmark set {branch} -r @
jj git push
gh pr create --head {branch} --title "..." --body "..."
# PR 番号確定後にディレクトリ名を変更
mv "$REPO_PARENT/wip-xxx" "$REPO_PARENT/{PR番号}-{branch}"
jj -R "$REPO_PARENT/{PR番号}-{branch}" workspace update-stale
```

**`mv` 前に新パス (フルパス) を案内する**。`mv` 後はカレントディレクトリを失い、エージェントが稼働できなくなるため。

### push 後と作業後の push

- push 後は PR の URL を表示する。ブランチ名の数字は Issue 番号の可能性があるため `gh pr` で確認する。
- bookmark は自動移動しないため、作業後の push 前に必ず更新する:

```bash
jj bookmark set {branch} -r @
jj git push
```

## コミット操作と署名

- jj では作業中の状態も常にコミットであり、uncommitted 状態は存在しない。
- **基本フローは `jj commit -m "msg" <files...>` でパス指定して確定する**。パスなしの `jj commit -m "msg"` は他セッション (別 workspace や別 Claude) が `@` に追加した未認識ファイルを巻き込むため**禁則** (詳細は reference の `vcs/jj-commit-basics`)。
- 修正を親へ吸収する場合は `jj squash` を使う。
- bookmark を末端に追随させながら部分コミットしたい時のみ `jj split -m "msg" <files...>` を選ぶ (`commit` と異なり bookmark が `@` の remaining 側へ前進する。詳細は reference の `vcs/jj-commit-basics` の commit vs split 節)。
- 署名は `signing.behavior = "drop"` + `git.sign-on-push = true` で運用する。commit / rebase / squash 時は署名せず (1Password 不要)、`jj git push` 時に未署名の mutable コミットをまとめて署名する。

## データ保護と bookmark 運用

push していない change はローカルにしか存在せず、PC 故障で失われる。

| bookmark | 用途 | force push | 保護方針 |
|---|---|---|---|
| `wip-*` | 個人作業中 | 自由 | 定期的に push |
| PR branch | レビュー用 | 前提 (amend / rebase が日常) | 単一オーナー |
| `main` 等 | 共有 | しない | PR 経由のみ |
| 共有 branch | 複数人作業 | jj が bookmark conflict を検出 | fetch → 解消 → push |

作業中の change ツリー先頭には `wip-*` bookmark を付けて適宜 push する:

```bash
jj bookmark set wip-xxx -r @
jj git push --bookmark wip-xxx
```

PR 昇格時は `wip-*` を削除し、正式な bookmark に切り替える:

```bash
jj bookmark delete wip-xxx
jj bookmark set feature/xxx -r @
jj git push
```

jj はローカルとリモートの双方で bookmark が動いていた場合に bookmark conflict を検出して push を拒否するため、git の `--force` のように知らずに上書きするリスクがない。

## トラブルシューティング

### "stale info" エラーで push が拒否される

本方式のセットアップ直後や `git clone --bare` 後に発生しやすい。git bare リポジトリの fetch refspec にブランチ用設定が不足していることが原因。

```bash
# 原因確認: refs/heads 用の refspec があるか
git --git-dir="$REPO_PARENT/.git" config --get-all remote.origin.fetch

# ブランチ用 refspec が無ければ追加
git --git-dir="$REPO_PARENT/.git" config --add remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'

# git fetch → jj fetch → push
git --git-dir="$REPO_PARENT/.git" fetch origin
jj git fetch
jj bookmark track {bookmark} --remote=origin  # untracked の場合
jj git export                                 # jj の状態を git へ反映
jj git push --bookmark {bookmark}
```

### tag が jj 側に見えない (`jj git fetch` 後も古い tag のまま)

`jj git fetch` は内部で git の `remote.<name>.tagOpt` と fetch refspec を読む。標準の `+refs/heads/*:...` だけでは **tag が自動取得されない** (jj 0.41 で確認、git の `fetch` と同じ挙動)。`bump-semver` の `vcs:latest-tag()` など、jj 経由で最新 tag を参照する処理が古い tag を返す現象として現れる。

**恒久対処** (新規 clone 時に設定、「既存リポジトリの clone」節参照):

```bash
git --git-dir="$REPO_PARENT/.git" config remote.origin.tagOpt --tags
```

設定後は `jj git fetch` 1 回で tag も取得され、jj op log にも記録される。

**未設定の既存環境での応急対処**:

```bash
# (a) bare git で直接 fetch --tags してから jj 側へ取り込む
git --git-dir="$REPO_PARENT/.git" fetch --tags origin
jj git import   # bare git の変更 (tag を含む) を jj へ反映

# (b) または tagOpt を設定してから jj git fetch
git --git-dir="$REPO_PARENT/.git" config remote.origin.tagOpt --tags
jj git fetch
```

- `jj git import` は外部 git で起きた変更を jj 側へ取り込む公式コマンド (colocate off で必要、colocate on では毎コマンド自動実行)。tag は immutable のため bookmark conflict や自動 rebase は起きず、副作用は op log エントリ追加のみで安全。
- `jj git export` は逆向き (jj → git、bookmark 等の反映用) であり、tag fetch には**使わない**。
