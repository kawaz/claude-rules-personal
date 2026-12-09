# Claude Mods の開発ループ

Mod の一時読み込み、開いている session への install 反映、`validate` / `test` / hot-reload / 型定義・noun 契約までをまとめる。本稿は Claude Code 2.1.299〜2.1.340 の型定義、公式リポジトリ `mods/`（README と built-in mod のテスト）、skill `plugin-authoring`、および実機検証に基づく（個別機能の対応版は各項目に明記）。隔離環境での実験手順は [lab-setup.md](lab-setup.md) を参照。

```mermaid
flowchart LR
  Code["hooks/register.ts を編集"] --> Val["claude plugin validate (静的走査・型検査)"]
  Val --> Test["claude plugin test (単体テスト)"]
  Test --> Dev["claude --plugin-dir (対話 hot-reload)"]
  Test --> Inst["install (engines 範囲検証・稼働中 session へ反映)"]
```

## 読み込み経路

### built-in mod 一覧（2.1.336 で確認）

id は `cc-plugin-<名前>@builtin` で、`/plugin` の `Built-in` タブから Space キーでオン・オフを切り替えられる。対話 session では次の 11 個が既定で有効化される（debug log: `hooks module cc-plugin-<名前>@builtin loaded`）。

| カテゴリ | built-in mod | 役割・主な hook |
|---|---|---|
| 描画 | `example-prompts`, `tips`, `verbs`, `title-mark`, `terminal-progress` | 空 prompt 例文（`ui.render`）、spinner 下 tip（`ui.tip`）、spinner 横の語（`ui.verbs`）、タブ title の busy 印（`ui.title`）、進捗バー（`ui.title`） |
| command | `diff`, `promos` | `/diff`（変更ファイルと hunk）、表示名 Extras（`/stickers` 等） |
| model 入力 | `agents-md` | `AGENTS.md` を project 指示として読み込む（option `instructionFiles`） |
| skill | `plugin-authoring` | plugin の書き方とデバッグ支援 |
| バックグラウンド | `keep-awake` | 作業中のスリープ抑止（`session.state`） |
| セキュリティ | `privacy` | email を client ID に使わせない（`tool.check` / `session.identity`） |

- `-p` と `claude plugin list --json` に現れるのは `agents-md` / `plugin-authoring` / `privacy` / `verbs` の 4 個のみ（`displayName` / `summary` / `category` / `defaultEnabled` が付く）。
- バイナリには他に `Responsive mode` / `Claude Platform` / `You should know` / `Easel` / `Mermaid diagrams` / `HIPAA default` / `Mods guide` / `Security default`（`sec-default`、組織管理環境でのみ最外層に配置。[overview.md](overview.md) 参照）/ `Plugin telemetry`（`telemetry`）の表示名があるが、代役 API・`DISABLE_TELEMETRY=1`・非管理環境の隔離検証では一覧に出なかった。
- ソースは `anthropics/claude-code` の `mods/` に build と同じ形で公開されており、`claude --plugin-dir mods/diff` でソースから直接読み込める（2.1.299 で確認）。

### ローカル配置・一時読み込みと `engines` のバージョン範囲

