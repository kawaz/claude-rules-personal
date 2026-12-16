# 証明書取得と GitHub Secrets 投入

macOS の codesign / notarization に使う **7 種の GitHub Secrets** (`.pkg` も配布するなら Developer ID Installer の 3 種を足して 10 種) を投入する手順。投入した secrets を消費する CI 側の構成は [ci-release-pipeline.md](ci-release-pipeline.md) を参照。1Password の項目の題名・欄の名前・`op://` 参照の書き方は [1password-items.md](1password-items.md) を参照。

notarize は App Store Connect の API キー (チームキー、役割 Developer) で行う。Apple ID と App 用パスワードは使わない。App 用パスワードは用途で区別されず、どれも Apple ID の全権 (iCloud のメール・連絡先・カレンダーへのログインを含む) を持つ。API キーは App Store Connect の権限だけを持ち、役割で絞れ、キーごとに無効にできる。

**AI がほぼすべて実行できる。** kawaz に依頼するのは、そのリポ用の API キーを**新規発行するときだけ** ([api-key-request.md](api-key-request.md))。発行後は 1Password 経由で AI が受け取る。

**「Secrets は人間の手作業」として丸ごと差し戻さない。** 取得元は下の表で確定している。

```mermaid
flowchart LR
    S1["1. ローカル keychain から IDENTITY / TEAM_ID / p12 を作成"] --> S2["2. 1Password の APIKey の項目から API キーの 3 種を投入"]
    S2 --> Q{"専用のキーが要るプロダクトか?"}
    Q -->|"いいえ"| Done["notarize@gha: shared のキーで 7 種の投入完了"]
    Q -->|"はい、発行済み"| Done2["notarize@gha: product のキーで 7 種の投入完了"]
    Q -->|"はい、未発行"| Shared["shared のキーを仮投入し docs/issue/ に起票"]
    Shared --> Ask["kawaz に専用のキーの発行を依頼"]
    Ask --> Done2
```

新規プロダクトに署名を入れるときの進め方:

1. 下の「AI が先に済ませる」1〜3 を実行する (identity / Team ID / 証明書 / API キー)
2. Homebrew tap へ配信するなら、reference の `gh-ops/homebrew-tap-deploy-key` に従い deploy key を作る (承認を 1 回取る)
3. 専用のキーが要るプロダクト (下の「notarize のキーの選び方」) でキーが未発行なら、`shared` のキーで先に進めて記録を残し、専用のキーを kawaz に依頼する

## 取得元

| Secret | 取得元 |
|---|---|
| `APPLE_SIGNING_IDENTITY` | ローカル keychain の identity 名 |
| `APPLE_TEAM_ID` | identity 名の末尾 `(TEAMID)`、または証明書の `UID` / `OU` |
| `APPLE_CERTIFICATE_BASE64` | 一時 keychain 経由で p12 化 (Keychain ダイアログを kawaz が 1 回承認) |
| `APPLE_CERTIFICATE_PASSWORD` | ランダム生成してそのまま投入 |
| `APPLE_API_KEY_ID` | **1Password の `AppleDeveloper: APIKey: notarize@gha: <product>`** の同名の欄 (専用のキーを持たないプロダクトは `AppleDeveloper: APIKey: notarize@gha: shared`) |
| `APPLE_API_ISSUER_ID` | 同上 |
| `APPLE_API_KEY_P8` | 同上 (`.p8` の中身。値は表示せずファイル経由で投入する) |
| `APPLE_INSTALLER_SIGNING_IDENTITY` | `.pkg` を配布する時だけ。ローカル keychain の `Developer ID Installer: …` の identity 名 (下の「2b. `.pkg` 用の Developer ID Installer」) |
| `APPLE_INSTALLER_CERTIFICATE_BASE64` | 同上。2 と同じ手順で Developer ID Installer だけを p12 化 |
| `APPLE_INSTALLER_CERTIFICATE_PASSWORD` | 同上。ランダム生成してそのまま投入 |

Homebrew tap へ配信する場合は `HOMEBREW_TAP_DEPLOY_KEY` も必要。これも AI がすべて実行できる (reference の `gh-ops/homebrew-tap-deploy-key`。承認を 1 回取ってから実行)。

