---
title: エコシステム外部レビュー (2026-09) の指摘への対応検討
status: open
category: task
created: 2026-09-10T15:20:00+09:00
last_read:
open_entered: 2026-09-10T15:20:00+09:00
wip_entered:
blocked_entered:
pending_entered:
discarded_entered:
resolved_entered:
discard_reason:
pending_reason:
close_reason:
blocked_by:
origin: kawaz 依頼 (2026-09-10)
---

# エコシステム外部レビュー (2026-09) の指摘への対応検討

## 概要

外部レビューで本リポ（`claude-rules-personal`）向けの指摘（R-1〜R-16）と、全リポ共通のバックポート候補パターン（P-1〜P-48、反映先の多くは本リポの `reference/` や `rule`）が挙がった。以下の資料を読み、対応を検討・実施する。

- 個別ファイル: [claude-rules-personal.md](../research/2026-09-10-ecosystem-review/claude-rules-personal.md)
- 共通ファイル: [common.md](../research/2026-09-10-ecosystem-review/common.md)

## 背景

レビューは初版から個別プロジェクトの精読を進めるたびに認識が更新され、指摘が覆されたケースが多い。**鵜呑みにせず必ず実物と照合してから採否を決める**。方針判断が要る項目は kawaz の裁定を仰ぐ。なお R-3（`cmux-msg` 残骸）は 2026-09-09 に対応済み。

## 受け入れ条件

- [ ] R-1〜R-16 を実物と照合し、採否と理由を確定する（裁定が要るものは `docs/QUESTIONS.md` へ登録する）
- [ ] P-1〜P-48 のうち本リポの `reference/`・`rule` に反映するものを選別し、反映先ごとに作業単位を切る
- [ ] 採否の結果を本 issue に追記して close する

## 仕分け (2026-09-23)

実物（`for-*/rules`, `reference`, `memory`, `skills`, `hooks`, `justfile`）を grep・Read で照合した結果。P 系の「現状」は `claude-rules-personal` 側に既存が無いことの確認までとし、出所（各リポの DR 等）の裏取りは反映時に行う。

### R 系

| ID | 要旨 | 現状 | 妥当性 | 推奨 | 規模 |
|---|---|---|---|---|---|
| R-1 | `no-hard-wrap` を lint で検査 | lint 未実装。簡易 awk で `rules` / `reference` / `memory` の約 19 ファイルに疑わしい行あり。一括 reflow 可否の裁定は commit `1be70b3` で解消済み | 妥当 | 即対応（lint warning 追加 → 一括 reflow） | 中 |
| R-2 | hook テストを `push` deps に追加 | 残存。`justfile` の `push:` deps に `test-hooks` 無し。`hooks/tests/vcs-guide.test.sh:15` に廃止仕様「許可リスト (`/github.com/kawaz/`)」の言及が残る | 妥当 | 即対応 | 小 |
| R-3 | `cmux-msg` 残骸の掃除 | 解消済み（`for-all` / `for-me` / `reference` / `memory` / `skills` / `justfile` で grep ヒット 0） | ― | 対応不要 | ― |
| R-4 | `model-effort-matrix` から実測・主観を分離 | 残存（`reference/delegation/model-effort-matrix.md` の「モデル特性差」節に主観評価と「astra は sol の 2 倍コスト、未実測」） | 方向は妥当。ただし直近 (`13a0ce4` / `ab8549f`) で kawaz が周辺を活発に更新しており、同居が意図的な可能性 | kawaz 裁定待ち | 小〜中 |
| R-5 | `peer-auth` に skew の扱いを明記 | 解消済み（前提表に P5、`exp` の説明にも P5 参照あり） | ― | 対応不要 | ― |
| R-6 | 統括起動時の Read 量を lint で計測 | 残存（`justfile` に `role-main` 関連の検査無し） | 妥当。80KB 予算と同じ「増えたら気づく」思想に一致 | 即対応 | 小 |
| R-7 | `auth-patterns` / `cli-daemon` をバックポート標準と明示 | 残存（`knowledge-guide`・各 `_index.md` に backport の記述無し） | 妥当。常時ロードの `knowledge-guide` は肥大するため、`rules-authoring` か `auth-patterns/_index.md` 冒頭が適切 | 即対応（置き場は `reference/` 側） | 小 |
| R-8 | `auth-patterns` 本文の細かい抜け漏れ | 一部解消（`__Secure-` 選定理由は記載済み）。未対応: BE/BS フラグと extensions の扱い、topOrigin 拒否と crossOrigin の含意関係、self-endpoint の「設定に載せる peer を信頼する前提」、`cli-daemon` の `daemon start/stop` の意味、subprotocol で token を渡す理由付け（短命かつメモリ内） | 妥当 | 即対応 | 小 |
| R-9 | hook の参照パス実在を lint 検査 | 残存（`vcs-guide.sh` が `$ref_dir/*.md` を 7 本名指ししているが検査無し） | 妥当 | 即対応 | 小 |
| R-10 | `vcs-guide.sh` で `git -C` を検出 | 残存（`-C` の分岐無し） | 妥当 | 即対応（テスト 1 件追加） | 小 |
| R-11 | `design-thinking.md` の文中改行 | 残存（「思考設定」節の「本節の手動 / 複製」） | 妥当 | 即対応（R-1 の reflow に含める） | 小 |
| R-12 | バックポート追跡 issue の起票 | 未起票 | 妥当。レビュー自体が「ccmsg 安定後」と時期条件付き | issue 化して後回し | 小 |
| R-13 | rule の廃止基準 | 残存（`rule-writing-guidelines`・`rules-authoring` に廃止基準無し） | 妥当（追加側だけの片面）。期間・棚卸し周期は方針判断 | kawaz 裁定待ち | 中 |
| R-14 | rule から踏んだ事故への逆引き | 残存（`根拠:` 行を持つ rule は 0 本） | 常時ロード容量増と rule を短く保つ方針が緊張。全 rule 必須化は重い | 裁定済み（必須化しない） | 中 |
| R-15 | rule 本文の節構成の最小型 | 残存（型の規定無し） | R-14 の結論を踏まえ最小型を定めるか判断 | kawaz 裁定待ち | 中 |
| R-16 | `itumono-review-*` 3 本の skill 残置 | 残存（`skills/` に 3 本、`agent-runtime/external-review-cli.md` 無し） | 直接起動の実績次第 | 裁定済み（3 skill 削除） | 小 |

