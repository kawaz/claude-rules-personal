# 凡例・用語の体系・適用例・略語一覧

本トピック ([_index](_index.md)) の読み方、暗号・鍵管理キーワードのレイヤー構造と立ち位置 (現役 / 条件付き / 旧方式)、`cache-warden` での適用例、および辞書順の略語一覧をまとめる。

## この用語集の読み方

各用語の解説は、以下の 5 項目で統一している。

- **概要**: 一言での定義と用途
- **仕組み**: 動作原理・主要パラメータ・仕様上の制約
- **保証と保護対象**: 何を何から守り、何が言えるようになるか
- **弱点・SPOF**: 破られる・失われると何が起きるか、設計・実装上の落とし穴
- **推奨**: 選択肢がある用語について、新規開発での推奨方式と根拠

同一カテゴリに複数の方式がある場合は、推奨方式を先に配置する。新規開発で選ぶ理由のない方式は見出しに「旧方式:」を付けて末尾にまとめている (既存コードや他製品の仕様を読む際の参照用)。

推奨方式・他製品の採用方式・OS やブラウザの対応状況は外部情勢によって変わる。「選定判断基準日」を添えた記述は、最新状況との乖離が懸念される時点で一次資料を再確認し、選定を変更した際は日付と根拠も併せて更新する。

## 用語の体系と立ち位置

暗号・鍵管理の用語は抽象度が混在しやすい。全体は大きく **「アルゴリズム・部品」「合成方式・枠組み」「プロトコル・鍵階層」「形式・パラメータ」「ハードウェア・実装基盤」「脅威・標準」** の 6 層に分かれ、下層の部品を組み合わせて上層の仕組みを作る関係にある。

```mermaid
flowchart TB
    L1["1. アルゴリズム・部品 (CSPRNG・SHA・HMAC・AES・ChaCha20・Poly1305・GHASH・ECDH・ECDSA・Ed25519・ML-KEM・ML-DSA・OPRF)"]
    L2["2. 合成方式・モード (KDF: Argon2id/HKDF・AEAD: AES-GCM/XChaCha20・KEM / ハイブリッド KEM・ハイブリッド署名)"]
    L3["3. プロトコル・鍵階層 (HPKE・エンベロープ暗号 / keyslot・PAKE: OPAQUE/SRP・FIDO / WebAuthn / passkey・TOFU / Key Transparency / SRI)"]
    L4["4. 表現形式・パラメータ (JOSE: JWK/JWS/JWT・COSE / CBOR・AKP・ES256・AAD・nonce / IV・ctx)"]
    L5["横断基盤: 鍵の保管と実装保護 (SE・TPM・HSM・TEE・キーチェーン・SecAccessControl・zeroize・single-flight・原子的書き込み)"]
    L6["背景: 脅威モデルと標準 (HNDL・格下げ攻撃・SPOF・CNSA 2.0・FIPS・NIST / IETF / CFRG / W3C / OWASP)"]

    L1 -->|"安全に組み立てる"| L2
    L2 -->|"用途別に束ねる"| L3
    L3 -->|"表現・検証へ載せる"| L4
    L5 -.->|"秘密鍵を隔離・安全運用"| L2
    L5 -.->|"秘密鍵を隔離・安全運用"| L3
    L6 -.->|"強度・移行基準を規定"| L2
    L6 -.->|"脅威対策を要求"| L3
```

以下では、主要な 4 カテゴリごとに **方式間の関係・強弱・世代交代 (緑太枠 = 現役の推奨、青枠 = 条件付き / ハイブリッド併用、灰破線 = 旧方式・新規非推奨、紫枠 = 構成要素 / 枠組み)** を整理する。

### 1. 鍵導出・共通鍵暗号・鍵階層 ([symmetric-and-kdf](symmetric-and-kdf.md))

