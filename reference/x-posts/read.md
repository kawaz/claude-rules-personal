# X (Twitter) の投稿を読む

単発の投稿 1 件や数時間〜数日の話題を調べる手順。X のログインは不要。

| 目的 | 手段 | 特徴・注意点 |
|---|---|---|
| 特定投稿の原文・投稿者・メディア URL | FxTwitter (`scripts/fx.sh`) | 無料・高速・構造化 JSON。動画・画像の中身や話題検索は不可 |
| 最近の話題調査、動画・画像の中身の確認 | xAI Grok `x_search` (`scripts/x-search.sh`) | 従量課金。回答はモデル要約のため、原文照合は `fx.sh` を併用 |
| FxTwitter 失敗時のフォールバック | X 公式 oEmbed | 投稿本文 HTML のみ。メディア実体や会話全文は含まれない |

## URL 指定で原文を読む (FxTwitter)

```bash
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/fx.sh --help
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/fx.sh 'https://x.com/NASA/status/2119136607009734978'
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/fx.sh 'https://x.com/NASA/status/2119136607009734978' --json
```

- `fx.sh` は URL から数値 ID のみを抽出し `https://api.fxtwitter.com/2/status/<id>` へ GET する (URL のユーザ名には依存しない)
- 公開投稿のレスポンスはトップレベルに `code`, `status`, `thread` を持ち、`status` に `text`, `author.name`, `author.screen_name`, `created_at`, `media.all[]`, `quote`, `replying_to` が入る。`--json` で全体を表示できる
- メディアの `url` は画像・動画の直接 URL。`altText` や動画の `thumbnail_url`, `formats[]` は `--json` で確認できる。**動画 URL が取れても映像の中身は本文からは分からない**
- **スレッド・会話の取得**: 単独取得の `thread` は返信投稿でも空配列になり他人の返信も網羅しない。会話を辿る場合は `--json` の `replying_to.url` を見るか、必要な投稿 ID で `/2/thread/<id>` または `/2/conversation/<id>` を叩く

```bash
curl -fsS 'https://api.fxtwitter.com/2/thread/2119143141450428828' | jq -r '.thread[] | [.url, .text] | @tsv'
curl -fsS 'https://api.fxtwitter.com/2/conversation/2119143141450428828' | jq '{thread: [.thread[].url], replies: [.replies[].url]}'
```

