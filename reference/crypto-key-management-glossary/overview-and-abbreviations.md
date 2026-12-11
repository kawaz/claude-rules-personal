# 用語の地図・略語一覧・cache-warden での使いどころ

本トピックは、暗号と鍵管理の用語を「鍵をどう作るか」「データをどう守るか」「鍵をどう配り、どう信頼するか」「鍵をどこに置くか」の 4 つの問いに沿って整理した用語集である。各用語の解説は次の 7 項目で揃えている。

- **何か**: 一言での定義
- **目的**: 何のために使うか
- **仕組み**: どう動くかの要点
- **保証**: これを使うと何が言えるようになるか
- **守るもの**: 何を何から守るか
- **SPOF・弱点**: これが破られる、または失われると何が起きるか
- **推奨**: 選択肢がある用語について、新規開発で何を選ぶかとその根拠

同じカテゴリに複数の方式がある場合は、推奨する方式を先に置く。新規開発で選ぶ理由のない旧方式は見出しに「従 (旧方式)」を付けて後ろにまとめる (既存ツールのコードや仕様を読むときに出会うため残しており、cw では検討不要)。

推奨方式、他製品の採用方式、OS やブラウザの対応状況は外部情勢で変わる。「選定判断基準日」を添えた記述は、日付が古くなっていれば一次資料で確かめ直し、選定を変えたときは日付と根拠も併せて更新する。

## 用語の地図

| 問い | カテゴリ | 収録ファイル |
| --- | --- | --- |
| 鍵をどう作るか | 鍵の導出 | [symmetric-and-kdf](symmetric-and-kdf.md) |
| データをどう守るか | 共通鍵暗号と完全性、鍵の包み方 | [symmetric-and-kdf](symmetric-and-kdf.md) |
| 鍵をどう配り、どう信頼するか | 公開鍵暗号と署名、耐量子暗号 (PQC) | [asymmetric-and-pqc](asymmetric-and-pqc.md) |
| 鍵をどう配り、どう信頼するか | 鍵の表現と信頼、パスワード認証プロトコル、FIDO | [trust-and-auth-protocols](trust-and-auth-protocols.md) |
| 鍵をどこに置くか | ハードウェアによる保護、実装上の概念 | [hardware-and-implementation](hardware-and-implementation.md) |

耐量子暗号 (PQC) の節は、公開鍵暗号と署名の部品を量子計算機に破られない方式へ置き換えるときの用語をまとめたもので、[asymmetric-and-pqc](asymmetric-and-pqc.md) 内の HPKE と電子署名の項から参照する。

## 略語一覧

本文に出る暗号・認証分野の略語をすべて載せる (CPU、OS、JSON のような一般的な IT 略語は除く)。略語ではない名称でも、略語に見えるものや由来が分かりにくいもの (ChaCha20 など) は含める。並びは辞書順 (大文字・小文字を区別せず、数字始まりが先)。本文に略語を追加したら、同じ編集でこの表の辞書順の位置にも追加する。