- **`skills-dir`**: project の `.claude/skills/<name>/` または user の `$CLAUDE_CONFIG_DIR/skills/<name>/` に `.claude-plugin/plugin.json` と hooks module を置くと `<name>@skills-dir` として読み込まれる（debug log: `Loaded 1 skills-as-plugins`）。project 側の分は未 trust の cwd では `-p` でも読み込まれない（2.1.321 で 1 回実測）。
- **一時読み込み**: `claude --plugin-dir <folder>`（session 限り、複数指定可、複数 plugin をまとめたフォルダも可）、または `CLAUDE_CODE_PLUGIN_DIRS`（プロセス環境か user settings の `env`）。読み込めなかった `--plugin-dir` は stream-json の `system/init` にある `plugin_errors` へ `path` 付きで出力される。
- `claude plugin init` が生成するのは command hook 型の雛形であり、mod の雛形ではない。
- **`plugin.json` の `engines["claude-code"]`（2.1.323 で実測）**: バージョン範囲チェックが効くのは cache に複製して install する経路（git の url source 等）のみ。
  - 範囲外の install は中断される（rc=1、`"<name>" was not installed: it needs Claude Code >=9.0.0, this is 2.1.323.`。下限未達なら `claude update`、上限超過なら `A newer version of the plugin may fit.` を案内）。
  - 範囲外になった install 済み plugin は読み込まれず、`claude plugin list` に `Status: ⚠ not loaded` と `Error: Plugin "<name>" not loaded: needs Claude Code ...`、`-p` の `system/init` の `plugin_errors` に `{"type": "engine-range-unsatisfied", ...}` が出る。
  - ローカルフォルダの marketplace からの install は範囲外でも成功して読み込まれる（install 時と `claude plugin list` に `Note: "<name>" needs Claude Code >=9.0.0, this is 2.1.323, but loads anyway because it's read from a local folder`）。
  - `--plugin-dir` は範囲外・不正な範囲でも警告なしで読み込む（debug log・`plugin_errors`・stderr すべて無出力）。
- **local marketplace folder の plugin の Edit（2.1.339 で実測）**: `claude plugin marketplace add <dir>` で add した folder から install して読み込まれている plugin は、その folder の中のファイル（plugin のファイルと marketplace の `marketplace.json`）への Edit が default・acceptEdits mode で毎回確認になる。`permissions.allow` の `Edit` があっても確認が出る。確認は通常の Edit の確認と同じ表示で、理由の説明は出ない。bypassPermissions では確認なしで書き換わる。plugin を install していない marketplace folder は通常の workspace のファイルと同じ扱い。開発中に確認を挟まず編集させたい場合は、install せずに `--plugin-dir` で読む形が候補になる（`--plugin-dir` の folder の Edit は未確認）。

## 開いている session への install の反映

2.1.339 で実測（2.1.337 と比較）。開いている session は、同じ `CLAUDE_CONFIG_DIR` に新しく install された plugin を確認なしで自分で読み込む。経路は問わない。

```mermaid
flowchart TD
  A["別シェル / session 自身の Bash で claude plugin install"] -->|"約1秒で user settings の変化を検知"| B{"turn 中か"}
  B -->|"idle"| C["その場で読込 (数秒以内、他 module は維持)"]
  B -->|"turn 中"| D["turn 終了後に読込"]
  E["SessionStart command hook 内で install"] --> F["同一 session で初回 turn から有効"]
  G["composer で /plugin install name@marketplace を打つ"] --> H["user scope に即 install + reload"]
  I["composer で /plugin install git-address"] -->|"1 plugin のリポなら"| H
```

- **外からの `claude plugin install`**（別シェル、または session 自身の Bash tool が実行。`marketplace add` を同時に実行してもよい）: session が user settings の変化を約 1 秒で検知し、idle なら install 開始から約 1.6〜3.2 秒で読み込む。turn 実行中に install した場合、その turn の中では読まず、turn 終了の約 1.4 秒後に読み込む。画面には `∷ Plugins: <id> installed and active.` だけが出る。
  - 読み込み後は skill・command（`commands/`）が次の request の listing に載り、`/` 補完と `/<plugin>:<name>` で本文が入る。mod は `session.start` が後から発火し（debug log: `session.start: raised for <plugin> (loaded later)`）、以降の `turn.start` も聞く。他の module は読み直されない（`hooks modules kept as loaded, unchanged: ...`）。
  - `-p` の長寿命 session（`--input-format stream-json`）でも同じく次の turn から使える。stdout に `system/commands_changed`（新しい command を含む一覧）と `system/ui_log`（`<id> installed and active.`）が出て、次の turn の `system/init` の `plugins` / `skills` / `slash_commands` に載る。
  - 外からの `claude plugin disable` は反映されない（通知もなく、skill・command・mod は効いたまま）。止めるには session を開き直す（disable 後の `/reload-plugins` で外れるかは未確認）。
