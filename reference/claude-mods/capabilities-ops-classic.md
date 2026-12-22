# Claude Mods の event ごとの能力表（op event・`classic.*`）

`$` のメソッド呼び出しに対応する op event と、command hook 互換の `classic.*` event について、読める欄・返せる欄・書き換え可否・model への到達を 1 行で引ける一覧である。engine event の能力表および表の読み方・model への文脈注入まとめは [capabilities.md](capabilities.md) を参照。

本稿の根拠バージョン:
- 基本仕様: Claude Code 2.1.299 型定義（`OpEventOf` / `ClassicEventOf`）、公式 built-in mod、2.1.299 実機確認
- 2.1.323 追記: `tool.list` の実機確認
- 2.1.333 追記: `state.set` / `tool.register` / `command.register` / `session.messages` の新規欄（型定義・実機）
- 2.1.335 / 2.1.336 追記: `classic.Interrupt`、`process.open` 系 op、および 2.1.336 追加 op（型定義・実機）
- 2.1.339 追記: `model.complete` の messages・`tools`・`from` の見え方、`classic.Stop` の `last_assistant_message`（型定義・実機）
- 2.1.345 追記: `classic.*` と command hook の stdin の `model` / `context_window`、`async` の command hook の失敗の届き方（型定義・実機）

## `$` の操作（op event）

`e` は対応する `$` 呼び出しの引数、戻り値は `{ value }` または `{ deny }` である。すべて modifying（引数書き換え）・instead（`{ value }` で代答 / `{ deny }`）・after（`value` 差し替え）が有効で、呼び出し元の hook 自身はスキップされる（`next.origin` が呼び出し元）。model に届くのは、model が読む定義を登録する op の引数を書き換えた場合と `tool.list` の戻り値を変えた場合のみである。代表的なものを挙げる。

