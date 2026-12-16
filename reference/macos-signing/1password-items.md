# 1Password の開発系項目の題名・欄・参照

署名・notarize・配信に使う秘密 (Apple Developer の証明書や App Store Connect の API キー、GitHub の deploy key 等) を 1Password に置く時の題名と欄の名前の決まり、`op://` 参照の書き方。各項目の具体の保管庫 ID と項目 ID は private 層の reference `1password-items` にある。

## 題名

```text
<サービス>: <リソースの種類>: <サービスでの名前や対象>[: <dev | release>]
```

Apple Developer の物はサービスを `AppleDeveloper` にし、リソースの種類は次のどれかにする。

| 種類 | 対象 | 題名の例 |
|---|---|---|
| `Certificate` | 署名証明書 (p12) | `AppleDeveloper: Certificate: Developer ID Application: ZunSystem Inc. (3QMEVK549R)` |
| `APIKey` | App Store Connect の API キー (notarize に使う) | `AppleDeveloper: APIKey: notarize@gha: zuninput`、`AppleDeveloper: APIKey: notarize@kawaz-mbp: shared` |
| `Notarization` | notarize 用の Apple ID と App 用パスワード (API キーに移すまでの物) | `AppleDeveloper: Notarization: <product>`、共用の物は `AppleDeveloper: Notarization: shared` |
| `Key` | APNs などの `.p8` の鍵 | `AppleDeveloper: Key: <キーの名前>` |
| `ProvisioningProfile` | provisioning profile | `AppleDeveloper: ProvisioningProfile: <profile の名前>: dev` |
| `Account` | Apple Developer Program 専用のアカウント (会社の Apple ID と別に作った時だけ。会社の Apple ID をそのまま使うなら、その Apple ID のログインの項目で足りる) | `AppleDeveloper: Account: ZunSystem Inc. (3QMEVK549R)` |

- 3 段目は Apple のサイトや keychain に出る名前をそのまま書く (証明書なら identity 名、API キーなら App Store Connect でのキーの名前、App 用パスワードなら対象のプロダクト名)
- notarize の API キーの名前は `notarize@<置き場>: <対象>` (置き場は `gha` か手元のマシン名、対象は製品名か `shared`)。決め方は [setup-certificates.md](setup-certificates.md) の「notarize のキーの選び方」
- `dev` / `release` は、開発用と公開用の両方がある物にだけ付ける
- Apple 以外も同じ形にそろえる (例: `GitHub: DeployKey: kawaz/homebrew-tap`)

## 欄の名前

欄の名前は、CI の secret の名前そのものにする (`APPLE_SIGNING_IDENTITY`、`APPLE_CERTIFICATE_BASE64`、`APPLE_API_KEY_P8`、`HOMEBREW_TAP_DEPLOY_KEY` 等)。読み名の括弧書きや、欄ごとの説明のメモは付けない。secret へ投入する時に、欄の名前と secret の名前を突き合わせずに済むようにするため。

| 項目 | 欄 |
|---|---|
| `AppleDeveloper: Certificate: Developer ID Application: …` | `APPLE_SIGNING_IDENTITY`、`APPLE_TEAM_ID`、`APPLE_CERTIFICATE_PASSWORD`、`APPLE_CERTIFICATE_BASE64`、添付の p12 |
| `AppleDeveloper: Certificate: Developer ID Installer: …` | `APPLE_INSTALLER_SIGNING_IDENTITY`、`APPLE_TEAM_ID`、`APPLE_INSTALLER_CERTIFICATE_PASSWORD`、`APPLE_INSTALLER_CERTIFICATE_BASE64`、添付の p12 |
| `AppleDeveloper: APIKey: …` (種類 API Credential) | `APPLE_API_KEY_ID`、`APPLE_API_ISSUER_ID`、`APPLE_API_KEY_P8` (`.p8` の中身)、添付の `.p8` |
| `AppleDeveloper: Notarization: …` | `APPLE_ID`、`APPLE_TEAM_ID`、`APPLE_APP_SPECIFIC_PASSWORD` |
| `GitHub: DeployKey: <owner>/<repo>` | `HOMEBREW_TAP_DEPLOY_KEY` (tap の deploy key の場合) |

## `op://` 参照は保管庫と項目の ID で書く

題名にコロンと括弧が入るため、`op://<保管庫>/<題名>/<欄>` の形では指せない。参照は必ず ID で書く。

```text
op://<保管庫ID>/<項目ID>/<欄>
```

- 題名に入っていると参照が invalid になる文字: コロン・括弧・スラッシュ。`%` エンコードや `\` でのエスケープも通らない。空白・`-`・`.` は通る
- 保管庫名に日本語などの非 ASCII 文字が入っていても invalid になるため、保管庫も ID で書く
- `op item get` も ID で指す: `op item get <項目ID> --vault <保管庫ID> --fields label=<欄>`
- 値をシェル変数へ `$()` で取り出さず、env ファイルに参照を書いて `op run` で渡す (reference の `op-run-secret-injection`)。投入の手順は [setup-certificates.md](setup-certificates.md)

ID が分からない項目は、題名で一覧から引く (一覧の JSON は値を含まない)。

```bash
op item list --format json \
  | jq -r '.[] | select(.title | startswith("AppleDeveloper: ")) | [.vault.id, .id, .title] | @tsv'
```
