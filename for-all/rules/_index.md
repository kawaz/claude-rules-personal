# for-all ルールのフェーズ別 index

同じルールが複数フェーズに出るのは正常 (多重所属)。判断の中身は各本体を見る。

## 設計

着手前 — 判断基準 (意思決定の入力):

- [[design-priority]] — 案を選ぶとき、コストを理由に質を曲げないため
- [[design-thinking]] — 構造・フィールド・型を足すか迷ったとき、気づいた論点が作業箇所の責務かを確かめるとき

判断後 — 自己点検 (出力の検証):

- [[default-convergence-guard]] — 書いた実装が手癖のデフォルトでないか
- [[self-written-rule-blind-spots]] — 決めた規約・check の対極が漏れていないか

その他:

- [[synthesis-temptation-guard]] — 複数案を比較して「ハイブリッド」を書きたくなったとき
- [[design-impl-bidirectional-check]] — 設計文書と実装の整合を取るとき
- [[interface-wording]] — API・CLI・エラー・UI の文言を決めるとき
- [[cli-design-preferences]] — CLI のサブコマンド・オプション・補完を設計するとき

## 実装

- [[design-thinking]] — 気づいた論点が、今触っている関数・crate の責務かを確かめるとき (責務外は一文残して終える)
- [[sloppy-ai-patterns]] — sleep / polling 等で症状に蓋をしかけたとき
- [[test-integrity]] — テストが fail したとき / テストを追加・削除するとき
- [[retreat-is-last-resort]] — 機能削除・仕様の限界として諦めたくなったとき
- [[empirical-verification]] — 挙動を根拠にするとき (推測でなく実機で)
- [[spec-careful-reading]] — POSIX / RFC / API doc を判断根拠にするとき
- [[document-design-rationale]] — ベストプラクティスから外れる実装を書くとき
- [[no-historical-noise]] — 変更経緯をコード・docs に書きたくなったとき
- [[tooling-tips]] — 別ディレクトリでコマンドを実行するとき
- [[temp-files]] — 一時ファイルを作るとき (テスト・実験環境含む)
- [[secret-hygiene]] — TOKEN / KEY / .env 等を扱うとき
- [[typescript-typing]] — TypeScript を書くとき (外部入力・プロトコルの境界ではスキーマで parse、それ以外はバリデータの必要性を判断、`as` / `any` / `!` 禁止)

## コミット・プッシュ

- [[sanitize-work-identifiers]] — 業務固有名詞が成果物に混ざっていないか
- [[sanitize-local-paths]] — `/Users/kawaz` 等の絶対パスが残っていないか
- [[no-md-html-comments]] — md に HTML コメントが残っていないか
- [[secret-hygiene]] — 機微情報が diff・log に乗っていないか
- [[no-historical-noise]] — 跡地コメント・過去仕様言及が残っていないか
- [[public-repo-contribution]] — 公共リポへ PR / publish するとき

## CI・リリース

- [[notification-tips]] — 音声通知 (ccmsg の say ツール)・1Password エラーに遭ったとき
- [[empirical-verification]] — 失敗を「たぶんこう」で片付けそうなとき
- [[public-repo-contribution]] — 公共パッケージリポへ publish するとき

## レビュー

- [[feedback-evaluation]] — ユーザの意見・提案を取り入れる前の賛否表明
- [[questions-are-not-instructions]] — ユーザの質問・感想を受けたとき (評価を返して止まる。指示と取って動かない)
- [[discussion-style]] — 議論レーンでの応答 (畳まない / 走らない)
- [[report-and-decomposition-form]] — 状況・原因・複数案を報告する形
- [[no-hard-wrap]] — md を書く・話すとき (文中改行しない)
- [[no-md-html-comments]] — md に見えない記述 (HTML コメント) が紛れていないか
- [[no-excessive-apology]] — 指摘・「なんで?」を受けたとき
- [[design-impl-bidirectional-check]] — 「設計済み = 実装済み」と推定しないため
- [[test-integrity]] — テストの green / ignore の扱いを検分するため
- [[typescript-typing]] — TypeScript の diff に `as` / `unknown` 引数 / 手書きの型ガードが無いか
- [[self-written-rule-blind-spots]] — check list の片面性を疑うため

## 運用・インフラ

- [[claude-config-dir-isolation]] — `~/.claude` 汚染対策・別環境のリポを触るとき
- [[classifier-notes]] — auto mode classifier への環境説明をどこに書くか (面横断は `autoMode`、プロジェクト固有は `.claude/settings.local.json` の完全一致 allow)、止められたら迂回せず、止められたセッション自身が kawaz に許可を求める (伝言の許可は効かない)
- [[tooling-tips]] — direnv まわり
- [[temp-files]] — worker・起動プロセスの置き場を決めるとき
- [[secret-hygiene]] — credential の受け渡し経路を決めるとき
- [[notification-tips]] — 音声通知・不在時のふるまい

## メタ (ルール・docs 運用そのもの)

- [[work-principles]] — 全フェーズ横断の作業原則 (指示遵守 / TODO / 委譲)
- [[language-settings]] — 書く・話す・考えるとき全部 (日本語で考える、技術用語を無理に訳さない、語を作らない、相手の語を言い換えない)
- [[rule-writing-guidelines]] — rule / skill / 参照知識を書く・移す・改廃するとき (禁則と、reference の `rules-authoring` への入口)
- [[no-hard-wrap]] — rule / skill / docs の md で行長を揃える改行をしない
- [[no-md-html-comments]] — md に HTML コメントを書かない (補足は見える本文で書く)
- [[knowledge-guide]] — 覚えておくべき事実に気づいたとき (reference / memory / privacy の 3 層のパス)
- [[research-documentation]] — 調査・検証結果を記録するとき
- [[no-historical-noise]] — docs に history narrative を書きたくなったとき
- [[self-written-rule-blind-spots]] — ルールを起草した直後
- [[kawaz-identity]] — 対外文書で kawaz を表記するとき
