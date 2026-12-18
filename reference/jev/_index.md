# Jev (TypeSafe AI の判断専用 API)

文章を生成せず、`state` に対する型付き質問 (`choice` / `score` / `noul` / `box`) へ確率付きの答えを返す API。判定機・ルーティング・lint へ組み込む際に参照する。

- [question-design](question-design.md) — 答えの構造からの型選定、1 問 1 論点への分解、fan-out、Noul / Choice / Score の設計、範囲外入力の受け皿 (companion Noul / `none`)。
  Choice か Score か, Noul, 質問を分解, 複合的な判断, 範囲外入力, none の選択肢, companion Noul, 選択肢の順序, 質問 ID, instructions, criteria, 字面どおり
- [request-and-state](request-and-state.md) — model のバージョン ID 固定と LTSafe、オブジェクト形式 `state` とキー明示、日本語入力の扱い、制限・料金・endpoint・ステータスコード、画像・Box・long context。
  jev-latest, 版 ID, jev-1.16.0, LTSafe, 廃止予告, 版の移行, api.us, 処理地域, state の渡し方, オブジェクト, バッククォート, 日本語, CJK, 英語で書く, 料金, レート制限, 529, 429, max_tokens_exceeded, Danger Zone, assets, box
- [answers-and-lint](answers-and-lint.md) — 型ごとのしきい値設計、`confidence` の定義と計算式、テンプレートの静的 lint 検査項目。
  しきい値, 0.7, 0.3, 中間帯, confidence, probabilities, 確率との違い, 人に回す, jev-lint, テンプレの検査, golden
