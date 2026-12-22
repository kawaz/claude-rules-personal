# Claude Mods の隔離実験環境

普段使いの session・インストール済み plugin・常駐ツールを巻き込まずに mod を検証する手順と、付属の観測リソースをまとめる。基本構成は Claude Code 2.1.284 で検証し、個別項目は 2.1.299〜2.1.333 で実測した。

```mermaid
flowchart LR
  Term["tmux (-S 専用ソケット) / hyoui"] --> Env["env -i + CLAUDE_CONFIG_DIR + --plugin-dir"]
  Env --> CC["隔離 Claude Code (--debug)"]
  CC -->|"hooks: on('*')"| Obs["observe-mod (events / samples JSONL)"]
  CC -->|"API リクエスト"| API["実 API (--settings) または 代役 HTTP Server (ANTHROPIC_BASE_URL)"]
  CC -->|"debug log"| Dbg["CLAUDE_CONFIG_DIR/debug/sessionId.txt"]
```

## 隔離の要点

- **専用の `CLAUDE_CONFIG_DIR` を作る**（`/tmp/mods-lab/config-a` 等）: インストール済み plugin・settings の hook・session 一覧が普段の環境から切り離される。同一 config home の session 同士は SendMessage で届き合うため、送受信を試す時は 2 本目も同じ config home、届かないことを試す時は別の config home にする。
- **既定の config home を触らない**: `~/.claude` を意図的に置き換えている環境（regular file にしてある等）では、実験のためにディレクトリを作らない。
- **`env -i` で最小環境から起動する**: Claude Code 内からそのまま起動すると `CLAUDE_CODE_MESSAGING_SOCKET` / `CLAUDE_CODE_MESSAGING_TOKEN` / `CLAUDE_CODE_SESSION_ID` / `CLAUDECODE` が継承され、子の Claude Code が親 session を自身と取り違えることがある。
- **認証は起動時の `--settings` で渡す**: `apiKeyHelper` と `env.ANTHROPIC_BASE_URL` をセットで渡す（ヘルパが返す鍵は gateway 用なので `ANTHROPIC_BASE_URL` も同じ gateway を指す必要がある）。隔離 config の `settings.json` には認証情報を書かない。model 応答の中身が不要な検証は、後述の「Messages API の代役」を使えば認証なしで回せる。
- **messaging socket は隔離できない前提で扱う**: harness が作る socket は `/tmp/cc-socks/<pid>.sock` または `/tmp/cc-socks-<uid>/<pid>.sock` で、実セッションと同じ場所に並ぶ。2.1.299 の `env -i` 起動では `XDG_RUNTIME_DIR` / `CLAUDE_CODE_TMPDIR` / `TMPDIR` を作業ディレクトリへ向けても `/tmp/cc-socks-<uid>/` に作られ、`TMPDIR` と `XDG_*_HOME` を向けた別の起動では `/tmp/cc-socks/` に作られた（分岐条件は未切り分け）。pid で区別できるため実害はないが、後始末で残留確認する際はこの 2 か所を見る。hyoui を使う場合は `HYOUI_STATE_DIR` を作業ディレクトリへ向ける。
- **`--plugin-dir <mod>`**: mod をその session 限りで読み込む。
- **`--debug`**: `$CLAUDE_CONFIG_DIR/debug/<sessionId>.txt` に module の読み込み・reload・hook の所要時間が出力される。
- **モデル選択**: 安価な `--model haiku` で十分である。auto mode を試す場合は `claude-haiku-5-5` を明示する。名前に `haiku` を含む他のモデル（`claude-haiku` の alias や `claude-haiku-4-5-20251001`）は auto に入れず default（Manual）で起動する（gateway 経由、2.1.323 実測。reference の `agent-runtime/auto-mode-classifier` を参照）。

## 環境の用意

```bash
LAB=/tmp/mods-lab
mkdir -p "$LAB/config-a" "$LAB/ws" && (cd "$LAB/ws" && git init -q)
cat > "$LAB/config-a/settings.json" <<'EOF'
{
  "crossSessionInbound": "accept"
}
EOF
chmod 600 "$LAB/config-a/settings.json"
cp -R <rules リポ>/reference/claude-mods/scripts/observe-mod "$LAB/mod"
claude plugin validate "$LAB/mod"
```

`crossSessionInbound: "accept"` は別 session からの配送を確認なしで受ける設定（受信検証時のみ必要）。認証は上記の通り起動コマンドの `--settings` で渡す。

## 起動手順

対話 session は画面ダンプとキー送出が可能な端末操作ツール内で起動する（hyoui でも tmux でも動作。tmux は 2.1.299 で実測）。tmux は `-S` で専用 socket を指定し、普段の tmux server と分離する。