| event | `e` | `value` | 書き換え | model に届く | 備考 |
|---|---|---|---|---|---|
| `fs.read` / `fs.write` | `{ path, as }` / `{ path, text }` | 本文 / なし | path・本文の書き換え、拒否 | — | 4 MiB 上限（[dollar-api-limits.md](dollar-api-limits.md)） |
| `fs.remove` / `fs.rename` / `fs.copy` | `{ path, ifVersion? }` / `{ from, to }` / `{ from, to }` | なし（`ifVersion` 付き remove は `{ isDeleted, version }`） | path の書き換え、拒否 | — | 組織の ceiling がある時は `tool.check` に Read / Write と `rm` / `mv` / `cp` の Bash として上がる（型定義） |
| `http.fetch` | `{ url, init? }` | `{ status, ok, headers, text }` | 宛先・init の書き換え、拒否 | — | `$.http.stream` もここで発火し、hook が存在すると body は 1 片になる |
| `process.run` | `{ argv, init? }` | `{ exitCode, stdout, stderr, isStdoutTruncated, isStderrTruncated }` | argv の書き換え、拒否 | — | |
| `process.spawn` | 起動 request | stream | request の書き換え。`{ deny }` は呼び出し元 stream を reject し実行中プロセスを kill | — | streaming op。`$.process.open` の open と各 send も `e.child`（`hch_<uuid>`）付きでここを通り、send の `input`（非 UTF-8 byte の `base64` 含む）を書き換え可能。`{ deny }` はその send のみ reject（2.1.336 実測） |
| `process.open` / `process.send` / `process.end` / `process.read` / `process.signal` / `process.close` | `open` は起動 request、他は `{ token, subject: { argv, cwd, sandbox?, pid? } }` + `text` / `base64?`（send）・`as`（read）・`signal` / `to`（signal） | `{ token, pid? }`（open。hook には `{ pid? }`）・piece（read）・なし | 拒否、代答 | — | 2.1.336 から。`open` / `send` は名前指定 hook のみこの名で発火し、`*` には `process.spawn` で届く（[events.md](events.md)）。組織 hook が `process.spawn` にあればユーザー hook はこの 6 event で走らない（型定義） |
| `process.hookEnv` | `{}` | 環境変数の object | 代答、拒否 | — | 2.1.336 実測の key 一覧は [dollar-api.md](dollar-api.md) |
| `env.get` / `env.set` | `{ name }` / `{ name, value? }` | 値 / なし | `name` は pinned。`env.set` で `next(e)` 後の deny は hook 失敗 | — | |
| `store.get` / `store.set` / `store.delete` / `store.keys` | `{ key }` / `{ key, value }` / `{ key }` / `{}` | 値 / なし / なし / key 一覧 | key・値の書き換え、拒否 | — | 実測: 保存先は `<plugins dir>/store/<plugin id>-<hash>.json` で resume と別 session を跨いで保持 |
| `state.get` / `state.set` | 参照（`plugin`, `key`, `id?`）/ 参照 + `value`, `previous`, `ifVersion?`, `lasts?` | `StateRead` / `StateSetResult` | 参照は pinned。`state.set` は `value` のみ変更可、`next(e)` 後の deny は hook 失敗 | — | 書き込みは持ち主 plugin のみ。実測: `/clear` と `--resume` / `--continue`（新プロセス）で消え、compact と hot-reload では残る。`lasts: 'transcript'` は resume・fork・branch で engine が `state.set`（`next.origin` は engine、`ifVersion: 0`）を発火して復元（2.1.333 新プロセス `--resume` と `$.session.load` branch で実測。fork・rewind 未確認。寿命詳細は [practices.md](practices.md)） |
| `ui.log` | `{ text, to }` | なし | `next({ ...e, to: 'debug' })` で画面出力を抑止 | — | `to` は常に設定済み |
| `ui.notify` | `{ text, title? }` | `{ isSent: true, channel }` / `{ isSent: false, reason }` | 書き換え、拒否、代答 | — | `classic.Notification` でも発火。timer から再通知する mod 同士は無限反響し engine は止めない |
| `ui.open` / `ui.close` | `{ id, title, focus, ... }` / `{ id, origin }` | 結果 / なし | open は改題・拒否（id 変更不可）。close は `next` なしで返すと閉じない（`origin: 'unload'` を除く） | — | close は人（`person`）・unload でも発火。built-in `diff` は `{ id }` matcher で自 pane の close を受け、詳細表示中なら `{ deny }` を返して一覧へ戻す |
| `ui.selection` / `ui.copy` | `{}` / `{ text, surface }` | 選択内容 / `{ isCopied, reason? }` | 代答、拒否、copy は書き換え | — | |
| `ui.place` / `ui.view` / `ui.cancelNotify` | `{ id }` / `{ agentId? }` / `{ key }` | `{ isPlaced, requestId? / reason? }` / `{}` / `{ deny }` / `{ isSent }` | 書き換え、拒否、代答 | — | `ui.view` は人の操作への応答内のみ有効 |
| `theme.set` / `theme.clear` | theme 属性 / `{}` | `{ isDrawn, requestId?, reason? }` | 書き換え、拒否、代答 | — | 描画するのは desktop / mobile client |
| `prompt.paint` | `{ text, decorations }` | `{ isPainted, text?, cursor? }` | 書き換え、拒否 | — | 自 plugin の装飾のみ。`prompt.change` / `prompt.edit` は発火しない |
| `session.machine` / `session.redact` / `session.waitUntil` | `{}` / `{ text }` / work と `label?` | マシン情報 / マスク後文字列 / なし | 代答、拒否（`session.redact` は `next(e)` 前後でさらにマスク） | — | `session.redact` の hook にはマスク前の文が渡る |
| `agent.call` / `agent.limits` | `{ tool, input, agentId? }` / `{}` | `{ result, text, context? }` / `{ deny }` / `{ concurrent, depth, isBackgroundEnabled }` | 書き換え、拒否（`agent.call` hook の deny は呼び出し元 reject） | — | `agent.call` 配下で対象 agent loop の `tool.call` と `tool.judge` が発火 |
| `wasm.compile` | bytes または plugin 内パス | `WebAssembly.Module` | bytes 差し替え、拒否 | — | これを呼ぶ module のみに `WebAssembly` global が提供される |
| `mcp.call` / `mcp.connect` | `{ server, tool, args }` / `{ server }` | MCP 結果 / `{ isConnected, ... }` | 書き換え、拒否、代答 | — | `mcp.call` は permission prompt を通らないため上位 hook が許可の代わりになる |
| `session.identity` / `prompt.read` | `{}` | 認証情報 / `{ text, cursor }` | 代答、拒否 | — | `session.identity` は managed install mod のみに応答（[dollar-api.md](dollar-api.md)） |
| `tool.register` | `{ name, description, inputSchema?, isDeferred?, isReadOnly?, isConcurrencySafe?, isDestructive?, runsCode?, searchHint?, whenToUse?, title? }` | `{ tool }`（および `dispose`） | spec 書き換え、拒否 | 登録される tool 定義の書き換え | 応答方法は `tool.call` / `tool.run`、traits は [dollar-api.md](dollar-api.md) の `tool` 節 |
| `tool.list` | 未確認 | `[{ name, description, mcp }, ...]`（`next(e)` の戻り値は `{ value: [...] }` であり配列直接ではない） | after: `{ value: [...] }` で entry 追加・削除。追加 entry は `{ name, description, inputSchema: { type: 'object', ... } }` | 実測（2.1.323）: model へ渡る tool 一覧そのもの。main と subagent（general-purpose）双方の request の `tools` に効き、除外 tool は subagent からも消える | engine が session の tool 一覧を組み立てる時にも発火（debug: `tool.list: the session's 26 tools were raised in 5.3 ms; 1 removed, 1 added.`、session 中に複数回）。追加 tool への呼び出しは `tool.call` へ届く（subagent からは `e.agentId` 付き）ため自前で `tool.call` hook を用意する。mod 自身の `$.tool.list()` にも変更が反映される。teammate・fork skill・workflow agent での効き目は未確認 |
| `agent.register` | agent 定義（`name`, `description`, `prompt`, `tools?`, `model?` 等） | `{ agent }` | 定義書き換え（型は呼び出し元のまま）、拒否 | `description`（agent 一覧行）と `prompt`（system prompt）の書き換え | |
| `command.register` | `{ name, description, argumentHint?, immediate?, aliases?, isHidden?, isTerminalOnly?, isWorkspaceFree? }` | `{ command }`（および `dispose`） | spec 書き換え、拒否 | — | |
| `session.messages` | `{ agentId?, as?, last?, after?, name?, id? }` | 会話 / `{ deny }` | 引数書き換え、代答。`id` は pinned（追加・変更 hook は失敗） | — | 他 plugin が読む会話を差し替え可。別 session の `id` 読み取りは呼び出し元 module 自身の `$.fs.read` のため、他 mod の hook は matcher が `id` を明示した時のみ受信（型定義） |
| `model.complete` / `model.fork` / `model.classify` | `{ model, prompt, system?, promptMessages?, tools?, from?, ... }` / request / `{ text, labels, options? }` | 応答 | request 書き換え（`prompt` 変更で送信文が変わる）、代答、拒否 | — | plugin が呼ぶ completion request であり session 会話の model 入力ではない。`$.model.stream` も `model.complete` で発火し、hook があれば text は 1 片になる。messages・`tools` 付きの呼び出しでは `prompt` が `[tool]\nname: ...\n[end of tools]\n\n<本文>` と tools を先に綴った文字列（`tool_use` / `tool_result` は `[tool_use <id>] <name>` / `[tool_result <id>]` の行）、`promptMessages` と `tools` は渡された形。`from` 付きの呼び出しは `model.complete`（`model` は省いた時は会話の model id）に続いてその内側で `model.fork`（`{ prompt }` だけ）でも上がる（2.1.339 実測） |
| `clock.sleep` / `clock.after` / `clock.every` | 待ち時間 | なし | 待ち時間書き換え、拒否 | — | timer callback から呼んだ `$` は同 plugin の `*` hook に現れない（[events.md](events.md)） |

