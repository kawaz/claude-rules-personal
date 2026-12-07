# 認証設計パターン

「現役の標準」節の文書は、kawaz 製の他プロダクトへ持ち帰る (バックポートする) 前提の標準設計。各リポの DESIGN / DR では独自に書き起こさず、ここを正本として参照し差分だけを書く。「試した方式の記録」節の文書は現在使っていない方式であり標準ではない。採用する場合は前提から確かめ直す。

各文書が置く前提は「公開 FQDN + 有効な TLS 証明書」であり、安全性はその上で各文書の手順が担う。到達範囲を tailnet 内に限定することは防御の代わりにならない (手順は tailnet の外から到達される前提で成立させる)。

現在の実験足場 (設計の前提ではない): kawaz の手元では、常設のローカルアプリを Caddy (`caddy-app-proxy` リポ) 経由で tailnet の FQDN + `https` / `wss` として公開し検証している。TLS は前段の Caddy で終端し、daemon は内側 (`127.0.0.1`) で平文の `http` / `ws` を listen する。信頼するアプリと sandbox (信頼しないコンテンツ) は登録ドメイン (`eTLD+1`) を 2 本に分ける ([origin-separation.md](origin-separation.md))。Public Suffix List に `ts.net` が載っているため、tailnet 名 (`<tailnet>.ts.net`) 自体が 1 つの登録ドメインとなり、その配下のホスト名だけでは 2 本に分けられない。そのため 2 本とも自前の登録ドメインを使い、tailnet の IP を指す DNS レコードを置く (`caddy-app-proxy` リポの設計)。

## 現役の標準

- [passkey-registration-local-first](passkey-registration-local-first.md) — 登録起点をローカル CLI に閉じた passkey 設計 (登録 URL、RP ID、WebAuthn 検証、opaque token と cookie。複数 instance 複製節は現在未使用)。
  passkey, WebAuthn, 登録フロー, RP ID, attestation, pubKeyCredParams, self attestation, ES256 の DER 署名, signCount, user handle, access token, refresh token, httpOnly cookie, token rotate, 再利用検知, デバイス一覧
- [origin-separation](origin-separation.md) — 信頼するアプリと sandbox を登録ドメイン (`eTLD+1`) で分ける理由と不変条件。
  オリジン分離, sandbox, eTLD+1, registrable domain, サブドメイン分離, cookie tossing, SameSite, passkey 窃取, rpId, 信頼しないプレビュー, usercontent
- [multi-tab-token-refresh](multi-tab-token-refresh.md) — 複数タブ / プロセスで access token を共有しつつ安全に refresh する手順。
  複数タブ, refresh token, Web Locks, BroadcastChannel, rotate, 同時 refresh, タブ間共有
- [webhook-jws-jwks](webhook-jws-jwks.md) — JWKS を信頼の根にした webhook 署名 (鍵管理ゼロ、body を JWT にする形と detached JWS、`alg` 選定、`iss` と `jwks_url` の分離、寿命比率による自動鍵ローテーションと共有ストア、リプレイ窓、キャッシュ失効)。
  webhook, 署名検証, JWKS, kid, jwks_url, application/jwt, detached JWS, 生の body に署名, express.raw, 既にある受け手に署名を足す, 検証は任意から必須へ, ES256 を選ぶ理由, 強い alg だけ足す, 署名は r と s の連結, リプレイ, jti, 鍵 rotate, HMAC secret を持ちたくない, Standard Webhooks, 集約 JWKS, 401 と 400 の再送規則, stale な JWKS, 読み出し API の呼び手認証, Authorization Bearer の JWT, aud に受け口の URL, htm に method, nbf を断る, iat が未来, 時計が進んだ送り手, 401 の WWW-Authenticate, iss と配信の host, iss から jwks_url を作らない, 古いドメイン, 鍵の寿命, 鍵の入れ替え, 0.5L, 共有ストアに秘密鍵, Redis に鍵, 同時起動で鍵が 2 本, 不可分な操作, kid の採番, 未知 kid の取り直し, cooldown 30 秒, Cache-Control max-age, JWKS が空, 503 no-store, 起動で鍵を待たない, 鍵が読めない時の送信, 署名なしで送らない, stale の上限は max-age, 寿命を短くしてすぐ試す

## 試した方式の記録 (今は使っていない)

- [peer-auth-url-identity](peer-auth-url-identity.md) — TLS を信頼の根にした peer 間相互認証と、固定 id / 可変 endpoint の分離 (現在未使用)。
  peer 認証, mesh, 相互認証, TLS, iss/aud, JWS, challenge, glare, 相乗り, 鍵空間の分離, instance id, 引っ越し, endpoint リスト
- [self-endpoint-identification](self-endpoint-identification.md) — 自分の endpoint URL を probe または config 直書きで確定し起動時に検証する手順 (現在未使用)。
  self の確定, 自己識別, probe, Host ヘッダ, LB の裏, 自分の URL が分からない, 起動順序, listen してから検証
