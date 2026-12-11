# 開発版 (-dev) と公開版のリポの分け方

kawaz が 2026-12-04 に示した、これから寄せていく形。運用の細部はまだ固まっていないため、新しいプロダクトを作る時はこの形を既定にし、迷う点は kawaz に確かめる。

```mermaid
flowchart LR
    Dev["開発版リポ: {name}-dev (private) / ID: com.github.kawaz.dev.{name}"] -->|"公開前サニタイズ (sanitize-work-identifiers)"| Pub["公開版リポ: {name} (public) / ID: com.github.kawaz.{name}"]
    Dev -.-> Sec["両版とも Developer ID 署名・ACL 付き Keychain・Secure Enclave 鍵 (識別子は分離)"]
    Pub -.-> Sec
```

## リポの分離

- 開発は `<name>-dev` の private リポで行い、配布物と公開コードは `-dev` の付かない `<name>` リポに置く
- `-dev` 側では、個人情報や自宅固有の値 (家族の名前、端末の MAC、アカウント名など) が記録・docs・commit に残ることを気にせず作業する
- 公開側へ移す時に、docs とコードが公開してよい内容になるよう整える。この移行が public 化に当たり、`for-all` の `sanitize-work-identifiers` rule のサニタイズ発動点となる

## 署名と識別子

- 開発版も Developer ID で正しく署名する (署名方針は reference の `macos-signing`)
- bundle id・Keychain の access group・launchd の label といった識別子は、開発版と公開版で必ず別にする (例: 公開版 `com.github.kawaz.<name>`、開発版 `com.github.kawaz.dev.<name>`)。同じ識別子を使うと、開発版が公開版の Keychain 項目や TCC 許可を読み書きしてしまう

## 秘密と暗号

- 秘密情報 (パスワード、token、cookie、鍵) は ACL 付き Keychain に置くのを基本とし、読めるバイナリを署名と Team ID で絞る (reference の `macos-process-protection`・`keychain-secrets`)
- 暗号化と署名の鍵には、鍵を取り出せない形で保持できる Secure Enclave を使う
