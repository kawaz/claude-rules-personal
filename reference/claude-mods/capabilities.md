# Claude Mods の event ごとの能力表（engine event）

engine が起こす event ごとに、hook が `e` から読める欄、`next(e)` の戻り値、書き換え可能な配置と欄、model へ渡せる文脈を 1 行で引ける一覧である。`$` の操作（op event）と command hook 互換 event（`classic.*`）の能力表は [capabilities-ops-classic.md](capabilities-ops-classic.md) を参照。event の全一覧と発火順は [events.md](events.md)、`$` のメソッドと制限は [dollar-api.md](dollar-api.md) / [dollar-api-limits.md](dollar-api-limits.md)、ダイアログの実測は [dialogs.md](dialogs.md) を参照。

本稿の根拠バージョン:
- 基本仕様: Claude Code 2.1.299 型定義（`EngineEventOf` および各 `*Input` / `*Result` の doc コメント）、公式 built-in mod のソース、2.1.299 実機確認
- 2.1.333 追記: `tool.run` / `session.load` / `session.state`、および `session.append` / `session.end` の新規欄（型定義・実機）
- 2.1.335 / 2.1.336 追記: `session.stop` の `source` / `via`、`props.view.isScrolledBack`、`tool.offer` / `tool.judge` / `agent.report` / `prompt.change` / `ui.tip` / `ui.offer` / `ui.pointer` / `vcs.*`（型定義・実機）
- 2.1.337 追記: `ui.key` および `ui.scroll` / `ui.render` の `Pane`（型定義・2.1.336 との比較実機）
- 2.1.346 追記: `prompt.context` が別のフォルダへの移動でも発火すること（型定義のみ）

## 表の読み方と共通仕様

- **配置**: 1 つの hook 内での動作パターン（[overview.md](overview.md) 参照）。表の「書き換え」列は意味を持つ配置と変更可能な欄を示す。
  - **modifying**: `next({ ...e, x })` で内側へ渡す `e` を変える。
  - **after**: `await next(e)` の戻り値を変えて返す。
  - **instead**: `next` を呼ばず自前の結果を返す。
  - **during**: `next(e)` を走らせたまま別契機を待つ（pending のまま返すと内側が abort される event がある）。
  - **観測のみ**: 異なる値を返しても engine の動作は変わらない。
- **pinned**: 型定義で「書き換えると拒否・無視・復元される」と規定された欄（modifying 不可）。
- **model に届く**: 戻り値や `e` のどの欄に書くと model が読む文脈になるか。「—」は追加不可。既存文（system prompt の節、attachment、tool 説明等）の置換のみのものはその旨を記載。
- **出典表記**: 無印は型定義。実機確認済みは「実測:」（版省略時は 2.1.299）、未確認は「未確認」。
- **失敗時の扱い**: hook が失敗（throw・予算超過・不正な返却形状）するとスキップされ、内側の hook と core が走る。拒否 guard には `.catch` が必須（[overview.md](overview.md)）。`next(e)` が応答した後に拒否（`{ deny }` / `{ drop }`）を返すと拒否ではなく hook 失敗として報告される event がある（`config.set` / `state.set` / `env.set` / `agent.spawn` / `prompt.submit`）。
- **組織管理環境（`sec-default`）**: built-in `sec-default` が最外層に配置され、`classic.*`・`prompt.section` / `prompt.context` / `prompt.attachment` / `prompt.compose`・`skill.prompt`・`attribution.text`・`session.compact`・`settings.read` および `session.append` の一部 door で `user` tier の hook をスキップする（[overview.md](overview.md) 参照）。
- **遅延発火**: `tool.check` / `prompt.compose` / `prompt.autocomplete` は、いずれかの plugin が hook している場合のみ engine が発火させる。

## engine の event