```mermaid
flowchart LR
    classDef rec fill:#e6fffa,stroke:#2c7a7b,color:#1a202c,stroke-width:2px
    classDef cond fill:#ebf8ff,stroke:#3182ce,color:#1a202c,stroke-width:1.5px
    classDef legacy fill:#edf2f7,stroke:#a0aec0,color:#4a5568,stroke-dasharray: 5 5
    classDef part fill:#faf5ff,stroke:#805ad5,color:#1a202c,stroke-width:1px

    subgraph KDF["鍵導出 (KDF)"]
        direction TB
        PBK["PBKDF2 / bcrypt (旧方式)"]:::legacy -->|"メモリ耐性強化で置換"| ARG["Argon2id (パスワード用・推奨)"]:::rec
        CSPRNG["CSPRNG / 高エントロピー秘密"]:::part --> HKDF["HKDF-SHA256 (鍵素材用・推奨)"]:::rec
    end

    subgraph SYM["共通鍵暗号 (機密性 + 完全性)"]
        direction TB
        CBC["AES-CBC + HMAC (旧方式)"]:::legacy -->|"一体型 AEAD へ移行"| AEAD["AEAD (枠組み)"]:::part
        AEAD --> GCM["AES-256-GCM (互換・FIPS 推奨)"]:::rec
        AEAD --> XCH["XChaCha20-Poly1305 (自前 nonce 推奨)"]:::rec
        AEAD --> CH["ChaCha20-Poly1305 / AES-GCM-SIV (条件付き)"]:::cond
    end

    subgraph HIER["鍵階層"]
        direction TB
        DEK["DEK / KEK (役割)"]:::part --> ENV["エンベロープ暗号"]:::rec
        ENV --> SLOT["keyslot (複数解錠手段 / 2 段階ラップ)"]:::rec
    end

    KDF --> HIER
    SYM --> HIER
```

| 区分 | 現役・推奨 (第一候補) | 条件付き・特定用途 | 旧方式 (新規非推奨) | 部品・パラメータ・概念 |
| --- | --- | --- | --- | --- |
| 鍵の導出 | Argon2id (パスワード)、HKDF-SHA256 (高エントロピー)、OS の CSPRNG | PBKDF2 (FIPS 必須時のみ) | PBKDF2、bcrypt | KDF、salt、HMAC |
| 共通鍵暗号 | AES-256-GCM、XChaCha20-Poly1305 | ChaCha20-Poly1305 (プロトコル指定時)、AES-256-GCM-SIV (nonce 誤用耐性優先)、XAES-GCM (他製品採用) | AES-CBC + Encrypt-then-MAC、AES-128/192 | AES、AEAD、CTR、GHASH、Poly1305、nonce / IV、AAD |
| 鍵階層 | エンベロープ暗号、keyslot (必要に応じ 2 段階ラップ) | — | パスワードから直接データ暗号鍵を導出する構成 | DEK、KEK、LUKS (起源) |

### 2. 公開鍵暗号・電子署名・耐量子暗号 ([asymmetric-and-pqc](asymmetric-and-pqc.md))

```mermaid
flowchart LR
    classDef rec fill:#e6fffa,stroke:#2c7a7b,color:#1a202c,stroke-width:2px
    classDef cond fill:#ebf8ff,stroke:#3182ce,color:#1a202c,stroke-width:1.5px
    classDef legacy fill:#edf2f7,stroke:#a0aec0,color:#4a5568,stroke-dasharray: 5 5
    classDef part fill:#faf5ff,stroke:#805ad5,color:#1a202c,stroke-width:1px

    subgraph ENC["公開鍵暗号 (HNDL 対策で最優先移行)"]
        direction TB
        OLD_E["RSA-OAEP / ECIES (旧方式)"]:::legacy -->|"標準枠組みへ置換"| HPKE["HPKE (KEM + KDF + AEAD)"]:::part
        CONV_K["従来鍵共有: X25519 / P-256 / P-384"]:::cond --> HYB_K["ハイブリッド KEM (combiner 結合)"]:::part
        PQC_K["耐量子 KEM: ML-KEM-1024 (最上位) / 768"]:::rec --> HYB_K
        HYB_K --> ML1024["MLKEM1024-P384 (自前復号・推奨)"]:::rec
        HYB_K --> XWING["X-Wing (相互運用・条件付き)"]:::cond
        ML1024 --> HPKE
        XWING --> HPKE
    end

    subgraph SIG["電子署名 (鍵寿命に応じて移行)"]
        direction TB
        OLD_S["RS256 (旧方式)"]:::legacy --> ES["ES256 / P-256 (相手指定時・SE 互換)"]:::cond
        ED["Ed25519 (従来単体・SE 非対応)"]:::cond
        ES --> HYB_S["ハイブリッド署名 (Composite ML-DSA / RFC 10073)"]:::rec
        MLDSA["耐量子署名: ML-DSA-87 (最上位) / 65"]:::rec --> HYB_S
    end
```

