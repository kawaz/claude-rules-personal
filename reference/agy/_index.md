# agy (Antigravity CLI)

- [headless](headless.md) — `agy -p` と stream-json による非対話実行のモデル指定、出力形式、会話継続、中断、同時オープン禁止、キャッシュ寿命、失敗判定、ログ。
  agy, Antigravity, Gemini, carbon, neon, agy -p, --output-format json, stream-json, --input-format, json-schema, structured_output, --conversation, conversation_id, not found, 中断, abort, SIGINT, SIGTERM, interrupted, 同時に開く, cache_read_tokens, cache の TTL, no output produced, Individual quota reached, 429, print timeout, DEADLINE_EXCEEDED, Please sign in
- [permissions](permissions.md) — 実行モードごとの許可範囲、`--settings` による個別コマンド許可、`--sandbox` の制約、書き込み範囲の隔離と入力保護。
  accept-edits, --mode plan, --mode auto is not available, --dangerously-skip-permissions, --settings, command(, permissions.allow, --sandbox, sandbox-exec, execvp, Operation not permitted, proceed-in-sandbox, --add-dir, コンテナ
- [agents](agents.md) — カスタム agent 定義 (`.agents/agents/` と frontmatter の `tools`)、`--agent`、組み込み subagent、`run_workflow`、`agy acp`、`--remote-agent`。
  --agent, unknown agent, agy agents, .agents/agents, frontmatter, tools, run_command, commandExecutionPolicy, invoke_subagent, research, run_workflow, RunWorkflow, CancelCascadeInvocation, acp, --remote-agent
- [from-claude-code](from-claude-code.md) — Claude Code セッションから agy を呼び出す用途と、classifier を回避する固定コマンド実行ラッパ (`scripts/exp-run.sh`)。
  Claude Code から agy, Blocked by fast classifier, 完全一致 allow, 固定コマンド, exp-run.sh, agy-exp, 実験, 別の系統のモデル, セカンドオピニオン