## command hook の event（`classic.*`）

`e` は command hook が stdin で受け取る JSON と同一（共通欄: `session_id`, `transcript_path`, `cwd`, `prompt_id?`, `permission_mode?`, `agent_id?`, `agent_type?`, `effort?`, `model?`, `context_window?`）。`agent_id` は subagent 内で起きた時のみ入り、main と subagent の判別に使える（`agent_type` は `--agent` 指定の main でも入る）。戻り値は全 event 共通で `block`（command hook の `decision: "block"`）・`preventContinuation`・`stopReason` を持ち、下表の固有欄を追加できる。

- **`model` と `context_window: { context_window_size }`**（2.1.345 実測。command hook の stdin と mod の `classic.*` の両方）: `PreToolUse` / `PostToolUse` / `PostToolUseFailure` / `PostToolBatch` / `PermissionRequest` / `Stop` / `SubagentStop` に入り、`UserPromptSubmit` / `SubagentStart` / `SessionEnd` と `-p` の `SessionStart` には無い。mod の `classic.PreToolUse` は stdin 形式ではない（下表）ので入らない。subagent 内では subagent の model（`--agents` の `model: "claude-haiku-5-5"` なら `claude-haiku-5-5`、model 指定の無い general-purpose は main と同じ）。
  - `model` の値は `--model` に渡した綴りに近く、request の model とは一致しない場合がある: alias は alias のまま（`ANTHROPIC_DEFAULT_OPUS_MODEL=opus[1m]` で `--model opus` なら `opus[1m]`、request は `opus`）、`claude-sonnet-4-5[1m]` は `[1m]` 付きのまま、`claude-sonnet-5-5[1m]` / `claude-opus-5-5[1m]` は `[1m]` が落ちて `claude-sonnet-5-5` / `claude-opus-5-5`
  - `context_window_size`: 5.5 系・`[1m]` 付き・未知の model id は `1000000`、`claude-sonnet-4-5` / `claude-haiku-4-5-20251001` は `200000`。`CLAUDE_CODE_MAX_CONTEXT_TOKENS` では変わらない