```bash
tmux -S /tmp/mods-lab/tmux.sock new-session -d -s mods-lab -x 160 -y 50 -c /tmp/mods-lab/ws \
  env -i HOME="$HOME" USER="$USER" PATH="$PATH" TERM=xterm-256color LANG=ja_JP.UTF-8 \
  CLAUDE_CONFIG_DIR=/tmp/mods-lab/config-a \
  MODS_LAB_DIR=/tmp/mods-lab/log \
  claude --plugin-dir /tmp/mods-lab/mod --debug --model haiku
tmux -S /tmp/mods-lab/tmux.sock capture-pane -p -t mods-lab              # 画面を確認
tmux -S /tmp/mods-lab/tmux.sock send-keys -t mods-lab -l "hello"         # 文字列を入力
tmux -S /tmp/mods-lab/tmux.sock send-keys -t mods-lab Enter              # キーを送出
```

- turn の完了待ちは、観測 mod のログに `turn.complete` 行が追記されたことで判定する。
- 新しい config home の初回起動では、テーマ選択（Enter）→ Security notes（Enter）→ workspace trust（既定選択は `No, exit` のため Down → Enter）の順にダイアログが出る。`hyoui input` で応答するとき、選択キーと Enter を同一呼び出しで送ると「No」が選ばれて終了することがあるため、`hyoui screen dump` で選択状態を確認してから Enter を送る。
- headless は同じ環境変数で `claude -p "<prompt>" --plugin-dir ... --debug --model haiku < /dev/null` を cwd で直接実行する。stdin を `/dev/null` にしないと `no stdin data received in 3s` で 3 秒待機する。

## Messages API の代役サーバー

`ANTHROPIC_BASE_URL` を手元の簡易 HTTP サーバーへ向けると、認証も実 model 応答も使わずに turn や compaction を実行でき、「model へ届いたか」を request body の文字列有無で判定できる（2.1.299 で実測した構成。first-party API への送信形式と完全一致するかは未確認）。

- **受信する request**: 起動時に来るのは `HEAD /api/hello`、`GET /v1/models?limit=1000`、`POST /v1/messages?beta=true` の 3 種。全 request body を JSONL に記録する。`/v1/models` は空の `data` を返し、`/v1/messages` は `stream: true` なら SSE（`message_start` → `content_block_start` → `content_block_delta` → `content_block_stop` → `message_delta` → `message_stop`）で固定文を返す。
- **compaction の再現**: compaction の request は最後の message の文面（`detailed summary` 等）で見分け、`<analysis>fake</analysis>\n<summary>...</summary>` 形式の文を返す（`<analysis>` なしで通るかは未確認）。自動 compact は返す `usage.input_tokens` を大きく（990000 等）設定し、`--settings '{"autoCompactEnabled":true}'` で発生させる。
- **tool 呼び出し・エラー・subagent の再現**: 1 行 1 応答の JSONL 台本を持たせ、`tool_use` block（`input_json_delta` で入力を流し `stop_reason: "tool_use"`）や HTTP エラー（`{ type: 'error', error: { type, message } }` を任意 status で返却）を返す。subagent の request は最初の message に Agent の `prompt` へ入れた合言葉があるかで見分ける。
- **起動環境変数**: `env -i` に `ANTHROPIC_BASE_URL=http://127.0.0.1:<port>` とダミーの `ANTHROPIC_API_KEY` を渡す。実測では `DISABLE_AUTOUPDATER=1` / `DISABLE_TELEMETRY=1` / `DISABLE_ERROR_REPORTING=1` も付与し、`TMPDIR` / `XDG_*_HOME` を作業ディレクトリへ向けた。API エラーを 1 回で観測するには `CLAUDE_CODE_MAX_RETRIES=0` を付ける。
- **初回ダイアログのスキップ**: 隔離 config の `.claude.json` に以下を書くと、テーマ選択・API key 確認・trust ダイアログを飛ばして対話を開始できる。
  - `hasCompletedOnboarding: true`
  - `customApiKeyResponses.approved` にダミー鍵の末尾 20 文字
  - `projects.<作業ディレクトリの realpath>` に `hasTrustDialogAccepted: true`
- **ToolSearch の挙動**: 代役 URL は first-party host でないため ToolSearch が無効になり、deferred tool も全文で載る。通常と同じ tool 構成で検証したい場合は `ENABLE_TOOL_SEARCH=true` を足す（[dollar-api.md](dollar-api.md) の `tool` 節）。
- **auto mode での制限**: auto mode では `Agent` や permission が必要な tool が classifier に回り、代役サーバーでは判定できず拒否される。tool 呼び出しを試す場合は `--permission-mode default --allowedTools Agent` 等で起動する。subagent の SubagentHandback は auto mode の subagent にしか出ない。代役サーバーでも、local classifier の request に許可を返す代役を足して auto mode を通せば出る（2.1.353 / 2.1.354 実測）
- **background Agent の出力先**: background で起動した `Agent` は `TMPDIR` を変えても `/private/tmp/claude-<uid>/<cwd を変形した名前>/<session id>/tasks/` に出力を作るため、後始末で削除する。

## 起動直後の確認

debug log に次のような行が出力されていれば読み込み成功である（実測は別名 mod でのログ形式）。

