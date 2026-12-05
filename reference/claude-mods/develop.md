# Claude Mods の開発ループ

一時読み込み、開いている session への install の反映、validate / test / hot-reload / 型定義の書き出し。Claude Code 2.1.299 の型定義と公式リポの `mods/` (README と built-in mod のテスト)、skill `plugin-authoring`、実機による (読み込み・hot-reload の mode ごとの挙動は 2.1.321、validate の `Runs` と登録名・行の名前の列挙は 2.1.333、知らない `classic.*` と入れ子の hook の扱いは 2.1.334〜2.1.336、install の反映と `/plugin install <git address>` は 2.1.337)。隔離環境での起動手順は reference の `claude-mods/lab-setup`。

## 読み込み

- built-in mod (2.1.336 で確認。id は `cc-plugin-<名前>@builtin`、`/plugin` の Built-in タブで Space で切り替える): 対話では 11 個が既定で on で読まれる (debug log の `hooks module cc-plugin-<名前>@builtin loaded`):
  - 描画: `example-prompts` (空の prompt の例文。`ui.render`)、`tips` (spinner の下の tip。`ui.tip`)、`verbs` (spinner の横の語。`ui.verbs`)、`title-mark` (tab の title の busy 印。`ui.title`)、`terminal-progress` (作業中の進捗の bar。`ui.title`)
  - command: `diff` (`/diff`、変わったファイルと hunk)、`promos` (表示名 Extras。`/stickers` 等)
  - model の入力: `agents-md` (`AGENTS.md` を project の指示として読む。option `instructionFiles`)
  - skill: `plugin-authoring` (plugin の書き方と debug)
  - 背景: `keep-awake` (作業中は sleep させない。`session.state`)
  - security: `privacy` (email を client ID に使わせない。`tool.check` / `session.identity`)
  - `-p` と `claude plugin list --json` では `agents-md` / `plugin-authoring` / `privacy` / `verbs` の 4 つだけ (`displayName` / `summary` / `category` / `defaultEnabled` が付く)
  - 実行ファイルには他に Responsive mode / Claude Platform / You should know / Easel / Mermaid diagrams / HIPAA default / Mods guide / Security default (`sec-default`、組織の機械でだけ最外に座る。reference の `claude-mods/overview`) / Plugin telemetry (`telemetry`) の表示名があり、代役 API・`DISABLE_TELEMETRY=1`・組織なしの隔離環境では一覧に出なかった
  - ソースは anthropics/claude-code の `mods/` に build と同じ形で公開されていて、`claude --plugin-dir mods/diff` でソースから読める (2.1.299 で確認)
- skills-dir: project の `.claude/skills/<name>/` か user の `$CLAUDE_CONFIG_DIR/skills/<name>/` に `.claude-plugin/plugin.json` と hooks module を置くと `<name>@skills-dir` として読まれる (debug log `Loaded 1 skills-as-plugins`)。project の分は未 trust の cwd では `-p` でも読まれない (2.1.321 で 1 回)
- 一時読み込み: `claude --plugin-dir <folder>` (session 限り、複数可、folder of plugins も可)、`CLAUDE_CODE_PLUGIN_DIRS` (プロセス環境か user settings の `env`)。読めなかった `--plugin-dir` は stream-json の `system/init` の `plugin_errors` に `path` 付きで出る
- `claude plugin init` は command hook 型の雛形を作るもので、mod の雛形ではない
- `plugin.json` の `engines["claude-code"]` (版の範囲) が効くのは cache に複製して install する経路 (git の url source 等) だけ (2.1.323 で実測):
  - 範囲外の install は止まる (rc=1、`"<name>" was not installed: it needs Claude Code >=9.0.0, this is 2.1.323.` に続けて、下限で外れた時は `claude update` を、上限で外れた時は `A newer version of the plugin may fit.` を促す)
  - 範囲外になった install 済みの plugin は読まれず、`claude plugin list` に `Status: ⚠ not loaded` と `Error: Plugin "<name>" not loaded: needs Claude Code ...`、`-p` の `system/init` の `plugin_errors` に `{"type": "engine-range-unsatisfied", ...}` が出る
  - local folder の marketplace からの install は範囲外でも成功して読まれる (install 時と `claude plugin list` に `Note: "<name>" needs Claude Code >=9.0.0, this is 2.1.323, but loads anyway because it's read from a local folder`)
  - `--plugin-dir` は範囲外・不正な範囲でも黙って読む (debug log・`plugin_errors`・stderr に何も出ない)