- **settings の `SessionStart` command hook 内での install**（hook コマンド内で `claude plugin marketplace add` と `claude plugin install` を実行）: 同じ session に読み込まれる。対話では最初の prompt の前に `∷ Plugins: <id> installed and active.` が出る。`-p` でも読み込まれ、`system/init` の `plugins` / `skills` / `slash_commands` に載り、最初の turn の request に skill が入り、mod の `session.start` と `turn.start` が走る。
- **`/plugin install <name>@<marketplace>`**（対話の composer、marketplace は add 済み）: キーボードで打った行なら詳細画面を開かずに user scope へ install して reload する（`Successfully installed plugin: <id> (scope: user)` / `It comes from <source> and can run code on this computer, with access to your files and shell.` / `Reloaded: ...`）。user settings の `enabledPlugins` に入り、project の `.claude/settings*.json` には書かない。行全体を一括貼り付けすると詳細画面（`Install for you (user scope)` / `... (project scope)` / `... (local scope)` / `Not now`）が開き、scope を選べる。
- **`/plugin install <git address>`**（対話の composer）: `/plugin install ` に続けて `owner/repo`、`https://<host>/<path>`、`<user>@<host>:<path>` を渡すと、そのリポジトリを marketplace として user settings の `extraKnownMarketplaces` に追加し（`owner/repo` は `{source: "github", repo}`、`https://` は `{source: "git", url}`）、plugin が 1 つだけならそのまま install して reload する（`Added marketplace <name> to your user settings.` / `Successfully installed plugin: <plugin>@<name> (scope: user)` / `It comes from github:<owner>/<repo> and can run code on this computer, ...` / `Reloaded: ...`）。確認ダイアログは挟まず、skill・mod は即座に使える（2.1.339 で確認）。
  - marketplace 名はリポジトリの `marketplace.json` の `name`。`marketplace.json` が無い単一 plugin リポジトリも受け付け、名前は `git-<12 桁の 16 進>` になる。
  - plugin が 2 つ以上ある場合は marketplace の追加のみ行い、`It has N plugins: ... To install one, type: /plugin install <name>@<marketplace>` を表示する。
  - 人が composer で入力した行のみ対象: `/plugin install ` をキーボードで打ってから address を貼り付ける（bracketed paste）と通るが、行全体を一括貼り付けすると `Marketplace "<address>" not found` となる。tmux でキーを間隔なく連続送出した場合も通らなかった（2.1.337）。link からは埋められない（`A link can't fill in /plugin install with a git address. Type it yourself.`）。ローカルパスや `file://` は address と見なされない（`Marketplace "<path>" not found`、2.1.337）。
  - CLI の `claude plugin install` に git address 直接指定は無く、`--marketplace <source>` で marketplace を指定して名前で install する。
- **Usage / Stats 表示**: `/plugin manage <id>` の `Usage` 行と `Stats` タブは feature flag（`tengu_lantern_prism`、環境変数 `CLAUDE_CODE_LANTERN_PRISM=1`）が有効な時のみ表示される。2.1.337 の Usage は skill ごとの `/<plugin>:<skill>  ~N tokens/turn` と合計を表示する（2.1.336 は skill を持つ plugin でも `No loaded skills that Claude can run`）。flag 無しでも `claude plugin details <id>` で component 一覧と token 見積り（always-on / on-invoke）を確認できる。

## validate（`claude plugin validate <dir>`）

manifest と hooks module のソースを engine と同じ解析器で読み込み、実行前に以下を検査・列挙する。

### 静的走査と基本チェック

- hook する pattern（matcher 付き）、`calls`（`noun.method`、経由関数付き）、`$.env` の読み書き、`$.state` の読み書きを列挙する。
- gating site（返却値で拒否できる event）の hook ごとの `.catch` 有無を表示する（`--json` では `gatingHooks`）。
- 組織管理環境でスキップされる hook の注記を出力する（`/plugin` にも表示）。
- engine が実行時に拒否する違反をすべて行・原因・修正方法付きで報告する（例: トップレベル `var` の再宣言・再代入による `$.state` 参照、`PluginState` 未宣言の key、matcher なし同一 pattern の重複登録、`$` のトップレベル以外への引数渡し。後半 3 つのエラー文言は [overview.md](overview.md) を参照）。
- README に install コマンドの 1 行が無い場合は追記を助言する（`--strict` でも exit code は変わらない）。

