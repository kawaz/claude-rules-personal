# notarize の API キーを kawaz に発行してもらう

notarize に使う App Store Connect の API キーの発行は、kawaz の Apple Account での App Store Connect へのログインが要るので、AI にはできない。AI は「どのキーが足りないか」を先に確かめ、キーの名前まで決めた依頼を出す。キーの使い方 (secrets への投入、`notarytool` への渡し方) は [setup-certificates.md](setup-certificates.md) を参照。

## API キーとは

App Store Connect の「ユーザとアクセス」→「統合」→「App Store Connect API」で作る鍵。notarize では `notarytool` の `--key` (`.p8` のファイル)・`--key-id`・`--issuer` の 3 つで認証する。

| | 中身 | 秘密か |
|---|---|---|
| キー ID | キーごとの英数字の ID。一覧の「キーID」の列と、`.p8` のファイル名 `AuthKey_<キーID>.p8` に出る | 秘密ではない |
| Issuer ID | チームで 1 つの UUID。キーの一覧の上に出る | 秘密ではない |
| `.p8` | キーの秘密鍵。生成した直後に 1 回だけダウンロードできる | 秘密 |

- 使うのは「チームキー」。隣のタブの「個人キー」は使わない (チームキーは `--issuer` が要り、個人キーには付けない)
- 役割 (画面の「アクセス」) は Developer にする。notarize はこの役割で通る
- キーに有効期限は無い。作った後で役割を足す変更はできない。チームのアクティブなキーは最大 50 個

## 要る場面

- 新しいプロダクトの notarize を、専用のキーが要るプロダクトとして始める時 (秘密を扱う物、入力やシステムに深く入る物)
- 新しいマシンや CI の置き場で notarize を始める時 (`notarize@<マシン名>: shared` 等が無い時)
- キーの漏洩や疑いがあり、差し替える時

それ以外のプロダクトは既にある `notarize@gha: shared` を使うので、依頼しない。

## キーの名前の決め方

`notarize@<置き場>: <対象>`。置き場は `gha` (GitHub Actions) か手元のマシン名 (`kawaz-mbp` 等)、対象は製品名か `shared`。どのキーもチームの全製品を notarize できるので、対象は「どのリポの secrets に置いたか」を表す。専用か `shared` かの決め方は [setup-certificates.md](setup-certificates.md) の「notarize のキーの選び方」。

- 名前は 30 文字まで。`@`・`:`・空白は使える
- 1Password の題名は `AppleDeveloper: APIKey: <キーの名前>` ([1password-items.md](1password-items.md))

## AI が先に確かめること

依頼の前に、既にある項目を題名で調べる (一覧の JSON は値を含まない)。

```bash
op item list --format json \
  | jq -r '.[] | select(.title | startswith("AppleDeveloper: APIKey: ")) | [.vault.id, .id, .title] | @tsv'
```

- 欲しい名前の項目があれば依頼しない
- 項目はあるが欄が欠けている時は、値を出さずに欄の名前を見る: `op item get <項目ID> --vault <保管庫ID> --format json | jq -r '.fields[].label'`

## 依頼の書き方

依頼には次の 4 つを入れる。キーの名前は AI が決めて書き、kawaz に考えさせない。

1. **欲しい物**: キーを表に並べる。表は「キーの名前」「アクセス」「1Password の題名」「必要な理由」の列にする
2. **理由**: どのリポの notarize に使うか、無いと何ができないか
3. **手順**: 下の「サイトでの手順」の URL を、query にキーの名前を入れて渡す。手順の文と画像を依頼に書き写さない
4. **返してほしい物**: 1Password に作った項目の題名 (値は返してもらわない)

欲しい物の表の例:

| | キーの名前 | アクセス | 1Password の題名 | 必要な理由 |
|---|---|---|---|---|
| a | `notarize@gha: <product>` | Developer | `AppleDeveloper: APIKey: notarize@gha: <product>` | `kawaz/<product>` の release workflow の notarize に使う。<product> は秘密を扱うので、漏れた時にこのリポのキーだけを無効にできるよう `shared` と分ける |

依頼は `docs/QUESTIONS.md` の確認待ち (C) に起票する (reference の `docs-authoring/questions-registry`)。

## サイトでの手順

手順は本トピックの `assets/api-key-steps.html` に書いてあり、変更もこの HTML に入れる (本書には写さない)。URL の query にキーの名前を入れて開くと、作るキーの一覧が出て、行を選ぶとその 1 つの入力値の表と、画面の画像つきの手順に切り替わる。rules リポジトリの artifacts (reference の `artifacts/workspace`) から配信されるので、kawaz にはこの URL を渡す。

```text
https://artifacts-kawaz-claude-rules-personal.kawaz-mbp.tmpspace.net/reference/macos-signing/assets/api-key-steps.html?key=<キーの名前>&key=<キーの名前>
```

| query | 値 | 必須 |
|---|---|---|
| `key` | キーの名前 (`notarize@gha: <product>` 等)。繰り返せる | 必須 |

- query の値は URL エンコードする (`@` は `%40`、`:` は `%3A`、空白は `+`。`python3 -I -c 'from urllib.parse import urlencode; print(urlencode([("key", "notarize@gha: findmy")]))'` で作れる)
- 画面の表記は Apple が変えることがある。kawaz から「画面が違う」と聞いたら、この HTML と `assets/` の画像を直す
- 画像はキー ID と Issuer ID を黒く塗った物を置く。入力欄は空欄にする (今回の値は HTML で重ねる)。撮り直した時も、公開のリポに置く前に同じく塗る

## 受け取った後に AI が確かめること

値を表示せずに確かめる。

```bash
# 欄が揃っていること
op item get <項目ID> --vault <保管庫ID> --format json | jq -r '.fields[].label'

# .p8 が読めて、そのキーで認証が通ること (提出はしない)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
op read --out-file "$T/AuthKey.p8" "op://<保管庫ID>/<項目ID>/APPLE_API_KEY_P8"
head -1 "$T/AuthKey.p8" | rg -q '^-----BEGIN PRIVATE KEY-----$' && echo "p8 の形は OK"
cat > "$T/api-key.env" <<'EOF'
APPLE_API_KEY_ID=op://<保管庫ID>/<項目ID>/APPLE_API_KEY_ID
APPLE_API_ISSUER_ID=op://<保管庫ID>/<項目ID>/APPLE_API_ISSUER_ID
EOF
op run --env-file="$T/api-key.env" -- sh -c '
  xcrun notarytool history --key "$1" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" >/dev/null && echo "認証 OK"
' sh "$T/AuthKey.p8"
```

- 欄 `APPLE_API_KEY_ID`・`APPLE_API_ISSUER_ID`・`APPLE_API_KEY_P8` があること
- `notarytool history` が認証エラーにならないこと (キー ID・Issuer ID・`.p8` が同じキーの物であること)

外れていたら、どの欄がどう違うかを添えて直してもらう。`.p8` を落とし損ねた時は同じキーから取り直せないので、そのキーを無効にして新しく発行してもらう。確かめたら [setup-certificates.md](setup-certificates.md) の「3. notarize の API キー」で secrets に入れる。
