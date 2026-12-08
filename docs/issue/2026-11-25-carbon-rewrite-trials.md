---
title: "Gemini 4 Carbon にルール系と privacy のリポを直させた 4 つの版を読み比べて、採る物を決める"
status: open
category: task
created: 2026-11-25
origin: "kawaz の指示 (sockat のセッションで実施)"
---

# Gemini 4 Carbon にルール系と privacy のリポを直させた 4 つの版を読み比べて、採る物を決める

## 概要

- kawaz の指示 (2026-11-25): 日本語と言葉の扱いが丁寧な Gemini (Carbon) に、ルール系と privacy 系の全リポの言葉・文章・構成を実際に修正させてみる（指摘の列挙だけでなく修正まで実施）。
- 指示の細かさを変えた 4 つの版を並行実行し、結果を比較する。
- 元のリポは変更せず、push 先を外した作業用 clone のみを編集させた。

## 対象と置き場

- 対象: `claude-rules-personal`・`claude-rules-source-guard`・`claude-rules-syun`・`claude-rules-zunsystem`・`privacy-personal`・`privacy-syun`・`privacy-zunsystem`（いずれも 2026-11-25 07:45 頃の `main`）
- 置き場: `kawaz/sockat` の `artifacts` workspace 内 `rules-review-20261125/`（版管理外）。版ごとのディレクトリで `work/` が clone、`out/` が報告と記録。プロンプト文面は `prompts/`、実行スクリプトは `run.sh` と `run-step.sh`
- 実行コマンド: `agy -p --model gemini-4-carbon-high --add-dir <out> --mode accept-edits`。各回終了後に runner が clone ごとに commit した（Carbon には git を使わせていない）
- 注意: privacy リポおよび業務面のルールリポの中身を Google のモデルへ送信している

## 4 つの版と実行結果

| 版 | 渡した指示 | 結果 | 変更ファイル数 |
|---|---|---|---|
| `p1-staged` | 4 段階に分割（全体レビュー → 文章の洗い出し → 構成計画 → 修正）。観点と書き方を指定し、「指示の意味を変えない」「リンクと索引の整合を保つ」「privacy の事実を変えない」等の制約を付与 | 依頼 1 の報告 (64 KB) のみ完了。依頼 2 は 54 分走行後に報告執筆前に利用枠切れ。依頼 3・4 は未着手 | 0 |
| `p2-free-2steps` | 1 回目「改善点の洗い出しと修正計画（未修正）」、2 回目「計画を踏まえて総合的に修正」 | 1 回目完了（観点別・リポ別の指摘と計画 4 ファイル、計 102 KB）。2 回目は 42 分で利用枠切れ（報告無し）。その後 `2b` で完走 | 150 |
| `p3-free-1step` | 「改善点の洗い出し・実修正・報告作成。手順は一任」 | 1 回目は 8 分で打ち切り（使用不可の `run_workflow` を呼ぼうとした）。同プロンプトの 2 回目は 40 分で完走。報告は `out/report.md` (27 KB) | 95 |
| `p4-improve-only` | 「日本語・文章・構成の総合改善（必要ならファイルのリネーム・統合・分割も自由）」のみ | 42 分で完走。報告は依頼していないが最終応答 (`out/1.stdout.log`、17 KB) に記載あり | 90 |

実行経過の補足:

- 4 版を同時実行したため、Carbon の利用枠（`Individual quota reached`）を 08:52〜09:02 に使い切った（回復見込みは 12:50 頃）。
- 枠回復後（1 本ずつ実行）:
  - `p2-free-2steps` の続き（`2b`、12:55〜13:27、32 分）: 完走。`out/remediation-report.md` (24 KB) が生成され、7 つの clone に `p2-free-2steps 2b` の commit が入った。`agy` ログに `CancelCascadeInvocation` は無し。ファイルの統合・移動を行い、移動元の 12 ファイルを 0 バイト化している（ファイル削除できないため。commit 前に `rm` が必要と報告に記載）。
  - `p1-staged` の依頼 2（13:27〜14:59、92 分）: 報告（`out/2-writing.md`）を書く前に再び利用枠切れ（終了コード 3、回復まで 2 時間 49 分）。文書を塊ごとに調べさせた結果待ちの状態で停止しており、2 回連続で報告執筆前に枠を使い切った。
- 実行したセッション側ではまだ中身を精読していない（件数と報告の冒頭・末尾のみ確認）。
- `p4-improve-only` の報告には、文章改善以外に既存の破損修正（`privacy-personal` 索引の相対パスに `reference/` が二重化していた件、`claude-rules-personal` 索引に実体の無いファイル項目があった件など）の記載がある。事実確認は元リポで行う必要がある。
- `p4-improve-only` はファイルのリネーム・分割を行っていない（シェルが使えず旧ファイルを削除できないためと報告に記載）。

## 完走した 2 版の検証結果 (2026-11-25)

worker（Opus high）が版ごとに clone の全差分を読み、元の状態（`HEAD~1`）と突き合わせた。全文は置き場の `compare/p3-check.md`・`compare/p4-check.md`。文章の読みやすさ自体は判定させず、各ファイルの 8 節に修正前後を 30 か所ずつ機械的に並べて kawaz の判断材料とした。

