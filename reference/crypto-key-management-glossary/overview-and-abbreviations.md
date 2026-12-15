# 用語の地図・適用例・略語一覧

本トピックは、暗号と鍵管理の用語を「鍵の生成」「データの保護」「鍵の配布と信頼」「鍵の保管と実装」の 4 領域に整理したリファレンスである。

## この用語集の読み方

各用語の解説は、以下の 5 項目で統一している。

- **概要**: 一言での定義と用途
- **仕組み**: 動作原理・主要パラメータ・仕様上の制約
- **保証と保護対象**: 何を何から守り、何が言えるようになるか
- **弱点・SPOF**: 破られる・失われると何が起きるか、設計・実装上の落とし穴
- **推奨**: 選択肢がある用語について、新規開発での推奨方式と根拠

同一カテゴリに複数の方式がある場合は、推奨方式を先に配置する。新規開発で選ぶ理由のない方式は見出しに「旧方式:」を付けて末尾にまとめている (既存コードや他製品の仕様を読む際の参照用)。

推奨方式・他製品の採用方式・OS やブラウザの対応状況は外部情勢によって変わる。「選定判断基準日」を添えた記述は、最新状況との乖離が懸念される時点で一次資料を再確認し、選定を変更した際は日付と根拠も併せて更新する。

## 用語の地図

4 領域の全体像と相互関係は次の通り。

```mermaid
flowchart LR
    GEN["1. 鍵の生成 (KDF・CSPRNG・Argon2id・HKDF)"] --> PROT["2. データの保護 (AEAD・nonce・AAD・鍵階層)"]
    DIST["3. 鍵の配布と信頼 (HPKE・署名・PQC・PAKE・FIDO)"] --> PROT
    STORE["4. 鍵の保管と実装 (SE・TPM・HSM・TEE・zeroize)"] -.->|"秘密鍵を保護・安全運用"| GEN
    STORE -.->|"秘密鍵を保護・安全運用"| DIST
```

| 領域 | 扱う問い | カテゴリ | 収録ファイル |
| --- | --- | --- | --- |
| 1. 鍵の生成 | 鍵をどう作るか | 鍵の導出 | [symmetric-and-kdf](symmetric-and-kdf.md) |
| 2. データの保護 | データをどう守るか | 共通鍵暗号と完全性、鍵のラップと鍵階層 | [symmetric-and-kdf](symmetric-and-kdf.md) |
| 3. 鍵の配布と信頼 | 鍵をどう配り、どう信頼するか | 公開鍵暗号と署名、耐量子暗号 (PQC) | [asymmetric-and-pqc](asymmetric-and-pqc.md) |
| 3. 鍵の配布と信頼 | 鍵をどう配り、どう信頼するか | 鍵の表現と信頼、パスワード認証プロトコル、FIDO | [trust-and-auth-protocols](trust-and-auth-protocols.md) |
| 4. 鍵の保管と実装 | 鍵をどう保管し、安全に動かすか | ハードウェアによる保護、実装上のパターン | [hardware-and-implementation](hardware-and-implementation.md) |

耐量子暗号 (PQC) のセクションは、公開鍵暗号と署名の部品を量子計算機に破られない方式へ置き換えるための用語をまとめたもので、[asymmetric-and-pqc](asymmetric-and-pqc.md) 内の HPKE および電子署名の項から参照する。

## 適用例: cache-warden での組み合わせ

`cache-warden` (以下 `cw`) は、本トピックの用語を組み合わせて設計したローカル秘匿情報 vault の具体例である。全スロットに共通するデバイス要素 D (ホスト拘束) と、vault ラップに混ぜるパスフレーズ要素 P (有効期限付き) を設計上の意図的な SPOF としている。

