# Claude Mods の event と発火順

hook できる event の一覧、1 turn の実測時系列、対話と `-p` の差、意味論の注意。一覧と意味論は Claude Code 2.1.299 の型定義 (`EngineEventOf` / `OpEventOf` / `ClassicEventOf`)、時系列と対話 / `-p` の差は 2.1.284 の実機で `on('*')` を置いて採ったもの。`session.state` / `session.load` / `ui.key` と `/clear`・`/resume`・`/compact` の 2.1.333 での挙動は 2.1.333 の型定義と実機 (代役の API に向けた対話と `-p`)。`session.stop` の `source` / `via`、`classic.Interrupt`、`session.start` の中の `on()` は 2.1.335 / 2.1.336 の型定義と実機、`process.open` 系の op event は 2.1.336 の型定義と実機。event ごとの `e` / 結果 / 書き換えられる欄は reference の `claude-mods/capabilities`。

## event の 3 系統

### engine が起こす event

| 区分 | event |
|---|---|
| tool | `tool.call`, `tool.check`, `tool.describe` |
| 描画・操作 | `ui.render`, `ui.resolve`, `ui.press`, `ui.input`, `ui.select`, `ui.message`, `ui.fault`, `ui.scroll`, `ui.focus`, `ui.key` (端末で prompt・pane・prompt の上で押されたキーを、名指した hook が通す・取る・編集や移動の動作に替える。型定義だけで実機は未確認) |
| agent | `agent.offer`, `agent.spawn` |
| prompt | `prompt.submit`, `prompt.fill`, `prompt.suggest`, `prompt.edit`, `prompt.autocomplete`, `prompt.section`, `prompt.context`, `prompt.compose`, `prompt.attachment`, `prompt.mention` |
| command / config / skill | `command.run`, `command.describe`, `config.set`, `config.describe`, `skill.prompt`, `attribution.text` |
| telemetry | `telemetry.log`, `telemetry.mark` |
| session | `session.start`, `session.receive`, `session.append`, `session.send`, `session.compact`, `session.load`, `session.state`, `session.stop`, `session.attach`, `session.detach`, `session.measure`, `session.end` |
| 読み込み | `plugin.register`, `engine.create` |
| turn | `turn.start`, `turn.step` (stream), `turn.complete` |

このうち `tool.call` / `tool.check` / `prompt.submit` / `prompt.fill` / `prompt.suggest` / `prompt.compose` / `command.run` / `config.set` / `agent.spawn` / `session.send` / `session.compact` / `session.load` / `session.append` / `telemetry.log` / `telemetry.mark` / `ui.scroll` / `ui.focus` は plugin も `$` から呼べ、engine 自身の呼び出しと同じ chain を通る (呼んだ hook だけ飛ばされる)。

### `$` の操作 (op event)

plugin (engine 自身や built-in も含む) の `$` 呼び出しがそのまま event になる。hook すれば他 plugin の呼び出しを書き換え・拒否・代答・監査できる。

| noun | event |
|---|---|
| model / audio / mcp | `model.complete`, `model.classify`, `model.fork`, `audio.play`, `audio.speak`, `mcp.call`, `mcp.connect` |
| session / turn / prompt | `session.cwd`, `session.root`, `session.model`, `session.turns`, `session.id`, `session.messages`, `session.repo`, `session.surface`, `session.surfaces`, `session.authorize`, `session.identity`, `session.usage`, `session.version`, `turn.abort`, `prompt.read` |
| tool / command / config / agent | `tool.list`, `tool.register`, `command.list`, `command.register`, `config.list`, `agent.list`, `agent.register` |
| ui | `ui.toast`, `ui.status`, `ui.log`, `ui.notice`, `ui.invalidate`, `ui.open`, `ui.close`, `ui.panes`, `ui.selection`, `ui.copy`, `ui.notify`, `ui.blit` |
| fs / store / state | `fs.read`, `fs.write`, `fs.list`, `fs.exists`, `fs.stat`, `fs.ancestors`, `store.get`, `store.set`, `store.delete`, `store.keys`, `state.get`, `state.set` |
| clock / http / process / settings / env | `clock.now`, `clock.sleep`, `clock.after`, `clock.every`, `http.fetch`, `process.run`, `process.spawn` (stream), `process.open`, `process.send`, `process.end`, `process.read`, `process.signal`, `process.close` (2.1.336 から), `settings.read`, `env.get`, `env.set` |