## AI が先に済ませる

`$REPO` を対象リポに置き換えればそのまま実行できる。**値は一切表示せず**、長さと件数だけで切り出しの成否を見る。

### 1. 署名 identity と Team ID (ダイアログなし)

```bash
set -euo pipefail
REPO=kawaz/<product>

IDENTITY=$(security find-identity -v -p codesigning | rg "Developer ID Application" \
  | sed -E 's/^[[:space:]]*[0-9]+\)[[:space:]]+[0-9A-F]+[[:space:]]+"(.*)"$/\1/')
TEAM_ID=$(printf '%s' "$IDENTITY" | sed -E 's/.*\(([A-Z0-9]+)\)$/\1/')
[ -n "$IDENTITY" ] && [ "$IDENTITY" != "$TEAM_ID" ] || { echo "identity の切り出しに失敗"; exit 1; }

printf '%s' "$IDENTITY" | gh secret set APPLE_SIGNING_IDENTITY --repo "$REPO"
printf '%s' "$TEAM_ID"  | gh secret set APPLE_TEAM_ID --repo "$REPO"
```

`security find-identity -v -p codesigning | rg -c --include-zero "Developer ID Application"` が 0 なら証明書自体が無いので、「Apple Developer Program 登録」へ進む。

### 2. 証明書 (Keychain のダイアログが 1 回出る)

```bash
T=$(mktemp -d); KC="$T/tmp.keychain-db"
trap 'security delete-keychain "$KC" 2>/dev/null || true; rm -rf "$T"' EXIT
P1=$(openssl rand -base64 24); P2=$(openssl rand -base64 24); KCPASS=$(openssl rand -base64 24)

security export -k login.keychain-db -t identities -f pkcs12 -P "$P1" -o "$T/all.p12"
security create-keychain -p "$KCPASS" "$KC"
security import "$T/all.p12" -k "$KC" -P "$P1" -A >/dev/null

# Developer ID Application 以外を落とす (下記「罠」参照)
security find-identity -v "$KC" | rg '^\s+[0-9]+\)' | rg -v "Developer ID Application" \
  | awk '{print $2}' | while read -r h; do security delete-identity -Z "$h" "$KC" >/dev/null 2>&1 || true; done
echo "残った identity: $(security find-identity -v "$KC" | rg -c --include-zero '^\s+[0-9]+\)') 件"   # 1 になるはず

security export -k "$KC" -t identities -f pkcs12 -P "$P2" -o "$T/devid.p12"
base64 -i "$T/devid.p12" | gh secret set APPLE_CERTIFICATE_BASE64 --repo "$REPO"
printf '%s' "$P2"        | gh secret set APPLE_CERTIFICATE_PASSWORD --repo "$REPO"
```

#### `security export -t identities` の罠 (実踏 2026-06-12)

login keychain の**全 identity を一括で p12 に含める** (特定 identity だけを選ぶオプションが無い)。Apple Development 等の無関係な秘密鍵を CI secret へ上げてしまうため、上のように**一時 keychain へ取り込んでから不要な identity を削除**する。

削除は SHA-1 hash 指定 (`-Z`) を使う。`-c "Apple Development"` のような名前指定は中間証明書等に複数マッチし、`ambiguous, matches more than one certificate` で失敗する。

> 余分な identity が混入した p12 でも `codesign` は `$APPLE_SIGNING_IDENTITY` を名指しで署名するため**動作はする**。問題は不要な秘密鍵の過剰共有であり、作り直して secret を上書きすれば次回リリースから反映される。

#### この手順で秘密鍵とパスワードが同じ uid から見える箇所

