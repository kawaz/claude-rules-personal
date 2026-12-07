# local-translate — ローカル翻訳サーバで英文を和訳する

自作ツール・Web UI・Claude スクリプトからクラウドを使わず英文を日本語へ翻訳する手順。`kawaz/translate-server` (PLaMo 3 Translate 0.8B を llama.cpp の `llama-server` で稼働) を caddy-app-proxy が初回アクセス時に on-demand 起動する。設計詳細は `translate-server` の `docs/DESIGN.md` を参照。

## 送信

```sh
curl -sL https://translate.kawaz-mbp.kawaz.jp/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"plamo-3-translate","messages":[{"role":"user","content":"The helper reads stdin line by line."}],"chat_template_kwargs":{"target_lang":"ja","form":"plain"},"temperature":0,"max_tokens":1024}' \
  | jq -r '.choices[0].message.content'
```

- **常に FQDN 経由** (tailnet 内のみ到達可能)。`127.0.0.1:8087` 直結では on-demand 起動が効かない
- **cold start 時の 302**: サーバは常駐せず、初回アクセス時は caddy-app-proxy が起動後に同一 URL へ 302 リダイレクトする (所要 2〜7 秒)。`curl -L` または 1 回リトライで吸収する
- OpenAI 互換 API (`llama-server`) をそのまま使う。`model` は `plamo-3-translate` 固定、`temperature: 0` で決定的なため同一入力の結果を呼び出し側でキャッシュできる
- `max_tokens` には訳文長の見積もりを指定する (入出力合計上限は 32,768 トークン)
- 最大 4 並列まで同時 decode 可能。目安は 1 段落 0.2 秒、16 段落の 4 並列で 1.4 秒

## パラメータ (`chat_template_kwargs`)

モデルの chat template が解釈するオプション:

| キー | 内容 |
|---|---|
| `target_lang` | 翻訳先言語 (`ja`) |
| `source_lang` | 省略時は自動判定。英語と確定していれば `en` |
| `form` | `plain` (常体: 〜だ / 〜である) または `polite` (敬体: 〜です / 〜ます)。日本語訳のみ有効 |
| `glossary` | `[{"source":"serial","target":"直列"}]` 形式の用語集。英語のまま残す語は `source` と `target` を同一にする |
| `context` | 内容理解のヒント (分野・周辺文脈)。文体指示としては効かない |

直前の原文・訳文ペアを `messages` に `user` / `assistant` として積むと、文脈を引き継いだ一貫訳が得られる (history)。

## 入力の与え方

- **段落単位 (空行区切り) で 1 段落 1 リクエスト**が基本。並列化が効き段落ごとの逐次表示も可能。文単位に分割すれば原文と訳文の 1:1 対応が取れる (差分ハイライト等に有用)
- 数千トークンまでなら Markdown 文書丸ごと 1 リクエストでも段落の脱落・結合は起きず、見出し・表・リスト・コードブロックも維持される。ただし全文完了まで先頭 1 文字も返らない
- 日英混在のまま渡してよく、日本語のみの段落はそのまま返るため事前言語判定は不要
- バッククォート内・パス・コマンドは保持される。ただし既存の日本語文は意味を保ったまま言い換えられる場合があるため、完全に保護したい場合は文単位に分割しラテン文字を含まない文を除外する
- 英数字と和文の間に半角空白は挿入されない。必要な場合は呼び出し側で後処理する

## 起動・運用

- 起動スクリプト: `translate-server` の `bin/translate-server --port 8087` (フォアグラウンド)。モデル (0.57 GB) は `${XDG_CACHE_HOME:-~/.cache}/translate-server/` に未配置なら自動取得する
- 依存は Homebrew の `llama.cpp` のみ。初期セットアップは `just setup`、疎通確認は `just smoke`
- ログ: `${XDG_STATE_HOME:-~/.local/state}/translate-server/server.log`
- 停止: `pkill -f 'llama-server.*8087'` (次回アクセス時に Caddy が再起動する)
- ヘルスチェック: `curl -sL https://translate.kawaz-mbp.kawaz.jp/health` → `{"status":"ok"}`
