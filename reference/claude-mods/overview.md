# Claude Mods の仕組み

Claude Mods は、Claude Code の plugin が持てる 5 種目の hook（function hook）である。配布・発見の単位は従来の plugin のままで、`hooks/hooks.json` に command / prompt / agent / http と並べて TypeScript / JavaScript モジュールを指定する。

本稿は Claude Code 2.1.299〜2.1.340 の型定義（`.claude-plugin/types/claude-code/index.d.ts`）、公式リポジトリ `anthropics/claude-code` の `mods/`（README と built-in mod のソース）、および実機観測に基づく。Mods は 2.1.287 から標準で有効であり、有効化・無効化の設定はない。公式 README には API が予告なく変わり得る旨の注記が残っている（README の「function hooks が有効な環境でのみ読み込まれる」という記述は現状と合わない）。型定義の冒頭にはその注記は無い（2.1.340 で確認）。開発手順と検証コマンドは [develop.md](develop.md) を参照。

## plugin の構成（基本 3 ファイル）

```text
<mod>/
  .claude-plugin/plugin.json   { "name": "<mod-name>", "version": "0.1.0", "description": "<one line>" }
  hooks/hooks.json             { "description": "<任意>", "modules": ["./register.ts"] }   (hooks.json からの相対パス、1 plugin 1 module)
  hooks/register.ts            register(on, options) を export する
```

- `$.state` を使う場合や `$` に独自の noun を追加する場合は、`types/index.d.ts` に型契約を書く（`declare module 'claude-code' { interface PluginState { '<plugin>': { <key>: <型> } } }` または `interface EngineInterface { <noun>: ... }`）。配置先が `./types/index.d.ts` なら `plugin.json` の `"types"` は省略でき、別の場所なら `"types"` で指定する。
- 実測（2.1.299 / 2.1.309）: `$.state` の key を `PluginState` に宣言しないと、`claude plugin validate` が `<plugin>.<key> is not declared: the manifest's types contract must name it in interface PluginState { ... }` で失敗し、module も読み込まれない。型契約ファイルは型の export のみを持てる（トップレベルの `export {}` があると `a contract exports types and nothing else` で契約として認識されない）。
- 対応拡張子は `.ts .tsx .jsx .js .mjs .cjs .mts .cts` のみ。すべて ES module として扱われ `require` は使えない。plugin 内の別ファイルは静的な相対 `import` で読み込む（実測: 2.1.299 の対話 session で相対 `import` が動作し、2.1.309 の `claude plugin test` でも実行可能）。動的 `import()` を含む module は読み込まれない。
- JSX はグローバルの `h` / `Fragment` へコンパイルされるため、`h` / `Fragment` を自分で宣言・import せず、`@jsx` pragma も書かない。UI 要素（`Box` / `Text` / `Button` 等）は `$.ui.resolve(e)` で描画先 surface ごとに取得する。
- 同じ `hooks.json` 内の command hook 等のエントリは module と並走する。
- ユーザー所有のフォルダから mod を読み込むたびに、engine がそのディレクトリへ `.claude-plugin/types/`（型定義本体の `claude-code/`、その build の built-in tool 入出力型の `claude-code-tools/`、直近 reload 時に接続していた MCP tool 入力型の `claude-code-mcp/`、および `plugin.json` の `"dependencies"` に挙げた plugin の型契約）と、自前の設定が無ければそれを extends する `tsconfig.json` を自動生成する（`-p` や SDK session では生成しない）。

## `options`（`userConfig`）

`register(on, options)` の第 2 引数 `options` には、manifest の `userConfig` で宣言した項目の値が既定値補完済みの状態で渡される。

- 保存先は `settings.json` の `pluginConfigs[<plugin id>].options`（sensitive な値は secure storage）。plugin id は install 版が `<name>@<marketplace>`、built-in が `<name>@builtin`、`--plugin-dir` が `<name>`（または `<name>@inline`）。参照元は user settings・`--settings`・managed settings であり、project の `.claude/settings.json` は plugin の options には読まれない（built-in `agents-md` の README）。
- module 読み込み前に宣言済みの `type` で検証され、required な項目が欠けていると項目名付きで読み込みが失敗する。`options` 候補を宣言した string 項目は `/config` で picker になり、保存値が候補外なら未設定扱いとして既定値が使われる。
- `/config` での key は `<plugin>.<field>`。CLI の `claude plugin configure <plugin>` で項目一覧と未設定項目を確認でき、`--values-stdin` で書き込める。`/plugin` の "Configure options" は `--plugin-dir` の plugin にも表示される。
- options を変更すると plugin が reload され、`register` が新しい値で再実行される。hook 側では `options` を closure で参照すればよい。
- 実測: manifest に `userConfig` が無い状態で `options` を受け取ると、debug log に `options requested but its manifest declares no userConfig` と出力され、全項目が未設定になる。