補足:

- R-1: 19 ファイルは誤検知を含む簡易推定。lint 実装後に正確な件数を出す。
- R-2: `jq` 不在時に skip ではなく fail にする指摘も妥当（hook 本体は `jq` 不在で黙って exit 0 するため、テストまで skip すると検出できない）。

### P 系

| ID | 要旨 | 現状 | 推奨 | 規模 |
|---|---|---|---|---|
| P-1 | クロス OS の TTY 判定 | 無し | issue 化（reference 新設） | 中 |
| P-2 | ゲートを足したら 1 回わざと落とす | 無し | 即対応（`release-pipeline` に節追加） | 小 |
| P-3 | default の意味を最小に定義 | 無し | 即対応（`cli-design-preferences`） | 小 |
| P-4 | 自作 vs ライブラリの選定手順 | 無し | 即対応（`spec-preflight`） | 小 |
| P-5 | DR INDEX に Status 列 | 無し | 即対応（テンプレート + rule に 1 行） | 小 |
| P-6 | category 横断検証 | rule 側に既存（`empirical-verification` の「最低 3 種類の category」） | 却下寄り（`testing` には rule 参照 1 行で十分） | 小 |
| P-7 | 観測道具のバグは最優先で直す | 無し | 即対応（`empirical-verification` に 1 文） | 小 |
| P-8 | 禁則に踏んだ実例を添える | 無し | R-14 の裁定に従う（必須化しない） | 小 |
| P-9 | 不変条件を grep で判定できる文で書く | 近い記述はあるが書き方の規定は無し | 即対応 | 小 |
| P-10 | optional capability を型で表す | 無し | issue 化（`design-patterns` 新設） | 中 |
| P-11 | supersede する DR の書き方 | 無し | 即対応（`spec-finishing`） | 小 |
| P-12 | README に「何をしないか」節 | 無し | 即対応（テンプレート） | 小 |
| P-13 | hook の設計規律 | 無し | issue 化（`hook-design` 新設、R-2・R-10 と同時） | 中 |
| P-14 | 不変条件テストのカタログ | 半分（design 側のみ） | issue 化 | 中 |
| P-15 | 時間の値の 4 分類 | 無し（「周期」は poll 遅延の文脈のみ） | 即対応（`event-driven-alternatives`） | 小 |
| P-16 | commit message の型 | 無し | 裁定済み（標準化しない） | 小 |
| P-17 | service register の焼き込みパスを `stable-which` で | 無し | 即対応（`cli-daemon` に 1 段落） | 小 |
| P-18 | allow-list 判定、未知は安全側 | 無し | 即対応（`spec-preflight` に 1 行） | 小 |
| P-19 | パッケージマネージャ配置表 | 無し | issue 化（`path-managers` 新設） | 中 |
| P-20 | 述語コマンドの exit code | 無し | 即対応 | 小 |
| P-21 | 安全側に倒した opinionated な層 | 無し | 即対応（「介入は最小限」と逆向きのため併記） | 小 |
| P-22 | recipe から `glob:` で引数を渡す | 無し | 即対応（`recipes`） | 小 |
| P-23 | 外部コマンド呼び出しの信頼境界 | 無し | 即対応（`spec-preflight` に節追加） | 小 |
| P-24 | 複数ファイルの all-or-nothing 書き込み | 無し | P-10 の `design-patterns` issue に統合 | 中 |
| P-25 | skill / hook の起動テスト | 無し | issue 化 | 中 |
| P-26 | 重なるオプションの併用規則を help に記載 | 無し | 即対応 | 小 |
| P-27 | transcript を渡す形 | 無し | 即対応（`context-budget`） | 小 |
| P-28 | 分類作業は残差駆動 | 無し | 即対応（`findings-recording`） | 小 |
| P-29 | `claude-code-internals` 新設 | 無し | issue 化 | 大 |
| P-30 | 裁定の逐語記録を `research/` に残す | 無し | 即対応（`knowledge-timing`。memory の `no-chat-refs-in-docs` と整合確認） | 小 |
| P-31 | 設計文書の規範監査 | 無し | issue 化（runbook + `spec-finishing`） | 中 |
| P-32 | セッション間通信の規約 | `ccmsg` skill にはある、本リポには無し | 裁定済み（`reference/` に留め、P-33 と同ファイルに記載） | 小 |
| P-33 | `SendMessage` vs `ccmsg` の経路選択 | 無し | 即対応（P-32 と同ファイル） | 小 |
| P-34 | 時間依存テストは clock 注入 | 無し | 即対応（`flaky-accountability`） | 小 |
| P-35 | 契約 fixture の共有 | 無し | issue 化（P-45 と同ファイル） | 中 |
| P-36 | 実行環境の前提（Caddy + tailnet） | 無し | 即対応（`auth-patterns/_index.md` に 3 行） | 小 |
| P-37 | eTLD+1 分離 | 一部（passkey 文書に前提のみ） | issue 化（`origin-separation` 新設） | 中 |
| P-38 | macOS 特権ポート bind | 無し | 即対応（`memory/`） | 小 |
| P-39 | ACME DNS-01 最小権限 | 無し | 即対応（`memory/`） | 小 |
| P-40 | nameConstraints 付きテスト CA | 無し | issue 化（スクリプトの置き場未定） | 中 |
| P-41 | 先行製品のバイナリ解析 | 無し | issue 化（`macos-recon` 新設） | 中 |
| P-42 | secret TTL の soft / hard | 無し | issue 化（P-44 と同 issue） | 中 |
| P-43 | UDS peer 認証をプロセスツリーで | 無し | 即対応（`cli-daemon` に 1 段落） | 小 |
| P-44 | 秘密値の型設計 | 無し | issue 化（`design-patterns`） | 中 |
| P-45 | green の規範 | 無し | P-35 の issue に統合 | 中 |
| P-46 | `VISION.md` の位置付け | 無し | 即対応（`docs-layout`） | 小 |
| P-47 | 実世界 CLI コーパスで仕様検証 | 無し | 即対応（`test-coverage-checklist`） | 小 |
| P-48 | session launcher テンプレート | 無し | issue 化（`ccmsg` v2 安定後） | 中 |

