# Claude Mods の event と発火順

hook できる event の全一覧、1 turn の実測時系列、対話と `-p` の差異、および event ごとの意味論上の注意点をまとめる。event ごとの `e`・戻り値・書き換え可能欄の詳細は [capabilities.md](capabilities.md)（engine event）と [capabilities-ops-classic.md](capabilities-ops-classic.md)（op event・`classic.*`）を参照。

本稿の根拠バージョン:
- event 一覧と基本意味論: Claude Code 2.1.299 型定義（`EngineEventOf` / `OpEventOf` / `ClassicEventOf`）
- 1 turn の時系列と対話 / `-p` の差: 2.1.284 実機で `on('*')` により採取
- `session.state` / `session.load`、`/clear`・`/resume`・`/compact`: 2.1.333 型定義および実機（代役 API 向けの対話・`-p`）
- `session.stop`（`source` / `via`）、`classic.Interrupt`、`session.start` 内の `on()`: 2.1.335 / 2.1.336 型定義および実機
- `process.open` 系 op、`tool.offer` / `tool.judge` / `agent.report` / `prompt.change` / `ui.tip` / `ui.offer` / `ui.pointer` / `vcs.*` と新規 op: 2.1.336 型定義、代役 API 向け実機、および ccmsg が実 session（2.1.334〜2.1.336）で採取した `e` 標本の key 構造
- `ui.key` の値と chord の扱い: 2.1.337 型定義および実機（2.1.336 と比較）
- `from` 付き `model.complete` の `model.fork`: 2.1.339 型定義および実機（代役 API）

## event の 3 系統

### engine が起こす event

| 区分 | event |
|---|---|
| tool | `tool.call`, `tool.run`（`$.tool.register` した tool への応答。`*` や glob にはマッチしない）, `tool.check`, `tool.judge`, `tool.offer`, `tool.describe` |
| 描画・操作 | `ui.render`, `ui.resolve`, `ui.press`, `ui.input`, `ui.select`, `ui.message`, `ui.fault`, `ui.scroll`, `ui.focus`, `ui.pointer`, `ui.tip`, `ui.offer`, `ui.key`（端末の prompt・pane・band でのキー入力。後述） |
| agent | `agent.offer`, `agent.spawn`, `agent.report` |
| prompt | `prompt.submit`, `prompt.fill`, `prompt.suggest`, `prompt.edit`, `prompt.change`, `prompt.autocomplete`, `prompt.section`, `prompt.context`, `prompt.compose`, `prompt.attachment`, `prompt.mention` |
| command / config / skill | `command.run`, `command.describe`, `config.set`, `config.describe`, `skill.prompt`, `attribution.text` |
| telemetry | `telemetry.log`, `telemetry.mark` |
| session | `session.start`, `session.receive`, `session.append`, `session.send`, `session.compact`, `session.load`, `session.state`, `session.stop`, `session.attach`, `session.detach`, `session.measure`, `session.end` |
| 読み込み | `plugin.register`, `engine.create` |
| turn | `turn.start`, `turn.step`（stream）, `turn.complete` |
| vcs | `vcs.detect`, `vcs.diff`, `vcs.isolate`, `vcs.list`, `vcs.status`, `vcs.release` |

このうち `tool.call` / `tool.check` / `prompt.submit` / `prompt.fill` / `prompt.suggest` / `prompt.compose` / `command.run` / `config.set` / `agent.spawn` / `session.send` / `session.compact` / `session.load` / `session.append` / `telemetry.log` / `telemetry.mark` / `ui.scroll` / `ui.focus` / `vcs.*`（`$.vcs`）は plugin も `$` から呼べ、engine 自身の呼び出しと同じ chain を通る（呼び出し元の hook 自身のみスキップされる）。

### `$` の操作（op event）

plugin（engine 本体や built-in を含む）の `$` 呼び出しはすべて同名の event として発火する。hook すれば他 plugin の呼び出しを書き換え・拒否・代答・監査できる。

| noun | event |
|---|---|
| model / audio / mcp | `model.complete`, `model.classify`, `model.fork`, `audio.play`, `audio.speak`, `mcp.call`, `mcp.connect` |
| session / turn / prompt | `session.cwd`, `session.root`, `session.model`, `session.turns`, `session.id`, `session.messages`, `session.repo`, `session.surface`, `session.surfaces`, `session.info`, `session.machine`, `session.redact`, `session.waitUntil`, `session.authorize`, `session.identity`, `session.usage`, `session.version`, `turn.abort`, `prompt.read` |
| tool / command / config / agent | `tool.list`, `tool.register`, `command.list`, `command.register`, `config.list`, `agent.call`, `agent.list`, `agent.limits`, `agent.register` |
| ui / theme | `ui.toast`, `ui.status`, `ui.log`, `ui.notice`, `ui.invalidate`, `ui.open`, `ui.close`, `ui.panes`, `ui.place`, `ui.view`, `ui.selection`, `ui.copy`, `ui.notify`, `ui.cancelNotify`, `ui.blit`, `theme.set`, `theme.clear`（`$.ui.render` は `ui.render` として発火） |
| fs / store / state / wasm | `fs.read`, `fs.write`, `fs.remove`, `fs.rename`, `fs.copy`, `fs.list`, `fs.exists`, `fs.stat`, `fs.ancestors`, `store.get`, `store.set`, `store.delete`, `store.keys`, `state.get`, `state.set`, `wasm.compile` |
| clock / http / process / settings / env | `clock.now`, `clock.sleep`, `clock.after`, `clock.every`, `http.fetch`, `process.run`, `process.spawn`（stream）, `process.open`, `process.send`, `process.end`, `process.read`, `process.signal`, `process.close`（2.1.336 から）, `process.hookEnv`, `settings.read`, `env.get`, `env.set` |

