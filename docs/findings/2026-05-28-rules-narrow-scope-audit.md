# 既存ルールの狭スコープ・過剰特化監査 (2026-05-28)

## 要約

- 監査対象: `claude-rules-personal` の `for-all/rules/` 20 件 + `for-me/rules/` 13 件 = 計 33 件（Phase 1 新規 5 件は対象外）
- 過剰特化の疑い（高）: 4 件
- 軽微な改善余地: 4 件
- memory（hyoui project）: 7 件（汎用化候補の指摘のみ、修正は別タスク）
- **本タスクでは修正を行わず、本 findings への記録のみとする**

## 監査結果

### ❌ 過剰特化の疑い（高優先の見直し候補）

| ファイル | 観点 | 該当箇所 | 改善案 |
|---|---|---|---|
| `for-all/rules/jj-rebase-options-reference.md` | 狭スコープ前提（jj 専用）+ 大量（164 行） | ファイル全体 | `for-me/rules/` へ移設（jj は kawaz 個人運用）。常時読み込み対象から外す |
| `for-all/rules/release-flow-awareness.md` | kawaz 個人ワークフローへの強依存（pkf / bump-semver / kawaz リポ前提） | 「kawaz リポでは」「canonical 実装: kawaz/bump-semver」等 | `for-me/rules/` へ移設するか、汎用原則（tag は CI/CD が打ち、人は tag を扱わない）と kawaz 固有手順を分離 |
| `for-all/rules/playwright-cli-chrome-beta-multi-profile.md` | 狭スコープ（`playwright-cli` 利用時のみ）+ 大量（144 行） | ファイル全体 | `for-me/rules/` へ移設するか、使用時のみ参照する reference として遅延ロード化を検討 |
| `for-all/rules/agent-browser-session-isolation.md` | 狭スコープ（`agent-browser` 利用時のみ） | ファイル全体 | `for-me/rules/` へ移設するか、使用時のみ読み込まれる構造にする |

### ⚠️ 軽微な改善余地

| ファイル | 観点 | 改善案 |
|---|---|---|
| `for-all/rules/claude-config-dir-isolation.md` | kawaz 環境固有の `~/.claude-*` 運用前提（139 行） | 概念（走査汚染対策）と kawaz 固有運用を分離し、前者を `for-all`、後者を `for-me` に配置 |
| `for-all/rules/release-flow-awareness.md` | 上記とは別観点で、関連 rule (`[[feedback_tag_release_boundary]]`) への参照が auto-memory 経由で外部依存している | 汎用原則は自己完結させる |
| `for-me/rules/docs-structure.md`（166 行） | kawaz 個人 `docs/` 規約として妥当だが、参考実装リストが大量（`kawaz/bump-semver`, `kuu.mbt` 等 7 件以上を列挙） | 参考実装リストを別ファイル化し、本体は規約のみに圧縮 |
| `for-me/rules/jj-workflow.md`（288 行）+ `jj-tips.md`（380 行） | スコープは適切だが合計 668 行と大きい | 内容は良質だが `for-me` でも常時読み込みとなるため、さらなる圧縮余地がある |

### ✅ 適切な抽象化（抜粋）

- `for-all/rules/design-thinking.md` — 抽象度が高く汎用的に妥当
- `for-all/rules/design-priority.md` — 原則のみで具体例は最小限
- `for-all/rules/feedback-evaluation.md` — 構造化された汎用ルール
- `for-all/rules/research-documentation.md` — 汎用ワークフロー
- `for-all/rules/sanitize-work-identifiers.md` — overlay 連携前提だが概念は汎用化済み
- `for-all/rules/rule-writing-guidelines.md` — メタルールとして適切
- `for-me/rules/work-principles.md` — 個人原則として適切

## memory（hyoui project）の汎用化候補

memory は本来プロジェクト固有の知見を置く場だが、以下は他リポでも遭遇する pkf / jj の知見である（実際の汎用化には memory 本文の確認が必要であり、本タスクでは指摘のみ）。

| ファイル | 汎用化候補性 | 提案 |
|---|---|---|
| `feedback_pkf_push_at_minus_pitfall.md` | 高 | pkf を使う全リポで同じ罠が出る → `for-me/rules/push-workflow.md` に追記候補 |
| `feedback_jj_worktree_shim_no_track.md` | 高 | jj-worktree shim を使う全リポで該当 → `for-me/rules/jj-workflow.md` に追記候補 |
| `feedback_other_repo_commit_linear_on_main.md` | 中 | 他リポへの貢献パターン → `for-me/rules/` に新規 rule 候補 |
| `feedback_github_issue_vs_local_docs_issue.md` | 中 | `docs-knowledge-flow.md` と関連 |

## 改善タスクの優先順（別タスクで対応）

1. **高**: `jj-rebase-options-reference.md` を `for-me` へ移設（context 削減効果が最大）
2. **高**: `release-flow-awareness.md` を `for-me` へ移設、または汎用部分を抽出
3. **中**: `playwright-cli-chrome-beta-multi-profile.md` を `for-me` へ移設
4. **中**: `agent-browser-session-isolation.md` を `for-me` へ移設
5. **中**: `claude-config-dir-isolation.md` を概念部分と kawaz 固有部分に分離
6. **低**: `docs-structure.md` の参考実装リストを分離
7. **低**: memory の汎用化候補を該当 rule に昇格

