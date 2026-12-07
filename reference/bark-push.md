# bark-push — iPhone / iPad の Bark アプリへ通知を送る

自作ツール・スクリプト・Claude フックから kawaz の端末へ push 通知を送る手順。経路は `kawaz/bark-admin` (端末登録簿 + ファンアウト) → `bark-server` → APNs。設計詳細は `bark-admin` の `docs/DESIGN.md` を参照。

## 送信

```sh
curl -sL --post302 https://bark.kawaz-mbp.kawaz.jp/bark-admin/push \
  -H 'Content-Type: application/json' \
  -d '{"device":{"owner":"kawaz"},"title":"build","body":"tests passed","group":"ci"}'
```

- **常に FQDN 経由** (tailnet 内のみ到達可能)。`127.0.0.1:8086` 直結では on-demand 起動が効かない
- **cold start 時の 302 リダイレクト**: サーバは常駐せず、初回アクセス時は caddy-app-proxy が起動してから同一 URL へ 302 で戻す (所要 1〜2 秒)。`curl -L --post302` または 1 回リトライで吸収する。`--post302` なしの `-L` は 302 後のリクエストから本文を落とす (`-d` のみなら GET へ変わり、`-X POST` 指定でも空本文の POST になる。curl 8.23.0 実測)。curl 以外の HTTP クライアントでも 302 後に同一メソッド・同一本文で再送する
- **宛先指定**: `device: {k: v, …}` (AND 条件)。値は完全一致、`*v*` (両端 `*`) で部分一致、`*` でタグ存在判定 (否定条件なし)。省略すると退役済み以外の全台。`device_key` / `device_keys` は受け付けない (400)
- **応答**: `{"sent":[{"device_id":"…","status":200}],"skipped":0}` (`skipped` は退役済みで除外した台数)。該当 0 台なら 404
- URL 形式 (`/<key>/<body>`) やルートの `/push` は `bark-server` への透過面であり、キーや本文がアクセスログに残るため自作ツールからは使わない

## パラメータ

リクエスト本文は Bark V2 互換 (`device_key(s)` の代わりに `device` を指定)。主な項目:

| キー | 内容 |
|---|---|
| `title` / `subtitle` / `body` | 通知本文 (`body` 以外は省略可) |
| `group` | 通知センターでのグルーピング単位 (ツール名を入れる) |
| `level` | `active` (既定) / `timeSensitive` (集中モード貫通) / `passive` (バナーなし) / `critical` (消音でも鳴動、`volume` 0〜10 と併用) |
| `sound` | `minuet`, `bell`, `alarm` 等 (Bark アプリ内の一覧) |
| `url` | タップ時に開く URL |
| `copy` / `autoCopy` | 通知からコピーする文字列 / 受信時の自動コピー (`"1"`) |
| `badge` | アプリアイコンのバッジ数 (整数) |
| `icon` / `image` | 画像 URL |
| `isArchive` | `"0"` で通知履歴へ残さない |

全項目と型は `GET https://bark.<host>/bark-admin/api/schema` で取得できる (正本は `bark-admin` の `src/schema/push-params.ts`)。

## 端末の管理

- **管理 UI**: `https://bark.kawaz-mbp.kawaz.jp/bark-admin/` (一覧・タグ編集・退役・テスト送信・端末追加)
- **端末の追加**: UI の「デバイス追加」でタグ (`owner`, `family` 等) と暗号化の有無を指定し招待 QR を発行する。招待は再利用可能で、端末が読み取るたびに使い切り登録トークン (有効期限 24 時間、登録済み端末の再登録は期限後も可) と端末固有の暗号化キーが発行される。案内ページは「サーバ追加 → 受信確認通知のタップ → 暗号化キーの貼り付けと確認通知タップ」の 3 段階を自動検出して誘導する。登録時は招待タグに加えて自動タグ (`name` / `os`: 端末種別 `iphone` / `ipad` / `mac` / `android` と OS、`lang`、Tailscale 利用時は `ts_user`) が付与され、名前は後から詳細画面で変更できる
- **エンドツーエンド暗号化 (AES-256-GCM)**: 暗号化キー登録済み端末へは `/bark-admin/push` が自動暗号化して送信するため送信側の対応は不要
  - 暗号化によって内容を秘匿する対象は `bark-server` と APNs である。送信側〜`bark-admin` 間は平文 (TLS 保護) で、`bark-admin` が登録簿に鍵を保持する
  - 鍵は tailnet 内の誰でも読める (`GET /bark-admin/api/devices/:id` が返す。`bark-admin` に認証はなく到達制限は tailnet のみ)。tailnet 内の他ホストから通知内容を隠す用途ではない
  - `id` を付けた通知では置換・削除制御のため `id` のみ平文で `bark-server` へ渡る。秘匿すべき値を `id` に含めない
  - 鍵と IV の形式は Bark アプリ仕様で固定されている (鍵: 英数字 32 文字・約 190 bit、IV: 送信ごとに生成する英数字 12 文字・約 71 bit)。乱数 IV が 96 bit より短いため、同一鍵で IV 衝突確率を 2⁻³² 以下に保てる上限は約 120 万通 (計算上の目安。reference の `crypto-key-management-glossary` の 2³² 回は 96 bit 乱数 IV 前提のため適用外)
- **管理 API**: `GET /bark-admin/api/devices?owner=kawaz` (JSONL)、`PATCH` / `DELETE` `/bark-admin/api/devices/:id`
- `device_id` (Bark の device key) は秘密扱いしない (tailnet 内からその端末へ通知を送れるのみ)。タグ語彙は `owner` (人) / `name` (端末) / `family` (世帯) を基本とし必要に応じて追加する

## 運用メモ

- **ファイル配置**: データ `~/.local/share/bark-admin/devices.json`、設定 `~/.config/bark-admin/config.toml` (`server_url` / `db_path`)、ログ `~/.local/state/bark-admin/server.log` および `~/.local/state/bark-server/server.log`
- **起動**: caddy-app-proxy の on-demand (`bark-admin/ondemand/bark-admin-ensure.sh` が `bark-server` も起動する)。手動起動も同じスクリプトを使う
- `bark-server` バイナリの取得は caddy-app-proxy の `just bark-fetch`