- **`UserPromptSubmit` の `attachments`**（2.1.348 実測。command hook の stdin と mod の `classic.UserPromptSubmit` で同じ形、2.1.347 には無い）: prompt と共に送った画像・文書が `[{ type: "image" | "document", media_type?, file_path? }]` で、送った順に入る。添付が無ければ欄ごと無い。対話では貼った画像 (`[Image #1]`) が入り、path を貼った PDF (文字のまま) と `@` で名指したファイル (Read の結果になる) は入らない。`-p --input-format stream-json` は画像・base64 の PDF・text の document が入る
  - `file_path` は画像にだけ付き、`<CLAUDE_CONFIG_DIR>/projects/<cwd を変形した名前>/<session id>/tool-results/image-<sha256>.png` (mode 600) を指す。中身は model に送った bytes (大きい画像は縮めた後) で、名前の hash はその sha256 (同じ画像は同じ file)。hook の実行時には既に在り、`/exit` 後も残る (消える時機は未確認)
  - mod の `prompt.submit` の `e.attachments` (両版にある) は `{ type, mediaType, filename, id }` で形が違う
- **`async: true` の command hook の失敗**（2.1.345 実測、PostToolUse で確認）: exit 2 の stderr は「`<Event>:<matcher> hook ran in the background and exited with code 2, so it didn't block anything. Its stderr: <stderr>`」として model に届く（hook が終わった後に組まれる request から `role: "system"` の message で載る。turn が終わった後に終わった分は次の turn の最初の request に載り、`-p` の最後の分は届かない）。exit 1 の stderr は model に届かない。対話の画面には exit 1 が「`∷ <Event>:<matcher> hook failed`」、exit 2 が「`∷ <Event>:<matcher> hook reported a problem`」の行と stderr で出る。`-p` は stdout（`json` / `stream-json`）にも stderr にも出さない。
- `additionalContext` の型は `string[]`（hook ごとに 1 要素）。実測（`classic.SessionStart`）: 文字列を直接返すと hook ごと skip され debug log に `classic.SessionStart hook skipped: returned the wrong shape (additionalContext of the wrong type)` が出る。
- 内側の settings hook 群の応答は fold される（後勝ち、`additionalContext` は連結）。
- `sec-default` が配置される組織管理環境では `user` tier の `classic.*` hook はスキップされる（[overview.md](overview.md)）。chain の順序は [events.md](events.md) を参照。

