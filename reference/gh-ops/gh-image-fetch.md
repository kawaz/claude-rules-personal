# GitHub 上の画像を取得する

GitHub 上の画像を、リソース種別に応じた**公式 API 経路**で URL 化し、認証なしの `curl` (または raw / contents API) でバイナリ取得する (画像の投稿側は reference の `gh-ops/gh-image-attach`)。

## 種別と経路の選び方

```mermaid
flowchart TD
    A["GitHub 上の画像を取得したい"] --> B{"画像の所在は?"}
    B -- "issue / PR / comment / release の添付 (user-attachments)" --> C["経路 B: body_html API (Accept: application/vnd.github.html+json)"]
    C --> D["JWT 付き一時 URL (TTL 5 分) を即 curl"]
    B -- "README 内の外部 URL 画像" --> E["経路 R: readme API (Accept: application/vnd.github.html)"]
    E --> F["camo URL (1 年キャッシュ) を curl"]
    B -- "README や .md 内の相対パス画像" --> G["経路 X: raw.githubusercontent.com または contents API"]
```

| 種別 | 元 URL 例 | 取り出し先 | TTL |
|---|---|---|---|
| **user-attachments** (issue / PR / comment / release 本文の drop 画像) | `github.com/user-attachments/assets/<UUID>` | `body_html` の `<img src>` (`private-user-images.githubusercontent.com/.../file.png?jwt=...`) | **5 分** |
| **README 内の外部 URL 画像** (shields.io / assets.vercel.com 等) | `<img src="https://外部...">` | readme API (`Accept: application/vnd.github.html`) の `<img src>` (`camo.githubusercontent.com/<hash>/<hex-encoded-url>`) | 1 年キャッシュ |
| **README 内の相対パス画像** (`./docs/foo.png`) | `./docs/foo.png` | 相対パスのまま返るため **`raw.githubusercontent.com/<owner>/<repo>/<ref>/<path>`** を組み立てて取得 | 恒久 (raw 経由) |

## 使う場面と前提

- issue / PR / release のスクリーンショットや図を Claude の `Read` で読むために一時ダウンロードする。
- GitHub 上の画像を他ドキュメントへ再埋め込みする (HTML の JWT URL は 5 分で失効するため、ダウンロードして自 CDN やリポへ置き直す)。
- 業務コードや個人ドキュメントのメタ情報として GitHub 側の画像を機械的に取り込む。

前提条件:

- `gh` CLI が対象リポにアクセスできること (public は無認証、private はトークン認証)。
- **JWT URL の TTL は 5 分**のため、API 呼び出しから `curl` までを **1 セッション内で完結**させること。

## 手順 (public / private 共通)

### 経路 B: `body_html` 経由で JWT URL を取得して即 curl (推奨)

issue・issue comment・PR・PR comment・release のすべてで使える。`body_html` フィールドは `Accept: application/vnd.github.html+json` を指定した時だけ返る。

```bash
# 1. body_html から img src を抽出
gh api "repos/OWNER/REPO/issues/comments/CID" \
    -H "Accept: application/vnd.github.html+json" \
    --jq '.body_html' \
  | grep -oE '<img [^>]*src="[^"]*"' \
  | sed 's/.*src="\([^"]*\)".*/\1/'

# 2. 得た URL を即 curl (認証不要、5 分以内に実行)
curl -sL "$TEMP_URL" -o out.png
file out.png  # PNG image data であることを確認
```

対象ごとの endpoint (いずれも `-H "Accept: application/vnd.github.html+json"` と `--jq '.body_html'` が共通):

| 対象 | endpoint |
|---|---|
| issue 本体 | `repos/{owner}/{repo}/issues/{number}` |
| issue / PR comment | `repos/{owner}/{repo}/issues/comments/{comment_id}` |
| PR review comment (行番号付き) | `repos/{owner}/{repo}/pulls/comments/{comment_id}` |
| PR 本体 | `repos/{owner}/{repo}/pulls/{number}` |
| release | `repos/{owner}/{repo}/releases/{release_id}` (または `.../latest`) |
| discussion | GraphQL のみ (下記スコープ外) |

### 経路 R: README (readme API)

README は専用 endpoint (`repos/{owner}/{repo}/readme`) を使う。`Accept: application/vnd.github.html` を付けると、JSON の `body_html` ではなく HTML 化された README 本文がそのまま返る。

```bash
# README の <img src> 一覧を取得
gh api "repos/OWNER/REPO/readme" \
    -H "Accept: application/vnd.github.html" \
  | grep -oE '<img [^>]*src="[^"]*"' \
  | sed 's/.*src="\([^"]*\)".*/\1/'
```

