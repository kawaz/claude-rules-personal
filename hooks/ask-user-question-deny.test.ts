import { describe, expect, test } from 'claude-code/testing'

const DENY_REASON = 'AskUserQuestion は使用禁止 (タイムアウト無しで無限に待つ、リモートから答えられない、ユーザの入力中に割り込む)。判断が要る時はチャット本文で尋ねる'

const QUESTIONS = [{
  question: 'どちらにしますか?',
  header: '選択',
  multiSelect: false,
  options: [{ label: 'A', description: 'A にする' }, { label: 'B', description: 'B にする' }],
}]

describe('AskUserQuestion deny', () => {
  test('denies a main call with the reason, without reaching the tool', async ($, on) => {
    let reached = false
    on('tool.call', { tool: 'AskUserQuestion' }, () => {
      reached = true
      return { result: { questions: QUESTIONS, answers: {} } }
    })

    const called = await $.tool.call({ tool: 'AskUserQuestion', questions: QUESTIONS })
    expect(called.deny).toEqual(DENY_REASON)
    expect(reached).toEqual(false)
  })

  test('denies a subagent call too', async ($, on) => {
    let reached = false
    on('tool.call', { tool: 'AskUserQuestion' }, () => {
      reached = true
      return { result: { questions: QUESTIONS, answers: {} } }
    })

    const called = await $.tool.call({ tool: 'AskUserQuestion', questions: QUESTIONS, agentId: 'subagent-1' })
    expect(called.deny).toEqual(DENY_REASON)
    expect(reached).toEqual(false)
  })

  test('lets other tools through', async ($, on) => {
    on('tool.call', { tool: 'Bash' }, () => ({ result: { stdout: 'ok', stderr: '', interrupted: false } }))

    const called = await $.tool.call({ tool: 'Bash', command: 'echo ok', description: 'echo' })
    expect(called.deny).toEqual(undefined)
    expect(called.result).toEqual({ stdout: 'ok', stderr: '', interrupted: false })
  })
})
