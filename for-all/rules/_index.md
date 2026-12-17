# for-all ルールのフェーズ別 index

同じルールが複数フェーズに現れるのは正常 (多重所属)。詳細は各本体を参照する。

## 設計

着手前 (判断基準):

- [[design-priority]] — 案を選ぶとき (コストで質を曲げない)
- [[design-thinking]] — フィールドや型の追加に迷ったとき、論点の責務を確認するとき

判断後 (自己点検):

- [[default-convergence-guard]] — 書いた実装が手癖のデフォルトでないか
- [[self-written-rule-blind-spots]] — 決めた規約や検査の対極漏れ確認

その他:

- [[synthesis-temptation-guard]] — ハイブリッド案を書きたくなったとき
- [[design-impl-bidirectional-check]] — 設計文書と実装の整合を取るとき
- [[interface-wording]] — API・CLI・エラー・UI の文言を決めるとき
- [[cli-design-preferences]] — CLI のサブコマンド・オプション・補完を設計するとき

## 実装

- [[design-thinking]] — 論点が作業中の関数の責務か確認するとき (責務外は一文で終える)
- [[sloppy-ai-patterns]] — sleep / polling で症状に蓋をしかけたとき
- [[test-integrity]] — テストが fail したとき・追加や削除するとき
- [[retreat-is-last-resort]] — 機能削除や仕様の限界として諦める前
- [[failure-conduct]] — 操作が失敗したとき
- [[empirical-verification]] — 挙動を根拠にするとき
- [[spec-careful-reading]] — POSIX / RFC / API doc を判断根拠にするとき
- [[document-design-rationale]] — ベストプラクティスから外れる実装を書くとき
- [[no-historical-noise]] — 変更経緯をコード・docs に書きたくなったとき
- [[tooling-tips]] — 別ディレクトリでコマンドを実行するとき
- [[temp-files]] — 一時ファイルを作るとき
- [[secret-hygiene]] — TOKEN / KEY / `.env` 等を扱うとき
- [[typescript-typing]] — TypeScript を書くとき (境界はスキーマ、他はバリデータの必要性を判断)

## コミット・プッシュ

- [[sanitize-work-identifiers]] — 業務固有名詞が成果物に混入していないか
- [[sanitize-local-paths]] — ローカル絶対パスが残っていないか
- [[no-md-html-comments]] — Markdown に HTML コメントが残っていないか
- [[secret-hygiene]] — 機微情報が diff・ログに含まれていないか
- [[no-historical-noise]] — 跡地コメント・過去仕様言及が残っていないか
- [[public-repo-contribution]] — 公共リポジトリへ PR / publish するとき

## CI・リリース

- [[notification-tips]] — 音声通知するとき、1Password エラーに遭遇したとき
- [[empirical-verification]] — 失敗を推測で片付けそうなとき
- [[public-repo-contribution]] — 公共パッケージリポジトリへ publish するとき

## レビュー

- [[report-and-decomposition-form]] — 状況・原因・複数案を報告するとき
- [[no-hard-wrap]] — Markdown を書く・話すとき (文中改行禁止)
- [[no-md-html-comments]] — HTML コメントが混入していないか
- [[failure-conduct]] — 失敗したとき (反省文禁止)
- [[design-impl-bidirectional-check]] — 「設計済み = 実装済み」と推定しないため
- [[test-integrity]] — テストの green・ignore を検分するため
- [[typescript-typing]] — TypeScript の diff に `as` / `unknown` 引数 / 手書き型ガードが無いか
- [[self-written-rule-blind-spots]] — チェックリストの片面性を疑うため

## 運用・インフラ

- [[claude-config-dir-isolation]] — `~/.claude` 汚染対策、別環境のリポジトリを操作するとき
- [[classifier-notes]] — classifier への説明の記述先 (`autoMode` か `settings.local.json`) を決めるとき、止められたとき (止められたセッション自身が許可を求める)
- [[tooling-tips]] — 別ディレクトリ実行と direnv
- [[temp-files]] — worker や起動プロセスの置き場を決めるとき
- [[secret-hygiene]] — credential の受け渡し経路を決めるとき
- [[notification-tips]] — 音声通知と不在時の振る舞い

## メタ (ルール・docs 運用)

- [[work-principles]] — 指示遵守・サブエージェント委譲
- [[language-settings]] — 書く・話す・考えるとき (日本語思考、術語を言い直さない、造語禁止、相手の語を言い換えない)
- [[rule-writing-guidelines]] — rule / skill / 参照知識を編集・改廃するとき
- [[no-hard-wrap]] — 行長揃えの改行禁止
- [[no-md-html-comments]] — Markdown の HTML コメント禁止
- [[knowledge-guide]] — 覚えておくべき事実に気づいたとき (参照知識の 3 層)
- [[research-documentation]] — 調査・検証結果を記録するとき
- [[no-historical-noise]] — docs に過去経緯の narrative を書きたくなったとき
- [[self-written-rule-blind-spots]] — ルールを起草した直後
- [[kawaz-identity]] — 対外文書で kawaz を表記するとき
