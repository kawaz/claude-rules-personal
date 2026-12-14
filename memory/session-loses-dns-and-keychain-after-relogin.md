# macOS のログアウト・ログインをまたいだセッションは、名前解決と Keychain が使えなくなる

kawaz が macOS をログアウトしてログインし直すと、その前から動いていた Claude Code のセッション (hyoui の `run --detached` で残る物) は、ネットワークの名前解決と Keychain へのアクセスができなくなる (kawaz 2026-12-14)。機械やネットワークの故障ではないので、設定を調べ回らず、自分のセッションを再起動する。

## 見分け方 (2026-12-14 の実測)

- `gh` が `error connecting to api.github.com`、`curl` が `Could not resolve host` を返す。どのホスト名も引けない
- IP アドレス直接なら届く (`ping 1.1.1.1` と `https://1.1.1.1/` が通る)
- `scutil --dns` が `No DNS configuration available` を返す
- `networksetup` が `AuthorizationCreate() failed: -60008` を返す
- 直前まで同じセッションで `gh` や push が通っていた
- Keychain を使う操作 (1Password の認証、署名、secret の読み出し) も同じ時に失敗する

## 直し方

ccmsg の `session` ツールで、自分のセッションを `restart` する (`{ "op": "restart", "session_id": "<自分の id>" }`)。同じ id で開き直り、会話は続く。2026-12-14 に、再起動の直後から `scutil --dns` に nameserver が出て `gh` と push が通ることを確かめた。再起動の前に、走らせているバックグラウンドの処理と、未 push の commit の場所を控えておく。

ほかのセッションも同じ状態になっている。push や外部への取得が止まったという連絡が来たら、この件を伝える。
