---
title: "docs-structure skill の runbook 命名規則と実態の乖離"
status: discarded
category: tech-memo
created: 2026-06-18T13:31:45+09:00
last_read:
open_entered: 2026-06-18T13:31:45+09:00
wip_entered:
blocked_entered:
pending_entered:
discarded_entered: 2026-07-28T23:03:11+09:00
resolved_entered:
discard_reason: ["RN-Q1 裁定 (2026-07-28, kawaz) = c: 現状維持で乖離を許容 (「気にしない方向で」)。規約側修正も実態側リネームも行わない"]
pending_reason:
close_reason:
blocked_by:
origin:
---

# docs-structure skill の runbook 命名規則と実態の乖離

## 観測 (フラグまで)

`for-me/skills/docs-structure/SKILL.md` は `docs/runbooks/<f>` を以下のように定義している:

> サブディレクトリ内のファイル名は原則 `YYYY-MM-DD-<slug>.md`
> - 例外: `decisions/DR-NNNN-title.md`、`design/<topic>-<sub>.md`

runbook には例外規定がなく、`YYYY-MM-DD-<slug>.md` を強制しているように読める。

一方、`~/.local/share/repos/github.com/kawaz/*/main/docs/runbooks/` の実態 (2026-06-18 時点):

| リポ | runbook ファイル名 | 命名 |
|---|---|---|
| bump-semver | `justfile-pattern-audit.md` | date-less |
| cmux-msg | `spawn-troubleshooting.md` | date-less |
| authsock-warden | `release-notarization-403.md` | date-less |
| cache-warden | `apple-signing-secrets-setup.md` 他 3 件 | date-less |
| claude-plugin-reference | `cc-version-maintenance.md` | date-less |
| claude-rules-personal | `2026-05-21-external-skill-setup.md` | `YYYY-MM-DD-` |
| hyoui | `2026-05-27-child-orphan-detection.md` | `YYYY-MM-DD-` |

主流は **date-less (`<topic>.md`)** (6 リポ / 8 件中) で、`YYYY-MM-DD-` 付きは 2 リポのみ。

## 議論材料 (判断材料、結論ではない)

runbook の性質から見ると:

- **runbook**: 最新の運用手順 (同 topic 内で常に live)
- **journal / findings**: 時系列の生記録・確定事実 (日付が意味を持つ)

この性質差を踏まえると、runbook に日付プレフィックスを付けると以下のトレードオフがある:

- 同 topic の旧 runbook が日付付きで残ると最新を探す認知負荷が 1 段増え、古い手順を誤参照するリスクがある
- 一方で「いつから運用されている手順か」がファイル名から読める利点もある

主流派 (date-less) は前者を、少数派 (date 付き) は後者を重視している可能性がある。

## 一次資料

- skill 本体: `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/for-me/skills/docs-structure/SKILL.md` (「命名規則」節と「ディレクトリ構造」節の `runbooks/<f>` 行)
- 実態: `find ~/.local/share/repos/github.com/kawaz/*/main/docs/runbooks -type f -name '*.md'`

## 想定アクション (一案、判断は kawaz)

- A. **skill を実態に追従**: `runbooks/<topic>.md` (date-less) を許容と明記し、`YYYY-MM-DD-` 付きを別例外として残す
- B. **少数派 2 リポを skill に追従**: `claude-rules-personal/docs/runbooks/2026-05-21-external-skill-setup.md` 等を `<topic>.md` にリネームする
- C. **両許容を明文化**: 「topic 不変なら date-less、再作成が予想されるなら date 付き」等の判断指針を skill に追加する

判断は kawaz に委ねる。私 (cmux-msg セッション) からは「主流が date-less である」事実までを報告する。

## 発端

`kawaz/claude-plugin-reference` で `docs-structure` 準拠見直しを行った際、`cc-version-maintenance.md` (date-less) が skill 規約に違反するように見える一方、主流リポ群とは整合していることを発見した。skill 側を実態に追従させるのが筋と判断した (cmux-msg セッション、2026-06-18)。

## 関連

- `for-me/skills/docs-structure/SKILL.md`
- `for-all/rules/dogfooding-feedback-upstream.md` (本 issue のスタンス: フラグと一次資料の提示に留め、断定しない)
