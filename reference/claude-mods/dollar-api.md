# Claude Mods の `$`（engine interface）

mod が engine と外界へアクセスする唯一のインターフェースである。呼び出しは `$.noun.method(...)` 形式に限られ、`claude plugin validate` が静的列挙した以外の呼び出しは実行時に拒否される。どの呼び出しも同名の op event として発火し、上位 plugin の hook が書き換え・拒否・代答できる（[capabilities-ops-classic.md](capabilities-ops-classic.md)）。ファイル・HTTP・子プロセス・時間予算の制限と外部プロセス連携パターンは [dollar-api-limits.md](dollar-api-limits.md) を参照。

本稿の根拠バージョン:
- 基本仕様: Claude Code 2.1.299 型定義（`CoreEngineInterface`）、公式 built-in mod、実機観測
- 2.1.321 追記: `tool.call` / `mcp.call` の permission 挙動
- 2.1.333 追記: `session.info` / `session.load` / `session.messages`（`name` / `id`）/ `session.append`（`name` / `data`）/ `prompt.submit`（`wait` / `consent`）/ `tool.register`（traits / `dispose`）/ `tool.run`（`content` / `isEnd`）
- 2.1.336 追記: `process.open` 系 6 動詞および表中の 2.1.336 明記メソッド
- 2.1.337 追記: pane 描画要素（`overflowY`、card の `Button`、`Progress`、`Markdown` の path）
- 2.1.339 追記: `model.complete` / `model.stream` の messages・`tools`・`from`、`model.fork` の tool 呼び出し（型定義・代役 API の body・実 API 5 本）
- 2.1.346 追記: `session.repo()` の `remote` の扱い、`overflowY` の scrollbar（型定義のみ）

## noun とメソッド一覧

