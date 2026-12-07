# Claude Mods の `$` (engine interface)

mod が engine と外界に触れる唯一の口。呼び方は `$.noun.method(...)` に限られ、`claude plugin validate` が列挙した呼び出し以外は実行時に拒まれる。Claude Code 2.1.299 の型定義 (`CoreEngineInterface`) と公式リポの built-in mod、実機観測による (`tool.call` / `mcp.call` の permission は 2.1.321。`session.info` / `session.load` / `session.messages` の `name` と `id` / `session.append` の `name` と `data` / `prompt.submit` の `wait` と `consent` / `tool.register` の traits と `dispose` / `tool.run` の `content` と `isEnd` は 2.1.333 の型定義と実機。`process.open` と 5 つの動詞、下の表で 2.1.336 と書いたメソッドは 2.1.336 の型定義と実機。描画の要素 (`overflowY`、card の `Button`、`Progress`、`Markdown` の path) は 2.1.337 の型定義と実機)。どの呼び出しも同名の op event になり、上の plugin の hook が書き換え・拒否・代答できる (reference の `claude-mods/capabilities`)。

## noun とメソッド

| noun | メソッド | 要点 |
|---|---|---|
| `plugin` | `name`, `root` | `root` は plugin のディレクトリ (同梱ファイルは `${$.plugin.root}/...`) |
| `ui` | `log`, `toast`, `status`, `notify`, `cancelNotify`, `notice`, `ask`, `open` / `close` / `panes`, `place`, `render`, `resolve`, `invalidate`, `blit`, `scroll`, `focus`, `copy`, `selection`, `view` | 下の「ui」節 |
| `theme` | `set`, `clear` | session の theme (背景の scene か色・グラデーション・vector の地、`colors`、desktop の `sound` / `style`)。描くのは desktop / mobile の client で、端末と `-p` では 2.1.336 の実測で `{ isDrawn: false, requestId: 'theme', reason: 'no attached desktop or mobile client draws themes yet; the theme stands and draws when one attaches' }`。`clear` は誰が置いた theme でも消す (型定義は人の操作でだけ呼べと書く) |
| `model` | `complete`, `stream`, `fork`, `classify` | session の client と credential で 1 回の completion。下の「model」節 |
| `audio` | `play`, `speak` | `play({ asset })` は plugin 同梱のファイル (macOS は `afplay`、他 OS の端末は鳴らない)、`{ url }` / `{ base64, mime }` も可。clip は queue されず重なる。`speak` は OS の合成音声 (macOS は `say`)、発話同士は queue される |
| `mcp` | `call`, `connect` | `call(server, tool, args)` は接続中 MCP server の tool を engine の接続で呼ぶ (permission の扱いは `tool.call` と同じ。内部で `mcp__<server>__<tool>` として判定される)。`connect(server)` は自 plugin の manifest が挙げた server を接続し `{ isConnected: true, server }` / `{ isConnected: false, reason, message }` (`unlisted` / `unapproved` / `disabled` / `policy` / `auth` / `failed`)。manifest に挙げた server は session 開始時に接続済みなので、tool を出し惜しむなら `tool.check` で拒む |
| `session` | `messages`, `info`, `cwd`, `root`, `model`, `turns`, `id`, `repo`, `surfaces`, `usage`, `version`, `machine`, `redact`, `waitUntil`, `compact`, `load`, `send`, `append`, `authorize`, `identity` | 下の「session」節。`surface` は deprecated (`surfaces()[0]`) |
| `turn` | `abort` | `abort({ turnId })` は main loop の実行中の turn を中断マーカー無しで止める (`turn.start` で受け取った id)。別の turn の id は reject |
| `prompt` | `submit`, `read`, `media`, `fill`, `paint`, `suggest`, `compose` | `submit` は自前の turn (session が idle になってから)。`wait: false` と `consent` は下の「`$.prompt.submit`」節。`compose(facts?)` は system prompt の節を組んで返す (誰にも送らない)。`media` は下の「managed で install された mod だけの口」。`read` / `fill` / `suggest` は reference の `claude-mods/prompt-injection`。`paint({ text, decorations })` は自 plugin の装飾だけを draft に置く (text・caret・undo・`prompt.change` / `prompt.edit` は起きない)。`text` は今の draft と一致させる必要があり、違えば `{ isPainted: false, text, cursor }` (実測 2.1.336: `text` 無しは `takes { text } (a string, the draft the runs were computed for)` で reject、空の draft では `isPainted: false`) |
| `tool` | `list`, `call`, `check`, `register` | `call` は permission 判定を通るがダイアログは出さない (2.1.321 で実測): allow と、mode 由来の ask・user / project / local settings の ask rule は確認なしで実行し (`-p`・dontAsk でも)、それ以外の ask (`--settings` の ask rule 等) は `this call needs a person's approval, and a mod's own call can't ask for it.` で拒否、deny rule は効く。auto mode の classifier は通らない (`Skipping auto mode classifier for Bash: called by plugin ...`)。`check` が `ask` を返しても実際の call は通りうる。`check` は判定だけを問い合わせる (ダイアログも PreToolUse も classifier も走らない)。`register({ name, description, inputSchema?, isDeferred?, ...traits })` で model が呼べる tool (`mcp__<plugin>__<name>`) を次の prompt から足す (traits と返り値の `dispose()` は下の「tool」節)。`isDeferred: false` で schema を最初から prompt の tool 一覧に載せ、`true` / 省略は ToolSearch の後ろ。`session.start` で session が bind されるまで reject。応答は同名の `tool.run` か `tool.call` の hook で返す (下の「tool」節) |
| `command` | `list`, `run`, `register` | `register({ name, description, argumentHint?, immediate? })` で `/name` を足す (built-in の名前は拒否)。返り値の `dispose()` で外す (2.1.333 で実測: 外した後の `$.command.list()` に無く、打つと `Unknown command`。`Object.keys` には `command` しか出ないが `dispose` は関数として持つ)。`immediate: true` は turn の途中でも即実行。応答は `command.run` hook で返す。`run` は session が idle になってから走る |
| `config` | `list`, `set` | `/config` の行 (built-in と各 plugin の `userConfig`)。trusted source が持つ行・専用ダイアログでしか変えられない行は `{ deny }` |
| `telemetry` | `log`, `mark` | first-party analytics の行と、operator が設定した collector への record。first-party の行を queue するのは built-in `telemetry` で、built-in と engine 以外の呼び手は拒まれる。collector への record も engine が上げたものだけが collector に届く。hook はどの plugin もできる |
| `agent` | `spawn`, `call`, `list`, `limits`, `register` | `spawn({ prompt, description?, subagentType?, model?, name?, cwd? })` は background で起こし `{ model, agentId }` を返す (答えはその agent の `turn.complete`)。`list()` は subagent と teammate (`id` / `teammateId?` / `type` / `status` / `parentId?` / `spawnedBy?` / `name?`)。`agent.spawn` を通らない loop (fork した skill) は含み、workflow の agent は含まない。teammate は終わる時かその数秒後に、subagent はそれより後に一覧から落ちる (実測: 終わった subagent は 1 秒後も `status: 'completed'` で残っていた)。`id` は `turn.*` / `tool.call` の `e.agentId` と、Agent tool の結果の `agentId` と同じ値 (実測)。`register(spec)` は `<plugin>:<name>` の agent 型を次の turn から足す (agent ファイルの全欄: `tools` / `disallowedTools` / `model` / `effort` / `permissionMode` / `mcpServers` / `hooks` / `maxTurns` / `skills` / `initialPrompt` / `memory` / `background` / `omitClaudeMd` / `isolation` ...)。`call({ tool, input, agentId? }, { signal? })` (2.1.336 の型定義と実機) は tool をその agent (省略で main) 自身の call として走らせ、その agent の tool・folder・mode・rule で `tool.call`・permission ダイアログ・auto mode の classifier (`tool.judge`) を通る。結果は `{ result, text, context? }` か `{ deny }` で、会話には何も足さない。実測 (2.1.336): `-p` (auto) の `turn.complete` hook から Read と `echo` の Bash が通り、対話 (default mode) では cwd の外のファイルの Read が許可ダイアログを出し、人が No で `{ deny: "The user doesn't want to proceed with this tool use. ..." }`、cwd の中の Read と `echo` の Bash は確認なしで通った。`session.start` の hook の中 (`-p`) では `$.agent.call is not available in this mode: no session is bound in this process ...` で reject。`limits()` は `{ concurrent, depth, isBackgroundEnabled }` (実測 2.1.336: `{ concurrent: 20, depth: 3, isBackgroundEnabled: true }`) |
| `fs` | `read`, `write`, `remove`, `rename`, `copy`, `list`, `exists`, `stat`, `ancestors` | 相対パスは session の cwd 基準、UTF-8。`read(path, { as: 'bytes' })` は `{ base64 }`。`list` は `{ name, kind, size, mtimeMs, isLink }` (symlink は `other` + `isLink`)。`stat(path, { resolve: true })` は `realPath` も返す (guard は `realPath` を root 配下の allow-list で判定する。型定義の例)。`ancestors({ names, of?, below? })` は CLAUDE.md と同じ読み方で祖先ディレクトリの指定ファイルを root から順に返す (`{ dir, name, content, parts }`、`@include` 込み)。`remove(path, { ifVersion? })` は 1 つの名前 (ファイル・link・空の directory) を消し、無ければ `ENOENT` で reject。`rename(from, to)` は通常ファイル 1 つを 1 手で動かし `to` の directory を作る。`copy(from, to)` は通常ファイルを mtime ごと写す (2.1.336 の実機: copy → rename で新しい sub directory へ → remove → 空 directory の remove が通り、無いファイルの remove は reject) |
| `store` | `get`, `set`, `delete`, `keys` | plugin 専用の KV。session と reload を跨ぐ。値は JSON |
| `state` | `get`, `set` | session の値を host が持つ (reload を跨ぐ。寿命は reference の `claude-mods/practices`)。key は `types/index.d.ts` の `PluginState` に宣言する (無いと読み込まれない。reference の `claude-mods/overview`)。`get` は `{ value, version }`、`set(ref, value, { ifVersion })` は `{ isSet, version }`。描画中の `get` は購読になり、`set` で再描画される。読むのは誰でも、書くのは持ち主だけ。描画中の `set` は拒否 (`onPress` 等から書く) |
| `clock` | `now`, `sleep`, `after`, `every` | `after` / `every` は `cancel()` を返す。module の reload で落ちる。`sleep(ms, { signal: next.signal })` で dispatch と一緒に終わらせる |
| `http` | `fetch`, `stream` | host 経由。`init` は `{ method, headers, body, auth, socketPath }`。`stream` は下の「制限」節 |
| `process` | `run`, `spawn`, `open`, `send`, `end`, `read`, `signal`, `close`, `hookEnv` | host で user 権限のコマンドを argv で (shell なし)。CLI の session のみ。`hookEnv()` は command hook が受け取る変数 (実測 2.1.336 の key: `CLAUDECODE`, `CLAUDE_CODE_SESSION_ID`, `CLAUDE_CODE_CHILD_SESSION`, `CLAUDE_CODE_SESSION_ATTENDED`, `CLAUDE_PID`, `CLAUDE_CODE_CHILD_NOTES_DIR`, `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT`, `CLAUDE_PLUGIN_DATA`) を返し、子の `env` に渡す用 (`run` / `spawn` はどれも付けない)。`open` 以下は stdin を開いたまま持つ子 (下の「制限」節。2.1.336 から) |
| `settings` | `read` | settings のマージ結果か 1 source 分 (`{ source: 'user' / 'project' / 'local' / 'flag' / 'policy' }`)。読み取り専用。`env` や helper コマンドも含めて全 key がそのまま渡る。`~/.claude.json` と OAuth は読まない |
| `env` | `get`, `set` | プロセス環境。`set` は以後起動する Bash / MCP / `process.run` の子に継承される。`undefined` で unset |
| `vcs` | `detect`, `diff`, `isolate`, `list`, `status`, `release` | 同名の event (reference の `claude-mods/events`) を起こす。実測 (2.1.336、git の workspace): `detect({ path: '.' })` は `{ vcs: 'git', root, mainRoot, revision, branch, defaultBranch, remote }`、`list` は `[]` (worktree なし)、`status({ path })` は `{ changes, unpublished, revision }`、`diff({ path, vcs: 'git', base: 'head' })` は `{ base: 'HEAD', files }`、`isolate({ name, from, for: 'session', base: 'head' })` は `<from>/.claude/worktrees/<name>` に branch `worktree-<name>` の git worktree を作って `{ path, vcs, revision, branch }`、その `release({ path, name, vcs, isDiscard: false, reason })` は `{ isReleased: true }`。`isolate` は HEAD の無い repo・trust 前は `{ deny }` (型定義) |
| `wasm` | `compile` | WebAssembly の binary を `WebAssembly.Module` にする。`source` は plugin 内の `.wasm` を指す文字列リテラルか実行時の bytes (64 MiB まで)。呼ぶ module にだけ `WebAssembly` global がある。実測 (2.1.336): 空の module の 8 byte で `[object WebAssembly.Module]` |