plugin が `engine.create` で足した noun の method も `<noun>.<method>` の event になる (結果は `{ value }` / `{ deny }`)。

### command hook の event (`classic.*`)

`classic.PreToolUse`, `classic.PostToolUse`, `classic.PostToolUseFailure`, `classic.PostToolBatch`, `classic.PermissionRequest`, `classic.PermissionDenied`, `classic.UserPromptSubmit`, `classic.UserPromptExpansion`, `classic.SessionStart`, `classic.SessionEnd`, `classic.Setup`, `classic.Stop`, `classic.StopFailure`, `classic.Interrupt` (2.1.335 から), `classic.SubagentStart`, `classic.SubagentStop`, `classic.PreCompact`, `classic.PostCompact`, `classic.PreModelSwitch`, `classic.PostModelSwitch`, `classic.Notification`, `classic.MessageDisplay`, `classic.Elicitation`, `classic.ElicitationResult`, `classic.TeammateIdle`, `classic.TaskCreated`, `classic.TaskCompleted`, `classic.ConfigChange`, `classic.InstructionsLoaded`, `classic.WorktreeCreate`, `classic.WorktreeRemove`, `classic.CwdChanged`, `classic.FileChanged`, `classic.DirectoryAdded`。

- engine がその classic hook を走らせる地点で、settings hook の有無に関係なく発火する
- `e` は command hook の stdin と同じ JSON。`classic.PreToolUse` だけは `tool.call` と同じ envelope (`tool` / `tool_use_id` / 引数を平たく)
- chain は「managed settings の hook → hooks module → 他の settings hook (core)」の順で、managed の block は全 module より上で chain を終える

### pattern での選び方

- `on('*')` は全 event (plugin の noun の event も含む) を見る。自分のフレームには再入しない
- `on('classic.*')` のように namespace で選べる。`on('!tool.*')` は否定
- `$.process.open` の `open` と `send` は、`*` や glob の hook には `process.spawn` としてだけ届く (名前の `process.open` / `process.send` は名指した hook だけが聞く。2.1.336 で実測)。`end` / `read` / `signal` / `close` は `*` にも名前で届く
- installed plugin では `*` と否定は telemetry の event を選ばない。`telemetry.log` か `telemetry.*` と名指しする
- `tool.check` / `prompt.compose` / `prompt.autocomplete` は、読み込まれた plugin のどれかが hook している時だけ engine が上げる。hook を足すと、その event が全 tool call・全 system prompt の描画で走るようになる

## 1 turn の実測時系列 (対話、prompt → Bash 1 回 → 応答)

Bash は `echo` で engine が allow したためダイアログ無し。`ui.render` の括弧は component。mod 自身の log 処理が起こした `ui.log` / `fs.read` / `fs.write` は省いた。読み込んでいた mod は built-in と `on('*')` の観測 mod。

| 経過 ms | event | 補足 |
|---|---|---|
| 2483 | `prompt.edit` | 入力 1 回。`origin: composer` |
| 2486 | `ui.render` (PromptHint) | |
| 2916 | `agent.offer` ×6 | Enter の後、利用可能な agent ごと |
| 2917 | `prompt.submit` | `origin: composer` |
| 2921 | `ui.render` (UserMessage / Spinner / AbovePrompt / PromptHint) | |
| 2923 | `classic.UserPromptSubmit` | |
| 2925 | `turn.start` | |
| 2927 | `attribution.text` ×2 | commit / PR 用の Co-Authored-By 等 |
| 2929 | `turn.step` (index 0) | |
| 2930 | `prompt.attachment` | environment 等。`origin: engine` |
| 4335 | `ui.render` (ToolUse / Spinner) | model の tool_use が stream で見えた時点 |
| 4759 | `tool.call` | |
| 4768 | `classic.PreToolUse` | |
| 4770 | `tool.check` | ask ならこの後に `classic.PermissionRequest` → ダイアログ |
| 4906 | `classic.PostToolUse` | |
| 4909 | `classic.PostToolBatch` | |
| 4913 | `ui.render` (ToolUse / ToolResult) | |
| 4914 | `agent.offer` ×6 → `attribution.text` ×2 → `turn.step` (index 1) → `prompt.attachment` | 2 回目の model 呼び出し |
| 5976 | `ui.render` (AssistantMessage) | |
| 5994 | `classic.MessageDisplay` | |
| 5996 | `classic.Stop` | |
| 6001 | `turn.complete` | `answer`, `durationMs`, `reason`, `usage` |
| 6002 | `session.measure` | context tokens / window / percent、cost |
| 6006 | `ui.render` (TurnDuration / AbovePrompt / PromptHint) | |
| 66003 | `classic.Notification` | 応答完了の 60 秒後、`notification_type: idle_prompt` |

