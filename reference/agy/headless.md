# agy の非対話実行 (`-p` と stream-json)

`agy` は Google の Antigravity CLI であり、同一インターフェースから Gemini や Claude 等のモデルを呼び出せる。Claude Code セッションから別モデルへ作業を委譲する際の非対話実行リファレンスである。

検証済みバージョン: 1.5.13〜1.5.15 (macOS、2026-11-21〜25)。「未確認」と明記した項目は help やドキュメント記述のみを根拠としている。

## 基本コマンド

```bash
agy -p "<依頼の本文>" --model gemini-4-carbon-high --output-format json
```

- カレントディレクトリがモデルの作業ディレクトリになる。追加ディレクトリは `--add-dir <ディレクトリ>` で複数指定できる
- プロンプト本文は引数で渡す。長文はファイルに書き `"$(cat prompt.md)"` で渡す
- 最小のプロンプトでも入力は 9,000 トークン前後になる (agy のシステムプロンプト分)
- 小さなファイル 1 つの読解・回答は 30〜40 秒で返る。数百 KB の文書全体を読んで報告書を作成する依頼は 1 回あたり 10〜50 分かかった

## モデル

`agy models` で一覧を確認できる。モデル名は `<系列>-<強さ>` の形式。

| 系列 | 名前 |
|---|---|
| Gemini 4 Neon | `gemini-4-neon-low` / `-medium` / `-high` / `-xhigh` |
| Gemini 4 Carbon | `gemini-4-carbon-low` / `-medium` / `-high` |
| Gemini 4 Argon | `gemini-4-argon-low` / `-medium` / `-high` |
| Gemini 4 Hydrogen | `gemini-4-hydrogen-low` / `-medium` / `-high` / `-xhigh` |
| Orchestrator | `gemini-pro-orchestrator` (Carbon) / `-neon` / `-argon` |
| Gemini 3.8 Flash | `gemini-3.8-flash-low` / `-medium` / `-high` |
| Claude | `claude-opus-5-5-low` 〜 `-high`、`claude-sonnet-5-5-low` 〜 `-high` |
| GPT-OSS | `gpt-oss-120b-medium` |

- `--effort` (`low|medium|high|xhigh|max`) を強さ付きモデル名と異なる強さで併用すると起動エラーになる (`conflicts with --effort=…`、終了コード 1)。有効な組み合わせは「強さ付きモデル名のみ」「同強さの `--effort` 併用」「強さなしの系列名 + `--effort` (`--model gemini-3.8-flash --effort high`)」「`--effort` のみ」。未知のモデル名や無効な effort も同形式のエラーになる
- `--model` 省略時に実際に選ばれたモデル名は出力に現れない
- 未サインイン時、`agy models` は `Please sign in to view available models` で失敗する。`-p` は端末起動だと認証入力待ちのまま 60 秒で失敗し、stream-json で標準入力が pipe の場合は約 0.2 秒で失敗する (stderr に `authentication required. Run 'antigravity' to log in`、終了コード 1)。サインインは人間が端末で引数なしの `agy` を 1 回起動して行う

## 出力形式

| `--output-format` | 内容 |
|---|---|
| `text` (既定) | 応答本文のみ |
| `json` | 単一 JSON。`conversation_id`、`status` (`SUCCESS` / `ERROR`)、`response`、`duration_seconds`、`num_turns`、`usage` (入力・出力・思考・キャッシュの各トークン)。失敗時は `error` と `finished_reason`、権限拒否ツールがあれば `denied_actions` |
| `stream-json` | 1 行 1 イベントの NDJSON。最初に `init` (作業ディレクトリ、利用可能ツール一覧、`permission_mode`)、途中で `step_update` (`text_delta` による応答断片)、各依頼終了時に `result` (`json` と同構造) |

- **`result` の `usage`・`duration_seconds`・`num_turns` は会話全体の累計** (前プロセス分も含む)。`duration_seconds` は会話開始からの経過時間。単一依頼ごとの使用量は `step_update` のうち `step_type:"agent_response"`・`state:"DONE"` の行にある `usage` を参照する
- 起動失敗時 (未サインイン、モデル名と effort の衝突等) は `init` より前に `conversation_id` が空の `"status":"ERROR"` の `result` が 1 行出力される
- 標準出力をファイルへリダイレクトしても行は step ごとに逐次書き出される。シェル 1 回 + 300 語の文章生成で約 17 KB (うち `step_update` が約 12.5 KB)

`--json-schema <JSON 文字列またはファイルパス>` を指定するとスキーマ準拠の応答になり、`result` に `structured_output` が追加される (stream-json でも各依頼の `result` に入る)。

```bash
agy -p 'Give the capital of Japan and France.' \
  --json-schema '{"type":"object","properties":{"japan":{"type":"string"},"france":{"type":"string"}},"required":["japan","france"]}' \
  --output-format json
# → "structured_output":{"france":"Paris","japan":"Tokyo"}
```