plugin は `engine.create` で独自の noun を足せる。`on('engine.create', ...)` と名前で hook し、`const { ...beneath } = await next(e)` で受けて最後の 1 文で `return { ...beneath, <noun>: ... }` を返す (validate が受け付ける唯一の形。`*` / `engine.*` の hook で返した noun は無視される。2.1.323 で実測)。他 plugin の noun を置き換えると読み込み失敗、user tier で core の noun (`clock`、`process` 等) を置き換える・差し止めると module ごと外れる (形と実測の詳細は reference の `claude-mods/capabilities` の `engine.create` 行)。足した method の本体は空でもよく、呼び出しは `undefined` を返す。型の契約の書き方は reference の `claude-mods/develop`。

### ui

- `log(text, { to })`: transcript に dim の 1 行 (model には送らない)。`{ to: 'debug' }` は debug log だけ (実測: session id 等は `[REDACTED]` に置換される)。端末は先頭 2000 字、remote surface と debug log は 10000 字まで描く。`-p` / SDK host には `ui_log` で届く
- `toast(text, { timeoutMs })`: transcript 右上の plugin toast の積み (既定 4000ms)。組織の mod の toast が先に出る
- `status(text)`: plugin ごと 1 行を prompt の下に固定 (`undefined` で消す)
- `notify(text, { title })`: 人の `preferredNotifChannel` で OS 通知を出す。先に人の `Notification` hook が `plugin_notification` として走る。結果は `{ isSent: true, channel }` (`iterm2` / `iterm2_with_bell` / `kitty` / `ghostty` / `terminal_bell`) か `{ isSent: false, reason }` (`disabled` / `no-channel` / `no-surface` / `refused`)。頻度の制限は無い
- `notice(tool_use_id, text)`: その tool call の開いているダイアログの下に 1 行 (call の解決で消える)
- `ask(question, options)`: AskUserQuestion ダイアログで人に訊く (reference の `claude-mods/dialogs`)
- `open({ id, title?, focus?, closeOnEscape?, holdToasts?, rows?, columns? })` / `close({ id })` / `panes()`: plugin が描く pane (`ui.render` の `Pane`)。人の操作 (command・prompt・press) から開いたものは幅を問わず置かれ、そうでないものは 144 桁 (一度人が開いたことのある id は 110 桁) から。置かれない間は `{ isPlaced: false, reason }` で、描かれずに待つ。`-p` / VS Code のように描く surface が無い所でも `isPlaced: false`
- `selection()`: fullscreen で人が最後に選択した文字列と、それが 1 行に収まればその transcript 行の `requestId`。無ければ `undefined` (fullscreen off・`-p` 含む)
- `copy({ text, surface? })`: surface の clipboard に書く。`{ isCopied }` / `{ isCopied: false, reason }` (`no-surface` / `no-clipboard` / `refused`)
- `resolve(e)`: `ui.render` の `e` の surface の要素表 (`const { Box, Text } = $.ui.resolve(e)`)。dispatch ではなく読み取り。端末の要素は `Box` / `Text` / `Button` / `Input` / `Select` / `Link` / `Code` / `Markdown` / `Progress` / `Client` / `Raster` / `Image` (`Raster` は端末だけ、`Image` は全 surface で、端末の外では desktop が `png` / `rgba` を静止画で描き、VS Code と mobile は `alt`。型定義)。`Text` は `size` / `weight` / `mono` / `tabular` を持ち (`bold` は deprecated で `weight`)、`Box` の余白は数値か `xs`〜`xl`。行の溢れは `Text` の `maxLines` と `wrap` (`'wrap'` / `'clip'` / `'truncate-end'` 等)、`Box` の `overflowX="scroll"` で扱う。`wrap="clip"` と `overflowX` は 2.1.326 以降の型にしかなく、それより前の版の validate では TS2322 になる (2.1.326 の validate で確認、描画は未確認)。下の「pane の描画」節も見る
- `invalidate(event)`: cache された答えを捨てて問い直す。`ui.render` は再描画 (1 秒 10 回まで。端末で表示中の pane・展開した band・prompt hint は 30 回)、他は `prompt.section` / `prompt.context` / `prompt.attachment` / `tool.describe` / `command.describe` / `config.describe`。変わった答えは次の turn に送られ prompt cache を書き直す。process の終了で消えるので、resume 後に欲しければ `session.start` で再度呼ぶ
- `blit` / `scroll` / `focus`: `Raster` / `Image` の再描画なしの差し替え (端末だけ。他の surface に描いたものは `{ deny }`)、site のスクロール、focus ring の移動
- `place({ id })`: transcript の末尾に 1 行置き、その行は `ui.render` の `Placed` (`e.props.id` / `e.props.plugin`) が描く。表示だけで model と transcript ファイルは読まず、`--resume` で戻らない。実測 (2.1.336): 対話で `{ isPlaced: true, requestId }`、`-p` で `{ isPlaced: false, reason: 'no conversation to place a row in' }`
- `render({ plugin, component, props })`: `ui.render` hook の中で、plugin の component を自分の tree に入れる形で描かせる (`ui.render` hook の外と描画が settle した後は reject。型定義)
- `view({ agentId? })`: agent の transcript を main の view に出す (`{}` で main に戻す)。人の操作 (press・pick・prompt・command) への応答の中だけで効く。実測 (2.1.336): 対話の自前の `/command` の hook からは `{}`、`session.start` からは `{ deny: 'not person-initiated' }`、`-p` では `{ deny: 'no main view here' }`
- `cancelNotify(key)`: 自 plugin の `notify` を `key` で取り消す。実測 (2.1.336): 通知を出していない key は `{ isSent: false }` (端末・`-p`)

