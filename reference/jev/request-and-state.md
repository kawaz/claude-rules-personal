# Jev のリクエストと `state` の渡し方

`POST https://api.typesafe.ai/v1/systemone` へ `{"model", "state", "questions"}` (画像使用時は `assets` も) を送信する。質問の組み立て方は [question-design](question-design.md) を参照。

## `model` はバージョン ID で固定する

- エイリアス (`jev-latest` / `jev-preview`) は新バージョン公開時に指す先が切り替わり、コード変更なしに挙動が変わる。閾値を調整したテンプレートでは必ずバージョン ID (`jev-1.14.0` 等) を指定する
- 応答の `model` フィールドに実際に回答したバージョン ID が返るため、判定結果と合わせて記録する
- エイリアスの現行参照先は `GET /v1/models` からは確認できない (一覧にはエイリアスのみ返り、`release_date` も参照先を示さない)。エイリアスで 1 回リクエストして応答の `model` で確認する
- バージョン更新時は、期待値付き入力集合 (golden) を旧版・新版で並列評価し、閾値を見直してから切り替える
- 廃止は事前予告制 (公式ドキュメント上、1.13 は 60 日前、1.14 は 30 日前に通知)

## `state` はオブジェクト化し質問からキーで名指す

- `state` には文字列・JSON オブジェクト・配列を渡せる。複数要素がある場合は名前付きキーを持つオブジェクトにする (`{"message": ..., "posted_at": ..., "channel": ...}`)
- 質問文ではバッククォート付きキー (`` `customer` ``、`` `ticket.messages[0].text` ``) で判定対象箇所を名指す。複数の話者や文書が並ぶ `state` で名指ししないと他要素に引きずられる (「客は返金不要、担当者が返金を提案」に対する「返金を求めているか」の `noul`: `customer` 名指しで 0.02、「the message」では 0.15〜0.20)
- 精度に効くのは対象の名指し自体であり、オブジェクト形式であること自体は必須ではない (文字列 `state` でも「the customer」と書けば同等だが、オブジェクト化するとキー名分のトークンがわずかに増える)
- 判断に無関係な情報は `state` から削る。ノイズが増えるほど精度が落ちるため、事前にコードで必要フィールドだけ抽出する
- 日付や数値の比較が必要な場合は、コード側で計算済みの値や名前付き区分 (「期限切れ」「今週」) へ変換してから渡す

### シェルからの送信

`state` は JSON ファイルとして作成し、`jq` の `--slurpfile` でリクエストへ合成する (`--rawfile` を使うと JSON 全体が単一文字列になりオブジェクトとして届かない)。

```bash
# state.json は {"message": "...", "posted_at": "..."} のような JSON 値
jq -n --slurpfile t template.json --slurpfile s state.json '$t[0] + {state: $s[0]}' > req.json
curl -sS https://api.typesafe.ai/v1/systemone \
  -H "Authorization: Bearer $TYPESAFE_API_KEY" -H 'Content-Type: application/json' -d @req.json
```

業務メッセージ等の本文はコマンド引数 (argv) に載せずファイル経由で渡す。API キーの注入方法は [op-run-secret-injection](../op-run-secret-injection.md) を参照。

## CJK (日本語) 入力の扱い

- **`instructions` と `criteria` は英語、`state` は日本語原文のまま**渡す。この構成なら同一内容の英語 `state` とほぼ同等の結果になる (`noul` 差は平均 0.02、`choice` は一致、`score` 差は平均 0.1 程度)
- `instructions` や `criteria` まで日本語にすると `noul` が大きく崩れる (「人間の担当者を求めているか」で非該当文が 0.01〜0.11 から 0.13〜0.81 へ上昇。1.14 の多言語改善後も未解消)
- 英文 `instructions` 内に日本語の具体語を引用する (「treat 休みます / 早退します as ...」) 手法は、日本語特有の言い回しの境界を伝える用途に有効
- `score` は言語間で 0.1〜0.5 程度ずれる場合があるため、日本語入力向けの閾値は必ず日本語データで実測して決める

## 制限・料金・ステータスコード

| 項目 | 仕様 |
|---|---|
| 料金 | 入力 $0.042 / MTok、出力無料 |
| コンテキスト上限 | リクエスト全体 64k tokens、`state` + 質問 1 件あたり 32k tokens |
| 質問数 | 上限なし (コンテキスト範囲内) |
| `choice` 選択肢数 | 1〜255 |
| `score` 段数 | 1〜10 |
| ボディ上限 | 32 MiB (`Content-Encoding: gzip` / `zstd` 対応) |
| ネスト上限 | `state` / `instructions` / `criteria` は 64 段まで |
| レート制限 | 組織単位。developer console のみで確認可能 (レスポンスヘッダには出ない) |
| レイテンシ | 中央値 170 ms 前後 (日本から) |

- **主なステータスコード**: `400` (不正リクエスト: 未知の型、画像ヘッダ欠落等)、`401`、`413` (サイズ超過)、`415`、`422` (バリデーションエラー、フィールド詳細付き)、`429` (レート制限、`retry-after` に従う)、`529` (過負荷)。リトライ対象は `429` と `529`
- トークン上限超過時は、正確な事前トークン見積もりを作るより質問集合を半分に分割して再送する方が実装・運用コストが低い

## 実験機能 (Danger Zone)

公式に本番品質外と明記されている機能で、専用ヘッダを付けたリクエストでのみ有効になる。

- **画像**: ヘッダ `TypeSafe-Danger-Zone-Images: true`。トップレベル `assets` に `{"<名前>": {"type": "image", "format": "png", "data_base64": "..."}}` を配置し、`state` / `instructions` / `criteria` から名前参照する。PNG / JPEG 対応、1 枚 16 MiB まで、1 辺 280〜1568 px (280 px 未満は `400`)。入力トークンと同一単価で課金。`jev-1.13.0` でも利用可能
- **Box**: 画像内の矩形座標を返す。`jev-1.14.0` 以降のみ (1.13 へ送ると `400`)。対象が写っていなくても必ず座標を返すため、「`photo` に X が写っているか」の `noul` を同一リクエストに含め、`yes` のときだけ `box` を採用する
- **long context**: ヘッダ `TypeSafe-Danger-Zone-Long-Context: true` でリクエスト・質問双方の上限が 262k tokens になる。単価は同じだが低速かつ精度低下するため、長文はまず分割して問う設計を検討する
