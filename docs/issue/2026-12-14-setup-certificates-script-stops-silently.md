---
title: "macos-signing/setup-certificates の手順を実行して踏んだ 3 点"
status: open
category: bug
created: 2026-12-14
origin: hyoui-dev のセッション (公開リポへの署名 secrets の投入、2026-12-14)
---

# macos-signing/setup-certificates の手順を実行して踏んだ 3 点

reference の `macos-signing/setup-certificates` に沿って、あるリポへ署名用の secrets 6 種を投入した時に踏んだ点。利用側からの報告なので、裏を取ってから採否を決めてほしい。

## 1. 「2. 証明書」のスクリプトが、何も言わずに途中で終わる

- 現象: `set -euo pipefail` の下で節 2 のスクリプトを実行すると、`all.p12` を書き出した後、何も出力せずに終わる。`残った identity:` の行も出ず、secret も投入されない
- 条件: login keychain にある identity が Developer ID Application の 1 件だけの時
- 観測: 「Developer ID Application 以外を落とす」のパイプライン (`security find-identity ... | rg ... | rg -v "Developer ID Application" | awk ... | while ...`) の末尾に `|| true` を足して再実行したら最後まで進み、`残った identity: 1 件` が出て secret 2 種が投入された。`all.p12` と `devid.p12` は同じ 13675 bytes だった (= 落とす対象が 0 件)
- 見立て: 落とす対象が 0 件だと `rg -v` が 1 を返し、`pipefail` と `set -e` でスクリプトが終わる
- 利用側の回避: 上の `|| true`

## 2. 1Password の項目にある p12 が、同じ項目のパスワードで開けない

- 1Password の notarize の項目に `APPLE_CERTIFICATE_BASE64` と `APPLE_CERTIFICATE_PASSWORD` のフィールドがあった。`op run` で渡して一時 keychain に `security import` したら `SecKeychainItemImport: The user name or passphrase you entered is not correct.` になった
- `APPLE_CERTIFICATE_PASSWORD` の値の長さは 1 文字だった (値は見ていない)
- reference は「p12 は毎回エクスポートし直す」としているので手順としては困らないが、項目にこの 2 つのフィールドがあると、そちらを使えば Keychain のダイアログ無しで済むように見える。フィールドを消すか、使えない物だと reference に書くかを決めてほしい
- 確かめた事実 (2026-12-16): `AppleDeveloper: Certificate: Developer ID Application: ZunSystem Inc. (3QMEVK549R)` の項目の `APPLE_CERTIFICATE_BASE64` と `APPLE_CERTIFICATE_PASSWORD` では p12 が開ける (`AppleDeveloper: Certificate: Developer ID Installer: …` の項目も同じ)

## 3. `op://` の参照に vault 名を書くと、非 ASCII の名前で失敗する

- 現象: `op run --env-file` の参照を `op://<vault 名>/<項目名>/<フィールド名>` で書いたら `invalid secret reference ...: invalid character in secret reference` になった (vault 名が日本語)
- 回避: `op item get <項目名> --format json` の `.vault.id`、`.id`、`.fields[].id` で `op://<vault id>/<項目 id>/<フィールド id>` を組むと通った
- reference の `op-run-secret-injection` か `setup-certificates` の節 3 に、id で組む形を書くとよさそう。節 3 の `op item get ... --reveal | gh secret set` は masking を通らない経路なので、`op run` の形に寄せるかも合わせて見てほしい