| `cw` の部品 | 採用技術 | 役割 |
| --- | --- | --- |
| デバイス要素 D | Secure Enclave、ECDH、ML-KEM、HKDF | 認証なしの SE の P-256 鍵による ECDH と、SE の ML-KEM-1024 鍵で固定暗号文を `decapsulate` した値を HKDF へ入力し、ホスト上でしか計算できない値を作る |
| パスフレーズ要素 P | Argon2id、AEAD、AAD | Argon2id の出力を D で暗号化して保存し、発行時刻と寿命を AAD で保護する |
| Touch ID スロットの F | Secure Enclave、SecAccessControl、ECDH、ML-KEM | `biometry` 付きの SE の P-256 鍵と ML-KEM-1024 鍵を用い、D と同じ構成で導出する |
| passkey スロットの F | WebAuthn、PRF 拡張、`rpId` | 複数の `rpId` に登録した passkey の PRF 出力 |
| リカバリキースロットの F | CSPRNG | 印刷して物理保管するランダム値 |
| 各スロットの KEK | HKDF、keyslot | `HKDF(D ‖ F)` (`info` にスロット種別を指定)。全スロット共通の解錠鍵 S をラップする |
| vault ラップ | HKDF、AEAD、AAD、keyslot | `HKDF(D ‖ S ‖ P)` で vault 秘密鍵をラップする。パスフレーズ変更時にラップし直す対象はここだけ |
| vault 鍵 | ハイブリッド KEM (`MLKEM1024-P384`)、HPKE | 公開鍵で書き込み、秘密鍵で読み出す。KEM は ML-KEM-1024 + P-384 (CFRG 案、HPKE KEM ID `0x0051`)。復号するのは `cw` のみで他実装との相互運用が不要なため、実装の広い X-Wing (ML-KEM-768) より強い組を採用 (`cw` の裁定、2026-12-05) |
| 各アイテム | HPKE、AEAD、AAD、電子署名 | item ID とバージョンを AAD に入れて別アイテムへの移し替えを防ぎ、丸ごとの差し替えは作成者の署名で防ぐ |
| PasskeyRegistry | 電子署名、TOFU / ピン留め | SE の署名鍵 `K_sig` で完全性を守り、ロール情報も記録する |
| メモリ上の秘密値 | SecretBytes / zeroize | TTL ごとに破棄してゼロクリアする |
| OAuth の refresh | single-flight、リフレッシュトークン ローテーション、原子的書き込み | 新しいトークンを永続化してから呼び出し元へ返す |
| リモート認可ページ | SRI、`rpId` | 別オリジンから読み込むスクリプトの改ざんを検知する (ページ配信オリジン自体の乗っ取りは検知不可) |

各鍵部品の関係は次の通り。実線は値の導出と使用、点線は AEAD によるラップ (暗号化保存) を示す。スロットはいずれか 1 つが開けば S が得られ、vault ラップは S・D・P がすべて揃ったときだけ開く。

![D、各スロットの F と KEK、解錠鍵 S、P、vault ラップ、vault 鍵、アイテム、K_sig の鍵階層](assets/cw-key-hierarchy.svg)

### アイテムの真正性と巻き戻し対策

- **作成者の署名**: HPKE の基本モードは送信者を認証せず、vault 公開鍵はファイルに平文保存される。ファイルへ書き込める主体なら任意のデータを暗号化してアイテムを丸ごと差し替えられるため、`cw` はアイテムに作成者の署名を付与して防ぐ。署名鍵 `K_sig` には SE から取り出せない ML-DSA-87 と ES256 の 2 鍵によるハイブリッド署名を用いる (詳細は [asymmetric-and-pqc](asymmetric-and-pqc.md) の電子署名およびハイブリッド署名)。署名対象バイト列の先頭には用途・形式バージョン・ファイル種別・vault ID・item ID を長さ付きで前置する (prefix)。正しく署名された別ファイルを別パスへ移す差し替えを防ぐための措置であり、`K_sig` はファイル署名専用としリモート解錠要求の署名には別鍵を使う (`cw` の裁定、2026-12-11)。
- **最新状態の記録 (巻き戻しの検出)**: 電子署名単体では、過去に正しく署名された古いファイルへの巻き戻し (ロールバック) を防げない。単調増加するバージョンや epoch をマルウェアが改変できない格納先 (`cw` の access group を付けた data protection keychain 項目) に記録し、ファイルのバージョンと照合する。なお、この格納先が外部から消去・巻き戻しできない点は実機で未検証である。

### 信頼の根を変更する操作

passkey の登録やリカバリなど信頼の根を変更する操作はホスト上のローカル Touch ID のみに限定し、リモート認可からは許可しない。登録の起点をホストに閉じる設計方針は reference の `auth-patterns/passkey-registration-local-first` と共通である。

## 略語一覧

本文に登場する暗号・認証分野の略語を網羅する (CPU、OS、JSON などの一般的な IT 略語は除く)。略語ではない固有名でも、略語に見えるものや由来が分かりにくいもの (ChaCha20 など) は含めている。並びは辞書順 (大文字・小文字を区別せず、数字始まりが先)。本文へ略語を追加したら、同じ編集でこの表の辞書順の位置にも追加する。