### tool 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `tool.call` | `tool`, `tool_use_id`, tool 引数（フラット展開、名前修復後の実行時引数）, `agentId?`, `requestMeta?`, `consent?` | `{ ref, result, text, context?, isReadOnly? }` / `{ isError: true, result, text }` / `{ deny }` | modifying: 引数（`tool` / `tool_use_id` / `agentId` 不可）、`requestMeta`（MCP request の `_meta` に載る `anthropic/sources` のみ）。instead: `{ deny }` / `{ result }`。after: 結果差し替え、`{ deny }`（実行済みは戻らず model に `<tool> ran, and a plugin withheld its result: <text>` が届く）。during: pending のまま返すと内側が abort | 結果の `context: readonly string[]`（after。10 万字超は先頭と path）。実測: PostToolUse hook と同じ reminder として届き、transcript では `hookName: "tool.call", hookEvent: "PostToolUse"`。plugin 自身の `$.tool.call` には付かない | 実測: `e.agentId` で subagent 呼び出しを見分ける。実測: `$.tool.register` の tool は `{ result }` で答える（`{ text }` は wrong shape で skip）。実測: その答えに `isError: true` を付けても `tool_result` に `is_error` は付かず `result` 文字列のみ届く（`text` も未使用）。登録 tool の応答と permission は [dollar-api.md](dollar-api.md) の `tool` 節。managed settings hook の deny が先行。`consent` は人の press 由来の call の人の言葉（tool には渡らない）。built-in `agents-md` は `Read` の after で `{ ...result, context: [...(result.context ?? []), frame] }` と足し、`result.deny` / `result.isError` 時は触らない |
| `tool.run` | `tool.call` と同じ envelope（`tool`, `tool_use_id`, 引数, `agentId?`） | `tool.call` と同じ結果型 | instead: `{ result, content?, isEnd?, context? }`（`content` / `isEnd` は `tool.run` のみ有効） | `content`: model が `result` の代わりに読む block 列（`text` と base64 `image`、計 100 個・画像 15 個まで）。`context` は `tool.call` と同じ reminder | 許可後に走る。`$.tool.register` の tool はここで応答可。`isEnd: true` は応答内の全 tool call が答えた時点で turn を終了し、Stop hook も model を戻せない（型定義）。実測（2.1.333、allow rule または `bypassPermissions`）: `content` の text・image がそのまま `tool_result` になり `result` 文字列は届かない。`isEnd: true` の後は request が出ず turn 終了（`-p` の `result` は空文字、`turn.complete` の `reason` は `answer`）。2.1.332 は応答自体は通るが `content` を無視して `result` を送り、`isEnd` でも次 request を出す |
| `tool.check` | `tool`, `input`, `tool_use_id?`（問い合わせ時は無し）, `agentId?`, `ceiling?`。全欄 pinned | `{ decision, reason?, rule?, hook?, ceiling? }` | after / instead: `{ decision: allow / ask / deny, reason? }` でどちら向きにも上書き可。modifying なし（引数変更は `tool.call`）。hook が付けた `ceiling` は破棄 | deny の `reason` は model の読むエラー文、ask の `reason` はダイアログに表示 | 人に答えさせる tool（AskUserQuestion、plan 承認）と plan mode の非 read 呼び出しは制限強化方向のみ。`$.tool.check` は実行なしで同じ chain を走らせる（classic hook は走らず `hook` 無し）。settings の PreToolUse hook が allow した call では発火しない。`sec-default` 環境での差し戻しは [dialogs.md](dialogs.md) を参照 |
| `tool.judge` | `tool.check` と同じ欄 + `isReadOnly?`, `approver?`（`host` / `person`） | `{ decision, reason?, plugin? }`（classifier 判定。`next(e)` を何度呼んでも 1 回） | instead / after: `{ decision: allow / ask / deny }` で classifier を上書き | — | auto mode が classifier に訊く直前のみ発火。失敗した hook はスキップされ classifier が決めるため guard には `.catch` が必要。classifier の allow は実行済み証拠ではない |
| `tool.offer` | `tool`, `provider`, `for`（`list` / `call`）, `agentId?`, `subagentType?` | `{ isOffered: true }` | instead: `{ isOffered: false, breakPromptCache? }`（`list` は loop の model から隠す、`call` はその呼び出しのみ拒否） | model に見せる tool 一覧から除外可 | 変更は新 thread・compaction または `breakPromptCache: true` まで未反映。`$.ui.invalidate('tool.offer')` で再問い合わせ。失敗 hook は素通し |
| `tool.describe` | `tool`, `description`, `isDeferred?`, `provider`（pinned） | `{ description, isDeferred? }` | after / instead: `description`, `isDeferred` | `description` の置換（tool 説明そのもの） | session 内キャッシュ（`$.ui.invalidate("tool.describe")` まで）。変更すると次 turn で prompt cache 全体が再構築される。実測: hot-reload で説明を変えて再登録した tool は、main の request では開始時の説明のまま、その後に起動した subagent には新説明で載る。deferred tool（SendMessage 等）の書き換えは ToolSearch 読み込み後の entry に反映 |

