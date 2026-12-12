# worker 選定 — model × effort マトリクスと委譲規約

サブエージェント (worker) 委譲時のモデル選択と、委譲プロンプトに必ず入れる運用規約。入力量の見積りは [context-budget](context-budget.md) を参照する。

## 禁則

- **品質判定 (レビュー・監査) を自分より劣る tier に委譲しない**: 見逃す側に判定させることになる
- **Agent tool の `model` パラメータで agent 定義を上書きしない**: 別名 enum は `[1m]` 付き ID を渡せず window が狭まる。model・effort の制御点は agent 定義の frontmatter のみ
- **`model` 未指定の agent を起動しない**: メインのモデルを継承して最上位 tier で実作業が走ってしまう

## 選定の第一原則: 作業種別ではなく難易度で選ぶ

「設計だから fable、実装だから sol」といった固定マッピングを禁止する。

- 同じ「指示書作成」でも、裁定済み方針の手順化なら opus 級、未裁定の意味論設計なら最上位 tier
- 同じ「検査」でも、差分照合・網羅走査なら opus-high / sonnet-high、意味論の穴探しだけ最上位 tier
- 選定前に「このタスクの難しい部分は何か」を 1 文で言えなければ、中身を見ずにテンプレへ流れている

## agent 名と prefix 規約

agent 名は `<role>-<model>-<effort>[-<用途>]` (例: `worker-sonnet-medium`。独自ペルソナで選ぶ agent は `reviewer-nitpick` のように用途名のみ)。下表では `sonnet-medium` と略記する。Agent tool の `subagent_type` には `rules-personal:` を付ける (例: `rules-personal:worker-sonnet-medium`)。

agent 定義は `agents/` 配下に置く。`reviewer-nitpick` は fable-high に独自の指示文 (12 の絶対ルール・15 のペルソナ) を載せたもので、独自の指示文を持つ agent は使用実績だけで削らない。

## 課題の性質 × 選択

| 課題の性質 | 選択 |
|---|---|
| 機械的・定型 (整形・一括リネーム・転写・記録・journal) | sonnet-low |
| 方針確定済みの単一課題実装 (受け入れ条件が明文化できる) | sonnet-medium |
| 定型調査・棚卸し (読み取り専用、小粒度に分割済み) | sonnet-medium |
| プランが確定済みの本実装・自走実行 (指示書が書けている) | sol-high |
| 不具合調査・デバッグ・原因の再現追跡 | sol-high / opus-high どちらも可。前提の裏取りが要る (仕様・パス・field 名を疑う) 場面は opus-high、試行回数で当てる場面は sol-high |
| 長時間エージェント自走・terminal / GUI 操作・Web リサーチ | sol-high |
| 複雑課題が複数直列 / ルール遵守が critical / 手戻り高コスト | opus-medium / sol-high (sonnet 不可) |
| 設計自由度が残る実装・探索的調査・指示が曖昧になりうる作業 | opus-medium |
| 検証設計・原因分析・機械確認系レビュー・worker 成果の検査 | opus-high |
| 複雑な PR 作成・実務文書・長文脈整合が要る統合作業 | opus 系 |
| 本気レビュー・設計監査 (意味論の穴探し) | fable-high / 別系統の二次意見は reviewer-sol-high |
| codex の高度枠で sol より上を試す (sol の 2 倍コスト) | worker-astra-high |
| 穴探しを安く数で当てる (多系統レビューの 1 系統) | reviewer-luna-xhigh |
| 粗探し特化のレビュー | reviewer-nitpick |
| 指揮・タスク分解・統合 (メイン) | fable (通常 medium / 大型タスクは high) |

## 判定の分岐

