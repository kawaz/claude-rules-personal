# artifacts workspace — 生成物をブラウザで見る置き場と URL 対応

Claude セッションが生成した HTML・JS・画像などを各リポジトリの `artifacts/` に配置し、tailnet 内の任意デバイスのブラウザから閲覧する仕組み。置き場 (jj workspace) と配信 (caddy-app-proxy) の 2 層で構成される。

## 置き場: `{repo}/artifacts/` (jj workspace)

`~/.local/share/repos/github.com/{owner}/{repo}/artifacts/` は colocate リポジトリ (レイアウトは reference の `vcs/jj-colocate-setup`) の恒久 workspace である。作成コマンドは次の 3 行。

```bash
cd ~/.local/share/repos/github.com/{owner}/{repo}/main
jj workspace add -r 'root()+ & ::main' ../artifacts
cd ../artifacts && printf '*\n' > .gitignore && jj file track --include-ignored .gitignore && jj commit -m "artifacts: 既定で追跡しない枝 (残す物だけ jj file track --include-ignored)" .gitignore
```

同トピックの `scripts/artifacts-setup` がこの 3 行を冪等に実行する (workspace 内で引数なし実行、既存なら無処理。jj リポジトリでない場合や履歴の先頭 commit が空の commit (Initial empty commit) でない場合は作成せずエラー終了する)。セッション起動ラッパーが起動時に自動実行するため、通常は手動作成不要。

- 枝は `main` 本編の**最初の commit** (Initial empty commit) から分岐するローカル枝で、`main` 履歴に生成物を混ぜない。bookmark 作成や push は行わない (新規リポジトリ作成手順にも組み込み済み)
- `.gitignore` は `*` の 1 行で既定では何も追跡しない (jj snapshot にも乗らないため、巨大ファイルや作り直しで store が肥大化しない)
- 版管理して残したいファイルのみ `jj file track --include-ignored <paths>` → `jj commit -m "..." <paths>` で記録する。**`--include-ignored` を忘れると exit 0 のまま何も起きない**
- 中に symlink を置かない (`file_server` がリンク先を追って配信してしまうため)。唯一の例外は `artifacts/docs -> ../main/docs` で、セッション起動ラッパーが `main` workspace の `docs/` を `/docs/` ビューアから閲覧できるよう自動作成する (`docs/` が存在し `artifacts/docs` が未作成の場合のみ)
- 配置ファイル名がそのまま URL になる。`index.html` を置いたディレクトリは `/<dir>/` で直接開き、`index.html` がないディレクトリはビューア (ファイルツリーと Markdown・コード・画像・PDF プレビュー) が表示される。Markdown やコードを見せるだけなら `index.html` を作らずディレクトリ URL を渡せばよい
- `index.html` があるディレクトリでも URL に `?ls` を付けるとビューアで開ける (`/<dir>/?ls`)。ビューアで選択したファイルは URL の `#` 以降に載るため、その URL を渡せば同じファイルを開いた状態で共有できる

## 配信: `artifacts-{owner}-{repo}.<host>.tmpspace.net`

caddy-app-proxy (`kawaz/caddy-app-proxy` の `Caddyfile` sandbox block) が Host 名からディレクトリへ写像する。

| URL | 実体 |
|---|---|
| `https://artifacts-{owner}-{repo}.kawaz-mbp.tmpspace.net/{path}` | `~/.local/share/repos/github.com/{owner}/{repo}/artifacts/{path}` |

例: `https://artifacts-kawaz-hyoui.kawaz-mbp.tmpspace.net/bench/index.html` → `.../kawaz/hyoui/artifacts/bench/index.html`

- Host は `artifacts-` に続く**最初の `-` で owner と repo に分割される** (owner にハイフンを含まない前提、repo はハイフン可)。repo 名に `.` を含むリポジトリ (`kuu.mbt` 等) はホスト名ラベルの制約により現状未対応
- tailnet 内からのみ到達可能 (`tailnet_only`)。ACME ワイルドカード証明書を使うため DNS 操作や証明書発行は不要
- `tmpspace.net` 側は**非信頼コンテンツ用の sandbox site** であり、`kawaz.jp` 側のアプリ群とは eTLD+1 が異なるため cookie・passkey・storage を共有せず、生成物の JS が信頼アプリへ届かない。リポジトリ単位で origin も分離されるため生成物同士も隔離される
- ドットパス (`/.jj/`、`/.gitignore`、`/foo/.secret`) は 404 となり一覧にも現れない
- `Cache-Control: no-cache` のため、ファイル更新後はブラウザのリロードのみで反映される (Caddy の reload 不要)

## 用途の目安

- 画面を伴う成果物 (可視化、レポート HTML、eli5 の図、ベンチマーク結果、スクリーンショット集) を kawaz に共有するとき。チャットにファイルパスではなく URL を貼る
- PoC UI を手元のブラウザや iPhone で触ってもらうとき
- tailnet 外の人に見せたいときは、ここに置いた生成物を [share](share.md) で期限付き公開 URL へ公開する
- 使わない場面: 本番の Web UI や daemon の配信 (apps 側の site block に個別追加する)、外部由来の HTML を他者へ公開する用途 (tailnet 限定が前提)
