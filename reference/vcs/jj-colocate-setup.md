# jj colocate + 親ガード方式のセットアップと運用 (新標準)

## 適用範囲

対象は **`{repo}/main/.git` と `{repo}/main/.jj` が両方ディレクトリ**の colocate リポ。

- **colocate 化するのは自分のリポに限る**: パス上の owner と `origin` の owner が自分で、かつ remote が `origin` のみのリポを対象とする。他者リポの fork や clone は upstream の作法に合わせて git のまま運用する (`vcs-guide.sh` hook もこの条件で案内を出し分ける)。
- **`{repo}/main/` + 親ガードのレイアウトは `~/.local/share/repos/` 配下の規約**: それ以外の場所 (一時的にバージョン管理したい作業ディレクトリ等) では `main/` も親ガードも不要で、その場で `git init && git commit -m "Initial empty commit" --allow-empty && jj git init --colocate` を実行すればよい。
- **初期化の順序は厳守**: `git init` 直後に空 commit を挟まず `jj git init` すると `main` bookmark が作られない (後から立て直す手間が大きい)。workspace 名はどの順序でも `default` になるため、`repos/` 配下では `jj workspace rename main` でディレクトリ名と揃える。
- リポ直下に `.jj` があり `main/.git` が無い場合は旧方式のため、reference の `vcs/jj-bare-workspace-setup` に従う (本方式への入れ替え手順は下記「移行 (旧方式リポの入れ替え)」)。

## レイアウト

```mermaid
flowchart TD
    R["{repo}/ (親ディレクトリ)"]
    R --> G1[".git (通常ファイル: git 探索ガード)"]
    R --> G2[".jj/ (ディレクトリ + README.md: jj 探索ガード)"]
    R --> M["main/ (実体: .git/ + .jj/ colocate) — jj で操作"]
    R --> A["artifacts/ (生成物用恒久 ws: .gitignore='*') — jj で操作"]
    R --> W["{name}/ (恒久 ws: jj workspace add) — jj で操作"]
    R --> AG["agent-{id}/ (使い捨て git worktree) — git のみ"]
```

```text
{repo}/                # 例: ~/.local/share/repos/github.com/kawaz/foo/
  .git                 # ガード (通常ファイル。内容はガードである旨の説明文)
  .jj/                 # ガード (ディレクトリ。README.md で説明)
  main/                # 実体 (git + jj colocate)。main/.git も main/.jj もディレクトリ
  artifacts/           # 生成物の置き場 (最初の commit から生やした別枝、.gitignore は '*')
  <name>/              # 恒久 workspace (jj workspace add で作成。命名は従来規約)
  agent-<id>/          # isolation:"worktree" が hook 経由で作る使い捨て git worktree
```

- **ガードの形式は厳密に守る**: `.git` は**通常ファイル**でないと git が素通りし、`.jj` は**ディレクトリ**でないと jj が素通りする (逆にすると両方ガードとして機能しない)。実測では `{repo}/` 直下で git が `fatal: invalid gitfile format`、jj が `The repository appears broken or inaccessible` で双方停止し、`main/` 内は無傷。
- `agent-*` プレフィックスはサブエージェント用の使い捨て作業場 (WorktreeCreate hook が作成) を示す。自動削除はせず溜まったら手動で消す (`{repo}/agent-*` で機械判定できる)。

## 新規リポジトリ作成

リポ名・plugin 名には `claude` / `anthropic` 系の接頭辞を付けない (auto mode の classifier などに止められやすくなる)。扱う対象や機能を表す語で命名する。

```bash
mkdir -p "$REPO_PARENT/main" && cd "$REPO_PARENT/main"
# 空 commit を挟んでから jj git init (main bookmark が立つ)、workspace 名は main に rename
git init && git commit -m "Initial empty commit" --allow-empty && jj git init && jj workspace rename main
cd .. && echo "guard: 上位への .git 探索を止める (実体は main/)" > .git && mkdir .jj
echo "guard: 上位への .jj 探索を止める (実体は main/)" > .jj/README.md
```