```mermaid
flowchart TD
    Start["タスクを評価 (難所を 1 文で言語化)"] --> B1{"何をやるか明確か (指示書あり)?"}
    B1 -->|いいえ 要件・設計から| Claude["claude 系 (opus / fable)"]
    B1 -->|はい| B2{"複雑課題が直列に複数あるか?"}
    B2 -->|はい sonnet 除外| Hard["opus-medium/high または sol-high"]
    B2 -->|いいえ| Simple["定型・単一は sonnet-low/medium、自走は sol-high"]
    Hard --> Eff["難問・検証必須の codex / opus は effort high 以上"]
```

- **第一分岐は「何をやればいいか分かっているか」**: 分かっていない (要件・設計から考える) なら claude 系、分かっている (指示書がある) なら codex も対等以上
- **第二分岐は「複雑課題が直列に複数あるか」**: あるなら sonnet を外す (effort を上げても解消しない)
- **難問・検証必須タスク**: codex / opus に出す時は effort high 以上にする (medium は検証を省いて誤答しうる)
- **バイアスを避ける**: codex を「不安定」という理由だけで避けるのは、実測の裏付けが無い限りバイアス
- **effort の変更**: 同じ agent で effort だけ一時的に変える手段は無い。必要なら新規 agent 定義を作る

## 各社モデルの tier

| tier | claude | gemini (agy) | codex |
|---|---|---|---|
| 1 | mythos / fable | carbon | astra |
| 2 | opus | neon | sol |
| 3 | sonnet | hydrogen | luna |
| 4 | haiku | — | — |

日本語の文章力は、2026-12 時点で gemini 系が最も高い。

## モデル特性差

公開ベンチ数値は自己測定やゲーミングの指摘があるため、数値ではなく役割構図で選ぶ。

### sonnet

- effort を上げれば opus 級の問題も解けるが、解法が素朴で大量トークンを消費しコストが逆転しうる。複雑な課題が複数直列に絡むと、ルール・指示を無視して手抜きでゴールに向かう。指示の質に品質がそのまま比例する
- `worker-sonnet-*` は 2026-09-29 から Sonnet 5.5 (`claude-sonnet-5-5[1m]` を明示)
- 公式ブログ (`claude.dev/blog/building-with-claude-sonnet-5-5`) の要点: 単価は Sonnet 5 と同じ (in $2 / out $10 per Mtok、Opus 5.5 の半額) でトークン消費が減り 30% 速い。「仕様が明確で結果の検証手段があるタスク」向きで、長期 agentic な難問は Opus 推奨
- effort の扱い: 再調整されており agentic な作業は medium 始まり。low は検証 (test / build) を省いて完了宣言しがちなので、low に出す時は検証手順を明示する。xhigh / max は速度・費用の利点が消えるため Opus を選ぶ

### opus

- 高精度推論・複雑な設計判断・エラーコストが高い判断向き。曖昧・矛盾した指示を自力で妥当に解消できる
- `worker-opus-*` は 2026-09-23 から Opus 5.5 (`claude-opus-5-5[1m]` を明示。`opus[1m]` alias はまだ Opus 5 を指す)。kawaz 情報では Opus 5 より安く fable より良く速い
- 実測 (llm-gateway 2026-09-23、high ×1 / medium ×5): medium でも検証が厚く裁定どおりに実装し、指示に無い妥当な懸念 (混在 preset の副作用、型の流用の残存、対称性の欠け) を自発的に報告する。req あたり費用は Opus 5 の約半分 (`0.049` vs `0.094` USD、stats の sub 行)

### fable

- opus より広く複雑な判断と視野を持ち、指揮は fable-medium が opus-high / xhigh より遥かに良い。速度は遅い。コードを直接書かせるより、要件壁打ち・プラン・codex への指示書き・成果のブレ検査に回す方が強い
- `worker-fable-*` / `reviewer-nitpick` の `fable[1m]` は Claude Code 2.1.321 から Fable 5.2 (`claude-fable-5-2`) を指す (実測 2026-11-10)。単価は in $8 / out $40 per Mtok (5.1 は $10 / $50)、max output 128k
- 5.2 の制約: 会話途中で `system` / `tools` / 前の message を書き換えて thinking を送り返すと 400 になる (preserved thinking の prefix check。request を書き換える mod・gateway で効く)

