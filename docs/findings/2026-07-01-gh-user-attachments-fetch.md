# GitHub `user-attachments` 画像を認証なしで取得する手法

## 判明した事実

GitHub の issue / PR / discussion / release の本文・コメントに貼られた `https://github.com/user-attachments/assets/<UUID>` 形式の画像は、以下の経路により認証なしの `curl` で画像バイナリを取得できる。

### 経路 A: オリジナル URL の 302 リダイレクト（単純だが不完全）

`user-attachments/assets/<UUID>` を無認証で `curl` すると **302** で S3 一時 URL（`X-Amz-Expires=300`、5 分 TTL）にリダイレクトされる。`curl -sL` で追跡すれば実画像（PNG）を取得できる。

制限:

- 元の Markdown 本文にしか現れない UUID を事前に知っている必要がある。
- 302 挙動は変更される可能性がある（public だから通っている可能性があり、private issue での実測は未検証）。

### 経路 B: `body_html` 経由で JWT 署名済み一時 URL を取得（推奨）

GitHub REST API に `Accept: application/vnd.github.html+json` ヘッダを付けて GET すると、`body`（Markdown）と併せて `body_html` フィールドが返る。`body_html` 内の `<img src>` は `private-user-images.githubusercontent.com/.../file.png?jwt=...` という JWT 署名付き一時 URL に置換済みであり、この URL を無認証 `curl` すれば直接 PNG バイナリを取得できる。

JWT payload の実測（`nbf` と `exp` の差）:

```
{"iss":"github.com","aud":"raw.githubusercontent.com",...,"nbf":..., "exp": ...}
```

`exp - nbf = 300`（**5 分**）であり、参考スライドの「約 5 分で失効」という記述と一致する。

メリット:

- Markdown 本文を保持・パースしなくても API 呼び出しだけで完結する（UUID 不要）。
- `<img>` タグの `alt` / `width` / `height` も同時に取得できるため画像の意味付けが分かる。
- private repo の画像でも、API 認証（GitHub token）さえあれば `body_html` 経由で一時 URL を取得できる見込み（要検証）。

### 経路 C: 画像 URL 直叩き（経路 A の別形式）

`private-user-images.githubusercontent.com/<user>/<numeric>-<UUID>.png?jwt=...` 形式はすでに一時 URL 化されており、TTL 内なら無認証でダウンロードできる。Web ブラウザで表示した `<img src>` をそのまま `curl` した場合がこの経路にあたり、302 を経由せず直接 200 で PNG が返る点が経路 A と異なる。

## 実用的な示唆・ベストプラクティス

- 画像を AI コンテキストに取り込む用途では **経路 B** を使う（Markdown 本文のパースが不要で、署名済み URL を直接取得できる）。
- TTL が 5 分のため、URL を取得したら即座に `curl` で保存する。間に別ステップを挟むと `exp` 切れで失効する。
- `body_html` の `<img>` は `alt=""` が空であったり `alt="Image"` であったりするため、画像の判別・重複対策は元の Markdown（`body`）の周辺文脈と突き合わせる方が確実である。
- 原ファイル名は失われるため、保存パスは `alt`・`width`・`body_html` 内の出現順で連番化する程度で足りる。

## 参考スライド（シナマケミートアップ #14 コラム）の主張との整合

スライドは「画像 URL を直接 `curl` するとログイン画面が返る」と主張している。実測では `github.com/user-attachments/assets/<UUID>` は公開 issue なら 302 経由で無認証ダウンロード可能であり、主張と部分的に食い違った。

考察:

- private repo では実際にログイン画面（302 ではなく HTML）が返る可能性が高い（kawaz 環境では public のみ実測し、private での再現は保留）。
- スライドが安全側として経路 B（`body_html`）を推奨している点は、汎用性の観点で妥当である。
- AI が汎用手法として実装する際は、public / private を問わず動作する見込みの高い経路 B を選ぶべきである。

## 検証の詳細

### テスト対象

- comment: `https://github.com/kawaz/LaserGuide/issues/3` の comment id `3430506759`（画像 2 枚を含む public issue）
- issue body: `kawaz/LaserGuide/issues/3`（画像なしだが `body_html` フィールドの存在を確認）
- release: `kawaz/bump-semver/releases/latest`
- pull: `kawaz/claude-gh-monitor/pulls/1`

### 実測: URL 形式ごとの `curl` 挙動

| URL 形式 | `curl` 無認証 status | 実 body | 備考 |
|---|---|---|---|
| `github.com/user-attachments/assets/<UUID>` | 302 → S3 | PNG（経由後） | S3 一時 URL にリダイレクト、`X-Amz-Expires=300` |
| `github.com/user-attachments/assets/<UUID>` + `Authorization: Bearer <gh token>` | 302 → S3 | PNG（経由後） | token 有無で挙動同じ、302 は変わらない |
| `private-user-images.githubusercontent.com/.../file.png?jwt=...`（`body_html` 由来） | 200 | PNG 直 | 一時 URL 済み、`content-type: image/png` |

### 実測: `Accept: application/vnd.github.html+json` 付き API 応答フィールド

| API endpoint | `body_html` フィールド |
|---|---|
| `repos/{o}/{r}/issues/{n}` | あり |
| `repos/{o}/{r}/issues/comments/{cid}` | あり |
| `repos/{o}/{r}/pulls/{n}` | あり |
| `repos/{o}/{r}/releases/latest` | あり |

全経路で 1 回の `gh api` 呼び出しにより `<img src="署名済み一時 URL">` の一覧を取得できる。

### コマンドサンプル（実測動作）

```bash
# comment から画像 URL 一覧を取り出す
gh api "repos/OWNER/REPO/issues/comments/CID" \
    -H "Accept: application/vnd.github.html+json" \
    --jq '.body_html' \
  | grep -oE '<img [^>]*src="[^"]*"' \
  | sed 's/.*src="\([^"]*\)".*/\1/'

# 得た URL を即 curl (認証不要、5 分以内に)
curl -sL "$TEMP_URL" -o out.png
file out.png  # PNG image data であることを確認
```

### JWT payload 実測（5 分 TTL の裏取り）

```json
{
  "iss": "github.com",
  "aud": "raw.githubusercontent.com",
  "key": "key5",
  "exp": 1782882946,
  "nbf": 1782882646,   // exp - nbf = 300 秒
  "path": "/156236/504005717-.../file.png?...X-Amz-Expires=300&..."
}
```

内側の S3 pre-signed URL も `X-Amz-Expires=300` であり、2 段とも 5 分で失効する。

## 未検証事項

- **private repo**: 経路 A（`user-attachments/assets/<UUID>` 直叩き）が本当にログイン画面 HTML を返すか未実測（kawaz の業務環境で確認可能）。
- **discussion**: GraphQL 経由でのみ取得できるが、`body_html` 相当のフィールドが取れるか未確認。
- **GitHub Enterprise Server**: オンプレミス環境でも挙動が同一か未確認。
- **画像以外（動画 `.mp4`、PDF）**: 同じ `user-attachments` の別形式で、経路 B が `<img>` 以外をどう返すか（`<video>` の `src` が同様に JWT URL 化される見込みだが未確認）。