1 turn の件数は 72 件で、そのうち `ui.render` が 30 件 (Spinner 9、PromptHint 6、ToolUse 4 ...)、`agent.offer` が 12 件を占める。`ui.render` を無条件に hook すると頻度が高いので、matcher (`{ component: 'UserMessage' }` 等) で絞る。component は `AskUserQuestion` / `UserMessage` / `AssistantMessage` / `ToolUse` / `ToolResult` / `ToolGroup` / `ToolProgress` / `CommandOutput` / `Spinner` / `TurnDuration` / `InfoNotice` / `SessionMode` / `PromptHint` / `AbovePrompt` / `Pane`。

起動フェーズ (最初の prompt より前) は `engine.create → command.describe → ui.render → session.start → classic.SessionStart → ...` の順で約 270 件。`command.describe` が約 90 件、built-in の `telemetry` の `env.get` が約 140 件出る。`prompt.section` (system prompt の各節) と `tool.describe` の大半は最初の prompt の処理中に出る。

## 主な event の `e` の例

| event | `e` |
|---|---|
| `session.start` | `{ cwd, surface: 'terminal', isInteractive: true }` |
| `prompt.edit` | `{ origin: { kind: 'composer' }, key?, text, cursor, start, end, inputText }` |
| `prompt.submit` | `{ text, wait: false, origin: { kind: 'composer' }, command?, isMeta?, attachments?, context?, turnId? }` |
| `turn.start` | `{ text, turnId, agentId? }` (`agentId` は subagent / teammate の turn だけ) |
| `turn.step` | `{ turnId, index, model, effort?, messageCount, agentId? }` |
| `tool.call` | `{ tool: 'Bash', tool_use_id, command, description, agentId?, requestMeta? }` (tool の引数が平たく入る) |
| `tool.check` | `{ tool: 'Bash', input: { command, description }, tool_use_id?, agentId?, ceiling? }` |
| `turn.complete` | `{ answer, durationMs, isAborted, turnId, agentId?, reason: 'answer', usage }` |
| `session.measure` | `{ context: { tokens, window, percent }, rateLimits, cost: { usd }, changed }` |
| `session.receive` | `{ origin: { kind: 'peer', plugin? }, text: '<cross-session-message ...>...' }` |
| `session.send` | `{ to, text, origin: { kind: 'model' }, agentId? }` |
| `session.append` | `{ message: { type, name?, role?, isMeta?, content }, door, origin, uuid, agentId? }` |
| `engine.create` | `{ plugins: [...] }` (この時点の `$` は空なので `*` hook から `$` に触らない) |

## 対話と `-p` の差

| 項目 | 対話 | `-p` |
|---|---|---|
| module の読み込み | `worker` | 同じ |
| `session.start` の `e` | `surface: 'terminal', isInteractive: true` | `surface: null, isInteractive: false` |
| 起動時の `session.start` と `classic.SessionStart` の順 | 実測: 同じ ms か 1 ms 差で dispatch、`session.start` が先 (2.1.299) | 実測: `classic.SessionStart` が 13〜16 ms 先 (2.1.299) |
| 起動時の `classic.SessionStart` の中の `$.session.append` | 実測: 通る (2.1.299) | 実測: `refused: this session keeps no conversation to append to` で reject (startup / resume)。`session.start` の後なら通る (2.1.299) |
| `prompt.submit` の `origin` | `composer` | `sdk` |
| `$.prompt.read()` | composer の中身 | `{ text: '', cursor: 0 }` |
| `$.prompt.fill()` | `isFilled: true` | `{ isFilled: false, refusal: 'no_composer' }` |
| `$.ui.ask()` | ダイアログ | reject (`no tool named "AskUserQuestion" in this session`) |
| `ui.render` / `prompt.edit` / `classic.Notification` / `session.authorize` | 出る | 出ない |
| `session.end` | 出る | 出る。`reason: 'other'` |
| tool の流れ | `tool.call → PreToolUse → tool.check → PostToolUse → PostToolBatch` | 同じ |
| 未 trust の cwd | trust 承諾まで module を読まない | trust 確認なしで読む |