- `security import … -A` は一時 keychain の秘密鍵を「全アプリにダイアログ無しで」使わせる設定にする (`man security` の `-A`: "Allow any application to access this key without warning (insecure, not recommended!)")。一時 keychain は作成直後から unlock されているため、スクリプト実行中は同じ uid の任意のプロセスが Developer ID の秘密鍵を取り出せる (推定)。`-A` の代わりに `-T /usr/bin/security` で `security` のみ許可する形に絞れる見込みだが、この手順での動作は未検証
- `-P "$P1"`、`-P "$P2"`、`-p "$KCPASS"` は argv に載るため、実行中は `ps` から見える (`/bin/ps` は setuid root のため別 uid からも見える)。`P2` は GitHub へ投入する `APPLE_CERTIFICATE_PASSWORD` そのもの。argv に載せない形として reference の `keychain-secrets` の `security -i` (stdin へコマンド行を流す) があるが、`export` / `import` / `create-keychain` での動作は未検証
- 秘密をメモリやディスクに持つプロセスの防御方針は reference の `macos-process-protection` (M6: 秘密を argv に置かない) を参照

### 2b. `.pkg` 用の Developer ID Installer (`.pkg` を配布する時だけ)

`.pkg` は `.app` と別の証明書 **Developer ID Installer** で署名する (`pkgbuild --sign` / `productsign --sign`)。Developer ID Installer は `-p codesigning` の一覧に出ないため、identity は `-p` なしの `security find-identity -v` から探す。

```bash
INSTALLER_IDENTITY=$(security find-identity -v | rg "Developer ID Installer" \
  | sed -E 's/^[[:space:]]*[0-9]+\)[[:space:]]+[0-9A-F]+[[:space:]]+"(.*)"$/\1/')
[ -n "$INSTALLER_IDENTITY" ] || { echo "Developer ID Installer が keychain に無い"; exit 1; }
printf '%s' "$INSTALLER_IDENTITY" | gh secret set APPLE_INSTALLER_SIGNING_IDENTITY --repo "$REPO"
```

p12 は「2. 証明書」のスクリプトを、`rg -v "Developer ID Application"` を `rg -v "Developer ID Installer"` に、投入先の secret 名を `APPLE_INSTALLER_CERTIFICATE_BASE64` / `APPLE_INSTALLER_CERTIFICATE_PASSWORD` に替えて実行する。

### 2c. keychain に証明書の秘密鍵が無い機械で投入する

1Password の `AppleDeveloper: Certificate: Developer ID Application: …` と `AppleDeveloper: Certificate: Developer ID Installer: …` の項目は、secret と同じ名前の欄 (identity 名・Team ID・p12 の base64・p12 のパスワード) を持ち、その base64 とパスワードで p12 が開けることを確かめてある。秘密鍵のある Mac が手元に無い時は、ここから `op run` で投入する (参照の組み方は [1password-items.md](1password-items.md))。

```bash
ENV="$(mktemp -d)/cert.env"
cat > "$ENV" <<'EOF'
APPLE_SIGNING_IDENTITY=op://<保管庫ID>/<項目ID>/APPLE_SIGNING_IDENTITY
APPLE_CERTIFICATE_BASE64=op://<保管庫ID>/<項目ID>/APPLE_CERTIFICATE_BASE64
APPLE_CERTIFICATE_PASSWORD=op://<保管庫ID>/<項目ID>/APPLE_CERTIFICATE_PASSWORD
EOF
op run --env-file="$ENV" -- sh -c '
  for n in APPLE_SIGNING_IDENTITY APPLE_CERTIFICATE_BASE64 APPLE_CERTIFICATE_PASSWORD; do
    printenv "$n" | tr -d "\n" | gh secret set "$n" --repo "$1"
  done' sh "$REPO"
```

Developer ID Installer の項目なら、3 つの名前を `APPLE_INSTALLER_SIGNING_IDENTITY` / `APPLE_INSTALLER_CERTIFICATE_BASE64` / `APPLE_INSTALLER_CERTIFICATE_PASSWORD` に替える。

### 3. notarize の API キー (1Password から)

そのリポに置くキーの項目 `AppleDeveloper: APIKey: notarize@gha: <product>` (専用のキーを持たないプロダクトは `AppleDeveloper: APIKey: notarize@gha: shared`) から渡す。キー ID と Issuer ID は `op run` で、`.p8` の中身は `op read --out-file` で書いた一時ファイル (既定で 0600) から渡す。env ファイルには参照だけを書き、値は書かない。

