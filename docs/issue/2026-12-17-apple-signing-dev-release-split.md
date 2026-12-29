---
title: "Apple の署名を開発用 (手元) と公開用 (CI だけ) に分け、各製品の CI を API キーの notarize に移す"
status: open
category: task
created: 2026-12-17
---

# Apple の署名を開発用 (手元) と公開用 (CI だけ) に分け、各製品の CI を API キーの notarize に移す

依頼主と決めた方針 (2026-12-16):

- 公開版の署名の証明書は CI の secrets にだけ置き、手元のキーチェーンには開発用だけを置く。開発用と公開用は Apple 側の名前がまったく同じになるので、置き場で分け、ビルドの設定では SHA-1 の指紋で指す
- notarize は App Store Connect の API キー (役割 Developer) で行う。キーの名前は `notarize@<置き場>: <対象>`。秘密を扱う物・入力やシステムに深く入る物だけ専用のキー、それ以外は `shared` (チームのアクティブなキーは最大 50)
- 1Password の題名と欄の決まり、参照は ID で書くこと: reference の `macos-signing/1password-items`。API キーの手順: `macos-signing/setup-certificates`、依頼の手順: `macos-signing/api-key-request`
- GitHub の secrets はリポごとに置く。値は 1Password の項目に保管し、そこからツールで各リポに配る

## 済んでいる物 (2026-12-16)

- 開発用の Developer ID Application (期限 2030-10-25) と Developer ID Installer (期限 2028-01-15) が手元のキーチェーンにあり、1Password の `AppleDeveloper: Certificate: …` に控えがある
- API キー 5 つ (`notarize@kawaz-mbp: shared`、`notarize@gha: shared`、`notarize@gha: zuninput`、`notarize@gha: cache-warden`、`notarize@gha: pam-passkey`) を発行し、1Password の `AppleDeveloper: APIKey: …` に入れた。手元用のキーで zuninput の dev 版の .pkg の notarize と staple が通った

## 依頼主に用意してもらう物 (Apple のサイトで、持ち主にしかできない)

今足りない物は `docs/QUESTIONS.md` の AS-C1 で依頼した (2026-12-17)。

- [ ] 公開用の Developer ID Application と Developer ID Installer の証明書 (AS-C1 の a・b)。CSR と秘密鍵 (RSA 2048) は zuninput-dev の `tmp.local/78f13f44-8e76-468d-b5b4-fe3fcb2bfbf6/release-csr/` に作った。`.cer` を受け取ったら p12 にして 1Password に入れ、鍵と `.cer` を消す。この置き場はセッションが終わって 10 日で自動で消えるので、依頼主がサイトで使う前に無くなっていたら、同じ種類の鍵と CSR を作り直し、AS-C1 のパスを直す
- [ ] 専用の API キー 5 つ (AS-C1 の c〜g: authsock-warden、hyoui、llm-gateway、findmy、shhcast)
- [ ] 開発用と本番用の identifier と Developer ID の profile (AS-C1 の h・i: cache-warden、hyoui)
- [ ] 各製品の CI を API キーに移し終えた後の、App 用パスワード 3 つ (CICD Notarization on GitHub、llm-gateway、LaserGuide) の無効化 (Apple ID の管理画面)
- [ ] 後で要る物 (今は頼まない。各製品の計画が決まった時に頼む): findmy の本番用の identifier と profile (公開版を配る時)、shhcast の開発用と本番用 (bundle ID が決まった時)、pam-passkey の本番用 (helper を app の形にすると決めた時)

### 洗い出しの結果 (2026-12-17)

- 署名と notarize を CI で行っているのは jj-worktree、llm-gateway、authsock-filter (archived)、authsock-warden、sockat-rs、hyoui、LaserGuide、cache-warden (公開リポの旧い workflow)。どれも Apple ID と App 用パスワードで notarize し、API キーを使うリポはまだ無い。p12 は 7 リポに別々に入っている
- 手元だけで署名するのは zuninput-dev、diskdrift-dev (notarize しない)、findmy-dev、caddy-app-proxy。shhcast-dev、pam-passkey-dev、voice-station-dev は署名の前の段
- 専用のキーにする製品の判定: 秘密を扱う物 (authsock-warden、hyoui、llm-gateway、findmy、shhcast、cache-warden、pam-passkey) と入力メソッド (zuninput)。jj-worktree、sockat-rs、LaserGuide は `shared`。authsock-filter は archived なので移さない
- profile が要る製品: cache-warden (cache-warden-dev の CW-C1)、hyoui (hyoui-dev の DR-0046)、findmy (開発用は手元にある)、shhcast、pam-passkey (後の 3 つは上の「後で要る物」)

### 証明書の上限と有効期間 (Apple の help、2026-12-17 に確認)

- Developer ID Application と Developer ID Installer は、それぞれ同時に 5 枚まで持てる。今は Application 1 枚、Installer 2 枚なので、公開用を 1 枚ずつ作れる
- 元の Developer ID の認証局は 2027-02-01 に期限が切れ、それ以降はその認証局の証明書で署名できない。手元の 2 枚は発行元の OU が `G2` なので影響しない
- G2 から発行する証明書の有効期間は 1 年で、毎年作り直す。公開用の証明書は毎年更新になり、CI の secrets と、本番用の profile (選んだ証明書が入る) も作り直しが要る見込み。配布済みのビルドに入っている profile が証明書の更新の後も有効かは未確認 (hyoui-dev の DR-0046 も同じ点を未確認としている)
- 出典: <https://developer.apple.com/help/account/certificates/create-developer-id-certificates>、<https://developer.apple.com/help/account/certificates/replace-developer-id-certificates/>

## 統括の側でやる物

- [x] 署名・notarize を使っているリポの洗い出し (上の「洗い出しの結果」)
- [x] 各リポの GitHub の secrets の棚卸し: CI のある 8 リポはどれも Apple の 6 種 (証明書 2、署名 ID、Apple ID、App 用パスワード、チーム ID) を持ち、更新日は 2025-10 から 2026-12 まで散らばる。止まっているリポは無い。authsock-filter と LaserGuide の `APPLE_DEVELOPMENT_TEAM` はどの workflow も読んでいない
- [ ] 証明書の期限の知らせに、公開用の証明書 (作ってから 1 年) を足す
- [ ] 1Password から `gh secret set` で配るスクリプト
- [ ] 新しい製品で要る物 (チームで 1 回の物と製品ごとの物) をまとめた手順を reference に書く
- [ ] 公開用の証明書ができたら、1Password の題名に `: dev` / `: release` を付け分ける
- [ ] release の environment (release の job だけが読める、承認者付き) を公開リポに作る
- [ ] 各製品の CI を API キーの notarize と新しい secrets の名前に移す
- [ ] 証明書の期限の知らせを workboard の予定に入れる (Installer 2028-01-15、Application 2030-10-25)
