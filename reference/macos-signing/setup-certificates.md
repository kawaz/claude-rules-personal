# 証明書取得と GitHub Secrets 投入

macOS の codesign / notarization に使う **6 種の GitHub Secrets** (`.pkg` も配布するなら Developer ID Installer の 3 種を足して 9 種) を投入する手順。投入した secrets を消費する CI 側の構成は [ci-release-pipeline.md](ci-release-pipeline.md) を参照。1Password の項目の題名・欄の名前・`op://` 参照の書き方は [1password-items.md](1password-items.md) を参照。

**AI がほぼすべて実行できる。** kawaz に依頼するのは、そのプロダクト専用の App-Specific Password を**新規発行するときだけ** (発行後は 1Password 経由で AI が受け取る)。

**「Secrets は人間の手作業」として丸ごと差し戻さない。** 取得元は下の表で確定している。特に `APPLE_ID` は iCloud アカウントや証明書からは取れない (下の「`APPLE_ID` の探し方」を参照)。

```mermaid
flowchart LR
    S1["1. ローカル keychain から IDENTITY / TEAM_ID / p12 を作成"] --> S2["2. 1Password から APPLE_ID / App-Specific Password を取得"]
    S2 --> Q{"専用パスワードは発行済みか?"}
    Q -->|"はい"| Done["6 種を gh secret set で投入完了"]
    Q -->|"いいえ"| Shared["共用の CICD Notarization on GitHub を仮投入し docs/issue/ に起票"]
    Shared --> Ask["落ち着いたタイミングで依頼文から kawaz へ専用発行を依頼"]
    Ask --> Done
```

新規プロダクトに署名を入れるときの進め方:

1. 下の「AI が先に済ませる」1〜3 を実行する (identity / Team ID / 証明書 / Apple ID / App-Specific Password)
2. Homebrew tap へ配信するなら、reference の `gh-ops/homebrew-tap-deploy-key` に従い deploy key を作る (承認を 1 回取る)
3. そのプロダクト用の App-Specific Password が未発行なら、共用の値で先に進めて記録を残す (下の「専用の App-Specific Password が無い時」)。専用の値は後で kawaz に依頼する

## 取得元

| Secret | 取得元 |
|---|---|
| `APPLE_SIGNING_IDENTITY` | ローカル keychain の identity 名 |
| `APPLE_TEAM_ID` | identity 名の末尾 `(TEAMID)`、または証明書の `UID` / `OU` |
| `APPLE_CERTIFICATE_BASE64` | 一時 keychain 経由で p12 化 (Keychain ダイアログを kawaz が 1 回承認) |
| `APPLE_CERTIFICATE_PASSWORD` | ランダム生成してそのまま投入 |
| `APPLE_ID` | **1Password の `AppleDeveloper: Notarization: <product>`** の同名の欄 (無い間は `AppleDeveloper: Notarization: shared`) |
| `APPLE_APP_SPECIFIC_PASSWORD` | 同上 (プロダクト別に発行。無い間は `shared` の項目にある共用の「CICD Notarization on GitHub」) |
| `APPLE_INSTALLER_SIGNING_IDENTITY` | `.pkg` を配布する時だけ。ローカル keychain の `Developer ID Installer: …` の identity 名 (下の「2b. `.pkg` 用の Developer ID Installer」) |
| `APPLE_INSTALLER_CERTIFICATE_BASE64` | 同上。2 と同じ手順で Developer ID Installer だけを p12 化 |
| `APPLE_INSTALLER_CERTIFICATE_PASSWORD` | 同上。ランダム生成してそのまま投入 |

Homebrew tap へ配信する場合は `HOMEBREW_TAP_DEPLOY_KEY` も必要。これも AI がすべて実行できる (reference の `gh-ops/homebrew-tap-deploy-key`。承認を 1 回取ってから実行)。

### `APPLE_ID` の探し方 (間違えやすい点)

- **iCloud アカウントで代用しない**: `defaults read MobileMeAccounts` で取れるのは iCloud のアカウントであり、Developer Program のアカウントとは**別**のことがある (実踏で誤投入)
- **証明書からは取れない**: Developer ID Application の subject は `UID=<TeamID>, CN=Developer ID Application: <組織名> (<TeamID>), OU=<TeamID>, O=<組織名>, C=US` で、メールアドレスは含まれない (`subjectAltName` にも無い、実測済み)。証明書が示すのは「配布元の組織」であり、「notarize に使うアカウント」ではないため
- **正解は 1Password の `AppleDeveloper: Notarization: <product>` (無ければ `…: shared`) の `APPLE_ID` 欄**: 個人 Apple ID とは限らない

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

### 3. Apple ID と App-Specific Password (1Password から)

そのプロダクトの `AppleDeveloper: Notarization: <product>` の項目 (無ければ `AppleDeveloper: Notarization: shared`) から `op run` で渡す。env ファイルには参照だけを書き、値は書かない。

```bash
ENV="$(mktemp -d)/notarization.env"
cat > "$ENV" <<'EOF'
APPLE_ID=op://<保管庫ID>/<項目ID>/APPLE_ID
APPLE_APP_SPECIFIC_PASSWORD=op://<保管庫ID>/<項目ID>/APPLE_APP_SPECIFIC_PASSWORD
EOF
op run --env-file="$ENV" -- sh -c '
  for n in APPLE_ID APPLE_APP_SPECIFIC_PASSWORD; do
    printenv "$n" | tr -d "\n" | gh secret set "$n" --repo "$1"
  done' sh "$REPO"
```

