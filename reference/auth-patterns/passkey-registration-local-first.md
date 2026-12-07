# 登録をローカルに閉じる passkey 設計

自分で立てた daemon の web 入口を「誰が来たか」で守るとき、passkey を使い**登録の起点をホスト上の CLI にだけ置く**設計。前段の proxy や外部 IdP へ認証を寄せず、daemon 自身が判定する。リモートからの登録経路も復旧経路も持たないことが安全性の根になる。

## 最低限のプロトコル

1. ホスト上の CLI が登録用 URL を 1 つ発行する。URL は `<webui の origin と path>/#register=<jwt>`。claims は `{ iss (発行 instance の id), sub (利用者の識別子), endpoint (登録を受ける入口の URL), rp_id, user_id, exp (10 分程度), jti }`
2. jwt の署名は**登録ごとに生成する乱数 secret による HMAC**。検証者が発行者自身なので公開鍵は要らず、secret は発行 instance のメモリにだけ置いて `exp` で捨てる。永続鍵を持たない
3. jwt は **fragment (`#`) で運ぶ**。fragment は server にも proxy log にも `Referer` にも乗らない
4. ページは `/auth/challenge` で challenge を取得し、`navigator.credentials.create()` を呼ぶ (`pubKeyCredParams` は `-7` (ES256) のみ、`attestation: "none"`、`residentKey: "preferred"`、`userVerification: "required"`、`user.id` = jwt の `user_id`、`rp.id` = jwt の `rp_id`)
5. 生成された credential と jwt を、jwt の `endpoint` の `/auth/register` へ POST する
6. 受けた側は jwt を HMAC で検証し、WebAuthn の登録検証を通し、**通ってから `jti` と challenge を消費する**。順序が逆だとブラウザ側の一時失敗 1 回で登録 URL が焼ける
7. `{ sub, credential id, COSE 公開鍵, user_id, 登録時刻 }` を credential record として保存する

![ホスト上の CLI、ブラウザ、authenticator、入口の間の登録の手順 1〜7](assets/passkey-registration-sequence.svg)

複数 instance へ複製する構成 (現在未使用) で、受けた instance が発行者でないときは、HMAC 検証と challenge 消費を発行者へ問い合わせる (「複数 instance に複製する」節)。

attestation は `none` で足りる。「この credential を作ってよい人か」は jwt が既に担保しており、authenticator の出自証明は要件に無い。attestation を要求すると証明書チェーン検証と信頼リストという管理対象が増えるだけになる。

`pubKeyCredParams` は COSE 番号で渡す。受け付ける `alg` は「今使っているもの」に「それより強いもの」を足す方向でのみ増やし、同等か弱いもの (`RS256`、`EdDSA`) は並べない。並べた `alg` はすべて検証コードと攻撃面を増やす。

- 現在は `ES256` (`-7`) のみ。この文書が想定する authenticator (Apple プラットフォームの passkey) が作る credential は `ES256` だけであり、Secure Enclave の楕円曲線鍵も P-256 に限られる (根拠は [webhook-jws-jwks.md](webhook-jws-jwks.md) の `alg` の節)
- 次に足すのは ML-DSA (RFC 9964 の COSE 番号)。authenticator が対応したら `pubKeyCredParams` の先頭に置き、`ES256` は後ろに残す。1 利用者に複数 `alg` の credential を持てる record 構造にしておく
- 検証に使う `alg` は、登録時に record へ保存した公開鍵の `alg` だけで決める。assertion 側が名乗る値では選ばない

**passkey の署名 alg 選定判断基準日: 2026-12-05** (選定を変えたらこの日付と根拠も一緒に更新する)

`residentKey: "preferred"` では discoverable でない credential が作られることがある。その credential は `allowCredentials` を空にした認証 (利用者を先に特定しない入口) には出てこないため、そのような入口しか持たない場合は `"required"` にする。

発行 instance が再起動すると secret が消えて登録は失敗する。fallback は置かず CLI で URL を発行し直す (エラー文言も「登録 URL を再発行してください」にする)。

## RP ID の制約

WebAuthn の RP ID は origin ではなく **domain** であり、credential は「今開いているページの effective domain か、その registrable suffix」でしか作成・利用できない。