## 会話継続と stream-json のプロセスフロー

```mermaid
sequenceDiagram
    participant Caller as 呼び出し元
    participant Agy as agy (antigravity)
    participant Store as conversations/<ID>.db

    Caller->>Agy: 起動 (--input-format stream-json --output-format stream-json)
    Note over Agy: 3.5〜5 秒で init 出力 (conversation_id 確定)
    Agy-->>Caller: init (conversation_id)
    Caller->>Agy: {"event":"user","message":{"content":"依頼 1"}}
    Agy-->>Caller: step_update (text_delta / usage) ...
    Agy->>Store: 依頼ごとに会話を書き込む (中断してもロールバックされない)
    Agy-->>Caller: result (累計 usage / status)
    Caller->>Agy: {"event":"user","message":{"content":"依頼 2"}}
    alt 標準入力を閉じる
        Caller->>Agy: stdin EOF
        Agy-->>Caller: result (実行中・キュー済みの依頼を処理して正常終了)
    else 中断
        Caller->>Agy: 本体 / プロセスグループへ SIGINT/SIGTERM
        Agy-->>Caller: result (約 40 ms で interrupted、終了コード 1)
        Note over Caller,Agy: キュー済みの未開始依頼は処理されない
    end
    Note over Caller,Store: 再開時は --conversation <ID> で新プロセス起動 (同一 ID の同時オープンは厳禁)
```

### プロセスをまたいだ会話継続 (`--conversation`)

1 回目の JSON 出力に含まれる `conversation_id` を次回実行時に `--conversation <ID>` で渡すと文脈を引き継げる。`-c` / `--continue` は直前の会話を再開する。

- ID は agy 側が発行する。自前の UUID を `--conversation` に渡すと `conversation "…" not found` の警告を出し、別の ID で新規会話を始める (Claude の `--session-id` のような事前指定はできない)

### 1 プロセスへの連続投入 (`--input-format stream-json`)

```bash
agy --input-format stream-json --output-format stream-json < in.jsonl
```

`in.jsonl` は 1 行 1 依頼で次の形式をとる (`event` 欠落時は `stream input message is missing the "event" field` で終了)。

```json
{"event":"user","message":{"content":"Remember 7733. Reply only: OK"}}
{"event":"user","message":{"content":"What number did I ask you to remember? Reply only the number."}}
```

- 1 行ごとに 1 回の応答が走り、それぞれ `result` を返す。`init` は初回のみ出力され `conversation_id` も 1 つで共有される (2 回目の依頼で 7733 を回答)
- 起動オーバーヘッドが 1 回で済むため、`--conversation` で毎回起動するより高速
- ドキュメントには「現在の `result` を受け取ってから次を書く」とあるが、処理中に次の依頼を書いても agy が完了後に記述順で処理し、`result` も順に返る。`result` に依頼識別子はないため送信順で対応付ける
- 処理中も標準入力を読み進めるため、1 行 1.2 MB の依頼でも即座に書き込み完了できた
- 標準入力を閉じると、実行中およびキュー済みの残り依頼を処理してから正常終了する。親プロセスが消滅 (SIGKILL 含む) しても同様に書き切って終了する
- この形式では `-p` 本文は無視される。`--input-format stream-json` には `--output-format stream-json` が必須
- `--conversation <ID>` を併用すれば終了済みプロセスの会話を同一 ID で再開できる。再開時に `--model` を切り替えても会話は続くがキャッシュは効かなくなる
- 起動から 3.5〜5 秒で依頼送信前に `init` が出力され、`conversation_id` を応答前に取得できる
- 実行中プロセスの会話 ID は外部からも確認できる。`--conversation` なしで起動したプロセスでも、`lsof` で開いているファイル名 (`~/.gemini/antigravity-cli/conversations/<ID>.db`、`presence/<ID>.lock`) から `init` 前でも特定でき、引数と起動時刻は `ps` で参照できる

## 実行中のターンを中断する

現在のターンだけを止めてプロセスを維持する手段はない (`control_request` を送るとエラー終了する)。

- 本体プロセスまたはプロセスグループに `SIGINT` / `SIGTERM` を送ると、約 40 ms で `"status":"ERROR"`・`"finished_reason":"interrupted"` の `result` を出力し終了コード 1 で終了する。キュー済みの未開始依頼は処理されず `result` も出ない
- `exec` しないシェル経由で起動した場合、シェルの PID へ送っても本体へ届かない。プロセスグループへ送る
- 中断した会話は壊れておらず、`--conversation <ID>` で再開できる (中断前に記憶させた内容を保持し、中断されたコマンドは「中断されて出力がない」と認識していた)
- `agy` は本体 `antigravity` を `exec` するラッパシェルスクリプトである。プロセス検索時は `agy` ではなく `antigravity` で探す (`agy` で探すと外れ、シグナルが呼び出し元シェルへ飛ぶ)

## 同一会話の同時オープン禁止

