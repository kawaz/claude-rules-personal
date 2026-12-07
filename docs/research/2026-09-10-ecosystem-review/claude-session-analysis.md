# エコシステムレビュー指摘 — claude-session-analysis

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9) と前提変更

ccmsg の進歩により TUI から Claude を触る機会がほぼゼロになり、ユーザメッセージは ccmsg の subscribe プロセス（Monitor ツールのサイドカー）からツール通知として届くようになった。`claude-session-analysis`（csa）はその形式を拾えないため、diary の入力生成は `ccmsg dump` へ役割が移った。

ccmsg 側は webui の TL 表示のために jsonl のパターン分析を進めており、既分類は TL に表示し、未分類は「N items」の残差表示からクリックで 1 件ずつ確認・整形できる。csa 時代の「分析済みも混ざった膨大な jsonl から未分類を手で探す」作業より格段に速い。csa 自体の評価（テスト密度、`TEST.md` の skill 起動テスト）は変わらないが、製品としては退役候補である。

## 指摘一覧

### S-1 ★1 role loader の履行率計測 (主体を `ccmsg dump` に変更)

- 指摘: rules-personal の role loader の履行率が計測されていない点は変わらないが、計測元は csa ではなく `ccmsg dump`（または ccmsg の TL）になる。
- 修正案: `ccmsg dump` の出力から「SessionStart 後の Read 対象パス」を数える 1 行を rules-personal の `docs/runbooks/fleet-audit.md` に置く。前提として、ccmsg 側の TL 上で Read の file path が拾える形になっている必要がある（未分類なら残差から拾える）。

### S-2〜S-5 (取り下げ)

- diary 用途の README 記載、sidechain 対応、jsonl 形式の追従、翻訳ペア命名はいずれも csa を製品として維持する前提の指摘だった。役割が `ccmsg dump` へ移った以上、csa 側に投資する理由が無い。なお sidechain の扱い（S-3 の「worker の thinking が日記に混ざるか抜けるか」）は `ccmsg dump` 側の論点として ccmsg v2 の issue へ移す（C-4）。

### S-6 ★1 退役手順に載せる

- 指摘: csa は rules-personal の `for-all/plugins.json` と `reference/justfile/recipes.md`（「bump-semver / cmux-msg / session-analysis の justfile が正本」）に残り、hyoui の `REVIEW-BACKLOG` 来歴（「csa の thinking ログから集約内容を抽出」）など参照も散っている。
- 修正案: rules-personal の `docs/runbooks/repo-retirement.md` の手順で退役させる。README 冒頭に「`ccmsg dump` に置き換え済み。TUI からの利用が主の環境では引き続き使える」と 1 段落追加し、`plugins.json` と `recipes.md` の正本一覧から外す（R-3 と同じ commit で実施）。TUI 利用者向けには壊れていないため、アーカイブ自体は急がない。