### 型検査・`engine.create`・登録名の列挙

- **TypeScript 型検査（2.1.323 実測）**: `.ts` module を `claude-code` の型定義で検査し、型エラーを警告として出す（例: `line 4, column 7: error TS2322: Type 'string' is not assignable to type 'number'.`、`$` メソッド引数違い `TS2345`、`e` の存在しない欄 `TS2339`）。警告のみなら rc=0、`--strict` 指定時は rc=1。`--json` では `contents[]` 内 module の `warnings` に `{ path: "line 8, column 14", message: "error TS2345: ...", code: null }` が入り `success: true`。mod 側に `tsconfig.json` や `.claude-plugin/types/` が無くても解決され、フォルダにファイルは書き出さない。`.js` module は JSDoc で型を付けても検査されない。
- **`engine.create` の列挙と形式検査（2.1.323 実測）**: hook ごとに `adds to $: <noun>` / `withholds from $: <noun>` / `replaces on $: <noun>` を列挙する。`user` tier で core の noun を差し止め・置換する場合は `(the fold refuses this and unloads the module)` が付く。受け入れ形式（[capabilities.md](capabilities.md) の `engine.create` 行）を外れると `this engine.create hook is outside its form: ...`（`clock both withheld and written`、`a return that is not the one last statement of the hook's body`、`bound with let or var (const only)`、`the value of next(e) at engine.create is passed as an argument` 等）で失敗する。なお、validate で落ちても実行時の読み込み自体は止まらない（最後以外の `return` を持つ hook でも `--plugin-dir`・git marketplace install ともに読み込まれて noun が追加された）。`*` / `engine.*` の hook には `adds to $` が出ない。
- **登録名・行名・state 保持の列挙（2.1.333 実測、2.1.332 は未出力）**: `$.session.append` の `name` は `rows named: <名前>, ...`、`lasts: 'transcript'` の `$.state` は `state kept: <plugin>.<key>`、リテラル登録名は `spelled at $.tool.register: LitTool`（command / agent も同様）、動的計算する登録名は `may register what it does not spell at: $.tool.register` と表示される。`--json` では module ごとの `uses.registers` が `{ command: [...], tool: [...], agent: [...], unread: ['tool.register'] }`、`uses.state.kept` に `lasts` の値が入る。自 plugin 名の prefix 外の行名（`other.mark`）はエラー `$.session.append names a row other.mark, which is not under this plugin's name`（rc=1）。
- **`Runs:` セクション（2.1.333 実測）**: plugin（および marketplace）内のファイルが実行する外部処理として `mcpServerEnv`（MCP server の `env` 変数名）、`mcpHeadersHelpers`（`headersHelper` コマンド）、`skillHooks`（skill frontmatter の hooks）、`inlineShell`（skill・command 本文の `` !`cmd` ``）を列挙する。`--json` 最上位の `runs` は `{ mcpServerEnv, mcpHeadersHelpers, mcpBundlesNotListed, lspServerEnv, skillHooks, inlineShell, subagentStatusLine, optionDefaults }`（2.1.332 は `runs: null`）。`hooks.json` の command hook と `.mcp.json` の server 自体は従来通り `Provides:` に出る。

### バージョン互換性・構文チェックの注意点