- plugin が `engine.create` で追加した noun の method も `<noun>.<method>` event になる（結果は `{ value }` / `{ deny }`）。
- `$.http.stream` は `http.fetch`、`$.model.stream` は `model.complete`、`$.prompt.paint` は `prompt.paint`、`$.vcs.*` は同名の engine event として発火する（2.1.336 実測、`*` 標本）。
- `from` 付きの `$.model.complete` / `$.model.stream` は `model.complete` に続いてその内側で `model.fork`（`e` は `{ prompt }` だけ）でも発火する（2.1.339 実測、`*` 標本）。
- 2.1.336 のバイナリは型定義に無い event `turn.recache` / `ui.title` / `ui.verbs` も dispatch する（built-in の `cc-plugin-title-mark` / `cc-plugin-terminal-progress` が `ui.title`、`cc-plugin-verbs` が `ui.verbs` を hook）。ユーザー製 mod がこれらを名指すと validate も読み込みも `"ui.title" is not an event` で拒否される（2.1.336 実測）。

### command hook の event（`classic.*`）

`classic.PreToolUse`, `classic.PostToolUse`, `classic.PostToolUseFailure`, `classic.PostToolBatch`, `classic.PermissionRequest`, `classic.PermissionDenied`, `classic.UserPromptSubmit`, `classic.UserPromptExpansion`, `classic.SessionStart`, `classic.SessionEnd`, `classic.Setup`, `classic.Stop`, `classic.StopFailure`, `classic.Interrupt`（2.1.335 から）, `classic.SubagentStart`, `classic.SubagentStop`, `classic.PreCompact`, `classic.PostCompact`, `classic.PreModelSwitch`, `classic.PostModelSwitch`, `classic.Notification`, `classic.MessageDisplay`, `classic.Elicitation`, `classic.ElicitationResult`, `classic.TeammateIdle`, `classic.TaskCreated`, `classic.TaskCompleted`, `classic.ConfigChange`, `classic.InstructionsLoaded`, `classic.WorktreeCreate`, `classic.WorktreeRemove`, `classic.CwdChanged`, `classic.FileChanged`, `classic.DirectoryAdded`。

- engine が該当 classic hook を実行する地点で、settings hook の有無に関係なく発火する。
- `e` は command hook の stdin JSON と同一。例外として `classic.PreToolUse` のみ `tool.call` と同じ envelope（`tool` / `tool_use_id` / tool 引数をフラット展開）になる。
- 実行順は「managed settings hook → hooks module → その他 settings hook（core）」で、managed 側が block すると全 module より手前で chain が終了する。

### pattern での選び方

- `on('*')` は全 event（plugin が追加した noun の event を含む）にマッチする。自身のフレームには再入しない。
- `on('classic.*')` のように namespace glob で絞れる。`on('!tool.*')` は否定。
- `$.process.open` の `open` と `send` は、`*` や glob hook には `process.spawn` としてのみ届く（`process.open` / `process.send` は名前指定の hook だけが受ける。2.1.336 実測）。`end` / `read` / `signal` / `close` は `*` にも固有の名で届く。
- installed plugin では `*` と否定は telemetry event にマッチしないため、`telemetry.log` または `telemetry.*` を明示する。
- `tool.check` / `prompt.compose` / `prompt.autocomplete` は、読み込まれた plugin のいずれかが hook している時のみ engine が発火させる。これらを hook すると全 tool call や全 system prompt 組み立て時に event が走るようになる。

## 1 turn のライフサイクルと実測時系列

```mermaid
flowchart TD
  Edit["prompt.edit (打鍵)"] --> Sub["prompt.submit"]
  Sub --> CUPS["classic.UserPromptSubmit"]
  CUPS --> TS["turn.start"]
  TS --> Step0["turn.step (index 0) + prompt.attachment"]
  Step0 -->|"tool_use あり"| TC["tool.call -> classic.PreToolUse -> tool.check"]
  TC -->|"ask なら classic.PermissionRequest -> ダイアログ"| PostT["classic.PostToolUse -> classic.PostToolBatch"]
  PostT --> Step1["turn.step (index 1) + prompt.attachment"]
  Step0 -->|"tool_use なし"| Stop
  Step1 --> Stop["classic.MessageDisplay -> classic.Stop"]
  Stop --> Comp["turn.complete -> session.measure"]
  Comp -->|"60秒後 (対話)"| Idle["classic.Notification (idle_prompt)"]
```