### prompt・skill 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `prompt.submit` | `text`, `origin`, `wait`, `context?`, `command?`（pinned）, `isMeta?`（pinned）, `attachments?`（`{ type, mediaType?, filename?, id? }`、bytes 無し。文書の要素は `{ type, id }` だけ、stream-json の画像に `filename` は無い。2.1.348 実測）, `turnId?` | `{ text, context?, origin? }` / `{ drop }` | modifying: `text`（画面の user message も追従。`command` 付きでは適用されず通知。`isMeta` 行は実行中 turn 配送分のみ有効）、`context`。instead: `{ drop }`（skill・prompt command は展開前に停止）。`next` 後の `{ drop }` は hook 失敗 | `e.context`（modifying で `next({ ...e, context: [...(e.context ?? []), mine] })`。10 万字・計 20 万字超は先頭と path）。after での追加は付かず log 出力 | `origin` は設定不可。`next` は turn 開始時点で resolve（[events.md](events.md)）。managed install の mod は hook 内で `$.prompt.media({ id })` により添付 bytes を読める（[dollar-api.md](dollar-api.md)）。built-in `diff` は armed file の hunk を `context` に足して送り、`result.drop === undefined` 確認後に disarm |
| `prompt.attachment` | `type`, `text`, `origin`（pinned）, `agentId?`（pinned）, `detail?`（pinned） | `{ text }` | modifying / after / instead: `{ text }`、`{ text: null }` で削除 | 既存 attachment の置換・削除（新規追加は不可） | engine が model 向けに差し込む文（reminder・mode 遷移・mention ファイル等）ごとに発火。`type` 例: `todo_reminder`, `auto_mode`, `nested_memory`, `skill_listing`, `file`, `queued_command`。`<system-reminder>` 枠は chain 外で付与。答えは process 内保持（resume と `$.ui.invalidate` で再問い合わせ）。transcript は原本のまま。`origin.kind` は `engine` / `hook`（settings hook 出力）/ `plugin`（`tool.call` / `prompt.submit` / `prompt.mention` の `context`） |
| `prompt.mention` | `mention`（pinned）, `path`, `offset?`, `limit?`, `agentId?`（pinned） | `{ type, context? }` / `{ deny }` | modifying: `path` / `offset` / `limit`。instead: `{ deny }` | 結果の `context`（after。`next` が返した entry はすべて維持） | `@` 指定ファイルごとに発火。この read では `tool.call` が起きない。失敗 hook はスキップされファイルは読まれる |
| `prompt.section` | `name`, `text`（null 可） | `{ text }` | after / instead: `{ text }`、null で節を削除 | system prompt の節の置換 | `$.ui.invalidate("prompt.section")` までキャッシュ。変更反映は次 turn |
| `prompt.compose` | `model`（pinned）, `promptModel`, `surfaces`, `tools`, `outputStyle`, `traits` | `{ sections: [{ id, text, scope }] }` | after: 節の追加（末尾は `session`）・置換・並べ替え・削除 | system prompt 全体 | `shared` 節が `session` より後に来る戻り値は hook ごと skip。plugin 節の id は `<plugin>:<name>`。節 id は `traits`（`lean` / `bare` 等）で変わるため `next(e)` から読む。`$.prompt.compose(facts?)` で送信せずに組み立て可 |
| `prompt.context` | `blocks`（`claudeMd` / `userEmail` / `attachedProject` / `currentDate`）, `instructionFiles?`（`{ path, kind, content, parent? }`、`kind` は `managed` / `user` / `project` / `local` / `memory`） | `{ blocks, instructionFiles? }` | modifying / after: block の追加・削除・並べ替え・書き換え。`instructionFiles` を変えると `claudeMd` 本文が engine の枠付けで再描画 | 最初の user message に載る context block | 会話ごとに 1 回（compaction と `/clear` で再計算）。実測: resume では再計算されず transcript 内の既存 block が送られる。plugin 独自名の block は 1 回のみ載り以降は更新されないため、可変文は `instructionFiles` か `prompt.submit` の `context` に置く。上位 hook が `claudeMd` 本文を書き換えると `instructionFiles` は `undefined` になる。built-in `agents-md` は `AGENTS.md` を `kind: 'project'` で追加し、engine が CLAUDE.md と同じ位置・枠・告知・agent からの除外規則で描画する。2.1.346 から、context を組み終えた session が別のフォルダへ移る時（`/cd` 等）にも `claudeMd` だけを持って発火し、まだ context に無い答えのファイルが移動とともに送られる。それ以外のファイルの変更と `blocks` の答えは無視される（型定義） |
| `prompt.fill` | `text`, `mode`, `origin`（pinned）, `decorations?` | `{ isFilled, refusal? }` | modifying: `text` / `mode`。instead: `{ isFilled: false }` | — | composer への書き込み。詳細は [prompt-injection.md](prompt-injection.md) |
| `prompt.suggest` | `text`, `origin`（pinned） | `{ isShown }` | modifying: `text`。instead: `{ isShown: false }` | — | composer の薄字提案 |
| `prompt.edit` | `origin`（pinned）, `key?`（pinned）, `text`, `cursor`, `start`, `end`, `inputText` | `{ text, cursor, decorations? }` | modifying: `text` / `inputText`。after: 表示内容。instead: `{ text: e.text, cursor: e.cursor }` で打鍵を消費 | — | 人の打鍵・貼り付け |
| `prompt.change` | `text`, `cursor`, `origin`（`history` / `clear` / `undo` / `plugin` + `name` / `app` / `engine`） | なし | 観測のみ | — | `prompt.edit` を通らない変化（履歴・消去・plugin fill）の後。連続変化は 1 回に集約 |
| `prompt.autocomplete` | `text`, `cursor`, `token`（cursor 末尾の非空白列）, `start`。全欄 pinned | `{ suggestions: [{ text, label?, description? }] }`（core は空） | after: 候補追加（`[...(await next(e)).suggestions, mine]`） | — | engine 候補の下に強調なしで並び、選択すると `text` が `token` を置換。matcher `{ token: /^#/ }` で接頭辞ごとに応答 |
| `skill.prompt` | `skill`, `text`, `frontmatter`, `frontmatterProblem?`, `source`（`userSettings` / `projectSettings` / `policySettings` / `plugin` / `built-in` / `mcp` / `syncedSkills` 等）, `pluginName?`, `path?`（SKILL.md / command `.md` の絶対パス）。`text` と `frontmatter` 以外は pinned | `{ text }` | modifying: `text` / `frontmatter`（内側 hook 向け）。after / instead: `{ text }` | 実測: 返した `text` が model の読む prompt そのものになる | 実測: matcher `{ skill: "<plugin>:<name>" }` で絞れる。`/name`・Skill tool・preload で発火。`frontmatter` は作者記述のままで実効権限ではない（実効権限は `tool.check`）。engine は `frontmatterProblem` があっても拒否しないため hook 側で判断する。`sec-default` 環境では `user` tier はスキップ |