- `hooks.json` の `modules` に 2 つ目のエントリを書くと ``hooks.json `modules` names one hooks module per plugin; a second entry is refused`` で失敗する（2.1.332 / 2.1.333）。
- **未知の engine event（2.1.332 実測）**: その版が知らない event を `on(...)` すると、validate で `"session.state" is not an event; ...` のエラーになり、読み込み時にも module ごと外れる（debug log `[ERROR] ... hooks module did not load`、対話画面 `⏺ <plugin>: hooks module did not load: ...`）。2.1.333 以降の event（`session.state` / `session.load` / `ui.key`）を使う mod は `engines: { "claude-code": ">=2.1.333" }` で古い版を除外するか、別 plugin に分ける。
- **未知の `classic.*`（2.1.334 / 2.1.335 実測）**: 2.1.334 で `on('classic.Interrupt')` を含む module は validate では警告（`"classic.Interrupt" is not an event of the engine's: the module loads only where a mod adds that method to $`、rc=0）で通るが、読み込み時に `the $ build failed (registered "classic.Interrupt", which is not an event)` で外れる。2.1.335 / 2.1.336 の新機能（`classic.Interrupt`、`session.start` 内の `on()`、`process.open` 系）を使う mod も `engines` で古い版を除外する。
- **新しい描画要素・prop のすり抜け（2.1.336 / 2.1.337 実測）**: 2.1.337 の `Box` の `overflowY` や card の `Button` は、`any` で書いた module なら 2.1.336 の validate を通過してしまい、描画時に拒まれて pane が空になる（`Box prop "overflowY" is not allowed`、`holds strings and Text, not <Box>`）。`engines: { "claude-code": ">=2.1.337" }` を明記する（ただし `--plugin-dir` では `engines` が効かない）。
- **入れ子 hook の `next` shadowing と動的参照**: hook 内の入れ子 hook で `next` を同名再宣言すると、2.1.334 は validate・読み込みともに `"next" (the continuation) is declared again (shadowed); rename the inner binding` で拒否し、2.1.335 / 2.1.336 は許可する（実測）。2.1.336 の validate は `$` メソッドの値参照（`typeof $.process.open`）・非文字列リテラルの event 名 `on(name, ...)`・関数リテラルでも関数名でもない hook `on('x', make())` をエラーで拒否する（実測）。
- **skill frontmatter**: 値の型・妥当性は検査されない（2.1.337 で `model: 5`、`user-invocable: maybe`、未知 key、`background: [1,2]` がすべて `--strict` でも rc=0）。なお `background` は 2.1.336 から frontmatter schema にある key で、説明は「Only for `context: fork`. Forks run as background agents ...; set `false` to keep the caller waiting for the result in-line.」（2.1.336 / 2.1.337 同文）。
- **frontmatter の大きさ（2.1.340 実測）**: frontmatter が 64 KB を超える skill・command・agent は読み込まれない（project・`--plugin-dir` の plugin・user の `$CLAUDE_CONFIG_DIR/skills/` のどれでも。約 60 KB は読み込まれ、約 70 KB は読み込まれない）。`claude plugin validate` は error（rc=1）で「frontmatter: YAML frontmatter failed to parse: it is over 64 KB, or its YAML aliases could expand past that; shorten it or use fewer aliases. At runtime this skill does not load.」を出す。`-p` は stderr に何も出さず debug log の ERROR（skill・command は「`<path>` not loaded: its frontmatter is over 64 KB or has too many YAML aliases」、agent は「YAML frontmatter in `<path>` failed to parse and was ignored: ...」）だけで、対話は `/status` の System diagnostics に作業 dir からの相対パスで出る。
- **`engines` 範囲の検査（2.1.323 実測）**: validate は書式のみを検査し、現バージョンとの範囲外チェックは行わない（`"not a range"` はエラー `Must be a version range such as ">=2.1.0"; ...`、rc=1）。

## test（`claude plugin test [dir]`）

plugin 内の `*.test.ts(x)` を、hooks と同じ種類の専用環境（fs / network / process なし）で engine 自身の host に plugin を読み込ませて実行する。

```ts
import { describe, expect, mock, test, tier } from 'claude-code/testing'

tier('builtin')   // 読み込む tier。省略時は user

describe('register', () => {
  test('outside a git repository /diff says so', async ($, on) => {
    mock.clock(on)
    on('process.run', () => ({ value: { exitCode: 128, stdout: '', stderr: 'fatal: not a git repository' } }))
    await $.session.start({ surface: 'terminal', isInteractive: true, cwd: '/work' })
    const { text } = await $.command.run({ command: 'diff', args: '', origin: { kind: 'composer' } })
    expect(text).toContain("isn't in a git repository")
  })
})
```

