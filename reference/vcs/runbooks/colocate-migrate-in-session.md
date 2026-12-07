# 旧方式リポを colocate へ移す (セッション内実行・cwd を失わずに)

reference の `vcs/jj-colocate-setup` の「移行 (旧方式リポの入れ替え)」を、そのリポを cwd にしている Claude セッション自身が実行するための runbook (`jj-colocate-setup` から辿る)。

## 落とし穴

- **cwd の消失**: Bash ツールの cwd はリポの `main/` にある。そのまま `mv` すると cwd が退避先の inode に乗ったままになり、次のコマンド呼び出しで元のパスへ `cd` し直せない。先頭で `cd /private/tmp` して古い cwd から降り、**退避 → clone → 初期化 → 親ガード → 新 `main/` への `cd` を絶対パスだけで 1 回の Bash 呼び出しに `&&` で繋ぐ**。
- **clone で戻らないファイル**: 移行前に旧 `main/` で `git status --ignored --short | grep '^!!'` を実行し、追跡外で必要なファイル (`.envrc`、`*.local.code-workspace`、ローカル設定、外部から参照されるビルド成果物) を洗い出す。`.envrc` をコピーしても `direnv allow` は自分で実行せず kawaz に委ねる。
- **外部から参照される生成物**: launchd の unit、設定ファイルの `binary_path`、symlink などがリポ内の生成物を指している場合、移行直後はそのパスに実体が無い。起動中のプロセスは開いた inode で動き続けるが再起動は失敗するため、**再生成が終わるまで restart 系操作を止める**。
- **worker の停止**: worker (Agent tool) は cwd を `main/` に固定して起動するため、移行中は走らせない。実行中の worker があれば完了・commit・push を待つ。
- **旧方式の残骸 commit**: `jj log -r 'remote_bookmarks()..'` に、使い捨て agent workspace の空 commit やメタ JSON だけを持つ `default` workspace の commit が残っていることがある。中身を確認して価値が無ければ退避先に残したままでよい (退避ディレクトリは削除せず kawaz の判断に委ねる)。

## 手順

```bash
# 0. 前提確認 (旧 main/ で実行)
jj log -r 'remote_bookmarks()..' --no-graph -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"'  # 価値のある未 push が無いこと
jj workspace list
git --git-dir=../.git config remote.origin.url                                 # origin が無ければ対象外
git status --ignored --short | grep '^!!' | grep -v '^!! target/'              # clone で戻らないものの洗い出し

# 1. ワンショット移行 (絶対パスのみ。古い inode から降りて始め、新 main/ に cd して終える)
REPO=/Users/kawaz/.local/share/repos/github.com/<owner>/<repo>; OLD=$REPO.old-bare-$(date +%Y%m%d)
cd /private/tmp && mv "$REPO" "$OLD" && mkdir -p "$REPO" \
  && git clone -q <origin url> "$REPO/main" \
  && cd "$REPO/main" && jj git init >/dev/null && jj workspace rename main && jj bookmark track main --remote=origin \
  && cd "$REPO" && echo "guard: 上位への .git 探索を止める (実体は main/)" > .git && mkdir .jj \
  && echo "guard: 上位への .jj 探索を止める (実体は main/)" > .jj/README.md \
  && cp "$OLD/main/<repo>.local.code-workspace" "$REPO/main/" \
  && cd "$REPO/main" && pwd -P && jj st

# 2. ガード確認 (双方エラーで止まること) と外部参照生成物の再生成
(cd "$REPO" && git status; jj st)          # fatal: invalid gitfile format / The repository appears broken or inaccessible
cargo build --release ...                  # binary_path 等が指す実体を作り直してから restart 系を再開
```

既定ブランチが `main` でないリポは、`jj-colocate-setup` の「既存リポジトリの clone」手順どおり `origin/HEAD` からブランチ名を取得して `jj bookmark track` する。

## 実績

- 2026-09-17 `kawaz/llm-gateway`: 未 push は agent workspace の空 commit と `default` の worktree メタのみ。`*.local.code-workspace` をコピーし、`target/release` を再ビルドしてから unstable unit を restart。cwd の消失なし。