以下は対話 session で「prompt 入力 → Bash（`echo`、engine が allow したためダイアログなし）1 回 → 応答」を実測した時系列である。`ui.render` の括弧内は component 名、観測 mod 自身の `ui.log` / `fs.read` / `fs.write` は除外している（構成: built-in + `on('*')` 観測 mod）。

| 経過 ms | event | 補足 |
|---|---|---|
| 2483 | `prompt.edit` | 入力 1 回。`origin: composer` |
| 2486 | `ui.render`（PromptHint） | |
| 2916 | `agent.offer` ×6 | Enter 後、利用可能な agent ごとに発火 |
| 2917 | `prompt.submit` | `origin: composer` |
| 2921 | `ui.render`（UserMessage / Spinner / AbovePrompt / PromptHint） | |
| 2923 | `classic.UserPromptSubmit` | |
| 2925 | `turn.start` | |
| 2927 | `attribution.text` ×2 | commit / PR 用の Co-Authored-By 等 |
| 2929 | `turn.step`（index 0） | |
| 2930 | `prompt.attachment` | environment 等。`origin: engine` |
| 4335 | `ui.render`（ToolUse / Spinner） | model の `tool_use` が stream で到達した時点 |
| 4759 | `tool.call` | |
| 4768 | `classic.PreToolUse` | |
| 4770 | `tool.check` | ask ならこの後に `classic.PermissionRequest` → ダイアログ |
| 4906 | `classic.PostToolUse` | |
| 4909 | `classic.PostToolBatch` | |
| 4913 | `ui.render`（ToolUse / ToolResult） | |
| 4914 | `agent.offer` ×6 → `attribution.text` ×2 → `turn.step`（index 1）→ `prompt.attachment` | 2 回目の model 呼び出し |
| 5976 | `ui.render`（AssistantMessage） | |
| 5994 | `classic.MessageDisplay` | |
| 5996 | `classic.Stop` | |
| 6001 | `turn.complete` | `answer`, `durationMs`, `reason`, `usage` |
| 6002 | `session.measure` | context tokens / window / percent、cost |
| 6006 | `ui.render`（TurnDuration / AbovePrompt / PromptHint） | |
| 66003 | `classic.Notification` | 応答完了の 60 秒後、`notification_type: idle_prompt` |

- 1 turn の総件数は 72 件で、うち `ui.render` が 30 件（Spinner 9、PromptHint 6、ToolUse 4 等）、`agent.offer` が 12 件を占める。`ui.render` は頻度が高いため必ず matcher（`{ component: 'UserMessage' }` 等）で絞る。component 種別は `AskUserQuestion` / `UserMessage` / `AssistantMessage` / `ToolUse` / `ToolResult` / `ToolGroup` / `ToolProgress` / `CommandOutput` / `Spinner` / `TurnDuration` / `InfoNotice` / `SessionMode` / `PromptHint` / `AbovePrompt` / `Pane`。
- 起動フェーズ（最初の prompt より前）は `engine.create → command.describe → ui.render → session.start → classic.SessionStart → ...` の順で約 270 件発火する（`command.describe` 約 90 件、built-in `telemetry` の `env.get` 約 140 件）。`prompt.section`（system prompt の各節）と `tool.describe` の大半は最初の prompt 処理中に発火する。

## 主な event の `e` の例

| event | `e` |
|---|---|
| `session.start` | `{ cwd, surface: 'terminal', isInteractive: true }` |
| `prompt.edit` | `{ origin: { kind: 'composer' }, key?, text, cursor, start, end, inputText }` |
| `prompt.submit` | `{ text, wait: false, origin: { kind: 'composer' }, command?, isMeta?, attachments?, context?, turnId? }` |
| `turn.start` | `{ text, turnId, agentId? }`（`agentId` は subagent / teammate の turn のみ） |
| `turn.step` | `{ turnId, index, model, effort?, messageCount, agentId? }` |
| `tool.call` | `{ tool: 'Bash', tool_use_id, command, description, agentId?, requestMeta? }`（tool 引数がフラットに入る） |
| `tool.check` | `{ tool: 'Bash', input: { command, description }, tool_use_id?, agentId?, ceiling? }` |
| `turn.complete` | `{ answer, durationMs, isAborted, turnId, agentId?, reason: 'answer', usage }` |
| `session.measure` | `{ context: { tokens, window, percent }, rateLimits, cost: { usd }, changed }` |
| `session.receive` | `{ origin: { kind: 'peer', plugin? }, text: '<cross-session-message ...>...' }` |
| `session.send` | `{ to, text, origin: { kind: 'model' }, agentId? }` |
| `session.append` | `{ message: { type, name?, role?, isMeta?, content }, door, origin, uuid, agentId? }` |
| `engine.create` | `{ plugins: [...] }`（この時点の `$` は空のため `*` hook から `$` に触らない） |

