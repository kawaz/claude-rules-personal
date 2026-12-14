# 横断メモの索引

エントリ形式は `- [slug](<slug>.md) — 1 行要旨。` とする (常時ロードのため発火語行は持たない)。

- [bun-install-hangs-on-ipv6-blackhole](bun-install-hangs-on-ipv6-blackhole.md) — `bun install` が IPv6 断で止まる時の回避手順。
- [ai-cli-pass-long-text-by-file](ai-cli-pass-long-text-by-file.md) — AI が長文を渡す自作 CLI はファイルパスで受ける。
- [commit-push-scope-by-repo-kind](commit-push-scope-by-repo-kind.md) — リポジトリ種別ごとの commit / push 許可範囲。
- [ccmsg-backtick-command-substitution](ccmsg-backtick-command-substitution.md) — ccmsg 本文のバッククォートがコマンド置換で消える罠と回避策。
- [no-chat-refs-in-docs](no-chat-refs-in-docs.md) — docs に room・メッセージ番号を書かず日付と要点だけ残す。
- [grep-wrapper-skips-binary-looking-files](grep-wrapper-skips-binary-looking-files.md) — Bash の `grep` ラッパは NUL 入り・ignore 済みファイルを無言で飛ばす。
- [webui-modern-platform-first](webui-modern-platform-first.md) — webui はモダン CSS / JS (Baseline 基準) を使い古いハックを避ける。
- [index-lines-terse](index-lines-terse.md) — 索引の 1 行は用途だけ短く書き、要約を詰めない。
- [latest-practice-lives-in-active-project](latest-practice-lives-in-active-project.md) — 最新知見は着手中のプロジェクトにあり、reference は遅れる前提で扱う。
- [workboard-personal-scheduling](workboard-personal-scheduling.md) — 翌日以降の予定は `workboard-personal/main` に ccmsg で送る。
- [classifier-blocks-batches](classifier-blocks-batches.md) — classifier に止められやすいバッチ操作の分割と通し方。
- [no-tz-change-on-running-servers](no-tz-change-on-running-servers.md) — 稼働中サーバのタイムゾーンを勝手に変えない。
- [macos-bind-privileged-port](macos-bind-privileged-port.md) — macOS の非 root で特権ポートを使う時は全 IF listen と送信元 IP 絞り込み。
- [acme-dns01-least-privilege](acme-dns01-least-privilege.md) — ACME DNS-01 用 IAM を対象ゾーンの TXT と `_acme-challenge.` 名に絞る。
- [strip-forwarded-headers-for-naive-backend](strip-forwarded-headers-for-naive-backend.md) — 転送ヘッダを誤認する backend には reverse proxy で転送ヘッダをすべて剥がす。
- [cargo-build-fails-under-bare-git-guard](cargo-build-fails-under-bare-git-guard.md) — 自前 `.git` の無い jj workspace で `cargo build` が bare ガードに当たる時の回避策。
- [teammate-resume-after-process-restart](teammate-resume-after-process-restart.md) — 再起動後の teammate は spawn 時の `agentId` 宛 `SendMessage` で再開できる。
- [xdg-override-breaks-jj-ignore](xdg-override-breaks-jj-ignore.md) — `XDG_CONFIG_HOME` 上書きシェルで `jj` を叩くと ignore 対象が取り込まれる罠。
- [mythos-for-defensive-security-projects](mythos-for-defensive-security-projects.md) — 防御的セキュリティ対策が要るプロジェクトでは fable の代わりに mythos を使う。
- [session-loses-dns-and-keychain-after-relogin](session-loses-dns-and-keychain-after-relogin.md) — ログアウト・ログイン後に名前解決と Keychain が使えなくなったら、自分のセッションを再起動する。