### codex (sol) と gpt 系

- 不具合調査・長時間自走・terminal / GUI 操作・Web リサーチ・コスト効率に強い。複雑な PR 作成・実務文書・長文脈整合・検証の厚さ (指示なしでも独立実装クロスチェックを自発的に行う) は claude 系が上
- `worker-sol-high` / `reviewer-sol-high` は 2026-09-23 から `gpt-6-sol`、`reviewer-luna-xhigh` は `gpt-6-luna` を明示 (`sol` / `luna` alias は 5.6 系を指したまま)
- 公開当日の X 評は「5.6 比半額で速いが Astra より浅い」(`docs/research/2026-09-23-x-reputation-opus55-gpt6.md`)
- 実測 (llm-gateway 2026-09-23、hook 修正 / 実機 probe / 真因調査の 3 件): 5.6 比で req あたり約 1/3 の費用 (`0.144` vs `0.399` USD)。速いが前提 (仕様・パスの形式・field 名) を裏取りせず進む傾向がある (reference の誤記を信じて hook を無効化、namespace の接頭辞を確認せず 4 本無駄撃ち、テストを実装に合わせて通す) ため、委譲プロンプトに一次資料と検証手順を焼き込む。実装より probe・修正の自走向き
- gpt 系の使い分け: 軽作業は `luna`、高度は `sol` か `astra`。`luna` は `xhigh` にすると穴探しなどで上位 tier と並ぶ成果を出すことが多い (深く考えるのと同程度に試行量が効く)。`astra` は `sol` の 2 倍コスト (未実測)

### 編成と effort の要点

- 「claude 系が指示書 → codex が実装 → claude 系がブレ検査」の 3 段編成は難所を含む大型作業の現実解であって常用テンプレではない。1 worker 直行で足りるなら分けない
- effort の効き方: sol / opus は medium だと検証を省いて誤答しうる。fable は medium でも検証が厚い

## agent 定義の固定方針

- claude 系はモデル ID の後ろに必ず `[1m]` を付ける (例: `claude-opus-5-5[1m]`)。200k 超過に課金ペナルティは無く、途中で `Prompt is too long` 死する損失の方が大きいため
- effort は全 agent 定義で明示する。未指定だとメインの effort を継承して不定になる

## 委譲プロンプトに必ず入れる規約

- 完了報告は直前に fresh なテスト・検証を実行し、その実出力をそのまま貼る。変更ファイル一覧も `jj status` / `git status` の実出力から作る
- 指示と仕様 (または実物) が矛盾すると気づいたら、黙って進めず矛盾を報告してから進む
- 新型追加・API 変更は事前相談とする
- コミット可否・書き込み範囲・検証コマンドを明示する

## 委譲プロンプトに足さないもの

依頼先が十分に高性能なモデルなら、依頼側が思いつく段取りは依頼先も気づく。先回りして足すと害になる。

- **量を理由に依頼側で分割しない**: 対象のファイルや文書が多くても、依頼側で束に分けたり、順番や除外を決めたり、前処理を挟んだりしない。対象は範囲で丸ごと 1 回で渡し、分担 (順序、subagent への振り分け) は依頼先に決めさせる
- **分割して渡すと起きること**
  - 依頼先は渡された分しか見えず、全体の構成や用語を踏まえられない
  - 依頼先が隣のファイルを自分で読みに行き、読むコストが二重になる
  - 分割した単位ごとに、言い換えや構成の方針がずれる
- **添えてよいのは、依頼先が自力で知り得ない事だけ**: 特定ドメインの事情、一般的でない注意点 (編集すると壊れる自動生成ファイル等)

## 監査側 (自分) の禁則

- 報告と実物の乖離を見つけたら、まずメッセージ交錯で説明できないか確認してから worker の帰責を判断する
- worker が idle 表示でも未処理の受信指示が残っていれば潜在 writer とみなす。同一 workspace でコミットする前に最終指示への ack を取る