### command・config・attribution・telemetry 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `command.run` | `command`（書き換え拒否）, `args`, `origin`, `presentation`（pinned） | `{ text?, context?, exitCode?, ref? }` | modifying: `args`。instead: `{ text }`。after: 表示出力の置換（開いた panel や model 向け prompt は置換しない） | 結果の `context`（人には見えない user message）。実測: plugin の `.md`（prompt 型）command では `next(e)` 後に足した `context` は破棄される（debug: `a hook's own answer after next() dropped`）。他種 command での after は未確認 | `exitCode` は `-p` で command 単体実行時の終了コード。失敗 hook はスキップされ command 実行。`presentation` は `{ isFullscreen, columns }`。built-in `diff` は `{ command: ['clear', 'resume'] }` を hook し `await next(e)` 後に状態を破棄（`/clear` では `session.start` が起きないため） |
| `command.describe` | `command`（pinned）, `description`, `argumentHint?`, `isHidden`, `immediate`（読取専用）, `provider`（pinned） | `{ description, argumentHint, isHidden }` | modifying / after: 3 欄 | — | typeahead と `/help` 用。`$.ui.invalidate("command.describe")` までキャッシュ |
| `config.set` | `key`（pinned）, `value`, `previous`（pinned）, `provider`（pinned）, `origin`（pinned） | `{ value }` / `{ deny }` | modifying: `value`。instead: `{ deny }` | — | trusted source 管理の項目は core が拒否 |
| `config.describe` | `key`（pinned）, `label`, `description?`, `isHidden`, `provider`（pinned） | `{ label, description, isHidden }` | modifying / after: 3 欄 | — | |
| `attribution.text` | `kind`（`commit` / `pr` / `exemption` / `remedy`）, `text` | `{ text }` | after / instead: `{ text }` | model が書く commit・PR 文向け指示文の置換 | |
| `telemetry.log` | first-party 行（`event`, `props`）または collector record。`to`（`anthropic` / `collector`）は pinned | `{ value: undefined }` / `{ deny }` | modifying: record 内容。instead: `{ deny }`（呼び出し元 Promise が reject） | — | 送信先は変更不可（matcher `{ to: 'collector' }` で絞る）。installed plugin では `*` にマッチしないため名指しか `telemetry.*` で hook。built-in `telemetry` が built-in 以外の呼び出し元を拒否 |
| `telemetry.mark` | `feature`, `kind`（`ok` / `sad` / `bad`）, `reason?`, `props?` | `{ value: undefined }` / `{ deny }` | instead: `{ deny }` | — | 常に `anthropic` 行き。engine 本体は無処理で、built-in が queue する |

### agent 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `agent.offer` | `agent`, `description`, `source`, `provider`（pinned） | `{ isOffered: true }` | instead: `{ isOffered: false }` で一覧除外と dispatch 拒否 | 一覧からの除外のみ（説明変更は不可） | 失敗 hook は素通し |
| `agent.spawn` | `tool_use_id`（pinned）, `prompt`, `description`, `subagentType`, `model?`, `parentModel`（pinned）, `parentAgentId?`（pinned）, `permissionMode?`（pinned）, `background`, `fork`（pinned）, `isTeammate?`, `workflow?`, `resume?`, `name?`（pinned）, `cwd?` | `{ model, agentId?, teammateId? }` / `{ deny }` | modifying: `prompt` / `description` / `subagentType` / `model` / `background` / `cwd`。instead: `{ model }` / `{ deny }` | `prompt` 書き換え（subagent の task）。`deny` 文は Agent tool のエラー | workflow の `agent()` と resume は deny のみ有効。`next` 後の deny は hook 失敗 |
| `agent.report` | `agentId`, `parentAgentId?`, `copiedTo?`, `subagentType`, `provider`, `status`（`completed` / `failed` / `stopped`）, `text` | auto mode の review 結果（`{ text, review?, warning? }`。配送はしない） | instead / after: 最外 hook が返した `{ text }` が配送。`{ consumed: reason }` で配送中止 | 親が読む報告本文 | hook の `review` / `warning` は破棄。workflow の `agent()`・teammate・remote agent では発火しない |