### pane の描画

`$.ui.open` で開いた pane (`ui.render` の `Pane`) に描く tree の要素の挙動。実測は 2.1.337 と 2.1.336 を tmux の fullscreen (pane は dock) で並べたもの。ここに挙げた要素を使う mod は `engines: { "claude-code": ">=2.1.337" }` を書く (2.1.336 では tree が拒まれて pane が空になり、validate は `any` で書いた module ではそれに気づかない)。

- `Box` の `overflowY="scroll"` (2.1.337 から): pane の中でその Box だけがスクロールし、上下に積んだ header や `Input` は固定される。高さを付けない・横に何も置かない・残りを pane より短くする・tree に 1 つ (型定義)。入りきらない間は Box の下に `↓ 24 more` / `↑ 22 more · ↓ 2 more` の行が出る。ホイール・page キーで動き、`ui.scroll` はその Box の行を数える (実測 2.1.337、dock と classic の inline の両方)。2.1.336 は `Box prop "overflowY" is not allowed` で hook ごと飛ばす
- card の `Button` (2.1.337 から): 子に interactive でない `Box` / `Image` / `Svg` を持つ Button は card になり、子を block として積む。`label` が無ければ子の text と `alt` が名前。端末は括弧を描かず左に 1 桁を取り、focus と pointer でそこに `┃` を描く。スクロールする Box や `position: "absolute"` の Box などは中に置けない (型定義)。実測 (2.1.337): Tab + Enter とクリックで `ui.press` が上がる。2.1.336 は要素を作る時点で `JSX element <Button key="..."> holds strings and Text, not <Box>` を throw する
- `Progress` に `value` が無い (running) 時、pane は spinner と label を描き、`color` は spinner と label の色になる (2.1.337 から。2.1.336 は `<label> Running…` の文字)。band (`AbovePrompt`) は 2.1.337 でも `Running…` の文字のまま (実測)
- `Markdown` の中の path は fullscreen でクリックすると、pane の場所に file の表示 (`← back` で戻る) が開く (2.1.337 から)。開いたのは `src/a.ts:3` (その行に印)、code span の `` `hello.txt` ``、絶対 path。地の文の `hello.txt` と `./src/b.ts`、`[...](file://...)` の link は開かなかった。`onLinkPress` を持つ Markdown でも path のクリックは `ui.press` にならない (実測 2.1.337。返信の path も同じ見え方で開き、`./` で始まるものは開かなかった。判定の規則そのものは未確認)
- tab: pane が 2 つ以上あると tab の行が出る。入りきらない tab は `+6 more` と数え、tab を切り替えて戻るとスクロール位置が残る (2.1.337 から。2.1.336 は途中で切れて先頭に戻る)。text field に focus がある時の PageUp / PageDown も pane を動かす (2.1.337 から。2.1.336 は transcript の `scroll:pageUp` になる)
- `Input` は端末で site の幅 (幅を持つ Box の中ではその幅) で折り返し、scrolling Box のある pane では 1 行の入力が pane の行の 1/3 まで (型定義)

