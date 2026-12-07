import type { On } from 'claude-code'

// AskUserQuestion の使用禁止 (reference/docs-authoring/questions-registry.md) を mod で機械的に強制する。
// tool.call は permission 判定 (tool.check・確認ダイアログ) を next(e) 内で実行するため、next を呼ばずに deny すれば判定にも回らない。
// main と subagent の呼び出しはどちらもここを通る (subagent は e.agentId 付き)。
export const DENY_REASON = 'AskUserQuestion は使用禁止 (タイムアウト無しで無限に待つ、リモートから答えられない、ユーザの入力中に割り込む)。判断が要る時はチャット本文で尋ねる'

export function register(on: On): void {
  on('tool.call', { tool: 'AskUserQuestion' }, () => ({ deny: DENY_REASON }))
}