### session・turn 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `session.start` | `cwd`, `surface`, `isInteractive` | `{ cwd }` | 観測のみ | — | process・読み込みごとに 1 回、`/clear` では起きない（[events.md](events.md)）。初回は await されるため `$.tool.register` / `$.command.register` は turn 1 に間に合う。2.1.335 から hook 内で `on()` 可。built-in は `next(e)` を待たせない（`agents-md` は telemetry を await せず `return next(e)`） |
| `session.receive` | `origin`（pinned）, `text`, `event?`（pinned）, `agentId?`（pinned） | `{ text }` / `{ consumed }` | modifying: `text`。instead: `{ consumed }`（queue にも transcript にも入らない） | 配送本文の置換・破棄 | 別 session・Remote Control・relay からの配送 |
| `session.append` | `message`（`type` / `name?` / `role?` / `isMeta?` は pinned、`content`）, `door`（pinned）, `origin`（pinned）, `uuid`（pinned）, `agentId?`（pinned） | `{ message, uuid }` / `{ deny }` | modifying: `content`（text block、`tool_result` の `content` / `is_error`。media block は削除・移動のみ。`tool_use`・`thinking`・未知 block・`tool_use_id` は復元）。`next` なしの答えや別行返却は skip | 保存行の書き換え（以後の request は書き換え後の形で送信） | 会話保持行ごとに保存前発火。`door`: `prompt` / `command` / `response` / `tool-result` / `tool-message` / `delivery` / `attachment` / `hook-context` / `note`（plugin の `$.session.append`）/ `compaction` / `notice` / `queue`（会話の行ではなく transcript の `queue-operation` 記録本文。書き換えると queue 記録を送った prompt と違う形にできる）。画面・SDK stream には書き換え前が一瞬出ることがある。`{ deny }` は door `note` のみ。matcher `{ door: 'tool-result' }` で絞る。実測: API error 行は door `response`（`message.type: 'assistant'`, `origin: { kind: 'model', model: '<synthetic>' }`）で通り `content` は画面表示文（`API Error: 529 ...`）のみ（分類は `classic.StopFailure` の `error`）。実測（2.1.333）: `name` / `data` 付き append は door `note`（`e.message` に `name` / `data` が載る）、`lasts: 'transcript'` は engine が door `notice`・`name: 'state:kept'`・`data: { key, value }` で残す。`/compact` 出力行は door `compaction`（[events.md](events.md)） |
| `session.send` | `to`, `text`, `origin`（pinned）, `agentId?`（pinned） | `{ isDelivered: true }` / `{ isDelivered: false, reason }` | modifying: `text` / `to`（宛先再判定）。instead: `{ isDelivered: false, reason }` / `{ isDelivered: true }`（自前配送時） | 受信側本文。拒否 `reason` は送信側 model が tool 結果として読む。実測（2.1.295）: instead の `true` は `Delivered by a plugin hook; nothing else was sent.`、`false` は `Not sent: a plugin hook refused it (<reason>).` | plugin 自身の `$.session.send` は自 hook を通らない（[events.md](events.md)） |
| `session.compact` | `trigger`（pinned）, `agentId?`（pinned）, `instructions?`, `messages` | `{ messages, tokensBefore?, tokensAfter?, usage? }` / `{ skip }` | modifying: `instructions` / `messages`。after: `messages`。instead: `{ messages }` / `{ skip }` | compaction 後の会話そのもの | `trigger`: `manual` / `auto` / `plugin` / `precompute`。実測: session id 不変、`session.start` 不発。chain 内の `$.session.append` は compact 後に残らない（[dollar-api.md](dollar-api.md)） |
| `session.load` | `id?`, `messages?`（pinned。残す行は `role` と `handle` のみ） | `{ id }` / `{ skip }` | before / instead: `{ skip: reason }` で差し替え中止（`{ id }` は core のみ返却） | — | `/resume`・`/clear`・`/branch`・`/btw`・`/rewind`・plan と `$.session.load`。詳細は [events.md](events.md) |
| `session.state` | `status`（`busy` / `waiting` / `idle`）, `waitingFor?` | `{ status }` | 観測のみ | — | 変化時のみ発火、待機なし。`$.session.info().state` と同値（[events.md](events.md)） |
| `session.stop` | `isTurnRunning`, `source`（`user` / `session` / `system`、pinned）, `via`（`terminal` / `client`、pinned） | `{ isTurnRunning }` | 観測のみ（Stop は hook によらず進行） | — | 人の Stop（Esc / Ctrl+C、client interrupt）。`$.turn.abort`・permission 拒否では不発。`source` / `via` は 2.1.335 から（[events.md](events.md)） |
| `session.attach` | `surface`, `clientId`, `viewport?` | `{ clientId }` | 観測のみ | — | remote client の roster 参加時 |
| `session.detach` | `surface`, `clientId`, `reason` | `{ clientId }` | 観測のみ | — | `reason: end` は `session.end` の短い予算内で実行 |
| `session.measure` | `context`, `rateLimits`, `cost?`, `changed` | `{ changed }` | 観測のみ | 実測: — | main の turn ごと・rate limit 窓が 1 point 動いた時 |
| `session.end` | `reason`（`prompt_input_exit` / `clear` / `resume` / `logout` / `other` / `unload`）, `sessionId`, `resume` | `{ sessionId }` | 観測のみ | — | chain 全体で短い wall-clock 予算を共有（`next.budget`）。`unload` は該当 plugin のみ発火し他リソースは既に解放済み（[events.md](events.md)） |
| `turn.start` | `text`, `turnId`, `agentId?`（pinned） | `{ turnId }` | 観測のみ | 実測: — | main のみ見るなら `e.agentId !== undefined` を素通し。spawn 入れ子内 hook は agent の start を受けない |
| `turn.step` | `turnId`（pinned）, `index`（pinned）, `model`, `effort?`, `messageCount`（pinned）, `agentId?`（pinned） | stream。末尾に `{ turnId, index, answer, toolUses, serverToolUses?, stopReason, usage }` | modifying: `model` / `effort`。chunk 書き換え。instead: `next` なしで返却（request 未送信） | —（送信 messages は engine 管理で pinned） | `serverToolUses` は API 側実行 tool で拒否・書き換え不可 |
| `turn.complete` | `answer`, `durationMs`, `isAborted`, `turnId`, `agentId?`（pinned）, `usage?`, `reason`（`answer` / `aborted` / `refusal` / `error`）, `refusal?` | `{ text, usage? }` | after: 異なる `text` を返すと answer の下に表示（transcript 不変） | 実測: — | agent 終了は spawner 含む全 hook が受信。実測: API error 終了時は `reason: 'error'`, `answer: ''` でエラー分類・表示文は `e` に無し |

