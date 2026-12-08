---
title: "業務固有名詞サニタイズの機械判定 hook 化 (claude-sanitize-guard) 設計案"
status: open
category: design
created: 2026-07-03T14:06:03+09:00
origin: "エコシステム横断監査 (2026-07-03)"
---

# 業務固有名詞サニタイズの機械判定 hook 化 (claude-sanitize-guard) 設計案

## 保留の理由

- SH-Q1 裁定 (2026-07-29, kawaz) = c: 保留継続。warn-only の補助機構で緊急性がないため、`gh-issue-guard` の運用実績（false positive の傾向）を見てから同型構成で設計を再検討する。
- kawaz 指示 (2026-09-23): 一旦保留。`sandbox-jev` の `docs-lint`（work-identifier と visibility 軸の機械検査）が同領域を覆うため、その方向性検討の結果に従属させる。

## 概要

`[[sanitize-work-identifiers]]`（`for-all/rules/`）による業務固有名詞の流出防止が、現状は AI（Claude）の注意力頼みになっている。各 overlay の `identifiers-*.md` に単語リストは定義済みだが、遵守が都度の文章ルールに委ねられており、エコシステム全体で最弱リンクになっている。

これを hook 化し、少なくとも単語境界マッチを機械判定へ落とす新規 plugin の設計案をまとめる。

## 背景

2026-07-03 に実施したエコシステム横断監査（3 subagent で `claude-rules-personal` と各 overlay の rule 群を横断調査）に由来する。監査の中で「sanitize 系ルールは文章ベースのみで、違反しても機械的に検知されない」という構造的弱点が明らかになった。

## 設計案

### 対象 hook

**PreToolUse hook**（`Write` / `Edit` / commit 系 Bash コマンド）で書き込み内容を突合する。

### 判定ロジック

- `CLAUDE_CONFIG_DIR` 配下に各 overlay から注入された `identifiers-*.md` をパースし、単語リストを抽出する。
- 書き込み内容（`Write` / `Edit` の新規内容、commit 系 Bash の diff 相当）と **単語境界マッチ** で突合する。
- 機械判定の対象は **単語境界マッチのみ** とする。文脈判断が必要なカテゴリ（`identifiers-*.md` の「業務カテゴリ」節にある金融業務関連・学校教育関連など）は機械判定できないため、引き続き各 `identifiers-*.md` の判断例ルールに委ねる。

### 検出時の挙動

**block ではなく warn + 確認誘導** とする。`identifiers-*.md` 自体が明記している通り、一般名詞との衝突（例: "party" が集まり・パーティーの意味で使われるケース）があり、機械的な単語マッチでは誤検知が避けられない。block にすると誤検知時に正当な作業が止まるため、warn 止まりを基本とする（仮説。設計レビューで確定する）。

### 構成テンプレート

1-hook plugin である `claude-bash-safety` の構成（ディレクトリ構造・hook 登録・設定ファイル読み込みパターン）を参考にする。

### 新規リポ名案

`claude-sanitize-guard`（kawaz 個人 OSS、`kawaz/claude-sanitize-guard` を想定）。

## 受け入れ条件

- [ ] kawaz の設計レビューを経て、実装可否と設計詳細が確定している
- [ ] （実装する場合）`identifiers-*.md` の単語リストパースと単語境界マッチが各 overlay（personal / 各業務 overlay）で動作する
- [ ] （実装する場合）誤検知時の warn 表示に該当理由が明示され、続行・修正の確認誘導が機能する

## TODO

- [ ] kawaz に設計レビューを依頼する（実装着手前に必須）