| 区分 | 現役・推奨 (第一候補) | 条件付き・ハイブリッド併用 | 旧方式 (新規非推奨) | 部品・基準・設計原則 |
| --- | --- | --- | --- | --- |
| 公開鍵暗号 | ハイブリッド KEM (`MLKEM1024-P384`) + HPKE | `X-Wing` (CryptoKit 等との相互運用)、`DHKEM(X25519)` / P-256 (従来側・SE 制約) | ECIES、RSA-OAEP | KEM (`encapsulate` / `decapsulate`)、ECDH、combiner |
| 電子署名 | ML-DSA-87 + ES256 のハイブリッド署名 (RFC 10073 準拠構造) | ES256 単体 (passkey・外部 JWS)、ML-DSA-65 (RFC 10073 の P-256 標準組)、Ed25519 (非 SE 従来用途) | RS256 (RSA 署名)、JOSE の多義名 `"EdDSA"` | ECDSA、EdDSA、`ctx`、prefix、`AKP` |
| 耐量子移行の指針 | CNSA 2.0 水準 (ML-KEM-1024 / ML-DSA-87)、暗号化を優先移行 | NIST 強度区分 3 (ML-KEM-768 / ML-DSA-65) | 従来楕円曲線・RSA 単独での長期秘匿 | PQC、HNDL、crypto agility、格下げ攻撃防止 |

### 3. 認証プロトコル・信頼検証・データ形式 ([trust-and-auth-protocols](trust-and-auth-protocols.md))

```mermaid
flowchart LR
    classDef rec fill:#e6fffa,stroke:#2c7a7b,color:#1a202c,stroke-width:2px
    classDef cond fill:#ebf8ff,stroke:#3182ce,color:#1a202c,stroke-width:1.5px
    classDef legacy fill:#edf2f7,stroke:#a0aec0,color:#4a5568,stroke-dasharray: 5 5
    classDef part fill:#faf5ff,stroke:#805ad5,color:#1a202c,stroke-width:1px

    subgraph AUTH["認証の進化"]
        direction TB
        PLAIN["通常パスワード送信"]:::legacy --> SRP["SRP (旧 PAKE・事前計算リスク)"]:::legacy
        SRP -->|"OPRF で弱点解消"| OPAQ["OPAQUE (新 PAKE・推奨)"]:::rec
        SRP -.->|"端末固有秘密を追加"| SKD["2SKD (1Password 方式)"]:::cond
        PLAIN -->|"パスワードレスへ"| FIDO["FIDO / WebAuthn / passkey (推奨)"]:::rec
        FIDO -->|"鍵材料の導出"| PRF["PRF 拡張 / hmac-secret"]:::rec
    end

    subgraph TRUST["鍵の表現と真正性検証"]
        direction TB
        FMT["表現形式: JOSE (JWK/JWS/JWT) / COSE (CBOR)"]:::part
        THM["thumbprint (短い指紋)"]:::part --> TOFU["TOFU / ピン留め (初回以降を検知)"]:::cond
        THM --> KT["Key Transparency (公開ログ監査)"]:::rec
        SRI["SRI (外部スクリプト改ざん検知)"]:::rec
    end
```

| 区分 | 現役・推奨 | 条件付き・既存採用 | 旧方式・限界あり | 表現形式・関連語 |
| --- | --- | --- | --- | --- |
| パスワードレス認証 | FIDO / WebAuthn / passkey、PRF 拡張 (`hmac-secret`) | ハイブリッド / クロスデバイス認証 (PRF 経路差に注意) | パスワード単独ログイン | `rpId`、CTAP、RP、SSO |
| パスワード認証 (PAKE) | OPAQUE (RFC 9807) | 2SKD (端末固有 Secret Key 併用) | SRP (認証前に salt 露出) | PAKE、OPRF、`verifier`、AUK |
| 公開鍵の真正性・完全性 | Key Transparency、SRI | TOFU / ピン留め (初回保護が別途必要)、PKI | 検証なしの公開鍵受け入れ | JWK / JWKS、JWS、JWT、JOSE、COSE、CBOR、thumbprint |

