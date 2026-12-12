# worker 選定 — model × effort マトリクスと委譲規約

サブエージェント (worker) 委譲時のモデル選択と、委譲プロンプトに入れるもの・足さないもの。入力量の見積りは [context-budget](context-budget.md) を参照する。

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

## 委譲プロンプトに入れるもの

- **完了報告には、直前に実行し直した検証の実出力を付けてもらう**: 短ければ本文に、長ければファイルに書いてパスと要点を

## 委譲プロンプトに足さないもの

ユーザからの依頼をそのまま渡す worker は、信頼して任せる。依頼先が十分に高性能なモデルなら、依頼側が思いつく段取りや心配は依頼先も気づく。

- **先回りの指示・制限を足さない**: 心配から来る過保護な制限や、細かい手順の指示を、依頼側の判断で足さない
- **量を理由に分割しない**: 対象が多くても、依頼側で束に分けたり、順番や除外を決めたり、前処理を挟んだりしない。対象は範囲で丸ごと 1 回で渡す。分割が要るなら、依頼先が必要に応じて自分でやる
- **分割して渡すと起きること**
  - 依頼先は渡された分しか見えず、全体の構成や用語を踏まえられない
  - 依頼先が隣のファイルを自分で読みに行き、読むコストが二重になる
  - 分割した単位ごとに、言い換えや構成の方針がずれる
- **添えてよいのは、依頼先が自力で知り得ない事だけ**: 特定ドメインの事情、一般的でない注意点 (編集すると壊れる自動生成ファイル等)