- `$` は engine 自身のものであり、呼び出しは出荷時と同じ構成で読み込まれた mod の全 hook を通る。test の `on` で登録した hook は全 plugin の最下層（外界の位置）に配置され、その下に何も無いため、誰も応答しない呼び出しは event 名付きで throw する。test では最初の `$` 呼び出しより前に stub 用 hook を登録しておく。
- `$.session.start(...)` を呼ぶ test では、test 側で `on('session.start', ($, e) => ({ cwd: e.cwd }))` を登録して core の代わりに応答させる必要がある。未登録だと `HooksError: no implementation for session.start` で失敗する（実測: 2.1.308 / 2.1.309）。
- `mock` は外界 noun をインメモリで提供する: `mock.clock(on)`（`advance(ms)` / `set(ms)` / `settle()` / `sleep(ms)`。待機は時計が越えた時のみ解除）、`mock.store(on, entries)`、`mock.env(on, variables)`、`mock.session(on)`（`$.session.append` された行を `appended()` で取得）。
- `test(name, { plugins, timeoutMs, options }, body)`: `plugins` は他 mod の noun provider などの inline plugin を並置、`timeoutMs` は既定 5000、`options` は対象 plugin の `userConfig` 値（省略時は manifest 既定値）。
- UI・classic 補助: `$.ui.mount({ plugin, surface, ... })` で指定 surface 上に component を描画し要素検索・press・input・key・pointer を key 指定で操作、`$.ui.press({ plugin, key })` で `Button` 押下、`$.classic.<Event>(fields)` で classic event を発火（`classic.PreToolUse` は `$.tool.call` 内で発火）。
- test が失敗する条件: hook 内で失敗した `expect`、engine が拒否する stub 返却値、10 秒以内に応答しない served `$` method（plugin が追加した noun の method）。
- `ui.render` の tree は各 mod の `Box` / `Text` の root に `part: { plugin }` が付与されるため、tree 全体を `toEqual` で比較する際はそれも含める。
- 公式リポジトリの慣習: test ファイルは `hooks/` の対象と同名（`register.test.ts` ↔ `hooks/register.ts`）、1 ファイルに `tier` と 1 つの `describe`、共有フィクスチャは `tests/fixtures/` に 1 export 1 file。型検査は `tsc -p mods/tsconfig.json`。

## hot-reload

- `--plugin-dir` のフォルダは対話 session で自動監視され、内容が変わった保存で reload する（実測 `reloaded in 5.7ms`。変更のない保存では reload しない）。reload 時は `register` と `session.start` が再実行され、`$.state` は維持される（[events.md](events.md) 参照）。
- headless の長寿命 session では `--plugin-dir` は既定で監視されず、`CLAUDE_CODE_PLUGIN_DIR_WATCH=1` で有効になる。一方 `skills-dir` の mod は headless でも既定で監視され、保存の 1〜3 秒後に reload する（`<name>@skills-dir reloaded in ...`、`=0` で停止。2.1.321 実測）。
- 監視は idle 時 30 秒・active 時 400ms のポーリングのため、idle 中の保存は反映まで最大 30 秒程度かかる（実測）。
- **`/plugin disable` で全 module が再読み込みされる条件（2.1.336 で 5 回再現）**: 通常は `/plugin disable` した 1 plugin のみが unload されるが、`session.start` hook 内で拒否される `on()`（例: `on('engine.create')`）を呼ぶ module を hot-reload した後に `/plugin disable` を実行すると、debug log に `hooks modules reloaded in full: the set was refolded in part since it last loaded whole` が出力され、`--plugin-dir` の module も含め全体が再読み込みされる（その load が開いていた `$.process.open` の子プロセスも終了する）。一方、次の 9 通りでは発生しなかった: reload なし（`--plugin-dir` 単体、`*` hook mod と並置、拒否される `on()` の mod と並置）、拒否されない `on()` のみを呼ぶ module の reload（`classic.SessionStart` 追加を含む）、`classic.Stop` を hook する module の reload、`on()` を呼ばない module の reload（`*` の有無および拒否される `on()` mod 並置）。これ以上の条件切り分けは未実施。
- **`plugin-authoring` skill 経由の開発（2.1.321 実測）**: 作業先は `$CLAUDE_CONFIG_DIR/dev-mods/<sessionId>`（skill 本文中の `${CLAUDE_DEV_MODS_DIR}` が置換される。環境変数ではない）。有効化は permission mode で決まる:
  - `bypassPermissions` / `auto`: 確認なしで有効化（`Mods: In this permission mode the mods Claude writes turn on without asking.`。turn 終了時に読み込まれ、読み込み通知を受けて model がもう 1 turn 応答する）。
  - `dontAsk`: 有効化されない（debug log: `dev mods: mod hot-reloading is off here (dont_ask)`）。
  - その他の mode: 最初の書き込み時に `Mods` の確認「`Turn on the mods Claude writes in this session?`」（`How does this work?` / `Turn them on` / `Not now`）を 1 度だけ表示し、人のみが回答できる（rule・hook では回答不可。default mode で質問される点はソース確認のみで 2.1.321 実機未確認）。SDK host が回答前に閉じた場合は 3 回まで再質問する。
  - 起動時点で同フォルダに既に存在する mod は、同じ session id で起動すれば質問なしで読み込まれる（`dontAsk` 除く）。`accept-edits` mode でも同フォルダへの Write / Edit は確認を挟む。
  - `plugin-authoring` は作成した mod の install 1 行コマンドを README の install 節へ記載し、共有時は public / private とファイル内容を確認してから GitHub リポジトリを作成する。