built-in `agents-md` の例（読み取りを 1 関数に閉じ、未設定・typo・型違いを既定値へフォールバックする）:

```ts
export function register(on: On, options: PluginOptions): void {
  const mode = MODES.find(m => m === options.instructionFiles) ?? DEFAULT_MODE
  if (mode === 'claude-md') return   // 何も hook しない mode
  on('prompt.context', async ($, e, next) => { ... })
}
```

## hook の構造と middleware モデル

```ts
export function register(on) {
  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    // before
    const r = await next(e)   // 内側の hook と engine 本体の処理
    // after
    return r
  })
}
```

Mod の hook は Koa スタイルの入れ子（middleware）として実行される。同一 plugin 内では先に登録した hook が外側（優先度が高い）、plugin 間では tier 順に外側から内側へ並ぶ。

```mermaid
flowchart LR
  subgraph Outer["外側から内側へ (before / modifying)"]
    direction LR
    P["prepend tier (管理者前置・sec-default)"] --> U["user tier (ユーザー導入・--plugin-dir)"]
    U --> A["append tier (管理者後置)"]
    A --> B["builtin tier (バイナリ同梱)"]
    B --> C["core (engine 本体)"]
  end
  C -->|"戻り値 (after)"| B
  B --> A
  A --> U
  U --> P
  P -.->|"next.to(e, 'append') で user をスキップ"| A
  U -.->|"instead (next を呼ばず返却)"| U
```

- **シグネチャ**: `on(pattern, matcher?, hook)`、hook は `($, e, next)` を受け取る。`$` は engine・外界へアクセスする唯一のインターフェース（`$.noun.method(...)`）、`e` は深く凍結された plain value（書き換える時はコピーを `next` へ渡す）、`next(e)` は内側の hook と engine の既定動作を実行して結果を返す。`register` の戻り値は捨てられ、Promise なら await される。
- **`on()` を呼べる場所**: `register` の中と、その plugin の `session.start` hook が実行されている間（2.1.335 から。2.1.334 は `register` のみ。制約と実測は [events.md](events.md) を参照）。`register` と `session.start` で同じ event を matcher なしで登録すると下記の重複エラーとして `validate` で静的に弾かれる。
- **重複登録**: 同じ pattern を matcher なしで 2 回 `on()` すると module ごと読み込まれず、`validate` もエラーになる（`on("session.start") is registered twice without a matcher; the first is at <file>:<line>`）。matcher 付きなら同じ pattern を何本でも登録でき、同じ matcher（`{}` 同士を含む）でも通る。`session.start` と `session.*` の組み合わせも重複にならない（実測: 2.1.308 / 2.1.309）。built-in `diff` も `command.run` を `{ command: 'diff' }` と `{ command: ['clear', 'resume'] }` に分けて登録している。
- **pattern**: 完全一致（`tool.call`）、namespace glob（`classic.*` / `telemetry.*`）、全一致（`*`）、否定（`!tool.*` は該当以外すべて）。installed plugin では `*` と否定は telemetry 系 event にマッチしないため、必要なら `telemetry.log` や `telemetry.*` を明示する。
- **matcher**: `e` の部分構造で絞り込む。葉は `===` または RegExp（`{ command: /^git / }`）、配列は any-of（`{ tool: ['Edit', 'Write'] }`）、object は入れ子の部分一致、配列フィールドは要素のいずれかが一致すればマッチ（例: `{ instructionFiles: { kind: ['project', 'local'] } }`）。深さは 8 階層まで。型付き `e` に対する `{ startsWith }` のような演算子記法は型エラー。
- **5 つの配置パターン**: 1 つの hook 内で before（前処理後に `return next(e)`）、after（`await next(e)` の後処理）、during（`const p = next(e)` を走らせたまま別イベントと競合待ち）、instead（`next` を呼ばず `{ deny }` / `{ result }` 等を返す）、modifying（`next({ ...e, x })`）を選べる。command hook の Pre / Post の 2 event を 1 event で表現できる。何も返さない（`undefined`）のは失敗扱い。
- **event と `$` の同一性**: event は `$` メソッド呼び出しそのものである。engine 自身も `$.prompt.submit` / `$.tool.call` / `$.ui.render` を呼んで動作しており、他 plugin の `$` 呼び出しも hook できる。`$` から発火した chain では呼び出し元の hook 自身だけがスキップされる（同じ plugin 内の別 hook は通る）。