## 開いている session への install

2.1.337 で実測、2.1.336 と比較。2.1.336 は下のどの経路で入れても開いている session には読まれず (通知も出ない)、`/reload-plugins` か再起動で読む。

- **別の shell からの `claude plugin install`** (同じ `CLAUDE_CONFIG_DIR`。`marketplace add` も同時に外でしてよい): session は user settings の変化を約 1 秒で拾い、idle の時にダイアログ「Turn on the plugin `<id>`? It was installed while this session was open. This reloads your plugins, as /reload-plugins does.」(Not now / Turn it on / Chat about this。カーソルの初期位置は Not now) を出す。turn の途中で入れた時は turn が終わってから出る
  - Turn it on: その場で読み込む (`∷ Plugins: <id> installed and active.`)。skill は次の request の listing に載って `/` の補完と `/<plugin>:<skill>` で使え、mod は `session.start` が後から上がる (debug log `session.start: raised for <plugin> (loaded later)`)。他の module は読み直されない (`hooks modules kept as loaded, unchanged: ...`)
  - Not now: 右下に `Plugins changed. Run /reload-plugins to activate.` が出て、`/reload-plugins` まで読まれない
- **settings の SessionStart command hook の中での install** (`claude plugin marketplace add` と `claude plugin install` を hook の command で走らせる): ダイアログなしで同じ session に読まれる。対話では最初の prompt の前に `∷ Plugins: <id> installed and active.` が出る。`-p` でも読まれ、`system/init` の `plugins` / `skills` / `slash_commands` に載り、最初の turn の request に skill が入り、mod の `session.start` と `turn.start` が走る
- **`/plugin install <git address>`** (対話の composer): `/plugin install ` に続けて `owner/repo`、`https://<host>/<path>`、`<user>@<host>:<path>` の形を渡すと、その repo を marketplace として user settings の `extraKnownMarketplaces` に足し (`owner/repo` は `{source: "github", repo}`、`https://` は `{source: "git", url}`)、plugin が 1 つならそのまま install して reload する (`Added marketplace <name> to your user settings.` / `Successfully installed plugin: <plugin>@<name> (scope: user)` / `Reloaded: ...`)。確認は挟まず、skill・mod はその場で使える
  - marketplace 名は repo の `marketplace.json` の `name`。`marketplace.json` の無い plugin だけの repo も受け付け、名前は `git-<12 桁の 16 進>` になる
  - plugin が 2 つ以上なら marketplace を足すだけで、`It has N plugins: ... To install one, type: /plugin install <name>@<marketplace>` を出す
  - 人が composer で打った行だけが対象: `/plugin install ` を key で打ってから address を貼る (bracketed paste) と通るが、行全体を 1 回で貼ると従来の解釈に落ちて `Marketplace "<address>" not found` になる。tmux で key を間隔なしに続けて送った時も通らなかった。link からは埋められない (`A link can't fill in /plugin install with a git address. Type it yourself.`)。local path と `file://` は address と見なされない (`Marketplace "<path>" not found`)
  - CLI の `claude plugin install` に address の形は無い (`--marketplace <source>` で marketplace を指して名前で入れる)