### model

- `complete({ model, prompt, system?, maxTokens?, effort?, timeoutMs? }, { signal? })`: tool も履歴も無い 1 回の completion。`prompt` / `system` は文字列か `{ text, cache?: true }` の block 列で、`cache: true` の block までを prompt cache に載せる。`maxTokens` 既定 1024 (上限は model の出力上限か 64000 の小さい方)。結果は `{ isAnswered: true, text, usage }` か `{ isAnswered: false, reason }` (`api-error` + `status` / `error`、`empty-reply`、`aborted`)。provider 側の失敗では reject しない
- `stream(request, { signal? })`: `complete` の結果を text の断片で stream し、最後に `complete` と同じ結果 (`.result` にも)。hook には `model.complete` として聞こえ、そこを hook する plugin が 1 つでもあると text は 1 片で来る (型定義。実測 2.1.336: `*` を hook する mod がいる環境で `[{ text: 'ok' }]` と `{ isAnswered: true, text, usage, model }`)
- `fork({ prompt }, { signal? })`: main thread が最後に送った request (model・system prompt・tool・messages) の後ろに `prompt` を足した tool 無しの completion。prefix が cache から出る。最初の応答前と `/clear` 後は `reason: 'nothing-to-fork'`
- `classify(text, labels, { model? })`: label を 1 つ選ばせる。どれも名指さなければ `undefined`

### session

- `messages({ agentId?, as? })`: transcript を最新 4096 件まで。既定は `{ role, text, toolUses }` の行、`{ as: 'api' }` で Messages API 形 (`{ role, content }`)。`agentId` で subagent / fork / 同 process の teammate の会話を読む (読めなければ `{ deny }`)
  - `{ name }`: plugin が `append` で名前を付けた行だけを `{ role: 'user', text, uuid, name, data }` で返す (`as` とは併用不可)。実測 (2.1.333): 同じ名前で 2 回足すと 2 行、内容の無い notice も 1 行で返り、`/clear` の後は新しい session の行だけになる
  - `{ id }`: その session の最後の compaction 以降の行を全部、各行に `handle` を付けて返す。走行中の session の id でも、同じ project に保存された別 session の id でも読める (別 session は端末の session だけで、呼んだ module 自身の `$.fs.read` として読む)。実測 (2.1.333): 自分の id で 15〜19 行すべてに `handle`、`/clear` 前の id で compaction 後の 5 行 (先頭は `This session is being continued ...`)、存在しない id は `{ deny: 'session <id> is not read: none is saved for this project, or a $.fs.read of its transcript was refused or changed' }`
