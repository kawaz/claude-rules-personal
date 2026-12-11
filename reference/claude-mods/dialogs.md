# Claude Mods とダイアログ

permission 確認・AskUserQuestion・MCP Elicitation・engine 自身のダイアログについて、mod から読める情報、割り込める地点、返せる値をまとめる。本稿は Claude Code 2.1.299 の型定義、built-in `sec-default` の README、および 2.1.284 の実機観測（default permission mode）に基づく（`ui.key` は 2.1.337 の型定義、Claude が書いた mod の確認ダイアログは 2.1.321 で確認）。

## 要点

- **表示前に決めるのが基本**: permission は `tool.check` または `classic.PermissionRequest` で応答すればダイアログは表示されない。ただし人に回答を求める tool（AskUserQuestion、plan の承認）では、`tool.check` の `allow` でダイアログを消せない（制限を強める方向のみ有効）。
- **表示中のダイアログを閉じる**: `tool.call` の during 配置で制御できる。AskUserQuestion は回答（`{ result }`）を返せるが、permission は `{ deny }` のみ（許可側は tool の実行結果を作れないため、表示前に決める必要がある）。
- **engine 製ダイアログのボタンを押す API はない**: `ui.press` / `ui.input` / `ui.select` の対象は plugin 自身が描画した要素に限られる。
- **描き換えられるのは AskUserQuestion のみ**: permission ダイアログは engine だけが描画する（mod は `$.ui.notice(tool_use_id, text)` で下部に 1 行追加できる）。
- **engine 自身のダイアログには触れない**: workspace trust、Claude が書いた mod を有効にするかの確認（2.1.321 の `auto` / `bypassPermissions` では表示されない）、update、login、`/config`、cross-session 受信の保留確認、survey には event も component も存在しない。workspace trust 承諾前は module 自体が読み込まれない。

## permission の時系列

```mermaid
flowchart TD
  TC["1. tool.call (before / modifying / during)"] -->|"{ deny } または { result } (instead)"| END1["ダイアログなしで終了"]
  TC -->|"next(e)"| PTU["2. classic.PreToolUse (allow / ask / deny / updatedInput)"]
  PTU --> CHK["3. tool.check (allow / ask / deny を上書き可)"]
  CHK --> SEC["組織管理下: sec-default が user tier の緩和を検証・差し戻し"]
  SEC -->|"allow"| RUN["tool 実行 -> tool.call の next(e) 解決"]
  SEC -->|"deny"| DENY["拒否 (ToolUse isErrored)"]
  SEC -->|"ask"| DEC["4. ask の決着 (classifier / headless / ダイアログ経路)"]
  DEC -->|"auto mode classifier が拒否"| PD["classic.PermissionDenied (retry 可)"]
  DEC -->|"対話ダイアログへ"| PR["5. classic.PermissionRequest (behavior: allow / deny)"]
  PR -->|"allow"| RUN
  PR -->|"deny"| DENY
  PR -->|"未決着"| DLG["6. ダイアログ表示 (engine が描画)"]
  DLG -->|"7. 人の許可"| RUN
  DLG -->|"7. 人の拒否"| DENY
  TC -.->|"during 配置で外部契機から { deny } (AskUserQuestion は { result } も可)"| DLG
```

1. **`tool.call`**: ダイアログは `next(e)` の内側で発生する。`{ deny }` や `{ result }` を返せばダイアログは出ない。引数は書き換え可能（`tool` / `tool_use_id` / `agentId` は不可）。managed settings の hook が先に実行される。
2. **`classic.PreToolUse`**: `tool.call` の core 内で発火する。`allow` / `ask: string` / `deny: string` / `updatedInput` / `additionalContext` を返せる。
3. **`tool.check`**: mode が ask を決着させる前に発火する。`next(e)` が engine の判定（rules / mode / tool 自身の check / PreToolUse）を返し、hook は許可・拒否のどちら向きにも覆せる。戻り値は `{ decision: 'allow' | 'ask' | 'deny', reason?, rule? }`（engine の判定には `hook` = 決定した classic hook event と、`ceiling` = 組織が connector の tool に設けた上限も含まれる）。`e` は全欄 pinned のため、引数変更は `tool.call` で行う。いずれかの plugin が hook している場合のみ発火し、settings の PreToolUse hook が allow した call では発火しない。plan mode の非 read 呼び出しは制限を強める方向のみ有効。
4. **ask の決着**: mode の decider（ダイアログ、auto mode の classifier、headless host）が判定する。classifier が拒否すると `classic.PermissionDenied` が発火する（`retry` を返せる）。
5. **`classic.PermissionRequest`**: ダイアログ表示の直前に発火する。`{ decision: { behavior: 'allow', updatedInput?, updatedPermissions? } }` または `{ decision: { behavior: 'deny', message?, interrupt? } }` を返せる。
6. **ダイアログ**: engine のみが描画する。
7. **人の応答**: 拒否なら `ToolUse` の `isErrored`、許可なら tool が実行され `tool.call` の `next(e)` が `{ ref, result, text, isReadOnly? }` で resolve する。

