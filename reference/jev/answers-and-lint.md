# Jev の回答解釈 (しきい値・`confidence`) とテンプレート静的 lint

## しきい値はコードに置き、型ごとに判定対象を変える

| 型 | しきい値を適用する値 | 初期値の目安 |
|---|---|---|
| `noul` | `noul` そのもの (`yes` の確率) | 0.7 以上を yes、0.3 以下を no、中間帯は別経路 (人へ回す等) |
| `choice` | 行動を伴う選択肢の確率 `probabilities[choice]` | 行動ごとに設定 (取り消せない操作ほど高く) |
| `score` (特定 level が決め手) | 該当 level の確率 | 同上 |
| `score` (判定の確からしさ優先) | `confidence` を先に見てから `score` で分岐 | 低 `confidence` は人へ回す |

- 0.3〜0.7 の中間帯を yes / no へ無理に丸めず、専用の分岐先 (レビュー・保留等) を用意する
- 偽陽性コストが高い場合 (人への通知、返金実行など) は yes しきい値を上げ、見逃しコストが高い場合 (安全上の問題検知など) は下げる
- 同一システム内でもアクションの破壊度に応じてしきい値を変える (読み取り系は低く、破壊的操作は高く)
- 少数のテスト事例へしきい値を過剰適合させない。同一入力でも `noul` / `score` は ±0.02〜0.05 揺れるため境界に余裕を持たせる
- 複数の `noul` を組み合わせる場合も、いずれかが中間帯なら入力全体を別経路へ送る構成が安全

```python
YES, NO = 0.7, 0.3
wants_human = answers["q00"]["noul"]
repeat = answers["q01"]["noul"]
if NO < wants_human < YES or NO < repeat < YES:
    send_to_review(msg)
elif wants_human >= YES:
    route_to_agent(msg, priority="high" if repeat >= YES else "normal")
else:
    route_to_bot(msg)
```

## `confidence` の意味と計算式

`confidence` は `probabilities` 分布の尖り具合を 0〜1 に正規化した指標であり、「選んだ答えが正しい確率」ではない。`choice` と `score` にのみ存在し、`noul` にはない (`noul` 自体が確率)。

- **`choice`** (選択肢 `n` 個、最大確率 `p_max`): `(p_max − 1/n) / (1 − 1/n)`。最大確率のみで決まるため、選択肢数が固定なら `confidence` と `p_max` は等価。同じ `confidence = 0.5` でも 2 択なら `p_max = 0.75`、10 択なら `p_max = 0.55` になる
- **`score`** (level `0`〜`n−1`、最頻 level `m`): `max(0, 1 − Σ p_i·|i − m| / MAD_unif)`、ただし `MAD_unif = (1/n) Σ |i − (n−1)/2|`。隣接 level への割れでは下がりにくく、両端へ割れると 0 になる。隣接 2 level に半々で割れた場合 (`score` が level 間に来る) は `confidence` だけでは見抜けないため、決め手となる level の確率を確認する
- **`noul` の相当指標**: 必要な場合は `|2p − 1|` (`choice` の式を 2 択へ適用したものと同一尺度)
- API が返す `confidence` は上式と丸め誤差 (±0.005) の範囲で一致する。用途に応じて `probabilities` から別統計量 (最大確率、1 位と 2 位の比など) を自前計算してよい
- 低い `confidence` は「自動実行を避ける信号」であると同時に「質問設計の欠陥信号」でもある。同じ質問で低 `confidence` が多発する場合は、複数論点の混在または `state` 外の暗黙前提を疑い、質問を分解する

## テンプレートの静的 lint

リクエストから `state` を除いたテンプレート (`{"model", "questions"}` JSON) は、Jev 呼び出し前に静的検査できる。`lab-jev` リポジトリの `bin/jev-lint <template.json>...` が以下を検査し、警告があれば終了コード 1 を返す。

| 検査項目 | 理由 |
|---|---|
| `model` がバージョン ID (`jev-X.Y.Z`) か | エイリアスは参照先が変わり回答が変動する |
| `instructions` が存在するか | 質問 ID はモデルへ送られず、問いは `instructions` にしか書けない |
| `instructions` にリスク選好・価値判断の語 (`better than` / `prefer` / 「安全」等) がないか | 価値判断は事実の問いへ分解しコードで合成する |
| `instructions` / `criteria` の地の文が CJK でないか | 日本語質問文は `noul` を大きく崩す (入力語の引用例は許容) |
| `noul` の `criteria` が `{true, false}` 入れ子か、`true` / `false` が質問直下にないか | 質問直下の `true` / `false` は HTTP 200 のまま黙って無視される |
| `choice` の選択肢数が 2〜255 個か | 256 個以上は HTTP 400 |
| `choice` に範囲外の受け皿 (`none` / `other` / `unknown` 等の選択肢、または該当判定の companion `noul`) があるか | `choice` は範囲外入力にも高確率で何かを選ぶ |
| `score` の level が 2〜10 段か | 11 段以上は HTTP 400 |
| `box` の `model` が 1.14 以降で、対象存在判定の `noul` が同一テンプレートにあるか | `box` は対象不在でも座標を返す |
| 未知の `type` がないか | 有効な型は `choice` / `score` / `noul` / `box` の 4 種のみ |

字面ベースの検査には限界がある (例: 「CLI 設計の好み」の `prefer` のように規約テーマ説明語でも誤反応し、companion `noul` 検出も語パターン依存)。字面で拾えない「価値判断の混入」「判断軸の混在」「境界事例の不足」は、質問自体を `state` にして Jev へ `noul` で問う意味的 lint か、期待値付き入力集合 (golden) の一致率と `confidence` 分布で検証する。