- `info()`: `{ transcriptPath, platform, isHosted, isScreenReader, isWorkspaceRemote, state? }` (実測 2.1.333 のキー)。`state` は `session.state` event と同じ `{ status, waitingFor? }` で、hosted server と、端末・headless がまだ言っていない間は無い (events)
- `load({ id?, messages? })`: turn の間に会話を差し替える (`session.load` event を通り、`/resume`・`/clear`・`/branch`・rewind と同じ規則)。`{ id }` で resume、`{ messages: [] }` で clear、`{ messages }` で branch、両方で rewind。`{ id }` か hook の拒否の `{ skip }` で resolve し、turn・ダイアログの最中、端末以外、丸ごと bind できない行では何も変えず reject (型定義)。実測 (2.1.333): command の hook が返った後に `messages({ id: 自分 })` の行をそのまま渡すと branch になり新しい id で resolve
- `usage({ breakdown?, columns? })`: `{ startedAt, context, rateLimits, cost }` (status line と同じ数字)。`breakdown: 'full'` は `/context` と同じく token-count API で内訳を数え、`'summary'` は手元で見積もる
- `version()`: `{ version, base?, builtAt? }`
- `machine()`: `{ sysname, release, machine, packageManagers, runtimes }` (`uname -s` / `-r` / `-m` の値と、PATH にある npm・yarn・pnpm・bun・deno・node)。プログラムは走らせない。hosted では reject しうる (型定義、実測 2.1.336 で key を確認)
- `redact(text)`: engine が自分の log に使う規則で credential を `[REDACTED]` に置き換えた文字列 (10 万字まで)。個人情報は対象外。実測 (2.1.336): `api_key=sk-ant-...`・`password: ...`・`ghp_...` が置き換わり、普通の語は残った
- `waitUntil(work, { label? })`: headless (`-p`・入力の終わった SDK) の終了を `work` が settle するまで最大 30 秒待たせる (全 plugin 合計、その後 `session.end`)。対話の終了・中断は待たない。最後の turn の hook が返る前に呼ぶ。実測 (2.1.336、`-p`): `turn.complete` hook で 2 秒の作業を渡すと、作業の書いたファイルの 40 ms 後に `session.end` が来た
- `repo()`: git リポの root と origin remote (リポ外は `null`)
- `compact({ instructions? })`: `/compact` と同じ。turn の実行中は reject、hook が拒めば `{ skip }`
- `send({ to, text })`: 下の「`$.session.send`」節
- `append({ message: { type: 'user' | 'system', content, name?, data? }, agentId? })`: 会話に行を足す。`user` は人には打鍵として見えないが model が読む行、`system` は model が読まない notice。`content` は text block だけ (notice は 1 つ)。door は `note`、上の plugin が拒めば `{ deny }` で何も保存されない
  - `name` は `<plugin 名>.<小文字で始まる英数字 64 字まで>` (`notes.recap`) で、呼び出しに文字列リテラルで書く (validate が `rows named:` に列挙し、plugin 名の外の名前は `$.session.append names a row other.mark, which is not under this plugin's name` で失敗)。`data` は JSON の値 (10 万字・2 万値・32 階層まで)。transcript に残り model が自分の tool で読めるので秘密を入れない。名前付きの行は `content: []` でもよく、その時は待たずにすぐ空の notice として入る。端末は text のある名前付きの行を `ui.render` (`{ plugin, component: <名前の後半> }`、props `{ text, data? }`) で描き、描く hook が無ければ text の 1 行目を dim で出す (型定義)
  - 実測 (2.1.333): 名前付きの `user` 行は名前の無い行と同じく次の request の先頭の user message に `content` の text で載り、端末には text の 1 行目が出る。`e.message` に `name` / `data` が載り、door は `note`。2.1.332 は `name` / `data` を黙って落として普通の行として足し (端末にも出ない)、`content: []` の行は `refused: a notice that is not one text block` で reject した
  - 以下の request の中の位置は、代役の API に向けた request の body での実測 (reference の `claude-mods/lab-setup`)。first-party の API に送る形が同じかは見ていない
  - 実測: `user` の行は transcript に `isMeta: true` で残り、次の request で人の prompt と同じ user message (context block の後・prompt の前) に載る (起動・resume・`/clear`・compact の後の最初の prompt で観測)。main の tool loop の途中で足した時の位置は未観測
  - 実測: 載らない時機がある。compaction の chain の中 (`session.compact` / `classic.PostCompact` の after、`classic.SessionStart (compact)`) で足した行は `compact_boundary` の前に書かれて compact 後の会話に残らない。`turn.start` で足した行はその turn の最初の request に間に合わず、次の request で前の user message の末尾に差し込まれる (前の prefix が変わるので prompt cache もそこで切れる)。`-p` の起動時の `classic.SessionStart` の中では `refused: this session keeps no conversation to append to` で reject される
  - 実測: `agentId` 付きは走行中の subagent の次の request に、直前の tool_result と同じ user message の後ろの text block として載り、main の request には載らない。終わった subagent と存在しない id は `refused: no running loop is <agentId>` で reject される (両者は文言で区別できない)
- `authorize()`: session の Anthropic credential を host に持たせたまま opaque な handle を返す (`{ handle, kind: 'bearer' | 'api-key' }`、first-party の credential が無ければ `null`)。`$.http.fetch(url, { auth: handle })` で first-party の host にだけ header を付けて使う

### `$.prompt.submit` の `wait` と `consent`

型定義 (2.1.333):

- `wait: false`: main の走行中の turn に、走っている tool call の後で入る (既定と `true` は idle を待つ)。何も中断せず、次の turn を待つこともある。人の言葉にはならない (`asUser` でも)。call は入った時点で resolve する。`consent` とは併用できない
- `consent: '<人の操作を表す言葉>'`: 人がこの plugin の要素を押した・選んだ、この plugin が登録した command を人が打った (その `command.run` hook が返る前)、`$.ui.ask` に人が端末で答えた (10 秒以内)、`$.ui.open` の pane を人の press で閉じた、のどれかの中で呼ぶと、その prompt の turn は人が始めた turn として数えられる。その後に Stop・clear・resume・branch・rewind が挟まると数えない。1 操作 1 回で、人の手元の機械でだけ。言葉 (1〜4096 字) は保存されず hook にも model にも渡らない。それ以外の呼び出しは `consent` 無しと同じ
- 人が始めた turn は、その `prompt.submit` と、人の操作から呼ばれた plugin 自身の `$` 呼び出しの `next.origin` に `isByPerson: true` が付く (reference の `claude-mods/overview` の `next` の節)

実測 (2.1.333、代役の API。対話と `-p`):

