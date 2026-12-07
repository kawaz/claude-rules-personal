# 参照知識の索引

- 単独ファイルが大きくなったら整理分割しトピックにする。
- トピックは `<topic>/_index.md` から個別ファイルを読む形。runbook用スクリプト等のリソースも含めて良い。本文 1 枚に図などを付けるトピックは `_index.md` が本文を兼ねる。rules-authoring/reference-layout

## エージェントの心得やユーザ特有文書

- [delegation](delegation/_index.md) — サブエージェントに委譲する時 (worker 選定・移譲・入力量の見積り・作業順序・drift の立て直し) に読む。
- [doc-proofreading](doc-proofreading/_index.md) — 別エージェント (agy の neon / carbon やサブエージェント) に文書 (docs / README / メモリ / コメント等) の校正・レビューを依頼する直前に読む (手順、一時ディレクトリ、依頼文テンプレート)。
- [design-spec](design-spec/_index.md) — 設計文書 (DR / プロトコル / 仕様) を書く・レビューする時に読む。
- [session-state](session-state/_index.md) — 作業を新しいセッションへ引き継ぐ時に読む (既定は同 cwd に launch して send で渡すライブ引き継ぎ、clear / compaction 前は状態ファイル)。
- [rules-authoring](rules-authoring/_index.md) — LLM ハーネスの rule / skill / reference / memory を書く・移す・改廃する時に読む。
- [findings-recording](findings-recording.md) — 調査・検証結果を `docs/findings/` に残す時に読む (テンプレと委譲プロンプト)。
- [dev-pub-repos](dev-pub-repos.md) — 新しいプロダクトのリポを作る時、公開版へ移す時に読む (`<name>-dev` の private で開発し公開は `<name>`、識別子は開発版と公開版で分ける、秘密は ACL 付き Keychain、鍵は Secure Enclave)。
- [role-main](role-main/_index.md) — 統括メインがセッション開始時に読むロードリスト。

## 成果物の書き方

- [testing](testing/_index.md) — テストの書き方、考え方。テストに限らずコードを新規で書く・修正する・設計するなら読む。
- [docs-authoring](docs-authoring/_index.md) — `docs/` 配下に何かを書く・置き場に迷う時に読む (構造・テンプレ・翻訳ペア・質問・裁定待ち・QUESTIONS.md)。
- [webui-structure](webui-structure.md) — kawaz 製 webui の構成 (部品とトークンを 1 か所、ビルド可、hash 付き URL) と画面の組み方 (1 画面に置きすぎない、操作は dialog に分離、modal は背景 inert で狭い幅は全画面、中間幅の検証、状態ラベルと無効化の表現、textarea、複数案の選び方)。
  発火語: webui, 管理画面, dialog, モーダル, コンポーネント, デザイントークン, Bun.build, 1 画面に置きすぎ, 操作ボタンの置き場, 状態ラベル, デザイン案の比較
- [modern-web-guides](modern-web-guides.md) — HTML / CSS / クライアント側 JS で UI を実装・修正する前に、該当機能の実装ガイドを引く (dialog, popover, forms, a11y)。
- [artifacts](artifacts/_index.md) — HTML / JS / CSS 等の生ファイルを動作する形でユーザに見せたい時、tailnet の外の人に期限付きの公開 URL で共有したい時に読む (`artifacts/` workspace, artifacts-share)。

## 設計パターン集

- [app-file-placement](app-file-placement.md) — アプリの設定 / データ / 状態 / キャッシュ / socket の置き場 (XDG)。
- [unix-socket-path](unix-socket-path.md) — Unix socket のパスが sun_path の上限を超える時 (sockat)。
- [cli-design](cli-design/_index.md) — kawaz 製 CLI を設計する時に読む (好み、常駐プロセスの `daemon` / `service` サブコマンド体系)。
- [duckdb](duckdb/_index.md) — 計測・ログを溜めて DuckDB で集計する置き方 (日次・月次の zstd Parquet、ブラウザの DuckDB-WASM のダッシュボード)。
- [proxy-dump-design](proxy-dump-design/_index.md) — proxy / gateway / LB に通信の一時ダンプ (時限・容量上限・自動削除つきで request / response をファイルに残す口) を付ける実装パターン。
- [auth-patterns](auth-patterns/_index.md) — 認証 (passkey 登録、複数タブの refresh、webhook 署名) の設計パターンと、今は使っていない peer 間相互認証・自分の endpoint の確定の記録。
- [crypto-key-management-glossary](crypto-key-management-glossary/_index.md) — 暗号と鍵管理の用語集 (KDF、AEAD、鍵の包み方、HPKE、署名、耐量子暗号、PAKE、SE / TPM、FIDO。用語ごとの保証・弱点・新規開発での推奨)。
- [p256-pqc-migration](p256-pqc-migration.md) — ECDSA P-256 をいつまで使えるか・何へ移すか (Chrome の P-256 CA 信頼停止 2027-03-15、TLS の `X25519MLKEM768`、ES256 / ML-DSA、Secure Enclave の鍵、メールサーバの証明書)。
- [macos-process-protection](macos-process-protection/_index.md) — macOS で秘密 (鍵、token、判定の結論) をメモリに持つ daemon / agent / CLI を、同じ uid の他のプロセスから守る最低限の条件と、守りを確かめる時の決まり (hardened runtime, entitlement, data protection keychain の access group, Keychain の ACL, 入力をコードとして実行する口)。
- [bark-push](bark-push.md) — ユーザへのスマホ通知をアプリに組み込みたい時に読む。
- [local-translate](local-translate.md) — 英文をクラウドを使わずに日本語へ訳したい時に読む (translate-server、OpenAI 互換 API、`chat_template_kwargs`、段落分割の指針)。
  発火語: 翻訳, 英日, translate-server, PLaMo, thinking の翻訳, 日英混在, 常体 / 敬体, glossary