## その後の対応記録

### 2026-05-28 後: jj 関連 3 件を skill 化

優先順 1（`jj-rebase-options-reference`）と `jj-workflow.md` / `jj-tips.md`（合計 668 行）を常時読み込み rule から Claude Code Skill（frontmatter trigger）へ移行し、context 削減を達成した。

- `for-me/skills/jj-workflow/SKILL.md`
- `for-me/skills/jj-tips/SKILL.md`
- `for-me/skills/jj-rebase-options-reference/SKILL.md`

frontmatter の `description` で発火条件（jj リポでの作業や `jj <command>` を使う文脈）を絞り、jj を使わない作業中は読み込まれないようにした。元の rule `.md` は削除済み。

### 2026-05-28 後: `agent-browser-session-isolation` を skill 化

優先順 4（`agent-browser-session-isolation`）も常時読み込み rule から Claude Code Skill（frontmatter trigger）へ移行した。

- `for-me/skills/agent-browser-session-isolation/SKILL.md` を新設
- 元の `for-all/rules/agent-browser-session-isolation.md` を削除
- 参照側の `for-all/rules/playwright-cli-chrome-beta-multi-profile.md` の本文・関連リンクを skill 化済みである旨に更新

frontmatter の `description` で発火条件（`agent-browser` CLI 利用、または `playwright-cli` の session 命名規約参照）を絞り、無関係な作業中は読み込まれないようにした。

### 2026-05-28 後: `docs-structure` を skill 化 + テンプレート同梱

優先順 6（`docs-structure.md` の参考実装リスト分離）は、常時読み込み rule から Claude Code Skill（frontmatter trigger）への移行と、テンプレートファイルの skill ディレクトリ内同梱で対応した。

- `for-me/skills/docs-structure/SKILL.md` を新設（元 rule の判断ロジックを保持）
- `for-me/skills/docs-structure/templates/` 配下にテンプレート一式を同梱（`README{,-ja}` / `DESIGN{,-ja}` / `STRUCTURE` / `ROADMAP` / `MANUAL{,-ja}` / `decisions/{DR-NNNN, INDEX}` / `issue` / `journal` / `findings` / `runbooks` / `research` / `knowledge` / `design`）
- 元の `for-me/rules/docs-structure.md` を削除
- 参照側の `for-me/rules/docs-knowledge-flow.md` の本文・関連リンクを skill 化済みである旨に更新

project type 別のサブディレクトリ分離は見送った。`docs/` 構造自体は言語非依存であり、言語固有の要素は `Taskfile.pkl` 側で吸収する設計のため、テンプレートは全 project type 共通で問題ない。

frontmatter の `description` で発火条件（`docs/` 配下のファイル作成・編集、DR 起票、`README` / `DESIGN` 更新など）を絞り、docs 作業以外では読み込まれないようにした。テンプレート同梱により新規ファイル作成の起点が skill 内で完結し、都度ボイラープレートを手書きする必要がなくなった。

### 2026-06-10: `playwright-cli` プロファイルと `claude-config-dir-isolation` を対応

優先順 3（`playwright-cli-chrome-beta-multi-profile`）と優先順 5（`claude-config-dir-isolation`）を完了した。

- **`playwright-cli-chrome-beta-multi-profile`**: `for-all/rules/playwright-cli-chrome-beta-multi-profile.md` を `for-all/skills/playwright-cli-chrome-beta-multi-profile/SKILL.md` に skill 化し、元の rule `.md` を削除した。frontmatter の `description` で発火条件（`playwright-cli` を Chrome Beta プロファイルで attach する場面や `PLAYWRIGHT_MCP_EXTENSION_TOKEN` を扱う場面）を絞り、`playwright-cli` を使わない作業では不要である負条件も明記した。slug を維持したため overlay の `[[playwright-cli-chrome-beta-multi-profile]]` 参照はそのまま解決する。
- **`claude-config-dir-isolation`**: `for-all/rules/claude-config-dir-isolation.md` を概念部分（`~/.claude` regular file 化の理由・禁止事項・環境対応表・overlay 一覧・越境の一般形）のみに縮小した。「SSH 認証の切替メカニズム」の長い手順（経路 A/B、`SSH_AUTH_SOCK` 一時切替、`signing.key` の repo-local override）は越境 push・signing 時のみ必要なため `for-me/skills/cross-env-ssh-signing/SKILL.md` に分離した。rule 側に同名見出しを残して概念説明と skill への誘導を置いたため、emrd overlay の `[[claude-config-dir-isolation]]` からの見出し参照は壊れない。

以上により改善タスクの優先順 1〜6 が完了し、残りは優先順 7（memory 汎用化）のみとなった。

## 注記

本監査は「過剰特化していないか」のみを観点としており、内容の正しさや有用性は評価対象外である。過剰特化と判定されたファイルも内容自体は有用であり、問題は配置場所とスコープにある。