- `$.tool.register` した tool の `tool.run` hook の中で `$.prompt.submit({ text, wait: false })` を呼ぶと 18〜34 ms で resolve し、同じ turn の次の request に role `system` の message として載る: `The <plugin> plugin sent a message while you were working:\n<text>\n\nThis is how Claude Code surfaces prompts a plugin submits mid-turn — within the running turn, often alongside the next tool result. ...`。transcript には `queued_command` の attachment (`sentAs: "system"`) と `queue-operation` (`reason: "absorbed_mid_turn"`) が残る。hook の `e.wait` は `false`、`e.turnId` は走行中の turn
- 同じ所で `wait` を付けずに呼んだものは turn の後に自前の turn になり、user message `<text>\n\nThis is how Claude Code surfaces a prompt a plugin submits between turns — it starts this turn in the user's place. ...` で届く
- 2.1.332 は `wait: false` を無視し、2 つの submit を 1 つの prompt (`<text1>\n<text2>`) に連結して turn の後に送った
- 自分の `/command` の `command.run` hook から `consent` 付きで呼ぶと queue された時点で resolve し、その `prompt.submit` の `next.origin` に `isByPerson: true` が付く。同じ hook から `consent` 無しで呼ぶと `HooksError: <plugin>: prompt.submit: called from a command.run hook, it would wait on the turn this hook is holding; submit from a later event (turn.complete) (host check)` で reject (2.1.332 は `consent` 付きでも同じ reject)
- 同じ command の hook の中の `$.state.set` にも `next.origin.isByPerson: true` が付いた

### tool (`$.tool.register` した tool)

実測 (2.1.299、`--plugin-dir` の mod):

- `session.start` で登録した tool は対話・`-p`・subagent の request の `tools` に載り、model の呼び出しは同名の `tool.call` hook に届き、`{ result: string }` の文字列がそのまま tool_result になる。`/clear` と session 内の `/resume` の後も登録は残る
- engine は `inputSchema` で入力を検査しない。必須欄の欠落や型違いの値がそのまま handler に届くので、handler の入口で parse する
- `tool.call` で `next` を呼ばずに答えると permission の判定を一切通らない (`tool.check`・PreToolUse・ダイアログ・auto mode の classifier のどれも起きない)。`next(e)` を呼ぶと判定を通るが、core まで降りて `<plugin> registered the tool <name> but no tool.call hook answered this call` のエラー結果 (`is_error: true`) が返る (permission mode default で許可した時。auto mode では classifier の結果 `Auto mode could not evaluate this action ...` が先に返る)
- 型定義は許可の後に走る `tool.run` で答える形を示す (`on('tool.run', { tool: 'mcp__<plugin>__<name>' }, ...)`)。実測 (2.1.332 / 2.1.333): `tool.run` の hook の `{ result }` が tool_result になる。確かめたのは allow rule (`mcp__<plugin>`) と bypassPermissions で許可した call だけで、許可の無い call でダイアログが出るかは未確認
- `tool.run` の答えには `content` (model が `result` の代わりに読む `text` / base64 `image` の block) と `isEnd: true` (その応答の tool call が答え終わった所で turn を終える) を付けられる。実測 (2.1.333): 両方効く。2.1.332 は無視する (reference の `claude-mods/capabilities` の `tool.run` 行)
- traits (2.1.333 の型定義): `isReadOnly` (`/mcp` に出るだけで、`tool.check` と engine は書き込む tool として扱う。`isDestructive` / `runsCode` と並べると落ちる)、`isConcurrencySafe` (同じ印の call と並べて走らせてよい)、`isDestructive`、`runsCode` (`--restricted` では `--tools` で名指さない限り外れる)、`searchHint` (ToolSearch が照合する語、1 行 256 字まで)、`whenToUse` (deferred の tool をいつ使うか、1 行 400 字まで)、`title` (transcript での名前、64 字まで。prompt は `name`)。実測 (2.1.333): traits 付きの登録は通り、model の `tools` に載って呼べた。traits ごとの効き目は未確認
- `register` の返り値は `{ tool }` と `dispose()`。`dispose()` は tool を session の一覧から外し (走行中の call は最後まで走り、走行中の agent は持ち続ける)、event を上げない。同じ名前を別の spec で登録し直した後と reload の後は何も外さない (型定義)。実測 (2.1.333): 登録直後に `dispose()` した tool は request の `tools` に一度も載らず、`dispose()` は `undefined` で resolve。`Object.keys` には `tool` しか出ない。`$.agent.register` も `dispose()` を返す (型定義)
- handler の中の `$.session.id()` は subagent からの呼び出しでも main の session id で、呼び手の区別は `e.agentId` だけ。`$.session.cwd()` は作業ディレクトリの realpath
- `isDeferred: true` が効くのは ToolSearch が有効な時だけ。`ANTHROPIC_BASE_URL` が first-party の host でないと ToolSearch は無効になり (debug log `[ToolSearch:optimistic] disabled: ANTHROPIC_BASE_URL=... is not a first-party Anthropic host`)、deferred の tool も全文で `tools` に載る。`ENABLE_TOOL_SEARCH=true` で有効にできる
- 読み込み前の deferred の plugin tool を名前で直接呼んでも handler に届いた (対話 1 回)
- `$.tool.register` を通さず、`tool.list` hook の答えに entry を足しても model の tool 一覧 (main・subagent) に載り、built-in の tool を外すこともできる (2.1.323 で実測。答えの形は reference の `claude-mods/capabilities` の `tool.list` 行)。その call に答える `tool.call` hook は自分で持つ

### managed で install された mod だけの口

組織の managed settings が install・有効化した mod にだけ答え、他の mod には `{ deny }` を返す。型定義は「契約であって壁ではない」(どの mod も人の config ファイルを読める) と書く。

- `$.session.identity()`: `{ kind, organizationId?, organizationType?, email?, isVerified }`。`kind` は `claude.ai` / `console` / `api-key` / `oauth-token` / `none` / cloud provider 名 (`bedrock` / `vertex` ...)。組織と email が入るのは managed `forceLoginOrgUUID` がその組織を挙げている時だけ。`isVerified` はサーバが応答した値か (false ならディスクの login record 由来)。request は出さない
- `$.prompt.media({ id, offset? })`: `prompt.submit` hook の中で、`e.attachments` の `id` の画像・文書の bytes を 1 回 4 MiB まで base64 で返す (`{ type, mediaType, base64, size, next? }`。`next` があれば続きを `offset` で読む)。engine が扱えなかったものは `{ unreadable }`、submission の後や対象外は `{ deny }`。event を上げない engine 自身の読み取りで、hook は答えられない

