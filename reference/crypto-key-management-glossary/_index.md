# 暗号と鍵管理の用語集

暗号と鍵管理の基礎用語と新規開発での推奨選定 (選定判断基準日付き) を、4 つの設計領域に分けて整理したリファレンス。

```mermaid
flowchart LR
    GEN["1. 鍵の生成 (KDF・CSPRNG)"] --> PROT["2. データの保護 (AEAD・鍵階層)"]
    DIST["3. 鍵の配布と信頼 (HPKE・署名・PQC・FIDO)"] --> PROT
    STORE["4. 鍵の保管と実装 (SE・キーチェーン・実装パターン)"] -.->|"秘密鍵を保護・安全運用"| GEN
    STORE -.->|"秘密鍵を保護・安全運用"| DIST
```

## 領域別の本文

- [symmetric-and-kdf](symmetric-and-kdf.md) — **1. 鍵の生成 / 2. データの保護**: パスワードや乱数からの鍵導出、AEAD による暗号化と改ざん検知、鍵階層・keyslot 設計を判断するときに読む。
  KDF, CSPRNG, salt, Argon2id, HKDF, PBKDF2, bcrypt, AEAD, AES-GCM, ChaCha20-Poly1305, XChaCha20-Poly1305, nonce, AAD, HMAC, エンベロープ暗号, DEK, KEK, keyslot
- [asymmetric-and-pqc](asymmetric-and-pqc.md) — **3. 鍵の配布と信頼 (暗号・署名・PQC)**: 公開鍵暗号・電子署名の方式選定と、耐量子暗号 (ML-KEM / ML-DSA)・ハイブリッド構成への移行方針を判断するときに読む。
  HPKE, ECDH, X25519, 電子署名, Ed25519, ECDSA, ES256, COSE, JOSE, PQC, KEM, ML-KEM, ML-DSA, X-Wing, MLKEM1024-P384, Composite ML-DSA, HNDL, CNSA 2.0, crypto agility, 格下げ攻撃
- [trust-and-auth-protocols](trust-and-auth-protocols.md) — **3. 鍵の配布と信頼 (真正性・認証)**: 公開鍵の表現とすり替え検知、パスワードを送らない認証プロトコル (PAKE)、FIDO / passkey と鍵導出拡張を調べるときに読む。
  JWK, JWKS, thumbprint, TOFU, Key Transparency, SRI, PAKE, SRP, OPAQUE, 2SKD, FIDO, WebAuthn, passkey, rpId, PRF 拡張, hmac-secret, クロスデバイス認証
- [hardware-and-implementation](hardware-and-implementation.md) — **4. 鍵の保管と実装**: ハードウェアによる鍵保護 (SE・TPM・HSM・TEE)、macOS キーチェーンと画面ロック中の挙動、安全なメモリ・トークン・ファイル更新パターンを確認するときに読む。
  Secure Enclave, SE blob, biometryCurrentSet, 画面ロック, AfterFirstUnlock, -25308, LAError.notInteractive, TPM, HSM, TEE, data protection keychain, ファイル型キーチェーン, SecAccessControl, zeroize, single-flight, リフレッシュトークン ローテーション, 原子的書き込み, F_FULLFSYNC

## 凡例・体系・適用例・略語辞書

- [overview-and-abbreviations](overview-and-abbreviations.md) — 用語集の読み方、全キーワードのレイヤー構造と現役 / 旧方式の相関図・立ち位置サマリ、`cache-warden` の適用例、分類付き略語一覧 (辞書順)。
  用語の体系, 相関図, 立ち位置, 旧方式, 略語一覧, 選定判断基準日, cache-warden, 鍵階層, 巻き戻し検出, PasskeyRegistry, K_sig