項目にどの欄があるかは、値を出さずに欄の名前だけで確かめる。

```bash
op item get <項目ID> --vault <保管庫ID> --format json | jq -r '.fields[].label'
```

- `op whoami` が `account is not signed in` なら、まず kawaz にサインインを頼む
- **そのプロダクト用の項目がまだ無ければ**、`AppleDeveloper: Notarization: shared` (共用の「CICD Notarization on GitHub」) を入れて先に進む (次の節)
- `op` が使えない状況で kawaz が手元にいるなら、クリップボード経由でも受け取れる。**形式検査だけを行い値は表示しない**:

```bash
V=$(pbpaste)
printf '%s' "$V" | rg -q '^[a-z]{4}-[a-z]{4}-[a-z]{4}-[a-z]{4}$' \
  && printf '%s' "$V" | gh secret set APPLE_APP_SPECIFIC_PASSWORD --repo "$REPO" \
  || echo "App-Specific Password の形式ではありません"
```

### 4. 確認

```bash
gh secret list --repo "$REPO"    # 6 種 (.pkg も配布するなら 9 種) が並ぶ
```

## 専用の App-Specific Password が無い時

立ち上げ検証や初回リリースの足を止めないため、1Password の `AppleDeveloper: Notarization: shared` (Apple での名前は「CICD Notarization on GitHub」) を `APPLE_ID` / `APPLE_APP_SPECIFIC_PASSWORD` に入れて進めてよい。手順は「3. Apple ID と App-Specific Password」の `<項目ID>` に `shared` の項目の ID を入れるだけで同じ。

- 共用の値を入れたら、**忘れない場所へ記録する**: 対象リポの `docs/issue/` に「専用の App-Specific Password に差し替える」issue を起票する (セッション会話や memory だけに留めない)
- 初回リリースが出て手作業の依頼が一段落したら、下の依頼文で kawaz に専用の値を作ってもらう。受け取ったら secret を差し替え、issue を閉じる

## kawaz へ出す依頼文 (このまま提示する)

専用の App-Specific Password を作ってもらうときに提示する。**ログイン先・名前・保存先・受け渡し方まで明記し**、手順の説明や理由は添えず、依頼内容だけを書く。

```markdown
<product> 用の notarize のパスワードを、そろそろ作ってください (今は共用の「CICD Notarization on GitHub」で動かしています)。

- <https://account.apple.com/account/manage> に <署名用の Apple ID> でログイン (1Password の `AppleDeveloper: Notarization: shared` の `APPLE_ID` 欄のアカウント)
- 「サインインとセキュリティ」→「App 用パスワード」に移動
- 「<product> Notarization」という名前で新規作成
- 1Password のチームの保管庫に `AppleDeveloper: Notarization: <product>` の題名で項目を作り、欄 `APPLE_ID`・`APPLE_TEAM_ID`・`APPLE_APP_SPECIFIC_PASSWORD` に入れて保存 (`shared` の項目を複製してパスワードだけ替えれば足ります)
- op 経由で渡してもらえれば私が投入します。op が未サインインなら、コピーしてもらえれば pbpaste で受け取ります (値は表示しません)

投入後、失敗している run を再開します: `gh run rerun <id> --failed --repo kawaz/<product>`
```

## secrets はプロダクト別 (方針)

別プロダクトの secrets を流用しない。漏洩時の rotate 単位と影響範囲をプロダクト内に閉じるため。立ち上げ期間に共用の「CICD Notarization on GitHub」を使うのは例外であり、記録を残して後日専用の値へ差し替える (上の「専用の App-Specific Password が無い時」)。

**rotate 単位の主対象は `APPLE_APP_SPECIFIC_PASSWORD`**。`APPLE_ID` / `APPLE_TEAM_ID` / `APPLE_SIGNING_IDENTITY` / `APPLE_INSTALLER_SIGNING_IDENTITY` は Team 共通値なので結果的に既存プロダクトと同一になるが、AI がローカルと 1Password から取り直すため値の転記は発生しない。証明書 (p12) も既存の Developer ID Application / Developer ID Installer を使うが、**p12 は毎回エクスポートし直す**。

## 証明書の種類

notarization には **Developer ID Application** が必須 ($99/年の Apple Developer Program)。Apple Development (無料) では Gatekeeper の警告が残る。`.pkg` も配布するなら、`.pkg` の署名用に **Developer ID Installer** も要る。

### Apple Developer Program 登録 (初回のみ、kawaz の手作業)

1. Apple ID を作成 (<https://appleid.apple.com>)
2. Apple Developer Program に登録 ($99/年)。法人は D-U-N-S Number が必要
3. <https://developer.apple.com/account> → Certificates, Identifiers & Profiles で **Developer ID Application** 証明書を作成 (または Keychain Access から CSR 経由)

## ローテーション / 廃止

- App-Specific Password の rotate: <https://account.apple.com/account/manage> で旧パスワードを無効化 → 上の依頼文を再提示 (`Invalid credentials` 等の診断は [troubleshooting.md](troubleshooting.md) を参照)
- 証明書の入れ替え: 「AI が先に済ませる」の 2 (`.pkg` も配布するなら 2b も) を再実行して上書きし、1Password の `AppleDeveloper: Certificate: …` の項目も新しい p12 とパスワードに替える
- プロダクト廃止: `gh secret delete <NAME> --repo "$REPO"` を投入した全種 (6 種、`.pkg` もあれば 9 種) 分実行。App-Specific Password は <https://account.apple.com/account/manage> でも無効化する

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