## 対話と `-p` の差

| 項目 | 対話 | `-p` |
|---|---|---|
| module の読み込み | `worker` | 同じ |
| `session.start` の `e` | `surface: 'terminal', isInteractive: true` | `surface: null, isInteractive: false` |
| 起動時の `session.start` と `classic.SessionStart` の順 | 実測（2.1.299）: 同一 ms か 1 ms 差で `session.start` が先 | 実測（2.1.299）: `classic.SessionStart` が 13〜16 ms 先 |
| 起動時 `classic.SessionStart` 内の `$.session.append` | 実測（2.1.299）: 成功 | 実測（2.1.299）: `refused: this session keeps no conversation to append to` で reject（startup / resume とも）。`session.start` 後なら成功 |
| `prompt.submit` の `origin` | `composer` | `sdk` |
| `$.prompt.read()` | composer の中身 | `{ text: '', cursor: 0 }` |
| `$.prompt.fill()` | `isFilled: true` | `{ isFilled: false, refusal: 'no_composer' }` |
| `$.ui.ask()` | ダイアログ表示 | reject（`no tool named "AskUserQuestion" in this session`） |
| `ui.render` / `prompt.edit` / `classic.Notification` / `session.authorize` | 発火する | 発火しない |
| `session.end` | 発火する | 発火する（`reason: 'other'`） |
| tool の流れ | `tool.call → PreToolUse → tool.check → PostToolUse → PostToolBatch` | 同じ |
| 未 trust の cwd | trust 承諾まで module を読まない | trust 確認なしで読む |

## 意味論の注意

### session のライフサイクル（`session.start` / `session.load` / `session.end` / `session.state`）

- **`session.start`**: 「プロセスごと・plugin 読み込みごとに 1 回」発火する。初回は await されるため、ここでの `$.tool.register` は turn 1 に間に合う。2 回目以降（enable・worker 再起動・hot-reload）はその plugin の hook のみが走る（reload では変更のあった module のみ。ただしどれかが `engine.create` / `plugin.register` を hook していれば全 module）。`e` に startup と resume を区別する欄はない（実測 2.1.299: `--resume` / `--continue` は新プロセスのため毎回発火）。hot-reload でも `register → engine.create → session.start` が走り `$.state` は維持されるため、`session.start` で無条件に会話へ追記すると reload ごとに重複する（2.1.299 実測）。
- **`session.start` 内での動的 `on()` 登録（2.1.335 から）**: `session.start` hook 実行中にも `on()` を呼べる（2.1.334 は `after register() returned: on() is for register(); a hook may not register hooks` で throw）。外部設定や `$.http.fetch` / MCP を見てから hook を追加する用途向け。追加された hook は同 plugin の既存 hook より内側に配置され、最初の turn から動作し、`session.start` hook が後続で throw しても残る。`engine.create` / `plugin.register` / `session.start` にマッチする pattern（`session.*` 含む）は throw（`a hook on session.start is for register()`）、`session.start` が settle した後の `on()`（timer 等）も throw（`on() is for register() and a running session.start hook`）。初回 `session.start` で登録した `classic.SessionStart` は聞き逃した start（`source: 'startup'`）を 1 回受ける（hot-reload 後では受けない）。reload では `register` から再実行されるため重複しない（`-p` は 2.1.335 / 2.1.336、対話と reload は 2.1.336 で実測）。
- **`session.load`**: 会話を差し替える直前（`/resume`・`/clear`・`/branch`・`/btw`・`/rewind`・plan の差し替え、`$.session.load`）に発火する。`e` は `{ id }`（resume）/ `{ messages: [] }`（clear）/ `{ messages }`（branch）/ 両方（rewind）で全欄 pinned。`next(e)` より前に `{ skip: reason }` を返すと差し替えを中止できる（失敗した guard はスキップされるため `.catch(($, e, next) => next.called ? next(e) : { skip: 'no' })` を付ける。型定義）。
  - 実測（2.1.333）: `/clear` は `session.load`（`{ messages: [] }`、`next.origin` は engine）→ `session.end (clear)` の順で、`{ skip: 'probe-333 veto' }` を返すと画面に `Not cleared · probe-333 veto` と表示され session id も会話も維持される。`/resume <sid>` は `{ id }`。`$.session.load({ messages })`（branch）は新 session id へ移行し、旧 id で `session.end (reason: resume)` が発火、画面に `Branched session. You're now in the new one (...)` と表示される。`$.session.load` は turn・ダイアログ中および端末以外では reject（型定義。実機では command hook の返却後に呼び出した）。