| 略語 | 正式名称 | 意味 |
| --- | --- | --- |
| 2SKD | Two-Secret Key Derivation | 2 つの秘密からの鍵導出 (1Password) |
| AAD | Additional Authenticated Data | 追加認証データ |
| ACL | Access Control List | アクセス制御リスト |
| AEAD | Authenticated Encryption with Associated Data | 認証付き暗号 |
| AES | Advanced Encryption Standard | 標準のブロック暗号 |
| AKP | Algorithm Key Pair | JOSE と COSE の鍵の型。ML-DSA の鍵を表す (RFC 9964) |
| ASIC | Application-Specific Integrated Circuit | 特定の計算専用のチップ |
| AUK | Account Unlock Key | 1Password のアカウント解錠鍵 |
| BCP | Best Current Practice | IETF の「現時点の最善の慣行」文書 |
| CBC | Cipher Block Chaining | 暗号ブロック連鎖モード |
| CBOR | Concise Binary Object Representation | JSON に似たバイナリ形式 |
| CFRG | Crypto Forum Research Group | IETF と並ぶ研究組織内の暗号研究グループ。暗号方式の案を文書化する |
| ChaCha20 / XChaCha20 | 固有名。ChaCha はダンスの「チャチャ」(前作 Salsa20 の「サルサ」に続く命名)、20 はラウンド数、X は eXtended (nonce を伸ばした版) | Salsa20 を改良したストリーム暗号 (D. J. Bernstein) |
| CNSA | Commercial National Security Algorithm Suite | NSA が国家安全保障システム向けに定めた暗号方式の一覧 |
| COSE | CBOR Object Signing and Encryption | CBOR 版の JOSE |
| CRYSTALS | 固有名。NIST の公募に提出された格子暗号の方式群の名前 | Kyber (ML-KEM の元) と Dilithium (ML-DSA の元) を含む |
| CSPRNG | Cryptographically Secure Pseudo-Random Number Generator | 暗号論的擬似乱数生成器 |
| CTAP | Client to Authenticator Protocol | ブラウザと FIDO 認証器の間のプロトコル |
| CTR | Counter mode | カウンタモード (頭字語ではなく counter の縮約) |
| ctx | context | ML-DSA の署名と検証に渡す文脈の値 |
| DEK / KEK | Data Encryption Key / Key Encryption Key | データ暗号鍵 / 鍵暗号鍵 |
| DHKEM | Diffie-Hellman based KEM | DH 鍵共有で作る KEM (HPKE の部品) |
| E2E | End-to-End | 端末間で暗号化し、途中のサーバには読めない |
| ECDH | Elliptic Curve Diffie-Hellman | 楕円曲線を使った鍵共有 |
| ECDSA | Elliptic Curve Digital Signature Algorithm | 楕円曲線署名 |
| ECIES | Elliptic Curve Integrated Encryption Scheme | 楕円曲線の公開鍵暗号方式 |
| EdDSA | Edwards-curve Digital Signature Algorithm | Edwards 曲線の署名。Ed25519 はその一種 |
| ES256 | ECDSA using P-256 and SHA-256 (JOSE) / ECDSA w/ SHA-256 (COSE) | JOSE では P-256 まで固定したアルゴリズム名。COSE の ES256 (-7) は曲線を固定せず、WebAuthn が P-256 に限定する |
| FIDO | Fast IDentity Online | パスワードに代わる認証の業界標準 |
| FIPS | Federal Information Processing Standards | 米国政府の情報処理標準 |
| GCM | Galois/Counter Mode | AES の AEAD モード |
| GHASH | GCM の Hash (G は Galois) | GCM 内で改ざん検知を担うハッシュ |
| HKDF | HMAC-based Key Derivation Function | HMAC を使った鍵導出 |
| HMAC | Hash-based Message Authentication Code | ハッシュを使ったメッセージ認証コード |
| HNDL | Harvest Now, Decrypt Later | 今集めた暗号文を後で解読する攻撃 |
| HPKE | Hybrid Public Key Encryption | 標準化された公開鍵暗号の組み立て方 |
| HSM | Hardware Security Module | サーバ用の鍵管理装置 |
| IANA | Internet Assigned Numbers Authority | プロトコルの番号や名前の登録を管理する組織 |
| IETF | Internet Engineering Task Force | RFC を策定するインターネットの標準化団体 |
| IV | Initialization Vector | 初期化ベクトル |
| JOSE | JSON Object Signing and Encryption | JWK、JWS など JSON 版の暗号形式の総称 |
| JWK / JWKS | JSON Web Key / JWK Set | JSON 形式の鍵 / その集合 |
| JWS | JSON Web Signature | JSON 版の署名形式 |
| JWT | JSON Web Token | JWS などで署名した JSON トークン |
| KDF | Key Derivation Function | 鍵導出関数 |
| KEM | Key Encapsulation Mechanism | 鍵カプセル化方式 |
| KMS | Key Management Service | クラウドの鍵管理サービス |
| LUKS | Linux Unified Key Setup | Linux のディスク暗号化形式 |
| MAC | Message Authentication Code | メッセージ認証コード |
| ML-DSA | Module-Lattice-Based Digital Signature Algorithm | 格子に基づく耐量子の署名 (FIPS 204) |
| ML-KEM | Module-Lattice-Based Key-Encapsulation Mechanism | 格子に基づく耐量子の鍵カプセル化 (FIPS 203) |
| NIST | National Institute of Standards and Technology | 米国の標準化機関。FIPS を定める |
| nonce | number used once | 一度だけ使う値 |
| NSA | National Security Agency | 米国家安全保障局 |
| OAEP | Optimal Asymmetric Encryption Padding | RSA 暗号化用のパディング |
| OPAQUE | 英単語の opaque (不透明、中が見えない) をそのまま使った方式名 (展開形なし) | 非対称 PAKE の方式名 |
| OPRF | Oblivious Pseudo-Random Function | 紛失通信型の擬似乱数関数 |
| OWASP | Open Worldwide Application Security Project | Web セキュリティの非営利団体 |
| PAKE | Password-Authenticated Key Exchange | パスワード認証付き鍵交換 |
| PBKDF2 | Password-Based Key Derivation Function 2 | パスワードからの鍵導出 (第 2 版) |
| PCR | Platform Configuration Register | TPM が起動状態の測定値を入れるレジスタ |
| PIN | Personal Identification Number | 暗証番号 |
| PKCS | Public-Key Cryptography Standards | RSA 社が定めた公開鍵暗号の標準群 |
| PKI | Public Key Infrastructure | 証明書で公開鍵を信頼する仕組み |
| Poly1305 | 造語。Poly (Polynomial、多項式) + 1305 (計算に使う素数 2¹³⁰−5) | ChaCha20-Poly1305 で改ざん検知を担う使い捨ての MAC |
| PQC | Post-Quantum Cryptography | 耐量子暗号 |
| PRF | Pseudo-Random Function | 擬似乱数関数 |
| RFC | Request for Comments | IETF の標準文書 |
| RP | Relying Party | passkey で認証を受ける側のサービス |
| RS256 | RSASSA-PKCS1-v1_5 using SHA-256 | JOSE と COSE (-257) での RSA 署名のアルゴリズム名 |
| RSA | Rivest-Shamir-Adleman | 考案者 3 人の頭文字。素因数分解に基づく公開鍵暗号 |
| SE | Secure Enclave | Apple のセキュリティ用プロセッサ |
| SEV | Secure Encrypted Virtualization | AMD の TEE (VM のメモリ暗号化) |
| SGX | Software Guard Extensions | Intel の TEE |
| SHA | Secure Hash Algorithm | 標準のハッシュ関数 (SHA-256 など) |
| SIV | Synthetic Initialization Vector | 平文から作る IV。nonce の誤用に強い |
| SPOF | Single Point of Failure | 単一障害点 |
| SRI | Subresource Integrity | 読み込むファイルの完全性検証 |
| SRP | Secure Remote Password | PAKE の一種 |
| SSO | Single Sign-On | 1 回のログインで複数サービスに入れる仕組み |
| TEE | Trusted Execution Environment | 隔離された実行環境 |
| TLS | Transport Layer Security | 通信の暗号化 (HTTPS の下層) |
| TOFU | Trust On First Use | 初回に見た鍵を信頼する方式 |
| TPM | Trusted Platform Module | PC 用のセキュリティチップ |
| W3C | World Wide Web Consortium | Web の標準化団体 |
| WebAuthn | Web Authentication | ブラウザから FIDO 認証器を使う W3C 標準 API |
| XAES-GCM | 固有名。X は extended-nonce (nonce を伸ばした版) | nonce を伸ばした AES-256-GCM。Bitwarden が採用 |
| XOR | eXclusive OR | 排他的論理和 |