## 型定義と `tsconfig.json`

- ユーザー所有フォルダから mod を読み込むたびに engine が `.claude-plugin/types/` と `tsconfig.json` を自動生成する（中身は [overview.md](overview.md) を参照）。`/plugin-types [dir]` でも明示的に書き出せる。
- 自前で `tsconfig.json` を書く場合の推奨設定（型定義冒頭より）: `"target": "es2023", "lib": ["es2023"], "types": [], "module": "esnext", "moduleResolution": "bundler", "strict": true, "noUncheckedIndexedAccess": true, "noEmit": true, "skipLibCheck": true, "jsx": "react", "jsxFactory": "h", "jsxFragmentFactory": "Fragment"`、`"include": [".claude-plugin/types", "hooks", "types", "tests"]`。`lib` に DOM を入れてはならない（DOM の `Text` が UI 要素の `Text` を隠してしまう）。
- `.js` module の型付け: `/** @type {import('claude-code').Register} */ export const register = (on, options) => { ... }`。

## noun の契約（mod 同士の合成）

- **提供側（provider）**: `engine.create` で `$` に noun を追加する mod は、その型を `types/index.d.ts` の 1 か所にまとめる。import を含まない宣言ファイルとし、noun 名（PascalCase）で始まる型を export して `declare module 'claude-code' { interface EngineInterface { <noun>: <Type> } }` を宣言する。自身の hooks はそこから import し、`engine.create` が返す値は `EngineInterface['<noun>']` で検査される。hook は `on('engine.create', ...)` と名前指定で書き、`const { ...beneath } = await next(e)` → return しない文 → 最後の 1 文で `return { ...beneath, <noun>: ... }` の形式にする（validate が許容する唯一の形式。[capabilities.md](capabilities.md) の `engine.create` 行参照）。
- **利用側（consumer）**: 他 mod の noun を呼ぶ mod は型契約をコピーせず、`plugin.json` の `"dependencies"` に記載する。これにより engine が相手 mod の契約を `.claude-plugin/types/` に配置する（公式リポジトリでは `mods/tsconfig.json` の include で参照）。
- **テスト**: noun を呼ぶ mod の test では、`engine.create` で noun を追加する inline plugin を `test(..., { plugins: [...] })` で並置し、`on('<noun>.<method>', ...)` で応答させる。provider が無いと `$` の構築時に未提供 noun として hook が拒否される。
- **実行 cwd**: served `$` method（plugin が追加した noun の method）は、呼び出し元 agent の cwd で実行される。
