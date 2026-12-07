#!/usr/bin/env bash
# WorktreeCreate hook — worktree をパス規約 ({repo}/{name}/) に沿って作成する。
#
# WorktreeCreate の入出力仕様:
#   - stdin : {"cwd": "<元リポの絶対パス>", "name": "agent-<id>", ...}
#   - stdout: 作成済みディレクトリの絶対パスを生文字列で出力 (JSON ではない)
#   - hook 側でディレクトリを作成する必要がある。パスを返さないと既定動作へ
#     フォールバックせず、worktree 作成自体が失敗する
#   - 途中失敗しても副作用は巻き戻らないため冪等に作る
#
# そのためどの経路でも必ずパスを 1 つ返す。規約パスが使えない構成や作成失敗時は
# 既定の .claude/worktrees/<name> にフォールバックし、worktree 作成を止めない。
set -uo pipefail

# PATH 上の `git` が jj-worktree shim (~/.cache/jj-worktree/bin/git) の場合、
# `git worktree add` が .git を持たない jj workspace を作ってしまい
# isolation:"worktree" の git 検証で拒否される。また `--porcelain` 非対応で
# 冪等チェックも効かなくなるため、素の git を呼ぶ wrapper 経由に統一する。
git_() { JJ_WORKTREE_DISABLED=1 git "$@"; }

payload=$(cat)
cwd=$(printf '%s' "$payload" | jq -r '.cwd // empty')
name=$(printf '%s' "$payload" | jq -r '.name // empty')

[ -n "$cwd" ] && [ -d "$cwd" ] || exit 1
[ -n "$name" ] || exit 1
case "$name" in */*|..*) exit 1 ;; esac   # パス区切りや .. 始まりの name を拒否

fallback="$cwd/.claude/worktrees/$name"

# 規約パスを適用するのは検証済みの構成に完全一致する場合のみ。
# 1 つでも条件を満たさない場合は既定の .claude/worktrees へフォールバックする。
#
#   a. $cwd/.git がディレクトリ (git worktree 内は .git がファイルのため除外)
#   b. $cwd/.jj がディレクトリ (jj colocate 構成)
#   c. 親ディレクトリに .git が存在しないか通常ファイル (ガードファイル)
#      親に .git ディレクトリがある場合は別リポ内への作成を防ぐため除外
#   d. 親ディレクトリ名が origin のリポ名と一致 ({repo}/{workspace} レイアウト)
parent=$(dirname "$cwd")
is_convention_layout() {
  [ -d "$cwd/.git" ] || return 1
  [ -d "$cwd/.jj" ] || return 1
  [ ! -e "$parent/.git" ] || [ -f "$parent/.git" ] || return 1
  local origin repo
  origin=$(git_ -C "$cwd" remote get-url origin 2>/dev/null) || return 1
  [ -n "$origin" ] || return 1
  repo=$(basename "${origin%.git}")
  [ "$(basename "$parent")" = "$repo" ]
}

if is_convention_layout; then
  target="$parent/$name"
else
  target="$fallback"
fi

# 既に worktree として登録済みならそのまま返す (冪等性確保・前回途中失敗のリカバリ)
if git_ -C "$cwd" worktree list --porcelain 2>/dev/null |
     grep -qxF "worktree $target"; then
  printf '%s\n' "$target"
  exit 0
fi

branch="worktree-$name"
add() {
  local path=$1
  mkdir -p "$(dirname "$path")" || return 1
  if git_ -C "$cwd" show-ref --verify --quiet "refs/heads/$branch"; then
    git_ -C "$cwd" worktree add "$path" "$branch" >/dev/null 2>&1
  else
    git_ -C "$cwd" worktree add -b "$branch" "$path" >/dev/null 2>&1
  fi || return 1
  # .git を持たないディレクトリは isolation:"worktree" に拒否されるため、作成後に存在を検証する
  [ -e "$path/.git" ]
}

if add "$target"; then
  printf '%s\n' "$target"
  exit 0
fi

# 規約パスでの作成に失敗した場合のみ既定の場所へフォールバック
if [ "$target" != "$fallback" ] && add "$fallback"; then
  echo "worktree-create-path: 規約パス ($target) に作れなかったので既定の場所に作成しました" >&2
  printf '%s\n' "$fallback"
  exit 0
fi

echo "worktree-create-path: worktree を作成できませんでした (target=$target)" >&2
exit 1
