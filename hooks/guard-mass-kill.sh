#!/usr/bin/env bash
# PreToolUse(Bash) hook: パターン一致で複数プロセスを終了させるコマンドを拒否する。
# 個別 PID を指定する `kill <pid>` は許可する。
#
# 背景: `pkill -f <部分文字列>` や `kill $(pgrep ...)` は別セッションの常駐プロセス
# (ccmsg subscribe 等) まで巻き込む事故が起きるため、hook で機械的にブロックする。
#
# 判定対象はコマンド位置 (行頭、区切り文字 `;` `|` `&&` `||` `(` `{` `$(` バッククォートの直後、
# および sudo / env / exec / nohup / time / command の後続) のみ。
# コミットメッセージや echo の引数、grep パターン内の文字列は誤検知しない。
#
# 拒否: pkill / killall / xargs kill / kill ... $(pgrep|pidof|lsof|ps ...) (バッククォート含む)
# 許可: kill <pid> / kill -TERM <pid> / kill %1 / kill $(cat pidfile)
cmd=$(jq -r '.tool_input.command // ""')
sp='[[:space:]]'
# コマンド位置: 区切りの直後 + 前置コマンドの列
pos="(^|[;&|(\`{]|\\\$\\()$sp*((sudo|command|exec|nohup|time|env)$sp+)*"
w='[^A-Za-z0-9_./-]'
re="${pos}(pkill|killall)([^A-Za-z0-9_.-]|\$)|${pos}xargs$sp+(-[^[:space:]]+$sp+)*kill([^A-Za-z0-9_.-]|\$)|${pos}kill$sp+(-[^[:space:]]+$sp+)*(\\\$\\(|\`)$sp*(pgrep|pidof|lsof|ps)($w|\$)"
if printf '%s' "$cmd" | grep -Eq "$re"; then
  jq -n '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:"Pattern-based kill is not allowed. Use `kill <pid>` with a known pid."}}'
fi
exit 0