## cache-warden での使いどころ

cw (cache-warden) の設計は、本トピックの用語のほぼすべてを組み合わせている。全スロットに共通する D (ホスト) と、vault ラップに混ぜる P (時間) が、設計上意図した SPOF である。

| cw の部品 | 使う用語 | 役割 |
| --- | --- | --- |
| デバイス要素 D | Secure Enclave、ECDH、ML-KEM、HKDF | 認証なしの SE の P-256 鍵による ECDH と、SE の ML-KEM-1024 鍵で固定暗号文を decapsulate した値を HKDF に入れ、ホストにしか計算できない値を作る |
| パスフレーズ要素 P | Argon2id、AEAD、AAD | Argon2id の結果を D で暗号化して保存し、発行時刻と寿命を AAD で保護する |
| Touch ID スロットの F | Secure Enclave、アクセス制御、ECDH、ML-KEM | biometry 付きの SE の P-256 鍵と ML-KEM-1024 鍵で、D と同じ形で作る |
| passkey スロットの F | WebAuthn、PRF 拡張、rpId | 複数の rpId に登録した passkey の PRF 出力 |
| リカバリキースロットの F | CSPRNG | 印刷して保管するランダム値 |
| 各スロットの KEK | HKDF、keyslot | `HKDF(D ‖ F)`。`info` にスロット種別を入れる。全スロット共通の解錠鍵 S を包む |
| vault ラップ | HKDF、AEAD、AAD、keyslot | `HKDF(D ‖ S ‖ P)` で vault 秘密鍵を包む。パスフレーズ変更時に包み直すのはここだけ |
| vault 鍵 | ハイブリッドの KEM (MLKEM1024-P384)、HPKE | 公開鍵で書き込み、秘密鍵で読み出す。KEM は ML-KEM-1024 と P-384 の組 (CFRG 案、HPKE KEM ID `0x0051`)。開くのは cw だけで他実装との相互運用が不要なため、既製実装が広い X-Wing (ML-KEM-768) より強い組を採る (cw の裁定、2026-12-05) |
| 各アイテム | HPKE、AEAD、AAD、電子署名 | item ID と版を AAD に入れて既存暗号文の別アイテムへの移し替えを防ぎ、丸ごとの差し替えは書き手の署名で防ぐ |
| PasskeyRegistry | 電子署名、TOFU / ピン留め | SE の署名鍵 `K_sig` で完全性を守り、ロールも記録する |
| メモリ上の値 | SecretBytes / zeroize | TTL ごとに破棄する |
| OAuth の refresh | single-flight、refresh token ローテーション、原子的書き込み | 新しいトークンを永続化してから返す |
| リモート認可ページ | SRI、rpId | 別オリジンから読み込むスクリプトの改ざんを検知する (ページ配信オリジン自体の乗っ取りは検知できない) |

