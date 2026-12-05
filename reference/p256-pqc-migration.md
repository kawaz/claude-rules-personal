# ECDSA P-256 からの移行と耐量子暗号 (PQC) への対応

Web / メールサーバの証明書、TLS の鍵共有、JOSE / COSE (ES256) の署名と暗号、Apple Secure Enclave の鍵について、P-256 をいつまで使えるか・何へ移すかを決める時に読む。

P-256 移行の選定判断基準日: 2026-12-05。期限・ブラウザの方針・OS の対応は外部の情勢で変わるので、日付が古ければ末尾の一次資料で確かめ直す。

## 前提となる動き (2026-12-02〜03)

- **米政府 (ONCD・NSA・CISA) の共同声明**: AI 企業から、現在使われている一部の暗号の安全性に影響し得る発見の開示を受けたと公表した。「直ちに広範な脅威ではない (not an immediate and widespread threat)」としつつ、大統領令 14412 号に基づく PQC 移行の加速を産業界に求めた
- **NSA の勧告 (CSA『Immediate Actions to Push Toward Post-Quantum』)**: CNSA 2.0 (ML-KEM / ML-DSA 等) への移行を急ぐよう求め、暫定の古典暗号の基準 (CNSA 1.0 相当) に満たないもの、つまり **P-384 / P-521 以外の楕円曲線 (P-256、X25519 / Ed25519 を含む) と RSA-3072 未満** を洗い出して置き換えるよう勧告した
- **テック企業の共同声明**: Amazon、Anthropic、Apple、Cloudflare、Google、Meta、Microsoft、OpenAI、Oracle が、NIST PQC 標準への早期移行を支持した
- **Cloudflare**: 自社製品と内部基盤の完全な PQC 化の目標を 2029 年から 2027 年に前倒しした (Project Quantum Leap。2027 年 Q1 に耐量子証明書 MTC の発行準備を終える予定)
- **Chrome**: **2027-03-15 から、ECDSA P-256 (`secp256r1`) の鍵を使う CA を信頼しない**。証明書チェーン (ルート CA か中間 CA) に P-256 鍵の CA が含まれるサイトでは全画面の警告 (インタースティシャル) が出る。ルート CA が P-384 でも中間 CA が P-256 なら対象になる。2026-11 に新規発行された TLS 証明書の少なくとも 27.5% (約 1 億 7,320 万枚、64 の発行 CA) が P-256 の中間 CA から直接署名されている (ctlogs.dev の調査。Google Trust Services の `WE1`、ZeroSSL、SSL.com、Cloudflare や Sectigo の一部の ECC 中間 CA など)
- **Firefox**: TLS 1.3 の鍵共有は引き続きハイブリッドの `X25519MLKEM768` を最優先にし、相手が PQC 非対応の時に選ぶ古典暗号では `X25519` や `P-256` より `P-384` を優先する

従来の「2030〜2035 年頃にゆっくり移行する」前提は崩れ、P-256 を含む 256 ビット楕円曲線からの脱却と PQC への移行が、数か月〜1 年単位の課題になった。

## Web サーバ

「CA チェーン」「TLS の鍵共有」「サーバ自身の証明書の鍵」の 3 つを分けて対応する。

| 対象 | 移行先・設定 | 期限の目安 | 注意 |
| --- | --- | --- | --- |
| 証明書チェーン (CA の鍵) | P-256 を含まない CA チェーン (ECDSA P-384 か RSA-3072 / 4096 の CA) から発行された証明書 | 最優先。2027-03-15 必達 | 自サイトの鍵を P-384 にしても、発行元の中間 CA (例: `GTS WE1`) が P-256 なら Chrome で警告が出る。ACME クライアントの `--preferred-chain` の固定や、CA 側のデフォルトのチェーンを変える予定を確認する |
| TLS の鍵共有 | `X25519MLKEM768` を最優先で有効にし、フォールバックに `secp384r1` (P-384) を含める | 今すぐ | 「今傍受して後で解読する (Harvest Now, Decrypt Later)」攻撃を防ぐ本命は証明書ではなく鍵共有。OpenSSL 3.5+ / BoringSSL / Cloudflare 等ですぐ有効にできる |
| サーバ自身の鍵 (leaf) | 新規発行・次の更新で P-256 をやめて ECDSA P-384 | 次の更新〜2027 年前半 | 2027-03-15 の Chrome の遮断の対象外だが、Google・Mozilla ともサーバの鍵の脱 P-256 を推奨している |
| 耐量子証明書 | Merkle Tree Certificates (MTC) | 2027 年 Q1〜Q2 以降 | X.509 チェーンのまま ML-DSA にすると証明書が数 KB〜十数 KB に膨らむため、Chrome・Mozilla・Cloudflare・主要 CA は MTC を本命として 2027 年初めから展開する |

