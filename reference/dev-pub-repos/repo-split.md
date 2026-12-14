# 開発版と公開版のリポの分け方

```mermaid
flowchart LR
    Dev["開発版: {name}-dev (private) / bundle ID: com.github.kawaz.dev.{name}"] -->|"公開する物に挙げたファイルだけを、中身を変えずに写す"| Pub["公開版: {name} (public) / bundle ID: com.github.kawaz.{name}"]
```

## リポ

- 開発は `<name>-dev` の private リポで行い、公開するコードと文書と配布物は `-dev` の付かない `<name>` の public リポに置く
- 公開版へ出るのは、開発版で公開する物に挙げたファイルだけで、写す時に中身を変えない。何を挙げ、公開する物をどう書くかは reference の `dev-pub-repos/publish-scope`、写す道具は同 `dev-pub-repos/publish-tooling`
- 写す単位 (版ごとに 1 commit にするか、など) はリポごとに決める

## 識別子

- OS がプロダクトを見分ける識別子 (bundle ID、Keychain の access group、launchd の label など) は、開発版と公開版で必ず別にする。同じ識別子を使うと、開発版が公開版の Keychain 項目や TCC 許可を読み書きしてしまう
- bundle ID は、公開版を `com.github.kawaz.<name>`、開発版を `com.github.kawaz.dev.<name>` にする
- bundle ID ごとに identifier (App ID)・provisioning profile・entitlements が要るので、版ごとに用意する。手順は reference の `macos-signing/provisioning-profile-request` と `macos-signing/setup-certificates`
- どう分けるか (どの識別子まで要るか、config・state・runtime の置き場の分け方、env ファイルの持ち方) はリポごとに決める

## build の設定

- 識別子や署名の identity などの build の設定は env ファイルに出し、justfile などへ直書きしない
- 公開版の値を書いた env を正本にし、開発版の値を被せる env を別に置いて build を分ける形でよい (例: zuninput の `identity.env` と `identity.dev.env`)。被せる側を公開する物に挙げなければ、公開リポでは何もせずに公開版の値で build される。写す時に値を置き換える表は要らない

## 署名

開発版も公開版も Developer ID で署名する。署名・notarize・TCC の詳細は reference の `macos-signing`。

## 秘密と暗号

- 秘密情報 (パスワード、token、cookie、鍵) は ACL 付き Keychain に置くのを基本とし、読めるバイナリを署名と Team ID で絞る (reference の `macos-process-protection`・`keychain-secrets`)
- 暗号化と署名の鍵には、鍵を取り出せない形で保持できる Secure Enclave を使う
