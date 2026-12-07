# for-all ルールのフェーズ別 index

同じルールが複数フェーズに現れるのは正常 (多重所属)。詳細は各本体を参照する。

## 設計

着手前 (判断基準):

- [[design-priority]] — コストを理由に設計の質を曲げない
- [[design-thinking]] — フィールド追加と責務境界の見極め

判断後 (自己点検):

- [[default-convergence-guard]] — 手癖のデフォルト実装への警戒
- [[self-written-rule-blind-spots]] — 規約や検査の対極漏れ確認

その他:

- [[synthesis-temptation-guard]] — ハイブリッド案を書きたくなったとき
- [[design-impl-bidirectional-check]] — 設計文書と実装の双方向整合
- [[interface-wording]] — API・CLI・エラー・UI の文言設計
- [[cli-design-preferences]] — CLI のサブコマンド・オプション・補完設計

## 実装

- [[design-thinking]] — 作業箇所の責務内外の見極め (責務外は一文で終える)
- [[sloppy-ai-patterns]] — sleep / polling で症状に蓋をしかけたとき
- [[test-integrity]] — テスト失敗時・追加や削除の規律
- [[retreat-is-last-resort]] — 機能削除や仕様の限界として諦める前
- [[failure-conduct]] — 失敗時の停止と報告 (慌てて復旧しない)
- [[empirical-verification]] — 挙動根拠の実機確認 (推測禁止)
- [[spec-careful-reading]] — POSIX / RFC / API doc の精読
- [[document-design-rationale]] — ベストプラクティス外の設計意図記録
- [[no-historical-noise]] — 変更経緯をコード・docs に残さない
- [[tooling-tips]] — 別ディレクトリでのコマンド実行
- [[temp-files]] — 一時ファイル・ディレクトリの置き場
- [[secret-hygiene]] — TOKEN / KEY / `.env` 等の扱い
- [[typescript-typing]] — TypeScript の型水準 (境界スキーマ、`as` / `any` / `!` 禁止)

## コミット・プッシュ

- [[sanitize-work-identifiers]] — 業務固有名詞の公開混入防止
- [[sanitize-local-paths]] — ローカル絶対パスの残存確認
- [[no-md-html-comments]] — Markdown の HTML コメント禁止
- [[secret-hygiene]] — 機微情報の diff・ログ露出防止
- [[no-historical-noise]] — 跡地コメント・過去仕様言及の除去
- [[public-repo-contribution]] — 公共リポジトリへの PR / publish

## CI・リリース

- [[notification-tips]] — 音声通知 (ccmsg の say) と 1Password エラー対応
- [[empirical-verification]] — 失敗の推測処理禁止
- [[public-repo-contribution]] — 公共パッケージリポジトリへの publish

## レビュー

- [[report-and-decomposition-form]] — 状況・原因・複数案の構造化報告
- [[no-hard-wrap]] — Markdown や会話での文中改行禁止
- [[no-md-html-comments]] — HTML コメントの混入検査
- [[failure-conduct]] — 失敗時の停止・報告・反省文禁止
- [[design-impl-bidirectional-check]] — 「設計済み = 実装済み」の推定禁止
- [[test-integrity]] — テストの green・ignore の検分
- [[typescript-typing]] — `as` / `unknown` 引数 / 手書き型ガードの検査
- [[self-written-rule-blind-spots]] — チェックリストの片面性点検

## 運用・インフラ

- [[claude-config-dir-isolation]] — `~/.claude` 汚染対策と別環境操作
- [[classifier-notes]] — auto mode classifier 設定先と許可要求 (迂回・伝言禁止)
- [[tooling-tips]] — 別ディレクトリ実行と direnv
- [[temp-files]] — worker や起動プロセスの一時置き場
- [[secret-hygiene]] — credential の受け渡し経路
- [[notification-tips]] — 音声通知と不在時の振る舞い

## メタ (ルール・docs 運用)

- [[work-principles]] — 指示遵守・TODO・サブエージェント委譲
- [[language-settings]] — 日本語思考・自然な技術用語・造語禁止
- [[rule-writing-guidelines]] — rule / skill / 参照知識の編集・改廃
- [[no-hard-wrap]] — 行長揃えの改行禁止
- [[no-md-html-comments]] — Markdown の HTML コメント禁止
- [[knowledge-guide]] — 参照知識の 3 層 (`reference` / `memory` / `privacy`)
- [[research-documentation]] — 調査・検証結果の記録
- [[no-historical-noise]] — 過去経緯 narrative の禁止
- [[self-written-rule-blind-spots]] — 起草直後の対極確認
- [[kawaz-identity]] — 対外文書での kawaz 本人表記