表の鍵部品のつながりを図にすると次の通り。実線は値の導出と使用、点線は AEAD で包む (暗号化して保存する) 関係を示す。スロットはどれか 1 つが開けば S が得られ、vault ラップは S・D・P が揃ったときだけ開く。

![D、各スロットの F と KEK、解錠鍵 S、P、vault ラップ、vault 鍵、アイテム、K_sig のつながり](assets/cw-key-hierarchy.svg)

### アイテムの真正性と巻き戻し

- **書き手の署名**: HPKE の基本モードは書き手を認証せず、vault 公開鍵はファイルに平文で置かれる。ファイルを書ける相手なら任意の値を暗号化してアイテムを丸ごと差し替えられるため、cw はアイテムに書き手の署名を付けて防ぐ。署名鍵は SE の署名鍵 `K_sig` で、SE から取り出せない ML-DSA-87 と ES256 の 2 鍵によるハイブリッド署名を使う (詳細は [asymmetric-and-pqc](asymmetric-and-pqc.md) の電子署名とハイブリッドの署名)。署名するバイト列の先頭には、用途・形式の版・ファイルの種類・vault ID・item ID を長さ付きで置く (prefix)。正しく署名された別のファイルを別のパスに置く差し替えを防ぐためで、`K_sig` はファイルの署名だけに使い、リモート解錠の要求の署名には別の鍵を使う (cw の裁定、2026-12-11)。
- **最新状態の記録 (巻き戻しの検出)**: 署名は、正しく署名された古いファイルへの巻き戻しを防げない。単調増加する版や epoch を、マルウェアが書き換えられない場所 (cw の access group を付けたキーチェーン項目) に置き、ファイルの版と照合する。この置き場が外部から消去・巻き戻しできない点は実機で未確認である。

### 信頼の根を変える操作

passkey の登録やリカバリなど信頼の根を変える操作は、ホスト上のローカル Touch ID に限り、リモート認可では行わない。登録の起点をホストに閉じる設計方針は、reference の `auth-patterns/passkey-registration-local-first` と共通である。