```text
[DEBUG] hooks module observe-mod@inline loaded (worker, environment 1, tier user); events: *,session.start,session.end
[DEBUG] plugin.register: observe-mod (user, observe-mod@inline), judged by core alone: admitted
```

workspace trust の承諾前は `hooks modules not loaded until workspace trust is accepted: ...` が出力され、built-in を含め module は 1 つも実行されない。

## 観測 mod（`scripts/observe-mod/`）

付属の [register.ts](scripts/observe-mod/hooks/register.ts)（`scripts/observe-mod/`）は `on('*')` で全 event を記録する最小の mod である。出力先は `MODS_LAB_DIR`（未設定時は plugin 内の `log/`）。

- `events-<sessionId>-<part>.jsonl`: 1 event 1 行（`n` = 連番、`t` = epoch ms、`ev` = event 名、`by` = 呼び出し元 `next.origin`、`keys` = `e` のキー、存在すれば `origin` / `component` / `tool`）。`fs.write` の 4 MiB 制限を避けるため約 3 MiB ごとに次の part へ切り替える。
- `samples-<sessionId>.jsonl`: event 名ごとの最初の `e`（1500 文字で切り詰め）。

実装・観測上の注意点:

- `*` hook 内では `$` に触らない（`engine.create` 時点では `$` が空のため）。書き出しは `session.start` で起動した `$.clock.every(1000)` から行う。
- 2.1.333 から `*` は `session.state`（prompt・command ごとに busy と idle）と `session.load` も捕捉する（実測）。ログ量が増えるため、不要なら hook 入口で除外する。
- `*` hook は `engine.create` を観測するのみで、`next(e)` 以外を返しても無視される（2.1.323 実測）。観測 mod を改造して noun を追加したい場合は `on('engine.create', ...)` を名前指定で別途登録する。
- `*` hook 内で `$` を `await` してからログを積むと、同一 ms に発生した event の記録順が dispatch 順と前後し得る。順序を追う場合は最初の `await` より前で連番を振る。
- 型定義では「installed plugin の `*` は telemetry event（`telemetry.log` / `telemetry.mark`）にマッチしない」とされる。user tier の `--plugin-dir` mod も同じ扱いと読める（未確認）。観測するなら `telemetry.*` を別途登録する。
- timer callback から呼んだ `$` は自 plugin の `*` hook に現れないため、フラッシュ処理の `fs.read` / `fs.write` はほぼログに混ざらない。一方、hook 内から `$` を呼ぶ処理を追加すると `by: { plugin: 'observe-mod' }` として混ざる。
- `session.start` より前に走る `ui.render` 等もバッファに溜まり、`session.start` 後の最初の flush で書き出される。
- 端末ごと kill すると最後の 1 秒分と `classic.SessionEnd` が書き出されずに終了することがある。

ログの集計例:

```bash
jq -r '[.n, .ev, (.by.plugin // ""), (.component // .tool // "")] | @tsv' /tmp/mods-lab/log/events-*-0.jsonl
jq -r '.ev' /tmp/mods-lab/log/events-*.jsonl | sort | uniq -c | sort -rn
```

区間を切り分けたい場合は、外部から印を付ける仕組み（mod が poll するファイルへ `mark` を書き込む等）を追加する。

## session の発見と peer socket への直接送信

- 同一 config home の稼働中 session 一覧: `env -i HOME="$HOME" PATH="$PATH" CLAUDE_CONFIG_DIR=/tmp/mods-lab/config-a claude agents --json`
- 起動 cwd に symlink（`/tmp` → `/private/tmp` や作業ディレクトリの symlink）や末尾 `/` が含まれていても、state file と `claude agents --json` の cwd は realpath（末尾 `/` なし）に正規化される。
- state file `sessions/<pid>.json`（`sessionId` / `messagingSocketPath` / `name` / `status` 等）は **workspace trust 承諾後に**作成され、承諾前は `claude agents --json` にも現れない。一方、peer token の key file `sessions/<pid>.<digest>.key` と UDS の listen（配置先は「隔離の要点」を参照）は承諾前から存在する。
- 付属の [uds-send.py](scripts/uds-send.py)（`scripts/uds-send.py <config_dir> <pid> <text> [--from-name NAME]`）は、state file と key file から socket パスと token を取得し、auth frame と `type: "user"` frame を 1 行ずつ送信する。受信側では `session.receive`（`origin: { kind: 'peer' }`）を通り、`UserMessage` の `props.from.name` に `--from-name` が入る。socket からの応答はない（2 秒待って 0 byte）。

## 後始末

- 起動した session を終了する（`tmux kill-session -t mods-lab` 等）。`ps` で実験用 `CLAUDE_CONFIG_DIR` を持つプロセスが残っていないことを確認する。
- 起動した session の pid に対応する socket（`/tmp/cc-socks*/<pid>.sock`）はセッション終了後に削除される。残っていれば該当プロセスがまだ生存している。