抽出される URL は 3 パターンに分かれる。

1. **`camo.githubusercontent.com/<hash>/<hex-encoded-url>`** — 外部 URL 画像の proxy URL。無認証 `curl` で直接取得でき、`max-age=31536000` (1 年)。**`data-canonical-src`** 属性に元 URL が残っているため、`grep -oE '<img [^>]*data-canonical-src="[^"]*"'` で元 URL も取れる。
2. **`github.com/OWNER/REPO/actions/workflows/.../badge.svg`** — GitHub 自身の endpoint。proxy を経由せずそのまま取得できる。
3. **相対パス** (`./docs/foo.png` など) — readme API は展開しないため、`raw.githubusercontent.com/OWNER/REPO/{branch}/docs/foo.png` を組み立てて取得する (下記の経路 X)。

### 経路 X: リポ内の相対パス画像 (`raw.githubusercontent.com` / contents API)

任意の `.md` や README 内の相対パス画像は、以下のいずれかで取得する。

```bash
# デフォルトブランチ経由 (public)
gh api "repos/OWNER/REPO" --jq '.default_branch'  # → "main"
curl -sL "https://raw.githubusercontent.com/OWNER/REPO/main/docs/foo.png" -o foo.png

# private repo では raw も認証が必要
curl -sL -H "Authorization: Bearer $(gh auth token)" \
     "https://raw.githubusercontent.com/OWNER/REPO/main/docs/foo.png" -o foo.png

# または contents API (base64 で返る)
gh api "repos/OWNER/REPO/contents/docs/foo.png" --jq '.content' | base64 -d > foo.png
```

## private repo での挙動 (未検証、経路 B を推奨)

**public リポでの実測は完了済み**。private リポは未検証だが、以下の挙動を想定している (業務環境等で確認したら findings に追記する)。

- **経路 B**: `gh api` が自動で認証を付けるため `body_html` は取得でき、返る JWT URL (`?jwt=...`) に権限が含まれるため TTL 内なら無認証 `curl` が通る見込み (要検証)。
- **経路 R (README)**: README 取得の `gh api` にはトークンが必要。camo 化された外部 URL 自体は proxy のため認証なしで取得できる見込み。
- **経路 X (raw)**: private リポでは raw も**認証必須**。`Authorization: Bearer <gh token>` を付けるか、`gh api contents` で base64 デコードする。

## AI 実行時の注意とよくある勘違い

### セッション内完結のルール

- API 呼び出しから `curl` までを **1 セッション内で完結**させる (TTL 5 分)。
- 大量画像を扱う場合は一時 URL の一覧を溜め込まず、**1 枚ずつ即ダウンロード**する。
- TTL 切れ時は HTTP 200 の代わりに **403 XML** (S3 pre-signed URL の失効応答) が返る。観測したら `body_html` の再取得からやり直す (新しい URL が発行される)。
- `body` (Markdown) と `body_html` (HTML) は `--jq '.body,.body_html'` で同時に取得できる。画像の前後文脈が必要なら一度に取ると効率的。

### よくある勘違い

- **`Accept: application/vnd.github.html+json` を付けても `body` は消えない** (`body` と `body_html` の両方が返る)。
- **public リポの `user-attachments/assets/<UUID>` は無認証 `curl` でも** 302 で S3 一時 URL へリダイレクトされてダウンロードできる。ただしリダイレクト先の Location URL も 5 分 TTL (`X-Amz-Expires=300`) であり、ログイン画面が返るのは private リポの挙動と推察される。
- **camo URL** の `<hex-encoded-url>` は 1 行で元 URL に戻せる: `printf $(echo <hex> | sed 's/../\\x&/g')` (bash) / `bytes.fromhex()` (Python)。

## スコープ外

- **discussion** (GraphQL 専用)、**wiki** (別パス `github.com/OWNER/REPO/wiki`、Web scraping が必要)、**gist** (別ドメイン)、**動画 / PDF** (`<video>` / `<embed>` の src 置換は要調査)。
- **README の相対パスを自動で raw に展開する CLI** (手組みで済むため作らない)。
- **camo URL の元 URL を hex decode するツール** (`sed` や Python の 1 行で済むため作らない)。

## 一次資料

- [GitHub REST API: Media types](https://docs.github.com/en/rest/overview/media-types) — `application/vnd.github.html+json` の公式定義
- [GitHub Docs: Camo image proxy](https://github.com/atmos/camo) — camo の仕組み