- [claude-mods](claude-mods/_index.md) — Claude Code の plugin / hook / mod (function hooks) を開発・修正する時に読む。

## 特定ツール・作業・言語

- [direnv-exec-cwd](direnv-exec-cwd.md) — プロジェクト外パスでのコマンド実行方法 (gh トークン、ssh key の不一致で困った時にも)。
- [macos-signing](macos-signing/_index.md) — macOS 配布物に署名・notarize する時に読む (codesign, notarize, Gatekeeper, TCC)。
- [default-convergence](default-convergence/_index.md) — Rust / Go / TypeScript のコードを書く前に読む、手癖のデフォルトに流れやすい書き方の言語別一覧。
- [typescript](typescript/_index.md) — TypeScript で型・スキーマ・lint を書く時に読む (valibot, zod, `as` を書きたい, unknown を受ける)。
- [vcs](vcs/_index.md) — jj / git でコミット・組み替え・復旧・リポジトリセットアップ・越境 push (構成の見分け方から)。
- [justfile](justfile/_index.md) — justfile を書く時と、push 後のリリース / watch で詰まった時に読む。
- [gh-ops](gh-ops/_index.md) — GitHub の画像添付・取得手順、homebrew tap への push で詰まった時に読む。
- [x-posts](x-posts/_index.md) — X（Twitter）の投稿原文・メディアと、最近の話題・動画内容を調べる時に読む (x.com, x_search, Grok)。
- [agent-runtime](agent-runtime/_index.md) — 待ち方 (sleep の代替)、ブラウザ自動化のプロファイル、auto mode classifier の設定で迷った時に読む。
- [agy](agy/_index.md) — Antigravity の CLI `agy` で Gemini 等の別のモデルに仕事を出す時に読む (非対話、権限、agent / workflow、Claude Code から回す台)。
- [op-run-secret-injection](op-run-secret-injection.md) — 1Password の secret をコマンドに渡す時に読む (op run, `op://`)。
- [keychain-secrets](keychain-secrets/_index.md) — 自作ツールが無人で読む secret をキーチェーンに置く・読む時に読む (security, launchd, 定時実行)。
- [jev](jev/_index.md) — TypeSafe AI の判断 API Jev に質問を組む・答えを読む時に読む (Choice / Score / Noul, state, confidence)。

## private 層 (`~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/`)

本文は private リポにあり、索引だけをここに写す (privacy 側の `reference/_index.md` を更新したら同じ変更でこちらも更新する)。

- [kawaz-identity](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/kawaz-identity.md) — kawaz 本人に関する情報 (署名、所属、読み、メアド、各種サイトのアカウント等)。
- [home-router-unifi](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/home-router-unifi/_index.md) — 自宅ルータの設定ガイド
- [tailscale-exit-node](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/tailscale-exit-node.md) — auditor を exit node に使う時の設定と DNS の罠
- [anthropic-agreements](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/anthropic-agreements/_index.md) — Anthropic と個別に結んだ規約の控えと、利用時に守る条件。
- [family](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/family.md) — 家族の呼び名 (父 / こちゃ / なお) と family カレンダーの定例予定。
- [contacts](~/.local/share/repos/github.com/kawaz/privacy-personal/main/reference/contacts/_index.md) — 取引先・関係者の名簿 (誰が・どのアドレスで・どの組織の人か)。メールを送る・宛先や担当者を確かめる時に読む。