| 項目 | `p3-free-1step` | `p4-improve-only` |
|---|---|---|
| 変更ファイル | 95 (+695 / −1053 行)。新規 4、削除・改名 0 | 90 (+1130 / −1422 行)。新規 1、削除・改名 0 |
| 常時ロード rule 容量（元 84,085 バイト） | 74,160 バイト | 78,733 バイト |
| `just lint-rules` | FATAL 1 → 0、WARN 2 → 1 | FATAL 1 → 0、WARN 2 → 1 |
| 報告と実物の一致 | 29 項目のうち実在 25、一部一致 4。報告に無い意味変更が 21 種類 | 22 項目のうち実在 18、一部一致 3、記述のみ 1 |
| 指示の意味（抜き取り検査） | 機械抽出 62 か所のうち同等 32、変化 30 | 機械抽出 43 か所のうち変化 13 |
| privacy の事実 | 値の改変なし。索引要旨から脱落 6、記述脱落 10、記述追加 11（うち出所無し 2） | 値の改変なし。記述の脱落・変化 17 |
| 新規に持ち込んだ言い回し | 約 25 | 25 |
| 未着手範囲 | `for-all` rule 18 本、`reference` 22 トピック中 14、privacy 本文の大半 | `for-all` 12 ファイル、`reference` 146 中 131、privacy 本文の大半 |

所見:

- いずれの版も文章を縮める過程で禁則・条件・理由・kawaz の発言引用を落としたり、新たな指示を足したりしている。報告では「表現の改善」「冗長表現の圧縮」とまとめられており、意味変更としては明記されていない。
- FATAL が消えたのは索引から `local-translate.md` を削除したため。このファイルは手元に存在し、グローバル gitignore の `local-*` に当たって clone に含まれていなかっただけである。リポの `.gitignore` でこのファイルのみを除外解除して版管理に入れた（kawaz 裁定）。版を取り込む際は索引の該当行を残すこと。
- 元リポの既存破損の指摘は元リポで再確認した（`compare/broken-in-origin.md`、46 件）。迷わず直せる 12 件は修正して push 済み。判断が必要な 23 件と、public リポへの露出疑い 11 件は未修正のまま一覧化している。

## kawaz の判断 (2026-11-25)

意味が変わった箇所の差分（`classifier-notes`・`discussion-style`・`empirical-verification`・`no-excessive-apology`・`feedback-evaluation`・`synthesis-temptation-guard`・`push-workflow`・`index-lines-terse`・`claude-config-dir-isolation`・`reference/_index.md` の private 層）を kawaz が確認した結果:

- おおむね問題ない。脱落した行には元々意味の無かったものもある（例: `discussion-style` の「NG なのは『方針が決まった気になって本実装に突入する』こと」）。脱落行を一律に戻す必要はない。
- `emrd` は設定や運用スクリプトなどフルパスが必須の箇所では許容する。説明文中の言及は一般化してよい。
- `push-workflow` に追加された「`jj describe` 単体は使わない」はそのままでよい。
- `classifier-notes` の `Edit` ルールのパス記法はどちらも不要（記法は `ccmsg` 側が直すため知る必要がない）。元の rule から該当文を削除した。classifier の運用はプロジェクトごとに kawaz が `autoMode` を調整する。
- 採用しないもの: `p3-free-1step` が `reference/docs-authoring/knowledge-timing.md` の status 値に追加した `pending-sublimation`（`claude-local-issue` v1.0.3 では `open` として読み替える旧値）。

未決定事項: どの版を土台にするかは、残りの 2 版が出揃ってから 4 版を並べて決める。

## `agy -p` の実行知見

- 実行ごとのログは `~/.gemini/antigravity-cli/log/cli-<開始日時>.log` に出力される（`--log-file` で変更可）。
- 使用できないツール（`run_workflow`）を呼ぼうとすると、会話ごと打ち切られることがある。終了コードは 0 のままで標準出力には途中の 1 行しか残らないため、ログの `CancelCascadeInvocation` で見分ける。
- ログの `triggered=true` は打ち切りの印ではない（ファイル編集のたびに `unsupported_tool: edit_file` として出力されるが編集自体は通っている）。
- 自身の rule やメモリに相当するファイルを編集すると、別の検査が印を付ける（`Risk Signal B`）。ブロックされたかは未確認。
- シェルは使えない。git 操作を許可する設定を付けて実行する案は、こちらの auto mode classifier に止められた。

## 受け入れ条件

- [x] `p2-free-2steps` の修正の続き（計画の残りと修正報告）を実行する（`run-step.sh p2-free-2steps 2b p2-2.md`、2026-11-25 完走）
- [ ] `p1-staged` の依頼 2〜4 を 1 回ずつ実行する（利用枠の回復後。`run-step.sh p1-staged 2 p1-common.md p1-2.md` 等。4 版を同時に実行しない）
- [ ] 4 つの版の差分と報告を読み比べる（文章の質・指示の意味維持・`just lint-rules` の整合・privacy の事実維持）
- [ ] 報告にある「破損箇所」の残件（判断要 23 件・public 露出疑い 11 件）を元リポで確認し、必要な修正を行う
- [ ] kawaz と採択する版・修正箇所を決め、元リポへ反映する