## 制限

- `fs.read` / `fs.write` は 4 MiB を超えると reject。追記 API は無いので、log を `read` + `write` で伸ばす作りは 4 MiB で止まる (ファイルを分ける)。network 越しのパス表記は触らずに reject
- `store` は plugin ごとに config dir 配下の JSON ファイル 1 つで、全体で JSON 4 MiB まで。4 MiB は reject される線であって設計の前提にする数字ではない (1 ファイルを毎回読み書きするので、置くものは必要十分に小さく)。関数・循環参照は reject、`Date` は ISO 文字列、`undefined` の欄は落ち、`Map` / `Set` は `{}` になる
- `env.get` / `env.set` の変数名、`state.get` / `state.set` の `plugin` / `key` は文字列リテラル必須 (validate が列挙し、列挙外は拒否)
- hook が `next()` に渡す・返す・`$` に渡す値: 28,000 階層より深い入れ子は上限を名指して拒否。getter が `RangeError` を投げた key だけ拒否される。`__proto__` key は落ちない (data としての own key)。長い文字列は切り詰めて log される
- `http.fetch` は http / https だけ (WebSocket・生 socket は無い)。応答は body を全部読んでから `{ status, ok, headers, text }` で返る。body の上限は 4 MiB (`Content-Length` が超えると拒否。`HEAD` と `204` / `205` / `304` は除く)。`http.stream(url, init?, { as?, signal? })` は同じ request の body を断片 (`{ text }` か `as: 'bytes'` で `{ base64 }`) で stream し、最後に `{ status, ok, headers }` (`text` は空、`.result` にも)。ただし `fetch` と同じ 4 MiB と timeout の下にあり、hook には `http.fetch` として聞こえ、そこを hook する plugin が 1 つでもあると body は 1 片で来る (型定義。実測 2.1.336: `*` を hook する mod がいる環境で 1 片と `{ status: 200, ok: true, headers, text: '' }`)。長期接続 (SSE を閉じずに読み続ける・再接続する) は 4 MiB と timeout があるので `$.http` に置かず、`process.spawn` / `process.open` の子 (stdout を stream で読める) に置き、再接続も子の終了を見て起こし直す module 側のループで行う。body は文字列。組織の web-fetch policy に従い、`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` の下では built-in の request と `auth` 付きの request を拒む。`socketPath` で Unix socket 越しの HTTP を話せる (絶対パス、約 100 byte まで。redirect も同じ socket、proxy 無し、`https:` は URL の host で TLS 検証)。timeout の記述は型定義に無い
- `process.run(argv, { cwd, env, stdin, timeoutMs })` は終了後に出力をまとめて返す。`env` は host の process の環境の上に重ねる (`process.spawn` も同じ)。stdout / stderr はそれぞれ先頭 4 MiB (`isStdoutTruncated` / `isStderrTruncated`)。timeout は既定 30 秒、最大 10 分。背景に残って書き続ける子がいると timeout まで返らない。実測: stdio を ignore にし detached で孫を起こしてすぐ終わる子なら、孫を待たずに返る (25〜26 ms、2 回。孫が turn の後も生きていたことの確認は 1 回)。git は repo hooks 無効で走る。signal で終わった子は `exitCode: 1` (実測)
- `process.spawn({ argv, cwd, env, input })` は出力を `{ stream, text }` の断片で stream し、最後に `{ code, signal }`。ループを抜ける・`return()`・`next.signal` の abort・module の unload で子が kill され、hook が return しても子は生きる (ループを終えて終わらせる)。`input` は 1 回書いて閉じ、`input` 無しなら stdin は最初から閉じている (実測 2.1.336: `spawn({ argv: ['cat'] })` は出力なしで 4 ms で終わる)。stdin に書き続けるなら下の `process.open`。子が走った後に上の plugin が deny すると「走ったが plugin が結果を伏せた」旨で reject
- `process.open(request)` (2.1.336 から) は `spawn` と同じ request (`input` を除く) で子を起こし、stdin と stdout / stderr を開いたまま `{ token, pid }` を返す (実測: token は `tok_` + 48 桁の 16 進の文字列)。動詞は token を渡して呼ぶ: `send({ token, text })` / `send({ token, base64 })` (1 回 4 MiB まで、呼んだ順に書き、待ちが 256 件か 16 MiB を超えると reject)、`end({ token })` (stdin を閉じる)、`read({ token, as? })` (次の 1 piece: `{ stream, text }`、`as: 'bytes'` で `{ stream, base64 }`、子が終わると `{ exit: { code, signal } }`)、`signal({ token, signal, to? })` (`to: 'group'` で子が率いる process group へ)、`close({ token })` (子の木ごと終わらせる)。2.1.336 の実測:
  - piece は子の書き込みの単位で、行でも `send` の単位でもない (3 回 `send` した後の `read` は 1 行目だけを返し、残り 2 行は次の `read` に 1 piece で来た)。UTF-8 でない byte を text で読むと U+FFFD に置き換わる
  - 子は開いた hook が返った後も生き、同じ load の別の hook (`turn.start`・`command.run`) から同じ token で使える。exit を読んだ後・`close` の後の動詞と、別の plugin が渡した token は `<plugin>: process.<動詞>: takes a token this hooks module holds open (host check)` で reject
  - `close` と `signal(..., to: 'group')` は `sh -c 'sleep A & sleep B; wait'` の sh と 2 つの sleep を両方終わらせた。`signal` で終わった子の `read` は `{ exit: { code: null, signal: 'SIGTERM' } }`
  - 寿命は token を持つ load: その plugin の hot reload (`--plugin-dir` の書き換え)、`/plugin disable` の unload、`-p` の完了、対話の `/exit` で子は終わっていた。型定義は worker を失った時も終わると書く
  - `open` と各 `send` は `process.spawn` としても上がり (`e.child` に `hch_<uuid>`、send は `input` に text、UTF-8 でない byte は `base64` も)、そこで `input` を書き換えると子に届く値が変わり、`{ deny }` はその `send` だけを `$.process.spawn: <理由>` で reject する (子は次の `send` を受ける)。名前の `process.open` / `send` / `end` / `read` / `signal` / `close` の hook は `{ token, subject: { argv, cwd, pid } }` に動詞ごとの欄を受ける。`on('*')` は `open` と `send` を `process.spawn` として聞き、`read` も `process.read` として聞く (実測 2.1.337、claude-ccmsg の findings `2026-12-07-pipe-stage1`)
  - 2.1.335 と 2.1.334 には無く、呼ぶと `$.process.open is not a function` の TypeError。使う mod は `engines: { "claude-code": ">=2.1.336" }` を書く
