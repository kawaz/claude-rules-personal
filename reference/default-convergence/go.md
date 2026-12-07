# Go のデフォルト収束パターン

各項目は「危険な使い方」だけが対象。括弧内の文脈では正当。

- **呼び出し側が操作対象や文脈を失う境界**での `return err` 素通し (sentinel error、既に十分な文脈を持つ下位エラー、抽象境界で実装詳細を漏らしたくない場合は対象外)
- `interface{}` / `any` による型の曖昧化、または広すぎる interface 定義
- 復帰不能でないのに `panic` する、または `recover` で握りつぶす
- 意味の薄い `data` / `info` / `obj` 命名
- 由来不明な `context.TODO()` / `context.Background()` を関数内で生成する
- goroutine / channel の leak (cancel・close 経路を設計せず spawn する)
- 巨大な `init()` や global mutable state による初期化順序への依存
