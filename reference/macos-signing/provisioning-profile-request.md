# identifier と provisioning profile を kawaz に作ってもらう

Apple Developer のサイトでの identifier (App ID) の登録と provisioning profile の作成は、kawaz の Apple Account でのログインが要るので、AI にはできない。AI は「何が足りないか」を先に確かめ、入力値まで決めた依頼を出す。

## identifier と provisioning profile の違い

| | identifier (App ID) | provisioning profile |
|---|---|---|
| 何か | サイトに登録するアプリの名前 (`<Team ID>.<bundle ID>`) | Apple が署名した許可証のファイル (`.provisionprofile`) |
| 中身 | bundle ID と、使う capability | どの identifier のアプリか、どの証明書で署名されたものか、何の entitlement を許すか |
| 手元に来るもの | 無い (登録だけ) | ファイル。アプリの bundle の `Contents/embedded.provisionprofile` に入れて署名する |
| 作る順 | 先 | 後 (identifier と証明書を選んで作る) |

identifier には Explicit (1 つのアプリを指す) とワイルドカード (`com.github.kawaz.dev.*` のように前半が合うもの全部を指す) がある。profile の種類で使える identifier が変わる。

| profile の種類 | 動く Mac | 使える identifier | 対になる証明書 |
|---|---|---|---|
| Developer ID | どの Mac でも | Explicit だけ (1 つの profile に 1 つ) | Developer ID Application |
| macOS App Development | サイトに登録した Mac だけ | Explicit とワイルドカード | Apple Development (期限 1 年) |

## 要る場面

Developer ID の証明書で署名するだけのアプリには、identifier の登録も profile も要らない。要るのは、Apple の許可が無いと名乗れない entitlement を使う時。

- data protection keychain の access group (`keychain-access-groups`)。reference の `macos-process-protection/secrets-and-boundaries`
- System Extension / Network Extension。reference の `macos-signing/system-extension`

profile の無いまま、これらの entitlement を付けて署名した実行ファイルは、起動の時点で止められる (SIGKILL)。

## bundle ID と Provisioning Profile Name の決め方

開発版と公開版は identifier を分ける (reference の `dev-pub-repos`)。試験用の PoC は汎用の PoC 用の identifier で署名し、開発版と公開版の identifier を使わない。PoC のたびに identifier を作らずに済む。専用の capability (System Extension など) が要る PoC だけ、個別に `com.github.kawaz.poc.<name>` を作る。

| 用途 | bundle ID | Provisioning Profile Name |
|---|---|---|
| 公開版 | `com.github.kawaz.<name>` | `<Team ID>.com.github.kawaz.<name>` |
| 開発版 | `com.github.kawaz.dev.<name>` | `<Team ID>.com.github.kawaz.dev.<name>` |
| PoC (汎用。capability を足さなくて済むもの) | `com.github.kawaz.poc.shared` | `<Team ID>.com.github.kawaz.poc.shared` |

Provisioning Profile Name を `<Team ID>.<bundle ID>` にしておくと、ダウンロードしたファイルの名前 (記号が抜けて `<Team ID>comgithubkawaz<name>.provisionprofile` の形になる) から中身が分かる。

keychain の access group は profile が `<Team ID>.*` で許すので、identifier とは別に、署名する側が決める。製品は `<Team ID>.<bundle ID>`、汎用の PoC 用の identifier で署名する PoC は、PoC ごとに別の group (`<Team ID>.com.github.kawaz.poc.<PoC の名前>`) にして、PoC どうしで項目を共有させない。

## AI が先に確かめること

依頼の前に、既にある物を調べる。どれも読むだけで、ダイアログは出ない。

```bash
# 今有効な署名用の証明書 (Developer ID Application があるか、Apple Development が切れていないか)
security find-identity -v -p codesigning

# この Mac にある profile のファイル
mdfind -name .provisionprofile
ls ~/Library/Developer/Xcode/UserData/Provisioning\ Profiles 2>/dev/null

# profile の中身 (名前、identifier、許された access group、種類、期限、対になる証明書の SHA-1)
security cms -D -i <ファイル> | python3 -I -c '
import sys, plistlib, hashlib
d = plistlib.loads(sys.stdin.buffer.read())
e = d.get("Entitlements", {})
print("name:", d.get("Name"))
print("app id:", e.get("com.apple.application-identifier"))
print("access groups:", e.get("keychain-access-groups"))
print("developer id:", d.get("ProvisionsAllDevices"))
print("expires:", d.get("ExpirationDate"))
for c in d.get("DeveloperCertificates", []):
    print("cert sha1:", hashlib.sha1(c).hexdigest().upper())
'
```

- `developer id: True` なら Developer ID の profile、`None` なら開発用
- `cert sha1` が `security find-identity` の一覧に無い profile は、署名に使えない (証明書の期限切れか、別の Mac の証明書)
- 使える profile が既にあれば、依頼しない。別の製品の Explicit の profile は、bundle ID をその製品のものにしないと使えないので、PoC の間に合わせに限る

## 依頼の書き方

依頼には次の 4 つを入れる。入力値は AI が決めて書き、kawaz に考えさせない。

