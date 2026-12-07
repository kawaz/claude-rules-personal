import type { On } from 'claude-code'

// reference の docs-authoring/questions-registry が AskUserQuestion を禁じている。rule では使うセッションが残ったので mod で止める。
// tool.call は permission の判定 (tool.check・ダイアログ) を next(e) の内側に持つので、next を呼ばずに deny すれば判定にも回らない。
// main と subagent の呼び出しはどちらもここを通る (subagent は e.agentId 付き)。
export const DENY_REASON = 'AskUserQuestion は使用禁止 (タイムアウト無しで無限に待つ、リモートから答えられない、ユーザの入力中に割り込む)。判断が要る時はチャット本文で尋ねる'

export function register(on: On): void {
  on('tool.call', { tool: 'AskUserQuestion' }, () => ({ deny: DENY_REASON }))
}