- **`session.state`**: session の状態変化時のみ発火する観測専用 event（`{ status: 'busy' | 'waiting' | 'idle', waitingFor? }`、`waitingFor` は `permission prompt` / `input needed` / `dialog open` / `goal proposal` / `sandbox request` / `worker request`）。連続変化は最新状態に畳まれ、plugin 読み込み時の初期 idle は発火しない。hosted server では発火しない。`$.session.info().state` は hook の有無に関係なく同じ値を返す（型定義）。
  - 実測（2.1.333）: 対話は `idle` で始まり、prompt・slash command・`/compact`・`/clear` ごとに `busy → idle`、permission ダイアログ表示で `{ status: 'waiting', waitingFor: 'permission prompt' }`。`-p` は `session.start` 時点で既に `busy`（`$.session.info().state` も `busy`）で終了時に `idle`。`turn.complete` hook 内で読む `$.session.info().state` はまだ `busy` のことが多い（`idle` はその後に発火）。background agent 実行中や、入力を閉じた headless が background shell を待つ間も `busy`（型定義）。`*` と `session.*` は `session.state` と `session.load` も捕捉するため、全 event 記録 mod ではログ量が増える（2.1.333 実測）。
- **`session.end`**: `reason` は `prompt_input_exit`（`/exit`・Ctrl+C・Ctrl+D）/ `clear` / `resume` / `logout` / `other`（`-p` 完了・SIGINT / SIGTERM / SIGHUP・`/tui` 等の自己再起動）/ `unload`（その plugin 単体の disable・uninstall。該当 plugin の hook のみ発火し session は継続）。時間予算は chain 全体で既定 1.5 秒。`kill -9` では発火しない（実測）。
  - 実測（2.1.333）: ローカルフォルダの marketplace から install した plugin を対話で `/plugin disable <name>@<marketplace>` すると、メニューに `Turned off <name>. Applies when you close this menu.` と出た時点で `reason: 'unload'` が届く。`hooks.json` から module を外す reload や update では発火しない（型定義とも一致）。disable が他 module の全再読み込みを伴う条件は [develop.md](develop.md) の hot-reload 節を参照。

### `/clear`・`/resume`・`/compact`・`/model` の発火順

```mermaid
flowchart LR
  subgraph Clear["/clear (2.1.299、session.load は 2.1.333)"]
    C1["command.run (clear)"] --> C2["classic.SessionEnd (旧id)"]
    C2 --> C3["session.end (clear, 旧id)"]
    C3 --> C4["classic.SessionStart (clear, 新id)"]
    C4 --> C5["command.run resolve"]
    CL["session.load (messages: [])"] -.->|"2.1.333。classic.SessionEnd との前後は未確認"| C3
  end
  subgraph Resume["/resume sid (2.1.299)"]
    R1["command.run (resume)"] --> R2["classic.SessionEnd (旧id)"]
    R2 --> R3["session.end (resume, 旧id)"]
    R3 --> R4["classic.SessionStart (resume, 再開id)"]
    R4 --> R5["command.run resolve"]
  end
  subgraph Compact["/compact (2.1.299)"]
    M1["command.run (compact)"] --> M2["session.compact (manual)"]
    M2 --> M3["classic.PreCompact"]
    M3 --> M4["classic.SessionStart (compact, 同id)"]
    M4 --> M5["classic.PostCompact"]
    M5 --> M6["session.compact -> command.run resolve"]
  end
```

- **`/clear` と `/resume`**: どちらも `session.start` は発火せず、module も再読み込みされない。状態リセットには `session.end` の `reason` を使うか、`command.run` を `{ command: ['clear', 'resume'] }` で hook して `await next(e)` の後に状態を破棄する（built-in `diff` の方式。`command.run` の after で読む `$.session.id()` は既に新しい id / 再開した id。2.1.299 実測）。差し替え自体を止めたい場合は `session.load` を使う。
- **`/compact` と自動 compact**: 手動 `/compact` は上図の順で発火する。自動 compact は `turn.start` の後・その turn の初回 request 前に起き、`command.run` は通らない（2.1.299 実測）。
- **`/compact` が残す行の `session.append` door（2.1.333 実測）**: `compact_boundary` の notice、要約の user 行、および `<local-command-stdout>Compacted ...</local-command-stdout>` の行はすべて `door: 'compaction'`（origin は engine）、`<local-command-caveat>` と `<command-name>/compact</command-name>` の行のみ `door: 'command'`。`/compact` の出力を `door: 'command'` で拾おうとすると出力行を取りこぼす。
- **`/model`（2.1.299 実測）**: picker でも引数付きでも `command.run (model)` を通り、after は `classic.PostModelSwitch` 後に resolve する。`config.set`（`key: 'model'`）は既定値として保存するときのみ発火し、picker の「この session のみ」では発火しない。

### turn・prompt・中断（`turn.*` / `prompt.*` / `session.stop` / `classic.Interrupt`）