- 既定の `rp_id` は入口 URL のホスト (webui が入口と同じホストから配信される構成)
- webui を別サブドメインへ置く場合は、共通の registrable domain を `rp_id` に渡す。server 側は「`rp_id` が入口のホストと一致するか、その registrable suffix である」ことだけを検証する。同じ registrable domain の下に信頼しないコンテンツを置かない (置くとその JS も同じ `rp_id` を使える。[origin-separation.md](origin-separation.md))
- `clientDataJSON.origin` の期待値は入口の origin ではなく **webui の origin 集合**。ページを配信している場所が origin を決める
- `crossOrigin` と `topOrigin` は**両方を独立に検査する**
  - `crossOrigin` は **`true` のときだけ拒否**する。この field は OPTIONAL のため (L3 §5.8.1)、「present であること」を要求してはならない。Chrome 系は最上位フレームでも常に `false` を送るため、present であることを拒否条件にしてもならない
  - `topOrigin` は **present なら拒否**する (iframe 内からの登録・認証を許さない)
  - WebAuthn L3 §5.8.1 では `crossOrigin` が `sameOriginWithAncestors` の否定、`topOrigin` が `crossOrigin: true` のときにのみ設定される最上位 origin と定義されるため含意関係にあるが、片方だけに頼ってはならない。`topOrigin` は L3 で追加された field のため L2 相当の client は `crossOrigin: true` のみ送り `topOrigin` を付けず、逆に `topOrigin` のみ付いて `crossOrigin` が欠ける不整合な client を片方検査では通してしまう。検証手順 (§7.1) でも両者は別 step で扱われ、`topOrigin` が present なら「cross-origin iframe 内での作成を RP が想定しているか」を問う (想定しない設計なので present 時点で拒否)
- 同じ RP ID の入口が複数あっても (`https://h.example/` と `https://h.example/personal`)、credential は 1 つで足りる

## 検証手順

節番号は WebAuthn Level 3 (W3C Recommendation 2026-08-25。以下 L3) のもの。**WebAuthn の参照版 選定判断基準日: 2026-11-27** (選定を変えたらこの日付と根拠も一緒に更新する)

登録 (L3 §7.1):

1. `clientDataJSON.type` が `webauthn.create`
2. `challenge` が発行した値と一致する
3. `origin` が webui の origin 集合に含まれる
4. `crossOrigin` が `true` でなく、`topOrigin` が無い
5. `authData.rpIdHash` が `sha256(rp_id)` と一致する
6. UP と UV の flag が立っている (UV は必須)
7. BE が 0 なのに BS が 1 なら拒否する。BS は「バックアップ可能な credential が現在バックアップされている」ことを示すため、BE=0 かつ BS=1 は authenticator data として成立しない (L3 §7.1 の無条件 step)。通過した BE / BS はそのまま credential record へ保存する
8. 公開鍵の `alg` が `create()` へ渡した `pubKeyCredParams` のいずれかと一致し、鍵の `crv` も適合する (`-7` は P-256、L3 §5.8.5)
9. `fmt` が `none` で `attStmt` が空、または `fmt` が `packed` で `attStmt` に `x5c` が無い (self attestation)。client は `attestation: "none"` を受けても aaguid が全 0 の self attestation は書き換えずに通す (L3 §5.1.3)。後者は L3 §8.2 の手順で credential 自身の公開鍵による署名を検証する。それ以外の `fmt` は拒否する
10. credential id が 1023 byte 以下
11. credential id が既存 record と重複しない

**extensions は要求せず、出力も判定に使わない。** `create()` に `extensions` を渡さないため、authData の extensions や `getClientExtensionResults()` に何か載っていても client が自発的に足したものである。L3 §7.1 は未要求 extension 出力を「無視するか attestation を拒否するか」を RP の方針に委ね、要求した extension も全出力が返らない前提で扱えとしている。この設計の判定 (作成権限 = jwt、操作者 = UV) は extension に依存しないため**無視する側**に倒す (拒否に倒すとブラウザや authenticator が将来足す extension で登録が壊れる)。`credProps` (resident key になったかの報告) のような保守 UI 向け extension を後から要求する場合も、出力は BE / BS と同じく記録に留め可否判定には使わない。

