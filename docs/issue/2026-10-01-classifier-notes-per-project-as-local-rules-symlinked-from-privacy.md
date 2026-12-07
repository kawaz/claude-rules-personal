---
title: auto mode classifier 向けのプロジェクト固有の環境説明の置き場と書式を rule 化する
status: open
category: design
created: 2026-10-01T13:35:35+09:00
last_read:
open_entered: 2026-10-01T13:35:35+09:00
wip_entered:
blocked_entered:
pending_entered:
discarded_entered:
resolved_entered:
discard_reason:
pending_reason:
close_reason:
blocked_by:
origin: llm-gateway
---

# auto mode classifier 向けのプロジェクト固有の環境説明の置き場と書式を rule 化する

## 概要

auto mode classifier 向けのプロジェクト固有の環境説明について、置き場と書式を rule 化する（2026-10-01 kawaz 合意、`llm-gateway` で最初の 1 本を運用開始）。数リポで効果を確認してから rule 本文を起こす。

## 背景

公式ドキュメント（`auto-mode-config` / `permission-modes`）によると、classifier は user settings の `autoMode`（project settings は読まない）と `CLAUDE.md`・`.claude/rules/` を読む。

- 面横断の設定（信頼リポ・secrets の置き場・XDG 配下の自作ツール）は `autoMode` に置く
- プロジェクト固有の設定は `.claude/rules/classifier.local.md` に置く

## 運用案

- 正本は `privacy-personal/classifier/classifier-<repo>.md` に置き、private リポで版管理する
- 各リポの `.claude/rules/classifier.local.md` は正本への相対 symlink とし、`.gitignore` に `.claude/rules/*.local.md` を追加する
- `classifier.local.md` を他用途に流用しない

## 書式案

- 冒頭 1 行で「classifier への環境説明であり、Claude の行動規範ではない」と宣言する
- 以下 `environment` / `allow` / `soft_deny` / `hard_deny` の見出しの下に箇条書きのみを記載する（散文禁止。各項目は settings の entries にそのまま移せる 1 文にする）
- 個別列挙より状況の包括記述を優先し、個別記述は名前で同一性を判定するものと deny に絞る
- `soft_deny` に「このファイルと settings の `autoMode` の編集には明示指示が要る」を含める

## 受け入れ条件

- [ ] 数リポで効果を確認する
- [ ] 置き場と書式を rule として起草する