- **実測 (2026-11-08)**: NASA 動画投稿 `2119136607009734978` で本文・投稿日時・`media.all[0].type: "video"`・mp4 URL・長さ 63.463 秒を取得。同会話の返信 `2119143141450428828` は `replying_to.status: "2119136825927430570"` と親 URL を返したが単独取得の `thread` は空。`/2/thread/2119143141450428828` で親〜返信の 3 件が `thread[]` に返り、`/2/conversation/2119143141450428828` で `thread[]` 3 件と `replies[]` 3 件が返った
- **制約**: `quote` には引用投稿または閲覧不可の tombstone が入る場合がある (引用ありの実データは未検証)。話題検索機能はない。非公式サービスのため仕様・提供状況が変わり得る。公式 [FxTwitter API 仕様](https://docs.fxembed.com/api/introduction) の v2 は IP あたり毎分 1000 リクエスト上限だが、本用途では連続取得しない

## 最近の話題・動画・画像の中身を調べる (Grok `x_search`)

```bash
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/x-search.sh 'X でここ24時間の Grok 4.7 について、具体的な投稿を挙げて何が話題ですか？' --unit unstable
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/x-search.sh 'この動画では何が起きていますか？ 投稿本文からの推測と区別してください' --url 'https://x.com/NASA/status/2119136607009734978' --unit unstable
bash ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/x-posts/scripts/x-search.sh '直近1週間の話題を教えて' --since 7d --model grok-4.7
```

- **経路と認証**: `--unit stable` (既定) は `http://127.0.0.1:11302/ns-personal/api.x.ai/v1/responses`、`--unit unstable` はポート `11301` へ送る。スクリプト内で `llm-gateway auth token --config ~/.config/llm-gateway/config-11302-stable.toml --ns personal --sub x-search` 相当の短命トークンを取得し表示後に破棄する (gateway が上流 xAI 認証へ差し替えるため利用者の鍵渡し不要)。依存は macOS `date`、`curl`、`jq`、`llm-gateway` (稼働済みかつ `ns personal` へ到達可能であること)
- **API 仕様 ([xAI X Search](https://docs.x.ai/developers/tools/x-search))**: Responses API で `tools: [{"type":"x_search"}]` (`grok-4.7` 例) を指定。投稿者絞り込みは `allowed_x_handles: ["NASA"]` (`@` なし、最大 20 件)、期間は `from_date` と**排他的**な `to_date` (UTC `YYYY-MM-DD`)。スクリプトの `--since 24h|7d` は日付で広めに絞り正確な時刻範囲をプロンプトへ併記する (日付・投稿者フィルタは keyword/semantic search にのみ効き thread fetch には効かない)。`--url` 指定時は `enable_image_understanding` と `enable_video_understanding` を有効化する (画像・動画は追加の image tokens 課金)。検索は `max_turns: 2` に制限している
- **応答の扱い**: 回答本文は `output[]` の `message.content[].output_text.text`、引用元は `annotations[]` (`type: "url_citation"`) に返り ([xAI citations 仕様](https://docs.x.ai/developers/tools/citations) の本文内 `[[N]](URL)` 形式もあり)、スクリプトは本文に続けて citations URL 一覧を出す。**回答はモデルの要約・解釈であり生の構造化投稿ではない**ため、原文が必要な場合は「投稿の原文をそのまま引用して投稿 URL を付けて」と指示し `fx.sh` で照合する。動画・画像の描写はツールが対象を取得できた場合に限られる
- **実測 (2026-11-08、unstable、`grok-4.7`)**:
  - 話題検索: `x_keyword_search` / `x_semantic_search` 計 7 回の tool call で 42 投稿取得、30 件の citation (`https://x.com/i/status/<id>`) が付与、`status: "completed"`
  - 動画理解: `x_thread_fetch` 1 回・`view_x_video` 2 回で 4 投稿取得・citation 1 件。約 63 秒の動画から複数時点のフレームを記述したが、音声の書き起こしは返らず発話内容は確認できなかった

### 料金の見方

- **公式単価**: [X Search](https://docs.x.ai/developers/tools/x-search) は取得投稿 1000 件あたり **$5** ($0.005/件)、ユーザプロフィール 1000 件あたり **$10** ($0.01/件)。重複取得は取得回数分計上され、thread fetch では親・引用・返信も含まれる。[grok-4.7](https://docs.x.ai/developers/models/grok-4.7) は 20 万 prompt tokens 未満で入力 $2 / MTok・出力 $6 / MTok (cached input $0.50 / MTok)、20 万以上で入力 $4 / MTok・出力 $12 / MTok。画像・動画理解は別途 image tokens を加算。見積もりには `usage.server_side_tool_usage_details.x_posts_fetched` / `x_users_fetched` と `usage.input_tokens` / `usage.input_tokens_details.cached_tokens` / `usage.output_tokens` を使う
- **実測 (2026-11-08、unstable、`grok-4.7`、`max_turns: 2`)**:
  - 話題検索: 入力 46,164 tokens (うち cached 28,032)、出力 4,486 tokens、42 投稿 → **$0.287196** (トークン $0.077196 + 投稿 $0.21、`cost_in_usd_ticks: 2871960000`)
  - 動画理解: 入力 25,908 tokens (うち cached 9,600)、出力 2,948 tokens、4 投稿 → **$0.075104** (トークン $0.055104 + 投稿 $0.02、`cost_in_usd_ticks: 751040000`)
  - 両実測とも `cost_in_usd_ticks / 10^10` が公式単価計算と厳密一致したが、**ticks の換算係数を定義した公式文書は未確認**のため、別条件へ一般化する前に公式情報を確認する

## FxTwitter が取得できないとき (oEmbed)

X 公式の [oEmbed](https://publish.twitter.com/oembed?url=https%3A%2F%2Fx.com%2Fjack%2Fstatus%2F20) を単発で試す。URL のクエリエンコードは `curl -G --data-urlencode` に任せる。

```bash
curl -fsSLG 'https://publish.twitter.com/oembed' --data-urlencode 'url=https://x.com/jack/status/20' | jq -r '.html'
```

2026-11-08 に `jack/status/20` と NASA 動画投稿で確認済み。初回は HTTP 301 を返すため `curl -L` で追うと、`html` に投稿本文と埋め込みマークアップが返る (画像・動画実体や会話全文は含まれない)。これでも取れない場合は `x-search.sh --url` で内容を確認し、原文とモデル要約を区別する。