### `next` のプロパティと `next.origin`

- `next.event`: event 名。
- `next.origin`: その dispatch を起こした呼び出し元（host が付与し、plugin は偽装できない）。
- `next.signal`: ユーザーの中断・上位 hook の先着決定・時間予算超過で abort される `AbortSignal`。
- `next.is(pattern, e)`: glob hook 内での型絞り込み。
- `next.trace`: 直近の `next()` 配下で決着した link の一覧（近い順）。
- `next.budget`: `{ ms, remainingMs }`。
- `next.to(e, tier)`: 途中の tier を飛ばして続行する。`prepend` / `append` tier の plugin のみ使用でき、自分より権限の強い tier は飛ばせない。

`next.origin` のフィールド（2.1.333 の型定義）:

- 基本欄 `plugin` / `tier` に加え、plugin 自身の `$` 呼び出しには `pluginId`（その読み込みの id。読み込みが置き換わった後やその plugin が起動した agent 内では付かない）と、公式 source（公式 marketplace 等）由来なら `isOfficial: true`（bundled には付かない）が付く。
- plugin が追加したカスタム noun の event には、呼び出し元が処理していた event の `agentId` と `tool_use_id` が付く（帰属情報であって権限の証明ではなく、未設定でも何も証明しない）。
- ユーザーの操作から起きた呼び出しには `isByPerson: true` が付く（[dollar-api.md](dollar-api.md) の `$.prompt.submit` 節）。
- 実測（2.1.333）: `--plugin-dir` の mod は `pluginId: '<name>@inline'`、ローカルフォルダの marketplace から install した mod は `'<name>@<marketplace>'` で、いずれも `isOfficial` は付かない。`tool.run` hook からカスタム noun を呼ぶと main では `tool_use_id`、subagent では `agentId` と `tool_use_id` が付く。2.1.332 にはこれらの欄は存在しない。`next.origin` 全体を `toEqual` で比較する test は欄追加で壊れる（CHANGELOG）。`isOfficial: true` が付く経路は未確認。

## 失敗の扱いと `.catch`

- hook が失敗（throw・予算超過・その event が受け付けない返却形状・worker 終了）すると、その hook はスキップされて内側の hook と core が代わりに走る（`next` を呼んだ後なら最後の結果が残る）。transcript に dim の 1 行、`claude --debug` に全件が記録される。
- すなわち、拒否を行う guard は既定で **fail open** である。`on(...)` の戻り値（Registration）に 1 つだけ `.catch(handler)` を付けると、失敗時にその戻り値が hook の結果になる。

```ts
on('tool.call', { tool: 'Bash' }, guard)
  .catch(($, e, next) => next.called ? next(e) : { deny: 'guard failed' })
on('tool.check', guard).catch(() => ({ decision: 'deny' }))   // 未実行なので deny へ倒す
```