```bash
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cat > "$T/api-key.env" <<'EOF'
APPLE_API_KEY_ID=op://<保管庫ID>/<項目ID>/APPLE_API_KEY_ID
APPLE_API_ISSUER_ID=op://<保管庫ID>/<項目ID>/APPLE_API_ISSUER_ID
EOF
op run --env-file="$T/api-key.env" -- sh -c '
  for n in APPLE_API_KEY_ID APPLE_API_ISSUER_ID; do
    printenv "$n" | tr -d "\n" | gh secret set "$n" --repo "$1"
  done' sh "$REPO"

op read --out-file "$T/AuthKey.p8" "op://<保管庫ID>/<項目ID>/APPLE_API_KEY_P8"
gh secret set APPLE_API_KEY_P8 --repo "$REPO" < "$T/AuthKey.p8"
```

- `.p8` は添付ファイルからでなく、欄 `APPLE_API_KEY_P8` から読む (添付ファイルは `op read` の参照で指せない)
- 項目にどの欄があるかは、値を出さずに欄の名前だけで確かめる: `op item get <項目ID> --vault <保管庫ID> --format json | jq -r '.fields[].label'`
- `op whoami` が `account is not signed in` なら、まず kawaz にサインインを頼む
- **専用のキーが要るのに項目がまだ無ければ**、`shared` の項目で先に進む (下の「notarize のキーの選び方」)

### 4. 確認

```bash
gh secret list --repo "$REPO"    # 7 種 (.pkg も配布するなら 10 種) が並ぶ
```

## notarize のキーの選び方

キーの名前は `notarize@<置き場>: <対象>` にする。置き場は `gha` (GitHub Actions) か手元のマシン名 (`kawaz-mbp` 等)、対象は製品名か `shared`。どのキーもチームの全製品を notarize できるので、対象は「何を notarize できるか」ではなく「どのリポの secrets に置いたか」を表す。名前は 30 文字まで (`@`・`:`・空白は使える)。

| 対象 | 使うプロダクト |
|---|---|
| 製品名 (`notarize@gha: <product>`) | 秘密を扱う物、入力やシステムに深く入る物 (認証、入力メソッド、keychain の秘密を持つ常駐プロセス等)。漏れた時にそのリポのキーだけ無効にできるようにする |
| `shared` (`notarize@gha: shared`) | それ以外。チームのアクティブなキーは最大 50 個なので、全プロダクトに専用のキーを作らない |

手元で notarize する時は、そのマシンの `notarize@<マシン名>: shared` を使う (下の「ローカル署名」)。

専用のキーが要るプロダクトでキーが未発行の時は、立ち上げ検証や初回リリースの足を止めないため `shared` の項目を入れて進めてよい。

- `shared` を入れたら、**忘れない場所へ記録する**: 対象リポの `docs/issue/` に「専用の API キーに差し替える」issue を起票する (セッション会話や memory だけに留めない)
- [api-key-request.md](api-key-request.md) の形で kawaz にキーの発行を頼む。受け取ったら「3. notarize の API キー」を専用の項目で再実行して secrets を差し替え、issue を閉じる

## App 用パスワードの secrets (API キーに移すまでの物)

`APPLE_ID`・`APPLE_APP_SPECIFIC_PASSWORD` の secrets で `notarytool store-credentials --apple-id … --password …` を使うリポは、API キーに移すまでの物として扱う。新しい App 用パスワードは発行しない。1Password の `AppleDeveloper: Notarization: <product>` / `…: shared` の項目がその値を持つ。

API キーへ移す手順:

1. 「3. notarize の API キー」で 3 種を投入する
2. workflow の notarize を `--key` の形に直す ([ci-release-pipeline.md](ci-release-pipeline.md))
3. リリースで notarize が通ったら、`gh secret delete APPLE_ID --repo "$REPO"` と `gh secret delete APPLE_APP_SPECIFIC_PASSWORD --repo "$REPO"` を実行する
4. その App 用パスワードを使うリポが無くなったら、kawaz に <https://account.apple.com/account/manage> の「App 用パスワード」で無効化してもらう (`shared` の「CICD Notarization on GitHub」は複数のリポが使うので、全リポを移した後)

