# artifacts をインターネットに公開して共有する

`artifacts/` の生成物は tailnet 内からしか閲覧できない ([workspace](workspace.md))。Slack やメールで送る比較ページやスクリーンショットなど、tailnet 外の人に見せたい場合は本トピックの `scripts/artifacts-share` で期限付き公開 URL へアップロードする。

**個人情報・秘密情報が写り込むもの (氏名・連絡先・住所、トークンや鍵、私的なやり取りの画面) は、公開前に必ず kawaz に確認する。** 公開 URL は URL を知る誰でも閲覧できる。

```bash
S=~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/artifacts/scripts/artifacts-share
$S new ~/.local/share/repos/github.com/<owner>/<repo>/artifacts/design-options   # 新規 URL で公開 (期限省略時は 3d)
$S sync <UUID>                                                                   # ローカル内容に同期 (期限も延長)
$S prune <UUID>                                                                  # 公開を取り下げ
```

すべてのサブコマンドは `--dry-run` に対応しており、リモートも記録も変更せずにアップロード・削除予定ファイル一覧だけを確認できる。公開前の事前確認に使う。

`new` / `sync` はローカルのファイルに加え、**ディレクトリビューア** (ファイルツリーおよび Markdown・コード・画像プレビュー、tailnet 内で Caddy が提供するものと同等) を共有ルート直下へ同梱する。公開バケットはディレクトリ一覧を返さないため、ビューアと一覧 JSON をその場で生成して一緒にアップロードする ([同梱するビューア](#同梱するビューア))。

```mermaid
flowchart LR
    SRC["artifacts/<整理用dir>/"] -->|"パス・owner・symlink 検査"| COL["ファイル収集 (ドットファイル除外)"]
    COL -->|"dirview-bundle (一時dir)"| BDL["dirview.html + dirview-list.json 生成・集合照合"]
    KC["macOS Keychain (settings + r2-token)"] -.->|"SigV4 署名"| R2["Cloudflare R2 (S3 互換 API)"]
    BDL -->|"new / sync: 全ファイル PUT (ttl-<期限>/<UUID>/)"| R2
    SRC -.->|"ローカル記録のみ"| REC[".artifacts-share.jsonl"]
    R2 -->|"r2.dev 公開 URL"| PUB["外部閲覧者 (viewer_url / index.html)"]
    R2 -->|"ライフサイクル (1d/3d/7d, 上限 30d) または prune"| DEL["自動 / 手動削除"]
```

## `new`: 新規公開

```
$ artifacts-share new ../artifacts/design-options
up: ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/index.html  (text/html; charset=utf-8)
...
up: ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/dirview.html  (text/html; charset=utf-8)
up: ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/dirview-list.json  (application/json; charset=utf-8)
artifacts-share: 14 ファイル (ビューアと一覧を含む) を上げた (記録: …/artifacts/design-options/.artifacts-share.jsonl)。消えるのは 2026-11-14 ごろ
{"updated_at":"2026-11-11T08:26:09Z","uuid":"0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60","ttl":"3d","path":"/…/artifacts/design-options/","url":"https://pub-<…>.r2.dev/ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/","viewer_url":"https://pub-<…>.r2.dev/ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/dirview.html"}
```

- 引数は `<ディレクトリ> [<期限>]`。期限は `1d` / `3d` / `7d` から選び、**省略時は `3d`** (週末をまたいでも残る長さ。延長は `sync` で行う)
- stdout には JSON 1 行 `{updated_at, uuid, ttl, path, url, viewer_url}` のみ出力される (進捗と注意は stderr)。`uuid` を `sync` / `prune` に渡し、`jq -r .viewer_url` / `jq -r .url` / `jq -r .uuid` で抽出する
- `--dry-run` でも一時ディレクトリでビューアと一覧を生成して破棄し、予定一覧に `dirview.html` と `dirview-list.json` を表示する
- 相対パス指定可。`realpath` で正規化した結果が `~/.local/share/repos/github.com/<owner>/<repo>/artifacts/<整理用ディレクトリ>/` 配下であり、かつ `<owner>` が設定の `owners` に含まれる場合のみ許可される。`artifacts/` そのもの (`.jj` や `.gitignore` がある)、リポジトリルート、worktree (`main/` 等)、ドット始まりディレクトリ配下は拒否される
- ディレクトリ構造はそのまま保持されるため、HTML から相対パスで参照する CSS・JS・画像もそのまま動作する
- 同じディレクトリに `new` を繰り返すと毎回新しい UUID と URL が発行される (旧 URL も期限まで残る)

## kawaz へ渡す URL

出力の `url` は**ディレクトリ URL** であり、そのままアクセスすると 404 になる (`r2.dev` はディレクトリに対する `index.html` の自動解決を行わない)。用途に応じて次のいずれかを kawaz に渡し、「これを共有してください」と伝える。

- **ビューアで見せる** (Markdown・コード・画像を並べて見せる、自前の `index.html` がない場合): `viewer_url` をそのまま渡す。特定ファイルを開いた状態にする場合は末尾に `#<相対パス>` を付ける (ファイル名中の `#` は `%23`、`?` は `%3F`、空白は `%20` にエンコード)
- **自前ページを見せる** (`index.html` 等がある場合): `url` の末尾にファイル名を付けた URL を渡す

```
https://pub-<…>.r2.dev/ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/dirview.html
https://pub-<…>.r2.dev/ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/dirview.html#docs/report.md
https://pub-<…>.r2.dev/ttl-3d/0b7d6f1e-9a42-4c3e-8f5a-2d1c9e7b4a60/index.html
```

保護は推測困難な UUID のみ (ルートや prefix では一覧が出ない)。ただし公開 URL を知る人は、同梱される `dirview-list.json` から共有ファイルの名前・サイズ・更新時刻をすべて閲覧できる (`viewer_url` を渡していなくても固定名のため辿れ、`index.html` から未リンクのファイルも見つかる)。一覧に含まれるのはアップロードしたファイルと同一集合のみ。

## `sync`: 内容の更新と期限延長

ローカルのディレクトリを修正して `sync <UUID>` を実行すると、URL を変えずにリモートを最新状態へ揃えられる。

- 全ファイルを再アップロードしてから、ローカルに存在しないファイルをリモートから削除する
- ビューアと一覧も再生成して再アップロードする (削除対象にならない)。ローカルで削除したファイルは一覧からも消え、ビューア未同梱だった旧共有にもこの時点で追加される
- **誤ったファイルを公開してしまった場合**は、ローカルから削除したうえで `sync` する (ファイル単体削除コマンドはない)
- 自動削除は各ファイルのアップロード時刻から起算されるため、全ファイルを再アップロードする `sync` で期限がリセット・延長される
- 期限 (`1d` / `3d` / `7d`) 自体は変更できない (UUID が `ttl-<期限>/` 配下にあるため)。変更したい場合は `new` で新規 URL を作る
- リモート一覧の取得に失敗した場合は何も変更せずに中止する
- stdout は `new` と同じ JSON 1 行 (`updated_at` は今回の同期時刻)

## `prune`: 公開の取り下げ

`prune <UUID>` はリモート上のファイルをすべて削除し、ローカルの記録からも該当行を取り除く。

- 期限を待たずに公開終了したいときに使う
- ローカルの記録が失われていても (ディレクトリ削除後でも)、全期限の prefix を探索してリモートを削除できる
- UUID は UUIDv4 形式を厳密に検証してから削除する (空値や壊れた値で prefix 全体を削除する事故を防ぐ)。削除は一覧取得したキーを 1 件ずつ処理し、prefix 一括削除は使わない

## 同梱するビューア

`new` / `sync` は `kawaz/dirview` の `bin/dirview-bundle` を使って一時ディレクトリに `dirview.html` (ビューア) と `dirview-list.json` (一覧) を生成し、共有ルート直下 (`ttl-<期限>/<UUID>/dirview.html` 等) へアップロードする。

- `dirview-bundle` のパスは `~/.local/share/repos/github.com/kawaz/dirview/main/bin/dirview-bundle` に固定されており、実行に `bun` が必要。不在・実行不可・失敗時は何も変更せず中止する (同梱を省くオプションはない)
- 共有対象ディレクトリには一切書き込まない。一時ディレクトリは正常終了・エラー・中断のいずれでも削除される
- 一覧の対象規則はアップロード対象と同じ (通常ファイルのみ、ドットファイルとドット始まりディレクトリ配下は除外)。アップロード前に一覧とアップロード集合が完全一致することを検証し、不一致なら中止する
- ビューアと一覧は本体ファイルの後にアップロードするため、一覧が指すファイルは先に配置されている
- 共有対象ディレクトリの**直下**に `dirview.html` または `dirview-list.json` があると名前衝突のため中止する (サブディレクトリ内の同名ファイルはそのままアップロードされる)

## ローカル記録 (`.artifacts-share.jsonl`)

`new` を実行したディレクトリの直下に、共有 1 件につき 1 行 `{updated_at, uuid, ttl, path}` を追記する。

- `updated_at` は最後に全ファイルをアップロードした時刻 (`new` または `sync`) で、期限の起点になる
- `sync` / `prune` は `~/.local/share/repos/github.com/*/*/artifacts/` 配下からこの記録を検索し、UUID から元ディレクトリと期限を特定する
- **ローカル専用でありアップロードされない** (R2 はオブジェクト単位の非公開設定ができないため)。ドットファイル除外規則により記録は必ず除外される
- ディレクトリを丸ごと複製すると同一 UUID の記録が複数になり、`sync` / `prune` が元を特定できず停止する。複製側の記録を削除する
- `prune` で全行が消えるとファイル自体も削除される

## アップロード除外・制限

- **symlink**: 1 つでも含まれていれば何もアップロードせず中止する (リンク先の内容まで公開されるのを防ぐため。artifacts workspace には本来置かない)
- **ドットファイル**: `.DS_Store` や記録ファイル (`.artifacts-share.jsonl`)、ドット始まりディレクトリ配下は警告を出してスキップする (記録ファイルは警告なしで除外)
- **不明な拡張子**: `application/octet-stream` としてアップロードし警告を出す (ブラウザでは表示されずダウンロードになる)。拡張子から判定する MIME 型は html / css / js / mjs / json / map / txt / log / md / csv / svg / png / jpg / gif / webp / avif / ico / pdf / woff / woff2 / mp4 / webm。ソースコードや設定ファイル (ts / py / rs / go / sh / toml / yaml / diff 等) および拡張子なしの README / LICENSE / Makefile / justfile / Dockerfile 等は `text/plain` としてブラウザ表示させる。`Content-Type` を付けないと全ファイルがダウンロード扱いになり CSS / JS も効かないため、追加が必要な場合はスクリプトの `content_type` 関数に追加する (macOS の `file --mime-type` は CSS / JS を `text/plain` と誤判定するため使わない)

## 保管先と認証の仕組み

kawaz 個人の Cloudflare アカウントの R2 バケット 1 つを使う。アカウント ID・バケット名・公開ドメイン・トークン ID はスクリプトにも文書にも直書きせず、macOS Keychain から読み込む。

| Keychain 項目 | 内容 |
|---|---|
| `-s artifacts-share -a settings` | 設定 JSON `{"account_id", "bucket", "public_url", "token_id", "owners"}` (秘密ではない。`public_url` は末尾 `/` なしの `https://pub-<…>.r2.dev`、`owners` は許可するリポジトリ owner 名の配列) |
| `-s artifacts-share -a r2-token` | 対象バケットのオブジェクト読み書き・一覧・削除のみ許可した API トークン値 (秘密) |

```bash
security find-generic-password -s artifacts-share -a settings -w | jq .   # 設定を確認 (秘密ではない)
```

- スクリプトは実行ごとに両方を読むが、トークン値は表示せず S3 シークレットへ変換して `curl` 設定 (`-K` のプロセス置換) でのみ渡す
- **トークンの防御境界は権限の狭さのみ**。`security` コマンドで作成した Keychain 項目は同一ユーザの任意プロセスから確認なしで読める ([keychain-secrets](../keychain-secrets/_index.md) の「守りの限界」参照)。漏洩時の影響範囲はこのバケット内のオブジェクト読み書き・一覧・削除 (公開中ページの改ざん・全削除を含む)。トークンに有効期限はないため、漏洩が疑われる場合は再発行する ([置き場を作る・トークンを作り直す](runbooks/share-setup.md))
- 操作は R2 の **S3 互換 API** (`curl --aws-sigv4`) を使う。単一バケットに絞ったトークン権限は S3 互換 API でのみ有効であり、Cloudflare REST API (`cf r2 objects` 等) では 403 になるため。S3 アクセスキー ID は設定の `token_id`、シークレットはトークン値の SHA-256
- SigV4 署名の対象は method・パス・query・`host`・日時・`Content-Type` までで、ファイル本文のハッシュは含まれない (`curl` は `-T` 送信時に `x-amz-content-sha256: UNSIGNED-PAYLOAD` を使用、curl 8.23.0 実測)。転送路の改ざん検知は HTTPS (TLS) に依存する
- このトークンではバケット一覧、他バケット、本バケットのライフサイクルや CORS 設定へのアクセスは 403 になる
- オブジェクトキーは `ttl-<期限>/<UUIDv4>/<相対パス>`。バケットのライフサイクルルールが `ttl-1d/` 〜 `ttl-30d/` (1 日刻み 30 本) ごとに自動削除し、スクリプトからは `1d` / `3d` / `7d` を選べる
- これとは別に**バケット全体 (prefix 空) に 30 日削除ルール** (`all-30d`) があるため、`ttl-*` 外に置いたオブジェクトも 30 日で自動削除される
- 複数ルールが重複する場合は**短い期限が優先される** (`ttl-1d/` 配下は 1 日で削除)
- 適用ルールと削除予定日時は S3 互換 API の HEAD 応答ヘッダ `x-amz-expiration` (`expiry-date="…", rule-id="ttl-3d"`) で確認できる。期限はアップロード時刻のちょうど N 日後で、実削除はその後おおむね 24 時間以内
- 公開エンドポイントは `r2.dev` ドメイン (開発用途のためリクエスト回数制限あり)
- 署名付き URL を採用しない理由: R2 の署名付き URL は 1 オブジェクト 1 操作限定 (最大 7 日、S3 API ドメインのみ) であり、相対パスで複数ファイルを読む HTML ページを配信できない
- **R2 運用 選定判断基準日: 2026-11-27** (構成変更時はこの日付と根拠も更新する)。単一バケットトークンの S3 互換 API 限定仕様、S3 キー導出、署名付き URL の制限、`r2.dev` の制限は Cloudflare R2 公式ドキュメントに基づく

## エラー対処

| メッセージ | 原因 | 対処 |
|---|---|---|
| 上げてよい場所でない | `<owner>/<repo>/artifacts/<整理用ディレクトリ>/` 配下でない (`sync` の場合は記録元のディレクトリが移動した) | 生成物を artifacts workspace の整理用ディレクトリへ配置して指定する |
| この owner のリポは上げない | リポジトリ owner が設定の `owners` に含まれない | 共有対象にしてよい場合は kawaz に確認のうえ `owners` へ追加する ([置き場を作る・トークンを作り直す](runbooks/share-setup.md) の「owner を足す」) |
| ドットで始まるディレクトリの中は上げない | 指定パス途中にドット始まりディレクトリがある | ドットで始まらないディレクトリへ移動する |
| symlink がある | 対象ディレクトリ内に symlink が含まれる | symlink を実ファイルへ置き換えるか削除する |
| 期限は 1d 3d 7d のどれか | 指定期限が許容外 | `1d` / `3d` / `7d` のいずれかを指定する (選択肢を増やす場合はスクリプトの `TTLS` に追加、バケットルールは 1〜30 日まで設定済み) |
| 引数の順は <ディレクトリ> [<期限>] | `new` で期限を先に指定した | ディレクトリを第 1 引数、期限を第 2 引数にする |
| UUID の形でない | `sync` / `prune` に小文字 UUIDv4 以外を渡した | `new` 出力の `uuid` をそのまま渡す |
| 記録が無い | `sync` 時にどの artifacts workspace にも該当 UUID の記録がない (`prune` 済み、ディレクトリ削除済み) | 再公開するなら `new` で新規 URL を作成する |
| 同じ UUID の記録が複数ある / 記録の場所と記録の path が食い違う | ディレクトリや記録ファイルを複製・移動した | 複製側の記録を削除する。ディレクトリを移動した場合は元共有を `prune` して `new` し直す |
| キーチェーンに項目が無い (`-a settings` / `-a r2-token`) / キーチェーンの設定が読めない | 項目未作成または設定 JSON 破損 | [置き場を作る・トークンを作り直す](runbooks/share-setup.md) に従い再設定する |
| キーチェーンを引けない (終了コード …) | Keychain がロックされている等 | Keychain をロック解除して再実行する |
| 上げられなかった / 一覧を取れなかった (`HTTP 401` / `HTTP 403` / `InvalidAccessKeyId` / `SignatureDoesNotMatch`) | トークン失効・削除、または再発行後に設定の `token_id` が未更新 | 同上。`new` 途中で中断した場合は記録が残っているため `sync <UUID>` で再開できる |
| 一覧を取れなかったので止めた | `sync` / `prune` で一覧取得に失敗 (上記認証不備またはネットワーク障害) | 変更は未実行。原因解消後に再実行する |
| ビューアを作る dirview-bundle が無い / dirview-bundle を実行できない | `kawaz/dirview` 未 clone または実行権限なし | `~/.local/share/repos/github.com/kawaz/dirview/main` に `kawaz/dirview` を clone する (変更未実行) |
| ビューアを作れなかったので止めた (直前に `dirview-bundle: the shared directory already has dirview.html` 等) | 共有対象ディレクトリ直下に `dirview.html` / `dirview-list.json` が存在する | 該当ファイルを改名して再実行する |
| ビューアを作れなかったので止めた (直前に `env: bun: No such file or directory`) | `bun` が未インストール | `bun` を導入する |
| ビューアを作れなかったので止めた (直前に `released viewer not found`) | `dirview` リポジトリにビルド済みビューアがない | `dirview` リポジトリで `just release` を実行する |
| dirview-bundle の一覧と上げるファイルが食い違う | `dirview-bundle` と `artifacts-share` の対象・除外規則が乖離した | 変更未実行。双方の除外規則を揃える |