### 4. ハードウェア保護・実装パターン・標準化 ([hardware-and-implementation](hardware-and-implementation.md))

| 区分 | 対象・用途 | 主な用語と立ち位置 |
| --- | --- | --- |
| ハードウェア鍵保護 (クライアント) | 端末外への秘密鍵抽出を防止 | **Secure Enclave (SE)** (Apple)、**TPM** (Windows / Linux PC、PCR 結合)。いずれも端末乗っ取り後の無断使用自体は防げず、アクセス制御や保管保護を併用する |
| ハードウェア鍵保護 (サーバ) | 運用者からの保護・試行回数制限 | **HSM** (耐タンパー鍵管理装置)、**TEE / Confidential Computing** (AWS Nitro Enclaves・Intel SGX・AMD SEV)、**KMS** |
| OS 保管とアクセス制御 (macOS) | 秘密や SE `blob` の隔離 | **data protection keychain** (`access group` 制御・推奨だが CLI 要 profile)、**ファイル型キーチェーン** (ACL 制御・作成方法次第で無防備)、**SecAccessControl** (`biometryCurrentSet` 等) |
| 安全な実装パターン | 暗号部品を壊さず動かす運用 | **SecretBytes / zeroize** (メモリ消去)、**single-flight** (多重実行防止)、**リフレッシュトークン ローテーション** (RFC 9700)、**原子的書き込み** (`write → F_FULLFSYNC → rename`) |
| 脅威モデル・概念 | 設計レビューの観点 | **HNDL** (将来解読)、**格下げ攻撃** (`alg` 誘導)、**SPOF** (単一障害点)、**E2E** (端末間暗号)、**PQC** (耐量子暗号) |
| 標準化団体・仕様体系 | 根拠となる一次資料の出典 | **NIST / FIPS** (米標準: FIPS 203/204)、**NSA / CNSA 2.0** (米国家安全保障基準)、**IETF / RFC / BCP / CFRG** (ネット標準・暗号研究)、**W3C** (WebAuthn)、**OWASP** (Web セキュリティ)、**IANA** (番号登録)、**PKCS** (旧 RSA 標準群) |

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

## 略語一覧 (辞書順)

本文に登場する暗号・認証分野の略語を辞書順 (大文字・小文字を区別せず、数字始まりが先) で網羅する (CPU、OS、JSON などの一般的な IT 略語は除く)。略語ではない固有名でも、略語に見えるものや由来が分かりにくいもの (ChaCha20 など) は含めている。本文へ略語を追加したら、同じ編集でこの表の辞書順の位置にも追加する。

