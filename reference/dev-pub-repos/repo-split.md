# 開発版と公開版のリポジトリ分割

開発用の private リポジトリと公開用の public リポジトリを分け、識別子・ビルド設定・署名・秘密情報を分離する方針。

```mermaid
flowchart LR
    subgraph Dev["開発版: {name}-dev (private)"]
        direction TB
        DevId["bundle ID: com.github.kawaz.dev.{name}"]
        DevPub["公開対象ファイル + identity.env (公開版の値)"]
        DevPriv["非公開ファイル + identity.dev.env (開発版の上書き)"]
    end
    subgraph Pub["公開版: {name} (public)"]
        direction TB
        PubId["bundle ID: com.github.kawaz.{name}"]
        PubFiles["公開対象ファイル + identity.env (公開版の値でビルド)"]
    end
    DevPub -->|"許可リスト記載分のみ無変換コピー"| PubFiles
```

## リポジトリ構成

- 開発は `<name>-dev` (private) で行い、公開するコード・文書・配布物だけを `<name>` (public) へ反映する
- 公開版へ出すのは開発版の許可リストに記載したファイルのみで、反映時に内容を変換しない。対象範囲と執筆ルールは [publish-scope](publish-scope.md)、反映・検査ツールは [publish-tooling](publish-tooling.md) を参照する
- 反映の粒度 (リリースごとに 1 commit にまとめるか等) はリポジトリごとに決める

## 識別子の分離

- OS がプロダクトを識別する ID (bundle ID・Keychain の access group・launchd の label 等) は、開発版と公開版で必ず分離する。共有すると、開発版が公開版の Keychain 項目や TCC 許可を読み書きしてしまう
- bundle ID は、公開版を `com.github.kawaz.<name>`、開発版を `com.github.kawaz.dev.<name>` にする
- identifier (App ID)・provisioning profile・entitlements は bundle ID ごとに必要なため、開発版と公開版それぞれ用意する (手順は reference の `macos-signing/provisioning-profile-request`・`macos-signing/setup-certificates`)
- 分離の具体設計 (どの識別子まで設けるか、config・state・runtime の置き場の分け方、env ファイルの構成) はリポジトリごとに決める

## ビルド設定

- 識別子や署名 identity などのビルド設定は env ファイルへ外出しし、`justfile` 等に直書きしない
- 既定で読み込む env ファイルには公開版の値を書き、開発版の値で上書きする env ファイルを別に置く構成にしてよい (例: `zuninput` の `identity.env` と `identity.dev.env`)。上書き側を許可リストから外せば、公開リポジトリではそのまま公開版の値でビルドでき、反映時の値置換テーブルも不要になる

## 署名

開発版・公開版ともに Developer ID で署名する。署名・notarize・TCC の詳細は reference の `macos-signing` を参照する。

## 秘密情報と暗号

- 秘密情報 (パスワード・トークン・Cookie・鍵) は ACL 付き Keychain に保管するのを基本とし、アクセス可能なバイナリをコード署名と Team ID で制限する (reference の `macos-process-protection`・`keychain-secrets`)
- 暗号化・署名用の鍵には、鍵を取り出せない形で保持できる Secure Enclave を使う