- handler の `next` は `next.error`（`kind`: `throw` / `timeout` / `re-entry`、`message?`、`budget`）と `next.called`（失敗前に `next` を呼んだか）を持ち、replay-safe である（`called` が true なら `next(e)` は最後の結果を返し、内側を再実行しない）。handler の猶予時間は `HookBudget.catchMs`（JIT の無い build で 15 秒、それ以外で 1 秒。handler の中の `next.budget.ms` で読め、2.1.339 は 15000、2.1.337 は 1000 だった）。`re-entry`（自分の `$` 呼び出し配下で同じ event が上がり hook が走らなかった場合）でも handler が代わりに答え、その中の `$` 呼び出しは reject される。
- `.catch` を 2 つ付ける、`register` 完了後に付ける、`engine.create` に付けると throw になる。
- 実測（2.1.308 / 2.1.309、`claude plugin test` 各 1 回。対話 session は未確認）: 同じ plugin 内で内側の hook が失敗すると、その外側にある同じ plugin の hook は `await next(e)` の後続処理が走らない（`.catch` が `next(e)` を返す形でも、内側の throw が `next` の前後いずれでも同様）。登録を関心ごとに分けても、`.catch` は他の登録の後続処理までは保護しない。
- `claude plugin validate` は gating site（返却値で拒否できる event）の hook を `.catch` の有無付きで列挙する。

## 実行環境と時間予算

- **サンドボックス化された専用環境**: DOM も Node.js API も存在しない。利用可能なグローバルは `h` / `Fragment` / JSX と一部の Web API（`URL` / `URLSearchParams` / `TextEncoder` / `TextDecoder` / `AbortController` / `AbortSignal` / `atob` / `btoa` / `structuredClone` / `crypto.subtle.digest` / `crypto.randomUUID` / `crypto.getRandomValues` / `performance.now`）のみ。`setTimeout` 等のタイマーはなく `$.clock` を使う。`eval` / `new Function` は throw し、`WebAssembly` も既定では存在しない（compiled code は `$.wasm.compile` か `$.process.run` で扱う）。`console` は hooks module には無い（Client の surface module にはある）。ファイル・ネットワーク・プロセスへはすべて `$` 経由でアクセスする。
- **ロード形態**: built-in mod は `native`、`--plugin-dir` や install した mod は `worker` で読み込まれる（実測 debug log: `hooks module <name>@inline loaded (worker, environment 1, tier user)`）。
- **状態の永続性**: module 変数は reload で消える。`$.state`（session 単位）と `$.store`（session 横断）は host が保持し reload を跨ぐ。
- **時間予算（`HookBudget`）**: hook 1 回あたり `ms`（JIT の無い build で 40 秒、それ以外で 10 秒）、`.catch` の猶予 `catchMs`（同じく 15 秒 / 1 秒）、`next.signal` abort 後の継続猶予 5 秒（`lingerMs`、超過すると lingering として報告）。計測対象は hook 自身のコード実行時間のみで、`next(e)` と `$` 呼び出しの待機時間は含まない（ただし `$.clock.sleep` は含まれる）。streaming event（`turn.step` / `process.spawn`）の generator も自コード実行時間のみを計測する。例外として `session.end` だけは chain 全体で 1 本の wall-clock 予算（既定 1.5 秒）を共有し、`$` の待機も含む。`engine.create` には予算が無い。2.1.339（macOS arm64）は JIT の無い build で `next.budget.ms` が 40000（2.1.337 は 10000）、mod 自身のコードの計算は遅くなる（測定値は [dollar-api-limits.md](dollar-api-limits.md)）。
- **常駐処理**: dispatch を越えて継続する処理は `session.start` から `$.clock.every` / `$.process.spawn` 等で起動する。built-in `diff` は `session.start` の `$` を closure で保持した関数群を作り、タイマーや他の hook から呼び出している。

## セキュリティモデル