認証 (L3 §7.2):

1. `type` が `webauthn.get`
2. `challenge`、`origin`、`crossOrigin`、`topOrigin`、`rpIdHash`、UP / UV、および「BE=0 かつ BS=1 なら拒否」(L3 §7.2 でも無条件 step) は登録と同じ
3. `userHandle` を record の `user_id` と照合する。`allowCredentials` を空にした認証では authenticator が必ず `userHandle` を返すため、present と一致の両方を見る。`allowCredentials` を渡した認証では discoverable でない credential が `userHandle` を返さないことがあるため、record は credential id で引き `userHandle` は present のときだけ一致を見る (L3 §5.2.2、§7.2)
4. 署名 (`authData || sha256(clientDataJSON)`) を record に保存した公開鍵の `alg` (現在は `ES256`) で検証する。`ES256` の署名は ASN.1 DER で届くため (L3 §6.5.5)、WebCrypto の ECDSA が求める固定長 r・s 連結形式へ検証前に変換する
5. `signCount` は **record 値が非 0 なら「提示値 > record」を要求**する (提示 0 も退行として拒否)。record が 0 なら提示値をそのまま保存する (同期 passkey は常に 0 を返すため、0 のまま据え置く経路が必要)
6. `authenticatorData` の flags のうち **BE (backup eligible) / BS (backup state) を登録時・認証時とも record へ記録**する。同期 passkey (BE=1) かデバイス束縛 (BE=0) かが保守 UI の手がかりになり、`signCount` が常に 0 である理由も BE=1 と対で説明が付く。成立しない組 (手順 2 の BE=0 かつ BS=1) の拒否を除き、BE / BS は認証の可否判定には使わない
7. BE は credential 作成時に決まり変わらない性質であり (L3 §6.1.3 の MUST NOT change)、BS は時間とともに変わり得る。L3 §7.2 の「record の BE と提示 BE の一致検証」は「backup state を RP の業務判断や方針に使う場合」に限る条件付き step のため、この設計では拒否条件にしない。record と食い違う BE を観測したら、BS の変化と同じく保守 UI へ出す異常として記録する (BS が 1 → 0 へ落ちた credential は単一端末紛失で失われ得るため、追加登録を促す手がかりになる)

`user_id` (WebAuthn の user handle) は **server が `sub` ごとに 1 度だけ決めた 16 byte の乱数**を使い回す。authenticator は handle を server の手の届かない場所へ保存するため、同じ利用者に 2 つの値を配ると端末上で 2 アカウントに見える。同じ `sub` への追加登録では既存の handle を再利用する。

WebAuthn の検証にフル機能の library は要らない。必要なのは小さな CBOR decoder (`attestationObject` と COSE 鍵)、WebCrypto (署名の verify、`sha256`、HMAC)、`ES256` 署名を DER から r・s 連結へ直す短い変換だけであり、challenge や session を自前で持ち検証方針を内部固定する library を入れると attestation 固定や challenge 転送といった細かい制御が効かなくなる。一方、状態を持たず期待値 (challenge、origin、許容 `fmt`、`topOrigin` 可否) を呼び出し側から受けて検証だけ行う部品なら制御は呼び出し側に残るため使ってよい (kawaz の `@kawaz/passkey-server` がこの形)。

## token は署名しない opaque 値

access / refresh token は署名せず、乱数 (base64url) を **token family** に入れて保存し、検証は lookup で行う。署名鍵を持つと保管・rotate・配布の管理対象が増えるが、record を引く形なら鍵なしで同じことができる。