- **`turn.start` / `turn.step` / `turn.complete`**: main loop と subagent・teammate の turn の両方で発火する（区別は `e.agentId`、main には無い）。agent spawn の入れ子内にいた hook はその agent の `turn.start` / `turn.step` を受けないが、`turn.complete` は spawner を含む全 hook が受ける。
- **`prompt.submit` の解決タイミングと実行中の Enter**: `next(e)` は model 応答を待たず、prompt が session に入り turn が開始した時点（実測数 ms）または実行中 turn の後ろに queue された時点で resolve する。tool 実行中に人が Enter すると、その時点で `prompt.submit` と `classic.UserPromptSubmit` が発火し 9〜15 ms で resolve され、queue された prompt は別 turn にならず実行中 turn の次の request で `tool_result` と同じ user message に `The user sent a new message while you were working: ...` として入る（2.1.299 実測。transcript の `queued_command` 行と `session.append` は Enter 時点ではなく model へ渡る時点で現れる、2.1.291 実測。応答 stream 中の Enter は未確認）。
- **`prompt.submit` の `e.origin.kind`**: 閉じた集合（`composer` / `bridge` / `sdk` / `task-notification` / `scheduled-trigger` / `peer` / `peer-send-message` / `projects-relay` / `channel`（`server` 付き）/ `coordinator` / `observer` / `observer-activity` / `auto-continuation` / `unclassified` / `slack-ping` / `plugin`（`name`、`asUser?`））。hook は `origin` を設定できない（`$.prompt.submit` は `{ kind: 'plugin', name }`）。
- **`prompt.change`**: `prompt.edit` を通らずに prompt 欄が変化した後に発火する観測専用 event（`{ text, cursor, origin }`、`origin.kind` は `history` / `clear` / `undo` / `plugin`（`name` 付き）/ `app` / `engine`）。実測（2.1.336 対話）: Up 履歴呼び出しで `history`、Ctrl+U と送信後のクリアで `clear`。実 session 標本では `plugin`（`name` 付き）も確認。
- **`session.stop`**: 人の Stop で発火する観測専用 event（`{ isTurnRunning, source, via }`、`source` と `via` は 2.1.335 から、pinned）。`next(e)` は `{ isTurnRunning }` で、hook の返却値によらず Stop は進行する。
  - 実測（2.1.336）: 対話の turn 中の Esc / Ctrl+C は `{ isTurnRunning: true, source: 'user', via: 'terminal' }`。stream-json（2.1.335 / 2.1.336）の `control_request` `interrupt` は `via: 'client'` / `source: 'user'` で、frame 最上位に `interrupted_by: "session"` または `"system"`（SDK の `interrupt({ interruptedBy })` が付ける `@internal` 欄）があれば `source` に反映される。turn が無いときの stream-json interrupt は `isTurnRunning: false` で発火（型定義では「端末では turn が無ければ発火しない」）。permission ダイアログ拒否・PermissionRequest hook 拒否・`$.turn.abort` では発火しない。2.1.334 は `{ isTurnRunning }` のみ。別 session の Claude が `source: 'session'` の Stop を送る実経路は未確認。
- **`classic.Interrupt`（2.1.335 から、settings の `Interrupt` hook）**: main の turn が中断で終了した際に 1 回発火する（出力は無視される）。`e` は共通欄に加え `source` / `reason`（`stop` / `permission_denied` / `rewind` / `other`）/ `via?`。
  - 実測（対話は 2.1.336、stream-json と `$.turn.abort` は 2.1.335 / 2.1.336）: Esc・Ctrl+C は `user` / `stop` / `terminal`、permission ダイアログの Esc 拒否は `user` / `permission_denied` / `terminal`、PermissionRequest hook の `{ behavior: 'deny', interrupt: true }` は `system` / `permission_denied`（`via` なし）、stream-json interrupt は `session.stop` と同じ `source` で `stop` / `client`、`$.turn.abort` は `system` / `other`（`via` なし）。turn が無いときの interrupt では発火しない。settings の matcher は `source` に当たり、mod の `classic.Interrupt` は settings に hook が無くても発火する。turn 中断を漏れなく拾うには `session.stop` ではなくこちらを使う（`rewind` は未確認）。

### tool・agent・VCS（`tool.offer` / `tool.judge` / `agent.report` / `vcs.*`）

- **`tool.offer`**: loop の初回 request 前に tool ごとに 1 回（`e.for: 'list'`）、model がその tool を呼んだ際にもう 1 回（`for: 'call'`）発火する。`e` は `{ tool, provider: { plugin, tier }, for, agentId?, subagentType? }`。`{ isOffered: false }` は `list` ではその loop の model から tool を隠し（compaction・resume 含む）、`call` ではその呼び出しのみ拒否する。回答を変えても新 thread か compaction まで反映されない（`breakPromptCache: true` を付けた場合を除く）。`$.tool.call` や子 agent への継承は止めない（型定義）。実測（2.1.336、`-p`）: `Write` の `list` に `{ isOffered: false }` を返すと main・subagent 双方の request の `tools` から `Write` が消え、main の `list` は request ごとでなく loop 初回に 1 回ずつ問われた。
- **`tool.judge`**: auto mode が classifier へ問い合わせる直前（rule・hook・人のみ回答可能な check の後）に発火する。`e` は `tool.check` と同じ欄に `isReadOnly` と `approver`（`host` / `person`）を加えた形。`next(e)` が classifier を実行し（何度呼んでも 1 回）、`{ decision, reason?, plugin? }` を返す。失敗した hook はスキップされ classifier が決めるため、guard には `.catch(() => ({ decision: 'deny' }))` を付ける（型定義）。
  - 実測（2.1.336、`-p --permission-mode auto`、代役 API）: Agent の call で発火し `next(e)` は `{ decision: 'ask', reason: 'No classifier runs for this session' }`、hook が `{ decision: 'allow' }` を返すと subagent が起動した。cwd 内の `touch` の Bash は classifier に回らず（`tool.judge` なしで）実行された。実 session 標本（2.1.334〜2.1.336、auto mode）では Bash・SendMessage・SubagentHandback で発火し `approver: 'person'`、`isReadOnly` の有無は揺れた。
