# 委譲・オーケストレーション

サブエージェントに何を誰へ渡すか、どの順序で進めるか、統括としてどう立て直すかをまとめる。

- [model-effort-matrix](model-effort-matrix.md) — 課題の性質から agent を選ぶ表、各社モデルの tier、tier 分担の禁則、委譲プロンプトに入れるもの (検証の実出力) と足さないもの (信頼して任せる)。
  worker 選定, サブエージェント委譲, model と effort, subagent_type, tier 分担, tier 表, 委譲プロンプト, 完了報告, 検証の実出力, 分割して渡す, 丸ごと渡す, 先回り, 過保護, 任せる
- [context-budget](context-budget.md) — 経路ごとの実効入力余地と見積り式、未知モデル ID の window、codex へ大入力を渡す `~/.claude-bare` 経路。
  context が足りない, Prompt is too long, contextWindow, max_tokens 32000, effortLevel が効かない, modelSettings, CLAUDE_CODE_EFFORT_LEVEL, alias は未知モデル, CLAUDE_CODE_DISABLE_1M_CONTEXT, 残量表示が合わない, 実効余地, 見積り, 272K 超, 割増料金, claude-bare, codex 大入力, disallowedTools, prompt.md
- [orchestration-phases](orchestration-phases.md) — Phase 0-4 の実行順序制御、適用ゲート、常時 rules との分担。
  Phase 0, 完了条件, 検証方法, やらないこと, リスク順分解, 実行ループ, 全体検証
- [main-role-playbook](main-role-playbook.md) — 統括の 5 責務、立て直しの型、codex 委譲時のルール、セッション開始時チェックリスト。
  統括の立て直し, worker 起草の drift, 逐条監査, 自律進行, QUESTIONS.md, セッション開始チェック