### vcs・plugin・engine 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `vcs.detect` | `path`（folder） | 作業コピー `{ vcs, root, mainRoot, revision, branch, defaultBranch, remote }` または `null` | after / instead: 独自 VCS の作業コピーを返す（入れ子は近い方優先） | 環境 block の VCS 名と branch（git 以外なら git status と commit / PR 手順が外れる） | core は git。失敗 hook は素通し |
| `vcs.diff` / `vcs.isolate` / `vcs.list` / `vcs.status` / `vcs.release` | `diff`: `path`, `vcs`, `base`（`head` / `default`）, `paths?`, `isStatOnly?`。`isolate`: `name`, `from`, `for`（`agent` / `session`）, `agentId?`, `parentAgentId?`, `base`（`fresh` / `head`）。`list`: `path`。`status`: `path`, `name?`, `vcs?`, `since?`, `agentId?`。`release`: `path`, `name`, `vcs`, `agentId?`, `isDiscard`, `reason` | `diff`: `{ base, files }` / `{ unknown }`。`isolate`: `{ path, vcs, revision?, branch? }` / `{ deny }`。`list`: 作業コピー配列。`status`: `{ changes, unpublished, revision? }` / `{ unknown }`。`release`: `{ isReleased: true }` / `{ kept }` | instead: 独自 VCS 作業コピーとして応答（matcher `{ vcs }` で絞る） | `vcs.status` の `changes` は git 以外の VCS 時に 30 秒・2000 字まで model が読む | core は git worktree を作成・削除。詳細は [events.md](events.md) |
| `plugin.register` | `name`, `tier`, `root`, `version?`, `provenance`, `uses`（`events` / `calls` / `env?` / `state?`、validate と同じ走査結果）。全欄 pinned | `{ allow: true }` | instead: `{ refuse }` | — | 判定は `tier` と `uses` で行う（`name` / `root` / `version` / `provenance` は自己申告で改名迂回可）。judge は先に admit された plugin とバイナリ。built-in `sec-default` は `{ tier: 'user' }` と `.catch` で fail closed。`provenance` は `<name>@<marketplace>` / `<name>@inline` / `<name>@builtin`。実測: `--plugin-dir` は plugin id `<name>-inline`・`$.plugin.root` は指定ディレクトリ、marketplace install は root `<plugins>/cache/<marketplace>/<plugin>/<version>`・data dir `<plugins>/data/<plugin>-<marketplace>` |
| `engine.create` | `plugins` | ここまで構築された `$` | after: noun 追加。`user` tier 以外は noun の withhold 可。追加・差し止めは名前指定 `on('engine.create', ...)` のみ有効で、`*` / `engine.*` / `!tool.*` は観測のみ（2.1.323 実測: 返却値は無視され `[WARN] ... the on("*") hook returned something other than next(e) at engine.create, which it only observes; ignored`、追加したつもりの `$.<noun>` は `undefined`） | — | validate 許容形式は 1 通りのみ: `on('engine.create', async ($, e, next) => { const { fs, process, ...beneath } = await next(e); /* return しない文 */ return { ...beneath, voice: voiceOf() } })`（`let` / `var` 束縛、`Object.assign` 等への渡し、最後以外の `return` は validate エラー。ただし実行時読み込みは止まらない。[develop.md](develop.md)）。他 plugin の noun 置換は読み込み失敗。実測（2.1.323、`user` tier）: core noun（`clock` / `process` 等）の置換・差し止めは module ごと除外（`engine.create replaced $.clock, added by core; to change what a method does, hook the method` / `engine.create withheld $.process, added by core; ...; unloaded`）。除外されても stream-json の `plugin_errors` は `null` で `plugins` に残り、debug log の `[ERROR] ... hooks module did not load: engine.create failed (...)` のみに出る。この時点の `$` は空（[events.md](events.md)）。built-in `telemetry` は `{ ...{ telemetry }, ...beneath }` で既存 noun を上書きしない形で追加 |