agy は同一会話の二重オープンを拒否せず書き込みのマージも行わない。同じ `--conversation <ID>` を 2 プロセスで同時に開くと片方の書き込みが失われる (2026-11-25、Claude Sonnet 実測)。

- B を先に開き C を後から開いてそれぞれ別の内容を記憶させて閉じると、後から依頼した C 分だけが残った (閉じる順序を変えても同じ)。ただし初回試行では B 分だけが残ったため、どちらが残るかは不定
- 後から開いた側を依頼送信前に `SIGINT` で止めればデータ損失は起きないが、依頼送信後に止めると止めた側の書き込みが残り先に開いていた側が消える (中断してもロールバックされない)
- 1 会話 = 1 プロセスの排他制御は呼び出し側で担保する。二重起動に気づいて後から止めても、既に送信した書き込みは守れない

## キャッシュ

`usage.cache_read_tokens` がキャッシュヒット分、`input_tokens` が非キャッシュ分である (キャッシュ書き込み量と TTL は出力されない)。以下の数値は `result` 累計から前回値を引いた再開 1 回分の差分。

- agy 経由の `claude-sonnet-5-5-low` で会話終了〜再開の間隔を変えて計測 (2026-11-25): 1 分後・3 分半後は会話分までヒット (cache 約 13,300、非 cache 約 600)、6 分半後・11 分半後・21 分半後は会話分がミス (cache 約 7,700、非 cache 約 6,200)。会話キャッシュの TTL は 3 分半〜6 分半の間 (5 分前後)
- 約 7,700 トークン分はどの会話の初回でもヒットしていた (agy のシステムプロンプト等の共通部分)
- プロセスを生かし続けてもキャッシュ寿命は延びない (キャッシュはモデル提供元側にあるため)。5 分以上空くと次回は会話分をキャッシュなしで再読み込みする
- `--model` を切り替えるとキャッシュは無効になる
- TTL を変更するオプションや設定はない (help、ドキュメント、`settings.json`、バイナリ内文字列で確認)。個人アカウントでは Google サーバ経由でモデルへ渡るため TTL はサーバ側で決まる
- Gemini はキャッシュの命中が不確定。`gemini-3.8-flash-low` で同様に計測 (2026-11-25) すると初回は `cache_read_tokens` が 0、再開時は命中すると cache 約 6,900・非 cache 約 2,300、外れると cache 0・非 cache 約 9,100 だった。間隔別の結果は 2 分後・4 分後・12 分後が命中、7 分後・22 分後・42 分後が外れであり、間隔に依存する TTL は読み取れない (Gemini の暗黙キャッシュは命中保証なし)

## 失敗の見分け方

終了コードだけでは成否を判定できない。`json` / `stream-json` の `status` と標準出力の文面を合わせて確認する。

| 発生する事象 | 出力・終了コード |
|---|---|
| 権限のないツール (シェル等) を実行しようとした | `jetski: no output produced — a tool required the "command" permission …`。終了コード 0、`status` は `SUCCESS` のまま `response` が空。`denied_actions` に記録される |
| 利用枠超過 | `Individual quota reached … Resets in <時間>` と `AGY_ERROR: {…"error_code":429…}`。終了コード 3 |
| `--print-timeout` 超過 | `AGY_ERROR` に `"status":"DEADLINE_EXCEEDED"`、`"reason":"print_timeout"`。終了コード 3。途中出力は返らない |
| `--agent` に存在しない名前を指定 | `unknown agent "<名前>"`。終了コード 1 |
| 依頼した報告ファイルが未作成 | エラーは出ない。終了後に存在確認し、未作成なら標準出力を報告代わりに保存する |

- 利用枠超過時の「Resets in <時間>」は正確ではない。2 時間半弱と表示された枠が 1 時間弱で回復していた (2026-11-25 実測)。時間を置いて 1 往復で回復を確認する
- 利用枠は Gemini モデル全体で合算される。既定モデルで尽きた際に `gemini-3.8-flash-medium` も同じ残り時間で 429 になったが、`claude-sonnet-5-5-low` は通過した (2026-11-25 実測)。同一モデルへ重い依頼を 4 並列で流すと約 1 時間で尽きた
- `--print-timeout <時間>` (例: `5400s`) で 1 回のタイムアウトを指定できる。既定の 0 は無制限

## ログ

- 実行ごとに `~/.gemini/antigravity-cli/log/cli-<開始日時>.log` へ保存される。`--log-file <パス>` で出力先を変更できる
- ツール呼び出しごとに `Monitor agy_tool_safety FINISHED: triggered=…, reason="…"` が記録される。`triggered=true` は即座のブロックを意味しない (ファイル編集のたびに `reason="unsupported_tool: edit_file"` が出るが編集自体は通る)
- 作業ディレクトリ内の rule やメモリ相当ファイルを編集すると、別検査 (`sir_flash_lite`) が `Risk Signal B` (エージェントによる自己指示の編集) を記録する。これにより編集が実際に止まるかは未確認