| event | 固有の `e` | 結果に足せる欄 | model に届く | 備考 |
|---|---|---|---|---|
| `classic.PreToolUse` | stdin 形式ではなく `tool`, `tool_use_id`, 引数（フラット展開） | `allow` / `ask` / `deny`, `updatedInput`, `additionalContext` | `additionalContext` | `tool.call` の core 内で発火（[dialogs.md](dialogs.md)） |
| `classic.PostToolUse` | `tool_name`, `tool_input`, `tool_response`, `tool_use_id`, `duration_ms?`, `mcp_server?` | `additionalContext`, `updatedToolOutput`, `updatedMCPToolOutput` | `additionalContext`（実測: command hook と同じ reminder）。`updatedToolOutput` は model が読む tool 結果の置換 | |
| `classic.PostToolUseFailure` | `tool_name`, `tool_input`, `tool_use_id`, `error`, `is_interrupt?`, `duration_ms?` | `additionalContext` | `additionalContext` | |
| `classic.PostToolBatch` | `tool_calls` | `additionalContext` | `additionalContext` | |
| `classic.PermissionRequest` | `tool_name`, `tool_input`, `permission_suggestions?`, `mcp_server?` | `decision` | — | `tool_use_id` は無し（[dialogs.md](dialogs.md)） |
| `classic.PermissionDenied` | `tool_name`, `tool_input`, `tool_use_id`, `reason` | `retry` | — | auto mode の classifier 拒否時 |
| `classic.UserPromptSubmit` | `prompt`, `source?`, `session_title?`, `attachments?`（2.1.348 から、下記） | `additionalContext`, `sessionTitle`, `suppressOriginalPrompt` | `additionalContext` | |
| `classic.UserPromptExpansion` | `expansion_type`, `command_name`, `command_args`, `command_source?`, `prompt` | `additionalContext`, `suppressOriginalPrompt` | `additionalContext` | slash command・MCP prompt の展開 |
| `classic.SessionStart` | `source`（`startup` / `resume` / `clear` / `compact` / `fork`）, `agent_type?`, `model?`, `session_title?`, resume 時の cache 見積り欄 | `additionalContext`, `initialUserMessage`, `sessionTitle`, `watchPaths`, `reloadSkills` | `additionalContext`（実測・代役 API の request body で確認: 人の prompt 後の `role: "system"` message に `SessionStart hook additional context: <文>` で載り、transcript に `hook_additional_context` として残るため resume のたびに 1 つ増える） | engine の `session.start` とは別物。実測: `/clear`（`source: clear`、新 session id）と compaction（`source: compact`、同 id）でも mod へ届く。`--continue` の `source` は `resume`。各 source の発火列は [events.md](events.md) |
| `classic.SessionEnd` | `reason` | — | — | |
| `classic.Stop` | `stop_hook_active`, `last_assistant_message?`, `background_tasks?`, `session_crons?` | `additionalContext` | `additionalContext`（実測: command hook と同じ reminder） | 実測: 足すと model 呼び出しが 1 回増え、2 回目は `stop_hook_active: true`。text なしで終わった turn では `last_assistant_message` の key が無い（2.1.339 実測。command hook の stdin も同じ。2.1.337 以前は前の turn の返信が入っていた） |
| `classic.StopFailure` | `error`, `error_details?`, `last_assistant_message?` | — | — | |
| `classic.Interrupt` | `source`（`user` / `session` / `system`）, `reason`（`stop` / `permission_denied` / `rewind` / `other`）, `via?`（`terminal` / `client`） | —（出力は無視） | — | 2.1.335 から。main の turn が中断終了した時に 1 回発火。settings の `Interrupt` matcher は `source` に当たり、settings hook が無くても mod へ届く（実測は [events.md](events.md)） |
| `classic.SubagentStart` | `agent_id`, `agent_type` | `additionalContext` | `additionalContext` | |
| `classic.SubagentStop` | `stop_hook_active`, `agent_id`, `agent_transcript_path`, `agent_type`, `last_assistant_message?`, `background_tasks?`, `session_crons?` | `additionalContext` | `additionalContext` | SubagentHandback で報告して終わる subagent (auto mode の subagent だけが使う): 2.1.353 から `last_assistant_message` がその報告になり、`block` が効く (報告は配送されず、subagent は SubagentHandback の tool result で feedback を受けて続く。2 回目から `stop_hook_active: true`、block は既定 8 回まで、`CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` で変更)。main に届くのは最後に通った報告だけ。2.1.352 は command hook の stdin に key が無く mod の `e` では `null`、block は効かない (2.1.353 / 2.1.354 実測、実 model の auto mode)。structured output で報告する subagent の block と `last_assistant_message` は 2.1.354 で取り消された (CHANGELOG、未確認。止めるには `StructuredOutput` への `PreToolUse` hook) |
| `classic.PreCompact` | `trigger`, `custom_instructions` | — | — | |
| `classic.PostCompact` | `trigger`, `compact_summary` | — | — | |
| `classic.PreModelSwitch` | `from_model`, `to_model`, `requested_model`, `source`, `context_tokens`, `prompt_cache_warm`, `cache_ttl`, `estimated_cache_write_usd`, `pricing` | `permissionDecision`, `permissionDecisionReason` | — | |
| `classic.PostModelSwitch` | `PreModelSwitch` と同じ欄（`source` に `auto` / `resume` が追加） | `additionalContext` | `additionalContext` | |
| `classic.Setup` | `trigger` | `additionalContext` | `additionalContext` | |
| `classic.Notification` | `message`, `title?`, `notification_type` | — | — | 対話 session は応答完了 60 秒後に `idle_prompt`（[events.md](events.md)） |
| `classic.MessageDisplay` | `turn_id`, `message_id`, `index`, `final`, `delta` | `displayContent` | —（表示の置換） | |
| `classic.Elicitation` / `classic.ElicitationResult` | [dialogs.md](dialogs.md) 参照 | — | — | 返せるのは共通の 3 欄のみ（[dialogs.md](dialogs.md)） |
| `classic.TeammateIdle` | `teammate_name`, `team_name` | — | — | |
| `classic.TaskCreated` / `classic.TaskCompleted` | `task_id`, `task_subject`, `task_description?`, `teammate_name?` | — | — | |
| `classic.ConfigChange` | `source`, `file_path?` | — | — | |
| `classic.InstructionsLoaded` | `file_path`, `memory_type`, `load_reason`, `globs?`, `trigger_file_path?`, `parent_file_path?` | — | — | |
| `classic.WorktreeCreate` | `name` | `worktreePath` | — | |
| `classic.WorktreeRemove` | `worktree_path` | — | — | |
| `classic.CwdChanged` | `old_cwd`, `new_cwd` | — | — | |
| `classic.FileChanged` | `file_path`, `event` | — | — | |
| `classic.DirectoryAdded` | `directory`, `source` | — | — | |

## 2026-10-14 時点の未確認事項

- `classic.*` の `block` の文言が mod 経由時に event ごとで model・人へどう届くか。
- `classic.PreToolUse` / `classic.UserPromptSubmit` / `classic.SubagentStart` 等、実測していない event の `additionalContext` の届き方（型定義は「event と共に model に渡す」とのみ記載）。