### ui 系

| event | `e` の主要な欄 | `next(e)` の結果 | 書き換え（配置） | model に届く | 備考 |
|---|---|---|---|---|---|
| `ui.render` | `surface`, `component`, `requestId`, `viewport?`, `props` | 描画 tree | modifying: `props`。after: ラップ。instead: 自前 tree | — | 高頻度のため matcher 必須（[events.md](events.md)）。不正 tree や描画中 throw は engine 描画にフォールバック。`Pane` は `$.ui.open` で開く唯一の component で permission ダイアログは描画不可。`AbovePrompt` 等の `props.view` は `{ agentId?, isScrolledBack? }`（読取専用）。`isScrolledBack`（2.1.336 から）は transcript が最下部から離れている間 `true` で、変化時に再実行（実測 2.1.336 tmux fullscreen `AbovePrompt`: 起動時 `false` → PageUp で `true` → 最下部で `false`。classic と 2.1.335 は `{}`）。`Pane` の `props.scroll` は `{ offset, bodyRows }`（実測 2.1.337: tab 復帰直後は画面位置維持のまま `offset: 0` が来て次再描画で正規化。位置保持には `ui.scroll` を使う） |
| `ui.resolve` | `surface`, `component` | surface の element 表 | after: element の置換・削除 | — | 描画ごとでなく読み込み時に発火 |
| `ui.press` | `plugin`, `element`, `component`, `requestId`, `surface`, `link?` | `{ element }` | instead: `{ element }` で押下を消費。modifying: `link.href` | — | 対象は plugin が描画した要素のみ |
| `ui.input` | `plugin`, `element`, `component`, `requestId`, `surface`, `kind`, `value` | `{ element, value }` | modifying: `value`。instead で消費 | — | |
| `ui.select` | `plugin`, `element`, `component`, `requestId`, `surface`, `value` | `{ element, value }` | modifying: `value`。instead で消費 | — | |
| `ui.message` | `surface`, `component`, `requestId`, `element`, `module`, `data` | `{}` / `{ props }` | modifying: `data`。after: `{ props }` で再描画なしに props 伝達 | — | 自 plugin の `Client` の post のみ |
| `ui.fault` | `surface`, `component`, `requestId`, `element`, `module`, `phase`, `reason` | `{}` | 観測のみ | — | 自 plugin の `Client` 失敗のみ。`reason` は非信頼文字列 |
| `ui.scroll` | `component`, `requestId`, `offset`, `by`, `bodyRows`, `contentRows`, `origin`, `pointer?` | `{}` / `{ deny }` | modifying: `offset`。instead: `{}` / `{ deny }` で抑止 | — | `by` はホイール 1 tick で ±1、page キーで ±`bodyRows`。`overflowY="scroll"` の Box を持つ pane では `bodyRows` / `contentRows` はその Box のみ計測（2.1.337 実測: body 39 行 pane で `bodyRows: 36, contentRows: 60`）。`pointer` はホイール時のみ（2.1.337 実測） |
| `ui.focus` | `component`, `requestId`, `plugin?`, `element?`, `origin` | `{}` / `{ deny }` | modifying: `element`。instead: 移動抑止 | — | |
| `ui.key` | `component`（`Prompt` / `Pane` / band）, `requestId`（`site:prompt` / pane id）, `plugin?`, `key` と修飾（`ctrl` / `shift` 等）, `action?`。`action` 以外は pinned | `{}` | modifying: `action` を規定集合（prompt は `chat:newline` / `history:search` / `scroll:*` 等、pane と band は `abovePrompt:*` / `pane:*`）に差し替え。instead: `{}` で消費 | — | 端末のみ。50 ms 超過で通常処理へ進む。bind 済み chord・paste・Ctrl+C / D / Z・engine ダイアログ下では不発。unbound chord（`ctrl+x c`）は 1 つの `key` で発火（2.1.337 実測）。詳細は [events.md](events.md) |
| `ui.tip` | `candidates`（`{ id, source, priority, label?, sessionsSinceShown }` の配列） | `{ id }`（null で非表示） | modifying: `candidates` 削減。instead: `{ id }` 選択、`{ id, text, label? }` で独自 tip、`{ id: null }` | —（人向け tip 行のみ） | 端末のみ。`spinnerTipsEnabled: false` では不発。独自 tip は履歴を持たず候補にもならない |
| `ui.offer` | `kind`（`upsell` / `hint` / `suggestion`）, `place`（`toast` / `prompt`）, `id` | `{ isShown: true }` | instead: `{ isShown: false }` | — | 端末のみ。Claude Code 本体の upsell / hint toast と prompt suggestion（2.1.348 から）。toast の回答は offer ごとにキャッシュ、suggestion の回答は保持されず断ると生成の request が省かれる |
| `ui.pointer` | `surface`, `component`（`Backdrop`）, `requestId`, `scene`, `type`（`click`）, `x`, `y` | なし | 観測のみ | — | theme 設定 plugin の hook のみ受信（未検証、型定義のみ） |