1. **欲しい物**: identifier と profile を 1 つずつ、表に並べる (公開版と開発版で 2 組になることが多い)。表は「環境 (開発用 / 本番用)」「種類 (identifier / profile)」「入力する欄」「値」「必要な理由」の列にする
2. **理由**: 何の entitlement のために要るか、無いと何ができないか
3. **手順**: 下の「サイトでの手順」を、入力値を埋めて書く。1 つの手順は「画面の見出し」「選ぶ物か入力する値」の組で書き (例: 「Select a type」で `App` を選ぶ)、画面の画像を添える
4. **返してほしい物**: ダウンロードしたファイルのパス

欲しい物の表の例:

| | 環境 | 種類 | 入力する欄 | 値 | 必要な理由 |
|---|---|---|---|---|---|
| a | 開発用 | identifier | Bundle ID | `com.github.kawaz.dev.<name>` | b の profile を作る前提。本番用と別の bundle ID にして、開発用のビルドに本番の keychain の項目を読ませない |
| b | 開発用 | Developer ID の profile | Provisioning Profile Name | `<Team ID>.com.github.kawaz.dev.<name>` | 開発用のビルドが、keychain の access group を名乗って起動するため |
| c | 本番用 | identifier | Bundle ID | `com.github.kawaz.<name>` | d の profile を作る前提 |
| d | 本番用 | Developer ID の profile | Provisioning Profile Name | `<Team ID>.com.github.kawaz.<name>` | 配布する版が、keychain の access group を名乗って起動するため |

値の欄には値だけを書き、どの欄に入れる値かは、サイトの欄の名前 (Bundle ID、Description、Provisioning Profile Name) で書く。「名前」のような、どの欄か決まらない語を使わない。いつまでに要るかは書かず、行ごとに必要な理由を書く。

依頼は `docs/QUESTIONS.md` の確認待ち (C) に起票する (reference の `docs-authoring/questions-registry`)。

## サイトでの手順

画面の表記は Apple が変えることがある。kawaz から「画面が違う」と聞いたら、この節を直す。

### identifier の登録

1. https://developer.apple.com/account/resources/identifiers/list で「+」を押す
2. 「Register a new identifier」で `App IDs` を選んで Continue

   ![Register a new identifier の画面。一番上の App IDs を選ぶ](assets/identifier-1-register-a-new-identifier.png)

3. 「Select a type」で `App` を選んで Continue

   ![Select a type の画面。App と App Clip のうち App を選ぶ](assets/identifier-2-select-a-type.png)

4. 「Register an App ID」で次を入力して Continue
   - Description: `<description>` (一覧の NAME の列に出る表示用の文字列。例: `PoC shared`、`Dev cache-warden`)。`@` `&` `*` `"` は使えない (画面の注記)。`-` と `.` は使える
   - Bundle ID: `Explicit` を選び、`com.github.kawaz.<name>` を入れる (例: `com.github.kawaz.poc.shared`)
   - Capabilities / App Services / Capability Requests: keychain の access group だけなら、何もチェックしない。System Extension などは該当の項目をチェックする

   ![Register an App ID の画面。Description と、Explicit の Bundle ID を入力する](assets/identifier-3-register-an-app-id.png)

5. 確認の画面で内容を確かめて Save を押す

「An App ID with Identifier '…' is not available」と出たら、その bundle ID は登録済み。そのまま profile の作成へ進む。

### Developer ID の profile の作成

1. https://developer.apple.com/account/resources/profiles/list で「+」を押す
2. 「Register a New Provisioning Profile」で、Distribution の一番下の `Developer ID` を選んで Continue

   ![Register a New Provisioning Profile の画面。Distribution の一番下の Developer ID を選ぶ](assets/profile-1-register-a-new-provisioning-profile.png)

   Development の `macOS App Development` を選ぶと、Apple Development の証明書を求められる。有効なものが無いと、次の次の画面で「No Certificates are available.」と出て進めない。その時は戻って `Developer ID` を選び直す (証明書を作る必要は無い)。

3. 「Select an App ID」で、Profile Type は `Mac` を選び、App ID に登録した identifier を選んで Continue (選択肢は `<Description> (<Team ID>.<bundle ID>)` の形で出る)

   ![Select an App ID の画面。Profile Type は Mac、App ID に登録した identifier を選ぶ](assets/profile-2-select-an-app-id.png)

4. 「Select Certificates」で `<組織名> (Developer ID Application)` を選んで Continue (複数ある時は、期限の日付が `security find-identity` に出る証明書と合う方)

   ![Select Certificates の画面。Developer ID Application の証明書を選ぶ](assets/profile-3-select-certificates.png)

5. 「Review, Name and Generate.」で、Provisioning Profile Name に `<Team ID>.<bundle ID>` を入れて Generate

   ![Review, Name and Generate. の画面。Provisioning Profile Name を入れる](assets/profile-4-review-name-and-generate.png)

6. 「Download and Install」で Download を押す

   ![Download and Install の画面。Download を押す](assets/profile-5-download.png)

ダウンロードしたファイルは、Mac でダブルクリックすると `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` に入る。iPhone や iPad で作った時は、ファイルを Mac に送る。

## 受け取った後に AI が確かめること

「AI が先に確かめること」の `security cms -D` のコマンドで、次を見る。

- `app id` が頼んだ `<Team ID>.<bundle ID>` であること
- `access groups` に使う group が入ること (`<Team ID>.*` か名指し)
- `developer id` が `True` であること (Developer ID を頼んだ時)
- `cert sha1` が、今有効な Developer ID Application の証明書と一致すること

外れていたら、どの項目がどう違うかを添えて作り直しを頼む。profile は秘密ではない (配布するアプリの中に入る)。