今の最善は 2 段階: TLS 1.3 で `X25519MLKEM768` (フォールバック `P-384`) を有効にし、証明書を「P-256 でない CA チェーン + サーバの鍵 ECDSA P-384」に更新する。2027 年以降、CDN や ACME で MTC が一般化した段階で MTC に移る。

## メールサーバ (SMTP STARTTLS / Submission / IMAPS / POP3S)

ブラウザのような全画面の警告は無いが、公開 CA が P-256 の中間 CA の発行を止めて切り替える影響は直接受ける。

- **CA チェーンの切り替え (2027-03 までに)**: Webmail (HTTPS) とホスト名・証明書を共用しているなら 2027-03-15 までの対応が必須。専用の証明書でも、ACME (Let's Encrypt、Google Trust Services、ZeroSSL 等) を使うなら、CA 側のデフォルトのチェーンの変更に追随できるよう、古い中間 CA を固定・ハードコードしていないか点検する
- **サーバの鍵の選び方 (互換性重視)**: Gmail、Exchange Online、現行の Postfix / Exim / Dovecot の間なら ECDSA P-384 で問題なく交渉できる。ただし企業の古いメールゲートウェイや組込み機器の SMTP クライアントには「RSA しか想定していない」「ECDSA は P-256 しか検証できない」ものが残っている
  - **複数の証明書を並べて設定できる環境** (Postfix 3.4 以降、Dovecot など): 「RSA-3072 (か RSA-2048)」と「ECDSA P-384」の 2 枚にする (どちらも P-256 でない CA チェーンで取る)。古い相手との互換と暗号の強さを両立できる
  - **1 枚しか設定できない環境**: 配送の遅延や平文へのフォールバックを避けるため、P-384 単体にせず、当面は RSA-3072 (P-256 でない CA チェーン) にする
- メールのプロトコルに耐量子証明書 (ML-DSA 等) を使うのは、パケットが大きくなって中継機器が壊れる危険が高い。Web での実績が固まる 2028 年以降まで待つ

## JOSE / COSE で ES256 (P-256) を使い続けてよいか

「暗号化 (鍵合意) か署名か」と「守る・検証する期間が短いか長いか」で分ける。

1. **暗号化・鍵合意 (ECDH-ES、P-256 単体) は早くやめる**: JWE、ファイルの暗号化、VPN 等で P-256 単体の鍵合意を使っていると、暗号文を記録しておき解読が実用になった時点で復号される (HNDL)。新規の設計と更新では P-256 単体の暗号化を避け、ML-KEM とのハイブリッド (HPKE の X-Wing 等) か、十分な強さの共通鍵暗号 (AES-256-GCM 等) に移す
2. **短命な署名 (ES256) は当面続けてよい**: OAuth 2.0 / OIDC のアクセストークン (JWT)、API リクエストの署名、WebAuthn (Passkey) のログインの署名など、発行から数分〜数時間で検証され、その時点で秘密鍵が割り出されていなければ成り立つ署名は、今すぐ危険にはならない。全面停止は不要で、計画的に移せば間に合う
3. **長命な署名は ES384 以上かハイブリッドへ**: 数年〜10 年単位で有効性が要るルート鍵、OS・ファームウェアのコード署名、長期保存する監査ログ・電子契約の署名は、新規に ES256 を採らない。最低でも `ES384` (ECDSA P-384)、できれば `ML-DSA-65` 等とのハイブリッド署名にする
4. **今から設計しておくこと**: JOSE / COSE 向けに ML-DSA を定めた RFC 9964 (2026-05) は標準化済み。ただし署名の大きさは ES256 の 64 バイトに対し `ML-DSA-65` は 3,309 バイト (Base64URL で約 4.4 KB) で、JWT をそのまま PQC の署名に替えると HTTP ヘッダの上限や Cookie の 4 KB の制限を超えて壊れる。次の 2 つを先に入れておく
   - `kid` と `alg` で鍵とアルゴリズムを切り替えられるようにしておく (crypto agility)。つなぎとして `ES256` → `ES384` の切り替え (署名 96 バイト) を試しておく
   - Cookie に大きな自己完結型の JWT を入れる設計をやめ、BFF (Backend For Frontend) のセッション ID や参照型のトークンに寄せる

## Apple Secure Enclave (SE) の鍵

SE はハードウェアとして古典の楕円曲線では P-256 しか扱えず、「SE で守るなら ES256、P-384 にするなら SE の外のソフトウェアの Keychain」という二択だった。OS 26 世代 (iOS 26 / macOS Tahoe 26 以降) で状況が変わった。

- 古典の楕円曲線で SE の中で生成・保持できるのは引き続き `SecureEnclave.P256` だけ (`P384` / `P521` はソフトウェアの Keychain)
- iOS 26 / macOS 26 以降の `CryptoKit.SecureEnclave` は、NIST 標準の耐量子アルゴリズム `SecureEnclave.MLDSA65` / `MLDSA87` (署名) と `SecureEnclave.MLKEM768` / `MLKEM1024` (鍵カプセル化) を対応ハードウェアで扱える

場面ごとの方針:

1. **WebAuthn / Passkey、旧 OS を含む一般のデバイス認証**: SE の中の ES256 (P-256) をそのまま使い続ける
   - P-384 にするためだけに SE をやめて通常の Keychain (秘密鍵がメモリに展開され得る) に鍵を置くのは逆効果。オンラインのチャレンジ・レスポンス認証では、未公開の数理的な解読より、端末のマルウェアや不正なプロセスによる鍵の抜き取りの方が現実的な脅威
   - サーバ側は、Passkey / FIDO2 のクライアントが `ML-DSA` (COSE のアルゴリズム識別子は RFC 9964) を送るようになった時に備え、1 アカウントに複数のアルゴリズムの公開鍵を追加登録して段階的に移せるデータモデルにしておけば足りる
2. **自前のネイティブアプリ、ゼロトラストの端末証明書、機密データの保護 (OS 26 以降)**: `SecureEnclave.P256` と `SecureEnclave.MLDSA65` を併用するハイブリッド署名と、`SecureEnclave.MLKEM768` (か X-Wing 等のハイブリッド KEM) による耐量子の鍵カプセル化にする
   - 非対応の機種・旧 OS が混ざる環境では対応を実行時に判定し、対応機は「SE の P-256 + ML-DSA-65 のハイブリッド」、非対応機は「SE の P-256」にフォールバックする
   - **ハイブリッドの署名は RFC 10073 (Composite ML-DSA、2026-11) の形で組む**。2 つの署名を同じメッセージに素朴に並べると、片方を剥がして単体の署名として通される (9.2.3 節)、成分を入れ替えて別の有効な署名を作れる (9.2.2 節)、鍵を単体の用途と使い回すと別のプロトコルをまたぐ攻撃を招く (9.3 節)。RFC 10073 は前置き (Prefix と Label) を付けたメッセージに両方で署名し、ML-DSA の ctx に Label を入れてこれらを防ぐ。SE の中の鍵だけで組めるのは `id-MLDSA65-ECDSA-P256-SHA512` (ML-DSA-65 + P-256) まで。ML-DSA-87 の相手は P-384 / P-521 などで、従来の側の鍵が SE の外 (ソフトウェア) になる
   - **ハイブリッドの KEM**: CryptoKit の HPKE と Rust の `hpke` crate の両方に既製の実装があり、互いに通じるのは X-Wing (ML-KEM-768 + X25519、HPKE の KEM ID 0x647a) だけ。X-Wing は ML-KEM-768 に固定で、案は個人の提出 (RFC でも CFRG の採択文書でもない)。ML-KEM-1024 の組は CFRG の MLKEM1024-P384 (案、HPKE の KEM ID 0x0051 は IANA に登録済み) で、Rust の `hpke` 0.15.2 にはあるが CryptoKit の HPKE には無い。SE の ML-KEM の鍵は HPKE に直接渡せないので、SE の鍵で受けるなら、SE の decapsulate とソフトウェアの古典の鍵を並べる combiner を自分で書くことになる
   - SE の ML-KEM / ML-DSA の鍵の作り方・`biometryCurrentSet`・保護クラス・blob の扱いは reference の `crypto-key-management-glossary` の Secure Enclave の節。観測の出典は cache-warden-dev の `docs/findings/2026-12-05-pqc-se-and-hybrid-survey.md` (M1 Max、macOS 26.5.2)

## 対応の手順

- [ ] **今すぐ〜2027-02: 証明書チェーンの棚卸し**。運用中の全 Web ドメインとメールサーバの TLS 証明書チェーンを調べ、ルート〜中間 CA に `ECDSA P-256 (prime256v1 / secp256r1)` が含まれていないか確かめる
- [ ] **2027-03-15 まで: P-256 でない CA チェーンへの切り替え**。該当サイトを P-384 か RSA-3072 / 4096 の CA チェーンから発行される証明書に替え、あわせてサーバの leaf の鍵も `P-384` にする
- [ ] **今すぐ: TLS の鍵共有のハイブリッド化**。Web サーバ・リバースプロキシ・CDN の TLS 1.3 の設定で `X25519MLKEM768` を最優先にし、古典のフォールバックに `secp384r1` (P-384) を有効にする
- [ ] **短期: メールサーバの互換性**。公開 CA のチェーンの変更に備えて ACME の設定を見直し、MTA は「RSA-3072 + ECDSA P-384 の 2 枚」か「RSA-3072 (P-256 でない CA チェーン)」にする
- [ ] **中期: アプリケーションの暗号の棚卸し**。保存データと通信の暗号化で P-256 単体 (ECDH-ES 等) を使う箇所を優先して洗い出し、ML-KEM のハイブリッドか AES-256 に移す。JWT・署名の基盤は `ES384` に対応させ、3 KB を超えるトークンに耐える設計 (Cookie を膨らませない等) を進める

## 一次資料

米政府機関 (ONCD / NSA / CISA):

- CISA / ONCD / NSA 共同声明 (2026-12-02) *Joint Statement on Recent Advances in Cryptographic and Cybersecurity Capabilities*: https://www.cisa.gov/news-events/news/joint-statement-recent-advances-cryptographic-and-cybersecurity-capabilities (ホワイトハウスの PDF 版: https://www.whitehouse.gov/wp-content/uploads/2026/12/Encryption-Statement.pdf)
- NSA プレスリリース (2026-12-02) *NSA Advises Immediate Transition to Post-Quantum Cryptography to Protect National Security Systems*: https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662430/nsa-advises-immediate-transition-to-post-quantum-cryptography-to-protect-nation/
- NSA サイバーセキュリティ勧告 (2026-12) *CSA: Immediate Actions to Push Toward Post-Quantum*: https://media.defense.gov/2026/Dec/01/2004039413/-1/-1/0/CSA_Immediate_Actions_Push_Toward_PQC.PDF

ブラウザ・クラウド・AI 各社:

- Google Security Blog (2026-12-03) *Keeping HTTPS Connections Safe in Chrome* (2027-03-15 からの P-256 CA の信頼停止と MTC の方針): https://blog.google/security/keeping-https-connections-safe-in-chrome/
- Mozilla (2026-12-03) *Accelerating Mozilla's post-quantum cryptography transition* (Firefox の P-384 優先のフォールバック): https://blog.mozilla.org/en/mozilla/post-quantum-transition/
- テック・AI 企業の共同声明 (2026-12-02) *Joint statement on transition to post-quantum cryptography*: https://openai.com/index/joint-statement-post-quantum-cryptography/ ・ https://www.anthropic.com/news/joint-statement-post-quantum-cryptography
- Cloudflare (2026-12-03) *Project Quantum Leap: Cloudflare will be fully post-quantum in 2027*: https://blog.cloudflare.com/project-quantum-leap

技術仕様・ドキュメント・影響の調査:

- Apple CryptoKit `SecureEnclave.MLDSA65`: https://developer.apple.com/documentation/cryptokit/secureenclave/mldsa65
- Apple CryptoKit `SecureEnclave.MLKEM768`: https://developer.apple.com/documentation/cryptokit/secureenclave/mlkem768
- RFC 9964 (2026-05) *ML-DSA for JSON Object Signing and Encryption (JOSE) and CBOR Object Signing and Encryption (COSE)*: https://www.rfc-editor.org/info/rfc9964/
- RFC 10073 (2026-11) *Composite Module-Lattice-Based Digital Signature Algorithm (ML-DSA)*: https://www.rfc-editor.org/rfc/rfc10073.txt
- draft-irtf-cfrg-concrete-hybrid-kems (MLKEM768-P256、X-Wing、MLKEM1024-P384): https://datatracker.ietf.org/doc/draft-irtf-cfrg-concrete-hybrid-kems/ 、IANA の HPKE KEM Identifiers: https://www.iana.org/assignments/hpke/hpke.xhtml
- BleepingComputer (P-256 CA の遮断と `GTS WE1` 等への影響): https://www.bleepingcomputer.com/news/security/google-chrome-to-block-ecdsa-p-256-ca-certs-amid-cryptography-warnings/
- gihyo.jp (共同声明と Chrome・Firefox の動向の日本語の整理): https://gihyo.jp/article/2026/12/post-quantum-cryptography-joint-statement
