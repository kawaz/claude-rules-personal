# 信頼するアプリと sandbox は登録ドメイン (eTLD+1) を分ける

信頼するアプリ本体と信頼しないコンテンツ (JS 付きの HTML プレビュー等) を同じホスト群から配信するときは、サブドメインではなく登録ドメイン (`eTLD+1`、registrable domain) を 2 本に分ける。

```mermaid
flowchart LR
    subgraph Bad["NG: サブドメイン分離 (同一 site: example.com)"]
        B1["ccmsg.myhost.example.com"]
        B2["ccmsg-files-hash.myhost.example.com"]
        B2 -.->|"同一 site 境界: cookie tossing / SameSite 無効化 / 親 RP ID で passkey 窃取"| B1
    end
    subgraph Good["OK: 登録ドメイン分離 (別 site)"]
        G1["ccmsg.apps.example.com (site: example.com)"]
        G2["ccmsg-files-token.sandbox.example.net (site: example.net)"]
        G2 ---|"site 境界で構造的に遮断"| G1
    end
```

## サブドメイン分離で抜けるもの

`ccmsg.myhost.example.com` と `ccmsg-files-{hash}.myhost.example.com` は origin は別でも site (`eTLD+1`) は同じ。ブラウザの境界は 2 種類ある。

- **origin 境界** (scheme + host + port): `localStorage` / `IndexedDB` / DOM アクセスはここで切れる
- **site 境界** (`eTLD+1`): SameSite cookie、cookie の `domain` 属性、WebAuthn の registrable suffix はここで切れる

サブドメインで分けただけでは site 境界が同一のままなので、次の 3 つが抜ける。1 は RP ID を親ドメインにしたときに、2 と 3 は RP ID に関係なく抜ける。

1. **passkey の窃取**: RP ID を `myhost.example.com` にすると、全サブドメインから registrable suffix として利用できる。信頼しないプレビュー内の JS が `navigator.credentials.get({rpId: "myhost.example.com"})` を呼び出し、偽 UI で Touch ID を踏ませれば assertion を取得できる。RP ID をアプリのホストそのもの (`ccmsg.myhost.example.com`、[passkey-registration-local-first.md](passkey-registration-local-first.md) の既定) にしている間は別サブドメインから使えないが、複数サブドメインで credential を共有しようとして RP ID を親へ上げた時点で開く
2. **cookie tossing**: sandbox 側から `document.cookie = "sid=...; domain=.myhost.example.com"` を書き込めるため、セッション固定攻撃が成立する
3. **SameSite の無効化**: 同一 site 扱いになるため、`SameSite=Lax` / `Strict` が CSRF 防御として機能しない

## 解

| 用途 | ドメイン | 例 |
|---|---|---|
| 信頼するアプリ本体 | `*.apps.example.com` | `ccmsg.apps.example.com` |
| 信頼しないコンテンツ (sandbox) | `*.sandbox.example.net` | `ccmsg-files-{token}.sandbox.example.net` |

- `*.apps.example.com` と `*.sandbox.example.com` は site がどちらも `example.com` であり、何も解決しない
- 末尾の登録ドメインが異なればよい (`.com` / `.net` / 別ドメイン名、いずれでも可)
- GitHub の `githubusercontent.com` や Google の `googleusercontent.com` と同じ構図。ドメイン 1 本分の年額コストで、上の 3 つの穴が構造的に消える

## 不変条件

apps ドメインには信頼するアプリしか置かない。信頼しないコンテンツを apps ドメインのサブドメインで配信すると、そのコンテンツと apps ドメインの間で上の 3 つが開く。
