# artifacts (生成物をブラウザで閲覧・共有する)

- [workspace](workspace.md) — 各リポジトリの `artifacts/` (jj workspace) に生成物を配置し、tailnet 内のブラウザで閲覧する仕組み (作成方法、URL 対応、sandbox 設計)。
  生成物をブラウザで見る, artifacts workspace, URL で見せる, tmpspace.net, caddy-app-proxy, file track --include-ignored, index.html, スクリーンショットを見せる, md を見せる, ビューア, ?ls, dirview
- [share](share.md) — `artifacts/` の生成物を期限付き公開 URL (Cloudflare R2 + r2.dev) へ公開し、tailnet 外へ共有する手順 (作成・更新・期限延長・取り下げ)。
  共有したい, 公開 URL, 外の人に見せる, artifacts-share, new, sync, prune, まずいファイルを上げた, 期限を延ばす, 取り下げる, r2.dev, R2, ttl-3d, .artifacts-share.jsonl, キーチェーン, トークンを作り直す, 403, 上げてよい場所でない, viewer_url, dirview.html, dirview-bundle