- `family = { id, sub, iss (mint した instance), access: { value, exp }, refresh: { value, exp }, 退役世代の記録 }`
- **access はブラウザのメモリにだけ置き**、WebSocket の handshake へ subprotocol (`<名前空間>.token.<値>`) で載せる。server は選んだ subprotocol を echo し、proxy が `Sec-WebSocket-Protocol` を透過することが要件になる
  - subprotocol を選ぶ理由: ブラウザの `WebSocket` (`new WebSocket(url, protocols)`、WHATWG WebSockets) が handshake で JS から触れるのは **URL と subprotocol の 2 つだけ**であり (`Authorization` 等の任意 header は付けられない)、RFC 6455 §10.5 も client 認証方式を HTTP 上の任意手段に委ねている。URL (query) に載せると access log・proxy log・履歴に残り、cookie に載せるとブラウザが自動付与するため origin 検査漏れ時の cross-site WebSocket (CSWSH) に使われる。subprotocol なら JS がメモリから明示的に載せたときだけ送られ、access が短命なので handshake header の露出も `exp` で閉じる
  - 実装上の制約は 2 つ: (1) server は受け取った候補のうち 1 つを echo しなければならない (候補外を返すと RFC 6455 §4.1 で client が接続失敗とし、echo を省くと RFC 上は「subprotocol なし」で成立するものの、ブラウザは WHATWG WebSockets の規定で `protocols` 指定時に `Sec-WebSocket-Protocol` 応答が無ければ失敗させる)。(2) subprotocol は RFC 2616 の `token` (§4.1 / §4.3) の文字集合に従うため、base64url は padding (`=`) 無しで使う
- **refresh は httpOnly cookie**。名前は `__Secure-` prefix + 「発行者 id と `sub` のハッシュ」(同一ブラウザが複数 instance / 利用者を持てるように)、属性は `HttpOnly; Secure; SameSite=Strict`、`Path` は認証経路の prefix とする。**`Path` は認可境界ではない** (同一 origin の JS は任意パスへ fetch できる) ため、絞り込みの目的は帯域と露出面の削減に留まる
- **`__Host-` ではなく `__Secure-` + `Path` を選ぶ**: 同一ホストの別パス prefix (`https://h.example/` と `https://h.example/personal/`) を別の入口 (別登録) として扱うには cookie を `Path` で分ける必要があるが、`__Host-` は `Path=/` を強制するため使えない。他ホストが同名 cookie を broader な `Path` で上書きする cookie tossing は、eTLD+1 の分離 (信頼するアプリと sandbox で登録ドメイン自体を分ける。[origin-separation.md](origin-separation.md)) で構造的に封じる前提とする
- `localStorage` には置かない (XSS 1 つで長期 token が抜ける)

### rotate と再利用検知

refresh は使うたびに rotate する。family は**退役した値のダイジェストを本来の `exp` まで保持**し、**どの世代の値でも再提示を検知したら family ごと失効させる**。直前 1 世代だけは再送の猶予として、猶予時間内に限り前回の応答を返す。

family へ書き込めるのは **mint した instance のみ (単一 writer)**。複数 instance で並行 rotate すると LWW 複製時の合流で片方が消え、再利用検知が誤発火する。失効は record 削除ではなく **tombstone** として複製する (削除にすると、分断中の peer が持っていた生存コピーが復帰時に新しい書き込みとして復活する)。

同じ利用者が複数ページを開いているときに access を 1 本のまま refresh する手順は [multi-tab-token-refresh.md](multi-tab-token-refresh.md) を参照。

### 接続の期限

認証済みの長命接続には access token の `exp` を接続期限として持たせ、クライアントは `exp` 前に refresh して**同じ接続上の refresh op で期限を延長する** (切断しない)。`exp` で必ず切断すると画面が周期的に瞬く。切断するのは延長を怠った接続だけとし、切られた側は refresh → 再接続、refresh も無効なら passkey で再認証する。

## 複数 instance に複製する

**この節の構成は現在使っていない (試した方式の記録であり、現役の標準ではない)。採用する場合は前提から確かめ直す。**

credential record と token family を peer 間で複製すると、どの instance に来た利用者も認証できる。ただし**発行者にしか無い情報**が 3 場面あり、受けた instance は instance 間転送経路で発行者へ問い合わせる:

| 場面 | 発行者にしか無いもの |
|---|---|
| 登録 jwt の検証 | HMAC secret |
| WebAuthn challenge の消費 | challenge の在庫 |
| token family の rotate | 単一 writer 権限 |

