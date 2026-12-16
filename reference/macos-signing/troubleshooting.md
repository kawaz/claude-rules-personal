# notarize / 署名のトラブルシュート

CI の macOS ジョブ (`Notarize ...` / `Sign ...` ステップ) が失敗したときの切り分けと復旧手順。署名・notarize ステップの正しい構成は [ci-release-pipeline.md](ci-release-pipeline.md) を参照。

```mermaid
flowchart TD
    Fail["CI の Sign / Notarize が失敗"] --> Q1{"エラー種別は?"}
    Q1 -->|"403 agreement missing or expired"| PLA["PLA 再同意 (コードは無変更): Account Holder で同意し 5 分後に rerun"]
    Q1 -->|"Invalid credentials / auth failed"| Cred["API キーの 3 種を再投入、キーが無効なら再発行"]
    Q1 -->|"errSecInternalComponent"| KC["keychain unlock / -T / set-key-partition-list / sudo 除去"]
    Q1 -->|"secure timestamp / hardened runtime"| Flag["codesign に --timestamp / --options runtime を追加"]
    Q1 -->|"notarize OK だが spctl reject"| Spctl["staple 有無・-t exec 指定・CDHash 一致を確認"]
```

## notarize 403 "agreement missing or has expired" → PLA 再同意

最頻出。`xcrun notarytool store-credentials` が `Validating your credentials...` 直後に次を返す:

```
Error: HTTP status code: 403. A required agreement is missing or has expired.
```

### 即断する判断根拠 (揃えば 99% これ)

1. **コード・CI スクリプト・Secrets を直前に変えていない**のに突然失敗した
2. notarize ステップだけ失敗し、ビルド・テストは成功している
3. エラーに `agreement` の語が含まれる
4. 過去に同じ workflow でリリース成功実績がある

→ **Apple Developer Program License Agreement (PLA) の再同意が必要**。コード側は触らない。Apple は規約改定のたびに再同意を要求し、**年に 1〜数回**発生する。`noreply@email.apple.com` から通知が来る (迷惑メールに入りやすい)。

### 紛らわしい別系統エラー (切り分け表)

| エラー断片 | 真の原因 | 対処 |
|---|---|---|
| `A required agreement is missing or has expired` | **PLA 再同意 (本ケース)** | 下記の復旧手順 |
| `Invalid credentials` / `authentication failed` | API キーの無効化、secrets の取り違え (キー ID と `.p8` が別のキーの物等) | [setup-certificates.md](setup-certificates.md) の「3. notarize の API キー」で入れ直す。キーが無効になっていれば [api-key-request.md](api-key-request.md) で発行してもらう |
| `The team you specified is not active` | Team / Membership 状態 | Membership 課金状況を確認 |
| `Your account does not have permission` | Account Holder 以外で操作 | ロール確認 (Account Holder のみ可) |
| `invalid Apple ID or password` | Apple ID 自体の問題 | Apple ID パスワードを再確認 |

### 復旧手順

1. <https://developer.apple.com/account> にサインインする
2. トップに**黄 / 赤の警告バナー**が出ているか確認する (出ていなければ別系統を疑う)
3. 「Agreements」セクションで未同意の規約に **Agree** する (同意ボタンは **Account Holder ロール**のみに表示される)
4. 失敗した run を再実行する (同意の反映には**数分かかることがある**。同意直後の rerun が同じ 403 で落ちたら 5 分程度待ってから再 rerun する。`cache-warden` v0.23.0 実測: 同意直後 403 → 5 分後 rerun で成功):

```bash
run_id=$(gh run list --repo kawaz/<product> --workflow=release.yml --status=failure --limit 1 \
  --json databaseId -q '.[0].databaseId')
gh run rerun "$run_id" --failed --repo kawaz/<product>
```

> release trigger は `paths: [Cargo.toml]` 等の version file。**コミットを足さず** `gh run rerun --failed` で再実行する (version を不要に bump しない)。

## その他の既知エラー

| 症状 | 原因 | 対処 |
|---|---|---|
| codesign `errSecInternalComponent` | codesign が秘密鍵を使えない: keychain がロックされている、秘密鍵 ACL の確認ダイアログを出せない (SSH・CI)、partition list が足りない、`sudo` 等で実行文脈が混ざっている | `security unlock-keychain` を実行し、import に `-T /usr/bin/codesign` を付け、`security set-key-partition-list -S apple-tool:,apple:,codesign:` を当てる ([ci-release-pipeline.md](ci-release-pipeline.md) の import と同じ形)。`sudo` を外す。一次資料は Apple DTS の回答 <https://developer.apple.com/forums/thread/712005> |
| `security find-identity -v -p codesigning` に Developer ID Application が出ない | 証明書のみで秘密鍵が無い | 秘密鍵のある Mac から p12 を作り直す ([setup-certificates.md](setup-certificates.md) の「2. 証明書」) |
| `The signature does not include a secure timestamp` (notarize 側) | codesign に `--timestamp` 欠落 | 署名コマンドに `--timestamp` を追加 |
| `The executable does not have the hardened runtime enabled` (notarize 側) | codesign に `--options runtime` 欠落 | 署名コマンドに `--options runtime` を追加 |
| notarize は通ったのに Gatekeeper が拒む (`spctl` reject) | 候補: staple していない物をオフラインで開いた (bare binary は staple できず確認にネットワークが要る)、notarize 後に中身または署名が変わった、`spctl` の type 指定誤り | `.app` は `spctl -a -vvv -t exec` で判定する (`-t install` はインストーラ package 用)。notarize に出した物と配布物の `codesign -dv` の `CDHash` を比較する |
| Homebrew Cask インストール後に `.app` が壊れる | Formula の tarball strip / 単一トップレベル | Cask 一本 + tar に bare binary を併置 ([tcc-app-bundle.md](tcc-app-bundle.md)) |
| `brew upgrade` で `formula requires at least a URL` | Formula + Cask 同名共存 | Formula を `rm -f` し Cask のみにする ([tcc-app-bundle.md](tcc-app-bundle.md)) |