- `/plugin manage <id>` の `Usage` 行と `Stats` タブは feature flag (`tengu_lantern_prism`、env `CLAUDE_CODE_LANTERN_PRISM=1`) が立った時だけ出る。2.1.337 の Usage は skill ごとの `/<plugin>:<skill>  ~N tokens/turn` と合計を出す (2.1.336 は skill を持つ plugin でも `No loaded skills that Claude can run`)。flag なしでも `claude plugin details <id>` が component の一覧と token の見積り (always-on / on-invoke) を出す

## validate

`claude plugin validate <dir>` は manifest と hooks module のソースを engine と同じ読み方で読み、session に読み込む前に次を出す。

- hook する pattern (matcher 付き)、`calls` (`noun.method`、どの関数経由か付き)、`$.env` の読み書き、`$.state` の読み書き
- gating site (答えで拒否できる event) の hook ごとの `.catch` の有無 (`--json` では `gatingHooks`)
- 組織が管理する環境で飛ばされる hook の注記 (`/plugin` にも出る)
- engine が拒むもの全部。拒否理由は行と原因と直し方を名指す (例: top-level の `var` を再宣言・再代入して `$.state` の参照を読んでいる module、`PluginState` に宣言していない `$.state` の key、matcher なしの同じ pattern の重複登録、`$` を top-level 以外の関数へ引数で渡す module。後の 3 つの文言は reference の `claude-mods/overview`)
- README に install の 1 行が無い時は貼る行を助言する。exit code は変えない (`--strict` でも)
- `.ts` の module を `claude-code` の型で検査し、型エラーを警告で出す (`line 4, column 7: error TS2322: Type 'string' is not assignable to type 'number'.`。`$` の method の引数の型違い (`TS2345`) や `e` に無い欄 (`TS2339`) も型名付きで出る)。警告だけなら rc=0 で、`--strict` で rc=1。`--json` では `contents[]` の module の `warnings` に `{ path: "line 8, column 14", message: "error TS2345: ...", code: null }` で入り `success: true`。mod 側に tsconfig も `.claude-plugin/types/` も無くても型は解決され、validate は mod のフォルダにファイルを書かない。`.js` の module は JSDoc で型を付けても検査されない (2.1.323 で実測)
- `engine.create` の hook ごとに `$` へ何をするかを列挙する: `adds to $: <noun>` / `withholds from $: <noun>` / `replaces on $: <noun>`。user tier で core の noun を差し止める・置き換えるものには `(the fold refuses this and unloads the module)` が付く。hook が validate の受け付ける形 (reference の `claude-mods/capabilities` の `engine.create` 行) を外れると `this engine.create hook is outside its form: ...` (`clock both withheld and written`、`a return that is not the one last statement of the hook's body`、`bound with let or var (const only)`、`the value of next(e) at engine.create is passed as an argument` 等) で失敗する。validate で落ちても読み込みは止まらない (最後以外の `return` を持つ hook は `--plugin-dir` でも git の marketplace からの install でも読まれ、noun が足された)。`*` / `engine.*` の hook には `adds to $` が出ない (2.1.323 で実測)
- hook しない・呼ばないものも列挙する (2.1.333 で実測): `$.session.append` の `name` は `rows named: <名前>, ...`、`lasts: 'transcript'` で書く `$.state` は `state kept: <plugin>.<key>`、リテラルで書いた登録名は `spelled at $.tool.register: LitTool` (command / agent も同じ)、名前を計算する登録は `may register what it does not spell at: $.tool.register`。`--json` では module ごとの `uses.registers` が `{ command: [...], tool: [...], agent: [...], unread: ['tool.register'] }`、`uses.state.kept` に `lasts` の値が入る。plugin 名の外の行の名前 (`other.mark`) は error `$.session.append names a row other.mark, which is not under this plugin's name` (rc=1)。2.1.332 の validate はどれも出さない
- `Runs:` の節は plugin (や marketplace) のファイルが名指して走らせるものを列挙する (2.1.333 で実測): `mcpServerEnv` (MCP server の `env` の変数名)、`mcpHeadersHelpers` (`headersHelper` の command)、`skillHooks` (skill の frontmatter の hooks)、`inlineShell` (skill・command の本文の `` !`cmd` ``)。`--json` の最上位の `runs` は `{ mcpServerEnv, mcpHeadersHelpers, mcpBundlesNotListed, lspServerEnv, skillHooks, inlineShell, subagentStatusLine, optionDefaults }` (2.1.332 は `runs: null`)。hooks.json の command hook と `.mcp.json` の server 自体は従来どおり `Provides:` に出る
- `hooks.json` の `modules` に 2 つ目を書くと ``hooks.json `modules` names one hooks module per plugin; a second entry is refused`` で失敗する (2.1.332 / 2.1.333)
- その版が知らない event を `on(...)` した module は、validate で `"session.state" is not an event; ...` の error になり、読み込みでも module ごと外れる (debug log の `[ERROR] ... hooks module did not load` と、対話の画面の `⏺ <plugin>: hooks module did not load: ...`)。2.1.333 の event (`session.state` / `session.load` / `ui.key`) を使う mod は `engines: { "claude-code": ">=2.1.333" }` で古い版を外すか、新しい event を別の plugin に分ける (2.1.332 で実測)
- 知らない `classic.*` は扱いが違う: 2.1.334 で `on('classic.Interrupt')` を持つ module は、validate では警告 (`"classic.Interrupt" is not an event of the engine's: the module loads only where a mod adds that method to $`、rc=0) で通るが、読み込みで `the $ build failed (registered "classic.Interrupt", which is not an event)` で外れる。2.1.335 / 2.1.336 の新しい口 (`classic.Interrupt`、`session.start` の中の `on()`、`process.open` 系) を使う mod は `engines` で古い版を外す (2.1.334 / 2.1.335 で実測)
- 新しい描画の要素・欄は validate では気づけないことがある: 2.1.337 の `Box` の `overflowY` と card の `Button` は、`any` で書いた module なら 2.1.336 の validate を通り、描画の時に拒まれて pane が空になる (`Box prop "overflowY" is not allowed`、`holds strings and Text, not <Box>`)。使う mod は `engines: { "claude-code": ">=2.1.337" }` を書く。`engines` は `--plugin-dir` では効かない (上の「読み込み」。2.1.336 / 2.1.337 で実測)
- hook の中に入れ子の hook を書いて `next` を同名で宣言し直すと、2.1.334 は validate と読み込みの両方で `"next" (the continuation) is declared again (shadowed); rename the inner binding` で拒み、2.1.335 / 2.1.336 は通す (実測)。2.1.336 の validate は、`$` の method を呼ばずに値として読む (`typeof $.process.open`)・event 名が文字列リテラルでない `on(name, ...)`・hook が関数リテラルか関数名でない `on('x', make())` を error で拒む (実測)
- skill の frontmatter の値は検査しない (2.1.337 で `model: 5`、`user-invocable: maybe`、知らない key、`background: [1,2]` がどれも rc=0、`--strict` でも通る)。`background` は 2.1.336 から frontmatter の schema にある key で、説明は「Only for `context: fork`. Forks run as background agents ...; set `false` to keep the caller waiting for the result in-line.」(2.1.336 と 2.1.337 で同文)
- `plugin.json` の `engines: { "claude-code": "<範囲>" }` は、範囲の書式だけを検査する (範囲外でも何も言わない。`"not a range"` は error `Must be a version range such as ">=2.1.0"; ...`、rc=1)。効き方は上の「読み込み」 (2.1.323 で実測)

