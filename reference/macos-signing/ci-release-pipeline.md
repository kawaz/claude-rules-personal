# release.yml の署名・notarize パターン

macOS ジョブ (matrix の `*-apple-darwin`) に組み込む署名・notarize ステップ。基準実装は `kawaz/cache-warden` / `kawaz/authsock-warden` (`.app` あり) と `kawaz/jj-worktree` (bare binary)。VERSION bump から tag / release 作成までの全体フローは reference の `justfile/release-pipeline` を参照。

順序は **keychain セットアップ → codesign bottom-up → Hardened Runtime 検査 → `notarytool submit --wait` → (staple) → keychain クリーンアップ (`always`)**。7 種の secrets は [setup-certificates.md](setup-certificates.md) で投入済みの前提。署名・notarize 失敗時の切り分けは [troubleshooting.md](troubleshooting.md) を参照。

![署名 → hardened runtime の検査 → notarize → 形態ごとの staple → keychain クリーンアップの流れ](assets/ci-release-signing-order.svg)

## 共通: 一時 keychain に証明書を import

`runner.os == 'macOS'` の各ステップに `if:` を付ける。

```yaml
- name: Import signing certificate (macOS)
  if: runner.os == 'macOS'
  env:
    APPLE_CERTIFICATE_BASE64: ${{ secrets.APPLE_CERTIFICATE_BASE64 }}
    APPLE_CERTIFICATE_PASSWORD: ${{ secrets.APPLE_CERTIFICATE_PASSWORD }}
  run: |
    CERTIFICATE_PATH="$RUNNER_TEMP/build_certificate.p12"
    KEYCHAIN_PATH="$RUNNER_TEMP/app-signing.keychain-db"
    KEYCHAIN_PASSWORD=$(openssl rand -base64 32)

    echo -n "$APPLE_CERTIFICATE_BASE64" | base64 --decode -o "$CERTIFICATE_PATH"

    security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
    security set-keychain-settings -lut 21600 "$KEYCHAIN_PATH"
    security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"

    security import "$CERTIFICATE_PATH" -P "$APPLE_CERTIFICATE_PASSWORD" -A -t cert -f pkcs12 -k "$KEYCHAIN_PATH"
    security list-keychain -d user -s "$KEYCHAIN_PATH"
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
```

変数は必ずダブルクォートで囲む。**囲まないと `actionlint` (shellcheck SC2086) が落ちる**ため、CI に `actionlint` を入れているリポではそのまま貼れない。

## codesign のルール

- **bottom-up で署名する**: ネストがある `.app` は内側のバイナリ → 外側の `.app` の順に署名する
- **`--deep` は使わない**: ネストの署名順序を保証せず Apple 非推奨
- **`--options runtime`** (Hardened Runtime) と **`--timestamp`** を付ける (notarize 必須要件)
- `--force` で既存署名を上書きする
- **署名直後に、署名した全実行ファイルを `check_hardened` で検査する** (下の「共通: Hardened Runtime の検査」)。notarize は Hardened Runtime の無いものと `get-task-allow` 付きを落とすが、`disable-library-validation` や `allow-dyld-environment-variables` などの Hardened Runtime 例外は通す。秘密を持つプロセスの防御条件 (reference の `macos-process-protection` の M1〜M3) はこの検査で担保する

## 共通: Hardened Runtime の検査

`check_hardened` は reference の `macos-process-protection` の M3 にある関数。リポの `scripts/check-hardened.sh` に配置し、署名ステップの直後に呼ぶ。universal binary は arch ごとに検査し、条件を満たさないファイルは削除して失敗させる。

```yaml
- name: Check hardened runtime (macOS)
  if: runner.os == 'macOS'
  run: |
    source scripts/check-hardened.sh
    check_hardened target/${{ matrix.target }}/release/my-bin   # 形態 A なら MyApp.app/Contents/MacOS/my-bin
```

## 共通: notarize の API キー

notarize は App Store Connect の API キー (チームキー) で行う (キーの選び方は [setup-certificates.md](setup-certificates.md) の「notarize のキーの選び方」)。secret の `APPLE_API_KEY_P8` を `$RUNNER_TEMP` の一時ファイルに書き、`notarytool submit` の `--key` に渡す。

- `printf` は shell の builtin なので、`.p8` の中身は argv に載らない。ファイルは `umask 077` で作って 0600 にする
- `--issuer` はチームキーに必須 (個人キーには付けない)
- `.p8` は notarize の後に消し、失敗した時もクリーンアップのステップで消す

## 形態 A: .app バンドルあり (staple 可)

