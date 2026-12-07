#!/bin/bash
# agy の実験を毎回同じ固定コマンド文字列で実行するためのラッパ (引数なし)。
# 入力: $TMPDIR/agy-exp/cmd。1 行が agy の引数列 1 回分 (bash 配列として解釈)。
#   行頭に `@stdin=<ファイル名> ` を付けると $TMPDIR/agy-exp/<ファイル名> を標準入力に渡す。
#   作業ディレクトリは $TMPDIR/agy-exp/work/。$U は実行ごとに生成される小文字 UUID。
# 出力: $TMPDIR/agy-exp/out.txt (標準出力にも同じ内容を出力)
set -u
: "${TMPDIR:?TMPDIR is not set}"
here="${TMPDIR%/}/agy-exp"
work="$here/work"
mkdir -p "$work"
U=$(uuidgen | tr 'A-Z' 'a-z')
export U
{
  echo "U=$U"
  while IFS= read -r line || [ -n "$line" ]; do
    [ -z "$line" ] && continue
    stdin=/dev/null
    if [[ "$line" =~ ^@stdin=([^ ]+)\ (.*)$ ]]; then
      stdin="$here/${BASH_REMATCH[1]}"
      line="${BASH_REMATCH[2]}"
    fi
    echo "### agy $line  (stdin=$stdin)"
    eval "args=($line)"
    (cd "$work" && timeout 200 agy "${args[@]}" < "$stdin" 2>&1)
    echo "### exit=$?"
  done < "$here/cmd"
  echo "### files in work:"; ls -A "$work"
} > "$here/out.txt" 2>&1
cat "$here/out.txt"