## test

`claude plugin test [dir]` は plugin の `*.test.ts(x)` を、hooks と同じ種類の環境 (fs・network・process 無し) で engine 自身の host に plugin を読ませて走らせる。

```ts
import { describe, expect, mock, test, tier } from 'claude-code/testing'

tier('builtin')   // 読み込む tier。省略は user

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

- `$` は engine 自身のもので、呼び出しは出荷時の形で読まれた mod の全 hook を通る。test の `on` で登録した hook は全 plugin の下 (外界の位置) に座り、その下には何も無い。誰も答えない呼び出しは event 名付きで throw する。test は最初の `$` 呼び出しの前に hook を登録する
- `$.session.start(...)` を呼ぶ test は、test の側で `on('session.start', ($, e) => ({ cwd: e.cwd }))` を登録して core の代わりに答えさせる。無いと `HooksError: no implementation for session.start` で失敗する (実測: 2.1.308 / 2.1.309)
- `mock` は外界を noun ごとに memory で答える: `mock.clock(on)` (`advance(ms)` / `set(ms)` / `settle()` / `sleep(ms)`。待ちは時計が越えた時だけ解ける)、`mock.store(on, entries)`、`mock.env(on, variables)`、`mock.session(on)` (`$.session.append` された行を `appended()` で読む)
- `test(name, { plugins, timeoutMs, options }, body)`: `plugins` は inline plugin を横に読む (他 mod の noun の provider 等)、`timeoutMs` の既定は 5000、`options` は対象 plugin の `userConfig` の値 (省略は manifest の既定値)
- `$.ui.mount({ plugin, surface, ... })` は component を指定 surface で描き、要素の検索・press・input・key・pointer を key で行う。`$.ui.press({ plugin, key })` は描いた `Button` を押す。`$.classic.<Event>(fields)` は classic event を上げる (`classic.PreToolUse` は `$.tool.call` の中で上がる)
- test が失敗になるもの: hook の中で失敗した `expect`、engine が拒む stub の答え、10 秒以内に答えない served `$` method (plugin が足した noun の method)
- `ui.render` の tree は各 mod の Box / Text の root に `part: { plugin }` を持つ。tree 全体を `toEqual` で比べる時はそれも含める
- 公式リポの慣習: test file は `hooks/` の対象と同名 (`register.test.ts` ↔ `hooks/register.ts`)、1 file に `tier` と 1 つの `describe`、共有物は `tests/fixtures/` に 1 export 1 file。`tsc -p mods/tsconfig.json` で hooks と tests を型検査する

## hot-reload

- `--plugin-dir` の folder は対話 session で watch され、保存で reload する (実測 `reloaded in 5.7ms`)。中身が変わらない保存では reload しない。reload で `register` と `session.start` が再度走り、`$.state` は残る (reference の `claude-mods/events`)。headless の長寿命 session では `--plugin-dir` は watch されず、`CLAUDE_CODE_PLUGIN_DIR_WATCH=1` で watch する。skills-dir の mod (上の「読み込み」) は headless でも既定で watch され、保存の 1〜3 秒後に reload する (`<name>@skills-dir reloaded in ...`)。`=0` で止まる (2.1.321 で実測)
- watch は idle 時 30 秒、active 時 400ms の polling なので、idle 中の保存は反映まで最大 30 秒程度かかる (実測)
- 対話で `/plugin disable` を 1 つの plugin にかけると、その plugin だけが unload されるのが普通だが、`session.start` の hook の中で拒まれる `on()` (例: `on('engine.create')`) を呼ぶ module を hot reload した後だと、続く disable で debug log に `hooks modules reloaded in full: the set was refolded in part since it last loaded whole` が出て、`--plugin-dir` の module も全部読み直される (その load が開いた `$.process.open` の子も終わる)。2.1.336 で 5 回再現した。次の 9 通りでは起きなかった: reload なし (3 通り: `--plugin-dir` の mod だけ、`*` を hook する mod と並べる、拒まれる `on()` を呼ぶ mod と並べる)、拒まれない `on()` だけを呼ぶ module の reload (`classic.SessionStart` を足すものも)、`classic.Stop` を hook する module の reload、どれも呼ばない module の reload (`*` の有無と、拒まれる `on()` を呼ぶ mod を並べた時)。読み直しの条件はこれ以上切り分けていない
- skill `plugin-authoring` 経由の開発では `$CLAUDE_CONFIG_DIR/dev-mods/<sessionId>` が作業場所になる (skill 本文の placeholder `${CLAUDE_DEV_MODS_DIR}` が置換される。環境変数ではない)。mod を有効にするかは permission mode で決まる (2.1.321 で実測): bypassPermissions と auto では訊かずに有効になり (`Mods: In this permission mode the mods Claude writes turn on without asking.`、turn の終わりに読まれ、読み込みの通知で model がもう 1 turn 応える)、dontAsk では有効にならない (debug log `dev mods: mod hot-reloading is off here (dont_ask)`)。それ以外の mode は最初の書き込みで `Mods` の質問「Turn on the mods Claude writes in this session?」(How does this work? / Turn them on / Not now) を 1 度訊き、人だけが答えられる (rule・hook では答えられない。default で訊くことはコードの読み取りで、2.1.321 の実機では未確認)。SDK host が答える前に閉じた場合は 3 回まで訊き直す。起動時にそのフォルダに既に置いてある mod は、同じ session id で起動すると訊かずに読まれる (dontAsk を除く)。accept-edits mode でも、この mods フォルダに mod を作る Write / Edit は確認を挟む
- skill `plugin-authoring` は作った mod を他人が install する 1 行のコマンドを示して README の install 節に書き、共有時は public / private を訊いてファイルを確かめてから GitHub リポを作る

## 型定義

- engine は人が所有するフォルダから mod を読み込むたびに `.claude-plugin/types/` と tsconfig を書く (中身は reference の `claude-mods/overview`)。`/plugin-types [dir]` でも書き出せる
- 自前で tsconfig を書くなら型定義冒頭の推奨: `"target": "es2023", "lib": ["es2023"], "types": [], "module": "esnext", "moduleResolution": "bundler", "strict": true, "noUncheckedIndexedAccess": true, "noEmit": true, "skipLibCheck": true, "jsx": "react", "jsxFactory": "h", "jsxFragmentFactory": "Fragment"`、`"include": [".claude-plugin/types", "hooks", "types", "tests"]`。`lib` に DOM を入れない (DOM の `Text` が要素の `Text` を隠す)
- `.js` module の型付けは `/** @type {import('claude-code').Register} */ export const register = (on, options) => { ... }`

## noun の契約 (mod 同士の合成)

- `engine.create` で `$` に noun を足す mod は、その型を `types/index.d.ts` 1 か所に持つ: import の無い宣言ファイルで、noun 名 (PascalCase) で始まる型を export し、`declare module 'claude-code' { interface EngineInterface { <noun>: <Type> } }` で宣言する。自分の hooks はそこから import し、`engine.create` が返す noun の値は `EngineInterface['<noun>']` で検査される。hook は `on('engine.create', ...)` と名前で書き、`const { ...beneath } = await next(e)` → return しない文 → 最後の 1 文で `return { ...beneath, <noun>: ... }` の形にする (validate が受け付ける唯一の形。reference の `claude-mods/capabilities` の `engine.create` 行)
- 他 mod の noun を呼ぶ mod は契約を写さず読む: `plugin.json` の `"dependencies"` に挙げると engine がその契約を `.claude-plugin/types/` に置く (公式リポでは `mods/tsconfig.json` の include で読む)
- noun を呼ぶ mod の test は provider (`engine.create` で noun を足す inline plugin) を `plugins` で座らせ、`on('<noun>.<method>', ...)` で答える。provider が無いと `$` の build が「誰も提供しない noun」を名指して hook を拒む
- served `$` method (plugin が足した noun の method) は、呼んだ agent の cwd で走る
