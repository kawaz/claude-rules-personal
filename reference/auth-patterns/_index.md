# 認証設計パターン

「現役の標準」の節の文書は、kawaz 製の他プロダクトへ持ち帰る (バックポートする) 前提の標準である。各リポの DESIGN / DR は独自に書き起こさず、ここを正本として参照し、差分だけを書く。「試した方式の記録」の節の文書は今は使っていない方式で、標準ではない。採るなら前提を確かめ直す。

各文書が置く前提は「公開 FQDN + 有効な TLS 証明書」で、安全性はその上で各文書の手順が担う。到達できる範囲を tailnet の中に限ることは、その守りの代わりにならない (手順は tailnet の外から到達される前提で成り立たせる)。

今の実験の足場 (設計の前提ではない): kawaz の手元では、常設のローカルアプリを Caddy (caddy-app-proxy リポ) 経由で tailnet の FQDN + https / wss で出して試している。TLS は前段の Caddy で終端し、daemon は内側 (127.0.0.1) で平文の http / ws を listen する。信頼するアプリと sandbox (信頼しないコンテンツ) は登録ドメイン (eTLD+1) を 2 本に分ける (origin-separation)。tailnet の名前 (`<tailnet>.ts.net`) は、Public Suffix List に `ts.net` が載っているのでそれ自体が 1 つの登録ドメインで、その下のホスト名だけでは 2 本にならない。2 本とも自前の登録ドメインを使い、tailnet の IP を指す DNS レコードを置く (caddy-app-proxy リポの設計)。

## 現役の標準

- [passkey-registration-local-first](passkey-registration-local-first.md) — 登録をローカル CLI に閉じた passkey 設計 (登録 URL、RP ID、token と cookie。複数 instance への複製の節は今は使っていない)。
  passkey, WebAuthn, 登録フロー, RP ID, attestation, pubKeyCredParams, self attestation, ES256 の DER 署名, signCount, user handle, access token, refresh token, httpOnly cookie, token rotate, 再利用検知, デバイス一覧
- [origin-separation](origin-separation.md) — 信頼するアプリと sandbox を登録ドメイン (eTLD+1) で分ける理由と不変条件。
  オリジン分離, sandbox, eTLD+1, registrable domain, サブドメイン分離, cookie tossing, SameSite, passkey 窃取, rpId, 信頼しないプレビュー, usercontent
- [multi-tab-token-refresh](multi-tab-token-refresh.md) — 複数タブ / プロセスで access token を共有しつつ安全に refresh する手順。
  複数タブ, refresh token, Web Locks, BroadcastChannel, rotate, 同時 refresh, タブ間共有
- [webhook-jws-jwks](webhook-jws-jwks.md) — JWKS を信頼の根にした webhook 署名 (鍵管理ゼロ、body を JWT にする形と生の body に detached JWS で署名する形、alg の選び方、iss と jwks_url を別の設定値で持つ、鍵の寿命の比率で回す自動入れ替えと共有ストア、リプレイ窓、キャッシュの失効)。
  webhook, 署名検証, JWKS, kid, jwks_url, application/jwt, detached JWS, 生の body に署名, express.raw, 既にある受け手に署名を足す, 検証は任意から必須へ, ES256 を選ぶ理由, 強い alg だけ足す, 署名は r と s の連結, リプレイ, jti, 鍵 rotate, HMAC secret を持ちたくない, Standard Webhooks, 集約 JWKS, 401 と 400 の再送規則, stale な JWKS, 読み出し API の呼び手認証, Authorization Bearer の JWT, aud に受け口の URL, htm に method, nbf を断る, iat が未来, 時計が進んだ送り手, 401 の WWW-Authenticate, iss と配信の host, iss から jwks_url を作らない, 古いドメイン, 鍵の寿命, 鍵の入れ替え, 0.5L, 共有ストアに秘密鍵, Redis に鍵, 同時起動で鍵が 2 本, 不可分な操作, kid の採番, 未知 kid の取り直し, cooldown 30 秒, Cache-Control max-age, JWKS が空, 503 no-store, 起動で鍵を待たない, 鍵が読めない時の送信, 署名なしで送らない, stale の上限は max-age, 寿命を短くしてすぐ試す

## 試した方式の記録 (今は使っていない)

- [peer-auth-url-identity](peer-auth-url-identity.md) — TLS を信頼の根にした peer 間相互認証と、固定 id / 可変 endpoint の分離 (今は使っていない)。
  peer 認証, mesh, 相互認証, TLS, iss/aud, JWS, challenge, glare, 相乗り, 鍵空間の分離, instance id, 引っ越し, endpoint リスト
- [self-endpoint-identification](self-endpoint-identification.md) — 自分の endpoint URL を probe か config 直書きで確定し、起動時に検証する (今は使っていない)。
  self の確定, 自己識別, probe, Host ヘッダ, LB の裏, 自分の URL が分からない, 起動順序, listen してから検証