- 予算: hook 自身のコードの時間が 1 回 10 秒まで (型定義の `HookBudget.ms`。JIT の無い build では 40 秒)。`$` 呼び出しと `next(e)` の待ちは数えない (`$.clock.sleep` は数える)。実測では `$.process.run` で 40 秒待っても、during 配置で `next(e)` を 20 秒保留しても超過しなかった。module 内の素の Promise を待つ時間は、その hook 自身の `$` 呼び出しが未決の間は数えず、そうでなければ数える。実測 (2.1.337、`command.run` と `tool.call`、claude-ccmsg の findings `2026-12-05-process-open-stdio` と `2026-12-07-pipe-stage3`): 同じ hook の中で始めた `$.process.read` のループが解く Promise の 12 秒の待ちは数えられず、`session.start` の hook が始めた読みのループが解く Promise を `tool.call` の hook が待つと 10 秒で `hook failed closed` になった。長く走る子とのやりとりを別の hook から待つなら、待ちを 10 秒より十分短くする
- 実測: `$.clock.sleep` で 12 秒待つ `tool.call` hook は 10 秒で `tool.call hook skipped: ran past its 10s budget` になり、hook が無いものとして core に落ちる (`$.tool.register` した tool なら許可ダイアログが出て、Yes で `no tool.call hook answered` のエラー結果)。止まらずに走り続けると debug log に `hook overran: <plugin>: still running 5000ms after its budget ran out; ignores its signal` も出る
- 実測: hook が `$.process.run` を待つ間に人が Esc を押すと、`$.process.run` は `aborted` で即 reject して子は kill され、`next.signal.aborted` は true、`turn.complete` は `reason: 'aborted'`
- `$.clock.every` 等の callback から呼んだ `$` は、同じ plugin の `*` hook には現れない (実測)
- plugin の reload・削除後もまだ走っている hook からの `$.agent.register` は拒否される

## 外部プロセスとつなぐ形

| 形 | 使う口 | 向き |
|---|---|---|
| CLI を叩く | `$.process.run(['tool', 'sub', ...])` | 往復 1 回 |
| session 寿命の子を持つ | `session.start` から `$.process.spawn` し、`for await` で出力を読み続ける (hook は待たずに返す) | 外 → mod の stream |
| session 寿命の子と双方向に話す | `session.start` で `$.process.open` し、token を module に持って `send` / `read` (2.1.336 から) | 双方向 |
| HTTP server に訊く | `$.http.fetch(url, { socketPath })` | 往復 1 回 |
| ファイルを poll | `session.start` から `$.clock.every(ms, () => $.fs.read(...))` | 外 → mod |
| 別の Claude Code session へ送る | `$.session.send({ to, text })` | mod → 別 session |
| OS 通知 | `$.ui.notify(text)` (届かなければ `$.ui.toast` に倒す) | mod → 人 |

`$.process.spawn` の子の例 (型定義の例と同形):

```ts
on('session.start', async ($, e, next) => {
  const started = await next(e)
  void (async () => {
    const child = $.process.spawn({ argv: ['some-watcher', e.cwd] })
    for await (const { text } of child) $.ui.log(text, { to: 'debug' })
  })()
  return started
})
```

## `$.session.send`

- `to` は名前・agent id・受信した `from` アドレス、または `{ sessionId }` / `{ agentId }`。model の SendMessage と同じ経路で送り、`session.send` event を通る (自 plugin の hook は通らない)
- 結果は `{ isDelivered, reason? }`。`isDelivered` は相手の queue / inbox に入ったことで、読まれたことではない。`session.send` hook が返す答えと model に見える文面は reference の `claude-mods/capabilities` の `session.send` 行
- 届く範囲は同じ `CLAUDE_CONFIG_DIR` の session だけ。別 config home の session には `$.session.send` も model の SendMessage も届かない (実測: `no live session on this machine has id ...` / `No agent named '...' is reachable.`)
- 受け側では `session.receive` の `origin` が `{ kind: 'peer', plugin: '<送り手の plugin>' }` になる。`plugin` は送り手の自己申告

## `$.store` の保存先

`<plugins dir>/store/<plugin id>-<hash>.json`。`<plugins dir>` は `CLAUDE_CODE_PLUGIN_CACHE_DIR` があればそこ、無ければ `<CLAUDE_CONFIG_DIR>/plugins` (実測)。resume と別 session を跨いで残る。plugin id は `--plugin-dir` の mod なら `<name>-inline`。

## state ライブラリ

型定義は `import { atom, derive, memberOf, read, update } from 'claude-code'` を `$.state` の上の小さな部品として載せる: `atom(ref, initial)` (読むと未書き込みでも初期値)、`derive(sources, fn)` (source の version が動いた時だけ再計算)、`memberOf(family, e)` (描画中の instance の family member)、`read($, source)`、`update($, atom, fn)` (`ifVersion` 付きで書き、外れたら再試行)。

```ts
import { atom, read, update } from 'claude-code'
const count = atom({ plugin: 'counter', key: 'count' } as const, 0)
// 描画: const n = await read($, count)   押下: onPress={() => update($, count, n => n + 1)}
```

## 2026-10-14 時点の未確認

- `http.fetch` の `socketPath` の説明 "one per session, in a private directory" の意味 (任意の UDS に繋げるのか)
- state ライブラリが実行時に import できるか (型定義の冒頭は「実行時の `claude-code` の import は空」と書き、同じファイルの `atom` 等の説明は「plugin の環境で動く」と書く)
