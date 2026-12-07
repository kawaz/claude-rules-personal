# GitHub に画像付きで投稿する

`gh` CLI の `--attach` (v2.99.0 以降、2026-09-01 GA) を使い、画像・動画を `user-attachments` へアップロードして issue / PR の本文やコメントに埋め込む (画像の取得側は reference の `gh-ops/gh-image-fetch`)。通常の投稿でブラウザ自動化は不要であり、playwright 経路は `--attach` が使えない場合の fallback として [instruction](instruction.md) に残している。

```mermaid
flowchart TD
    A["画像付きで投稿したい"] --> B{"issue / PR 対象・対応 9 種・gh 2.99.0+ か?"}
    B -- "はい" --> C["本文にローカルパス画像を用意"]
    C --> D["画像ディレクトリで gh ... --attach 実行"]
    D --> E["gh api で user-attachments URL への書換を確認"]
    B -- "いいえ (更新不可・非対応種別・Discussion/Release)" --> F["メインで preflight を解消し instruction.md をサブエージェントへ委譲"]
```

## 使う場面

- issue / PR の**作成・本文編集・コメント**に画像を貼る (`gh issue create|edit|comment`、`gh pr create|edit|comment`)。
- 業務リポの撮影手順などで撮ったスクリーンショットを GitHub に貼る。

## 前提

- **`gh --version` が 2.99.0 以上**。nixpkgs の `gh` は更新が遅れるため、バージョンが足りなければ公式 release の zip を取得して使う:

```bash
V=$(curl -fsSL https://api.github.com/repos/cli/cli/releases/latest | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"])')
curl -fsSL -o /tmp/gh-latest.zip "https://github.com/cli/cli/releases/download/${V}/gh_${V#v}_macOS_arm64.zip"
mkdir -p /tmp/gh-latest && unzip -qo /tmp/gh-latest.zip -d /tmp/gh-latest
GH=$(find /tmp/gh-latest -type f -name gh -path '*/bin/*' | head -1)   # 以降 $GH で呼ぶ
```

- 認証は通常の `gh` と同じ (`GH_CONFIG_DIR` や direnv による切替がそのまま効く)。ただし GitHub Actions の `GITHUB_TOKEN` では `--attach` が拒否される。
- 対象リポへの push 権限が必要 (read-only リポでは不可)。
- 対応拡張子は画像・動画の 9 種のみ (PDF / zip / log は不可のため別手段を使う)。

## 手順

1. 本文 Markdown を用意する。画像は**ローカルパスで `![alt](./shot.png)` と書く** (投稿時に `user-attachments` URL へ自動書換され、本文の alt が保持される)。本文から参照しない `--attach` は末尾に追記される。
2. 画像ファイルのあるディレクトリへ移動して実行する (本文の相対パスと `--attach` のパスを一致させる):

```bash
cd <画像のあるディレクトリ>
$GH issue comment <N> --repo <owner>/<repo> --body-file body.md --attach './shot.png#alt テキスト'
# 複数: --attach ./before.png --attach ./after.png
# 本文編集: $GH issue edit <N> --body-file body.md --attach ./shot.png
# PR も同様: $GH pr comment / pr create / pr edit
```

`#alt` を省くとファイル名が alt になる (本文に既に alt があればそちらが優先される)。動画には alt を付けられない。

3. 投稿結果の本文を API で読み、URL の書き換えを確認する:

```bash
gh api repos/<owner>/<repo>/issues/comments/<comment_id> --jq .body
```

返ってきた `user-attachments` URL は再利用可能であり、別投稿では再アップロードせず URL を直接書けば表示される。

## 実測 (2026-09-11)

gh 2.100.0 で `gh issue comment 3051 --body-file body.md --attach './shot.png#alt'` を実行したところ、本文の `![Slack キャプチャ](./shot.png)` が `![Slack キャプチャ](https://github.com/user-attachments/assets/<uuid>)` に書き換わって投稿された。所要数秒、対話なし。

## fallback (playwright 経路)

`--attach` が使えない場合 (`gh` を更新できない、非対応のファイル種別、Discussion / Release への投稿) に限り、[instruction](instruction.md) のブラウザ自動化手順をサブエージェントへ委譲する。preflight (`PLAYWRIGHT_MCP_EXTENSION_TOKEN`、対象 GitHub にログイン済みの Chrome Beta profile、profile の前面化) はメイン側で解消してから委譲する。

## スコープ外

gif の変換、事前リサイズ・圧縮、マスキング、バッチ投稿は呼び出し側で処理する。
