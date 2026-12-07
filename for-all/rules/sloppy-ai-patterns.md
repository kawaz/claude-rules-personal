# AI がやりがちな雑な対応アンチパターン集 (自警)

根本原因の調査を打ち切り、対症療法で誤魔化す振る舞いを防ぐための自警リスト。手抜きで蓋をするくらいなら、調査未完了として可視化する方が誠実。

詳しい理由・言語別の event-driven 代替手段・正当な例外 (真の定期実行、polling しか無い外部 API、テストの決定的な sleep、commit 前提の WIP) の判定条件は reference の `agent-runtime/event-driven-alternatives` を読む。

## sleep / polling で時間待ち

症状: `sleep 5; check_ready`、`while ! is_ready; do sleep 1; done`、`setTimeout(check, 500)` 等を書きたくなった。

書きたくなった瞬間の自問:

1. 対象の状態変化を直接通知する primitive はないか
2. 言語・環境の event-driven 抽象 (`inotify` / `fswatch` / channel / `await` / `wait $pid` 等) を探したか (Claude Code 自身の作業では Monitor tool があるため、`sleep` ループは原則アンチパターン)
3. polling 間隔の値に根拠を説明できるか (言えないなら勘)

## 他に発見したアンチパターンの扱い

新パターンは reference 側に追加し、常時ロードの本ファイルには症状と自警だけを残す。専用ルールがあるものは重複させずリンクする。

- flaky 即断・timeout 延長・テスト改変による green 偽装: [[test-integrity]]
- 撤退・機能削除での回避: [[retreat-is-last-resort]]
- 言語デフォルトへの無自覚な収束: [[default-convergence-guard]]