| noun | メソッド | 要点 |
|---|---|---|
| `plugin` | `name`, `root` | `root` は plugin ディレクトリ（同梱ファイルは `${$.plugin.root}/...`） |
| `ui` | `log`, `toast`, `status`, `notify`, `cancelNotify`, `notice`, `ask`, `open` / `close` / `panes`, `place`, `render`, `resolve`, `invalidate`, `blit`, `scroll`, `focus`, `copy`, `selection`, `view` | 後述の「ui」節を参照 |
| `theme` | `set`, `clear` | session の theme（背景 scene・色・グラデーション・vector 地、`colors`、desktop の `sound` / `style`）。描画するのは desktop / mobile client のみで、端末と `-p` の実測（2.1.336）は `{ isDrawn: false, requestId: 'theme', reason: 'no attached desktop or mobile client draws themes yet; the theme stands and draws when one attaches' }`。`clear` は誰が置いた theme でも消す（型定義では人の操作でのみ呼ぶよう指示） |
| `model` | `complete`, `stream`, `fork`, `classify` | session の client と credential で 1 回の completion を実行（後述の「model」節） |
| `audio` | `play`, `speak` | `play({ asset })` は plugin 同梱音声（macOS は `afplay`、他 OS 端末は鳴らない）、`{ url }` / `{ base64, mime }` も可。clip は queue されず重なる。`speak` は OS 合成音声（macOS は `say`）で発話同士は queue される |
| `mcp` | `call`, `connect` | `call(server, tool, args, options?)` は接続中 MCP server の tool を呼ぶ（permission 扱いは `tool.call` と同じく内部で `mcp__<server>__<tool>` として判定）。2.1.353 から: `{ asApp: true }` で app 専用の tool（`_meta.ui.visibility: ["app"]`）を呼べる（その tool は `$.tool.list` に無く、`$.tool.check` は `deny`）。結果は `content` / `isError` に加えて `structuredContent`・`serverContent`（server の block、bytes 抜き）・`_meta`（`anthropic/` `claude/` の key は除く）を持ち、長い結果も丸ごと返る。ただし結果を書き換えうる hook（`mcp.call` の hook 等）がある時は model 用の copy になり、これらの欄は無く長い結果はファイル保存の text になる（2.1.353 実測。2.1.352 は `content` / `isError` だけ、長い結果はファイル保存）。`connect(server)` は自 plugin の manifest に記載した server へ接続し `{ isConnected: true, server }` または `{ isConnected: false, reason, message }`（`unlisted` / `unapproved` / `disabled` / `policy` / `auth` / `failed`）を返す。manifest 記載 server は session 開始時に接続済みのため、利用を絞る場合は `tool.check` で拒否する |
| `session` | `messages`, `info`, `cwd`, `root`, `model`, `turns`, `id`, `repo`, `surfaces`, `usage`, `version`, `machine`, `redact`, `waitUntil`, `compact`, `load`, `send`, `append`, `authorize`, `identity` | 後述の「session」節を参照。`surface` は deprecated（`surfaces()[0]`） |
| `turn` | `abort` | `abort({ turnId })` は main loop の実行中 turn を中断マーカーなしで停止する（`turn.start` で受けた id）。別 turn の id は reject |
| `prompt` | `submit`, `read`, `media`, `fill`, `paint`, `suggest`, `compose` | `submit` は自前 turn（idle 待機。`wait: false` と `consent` は後述）。`compose(facts?)` は system prompt 節を組んで返す（未送信）。`media` は後述の managed 専用 API。`read` / `fill` / `suggest` は [prompt-injection.md](prompt-injection.md)。`paint({ text, decorations })` は自 plugin 装飾のみ draft へ適用（text・caret・undo・`prompt.change` / `prompt.edit` は不発）。`text` が現 draft と一致しないと `{ isPainted: false, text, cursor }`（2.1.336 実測: `text` 欠如は `takes { text } (a string, the draft the runs were computed for)` で reject、空 draft は `isPainted: false`） |
| `tool` | `list`, `call`, `check`, `register` | `call` は permission 判定を通るがダイアログを出さない（2.1.321 実測）: allow・mode 由来の ask・user / project / local settings の ask rule は確認なしで実行し（`-p`・`dontAsk` 含む）、その他の ask（`--settings` の ask rule 等）は `this call needs a person's approval, and a mod's own call can't ask for it.` で拒否、deny rule は有効。auto mode の classifier は通らない（`Skipping auto mode classifier for Bash: called by plugin ...`）。`check` が `ask` でも `call` は通り得る。`check` は判定問い合わせのみ（ダイアログ・PreToolUse・classifier なし）。`register({ name, description, inputSchema?, isDeferred?, ...traits })` は次 prompt から `mcp__<plugin>__<name>` を追加。`isDeferred: false` で schema を最初から prompt の tool 一覧に載せ、`true` / 省略は ToolSearch の後ろ（`session.start` で session が bind されるまで reject。詳細は後述の「tool」節） |
| `command` | `list`, `run`, `register` | `register({ name, description, argumentHint?, immediate? })` で `/name` を追加（built-in 名は拒否）。戻り値の `dispose()` で削除（2.1.333 実測: 削除後は `$.command.list()` から消え実行すると `Unknown command`。`Object.keys` は `command` のみだが `dispose` 関数を持つ）。`immediate: true` は turn 途中でも即実行。応答は `command.run` hook、`run` は idle 後に実行 |
| `config` | `list`, `set` | `/config` 項目（built-in と各 plugin の `userConfig`）。trusted source 管理項目・専用ダイアログ専用項目は `{ deny }` |
| `telemetry` | `log`, `mark` | first-party analytics 行と operator 設定 collector への record。first-party 行を queue するのは built-in `telemetry` で built-in / engine 以外の呼び出し元は拒否。collector へも engine 発のみ届く。hook 自体はどの plugin も可能 |
| `agent` | `spawn`, `call`, `list`, `limits`, `register` | `spawn({ prompt, description?, subagentType?, model?, name?, cwd? })` は background 起動し `{ model, agentId }` を返す（結果は `turn.complete`）。`list()` は subagent・teammate 一覧（`id` / `teammateId?` / `type` / `status` / `parentId?` / `spawnedBy?` / `name?`。fork skill は含み workflow agent は含まない。teammate は終了時〜数秒後、subagent はそれより後に消える。実測: 終了 1 秒後も `status: 'completed'` で残存。`id` は `e.agentId`・Agent tool 結果と同一）。`register(spec)` は `<plugin>:<name>` agent 型を次 turn から追加（`tools` / `disallowedTools` / `model` / `effort` / `permissionMode` / `mcpServers` / `hooks` / `maxTurns` / `skills` / `initialPrompt` / `memory` / `background` / `omitClaudeMd` / `isolation` 等）。`call({ tool, input, agentId? }, { signal? })`（2.1.336 型定義・実機）は対象 agent（省略時 main）自身の call として `tool.call`・permission ダイアログ・classifier（`tool.judge`）を通して実行し `{ result, text, context? }` または `{ deny }` を返す（会話へは非追記。実測 2.1.336: `-p` auto の `turn.complete` から Read・`echo` Bash 成功、対話 default で cwd 外 Read は許可ダイアログが出て No で `{ deny: "The user doesn't want to proceed with this tool use. ..." }`、cwd 内 Read と `echo` は確認なし、`session.start` 内 `-p` は `$.agent.call is not available in this mode: no session is bound in this process ...` で reject）。`limits()` は `{ concurrent, depth, isBackgroundEnabled }`（2.1.336 実測: `{ concurrent: 20, depth: 3, isBackgroundEnabled: true }`） |
| `fs` | `read`, `write`, `remove`, `rename`, `copy`, `list`, `exists`, `stat`, `ancestors` | 相対パスは session cwd 基準、UTF-8。`read(path, { as: 'bytes' })` は `{ base64 }`。`list` は `{ name, kind, size, mtimeMs, isLink }`（symlink は `other` + `isLink`）。`stat(path, { resolve: true })` は `realPath` を返す（guard は `realPath` で root 配下 allow-list 判定）。`ancestors({ names, of?, below? })` は CLAUDE.md と同様に祖先ディレクトリの指定ファイルを root 順で返す（`{ dir, name, content, parts }`、`@include` 込み）。`remove(path, { ifVersion? })` はファイル・link・空 directory 1 件を削除（不在は `ENOENT` で reject）。`rename(from, to)` は通常ファイル 1 件を移動し `to` 側ディレクトリを作成、`copy(from, to)` は通常ファイルを mtime ごと複製（2.1.336 実機確認済み） |
| `store` | `get`, `set`, `delete`, `keys` | plugin 専用 KV。session と reload を跨ぎ、値は JSON（保存先は後述、4 MiB 制限は [dollar-api-limits.md](dollar-api-limits.md)） |
| `state` | `get`, `set` | host 保持の session 状態（reload を跨ぐ。寿命は [practices.md](practices.md)）。key は `types/index.d.ts` の `PluginState` 宣言が必須（[overview.md](overview.md)）。`get` は `{ value, version }`、`set(ref, value, { ifVersion })` は `{ isSet, version }`。描画中の `get` は購読となり `set` で再描画。読み取りは任意 plugin、書き込みは所有 plugin のみ。描画中の `set` は拒否（`onPress` 等から書く） |
| `clock` | `now`, `sleep`, `after`, `every` | `after` / `every` は `cancel()` を返し reload で停止。`sleep(ms, { signal: next.signal })` で dispatch と同時に中断できる |
| `http` | `fetch`, `stream` | host 経由。`init` は `{ method, headers, body, auth, socketPath }`。制限と `stream` の詳細は [dollar-api-limits.md](dollar-api-limits.md) |
| `process` | `run`, `spawn`, `open`, `send`, `end`, `read`, `signal`, `close`, `hookEnv` | host 上でユーザー権限のコマンドを argv で実行（shell なし、CLI session のみ）。`hookEnv()` は command hook が受け取る環境変数（2.1.336 実測の key: `CLAUDECODE`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_CHILD_SESSION`, `CLAUDE_CODE_SESSION_ATTENDED`, `CLAUDE_PID`, `CLAUDE_CODE_CHILD_NOTES_DIR`, `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT`, `CLAUDE_PLUGIN_DATA`）を返す（`run` / `spawn` 自体は自動付与しない）。`open` 系の詳細は [dollar-api-limits.md](dollar-api-limits.md) |
| `settings` | `read` | マージ済み設定または単一 source（`{ source: 'user' | 'project' | 'local' | 'flag' | 'policy' }`）。読取専用。`env` や helper コマンド含め全 key が渡る。`~/.claude.json` と OAuth は対象外 |
| `env` | `get`, `set` | プロセス環境変数。`set` は以降に起動する Bash / MCP / `process.run` の子へ継承。`undefined` で unset |
| `vcs` | `detect`, `diff`, `isolate`, `list`, `status`, `release` | 同名の engine event を発火（[events.md](events.md)）。実測（2.1.336、git workspace）: `detect({ path: '.' })` は `{ vcs: 'git', root, mainRoot, revision, branch, defaultBranch, remote }`、`list` は `[]`、`status({ path })` は `{ changes, unpublished, revision }`、`diff({ path, vcs: 'git', base: 'head' })` は `{ base: 'HEAD', files }`、`isolate({ name, from, for: 'session', base: 'head' })` は `<from>/.claude/worktrees/<name>` に branch `worktree-<name>` を作成し `{ path, vcs, revision, branch }`、`release({ path, name, vcs, isDiscard: false, reason })` は `{ isReleased: true }`。`isolate` は HEAD の無い repo・trust 前では `{ deny }`（型定義） |
| `wasm` | `compile` | WebAssembly バイナリを `WebAssembly.Module` へコンパイル。`source` は plugin 内 `.wasm` の文字列リテラルか実行時 bytes（64 MiB 上限）。これを呼ぶ module のみに `WebAssembly` global が存在（2.1.336 実測: 空 module 8 byte で `[object WebAssembly.Module]`） |

**独自 noun の追加**: plugin は `on('engine.create', ...)` で名前指定 hook し、`const { ...beneath } = await next(e)` で受けて最終文で `return { ...beneath, <noun>: ... }` を返すことで `$` に独自 noun を追加できる（validate が受け付ける唯一の形式。`*` / `engine.*` で返した noun は無視される。2.1.323 実測）。他 plugin の noun 置換は読み込み失敗、`user` tier で core noun（`clock` / `process` 等）を置換・差し止めすると module ごと除外される（詳細は [capabilities.md](capabilities.md) の `engine.create` 行、型契約の書き方は [develop.md](develop.md) を参照）。追加 method の本体は空でもよく、呼び出しは `undefined` を返す。

## 主要 noun の詳細

### `ui`

- **`log(text, { to })`**: transcript に dim の 1 行を表示（model には送らない）。`{ to: 'debug' }` は debug log のみ（実測: session id 等は `[REDACTED]` に置換）。端末は先頭 2000 字、remote surface と debug log は 10000 字まで。`-p` / SDK host には `ui_log` で届く。
- **`toast(text, { timeoutMs })`**: transcript 右上に plugin toast を積む（既定 4000ms）。組織 mod の toast が優先される。
- **`status(text)`**: plugin ごとに 1 行を prompt 下へ固定表示（`undefined` で消去）。
- **`notify(text, { title })` / `cancelNotify(key)`**: ユーザーの `preferredNotifChannel` で OS 通知を出す（先にユーザーの `Notification` hook が `plugin_notification` として走る）。結果は `{ isSent: true, channel }`（`iterm2` / `iterm2_with_bell` / `kitty` / `ghostty` / `terminal_bell`）または `{ isSent: false, reason }`（`disabled` / `no-channel` / `no-surface` / `refused`）。頻度制限なし。`cancelNotify(key)` は自 plugin の通知を `key` で取り消す（2.1.336 実測: 未送信 key は `{ isSent: false }`）。
- **`notice(tool_use_id, text)`**: 該当 tool call の開いているダイアログ下に 1 行追加（call 解決で消去）。
- **`ask(question, options)`**: AskUserQuestion ダイアログで人に質問する（[dialogs.md](dialogs.md)）。
- **`open({ id, title?, focus?, closeOnEscape?, holdToasts?, rows?, columns? })` / `close({ id })` / `panes()`**: plugin が描く pane（`ui.render` の `Pane`）。人の操作（command・prompt・press）から開く場合は端末幅を問わず配置され、それ以外は 144 桁（一度人が開いた id は 110 桁）以上から配置。配置不可の間は `{ isPlaced: false, reason }` で描画せず待機。`-p` / VS Code 等描画 surface が無い環境でも `isPlaced: false`。
- **`selection()` / `copy({ text, surface? })`**: `selection()` は fullscreen で最後に選択された文字列と、1 行に収まれば該当 transcript 行の `requestId` を返す（無ければ `undefined`）。`copy` は clipboard へ書き込み `{ isCopied }` または `{ isCopied: false, reason }`（`no-surface` / `no-clipboard` / `refused`）。
- **`resolve(e)`**: `ui.render` の `e` に対応する surface の要素表を取得（`const { Box, Text } = $.ui.resolve(e)`、dispatch ではなく読み取り）。端末要素は `Box` / `Text` / `Button` / `Input` / `Select` / `Link` / `Code` / `Markdown` / `Progress` / `Client` / `Raster` / `Image`（`Raster` は端末専用、`Image` は全 surface 対応で desktop は `png` / `rgba` 静止画、VS Code・mobile は `alt` 表示。型定義）。`Text` は `size` / `weight` / `mono` / `tabular`（`bold` は deprecated）、`Box` 余白は数値か `xs`〜`xl`。溢れ制御は `Text` の `maxLines`・`wrap`（`'wrap'` / `'clip'` / `'truncate-end'` 等）および `Box` の `overflowX="scroll"`（`wrap="clip"` と `overflowX` は 2.1.326 以降の型定義、それ以前は TS2322。2.1.326 validate 確認、描画未確認）。
- **`invalidate(event)`**: キャッシュ済み結果を破棄して再問い合わせする。`ui.render` は再描画（1 秒 10 回まで、端末で表示中の pane・展開 band・prompt hint は 30 回）、他は `prompt.section` / `prompt.context` / `prompt.attachment` / `tool.describe` / `command.describe` / `config.describe`。変化があれば次 turn で prompt cache が再構築される。プロセス終了でリセットされるため resume 後も必要なら `session.start` で再実行する。
- **`blit` / `scroll` / `focus`**: `Raster` / `Image` の再描画なし差し替え（端末専用、他 surface は `{ deny }`）、site スクロール、focus ring 移動。
- **`place({ id })`**: transcript 末尾に 1 行配置し `ui.render` の `Placed`（`e.props.id` / `e.props.plugin`）で描画する。表示専用で model・transcript ファイルには入らず `--resume` でも戻らない（2.1.336 実測: 対話は `{ isPlaced: true, requestId }`、`-p` は `{ isPlaced: false, reason: 'no conversation to place a row in' }`）。
- **`render({ plugin, component, props })`**: `ui.render` hook 内で他 plugin の component を自 tree 内に描画する（`ui.render` hook 外・描画 settle 後は reject。型定義）。
- **`view({ agentId? })`**: 指定 agent の transcript を main view へ切り替える（`{}` で main へ復帰）。人の操作（press・pick・prompt・command）への応答内のみ有効（2.1.336 実測: 対話 `/command` hook から `{}`、`session.start` から `{ deny: 'not person-initiated' }`、`-p` は `{ deny: 'no main view here' }`）。

### pane の描画（2.1.337 の新要素・挙動）

`$.ui.open` で開いた pane（`ui.render` の `Pane`）の要素挙動。2.1.337 と 2.1.336 を tmux fullscreen（pane は dock）で比較実測した結果である。これらを使う mod は `engines: { "claude-code": ">=2.1.337" }` を明記する（2.1.336 では描画時に拒否され pane が空になり、`any` で書いた module は validate をすり抜ける）。

- **`Box` の `overflowY="scroll"`（2.1.337 から）**: pane 内でその Box のみスクロールし、上下の header や `Input` を固定できる。高さ未指定・横に要素を置かない・残りを pane より短くする・tree 内 1 つまで（型定義）。溢れ中は Box 下に `↓ 24 more` / `↑ 22 more · ↓ 2 more` が表示され、ホイール・page キーで移動し `ui.scroll` もその Box の行数を数える（2.1.337 実測、dock・classic inline 双方）。2.1.336 は `Box prop "overflowY" is not allowed` で hook ごとスキップ。 2.1.346 から、Box に右 padding があれば hover 中にそこへ scrollbar が出る（型定義）。
- **card の `Button`（2.1.337 から）**: 子に非 interactive な `Box` / `Image` / `Svg` を持つ Button は card になり、子を block として積む。`label` 省略時は子の text と `alt` が名前になる。端末では括弧を描かず左に 1 桁確保し、focus / pointer 時に `┃` を描く。スクロール Box や `position: "absolute"` Box は子に置けない（型定義）。実測（2.1.337）: Tab + Enter とクリックで `ui.press` が発火。2.1.336 は要素生成時に `JSX element <Button key="..."> holds strings and Text, not <Box>` を throw。
- **`Progress` の running 表示（2.1.337 から）**: `value` 省略時、pane では spinner と label を描画し `color` が両方に適用される（2.1.336 は `<label> Running…` 文字列）。band（`AbovePrompt`）は 2.1.337 でも `Running…` のまま（実測）。
- **`Markdown` 内の path クリック（2.1.337 から）**: fullscreen でクリックすると pane の位置にファイル表示（`← back` で復帰）が開く。実測で開いたのは `src/a.ts:3`（該当行に印）、code span の `` `hello.txt` ``、絶対 path。地の文の `hello.txt`、`./src/b.ts`、`[...](file://...)` リンクは開かなかった。`onLinkPress` 付き Markdown でも path クリックは `ui.press` にならない（実測 2.1.337。通常返信内の path も同じ挙動。判定規則の厳密仕様は未確認）。
- **tab とスクロール位置（2.1.337 から）**: pane が 2 つ以上で tab 行が出現し、溢れた tab は `+6 more` と表示、tab 切り替え復帰後もスクロール位置を保持する（2.1.336 は途中切れかつ先頭復帰）。text field に focus 中の PageUp / PageDown も pane を動かす（2.1.336 は transcript の `scroll:pageUp`）。
- **`Input` の折り返し**: 端末で site 幅（幅指定 Box 内はその幅）で折り返し、scrolling Box 付き pane では 1 行入力が pane 行数の 1/3 まで（型定義）。

### `model`

- **`complete({ model, prompt, system?, tools?, from?, maxTokens?, effort?, schema?, thinking?, timeoutMs? }, { signal? })`**: session の client で 1 回の completion。`prompt` / `system` は文字列または `{ text, cache?: true }` block 列で、`cache: true` の block までを prompt cache に載せる。`maxTokens` 既定 1024（上限は model 出力上限と 64000 の小さい方）。結果は `{ isAnswered: true, text, usage, model, content? }` または `{ isAnswered: false, reason }`（`api-error` + `status` / `error`、`empty-reply`、`aborted`）。provider 側エラーでは reject しない。
  - **messages と `tools`（2.1.339 から）**: `prompt` に `ApiMessage[]`（`{ role, content }`、先頭と末尾は user）を渡すと messages のまま送られ、block の `cache_control` も残る。`tools: [{ name, description, inputSchema }]` は `input_schema` に直して送られ、文字列 `prompt` と併用すると text block 1 つの user message になる。tool は何も走らず、応答の block は `content` で返る（tool_use だけの応答は `text: ""`）。続けるには `content` を assistant message、自前の結果を `tool_result` の user message にして呼び直す。先頭が assistant の messages は `model.complete: takes messages that are { role, content }, the first and the last a user's, 3.5 MiB at most, with media inline and not by URL or file id (host check)` で reject（2.1.339 実測、代役 API の body）。2.1.337 は messages を `takes { model, prompt }, the prompt a string or a list of blocks ...` で reject し、文字列 `prompt` の `tools` は黙って落とすので、使う mod は `engines: { "claude-code": ">=2.1.339" }` を書く
  - **`from`（2.1.339 から）**: 会話の最後の request の続きとして `prompt` を送る（`model` は省略可で、省くと会話の model）。`from: {}` は main、`{ agentId }` はその subagent の会話。送られる body は会話の最後の request（system・tools・thinking・`output_config`・`max_tokens` も同じ）にその応答と `prompt` の user message を足したもので、`$.model.fork` と同じ。cache の印は応答の assistant message に付き、`prompt` の `cache: true` は消える。`model` / `system` を渡すとそこだけ差し替わる（会話の cache は外れる）。`tools` / `schema` / `thinking` との併用は `takes from as { agentId?, upTo? }, and no tools, schema, or thinking with it (host check)` で reject。model が tool を呼ぶと 1 本で終わり `content` に `tool_use` が返る（何も走らない。fork は代わりに `A model fork cannot use tools` を返して続ける）。`{ upTo: <uuid> }`（`$.session.messages({ last })` の行の `uuid`）は messages をその行までに切り、`prompt` をその user message の末尾の text block として足す。この時 messages に cache の印は付かない。無い `uuid` は `nothing to read: no such row in its last request, or none to keep`、request を持たない agent は `nothing to read: no request of that conversation is held` で reject。実 API（haiku）では 2 回目以降の `from: {}` と fork が会話の prefix 全体を cache から読み、`upTo` は system と tools の分だけを読んだ（2.1.339 実測）。2.1.337 は `from` を黙って無視し、`model` 付きなら会話の無い単発の completion になる
- **`stream(request, { signal? })`**: `complete` 結果を text 断片で stream し、末尾に `complete` と同じ結果（`.result` にも格納）。`complete` と同じ request（messages・`tools`・`from`）を取る。hook には `model.complete` で発火し、1 つでも hook があると text は 1 片にまとまる（型定義。実測 2.1.339: `*` hook 存在下で `from` は `[{ text }]` の 1 片、tool_use だけの応答は 0 片で `.result.content` に `tool_use`）。
- **`fork({ prompt, effort? }, { signal? })`**: main thread の直近 request（model・system prompt・tools・messages）にその応答と `prompt` を足した completion（prefix が cache ヒット）。model が tool を呼ぶと `A model fork cannot use tools` の `tool_result` を返して続け、結果の `usage` は全 completion の合計（2.1.339 実測。`text` は型定義では error でない応答の text を改行でつないだもの）。初回応答前と `/clear` 後は `reason: 'nothing-to-fork'`。
- **`classify(text, labels, { model? })`**: `labels` から 1 つを選択させる。該当なしは `undefined`。

### `session`

- **`messages({ agentId?, as? })`**: transcript を最新 4096 件まで取得。既定は `{ role, text, toolUses }`、`{ as: 'api' }` で Messages API 形式（`{ role, content }`）。`agentId` で subagent / fork / 同プロセス teammate の会話を取得（不可時は `{ deny }`）。
  - **`{ name }`**: plugin が `append` で名前を付けた行のみ `{ role: 'user', text, uuid, name, data }` で取得（`as` と併用不可）。実測（2.1.333）: 同名 2 回追加なら 2 行、空 content の notice も 1 行で返り、`/clear` 後は新 session の行のみ。
  - **`{ id }`**: 指定 session の最終 compaction 以降の全行を `handle` 付きで取得。稼働中 session でも同 project の過去 session でも取得可能（別 session は端末 session のみ、呼び出し元 module の `$.fs.read` 扱い）。実測（2.1.333）: 自 id で全 15〜19 行に `handle`、`/clear` 前 id で compaction 後 5 行（先頭は `This session is being continued ...`）、不在 id は `{ deny: 'session <id> is not read: none is saved for this project, or a $.fs.read of its transcript was refused or changed' }`。
- **`info()`**: `{ transcriptPath, platform, isHosted, isScreenReader, isWorkspaceRemote, state? }`（2.1.333 実測キー）。`state` は `session.state` と同じ `{ status, waitingFor? }` で、hosted server や未確定時は省略（[events.md](events.md)）。
- **`load({ id?, messages? })`**: turn 間に会話を差し替える（`session.load` event を経由し `/resume`・`/clear`・`/branch`・rewind と同一規則）。`{ id }` で resume、`{ messages: [] }` で clear、`{ messages }` で branch、両方で rewind。`{ id }` または hook 拒否の `{ skip }` で resolve し、turn / ダイアログ中・端末外・bind 不可行では変更せず reject（型定義。実測 2.1.333: command hook 返却後に `messages({ id: 自分 })` の行をそのまま渡すと branch となり新 id で resolve）。
- **`usage({ breakdown?, columns? })`**: `{ startedAt, context, rateLimits, cost }`（status line と同値）。`breakdown: 'full'` は `/context` と同じ token-count API で集計、`'summary'` はローカル見積り。
- **`version()`**: `{ version, base?, builtAt? }`。
- **`machine()`**: `{ sysname, release, machine, packageManagers, runtimes }`（`uname -s/-r/-m` と PATH 上の npm / yarn / pnpm / bun / deno / node。外部プログラムは実行しない。hosted では reject し得る。2.1.336 実測）。
- **`redact(text)`**: engine のログ用規則で credential を `[REDACTED]` にマスク（10 万字まで。個人情報は対象外。2.1.336 実測: `api_key=sk-ant-...`・`password: ...`・`ghp_...` が置換され通常語は維持）。
- **`waitUntil(work, { label? })`**: headless（`-p`・入力終了後 SDK）の終了を `work` settle まで最大 30 秒待機させる（全 plugin 合計、その後 `session.end`）。対話の終了・中断は待たない。最終 turn の hook 返却前に呼ぶ（2.1.336 `-p` 実測: `turn.complete` で 2 秒処理を渡すとファイル書き出し 40 ms 後に `session.end`）。
- **`repo()`**: git リポジトリの root と origin remote（リポ外は `null`）。2.1.346 から `remote` は credentials・query・fragment を除いた URL で、origin が無い時と URL が password を見せうる時は `null`。`vcs.detect` hook の答えは URL でないことがある（型定義）。
- **`compact({ instructions? })`**: `/compact` 相当。turn 実行中は reject、hook 拒否で `{ skip }`。
- **`append({ message: { type: 'user' | 'system', content, name?, data? }, agentId? })`**: 会話に行を追加する。`user` は人に打鍵として見えず model が読む行、`system` は model が読まない notice。`content` は text block のみ（notice は 1 つ）。door は `note`、上位 plugin 拒否時は `{ deny }` で保存されない。
  - **`name` と `data`（2.1.333 から）**: `name` は `<plugin名>.<小文字始まりの英数字64字まで>`（例: `notes.recap`）の文字列リテラル必須（validate が `rows named:` へ列挙し、自 plugin プレフィックス外は `$.session.append names a row other.mark, which is not under this plugin's name` で失敗）。`data` は JSON 値（10 万字・2 万値・32 階層まで。transcript に残り model が tool で読めるため秘密は置かない）。名前付き行は `content: []` も許容され即座に空 notice として記録される。text ありの名前付き行は端末で `ui.render`（`{ plugin, component: <名前後半> }`, props `{ text, data? }`）により描画され、hook 無しなら 1 行目を dim 表示（型定義）。実測（2.1.333）: 名前付き `user` 行は次 request 先頭の user message に載り端末にも 1 行目が出力、door は `note`（`e.message` に `name` / `data` が載る）。2.1.332 は `name` / `data` を黙って落とし、`content: []` は `refused: a notice that is not one text block` で reject。
  - **request 内位置と載らないタイミング（代役 API 実測、[lab-setup.md](lab-setup.md)。first-party API との同一性は未確認）**: `user` 行は transcript に `isMeta: true` で残り、次 request で人の prompt と同じ user message（context block 後・prompt 前）に入る（起動・resume・`/clear`・compact 後の初回 prompt で確認。main の tool loop 途中は未確認）。一方、compaction chain 内（`session.compact` / `classic.PostCompact` after、`classic.SessionStart (compact)`）での追加は `compact_boundary` 前に書かれ compact 後に消滅する。`turn.start` 内での追加はその turn の初回 request に間に合わず、次 request で前 user message 末尾へ差し込まれる（prefix 変更で prompt cache 切断）。`-p` 起動時の `classic.SessionStart` 内では `refused: this session keeps no conversation to append to` で reject。
  - **`agentId` 指定（実測）**: 実行中 subagent の次 request で直前 `tool_result` と同じ user message 末尾の text block として載り、main には載らない。終了済み subagent と存在しない id はどちらも `refused: no running loop is <agentId>` で reject（文言での区別不可）。
- **`authorize()`**: session の Anthropic credential を host 内に保持したまま opaque handle（`{ handle, kind: 'bearer' | 'api-key' }`、first-party credential 不在時は `null`）を返す。`$.http.fetch(url, { auth: handle })` で first-party host のみ認証ヘッダを自動付与する。

### `$.session.send`

- `to` には名前・agent id・受信時の `from` アドレス、または `{ sessionId }` / `{ agentId }` を指定する。model の SendMessage と同一経路で配送され `session.send` event を通る（自 plugin の hook は通らない）。
- 戻り値は `{ isDelivered, reason? }`。`isDelivered` は相手の queue / inbox への投入を意味し、既読は意味しない（hook の返却値と model への見え方は [capabilities.md](capabilities.md) の `session.send` 行を参照）。
- 配送範囲は同一 `CLAUDE_CONFIG_DIR` 内の session に限られる。別 config home の session には `$.session.send` も SendMessage も届かない（実測: `no live session on this machine has id ...` / `No agent named '...' is reachable.`）。
- 受信側では `session.receive` の `origin` が `{ kind: 'peer', plugin: '<送信元 plugin>' }` になる（`plugin` は自己申告）。

### `$.prompt.submit` の `wait` と `consent`

型定義（2.1.333）:
- **`wait: false`**: 実行中 main turn の、現在実行中 tool call の直後に差し込む（既定・`true` は idle 待機）。処理は中断せず、次の turn 待ちになる場合もある。`asUser: true` でも人の言葉扱いにはならない。投入時点で resolve し、`consent` とは併用不可。
- **`consent: '<人の操作を表す言葉>'`**: 人が自 plugin 要素を押下・選択した、自 plugin の `/command` を人が打った（`command.run` hook 返却前）、`$.ui.ask` に端末で答えた（10 秒以内）、`$.ui.open` の pane を人の press で閉じた、のいずれかの文脈内で呼ぶと、その prompt の turn は「人が始めた turn」として扱われる（途中に Stop・clear・resume・branch・rewind が挟まると無効。1 操作 1 回、ローカル端末のみ。文言 1〜4096 字は保存されず hook・model にも渡らない）。このとき `prompt.submit` や関連 `$` 呼び出しの `next.origin` に `isByPerson: true` が付く（[overview.md](overview.md)）。

実測（2.1.333、代役 API・対話と `-p`）:
- `tool.run` hook 内から `$.prompt.submit({ text, wait: false })` を呼ぶと 18〜34 ms で resolve し、同 turn の次 request に role `system` の message（`The <plugin> plugin sent a message while you were working:\n<text>\n\nThis is how Claude Code surfaces prompts a plugin submits mid-turn — within the running turn, often alongside the next tool result. ...`）として載る。transcript には `queued_command` attachment（`sentAs: "system"`）と `queue-operation`（`reason: "absorbed_mid_turn"`）が記録され、hook の `e.wait` は `false`、`e.turnId` は実行中 turn。
- 同じ箇所で `wait` を省略すると turn 終了後に別 turn となり、user message（`<text>\n\nThis is how Claude Code surfaces a prompt a plugin submits between turns — it starts this turn in the user's place. ...`）で届く。2.1.332 は `wait: false` を無視し、2 回の submit を `<text1>\n<text2>` に連結して turn 後に送った。
- 自 `/command` の `command.run` hook から `consent` 付きで呼ぶと queue 時点で resolve し `next.origin.isByPerson: true` が付く（同じ hook 内の `$.state.set` にも付与）。`consent` なしで呼ぶと `HooksError: <plugin>: prompt.submit: called from a command.run hook, it would wait on the turn this hook is holding; submit from a later event (turn.complete) (host check)` で reject（2.1.332 は `consent` 付きでも同じ reject）。

### `tool`（`$.tool.register` で登録した tool）

- **基本動作（2.1.299 実測、`--plugin-dir`）**: `session.start` で登録した tool は対話・`-p`・subagent の request の `tools` に載り、model からの呼び出しは `tool.call` hook へ届き、`{ result: string }` がそのまま `tool_result` になる。`/clear` と session 内 `/resume` の後も登録は維持される。
- **入力の検証**: engine は `inputSchema` で入力を検証しないため、必須欄欠落や型違いがそのまま届く。handler 入口で必ず parse する。
- **`tool.call` vs `tool.run` と permission**: `tool.call` で `next` を呼ばず応答すると permission 判定（`tool.check`・PreToolUse・ダイアログ・auto mode classifier）を一切通らない。`next(e)` を呼ぶと判定を通るが core まで降りて `<plugin> registered the tool <name> but no tool.call hook answered this call`（`is_error: true`）が返る（default 許可時。auto mode では先に `Auto mode could not evaluate this action ...`）。型定義では許可後に走る `tool.run`（`on('tool.run', { tool: 'mcp__<plugin>__<name>' }, ...)`）での応答が推奨されている。実測（2.1.332 / 2.1.333、allow rule `mcp__<plugin>` または `bypassPermissions`）では `tool.run` の `{ result }` が `tool_result` になり（未許可時ダイアログ表示は未確認）、2.1.333 では `content`（text / base64 image）と `isEnd: true` も機能する（2.1.332 は無視。[capabilities.md](capabilities.md) の `tool.run` 行）。
- **traits（2.1.333 型定義）**: `isReadOnly`（`/mcp` 表示のみで `tool.check`・engine は書込扱い。`isDestructive` / `runsCode` との併用はエラー）、`isConcurrencySafe`（同印 call の並列実行を許可）、`isDestructive`（2.1.347 型定義の説明: rule か mode が許さない限り Claude の call は確認を求める。効き目は未確認）、`runsCode`（`--restricted` 時は `--tools` 明示なしでは除外）、`searchHint`（ToolSearch 照合語、1 行 256 字）、`whenToUse`（deferred tool の利用場面、1 行 400 字）、`title`（transcript 表示名、64 字。prompt は `name`）。実測（2.1.333）: traits 付き登録と model 呼び出し成功（個別 trait の効き目は未確認）。
- **`dispose()`（2.1.333 型定義・実測）**: `register` 戻り値は `{ tool }` と `dispose()`（`Object.keys` には `tool` のみ）。`dispose()` は session 一覧から外し event を上げない（実行中 call・agent には維持。再登録後や reload 後は無操作）。実測: 登録直後に `dispose()` すると `tools` に一度も載らず `undefined` で resolve。`$.agent.register` も同様に `dispose()` を返す。
- **subagent 識別と `cwd`**: handler 内の `$.session.id()` は subagent 呼び出しでも main の session id を返すため、呼び出し元判別は `e.agentId` のみで行う。`$.session.cwd()` は作業ディレクトリの realpath。
- **`isDeferred` と ToolSearch**: `isDeferred: true`（または省略）が効くのは ToolSearch 有効時のみ。`ANTHROPIC_BASE_URL` が first-party host でない環境では無効化され（debug: `[ToolSearch:optimistic] disabled: ANTHROPIC_BASE_URL=... is not a first-party Anthropic host`）deferred tool も全文で載る。`ENABLE_TOOL_SEARCH=true` で有効化できる。読み込み前の deferred plugin tool を名前直接指定で呼んでも handler へ到達した（対話 1 回実測）。
- **`tool.list` hook による動的編集**: `$.tool.register` を通さず `tool.list` hook の戻り値へ entry を追加しても main・subagent 双方の `tools` に載り、built-in tool の除外もできる（2.1.323 実測、[capabilities-ops-classic.md](capabilities-ops-classic.md) の `tool.list` 行）。呼び出しには自前の `tool.call` hook で応答する。

### managed で install された mod 専用の API

組織の managed settings が install・有効化した mod にのみ応答し、他 mod には `{ deny }` を返す（型定義では「契約であってセキュリティ境界ではない」と明記）。

- **`$.session.identity()`**: `{ kind, organizationId?, organizationType?, email?, isVerified }` を返す（`kind` は `claude.ai` / `console` / `api-key` / `oauth-token` / `none` / cloud provider 名 `bedrock`・`vertex` 等）。組織・email が入るのは managed `forceLoginOrgUUID` が一致する時のみ。`isVerified` はサーバー応答由来か（`false` ならローカル login record）。ネットワーク通信はしない。
- **`$.prompt.media({ id, offset? })`**: `prompt.submit` hook 内で `e.attachments` の `id` に対応する画像・文書 bytes を 1 回 4 MiB まで base64 で取得（`{ type, mediaType, base64, size, next? }`、`next` があれば `offset` で続読）。読めないものは `{ unreadable }`、submission 後や対象外は `{ deny }`。event を上げない engine 直接読み取りで、hook による代答は不可。

## `$.store` の保存先と `state` ライブラリ

### `$.store` の保存先

`<plugins dir>/store/<plugin id>-<hash>.json` に保存される。`<plugins dir>` は `CLAUDE_CODE_PLUGIN_CACHE_DIR` が設定されていればその場所、未設定なら `<CLAUDE_CONFIG_DIR>/plugins`（実測）。resume と別 session を跨いで保持される。`--plugin-dir` の mod の plugin id は `<name>-inline`。

### `state` ライブラリ

型定義には `$.state` の薄いラッパーとして `import { atom, derive, memberOf, read, update } from 'claude-code'` が定義されている: `atom(ref, initial)`（未書込時に初期値返却）、`derive(sources, fn)`（source の version 変化時のみ再計算）、`memberOf(family, e)`（描画中 instance の family member 取得）、`read($, source)`、`update($, atom, fn)`（`ifVersion` 付き書き込み・競合時リトライ）。

```ts
import { atom, read, update } from 'claude-code'
const count = atom({ plugin: 'counter', key: 'count' } as const, 0)
// 描画: const n = await read($, count)   押下: onPress={() => update($, count, n => n + 1)}
```

## 2026-10-14 時点の未確認事項

- `state` ライブラリが実行時に import できるか（型定義の冒頭では「実行時の `claude-code` import は空」とある一方、同じファイルの `atom` 等の説明では「plugin 環境で動作する」と書かれている）。