LaunchAgent 常駐サービス等で TCC の Bundle ID 永続化が必要なプロダクト ([tcc-app-bundle.md](tcc-app-bundle.md))。`.app` を作成 → bottom-up 署名 → zip で notarize → **staple 可能**。

```yaml
- name: Sign .app bundle (macOS)
  if: runner.os == 'macOS'
  env:
    APPLE_SIGNING_IDENTITY: ${{ secrets.APPLE_SIGNING_IDENTITY }}
  run: |
    # bottom-up: バイナリ → .app
    codesign --sign "$APPLE_SIGNING_IDENTITY" --options runtime --force --timestamp \
      target/${{ matrix.target }}/release/MyApp.app/Contents/MacOS/my-bin
    codesign --sign "$APPLE_SIGNING_IDENTITY" --options runtime --force --timestamp \
      target/${{ matrix.target }}/release/MyApp.app
    codesign -dv --verbose=2 target/${{ matrix.target }}/release/MyApp.app

- name: Notarize (macOS)
  if: runner.os == 'macOS'
  env:
    APPLE_API_KEY_ID: ${{ secrets.APPLE_API_KEY_ID }}
    APPLE_API_ISSUER_ID: ${{ secrets.APPLE_API_ISSUER_ID }}
    APPLE_API_KEY_P8: ${{ secrets.APPLE_API_KEY_P8 }}
  run: |
    KEY_PATH="$RUNNER_TEMP/AuthKey_$APPLE_API_KEY_ID.p8"
    (umask 077 && printf '%s\n' "$APPLE_API_KEY_P8" > "$KEY_PATH")

    cd target/${{ matrix.target }}/release
    ditto -c -k --keepParent MyApp.app notarize.zip
    xcrun notarytool submit notarize.zip \
      --key "$KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" \
      --wait --timeout 10m
    xcrun stapler staple MyApp.app    # .app には ticket を埋め込める
    rm notarize.zip "$KEY_PATH"
```

## 形態 B: bare binary のみ (staple 不可)

`.app` が不要な通常の CLI ツール。**単独バイナリには staple できない** (ticket の埋め込み先がない) ため、notarize は `submit` までで完了する。Gatekeeper はオンライン検証で公証を確認する。

```yaml
- name: Sign binary (macOS)
  if: runner.os == 'macOS'
  env:
    APPLE_SIGNING_IDENTITY: ${{ secrets.APPLE_SIGNING_IDENTITY }}
  run: |
    codesign --sign "$APPLE_SIGNING_IDENTITY" --options runtime --force --timestamp \
      target/${{ matrix.target }}/release/my-bin
    codesign -dv --verbose=2 target/${{ matrix.target }}/release/my-bin

- name: Notarize binary (macOS)
  if: runner.os == 'macOS'
  env:
    APPLE_API_KEY_ID: ${{ secrets.APPLE_API_KEY_ID }}
    APPLE_API_ISSUER_ID: ${{ secrets.APPLE_API_ISSUER_ID }}
    APPLE_API_KEY_P8: ${{ secrets.APPLE_API_KEY_P8 }}
  run: |
    KEY_PATH="$RUNNER_TEMP/AuthKey_$APPLE_API_KEY_ID.p8"
    (umask 077 && printf '%s\n' "$APPLE_API_KEY_P8" > "$KEY_PATH")

    cd target/${{ matrix.target }}/release
    zip notarize.zip my-bin
    xcrun notarytool submit notarize.zip \
      --key "$KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" \
      --wait --timeout 10m
    rm notarize.zip "$KEY_PATH"   # staple なし (bare binary は ticket 埋め込み不可)
```

## 共通: keychain クリーンアップ (always)

署名や notarize が失敗しても一時 keychain と `.p8` を必ず削除する。

```yaml
- name: Clean up keychain (macOS)
  if: always() && runner.os == 'macOS'
  run: |
    if [ -f "$RUNNER_TEMP/app-signing.keychain-db" ]; then
      security delete-keychain "$RUNNER_TEMP/app-signing.keychain-db"
    fi
    rm -f "$RUNNER_TEMP"/AuthKey_*.p8
```

## 形態の選び方

| 状況 | 形態 |
|---|---|
| LaunchAgent 常駐 + 他アプリ / 保護リソースへアクセス (TCC 永続化が要る) | A: `.app` あり |
| 通常の CLI (TCC 関与なし) | B: bare binary |

形態 A の `.app` バンドル作成手順・Homebrew Cask 配布・tar に bare binary も同梱する理由は [tcc-app-bundle.md](tcc-app-bundle.md) を参照。
