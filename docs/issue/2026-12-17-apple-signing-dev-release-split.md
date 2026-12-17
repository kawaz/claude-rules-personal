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
- GitHub の secrets はリポごとに置き、1Password を正本にして道具で配る

## 済んでいる物 (2026-12-16)

- 開発用の Developer ID Application (期限 2030-10-25) と Developer ID Installer (期限 2028-01-15) が手元のキーチェーンにあり、1Password の `AppleDeveloper: Certificate: …` に控えがある
- API キー 5 つ (`notarize@kawaz-mbp: shared`、`notarize@gha: shared`、`notarize@gha: zuninput`、`notarize@gha: cache-warden`、`notarize@gha: pam-passkey`) を発行し、1Password の `AppleDeveloper: APIKey: …` に入れた。手元用のキーで zuninput の dev 版の .pkg の notarize と staple が通った

## 依頼主に用意してもらう物 (Apple のサイトで、持ち主にしかできない)

- [ ] 公開用の Developer ID Application の証明書 (CSR は統括が作る。秘密鍵は CI に入れるためだけに作り、手元に残さない)
- [ ] 公開用の Developer ID Installer の証明書 (同上)
- [ ] 上の 2 つの前に、Developer ID の証明書の枚数の上限に余裕があるか (今は Application 1 枚、Installer 2 枚。Installer の 1 枚は同じ鍵の重複で、無効化は Apple のサポートに頼む見込み、2028-01-15 に期限で消える)
- [ ] 洗い出しで分かる、専用の API キーがまだ無い製品のキー
- [ ] 制限付きの entitlements (キーチェーンの access group など) を使う製品の、開発用と公開用の App ID と Developer ID の provisioning profile (cache-warden の新しい作りで要ることは分かっている)
- [ ] 各製品の CI を API キーに移し終えた後の、App 用パスワード 3 つ (CICD Notarization on GitHub、llm-gateway、LaserGuide) の無効化 (Apple ID の管理画面)

## 統括の側でやる物

- [ ] 署名・notarize を使っているリポの洗い出し (worker に出した。結果で上の「専用の API キー」「App ID と profile」の数が決まる)
- [ ] 各リポの GitHub の secrets の棚卸し (名前と更新日。古い開けない p12 が入っているリポがあれば CI は止まっているはず)
- [ ] 1Password から `gh secret set` で配るスクリプト
- [ ] 新しい製品で要る物 (チームで 1 回の物と製品ごとの物) をまとめた手順を reference に書く
- [ ] 公開用の証明書ができたら、1Password の題名に `: dev` / `: release` を付け分ける
- [ ] release の environment (release の job だけが読める、承認者付き) を公開リポに作る
- [ ] 各製品の CI を API キーの notarize と新しい secrets の名前に移す
- [ ] 証明書の期限の知らせを workboard の予定に入れる (Installer 2028-01-15、Application 2030-10-25)