## 意味論の注意

- `session.start` は「プロセスごと・plugin の読み込みごとに 1 回」で、最初の 1 回は await される (ここでの `$.tool.register` は turn 1 に間に合う)。後の回 (enable・worker の再起動・hot-reload) はその plugin の hook だけが走る。reload では変わった module だけ (どれかが `engine.create` / `plugin.register` を hook していれば全部)。`e` に startup と resume を分ける欄は無い。実測: `--resume` / `--continue` は新しい process なので毎回起きる (2.1.299)
- 実測: hot reload でも `register` → `engine.create` → `session.start` が走り、`$.state` は reload 前の値のまま残る (2.1.299)。`session.start` で無条件に会話へ足す処理は reload のたびに重複する
- `/clear` では `session.start` は起きない (`session.end` が `reason: 'clear'` で起き、process は新しい session id で続く)。`/clear` と `/resume` を拾うには `session.end` の `reason` か、`command.run` を `{ command: ['clear', 'resume'] }` で hook して `await next(e)` の後に状態を捨てる (built-in `diff` の形)。止めたいなら下の `session.load`
- `session.load` は会話を差し替える直前に起きる: `/resume`・`/clear`・`/branch`・`/btw`・`/rewind`・plan の差し替えと、plugin の `$.session.load`。`e` は `{ id }` (resume) / `{ messages: [] }` (clear) / `{ messages }` (branch) / 両方 (rewind) で pinned。`next(e)` の前に `{ skip: reason }` を返すと差し替わらない。失敗した guard は飛ばされて差し替わるので、止める hook には `.catch(($, e, next) => next.called ? next(e) : { skip: 'no' })` を付ける (型定義)。実測 (2.1.333): `/clear` は `session.load` (`{ messages: [] }`、`next.origin` は engine) → `session.end (clear)` の順で、`{ skip: 'probe-333 veto' }` を返すと画面に `Not cleared · probe-333 veto` と出て session id も会話も変わらない。`/resume <sid>` は `{ id }`。`$.session.load({ messages })` (branch) は新しい session id に移り、元の id で `session.end (reason: resume)` が起き、画面に `Branched session. You're now in the new one (...)` と出る。`$.session.load` は turn・ダイアログの最中、端末以外では reject (型定義)。実機では command の hook が返った後に呼んだ
- `session.state` は session のしていることが変わった時に起きる観測専用の event: `{ status: 'busy' | 'waiting' | 'idle', waitingFor? }` (`waitingFor` は `permission prompt` / `input needed` / `dialog open` / `goal proposal` / `sandbox request` / `worker request`)。変化の時だけ、束になったら最新に畳まれ、plugin の読み込み時の idle は上げない。hosted server では起きない。`$.session.info().state` が同じ値を hook の有無に関係なく返す (型定義)。実測 (2.1.333): 対話は idle で始まり、prompt・slash command・`/compact`・`/clear` ごとに busy → idle、permission ダイアログで `{ status: 'waiting', waitingFor: 'permission prompt' }`。`-p` は `session.start` の時点で既に busy (`$.session.info().state` も busy) で、終わりに idle。`turn.complete` の hook の中で読む `$.session.info().state` はまだ busy のことが多い (idle はその後に上がる)。background の agent が走る間と、入力を閉じた headless が background shell を待つ間も busy (型定義)
- `*` と `session.*` の hook は `session.state` と `session.load` も聞く (2.1.333 で実測)。`session.state` は turn ごとに 2 回以上起きるので、全 event を記録する mod は量が増える
- 実測: `/clear` は `command.run (clear)` → `classic.SessionEnd (reason: clear、前の id)` → `session.end (reason: clear)` → `classic.SessionStart (source: clear、新しい id)` → `command.run` の `next(e)` が resolve の順。module は読み直されず、`command.run` の after で読む `$.session.id()` は新しい id (2.1.299)
- 実測: session の中の `/resume <sid>` は `command.run (resume)` → `classic.SessionEnd` → `session.end (reason: resume、前の id)` → `classic.SessionStart (source: resume、再開した id)` → `command.run` の resolve の順で、`session.start` は起きない。after で読む `$.session.id()` は再開した id (2.1.299)
- 実測: `/compact` は `command.run (compact)` → `session.compact (trigger: manual)` → `classic.PreCompact` → `classic.SessionStart (source: compact、同じ id)` → `classic.PostCompact` → `session.compact` の resolve → `command.run` の resolve の順。自動 compact は `turn.start` の後、その turn の最初の request の前に起き、`command.run` を通らない (2.1.299)
- 実測 (2.1.333): `/compact` が会話に残す行の `session.append` の door は、`compact_boundary` の notice と要約の user 行が `compaction`、`<local-command-caveat>` と `<command-name>/compact</command-name>` の行が `command`、`<local-command-stdout>Compacted ...</local-command-stdout>` の行が `compaction` (origin は engine)。`/compact` の出力を door `command` の matcher で拾っていた hook は、出力の行を取りこぼす
- 実測: `/model` は picker でも引数付きでも `command.run (model)` を通り、after は `classic.PostModelSwitch` の後に resolve する。`config.set` (`key: 'model'`) は既定として保存する時だけ起き、picker の「この session だけ」では起きない (2.1.299)
- 起動直後と reload 直後は `session.start` より先に `ui.render` hook が走る (reload では既存の全 UserMessage が再 render される)。`session.start` で初期化する module 変数は、`ui.render` hook では初期値のままのことがある (実測)
- `session.stop` は人の Stop で起きる観測専用の event: `{ isTurnRunning, source, via }` (`source` と `via` は 2.1.335 から、pinned)。`next(e)` は `{ isTurnRunning }` で、hook が何をしても Stop は進む。実測: 対話の turn 中の Esc と Ctrl+C は `{ isTurnRunning: true, source: 'user', via: 'terminal' }` (2.1.336)。stream-json (2.1.336 / 2.1.335) の `control_request` `interrupt` は `via: 'client'` で `source: 'user'`、frame の最上位に `interrupted_by: "session"` / `"system"` (SDK の `interrupt({ interruptedBy })` が付ける `@internal` の欄) があると `source` がその値になる。turn が無い時の stream-json の interrupt は `isTurnRunning: false` で起きる (型定義は「端末では turn が無ければ起きない」)。permission ダイアログの拒否・PermissionRequest hook の拒否・`$.turn.abort` では起きない。2.1.334 は `{ isTurnRunning }` だけ。別 session の Claude が実際に `source: 'session'` の Stop を送る経路は未確認
- `classic.Interrupt` (settings の hook event `Interrupt`、2.1.335 から) は main の turn が中断で終わった時に 1 回起き、出力は無視される。`e` は共通欄に `source` / `reason` (`stop` / `permission_denied` / `rewind` / `other`) / `via?`。実測 (対話は 2.1.336、stream-json と `$.turn.abort` は 2.1.336 / 2.1.335): Esc・Ctrl+C は `user` / `stop` / `terminal`、permission ダイアログの Esc での拒否は `user` / `permission_denied` / `terminal`、PermissionRequest hook の `{ behavior: 'deny', interrupt: true }` は `system` / `permission_denied` (`via` 無し)、stream-json の interrupt は `session.stop` と同じ `source` で `stop` / `client`、`$.turn.abort` は `system` / `other` (`via` 無し)。turn の無い時の interrupt では起きない。settings の matcher は `source` に当たり、mod の `classic.Interrupt` は settings に `Interrupt` の hook が無くても上がる。turn の中断を漏れなく拾うなら `session.stop` でなくこちら。`rewind` は未確認
- `session.start` の hook の中では `on()` を呼べる (2.1.335 から。2.1.334 は `after register() returned: on() is for register(); a hook may not register hooks` で throw)。外部 (`$.http.fetch`・MCP・設定) を見てから hook を足す用途。登録した hook はその plugin の先の hook の内側に座り、最初の turn から聞き、その `session.start` の hook が後で throw しても残る。`engine.create` / `plugin.register` / `session.start` を選ぶ pattern (`session.*` も) は throw (`a hook on session.start is for register()`)、`session.start` が settle した後 (timer 等) の `on()` も throw (`on() is for register() and a running session.start hook`)。最初の `session.start` で登録した `classic.SessionStart` は聞き逃した start (`source: 'startup'`) を 1 回聞く (hot reload の後の load では聞かない)。reload では `register` からやり直して `session.start` が登録し直すので、hook は重複しない (`-p` は 2.1.336 / 2.1.335、対話と reload は 2.1.336 で実測)
- `session.end` の `reason` は `prompt_input_exit` (/exit・ctrl+c・ctrl+d) / `clear` / `resume` / `logout` / `other` (`-p` の完了・SIGINT / SIGTERM / SIGHUP・`/tui` 等の自己再起動) / `unload` (その plugin だけが off・uninstall された。その plugin の hook だけが聞き、session は続く)。予算は chain 全体で既定 1.5 秒。`kill -9` では起きない (実測)。実測 (2.1.333): local folder の marketplace から入れた plugin を対話の `/plugin disable <name>@<marketplace>` で off にすると、menu に `Turned off <name>. Applies when you close this menu.` と出た時点で `reason: 'unload'` が届く。hooks.json から module を外す reload では起きない (型定義も reload・update では何も上げないと書く)
- `turn.start` / `turn.step` / `turn.complete` は main loop と subagent・teammate の turn の両方で起きる。区別は `e.agentId` (main では無い)。agent の spawn の内側にいた hook はその agent の `turn.start` / `turn.step` を聞かないが、`turn.complete` は spawner を含む全 hook が聞く
- `prompt.submit` の `next(e)` は model の応答を待たず、prompt が session に入り turn が始まった時点 (実測で数 ms)、または実行中の turn の後ろに queue された時点で resolve する
- 実測: tool の実行中に人が Enter すると、その時点で `prompt.submit` と `classic.UserPromptSubmit` が起き、`next(e)` は 9〜15 ms で resolve する。queue された prompt は別の turn にならず、実行中の turn の次の request で tool_result と同じ user message に `The user sent a new message while you were working: ...` として入る (2.1.299)
- 実測: queue された prompt の transcript の `queued_command` 行と `session.append` は、Enter の時点でなく model に渡る時点で現れる (2.1.291)。応答の stream 中の Enter は未確認
- `prompt.submit` の `e.origin.kind` は閉じた集合: `composer` / `bridge` / `sdk` / `task-notification` / `scheduled-trigger` / `peer` / `peer-send-message` / `projects-relay` / `channel` (`server` 付き) / `coordinator` / `observer` / `observer-activity` / `auto-continuation` / `unclassified` / `slack-ping` / `plugin` (`name`、`asUser?`)。hook は origin を設定できない (`$.prompt.submit` は `{ kind: 'plugin', name }` になる)
- 別セッションからの配送は `session.receive` を queue の前に通る。`next({ ...e, text })` で書き換え、`{ consumed: reason }` で握りつぶせる (model にも画面にも出ない)。同じ config home の SendMessage も、UDS に直接書いた frame も `origin: { kind: 'peer' }` になり、送り手の `$.session.send` だと `plugin` が付く (送り手の自己申告で、guard の鍵にしない)。agent team の mailbox 経由は `teammate` (送り手の名前) と `isVerified` が付く。続く `prompt.submit` は `peer` (plugin は落ちる、実測)
- `ui.render` の `UserMessage` は `props.from.name` に envelope の `from-name`、`props.text` に envelope を剥がした本文を持つ (実測)
- `*` hook から見える自 plugin の `$` 呼び出しは、hook の中から呼んだものだけ。`$.clock.every` 等の timer callback から呼んだものは見えない (実測)
- plugin 自身の `$.session.send` は自 plugin の `session.send` hook を通らない (`skipped: re-entry`)
- `$.ui.notify` の通知は `ui.notify` と `classic.Notification` の両方で聞こえる。聞いて timer から通知し直す mod 同士は無限に反響し、engine は止めない
- 対話 session は応答完了の 60 秒後に `classic.Notification` (`idle_prompt`) を出す (実測)

## 2026-10-14 時点の未確認

- 「hook している plugin がある時だけ上がる」event (`tool.check` / `prompt.compose` / `prompt.autocomplete`) に対して `on('*')` や glob の登録が「hook している」に数えられるか (時系列の実測では `*` だけの観測 mod で `tool.check` が出ていた)