`$.tool.check({ tool, input })` を使うと、同じ判定ロジックを問い合わせのみで実行できる（tool 実行・ダイアログ・PreToolUse・classifier はいずれも走らない）。対象の呼び出しがダイアログになるかを事前に調べる手段として使える。

### 組織管理環境（`sec-default` の保護）

- `user` tier の mod が `tool.check` の判定を緩めたり言い換えたりした場合、`sec-default` は `user` tier 抜きで chain を再実行し、deny と「settings rule・classic hook・setting 自身の check・組織の ceiling・host（SDK の `can_use_tool` 等）が根拠の ask」を元の判定へ戻す。mod の `allow` で消せるのは、根拠を名指さない mode 自身の ask のみである。
- 差し戻し時は transcript と debug log に 1 度 `<plugin> tried to lift a deny rule in your settings from a <tool> call (<rule>); the deny rule holds over the plugins you install (allowModsToOverrideDenyRules)` と出力される（言い換えのみの場合は `tried to reword`）。
- managed settings の `pluginConfigs["cc-plugin-sec-default@builtin"].options.allowModsToOverrideDenyRules: true`（リテラルの `true` のみ）で解除できる。
- 差し戻された ask は ask のまま残るため、ユーザーの classic `PermissionRequest` hook はこれに応答できる（これを止めるには `allowManagedHooksOnly` を使う）。

## 実測結果

| 検証内容 | 結果 |
|---|---|
| `tool.check` で `{ decision: 'allow' }`（engine が ask にする `touch`） | ダイアログなしで実行。`classic.PermissionRequest` も発火しない |
| `tool.check` で `{ decision: 'ask', reason }`（engine が allow にする `echo`） | ダイアログが表示され `Hook tool.check requires confirmation for this command: <reason> [plugin:<name>]` と出る。選択肢は Yes / No のみ |
| `classic.PermissionRequest` で `{ decision: { behavior: 'allow' } }` | ダイアログなしで実行。tool 行に `Allowed by PermissionRequest hook` と表示 |
| `tool.call` の during 配置で、ダイアログ表示後に外部契機から `{ deny }` | 表示中の permission ダイアログが閉じ、model には `Error: <deny の文>` が返る。tool は実行されない |
| `tool.call` で AskUserQuestion に `next` を呼ばず `{ result: { questions, answers } }` | ダイアログも `tool.check` / `PermissionRequest` も出ない。model が読む `tool_result` は人が答えた場合と同文（transcript の `toolUseResult` に `annotations: {}` が無い点のみ異なる） |
| 同 during 配置で、AskUserQuestion 表示中に外部から回答 | ダイアログが閉じる（7 秒後・21 秒後とも成功）。debug log は `Aborting: tool=AskUserQuestion` → `resolved by a hooks module (result)`。人が先に答えれば `next(e)` 側が勝つ |
| `tool.check` 内で `$.process.run(['sleep','20'])` | 時間予算超過なし。画面は tool 行が `Waiting…` と spinner、フッタが `esc to interrupt` |
| 上記待機中に Esc | `$.process.run` が `aborted` で reject し、tool は `Interrupted`、transcript に `tool.check hook skipped: threw ...` が出力される |
| `tool.check` 内で `$.ui.ask` | AskUserQuestion ダイアログ（header `Plugin`）が表示され、回答を decision に使える。デッドロックなし。呼び出した hook 自身は入れ子の `tool.check` に呼ばれない |
| AskUserQuestion の permission 判定 | engine の `tool.check` 判定は `{ decision: 'ask', reason: 'Answer questions?' }` で、`classic.PermissionRequest` も発火する |

`classic.PermissionRequest` の `e` が持つキーは `session_id` / `transcript_path` / `cwd` / `prompt_id` / `permission_mode` / `hook_event_name` / `tool_name` / `tool_input` / `permission_suggestions?` と、`effort?` / `model?` / `context_window?`（後 2 つは 2.1.345 から。値は [capabilities-ops-classic.md](capabilities-ops-classic.md) の共通欄）、subagent の call では `agent_id` / `agent_type`（2.1.345 実測）。`tool_use_id` は含まれない（`tool.call` / `tool.check` 側にはある）。`permission_suggestions` はダイアログの「今後聞かない」系選択肢に対応する（例: `Yes, and always allow access to <dir> from this project` に対し `[{ type: 'addDirectories', directories: [cwd], destination: 'session' }, { type: 'setMode', mode: 'acceptEdits', destination: 'session' }]`）。mod 由来の ask と AskUserQuestion の場合は key 自体が存在しない。

