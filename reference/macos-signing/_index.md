# macOS 署名・notarization

kawaz の macOS 配布物 (CLI バイナリ / `.app` バンドル) を Apple Developer ID で codesign + notarize し、Gatekeeper 警告なしで配布するための手順集。基準実装は `kawaz/cache-warden` / `kawaz/authsock-warden` の `.github/workflows/release.yml` と `docs/runbooks/`。

リリースフロー全体 (VERSION bump → main push → CI による tag / release 作成) は reference の `justfile/release-pipeline` を参照。ここでは macOS 署名部分の詳細を扱う。

方針 (kawaz 2026-12-04): バイナリ署名まわりは、どのプロダクトでも手間を惜しまず最も堅い方式を選ぶ。署名は Developer ID で行い、Keychain の ACL や接続相手の検証には Team ID も使う。ad-hoc 署名を代替案として並べない。

## 索引

- [setup-certificates](setup-certificates.md) — 初回セットアップ: AI が行う手順、GitHub Secrets 6 種 (`.pkg` も配布するなら Developer ID Installer の 3 種を足して 9 種) とプロダクト別方針、専用 App-Specific Password 未発行時の共用フォールバックと依頼文。
  APPLE_SIGNING_IDENTITY, APPLE_CERTIFICATE_BASE64, APPLE_INSTALLER_SIGNING_IDENTITY, App-Specific Password, Developer ID Application, Developer ID Installer, .pkg に署名, pkgbuild --sign, 署名 secrets が無くて CI が落ちた, p12 エクスポート
- [1password-items](1password-items.md) — 1Password の開発系項目 (Apple Developer の証明書・notarize・API キー・profile、deploy key) の題名と欄の名前の決まり、`op://` 参照を ID で書く理由と形。
  1Password に保存, 項目の題名, AppleDeveloper:, 欄の名前, op://, invalid secret reference, invalid character in secret reference, 保管庫 ID, 項目 ID, op item get
- [ci-release-pipeline](ci-release-pipeline.md) — `release.yml` の署名・Hardened Runtime 検査・notarize の手順と、`.app` あり / bare binary のみの 2 形態。
  release.yml に署名を入れる, codesign bottom-up, check_hardened, notarytool submit, stapler staple, Hardened Runtime, 一時 keychain
- [tcc-app-bundle](tcc-app-bundle.md) — TCC と responsible process、Bundle ID と署名 requirement の組による許可管理、`.app` バンドル化での永続化、FDA、Homebrew Cask 配布。
  TCC, responsible process, csreq, FDA, フルディスクアクセス, LaunchAgent で許可が毎回消える, AssociatedBundleIdentifiers, Homebrew Cask
- [troubleshooting](troubleshooting.md) — notarize 403 (PLA 再同意) の即断診断、紛らわしい別系統エラーの切り分け表、その他既知エラーの対処。
  notarize が失敗, A required agreement is missing or has expired, Invalid credentials, errSecInternalComponent, secure timestamp, hardened runtime enabled, spctl reject
- [provisioning-profile-request](provisioning-profile-request.md) — identifier (App ID) と provisioning profile の違い、既にある物の調べ方、kawaz への依頼の書き方、サイトでの手順と入力値、受け取った後の検査。
  provisioning profile, App ID, identifier, Explicit, ワイルドカード, keychain-access-groups, embedded.provisionprofile, profile を作ってほしい, restricted entitlements で SIGKILL
- [system-extension](system-extension.md) — System / Network Extension 固有の要件 (プロビジョニングプロファイル・専用 entitlements・配置先)。
  System Extension, Network Extension, NETransparentProxyProvider, プロビジョニングプロファイル, systemextensionsctl
