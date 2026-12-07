# エコシステムレビュー指摘 — canddy-app-proxy

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/10、一時 public 化で clone)

22 コミット（7/12〜8/16）。Caddy + tailscale + Let's Encrypt DNS-01（Route53）を用い、Mac 上のローカルアプリ（ccmsg / hyoui / llm-gateway）を `*.<host>.kawaz.jp`（apps）と `*.<host>.tmpspace.net`（sandbox）の **2 本の eTLD+1** で wss 公開する基盤である。

設計文書 §3「サブドメイン分離では site 境界が同じままで passkey 窃取 / cookie tossing / SameSite 無効化がすべて抜けるため、登録ドメインを 2 本に分ける」が核を成す。続く §7（認証の二層構造、forward-auth ゲート不採用、RP ID = 親ドメインとその不変条件、Related Origin Requests 禁止、capability URL）と §7b（WebAuthn の落とし穴: origin を Host から組み立てない、同期パスキーの signCount = 0、BE / BS 記録）は、reference の `auth-patterns/` の前提そのものである。ACME 用 IAM を「TXT かつ `_acme-challenge.` 名前限定」まで絞っている点や、`tailnet_only` の理由（macOS 非 root は特定 IP + port < 1024 の bind が不可のため全 IF listen + `remote_ip` matcher を使う）を Caddyfile のコメントに残している点は、インフラ設定リポジトリとして極めて高水準であり、「localhost のポートで満足するプロダクトが大嫌い」という方針の実体になっている。

## 指摘一覧

### CA-1 ★2 reference の passkey 文書と canddy §7 の不一致を解消する

- 指摘: 同じ kawaz の設計でありながら、後発（reference / ccmsg DR-0001）と先行（canddy §7）で 2 点が食い違っている。(a) cookie: canddy は「セッション cookie は `__Host-` 必須（domain 不可、path=/ 強制により tossing 不可）」とする一方、reference は「`__Secure-` + Path を認証経路プレフィックス + 名前に発行者 id と sub のハッシュ」としている。(c) BE / BS: canddy §7b は「登録時・認証時に記録して同期鍵かデバイス束縛かを判別」とあるが、reference の検証手順には記載が無い（R-8 で指摘した内容がここにあった）。(a) は eTLD+1 分離で tossing が構造的に封じられているため `__Host-` でなくてよい判断と思われるが、理由が未記載である。なおライブラリ選定の差異は段階の違い（自作を上げ切ってからライブラリと比較する kawaz の流儀、P-4）のため対象外とする。
- 修正案: 後発である reference 側を正本とし、(a) については「`__Host-` にしない理由: eTLD+1 分離で tossing は既に封じてあり、Path を認証経路に絞る方を優先」を cookie 節に 1 句追記する。(c) の BE / BS 記録は検証手順に組み込む（R-8 に統合）。canddy §7 / §7b の冒頭には「後発の設計は reference の passkey 文書が正本。ここには前段（ドメイン・TLS・到達性）の設計だけを残す」と明記し、§7 の passkey 実装部分を削るか reference へのリンクに置き換える（両方に残すと 3 か所目の乖離が生じる）。

### CA-2 ★1 CLIProxyAPI (`cpamc-*`) の route が残骸

- 指摘: Caddyfile に `cpamc-*` の route が 4 か所、README に 3 か所残っている。`llm-gateway` が CLIProxyAPI を置き換え済み（rules-personal も 9/9 に cliproxyapi 記述を削除）であり、`X-Forwarded-*` をすべて削る特殊処理や `/management.html` への 302 は現在使われていない。
- 修正案: 該当の route と README の節を削除する。なお `X-Forwarded-*` を削る手法自体は「backend が `X-Forwarded-For` を実クライアントと誤認する時の対処」として findings か memory に 1 行残す価値がある。

### CA-3 ★1 public 化中の README の識別子

- 指摘: README に tailnet IPv4 / IPv6、Route53 zone ID、AWS account ID と role ARN、ホスト名がベタ書きされている。単体で秘密情報ではない（zone ID や account ID は公開情報の類）が、`sanitize-local-paths` / `secret-hygiene` の判定軸「public に出るか」で見ると、一時 public 化の間はこれらがまとめて露出している。private に戻すなら問題ない。
- 修正案: private に戻す。public のまま続けるなら、tailnet IP や account ID を README から `docs/` の private 側か 1Password のメモへ移し、README には「値は運用ノート参照」と記す。