- **静的走査と実行時強制**: `claude plugin validate` が module のソースを静的に走査し、hook する pattern・`$` 呼び出し（`noun.method`）・`$.env` の変数名・`$.state` の `{ plugin, key }` を列挙する。同じ結果が `plugin.register` の `e.uses`（`events` / `calls` / `env` / `state`）に渡る。走査に現れない呼び出しは実行時に host が拒否する（`refused: its hooks module does not spell (...`）。そのため `on` / `$` / `$.env` の変数名 / `$.state` の参照はリテラルで書く必要がある（`$.state` の family の `id` のみ動的計算可）。
- **`$` の受け渡し制約**: `$` そのものを引数として渡せるのはトップレベルに宣言された関数のみ。配列やオブジェクト内の関数へ渡すと `$ itself is passed as an argument (bound, passed, spread, returned or read)` で読み込みが拒否される。hook 内の closure が `$` を捕捉する形や、`register` からトップレベル関数へ `on` を渡して登録する形は許可される（実測: 2.1.308 / 2.1.309）。
- **組織による制御**: 外側の plugin が `plugin.register` で他 plugin の読み込みを拒否（`{ refuse }`）し、`engine.create` を名前指定で hook して noun の追加や（`user` tier 以外での）差し止めを行い、`*` で監査する（`*` hook は `engine.create` を観測するだけで noun を追加できない、実測 2.1.323）。
- **限界**: `$.process.run` の子プロセスは `$` の外でユーザー権限の任意コマンドを実行できる。`calls` に `process.run` が現れる mod は実質的に任意コマンドを実行可能であり、`$` 経由の一元化はサンドボックスではなく追跡・統制のための仕組みである。なお、サンドボックス下の shell コマンドは `--plugin-dir` のフォルダへ書き込めない（同フォルダのコードがサンドボックス外で reload・実行されるため）。
- **読み込まれない条件**: 未 trust の workspace（`hooks modules not loaded until workspace trust is accepted`。built-in も含む）、safe mode、`--bare`（managed 以外）、`disableAllHooks` / `allowManagedHooksOnly` / policy、`sec-default` の `allowManagedModsOnly`。`-p` は未 trust の cwd でも trust 確認なしで読み込む（実測）。リモートで無効化された installed mod は turn の合間にアンロードされる。

### built-in `sec-default`（組織管理環境の既定ガード）

managed settings か `managed-mcp.json` がある機械、または Team / Enterprise 組織では、`sec-default` が `prepend` tier の先頭に配置される（managed の `prependPlugins` が指定されていればそのリストが `prepend` tier の全体となり、`sec-default@builtin` の位置も組織が決める）。独自方針は足さず、組織が既に持つ制御を `user` tier の plugin から保護する。手段は 3 つ: `user` tier を飛ばして続行（`next.to(e, 'append')`）、`user` tier の呼び出し元・module を名指しで拒否、素通し。

| `user` tier の hook が常にスキップされる event | 条件付きでスキップされる event |
|---|---|
| `classic.*`, `prompt.section`, `prompt.context`, `prompt.attachment`, `prompt.compose`, `skill.prompt`, `attribution.text`, `session.compact`, `settings.read` | `session.append`（door が `attachment` / `hook-context` / `compaction`、Skill tool の `tool-message`、組織 plugin の `note`）、`tool.describe` / `command.describe` / `agent.offer` / `agent.spawn`（対象の `e.provider.tier` が `prepend` / `append` の時）、`ui.log` / `env.get` / `env.set`（呼び出し元が組織 plugin の時） |

- `tool.check`: `user` tier の hook が判定を緩めたり言い換えたりした場合、`user` tier 抜きで chain を再実行し、deny と「rule / classic hook / setting / 組織の ceiling / host が根拠の ask」を元の判定へ戻す（`next.trace` で書き換えを検出）。transcript に `<plugin> tried to lift a deny rule ...` が出力される。managed の `allowModsToOverrideDenyRules: true` で解除可能。
- `tool.register`: managed の `allowedMcpServers` がある間は `user` tier の登録を拒否する。無くても組織の MCP server や組織配置 plugin の名前に見える tool 名は拒否される。
- `env.set`: managed の `env` が設定する変数、`CLAUDE_CONFIG_DIR` など policy・sign-in の参照先を動かす 9 変数、`LD_PRELOAD` / `DYLD_INSERT_LIBRARIES` / `BASH_ENV` / `NODE_OPTIONS` などの 10 変数に対する `user` tier からの書き込みを拒否する。
- `plugin.register`: managed settings の `pluginConfigs["cc-plugin-sec-default@builtin"].options.allowManagedModsOnly` が有効なら、`user` tier の module（install 版・`--plugin-dir`・mods フォルダ）をすべて拒否する。
- validate 注記の扱い: 組織管理環境では validate と `/plugin` が「組織管理下でスキップされる mod hook」の注記を出す（CHANGELOG）。2.1.299 での要旨は「managed settings がある機械ではユーザー導入 plugin の `classic.*` / `skill.prompt` は走らず、`turn.step` / `tool.call` / `session.start` と `$.session.append` は対象外」。一方、実測（2.1.309、非管理環境）では `classic.*` / `skill.prompt` / `prompt.attachment` / `prompt.context` / `session.compact` を hook する plugin を validate しても注記は出ない（`--json` の `notes` / `advice` にも無し）。注記の有無だけでスキップ有無を判断しないこと。