challenge には**発行者の id を埋め込む**。これで LB の裏で発行 instance と応答 instance が異なっても動作する (応答側が assertion を検証し、challenge 消費だけを発行者へ依頼する)。同じ理由で、後述の 6 桁コードは**受けた側が判定せずそのまま発行者へ運ぶ** (受けた側で判定すると試行回数が instance ごとに分散し、cluster 全体へ総当たりできるため、試行回数は 1 箇所で数える)。

record を汎用 kv に載せてはならない。利用者 role が読み書きできる場所へ置くと token が漏洩し、record 改竄で権限昇格ができる。role を instance に限定した専用の複製先を持つ。

## 保守情報 — 「記憶の手がかり」は認証の材料ではない

デバイス一覧 / セッション一覧のような保守 UI が持つべき情報の一般則:

- **名前は 2 種類あり、意味が違う**: 発行時に管理者が付ける「誰宛に発行したか」のラベルと、登録ページで利用者が付ける「どの端末か」のラベル。前者は jwt に載せ、後者は UA から既定値を作って利用者に編集させる。複数端末を持つ利用者が自分の一覧を保守できるのは後者があるからで、片方だけでは足りない
- **登録時と最終利用時の `{ 時刻, IP, User-Agent }` は認証材料ではなく記憶の手がかり**: IP の正当性を検証するのではなく、利用者が一覧を見て「自宅プロバイダの IP だから自分だ」「この時刻に自分で登録した」と思い出せれば足りる。利用者が許可すれば都市レベルの位置情報を足すのも有効。逆にこれらを認証判断へ使い始めると、IP 変化だけで締め出すか偽装 UA を信じるかのどちらかに転ぶ

## 任意のゲート (層として独立に積む)

上の最低限プロトコルに独立して積める追加確認。いずれも「無くても成立する」層として設計する。

### (a) CLI が提示する 6 桁コード

CLI が URL とは**別に** 6 桁コードを表示し、ページが入力して登録要求へ添える。URL とコードが別経路でブラウザへ届くため、URL が漏れただけでは登録できない。

- **試行回数上限 (3〜5 回でその URL を失効) が無いと総当たりで無意味になる**。コードは `jti` に束縛し、回数は発行者だけが数える
- jwt から導出したコードを CLI とページの両方へ表示して**目視照合させる形は採らない**。それは「端末が CLI の隣にある」確認にしかならず、URL を持つ第三者を排除しない

### (b) ホスト PC の生体認証による承認

登録要求を受けても完了させず保留し、CLI 側で OS の生体認証 (macOS なら LocalAuthentication 等) を要求する。承認画面には**これから登録する credential の内容 (名前 / 端末 / コード / 時刻) を提示する** (同意対象と実際の結果が一致しなければ (WYSIWYS) 承認は署名として意味を持たない)。承認は `create()` 後の credential id に束ね、別要求へのすり替えを防ぐ。離席中の第三者による登録を防ぐ層であり、承認起点を CLI に置くのは登録がローカルに閉じる性質をそのまま延ばすため。

**守れる範囲を正直に明記する。** 同じ uid で操作できる第三者は daemon 自体を書き換えられるため、これは「通りすがりが飛ばせない確認」であって完全な境界ではない。境界にしたい場合は、承認を**署名済みの別 helper プロセス** (Hardened Runtime、鍵は Secure Enclave 等) へ分離し、daemon 側が helper の署名を検証する構成にする。

## 不採用

| 案 | 理由 |
|---|---|
| 人の認証を前段 (forward auth / VPN の identity) へ寄せる | 前段構成が利用者ごとに異なり、daemon が「誰か」を知る形が揃わない。passkey なら daemon 自身が判定でき前段は透過でよい |
| instance の永続鍵で token を署名する | 鍵の保管・rotate・配布の管理対象が増える。record lookup + 発行者への問い合わせで鍵なしに実現できる |
| token を `localStorage` に置く | XSS 1 つで長期 token が抜ける。httpOnly cookie なら JS から読めない |
| challenge や session を自前で持つ WebAuthn library を入れる | attestation 固定や challenge 転送といった制御が効かなくなる。検証手順自体は短い (状態を持たず期待値を呼び出し側から受ける検証部品はこの理由に当たらない) |
| リモートからの登録・復旧経路 | 登録がローカルに閉じること自体がこの設計の安全性の根 |
