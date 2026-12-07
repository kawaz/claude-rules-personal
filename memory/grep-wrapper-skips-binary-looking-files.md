# `grep` ラッパはバイナリ判定のファイルを無言で飛ばす

Claude Code の Bash では `grep` が ugrep のラッパ (`-G --ignore-files --hidden -I`) で shadow されている。`-I` により NUL バイトを 1 つでも含むファイルはバイナリ扱いで**無言スキップ**され、`grep -c` は何も出さず exit 1、`grep -rl` の一覧からも消える (文字列リテラルに生の NUL を埋めたソースファイルが `file` で `data` 扱いになる実例あり)。

- 「該当なし」と結論する前に `file <path>` と `command grep` で裏を取る (特に `-r` の結果で「実装が無い」と主張する時)
- ソースコードに生 NUL を埋めず `\0` でエスケープする (見つけたら直す)
- `--ignore-files` により `.gitignore` 対象も除外されるため、生成物や ignore 済みファイルを探す時は `command grep` を使う