- **`agent.report`**: agent の報告が親へ届く直前（run の完了・停止ごと）に発火する。`e` は `{ agentId, parentAgentId?, subagentType, provider, status: 'completed' | 'failed' | 'stopped', text, copiedTo? }`。`next(e)` は auto mode の review 結果を返すだけで配送はせず、最外 hook が返した `{ text }` が届く。`{ consumed: reason }` で配送を止め親を待たせない。workflow の `agent()`・teammate・remote agent では発火しない（型定義）。実測（2.1.336、`-p`）: background subagent 完了時に発火し、`{ text: 'REPORT-REWRITTEN ...' }` を返すと main の次の request の task notification に反映された。SubagentHandback を呼ばず終了した subagent の `text` は「報告が届いていない」旨の engine 文だった。
- **`vcs.*`（`vcs.detect` / `vcs.diff` / `vcs.isolate` / `vcs.list` / `vcs.status` / `vcs.release`）**: `vcs.detect` は engine がフォルダの VCS を調べる時（会話の初回 request、compaction 後、loop のフォルダ変更時）に `{ path }` で発火し、core は git の情報（`{ vcs, root, mainRoot, revision, branch, defaultBranch, remote }` または `null`）を返す。git 以外を返すと環境 block の git status と commit / PR 手順が外れる。`vcs.diff`（`/diff` と `$.vcs.diff`）、`vcs.isolate`（`isolation: 'worktree'` の subagent・EnterWorktree・`--worktree`・`$.vcs.isolate`）、`vcs.list`（EnterWorktree・`$.vcs.list`・resume）、`vcs.status`（worktree 削除前確認）、`vcs.release`（worktree 削除時）で git 以外の VCS の作業コピーを実装できる。
  - 実測（2.1.336、`-p`、git workspace）: `vcs.detect` は起動時に engine から 2 回と `$.vcs.*` 呼び出しごとに発火し、`$.vcs.isolate` → `vcs.status` → `vcs.release` の各 event に呼び出し元 plugin の `next.origin` が付いた（返却値は [dollar-api.md](dollar-api.md) の `vcs` 行）。実 session 標本（2.1.334〜2.1.336）では `isolation: 'worktree'` の subagent で `vcs.isolate`（`{ name, from, for: 'agent', base: 'fresh', agentId, parentAgentId }`）と終了時の `vcs.status`（`{ path, name, vcs, since, agentId }`）が確認された。

### UI・キー入力・通知（`ui.render` / `ui.key` / `ui.tip` / `ui.offer` / `ui.pointer` / `ui.notify`）

- **`ui.render` の初回実行順**: 起動直後と reload 直後は `session.start` より先に `ui.render` hook が走る（reload では既存の全 UserMessage が再描画される）。`session.start` で初期化する module 変数は `ui.render` 時点で未初期化の可能性がある（実測）。
- **`ui.key`（2.1.337 で chord・pane 動作を強化）**: 端末の prompt（`component: 'Prompt'`, `requestId: 'site:prompt'`）・pane・band で押されたキーを画面処理より前に捕捉する。`e` は `{ component, requestId, plugin?, key, ctrl?, shift?, ..., action? }`（`action` は単独バインド済み動作、例: `chat:submit`、`pane:pageUp`）。`next(e)` で素通し、`next({ ...e, action })` で既定集合内の別動作へ差し替え、`{}` で消費する。50 ms 以内に応答しないとキーは通常処理へ進む。engine のダイアログ・メニュー・検索の下、agent view、Ctrl+C / D / Z、bind 済み chord、paste、一度に読み込まれた複数キーでは発火しない。matcher なしの hook は自 plugin 要素と plugin なしの site（prompt）のキーを聞き、全 plugin 対象は `{ plugin: '*' }`（型定義）。
  - 実測（2.1.336 / 2.1.337、tmux）: prompt の Enter は `{ key: 'return', action: 'chat:submit' }`、Esc は `chat:cancel`、Ctrl+U は `{ key: 'u', ctrl: true }`、pane の Tab は `abovePrompt:next`、Shift+Tab は `{ key: 'tab', shift: true, action: 'abovePrompt:previous' }`、Esc は `abovePrompt:leave`。1 文字ずつ送ったキーは発火するが `tmux send-keys -l` で一括送出した文字列は発火しない。
  - **unbound chord（2.1.337 から）**: bind 済み chord の先頭キーから始まり文字で終わる未 bind の chord は、1 つの `key` 文字列として発火する（型定義）。実測（2.1.337）: prompt・focus 中 pane ともに `ctrl+x c` / `ctrl+x q` が `{ key: 'ctrl+x c' }`（`action` なし）で発火。数字終わりの `ctrl+x 1` や bind 済みの `ctrl+x ctrl+k` は発火せず、`keybindings.json` で `ctrl+x c` を bind すると発火しなくなる（`ctrl+x q` は継続）。2.1.336 は未対応。
  - **pane 内の text field での PageUp / PageDown（2.1.337 実測）**: `action: 'pane:pageUp'` / `pane:pageDown` で pane がスクロールし `ui.scroll` が発火する（2.1.336 では transcript 用の `scroll:pageUp` になり pane は動かなかった）。