## model に文脈を渡したい時の event の選び方

| 渡したい場面 | event と欄 | 配置 |
|---|---|---|
| tool の結果に添える（subagent も `e.agentId` で区別） | `tool.call` の結果 `context` | after |
| 人の prompt に添える | `prompt.submit` の `e.context` | modifying（after は付かない） |
| `@` で指定したファイルに添える | `prompt.mention` の結果 `context` | after |
| skill の展開文を変える | `skill.prompt` の `{ text }` | after / instead |
| engine が差し込む reminder 等を書き換える・消す | `prompt.attachment` の `{ text }` / `{ text: null }` | after / instead |
| system prompt・会話冒頭の context block を変える | `prompt.section` / `prompt.compose` / `prompt.context` | after |
| command hook と同じ口で添える | `classic.*` の結果 `additionalContext`（[capabilities-ops-classic.md](capabilities-ops-classic.md)） | after |
| turn 終端に model をもう 1 回動かす | `classic.Stop` の `additionalContext` | after（2 回目は `stop_hook_active: true` で停止判定） |
| event を待たず会話へ 1 行足す | `$.session.append({ message: { type: 'user', content: [{ type: 'text', text }] }, agentId? })` | 任意時点（人には打鍵として見えず model が読む）。compaction chain 内は消滅、`turn.start` 内は初回 request に間に合わない（[dollar-api.md](dollar-api.md)） |
| session 初回 request に確実に載せる（起動・resume・`/clear`・compact 後も） | `prompt.submit` で `$.state` 印が無ければ `$.session.append` + 印セット。`session.compact` after で印を立て直す | before（実装パターンは [practices.md](practices.md)） |
| 別 turn として渡す | `$.prompt.submit({ text })`（`asUser: true` で枠なし） | session が idle になってから |

- `session.measure` / `turn.start` / `turn.complete` は観測専用で文脈を渡せない（実測）。拾った値を次機会へ渡す場合は `$.state` に置いて上記 event で読む。
- 組織管理環境（`sec-default`）では `user` tier の `skill.prompt`・`prompt.attachment`・`prompt.section` / `prompt.compose` / `prompt.context`・`classic.*` はスキップされる。そこでも有効なのは `tool.call` / `prompt.submit` / `prompt.mention` の `context` と、`$.session.append`（door `note`）/ `$.prompt.submit` である。

## thinking（extended thinking block）の扱い

実測（隔離環境、Claude Code 2.1.304 / Sonnet 5.5 high）:

| event | thinking の到達 | 構造 |
|---|---|---|
| `turn.step` の stream chunk | 生成中に逐次 | `{ kind: "thinking", index: 0, text }`（text 本文は `{ kind: "text", index: 1 }`） |
| `session.append`（door `response`） | 完了後、text とは別行 | `{ type: "thinking", thinking, signature }` |
| `ui.render` / `classic.Stop` / `prompt.attachment` | 到達しない | — |

- **読めるが書き換えは戻される**: `session.append` で `thinking` / `signature` を書き換えて `next` に渡しても結果・transcript とも原文に戻る（debug log: `a rewrite of row … is not kept: what it changed is pinned`）。
- **thinking に応じた文脈注入**: `session.append`（door `response`）で thinking を読み `$.state.set(ref, …)` → 次の `prompt.submit` で `$.state.get(ref)` を確認して `context` へ 1 行足し state を消す（到達確認済み）。main のみに絞るなら `e.agentId` が無い event に限定する。
- **未検証**: `classic.Stop` / `classic.UserPromptSubmit` の `additionalContext` 経由、および Opus / Fable での chunk 形式。

## 2026-10-14 時点の未確認事項

- `command.run` の after に足した `context` が、plugin の `.md` 以外（`$.command.register` した command、built-in）で届くか。
