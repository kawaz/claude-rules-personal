# 参照知識の索引

単独ファイルが大きくなったらトピックディレクトリへ分割し、`<topic>/_index.md` を索引にする (詳細は `rules-authoring/reference-layout`)。

## エージェントの心得・ユーザ固有文書

- [delegation](delegation/_index.md) — サブエージェント委譲の指針 (worker 選定・入力見積り・フェーズ・立て直し)。
- [doc-proofreading](doc-proofreading/_index.md) — 別エージェントへの文書校正・レビュー依頼手順とテンプレート。
- [design-spec](design-spec/_index.md) — 設計文書 (DR・プロトコル・仕様) の執筆とレビュー基準。
- [session-state](session-state/_index.md) — 新セッションへの作業引き継ぎ手順 (ライブ引き継ぎ・状態ファイル)。
- [rules-authoring](rules-authoring/_index.md) — rule・skill・reference・memory の分類・構成・索引規約。
- [findings-recording](findings-recording.md) — 調査・検証結果を `docs/findings/` へ残すテンプレートと委譲手順。
- [dev-pub-repos](dev-pub-repos/_index.md) — `<name>-dev` (private) と公開版 `<name>` の分け方、公開する物と `-private` の置き場、写す道具。
- [role-main](role-main/_index.md) — 統括メインがセッション開始時に読むロードリスト。

## 成果物の書き方

- [testing](testing/_index.md) — テストの考え方・網羅観点・仕様コメント・flaky 対処 (テストに限らず、コードを書く・修正する・設計する時も読む)。
- [docs-authoring](docs-authoring/_index.md) — `docs/` 配下の配置・テンプレート・翻訳ペア・`QUESTIONS.md` 運用。
- [webui-structure](webui-structure.md) — kawaz 製 webui の構成・コンポーネント・画面設計 (dialog・modal・状態表現)。
- [modern-web-guides](modern-web-guides.md) — HTML / CSS / JS の UI 実装前に引くモダン仕様ガイド (dialog・popover・a11y)。
- [artifacts](artifacts/_index.md) — 動作する HTML / JS / CSS の提示と期限付き共有 URL (`artifacts-share`)。

## 設計パターン集

- [app-file-placement](app-file-placement.md) — アプリの設定・データ・状態・キャッシュ・socket の XDG 配置。
- [unix-socket-path](unix-socket-path.md) — Unix socket パスが `sun_path` 上限を超える時の回避策 (`sockat`)。
- [cli-design](cli-design/_index.md) — kawaz 製 CLI の設計方針と常駐プロセスの `daemon` / `service` 体系。
- [library-api-design](library-api-design.md) — ライブラリの公開 API を決める時の判断 (指標を単体で評価しない、利用者のコードから比べる)。
- [duckdb](duckdb/_index.md) — Parquet 蓄積と DuckDB / DuckDB-WASM によるログ集計・可視化。
- [proxy-dump-design](proxy-dump-design/_index.md) — proxy / gateway に時限・容量上限付きの一時通信ダンプを付ける設計。
- [auth-patterns](auth-patterns/_index.md) — 認証設計パターン (passkey・複数タブ refresh・webhook JWS・peer 認証)。
- [crypto-key-management-glossary](crypto-key-management-glossary/_index.md) — 暗号・鍵管理の用語集と推奨選定 (KDF・AEAD・HPKE・PQC・SE・FIDO)。
- [p256-pqc-migration](p256-pqc-migration.md) — ECDSA P-256 の利用期限と耐量子暗号への移行方針 (2027-03-15 含む)。
- [macos-process-protection](macos-process-protection/_index.md) — macOS で秘密を持つプロセスを同 uid の他プロセスから守る条件 (M1〜M8・検証)。
- [bark-push](bark-push.md) — Bark を使ったスマホ通知の組み込み手順。
- [local-translate](local-translate.md) — `translate-server` によるローカル英日翻訳 (OpenAI 互換 API・段落分割)。
- [claude-mods](claude-mods/_index.md) — Claude Code の plugin・hook・mod (function hooks) の開発ガイド。

## 特定ツール・作業・言語

- [direnv-exec-cwd](direnv-exec-cwd.md) — 別ディレクトリでのコマンド実行と `direnv exec` の使い分け。
- [macos-signing](macos-signing/_index.md) — macOS 配布物の署名・notarize・TCC・System Extension ガイド。
- [default-convergence](default-convergence/_index.md) — 手癖のデフォルト実装に流れやすいパターン一覧 (Rust / Go / TS)。
- [typescript](typescript/_index.md) — TypeScript の境界スキーマ parse・型水準・lint 設定。
- [vcs](vcs/_index.md) — jj / git の構成判別・コミット・組み替え・復旧・越境 push。
- [justfile](justfile/_index.md) — justfile の書き方・リリースパイプライン・`just watch` 運用。
- [gh-ops](gh-ops/_index.md) — GitHub 画像添付 / 取得と Homebrew tap デプロイ鍵の運用。
- [x-posts](x-posts/_index.md) — X (Twitter) 投稿原文・メディア・最新話題の取得手順。
- [agent-runtime](agent-runtime/_index.md) — sleep 代替・Playwright Chrome プロファイル・画面操作 (Cua Driver)・auto mode classifier 設定。
- [agy](agy/_index.md) — Antigravity CLI `agy` の非対話実行・権限・agent 運用。
- [op-run-secret-injection](op-run-secret-injection.md) — 1Password の secret を `op run` で透過的に渡す手順。
- [keychain-secrets](keychain-secrets/_index.md) — 無人実行ツール向け secret の macOS キーチェーン配置と読み出し。
- [jev](jev/_index.md) — 判断 API Jev の質問設計・state 渡し・回答パース。

## private 層 (`~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/`)

本文は private リポジトリにあり、索引のみここに写す (privacy 側の更新と同じ変更でこちらも同期する)。

- [kawaz-identity](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/kawaz-identity.md) — kawaz 本人の表記・アカウント・連絡先。
- [home-router-unifi](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/home-router-unifi/_index.md) — 自宅ルータの設定ガイド。
- [tailscale-exit-node](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/tailscale-exit-node.md) — auditor の exit node 設定と DNS の注意点。
- [1password-items](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/1password-items.md) — 署名・notarize・deploy key の 1Password 項目の保管庫 ID と項目 ID。
- [anthropic-agreements](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/anthropic-agreements/_index.md) — Anthropic との個別規約控えと利用条件。
- [family](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/family.md) — 家族の呼び名と定例予定。
- [contacts](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/contacts/_index.md) — 取引先・関係者の名簿と連絡先 (メールを送る・宛先や担当者を確認する時に読む)。