| 略語 | 分類 | 立ち位置 | 正式名称 | 意味 |
| --- | --- | --- | --- | --- |
| 2SKD | 枠組み / プロトコル | 条件付き | Two-Secret Key Derivation | 2 つの秘密からの鍵導出 (1Password) |
| AAD | 形式 / パラメータ | 部品 | Additional Authenticated Data | 追加認証データ |
| ACL | 鍵役割 / 保護基盤 | 条件付き | Access Control List | アクセス制御リスト (ファイル型キーチェーン等) |
| AEAD | 枠組み / プロトコル | 推奨 | Authenticated Encryption with Associated Data | 認証付き暗号 |
| AES | アルゴリズム / 部品 | 推奨 (256 bit) | Advanced Encryption Standard | 標準のブロック暗号 |
| AKP | 形式 / パラメータ | 推奨 (PQC) | Algorithm Key Pair | JOSE / COSE の鍵型。ML-DSA の鍵を表す (RFC 9964) |
| ASIC | 概念 / 脅威 | — | Application-Specific Integrated Circuit | 特定用途向けの専用集積回路 |
| AUK | 鍵役割 / 保護基盤 | 条件付き | Account Unlock Key | 1Password のアカウント解錠鍵 |
| BCP | 組織 / 標準 | — | Best Current Practice | IETF の「現時点の最善の慣行」文書 |
| CBC | アルゴリズム / 部品 | 旧方式 | Cipher Block Chaining | 暗号ブロック連鎖モード (新規非推奨) |
| CBOR | 形式 / パラメータ | — | Concise Binary Object Representation | JSON に相当するバイナリデータ形式 |
| CFRG | 組織 / 標準 | — | Crypto Forum Research Group | IETF と並ぶ研究組織内の暗号研究グループ。暗号方式を文書化する |
| ChaCha20 / XChaCha20 | アルゴリズム / 部品 | 推奨 | 固有名。ChaCha はダンスの「チャチャ」(前作 Salsa20 に続く命名)、20 はラウンド数、X は eXtended (拡張 nonce 版) | Salsa20 を改良したストリーム暗号 (D. J. Bernstein) |
| CNSA | 組織 / 標準 | 基準 | Commercial National Security Algorithm Suite | NSA が国家安全保障システム向けに定めた暗号方式一覧 |
| COSE | 形式 / パラメータ | 推奨 | CBOR Object Signing and Encryption | CBOR 版の JOSE (WebAuthn 等で使用) |
| CRYSTALS | 組織 / 標準 | — | 固有名。NIST 公募に提出された格子暗号方式群の名称 | Kyber (ML-KEM の元) と Dilithium (ML-DSA の元) を含む |
| CSPRNG | アルゴリズム / 部品 | 推奨 | Cryptographically Secure Pseudo-Random Number Generator | 暗号論的擬似乱数生成器 |
| CTAP | 枠組み / プロトコル | 推奨 | Client to Authenticator Protocol | ブラウザと FIDO 認証器の間の通信プロトコル |
| CTR | アルゴリズム / 部品 | 部品 | Counter mode | カウンタモード (counter の縮約。GCM の内部構成要素) |
| ctx | 形式 / パラメータ | 部品 | context | ML-DSA の署名・検証に渡す文脈値 |
| DEK / KEK | 鍵役割 / 保護基盤 | 推奨 | Data Encryption Key / Key Encryption Key | データ暗号鍵 / 鍵暗号鍵 |
| DHKEM | アルゴリズム / 部品 | 条件付き | Diffie-Hellman based KEM | DH 鍵共有で構成する KEM (HPKE の従来部品) |
| E2E | 概念 / 脅威 | — | End-to-End | 端末間で暗号化し、中継サーバには復号できない構成 |
| ECDH | アルゴリズム / 部品 | 条件付き / 併用 | Elliptic Curve Diffie-Hellman | 楕円曲線を用いた鍵共有 |
| ECDSA | アルゴリズム / 部品 | 条件付き / 併用 | Elliptic Curve Digital Signature Algorithm | 楕円曲線デジタル署名アルゴリズム |
| ECIES | 枠組み / プロトコル | 旧方式 | Elliptic Curve Integrated Encryption Scheme | 楕円曲線の公開鍵暗号方式 (HPKE の前身・新規非推奨) |
| EdDSA | アルゴリズム / 部品 | 条件付き | Edwards-curve Digital Signature Algorithm | Edwards 曲線上の署名方式。Ed25519 はその一種 (JOSE の `"EdDSA"` は非推奨) |
| ES256 | 形式 / パラメータ | 推奨 (従来側) | ECDSA using P-256 and SHA-256 (JOSE) / ECDSA w/ SHA-256 (COSE) | JOSE では P-256 まで固定。COSE の `-7` は曲線を固定せず、WebAuthn が P-256 に限定する |
| FIDO | 枠組み / プロトコル | 推奨 | Fast IDentity Online | パスワードに代わる認証の業界標準 |
| FIPS | 組織 / 標準 | — | Federal Information Processing Standards | 米国連邦情報処理標準 |
| GCM | アルゴリズム / 部品 | 推奨 | Galois/Counter Mode | AES の AEAD 利用モード |
| GHASH | アルゴリズム / 部品 | 部品 | GCM の Hash (G は Galois) | AES-GCM 内で改ざん検知を担うユニバーサルハッシュ |
| HKDF | アルゴリズム / 部品 | 推奨 | HMAC-based Key Derivation Function | HMAC を用いた鍵導出関数 (高エントロピー入力向け) |
| HMAC | アルゴリズム / 部品 | 部品 / 条件付き | Hash-based Message Authentication Code | ハッシュ関数と共通鍵によるメッセージ認証コード |
| HNDL | 概念 / 脅威 | 脅威 | Harvest Now, Decrypt Later | 今収集した暗号文を将来の技術で解読する攻撃 |
| HPKE | 枠組み / プロトコル | 推奨 | Hybrid Public Key Encryption | 標準化された公開鍵暗号の組み立て枠組み (RFC 9180) |
| HSM | 鍵役割 / 保護基盤 | 条件付き | Hardware Security Module | サーバ向けの耐タンパー鍵管理装置 |
| IANA | 組織 / 標準 | — | Internet Assigned Numbers Authority | プロトコルの識別番号や名前の登録を管理する組織 |
| IETF | 組織 / 標準 | — | Internet Engineering Task Force | RFC を策定するインターネット標準化団体 |
| IV | 形式 / パラメータ | 部品 | Initialization Vector | 初期化ベクトル |
| JOSE | 形式 / パラメータ | 推奨 | JSON Object Signing and Encryption | JWK・JWS など JSON 版暗号形式の総称 |
| JWK / JWKS | 形式 / パラメータ | 推奨 | JSON Web Key / JWK Set | JSON 形式の鍵表現 / その集合 |
| JWS | 形式 / パラメータ | 推奨 | JSON Web Signature | JSON 形式の署名表現 |
| JWT | 形式 / パラメータ | 推奨 | JSON Web Token | JWS 等で署名した JSON 形式のトークン |
| KDF | アルゴリズム / 部品 | 枠組み | Key Derivation Function | 鍵導出関数の総称 (パスワード用と鍵素材用の 2 種) |
| KEM | 枠組み / プロトコル | 推奨 | Key Encapsulation Mechanism | 鍵カプセル化方式 |
| KMS | 鍵役割 / 保護基盤 | 条件付き | Key Management Service | クラウドの鍵管理サービス |
| LUKS | 枠組み / プロトコル | — | Linux Unified Key Setup | Linux の標準ディスク暗号化形式 (keyslot の起源) |
| MAC | アルゴリズム / 部品 | 部品 | Message Authentication Code | メッセージ認証コード |
| ML-DSA | アルゴリズム / 部品 | 推奨 (PQC) | Module-Lattice-Based Digital Signature Algorithm | モジュール格子に基づく耐量子電子署名 (FIPS 204) |
| ML-KEM | アルゴリズム / 部品 | 推奨 (PQC) | Module-Lattice-Based Key-Encapsulation Mechanism | モジュール格子に基づく耐量子鍵カプセル化 (FIPS 203) |
| NIST | 組織 / 標準 | — | National Institute of Standards and Technology | 米国国立標準技術研究所。FIPS を策定する |
| nonce | 形式 / パラメータ | 部品 | number used once | 一度だけ使う非秘密の値 |
| NSA | 組織 / 標準 | — | National Security Agency | 米国家安全保障局 |
| OAEP | アルゴリズム / 部品 | 旧方式 | Optimal Asymmetric Encryption Padding | RSA 暗号化用のパディング方式 (RSA 自体が新規非推奨) |
| OPAQUE | 枠組み / プロトコル | 推奨 | 英単語の opaque (不透明) をそのまま用いた方式名 (展開形なし) | 非対称 PAKE の標準方式 (RFC 9807) |
| OPRF | アルゴリズム / 部品 | 部品 | Oblivious Pseudo-Random Function | 紛失通信型の擬似乱数関数 (OPAQUE の内部部品) |
| OWASP | 組織 / 標準 | — | Open Worldwide Application Security Project | Web セキュリティの国際非営利団体 |
| PAKE | 枠組み / プロトコル | 枠組み | Password-Authenticated Key Exchange | パスワード認証付き鍵交換の総称 |
| PBKDF2 | アルゴリズム / 部品 | 旧方式 | Password-Based Key Derivation Function 2 | パスワードからの鍵導出関数 (第 2 版。FIPS 必須時のみ) |
| PCR | 鍵役割 / 保護基盤 | 部品 | Platform Configuration Register | TPM が起動状態の測定値を保持するレジスタ |
| PIN | 鍵役割 / 保護基盤 | — | Personal Identification Number | 暗証番号 |
| PKCS | 組織 / 標準 | 旧標準群 | Public-Key Cryptography Standards | RSA 社が策定した公開鍵暗号標準群 |
| PKI | 枠組み / プロトコル | 条件付き | Public Key Infrastructure | 証明書チェーンで公開鍵を信頼する基盤 |
| Poly1305 | アルゴリズム / 部品 | 推奨 (部品) | 造語。Poly (Polynomial、多項式) + 1305 (法に使う素数 $2^{130}-5$) | ChaCha20-Poly1305 で改ざん検知を担う使い捨て MAC |
| PQC | 概念 / 脅威 | — | Post-Quantum Cryptography | 耐量子暗号 |
| PRF | アルゴリズム / 部品 | 部品 | Pseudo-Random Function | 擬似乱数関数 (WebAuthn の鍵導出拡張等) |
| RFC | 組織 / 標準 | — | Request for Comments | IETF の技術標準・情報文書 |
| RP | 鍵役割 / 保護基盤 | — | Relying Party | passkey による認証を受け付けるサービス側 |
| RS256 | 形式 / パラメータ | 旧方式 | RSASSA-PKCS1-v1_5 using SHA-256 | JOSE および COSE (`-257`) の RSA 署名アルゴリズム名 (新規非推奨) |
| RSA | アルゴリズム / 部品 | 旧方式 | Rivest-Shamir-Adleman | 考案者 3 人の頭文字。素因数分解に基づく公開鍵暗号 (新規非推奨) |
| SE | 鍵役割 / 保護基盤 | 推奨 (Apple) | Secure Enclave | Apple の SoC 内蔵セキュリティ用プロセッサ |
| SEV | 鍵役割 / 保護基盤 | 条件付き | Secure Encrypted Virtualization | AMD の TEE (VM メモリ暗号化) |
| SGX | 鍵役割 / 保護基盤 | 条件付き | Software Guard Extensions | Intel の TEE |
| SHA | アルゴリズム / 部品 | 推奨 (256 以上) | Secure Hash Algorithm | 標準の暗号学的ハッシュ関数 (SHA-256 / 384 / 512) |
| SIV | アルゴリズム / 部品 | 条件付き | Synthetic Initialization Vector | 平文と AAD から生成する IV。nonce 誤用に強い |
| SPOF | 概念 / 脅威 | — | Single Point of Failure | 単一障害点 |
| SRI | 枠組み / プロトコル | 推奨 | Subresource Integrity | 外部読み込みリソースの完全性検証 |
| SRP | 枠組み / プロトコル | 旧方式 | Secure Remote Password | 古典的な非対称 PAKE の一種 (事前計算リスクあり) |
| SSO | 枠組み / プロトコル | — | Single Sign-On | 1 回の認証で複数サービスへログインする仕組み |
| TEE | 鍵役割 / 保護基盤 | 条件付き | Trusted Execution Environment | CPU 内に隔離された実行環境 |
| TLS | 枠組み / プロトコル | 推奨 | Transport Layer Security | 通信暗号化プロトコル (HTTPS の下層) |
| TOFU | 枠組み / プロトコル | 条件付き | Trust On First Use | 初回に受け取った鍵を信頼して記録する方式 |
| TPM | 鍵役割 / 保護基盤 | 条件付き (PC) | Trusted Platform Module | PC 向けのセキュリティチップ |
| W3C | 組織 / 標準 | — | World Wide Web Consortium | Web 技術の標準化団体 |
| WebAuthn | 枠組み / プロトコル | 推奨 | Web Authentication | ブラウザから FIDO 認証器を扱う W3C 標準 API |
| XAES-GCM | アルゴリズム / 部品 | 条件付き | 固有名。X は extended-nonce (拡張 nonce 版) | nonce を拡張した AES-256-GCM。Bitwarden が採用 |
| XOR | 概念 / 脅威 | — | eXclusive OR | 排他的論理和 |
