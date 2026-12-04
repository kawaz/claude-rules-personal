# 開発版 (-dev) と公開版のリポの分け方

kawaz が 2026-12-04 に示した、これから寄せていく形。運用の細部はまだ固まっていないので、新しいプロダクトを作る時はこの形を既定にし、迷う点は kawaz に確かめる。

## リポ

- 開発は `<name>-dev` という private リポで行う。配布物と公開するコードは `-dev` の付かないリポ (`<name>`) に置く
- `-dev` の側では、個人情報や家の固有の値 (家族の名前、端末の MAC、アカウント名など) が記録・docs・commit に残ることを気にせずに作業する
- 公開側へ移す時に、docs とコードが公開してよい中身になるようにする (この時が public への移し替えで、サニタイズの発動点。for-all の rule `sanitize-work-identifiers` の「private を public 化するとき」に当たる)

## 署名と識別子

- 開発版も Developer ID で正しく署名する (署名の方針は reference の `macos-signing`)
- bundle id、Keychain の access group、launchd の label などの識別子は、開発版と公開版で必ず別のものにする (例: 公開版 `com.github.kawaz.<name>`、開発版 `com.github.kawaz.<name>-dev`)。同じ識別子を使うと、開発版が公開版の Keychain の項目や TCC の許可を読み書きしてしまう

## 秘密と暗号

- 秘密 (パスワード、token、cookie、鍵) は ACL 付きの Keychain に置くのが基本。読めるバイナリを署名と Team ID で絞る (reference の `macos-process-protection`、`keychain-secrets`)
- 暗号化と署名の鍵は Secure Enclave を使う (鍵を取り出せない形で持つ)