補足:

- P 系の多くは kawaz 所有の他リポの DR が出所。反映前に出所で裏取りする。
- P-36 / P-37 に出る個人ドメインは業務識別子リストに該当せず、サニタイズ対象外。
- issue 化の単位: P-10 / P-24 / P-44 を「`design-patterns` 新設」1 本、P-35 / P-45 をテスト 1 本、P-32 / P-33 をセッション間通信 1 本にまとめると自然。

### 即対応群

- R 系: R-1（lint 追加 + 一括 reflow）、R-2、R-6、R-7（置き場は `reference/` 側）、R-8、R-9、R-10、R-11
- P 系: P-2、P-3、P-4、P-5、P-7、P-9、P-11、P-12、P-15、P-17、P-18、P-20、P-21、P-22、P-23、P-26、P-27、P-28、P-30、P-33、P-34、P-36、P-38、P-39、P-43、P-46、P-47
- 対応不要: R-3、R-5（解消済み）、P-6（rule に既存）

### kawaz 裁定待ち群（残 2 件、[QUESTIONS.md](../QUESTIONS.md) に登録済み）

- R-4 (ER-Q1) は 2026-12-12 に解消: kawaz の判断で `model-effort-matrix` の「モデル特性差」の節ごと削除した（分離も同居もしない）。
- R-13 (ER-Q2): rule の廃止基準を設けるか。設けるなら「発火が無い期間」と棚卸し周期をどうするか。
- R-15 (ER-Q4): rule 本文の節構成の最小型（禁則 / 対極 / reference 誘導）を定めるか（ER-Q3a で `根拠:` 行は必須化しないと決まったため、型に根拠は含めない）。

### 裁定結果 (2026-09-29)

- R-16: `itumono-review-{claude,codex,gemini}` の 3 skill を削除する（最終利用は 2026-07-14、以降ゼロを session log で確認済み）。
- R-14 / P-8 (ER-Q3a): `根拠:` 行は必須化しない。
- P-16 (ER-Q6a): commit message の型は標準化しない。
- P-32 (ER-Q7a): `reference/` に留め、P-33 と同じファイルに書く。
- 継続待ち: R-4 (ER-Q1) / R-13 (ER-Q2) / R-15 (ER-Q4)。

### 関連の追加対応 (2026-09-29)

- kawaz の指摘により `model-effort-matrix` から Explore と haiku の言及を除去した。
- `worker-sonnet-*` を `claude-sonnet-5-5[1m]` に固定した。