## AskUserQuestion の構造

- **`tool.call` の入力**: `questions`（1〜4 件、各要素は `question` / `header` / `options`（2〜4 件、`label` / `description`）/ `multiSelect`）、`title?`、`annotations?`、`metadata.source?`。
- **出力（`result`）**: `{ questions, answers: { <質問文>: <ラベル> }, annotations?, afkTimeoutMs? }`。multi-select はカンマ区切り。`result` は tool の出力 schema で検証される。
- **`ui.render`（`component: 'AskUserQuestion'`）**: `props` は `{ tool, questions, metadataSource? }`、`requestId` は `tool_use_id`。`next({ ...e, props })` で `questions` を書き換えられる（schema に合わなければ原本が描かれる）。focus 位置、選択中の option、"Other" への入力途中は読めない。
- **`$.ui.ask(question, options)`**: header `Plugin`、`tool_use_id` が `toolu_plugin_...` の AskUserQuestion を出し、選ばれたラベル（複数はカンマ連結、"Other" は自由文）を返す。dismiss 時と `-p` では reject される。
- **放置時の自動解決**: 既定では約 6 分放置しても解決しない。環境変数 `CLAUDE_AFK_TIMEOUT_MS` を設定すると、ダイアログ下に `auto-continue in Ns · any key to stay` が表示され、指定時間で `answers: {}` と `afkTimeoutMs` を返す（model には `No response after Ns — the user may be away from keyboard. ...` が渡る）。

## MCP Elicitation

`classic.Elicitation`（ダイアログ前、`{ mcp_server_name, message, mode?, url?, elicitation_id?, requested_schema? }`）と `classic.ElicitationResult`（応答後、`action: 'accept' | 'decline' | 'cancel'`, `content?`）がある。mod の型定義で返せるのは `block` / `preventContinuation` / `stopReason` のみで、実質的に decline しかできない（command hook の `hookSpecificOutput` にある accept と `content` は mod の型定義に存在しない）。

## ダイアログ中の間接的な信号

- `$.prompt.fill` が `{ isFilled: false, refusal: 'dialog' }` を返す（型定義ではダイアログ全般と記載。実測は AskUserQuestion 表示中）。
- `$.prompt.suggest` はダイアログが入力欄を返すまで待たされる。
- pane の focus 取得は拒否され、キーボード操作なしで開く。`Button` の `action`（keybinding）も効かない。
- `ui.key` は engine のダイアログ・メニュー・検索の下では発火せず、質問が待機中の間は pane と band でも発火しない（2.1.337 の型定義）。ダイアログ中のキー入力を mod から拾う手段はない。
- survey が表示されている間は `AbovePrompt` の `props.hasSurvey` が `true` になる。

## 待機・承認パターンの選び方

| パターン | 仕組み | 確度 |
|---|---|---|
| 表示前に即決する | `tool.check` / `classic.PermissionRequest` でポリシーに基づき即答する | 実測済み |
| 表示前に外部へ問い合わせて待つ | `tool.check` 内で `$.process.run` / `$.http.fetch` により外部へ問い合わせ、回答を `{ decision }` で返す。タイムアウト時は `next(e)` に委ねてダイアログを出す | 実測済み（予算・表示・Esc） |
| ダイアログ表示と外部回答を競合させる | `tool.call` で `const p = next(e)` を走らせたまま外部回答と race する。AskUserQuestion は `{ result }`、permission は `{ deny }` のみ有効 | 実測済み |
| mod から人に確認する | `$.ui.ask` を呼ぶ（`$` 呼び出しのため hook の時間予算を消費しない） | 実測済み |
| 自前の承認 UI を描く | `$.state` に pending 状態を置き Pane / AbovePrompt に描画する。押下を module 内 Promise で待つと時間予算を消費するため、一度 deny して押下後に再実行させる設計になる | 推測 |

## 2026-10-14 時点の未確認事項

- auto mode で `classic.PermissionRequest` が発火するか。
- `classic.Elicitation` に型定義外の `action` / `content` を返したときのランタイム挙動。
- AskUserQuestion の入力 schema が 2 系統（`kind` 付きと無し）あり、既定でどちらが model に提示されているか。
- AFK 自動解決の既定値の出所と、during 配置の hook が `hasExternalRacer` に該当するか。