| 略語 | 正式名称 | 意味 |
| --- | --- | --- |
| 2SKD | Two-Secret Key Derivation | 2 つの秘密からの鍵導出 (1Password) |
| AAD | Additional Authenticated Data | 追加認証データ |
| ACL | Access Control List | アクセス制御リスト |
| AEAD | Authenticated Encryption with Associated Data | 認証付き暗号 |
| AES | Advanced Encryption Standard | 標準のブロック暗号 |
| AKP | Algorithm Key Pair | JOSE / COSE の鍵型。ML-DSA の鍵を表す (RFC 9964) |
| ASIC | Application-Specific Integrated Circuit | 特定用途向けの専用集積回路 |
| AUK | Account Unlock Key | 1Password のアカウント解錠鍵 |
| BCP | Best Current Practice | IETF の「現時点の最善の慣行」文書 |
| CBC | Cipher Block Chaining | 暗号ブロック連鎖モード |
| CBOR | Concise Binary Object Representation | JSON に相当するバイナリデータ形式 |
| CFRG | Crypto Forum Research Group | IETF と並ぶ研究組織内の暗号研究グループ。暗号方式を文書化する |
| ChaCha20 / XChaCha20 | 固有名。ChaCha はダンスの「チャチャ」(前作 Salsa20 に続く命名)、20 はラウンド数、X は eXtended (拡張 nonce 版) | Salsa20 を改良したストリーム暗号 (D. J. Bernstein) |
| CNSA | Commercial National Security Algorithm Suite | NSA が国家安全保障システム向けに定めた暗号方式一覧 |
| COSE | CBOR Object Signing and Encryption | CBOR 版の JOSE |
| CRYSTALS | 固有名。NIST 公募に提出された格子暗号方式群の名称 | Kyber (ML-KEM の元) と Dilithium (ML-DSA の元) を含む |
| CSPRNG | Cryptographically Secure Pseudo-Random Number Generator | 暗号論的擬似乱数生成器 |
| CTAP | Client to Authenticator Protocol | ブラウザと FIDO 認証器の間の通信プロトコル |
| CTR | Counter mode | カウンタモード (counter の縮約) |
| ctx | context | ML-DSA の署名・検証に渡す文脈値 |
| DEK / KEK | Data Encryption Key / Key Encryption Key | データ暗号鍵 / 鍵暗号鍵 |
| DHKEM | Diffie-Hellman based KEM | DH 鍵共有で構成する KEM (HPKE の部品) |
| E2E | End-to-End | 端末間で暗号化し、中継サーバには復号できない構成 |
| ECDH | Elliptic Curve Diffie-Hellman | 楕円曲線を用いた鍵共有 |
| ECDSA | Elliptic Curve Digital Signature Algorithm | 楕円曲線デジタル署名アルゴリズム |
| ECIES | Elliptic Curve Integrated Encryption Scheme | 楕円曲線の公開鍵暗号方式 (HPKE の前身) |
| EdDSA | Edwards-curve Digital Signature Algorithm | Edwards 曲線上の署名方式。Ed25519 はその一種 |
| ES256 | ECDSA using P-256 and SHA-256 (JOSE) / ECDSA w/ SHA-256 (COSE) | JOSE では P-256 まで固定。COSE の `-7` は曲線を固定せず、WebAuthn が P-256 に限定する |
| FIDO | Fast IDentity Online | パスワードに代わる認証の業界標準 |
| FIPS | Federal Information Processing Standards | 米国連邦情報処理標準 |
| GCM | Galois/Counter Mode | AES の AEAD 利用モード |
| GHASH | GCM の Hash (G は Galois) | AES-GCM 内で改ざん検知を担うユニバーサルハッシュ |
| HKDF | HMAC-based Key Derivation Function | HMAC を用いた鍵導出関数 |
| HMAC | Hash-based Message Authentication Code | ハッシュ関数と共通鍵によるメッセージ認証コード |
| HNDL | Harvest Now, Decrypt Later | 今収集した暗号文を将来の技術で解読する攻撃 |
| HPKE | Hybrid Public Key Encryption | 標準化された公開鍵暗号の組み立て枠組み (RFC 9180) |
| HSM | Hardware Security Module | サーバ向けの耐タンパー鍵管理装置 |
| IANA | Internet Assigned Numbers Authority | プロトコルの識別番号や名前の登録を管理する組織 |
| IETF | Internet Engineering Task Force | RFC を策定するインターネット標準化団体 |
| IV | Initialization Vector | 初期化ベクトル |
| JOSE | JSON Object Signing and Encryption | JWK・JWS など JSON 版暗号形式の総称 |
| JWK / JWKS | JSON Web Key / JWK Set | JSON 形式の鍵表現 / その集合 |
| JWS | JSON Web Signature | JSON 形式の署名表現 |
| JWT | JSON Web Token | JWS 等で署名した JSON 形式のトークン |
| KDF | Key Derivation Function | 鍵導出関数 |
| KEM | Key Encapsulation Mechanism | 鍵カプセル化方式 |
| KMS | Key Management Service | クラウドの鍵管理サービス |
| LUKS | Linux Unified Key Setup | Linux の標準ディスク暗号化形式 |
| MAC | Message Authentication Code | メッセージ認証コード |
| ML-DSA | Module-Lattice-Based Digital Signature Algorithm | モジュール格子に基づく耐量子電子署名 (FIPS 204) |
| ML-KEM | Module-Lattice-Based Key-Encapsulation Mechanism | モジュール格子に基づく耐量子鍵カプセル化 (FIPS 203) |
| NIST | National Institute of Standards and Technology | 米国国立標準技術研究所。FIPS を策定する |
| nonce | number used once | 一度だけ使う非秘密の値 |
| NSA | National Security Agency | 米国家安全保障局 |
| OAEP | Optimal Asymmetric Encryption Padding | RSA 暗号化用の安全なパディング方式 |
| OPAQUE | 英単語の opaque (不透明) をそのまま用いた方式名 (展開形なし) | 非対称 PAKE の標準方式 (RFC 9807) |
| OPRF | Oblivious Pseudo-Random Function | 紛失通信型の擬似乱数関数 |
| OWASP | Open Worldwide Application Security Project | Web セキュリティの国際非営利団体 |
| PAKE | Password-Authenticated Key Exchange | パスワード認証付き鍵交換 |
| PBKDF2 | Password-Based Key Derivation Function 2 | パスワードからの鍵導出関数 (第 2 版) |
| PCR | Platform Configuration Register | TPM が起動状態の測定値を保持するレジスタ |
| PIN | Personal Identification Number | 暗証番号 |
| PKCS | Public-Key Cryptography Standards | RSA 社が策定した公開鍵暗号標準群 |
| PKI | Public Key Infrastructure | 証明書チェーンで公開鍵を信頼する基盤 |
| Poly1305 | 造語。Poly (Polynomial、多項式) + 1305 (法に使う素数 $2^{130}-5$) | ChaCha20-Poly1305 で改ざん検知を担う使い捨て MAC |
| PQC | Post-Quantum Cryptography | 耐量子暗号 |
| PRF | Pseudo-Random Function | 擬似乱数関数 |
| RFC | Request for Comments | IETF の技術標準・情報文書 |
| RP | Relying Party | passkey による認証を受け付けるサービス側 |
| RS256 | RSASSA-PKCS1-v1_5 using SHA-256 | JOSE および COSE (`-257`) の RSA 署名アルゴリズム名 |
| RSA | Rivest-Shamir-Adleman | 考案者 3 人の頭文字。素因数分解に基づく公開鍵暗号 |
| SE | Secure Enclave | Apple の SoC 内蔵セキュリティ用プロセッサ |
| SEV | Secure Encrypted Virtualization | AMD の TEE (VM メモリ暗号化) |
| SGX | Software Guard Extensions | Intel の TEE |
| SHA | Secure Hash Algorithm | 標準の暗号学的ハッシュ関数 (SHA-256 等) |
| SIV | Synthetic Initialization Vector | 平文と AAD から生成する IV。nonce 誤用に強い |
| SPOF | Single Point of Failure | 単一障害点 |
| SRI | Subresource Integrity | 外部読み込みリソースの完全性検証 |
| SRP | Secure Remote Password | 古典的な非対称 PAKE の一種 |
| SSO | Single Sign-On | 1 回の認証で複数サービスへログインする仕組み |
| TEE | Trusted Execution Environment | CPU 内に隔離された実行環境 |
| TLS | Transport Layer Security | 通信暗号化プロトコル (HTTPS の下層) |
| TOFU | Trust On First Use | 初回に受け取った鍵を信頼して記録する方式 |
| TPM | Trusted Platform Module | PC 向けのセキュリティチップ |
| W3C | World Wide Web Consortium | Web 技術の標準化団体 |
| WebAuthn | Web Authentication | ブラウザから FIDO 認証器を扱う W3C 標準 API |
| XAES-GCM | 固有名。X は extended-nonce (拡張 nonce 版) | nonce を拡張した AES-256-GCM。Bitwarden が採用 |
| XOR | eXclusive OR | 排他的論理和 |