## secrets はリポ別 (方針)

secrets はリポごとに投入し、別リポの secrets から値を写さない (AI がローカルと 1Password から取り直す)。`APPLE_TEAM_ID` / `APPLE_SIGNING_IDENTITY` / `APPLE_INSTALLER_SIGNING_IDENTITY` はチーム共通の値なので結果的に同一になる。証明書 (p12) も既存の Developer ID Application / Developer ID Installer を使うが、**p12 は毎回エクスポートし直す**。

**rotate の単位は API キー**。漏洩時に無効にするのは、そのリポに置いたキー 1 つ。`shared` のキーが漏れた時は、`shared` を置いた全リポで差し替える。

## 証明書の種類

notarization には **Developer ID Application** が必須 ($99/年の Apple Developer Program)。Apple Development (無料) では Gatekeeper の警告が残る。`.pkg` も配布するなら、`.pkg` の署名用に **Developer ID Installer** も要る。

### Apple Developer Program 登録 (初回のみ、kawaz の手作業)

1. Apple ID を作成 (<https://appleid.apple.com>)
2. Apple Developer Program に登録 ($99/年)。法人は D-U-N-S Number が必要
3. <https://developer.apple.com/account> → Certificates, Identifiers & Profiles で **Developer ID Application** 証明書を作成 (または Keychain Access から CSR 経由)

## ローテーション / 廃止

- API キーの rotate: キーに有効期限は無い。漏洩や疑いがある時は、[api-key-request.md](api-key-request.md) の形で kawaz に新しいキーの発行と旧キーの無効化 (App Store Connect のキーの一覧で行う) を頼み、「3. notarize の API キー」で差し替える (`Invalid credentials` 等の診断は [troubleshooting.md](troubleshooting.md) を参照)
- 証明書の入れ替え: 「AI が先に済ませる」の 2 (`.pkg` も配布するなら 2b も) を再実行して上書きし、1Password の `AppleDeveloper: Certificate: …` の項目も新しい p12 とパスワードに替える
- プロダクト廃止: `gh secret delete <NAME> --repo "$REPO"` を投入した全種 (7 種、`.pkg` もあれば 10 種) 分実行。そのリポ専用のキーなら、kawaz に App Store Connect で無効化してもらう (`shared` のキーは無効にしない)

## ローカル署名 (CI を待たず手元で試す)

```bash
codesign --force --sign "$IDENTITY" --timestamp --options runtime <binary>
codesign -dv --verbose=4 <binary>
spctl -a -vvv -t exec <app>        # Gatekeeper 判定 (.app のみ。-t install はインストーラ package 用)

# .pkg は Developer ID Installer で署名する
pkgbuild --root <root> --install-location <path> --sign "$INSTALLER_IDENTITY" --timestamp <out.pkg>
pkgutil --check-signature <out.pkg>
spctl -a -vvv -t install <out.pkg>
```

手元で notarize する時は、そのマシンのキー (`AppleDeveloper: APIKey: notarize@<マシン名>: shared`) を使う。`.p8` は `op read --out-file` で一時ファイル (既定で 0600) にし、終わったら消す。`--issuer` はチームキーに必須 (個人キーには付けない)。

```bash
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
op read --out-file "$T/AuthKey.p8" "op://<保管庫ID>/<項目ID>/APPLE_API_KEY_P8"
cat > "$T/api-key.env" <<'EOF'
APPLE_API_KEY_ID=op://<保管庫ID>/<項目ID>/APPLE_API_KEY_ID
APPLE_API_ISSUER_ID=op://<保管庫ID>/<項目ID>/APPLE_API_ISSUER_ID
EOF
op run --env-file="$T/api-key.env" -- sh -c '
  xcrun notarytool submit "$1" --key "$2" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" --wait
' sh <out.pkg> "$T/AuthKey.p8"
xcrun stapler staple <out.pkg>
spctl -a -vv -t install <out.pkg>    # accepted / source=Notarized Developer ID
```