- **`ui.tip`**: 端末で spinner の次の tip を選ぶ際に発火する（`e.candidates` は `{ id, source: 'shipped' | 'organization' | 'marketplace' | 'served', priority, label?, sessionsSinceShown }` の配列）。`{ id }` で候補選択、`{ id, text, label? }` で独自 tip を表示、`{ id: null }` で非表示。`spinnerTipsEnabled: false` では発火しない（型定義）。built-in `cc-plugin-tips` がこれを使用。実測（2.1.336 対話）: turn ごとに 1 回発火し、`{ id: 'lab-tip', text: 'LAB-TIP from probe-newev' }` を返すと spinner 下に `Tip: LAB-TIP from probe-newev` と表示された。
- **`ui.offer`**: 端末で Claude Code 本体の upsell / hint toast を出す前に発火する（`{ kind: 'upsell' | 'hint', place: 'toast', id }`）。`{ isShown: false }` で抑止でき、結果は offer ごとに plugin 変更か `$.ui.invalidate('ui.offer')` までキャッシュされる（型定義）。実測（2.1.336 対話）: Ctrl+U 後に `{ kind: 'hint', id: 'kill-paste-hint', place: 'toast' }`（画面表示 `ctrl+y to paste deleted text`）。
  - **prompt suggestion（2.1.348 から）**: suggestion を生成する前に `{ kind: 'suggestion', place: 'prompt', id: 'prompt-suggestion' }` で発火する。実測（2.1.348、代役 API は `CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION=1` が要った）: 2 turn 目以降の turn ごとに `ui.offer` → `turn.complete` → `session.state` idle → `prompt.suggest` の順。`{ isShown: false }` を返すと `source=prompt_suggestion` の request が 0 本になり `prompt.suggest` も来ない。回答は保持されず毎 turn 来る。matcher `{ place: 'toast' }` は toast だけ、`{ kind: 'suggestion' }` は suggestion だけを聞く。2.1.347 はこの発火が無く止められない。
- **`ui.pointer`**: theme を設定した plugin の hook のみが受ける `Backdrop` の空白クリック（`{ surface, component: 'Backdrop', requestId, scene, type: 'click', x, y }`、観測専用）。desktop / mobile の theme が必要なため端末では未検証（型定義のみ）。
- **`ui.notify` と `classic.Notification`**: `$.ui.notify` の通知は `ui.notify` と `classic.Notification` の両方で発火する。これらを hook して timer から再通知する mod 同士は無限反響し、engine は止めない。対話 session は応答完了の 60 秒後に `classic.Notification`（`idle_prompt`）を発火させる（実測）。

### 再入・session 間配送・観測の挙動

- **別 session からの配送（`session.receive`）**: queue 投入前に `session.receive` を通る。`next({ ...e, text })` で書き換え、`{ consumed: reason }` で破棄できる（model にも画面にも出ない）。同一 config home の SendMessage も UDS への直接 frame 送信も `origin: { kind: 'peer' }` になり、送信元の `$.session.send` 経由なら `plugin` が付く（送信元の自己申告のため guard の根拠にしない）。agent team の mailbox 経由は `teammate`（送信者名）と `isVerified` が付く。後続の `prompt.submit` では `peer` のみとなり `plugin` は落ちる（実測）。`ui.render` の `UserMessage` は `props.from.name` に envelope の `from-name`、`props.text` に envelope を除いた本文が入る（実測）。
- **timer callback と再入**: `*` hook から見える自 plugin の `$` 呼び出しは hook 実行中に呼んだものに限られ、`$.clock.every` 等の timer callback から呼んだものは見えない（実測）。また、plugin 自身の `$.session.send` は自 plugin の `session.send` hook を通らない（`skipped: re-entry`）。

## 2026-10-14 時点の未確認事項

- 「いずれかの plugin が hook している時だけ発火する」event（`tool.check` / `prompt.compose` / `prompt.autocomplete`）に対し、`on('*')` や glob 登録が「hook している」に数えられるか（時系列の実測では `*` のみの観測 mod で `tool.check` が出現していた）。
