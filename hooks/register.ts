import type { On } from 'claude-code'
import { register as registerAskUserQuestionDeny } from './ask-user-question-deny'
import { register as registerThinkingGuard } from './thinking-guard'

export function register(on: On): void {
  registerThinkingGuard(on)
  registerAskUserQuestionDeny(on)
}