続けて `artifacts` workspace を作成する (詳細は次節):

```bash
cd "$REPO_PARENT/main"
jj workspace add -r 'root()+ & ::main' ../artifacts
cd ../artifacts && printf '*\n' > .gitignore && jj file track --include-ignored .gitignore && jj commit -m "artifacts: 既定で追跡しない枝 (残す物だけ jj file track --include-ignored)" .gitignore
```

続けて `main/` 直下に VS Code の workspace ファイル `{repo}.local.code-workspace` を作成する (グローバル gitignore の `*.local.*` に一致するため追跡されない。リポに追跡させる workspace ファイルは作らない):

```json
{
  "folders": [
    { "name": "@main", "path": "." },
    { "name": "@artifacts", "path": "../artifacts" },
    { "name": "CONFIG", "path": "/Users/kawaz/.config/{app} XDG 置き場があれば実名に書き換える。無ければ無視されるので書き換え不要" },
    { "name": "DATA", "path": "/Users/kawaz/.local/share/{app}" },
    { "name": "STATE", "path": "/Users/kawaz/.local/state/{app}" },
    { "name": "rules-personal", "path": "/Users/kawaz/.local/share/repos/github.com/kawaz/claude-rules-personal/main" },
    { "name": "privacy-personal", "path": "/Users/kawaz/.local/share/repos/github.com/kawaz/privacy-personal/main" }
  ],
  "settings": {}
}
```

- 上記 7 行を全リポにそのまま書く。CONFIG / DATA / STATE は XDG 置き場を使わないリポでも消さない。
- 相対パスにするのは自リポの workspace (`.`、`../<name>`) のみ。それ以外 (XDG 置き場、rules / privacy、関連リポ) は絶対パスで書く (離れた場所を相対パスにすると参照先が分かりにくいため)。
- workspace ファイルでは環境変数が展開されないため、`$HOME` や `${XDG_*_HOME}` を使わず実パスを書く。
- 恒久 workspace を足したら `{ "name": "@<name>", "path": "../<name>" }`、一緒に開きたい関連リポがあれば `{ "name": "<repo>", "path": "<そのリポの main/ の絶対パス>" }` を追記する。

## artifacts workspace (ブラウザで見る生成物の置き場)

`{repo}/artifacts/` は、生成物を `artifacts-{owner}-{repo}.<host>.tmpspace.net` で閲覧するための workspace である。運用 (選択的追跡・URL 対応・sandbox の意味) は reference の `artifacts/workspace` にある。

既存リポへ追加する場合も「新規リポジトリ作成」の 3 行をそのまま使える (`root()+ & ::main` が `main` の最初の commit を指す。旧方式リポでは `root()` 直下に `default` workspace の空 `@` が居るため、`root()+` 単独だとマージ親になる)。同じ処理を reference の `artifacts/scripts/artifacts-setup` が冪等に実行できる (履歴の先頭が空 commit のリポでのみ作成)。

## 既存リポジトリの clone

```bash
mkdir -p "$REPO_PARENT" && git clone <url> "$REPO_PARENT/main"
cd "$REPO_PARENT/main"
# 既定ブランチは main とは限らない (master / develop 等) ため origin/HEAD から取得。workspace 名は main 固定
default_branch=$(git symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||')
jj git init && jj workspace rename main && jj bookmark track "$default_branch" --remote=origin
cd .. && echo "guard: 上位への .git 探索を止める (実体は main/)" > .git && mkdir .jj
echo "guard: 上位への .jj 探索を止める (実体は main/)" > .jj/README.md
```

**`jj bookmark track` を忘れないこと**: clone 後に `jj git init` した直後は `main@origin` が untracked 状態になる (jj 自身が hint を出す)。track することでローカル `main` が立ち `@git` / `@origin` と一致する (新規作成時と挙動が異なる)。

## 移行 (旧方式リポの入れ替え)

旧方式 (git bare + jj workspace) のリポは in-place 変換せず、**退避してから clone し直す**。