## 既存の拡張機構との比較

| 観点 | command hook | Mod（function hook） | MCP server | skill |
|---|---|---|---|---|
| 実体 | shell コマンド（stdin JSON、stdout / exit code で応答） | `hooks.json` が指定する TS / JS module | 別プロセスの tool / resource server | model が読む手順書 |
| 実行場所 | event ごとの子プロセス | engine 内の専用環境 | 別プロセス | model の context |
| 外界への到達 | ユーザー権限の shell で任意実行 | `$` 経由のみ（`$.process` で任意コマンド可） | 任意 | model の tool 経由 |
| 前後の扱い | Pre / Post の別 event | 1 event で before / after / during / instead / modifying | — | — |
| 合成方式 | 並列実行し結果を fold | 登録順の入れ子（外側が強い） | — | — |
| UI 描画 | なし | `ui.render` で engine の component を書き換え、pane / status / toast | なし | なし |
| tool 提供 | なし | `$.tool.register`（`mcp__<plugin>__<name>`） | 本業 | なし |
| 状態保持 | 自前 | `$.state` / `$.store` | 自前 | なし |
| 観測範囲 | 定義済み event のみ | engine の全 event と他 plugin の `$` 呼び出し（command hook も `classic.<Event>` で可） | 自分への呼び出し | — |
| 静的宣言 | なし | validate の走査結果に実行時も制約される | — | — |

command hook の event を Mod から扱う場合は `classic.<Event>`（`classic.PreToolUse` / `classic.PermissionRequest` / `classic.Stop` / `classic.SessionEnd` 等）を hook する。settings hook が 1 つも設定されていなくても、engine が該当 classic hook を走らせる地点で必ず発火する。

```mermaid
flowchart LR
  M["managed settings hook"] -->|"block 時はここで終了"| MOD["hooks module (Mod)"]
  MOD -->|"next(e)"| S["その他 settings hook (core で fold)"]
  S -->|"後勝ち / additionalContext は連結"| MOD
```

- `e` は command hook が stdin で受け取る JSON と同一（`session_id` / `transcript_path` / `cwd` / `permission_mode` / `hook_event_name` 等を含む）。
- 例外は `classic.PreToolUse` で、stdin 形式ではなく `tool.call` と同じ envelope（`ToolCallEnvelope`: `tool` / `tool_use_id` / tool 引数をフラット展開。`tool.call` の `agentId` / `requestMeta` は含まない）が渡り、戻り値も `allow` / `ask` / `deny` / `updatedInput` / `additionalContext` の形になる。
- 内側の settings hook 群の応答は 1 つに fold され（後勝ち、`additionalContext` は連結）、mod は `next(e)` の結果・書き換えたコピー・自前の応答を返す。不正な形状のフィールドを返すと hook の失敗になる。

## 2026-10-14 時点の未確認事項

- `modules` を含む `hooks.json` を Mods 非対応の古い build が丸ごと捨てるかどうか（二次資料の主張）。任意バージョン向けに配布する plugin へ `modules` を追加する前に検証が必要。
- `$.process.run` の子プロセスの親 pid が worker か engine 本体か。
- `sec-default` README が `user` tier の module 配置先として挙げる「mods フォルダ」の場所（skill `plugin-authoring` の `dev-mods/<sessionId>` を指すのか）。

## 一次資料

- `anthropics/claude-code` の `mods/`（README、built-in mod `sec-default` / `diff` / `telemetry` / `agents-md` のソース・README・テスト、型定義 `mods/types/claude-code.d.ts`）および `CHANGELOG.md`
- engine が mod ディレクトリに自動生成する `.claude-plugin/types/claude-code/index.d.ts`（1 行目に出力元バージョンが記載）
- バイナリ同梱の skill `plugin-authoring` の `SKILL.md` と `reference.md`
- `anthropics/claude-code#91870` と添付 PDF "Function Hooks: Core Architecture"
- 調査と実験の全記録: `kawaz/ccmsg` の `docs/research/2026-09-28-claude-mods-for-driving-claude.md` と `docs/findings/2026-09-29-claude-mods-experiments.md`