1. [ ] **remote (`origin` の URL) があることを確認**: `git --git-dir={repo}/.git config remote.origin.url`。URL が空のローカル専用リポは clone し直せないため本手順の対象外 (実測: 2026-08-21 の一括移行で URL 空のまま退避まで進み手動復元が必要になった)。
2. [ ] 全 workspace で未 push の変更や bookmark が無いことを確認 (`jj log -r 'remote_bookmarks()..'` が空、`jj status` が clean)。
3. [ ] 未 push があれば push または退避してから進む。
4. [ ] リポディレクトリごと `<repo>.old-bare-<date>` へ `mv` で退避する (削除しない。削除は kawaz の判断に委ねる)。
5. [ ] 上の「既存リポジトリの clone」手順で作り直す (`jj bookmark track` を忘れない)。
6. [ ] 動作確認: `{repo}/` 直下で `git status` と `jj st` が**双方エラーで止まる**こと、`main/` 内で双方正常に動くことを確認する。

そのリポを cwd にしている Claude セッション自身が移行を実行する場合 (cwd の消失回避、clone で戻らない追跡外ファイルの引き継ぎ、外部から参照される生成物の再生成) は [colocate-migrate-in-session](runbooks/colocate-migrate-in-session.md) を参照する。

## 作業場所の使い分け (最重要)

| 作業場所 | 作り方 | 中で使える VCS |
|---|---|---|
| `main/` | (実体) | **jj を使う** (git も動くが統合は jj で行う) |
| 恒久 workspace `<name>/` | `main/` 内から `jj workspace add ../<name>` | **jj を使う** (workspace も colocate なので git・gh も動作する) |
| 使い捨て `agent-<id>/` | WorktreeCreate hook (自動) | **git のみ** |
| 手動の git worktree | `git worktree add ../<name> -b <branch>` | **git のみ** |

- **恒久 workspace も colocate にする**: colocate な `main/` から `jj workspace add` で作った workspace は colocate として作成される (`.git` が `gitdir: ../main/.git/worktrees/<name>` を指すファイルになり、git の HEAD は detached。実測済み)。colocate でない workspace では `gh` や `git` が親ガードの `.git` に当たって止まるため、`jj git colocation status` が `not colocated` を返す workspace では、その中で `jj git colocation enable` を 1 回実行する (冪等で、既に colocate なら何もしない)。なお `jj workspace forget` は対応する git worktree の登録も同時に消す (実測済み)。
- **git worktree の中で jj を叩かない**: git worktree は `.jj` を持たないため jj がリポを見つけられずエラー停止する (親ガードにより `main/` への誤爆は起きないが作業不能)。worktree 内は git で作業・コミットする。
- **`main` への統合は jj で行う** (`jj bookmark set main -r <rev>` 等): jj 操作後の `main/` は git HEAD が detached になるため (実測済み) `git merge` は使えない。git worktree で作った branch のコミットは jj 側から change として見えるため、jj で `main` に取り込む。
- colocate 環境では jj bookmark と git branch が自動同期される (`jj bookmark set main` を実行すると `git branch` の `main` も同じコミットを指す。実測済み)。

## bookmark / PR / コミット操作 / 署名

VCS 操作の運用は旧方式と共通。

- **コミットは必ずパス指定**: `jj commit -m "msg" <files...>` (パスなしは他セッションの変更を巻き込む禁則。`push-workflow` rule 参照)。
- bookmark は自動移動しないため、push 前に `jj bookmark set <branch> -r @` を実行する。
- bookmark 命名: `feature/`・`refactor/`・`fix/`・`docs/` プレフィックス。
- PR 用の恒久 workspace は `main/` 内から `jj workspace add ../{PR番号}-{branch}` で作る。
- 署名は `signing.behavior = "drop"` + `git.sign-on-push = true` (push 時に未署名 mutable コミットをまとめて署名)。
- コミット操作の詳細は reference の `vcs/jj-commit-basics`・`vcs/jj-restructure`・`vcs/jj-recovery` を参照する。
