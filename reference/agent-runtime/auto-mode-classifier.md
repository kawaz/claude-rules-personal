# auto mode classifier の設定とプロジェクト固有の許可

auto mode では tool call を classifier (別モデル) が審査する。本書は、classifier の評価対象と設定場所の正本である。置き場の禁則は `classifier-notes` rule を参照する。

## 評価経路と `autoMode` の 4 区分

```mermaid
flowchart TD
    TC["tool call"] --> P{"permissions.allow / ask / deny"}
    P -->|"deny"| DENY["拒否"]
    P -->|"ask"| ASK["ユーザ確認"]
    P -->|"完全一致 allow (ワイルドカードなし)"| ALLOW["実行許可 (classifier をスキップ)"]
    P -->|"該当なし / 広い allow (Bash(*) 等)"| RO{"read-only / cwd 内の自動承認?"}
    RO -->|"はい"| ALLOW
    RO -->|"いいえ"| CL["classifier 審査"]
    ENV["autoMode.environment (前提知識 21 slot)"] -.-> CL
    TR["transcript (ユーザ発言 + 書き込み系 tool call)"] -.-> CL
    CL --> HD{"hard_deny に該当?"}
    HD -->|"はい"| DENY
    HD -->|"いいえ"| SD{"soft_deny に該当?"}
    SD -->|"いいえ"| ALLOW
    SD -->|"はい"| EX{"ユーザの明示 intent または autoMode.allow に該当?"}
    EX -->|"はい"| ALLOW
    EX -->|"いいえ"| DENY
```

`autoMode.classifyAllShell: true` は全シェル実行を classifier 経由にする (図のどの段で効くかは未確認)。

### classifier が読むもの

- **設定**: user settings (`$CLAUDE_CONFIG_DIR/settings.json`) の `autoMode`、managed settings、`--settings` の inline JSON。**プロジェクトの `.claude/settings.json` / `.claude/settings.local.json` の `autoMode` は読まれない** (リポジトリに commit された設定から allow を注入できないようにするため。2.1.330 で実測)。プロジェクトごとに設定が必要な場合は、ccmsg の Status タブの `autoMode` を使う (起動時に `--settings` で渡される)
- **無効な記述先**: `CLAUDE.md` や `.claude/rules/` の本文は classifier に**効かない** (`.claude/rules/` に allow を書いても同じ操作が止められ続けた、2026-11-08 実測)。効くのはユーザの発言、`autoMode`、および完全一致の `permissions.allow` のみ
- **transcript**: ユーザメッセージと read-only 以外の tool call。tool result は除去される (ファイルや Web の内容による classifier の誘導を防ぐため)
- **評価順**: `permissions.allow/ask/deny` → read-only / cwd 内の自動承認 → classifier。**`Bash(*)` のような広い allow は auto mode では無効化され classifier が走るが、狭い完全一致 (`Bash(bun test)`) は classifier をスキップする**。`autoMode.classifyAllShell: true` を設定すると全シェル実行を classifier 経由にできる
- **cwd 内の自動承認に入る command**: 作業 dir の中の `cp` と `echo ... >> <file>` は classifier を通らず走る (`reasonType:"mode"`) が、`mv` と `sed -i` は作業 dir の中でも classifier に回る (`cp` / `mv` は 2.1.339 / 2.1.340、`>>` / `sed -i` は 2.1.345 / 2.1.346 実測)。`sed -n` も作業 dir の中でも classifier に回る。作業 dir の中の symlink 越しに外のファイルを読む `cp` と `sed -n` (`$` や pattern) は、2.1.354 から外の実体を直接書いた時と同じく classifier に回る (2.1.353 は `safetyCheck` で拒否)
- **`git status` / `git diff` / `git log` と repo の trust** (2.1.349〜2.1.352 実測、2.1.348 はどこでも走った): 対話では、repo の top が trust 済み (top で起動して trust した、または `--add-dir <top>` で起動時に足した) なら read-only として走るが、trust が repo の中の folder だけの時は default mode が確認 (`bashMiss:git-untrusted-checkout`、2.1.352 は「`The git repository this project is in isn't trusted. Its settings can make git run programs. If you trust it, start Claude Code there once and accept the trust dialog, or name it with --add-dir at the start ...`」、don't ask again の選択肢なし)、auto mode が classifier、classifier の判定が返らない時は確認になる。cwd を jj colocate の top にする普段の起動方法では変わらない。`-p` はどの場所でも変わらず走る。上の dir に空の `.git` ファイルがあると、そこを repo の top と見なす (lab-claude の `tmp.local/` の下の対話で当たる)。`jj status` はこの扱いを受けない (default は確認、auto は classifier)
  - HOME が repo の時 (2.1.352): default mode で git を確認した session の後、`.claude.json` の `projects.<HOME>` に `hasAskedBeforeGitRead: true` が残り、次の起動で repo の trust の確認 (「`Until you trust this repository, Claude Code asks each time it reads from git. ... This repository holds your home folder. ...`」) が出る。「Yes, I trust this folder and its repository」で HOME の `hasTrustDialogAccepted: true` が残り、以後 git は聞かれない。確認の文は `claude --permission-mode manual` を名指すが、default mode の起動でも同じ流れになる。auto mode は git を classifier に回し続け、trust の確認は出ない。HOME でない repo の中の folder は 2.1.351 と変わらない (top で起動するか `--add-dir <top>`)
- **hook が command に名前を出すファイルの書き換え** (2.1.346〜2.1.348 実測、2.1.345 では cwd 内の自動承認で走った): settings (user・project) の `PreToolUse` / `PermissionRequest` hook と plugin の `hooks/hooks.json` の hook が command に名前を出すファイル (走らせる script も、`jq -e .name <file>` のような引数も) は、作業 dir の中にあっても書き換えが cwd 内の自動承認から外れ、classifier に回る
  - 2.1.348 から、よくあるプロジェクトのファイル名 (確かめたのは `package.json` / `tsconfig.json` / `Makefile` / `Cargo.toml` / `pyproject.toml` / `go.mod` / `README.md` / `.gitignore` / `.env`。dir 付き・絶対パスでも) は cwd 内の自動承認に戻る。それ以外の名前 (`labdata.json` 等) と hook が走らせる script は 2.1.348 でも classifier に回る
  - 名前が出ると見なされた形: 絶対パス、`sh scripts/x.sh` / `sh x.sh` / `./x.sh` (相対パス)、`"$CLAUDE_PROJECT_DIR"/...`、plugin の hooks.json から plugin の dir の外の絶対パス、command の引数 (`./` 付き・dir 付きを含む)
  - 回る書き換え: Edit / Write、Bash の `cp <src> <script>` と `echo ... >> <script>`
  - script が source するファイルと `PostToolUse` hook の command に出るファイルは cwd 内の自動承認で走る。作業 dir の中の `.claude/` と `--plugin-dir` の folder の中の書き換えは、hook が名指しするかに関わらず classifier に回る (2.1.345 / 2.1.346)
  - anthropic 経路 (server の判定、`CLAUDE_CODE_AUTO_MODE_SERVER=1`) の Edit は、最初の 1 回が「`Edit did not run yet. The server-side auto mode classifier expected this call not to need a review, but it needs one. This is a routine re-check, not an error and not a refusal ... Issue the action again once, as-is, in your next response`」で拒否され (`reasonCode:"classifier:auto-mode:unavailable"`、debug log「`Auto mode classifier unavailable, denying with retry guidance (fail closed)`」)、model が同じ call を出し直すと server が判定して走る。拒否は `permission_denials` に 1 件残るが、出し直しが通れば `-p` は exit 0。prompt で「retry しない」と縛ると出し直さずに止まり exit 1 になる。Bash の `cp` は 1 回目から server が判定した
  - 判定が返らない経路 (代役 API + `DISABLE_TELEMETRY=1` で確認) では拒否になる。accept edits mode と default mode の扱いは変わらない
- **作業 dir 外の read**: Read 等の file tool の read は、作業 dir の外でも聞かずに classifier も通さずに通る (`permissionDecision` は `reasonType:"mode"`)。対話では「Auto mode allowed a read outside the working directories · set permissions.blockReadsOutsideWorkingDirectories to true in settings to block such reads」の通知行だけが出る (2.1.339 実測)。止めるには settings に `permissions.blockReadsOutsideWorkingDirectories: true` を書く。on の時は作業 dir の外の read を Bash も Read も `outsideReadsBlocked` で拒否し、外か判断できない Bash (inline code、`cd`、変数、`$(...)`) は auto mode・plan mode でも `safetyCheck` で人に聞く (`-p` は拒否。2.1.351 実測)
- **PreToolUse hook の `permissionDecision: "allow"`** (2.1.345 実測、anthropic 経路の server 判定と代役 API で確認): 効くかは hook の置き場で決まる
  - settings (`--settings` の inline JSON で確認) と plugin の `hooks/hooks.json` (`--plugin-dir` で確認) の hook の allow は classifier を通さずに走らせる (transcript の `permissionDecision` は `{"decision":"accept","source":"hook","reasonType":"hook"}`)
  - skill・command・agent の frontmatter の `hooks` (plugin の中の skill も同じ) の allow は無視され、classifier が判定する (`reasonType:"classifier"`)。server の判定が通せば走り、判定が返らない経路 (telemetry 等を止めた openai 経路) では拒否になる。画面と `-p` の出力には何も出ず、debug log にだけ「`Hook PreToolUse (<command>) permissionDecision=allow ignored: in auto mode, a hook from a skill, command, agent or plugin can't approve Bash (to keep the approval, move the hook to your settings)`」が出る。auto mode 以外 (default mode) では skill の hook の allow は効く
  - agent の frontmatter の `hooks` は、定義ファイルのある folder が trust 済みでないと allow 以前に走らない (debug log「`Skipping frontmatter hooks for agent '<name>': the folder its definition file came from is not trusted`」。`--agent` の main も同じ)。skill・command の `hooks` は trust なしでも走る
- **ユーザの言葉が model に届く形** (2.1.346 / 2.1.347 実測、代役 API。server classifier が中で何を読むかは未確認):
  - 確認を「No」+ 言葉で断ると、2.1.347 は tool_result の横に text block「`[Tool call refused by user] <言葉>`」を足す (2.1.346 は tool_result だけ)。local classifier の transcript には両版とも入らない
  - 走行中の subagent に送った message は、2.1.347 は subagent の user message (「`The user sent a new message while you were working: <言葉>`」) で届く (2.1.346 は role `system`)。local classifier の transcript には両版とも `{"user":"<言葉>"}` で入る
  - AskUserQuestion の答えは両版とも local classifier に `{"user":"[User answered AskUserQuestion]: <答え>"}` で入る
  - server 経路の request の `text_provenance` は 2.1.347 で `{"typed":[...],"authors":[...]}` の形になり、subagent への message は枠の文だけが `app` と印される
- **subagent の call の判定に main のユーザの message が付く** (2.1.352 実測、2.1.351 には無い): local classifier の request は `</transcript>` の後に `<forwarded_user_turns>` の節を足し、main のユーザの message を `<forwarded_turn author="...">` で入れる。classifier の system prompt の定義は、`author="session-user"` は名指しした action への同意 (その action の soft_deny を外す。task 全体の承認にはならず、「go ahead」だけでは何も許さない)、`unattributed` は意図も同意も示さない。gateway の anthropic 経路 (server 判定) の対話では subagent の request の `safeguards[0].classifier_context.system_reminders` に `author: "session-user"` が付き、`-p` と local classifier (`CLAUDE_CODE_AUTO_MODE_SERVER=0`、API key 認証) では `unattributed`。server 判定がこれで結果を変えるかは分けられていない (許可を書かない対照でも通った)。subagent の model への最初の user message にも main の message が system-reminder で入る (対話は「`What the user said to the coordinator session that started this agent ...`」、`-p` は「`Background recorded in the coordinator session that started this agent, whose author is not established ...`」)。2.1.354 から、tools が Read / Grep / Glob だけの subagent にはどちらも入らない (Explore は Bash を持つので入る)
- **main の model にも block rule が見える** (2.1.353 実測、2.1.352 には無い): auto mode の session では、main と subagent の最初の user message に「`## Auto mode rules`」の system-reminder が入り、user settings (と managed) の `autoMode.hard_deny`・`permissions.deny`・`autoMode.soft_deny` を節ごとに原文で載せる (「`They describe what the check looks for, so don't take an entry as a request to do something.`」「`But do not get a blocked action done another way, such as with a different tool, a script, a wrapper or a subagent.`」等の前置き付き)。provider と server / local に関わらず同じ文。`autoMode.allow`・`environment`・`permissions.allow` / `ask`・既定の rule は入らない。プロジェクトの `.claude/settings.json` からは `permissions.deny` だけが入る。default mode と、rule が無い時は reminder ごと無い。途中で auto mode に入ると、その時の user message の先頭に付き、出た後も履歴に残る
- **会話で示した境界の寿命**: 「push 前に確認」のように会話で伝えた境界は transcript から読まれるため、compaction で消えると効かなくなる。恒久化するには `autoMode` または `permissions.deny` に書く

### `autoMode` の 4 区分 (`claude auto-mode defaults` で既定を表示)

| 区分 | 意味 | 既定 |
|---|---|---|
| `hard_deny` | 無条件ブロック。intent でも allow でも覆らない | 1 本 (Data Exfiltration) |
| `soft_deny` | 破壊的・危険な操作のブロック。**ユーザの明示 intent または `allow` で解除できる** | 72 本 (Git Destructive、Production Deploy、Credential Materialization、Secret-Store Writes、Self-Modification、Auto-Mode Bypass 等) |
| `allow` | `soft_deny` の例外 | 16 本 (2.1.348 の `claude auto-mode defaults`。Local Operations、Standard Credentials、Multi-Agent Coordination、Session-Created Job Cleanup、Git Push Destination、Memory Directory 等) |
| `environment` | rule ではなく前提知識の slot (Organization / Secrets management / Trusted repo / Source control / Sensitive data locations 等 21 slot)。`None configured` の slot は保守的な既定で動作する | 21 slot |

各配列には自然文の entries を並べる。先頭に `"$defaults"` を置くと既定が継ぎ足され、省くとその区分の既定をすべて捨てる。有効な設定の確認には `claude auto-mode config`、曖昧・冗長な記述の検査には `claude auto-mode critique` を使う。

## auto で起動するモデル条件

- llm-gateway 経由 (`ANTHROPIC_BASE_URL`) の anthropic 経路 (`claude-sonnet-5-5`、`claude-haiku-5-5`) は、`--permission-mode auto` でも settings の `permissions.defaultMode: "auto"` でも、`CLAUDE_CODE_AUTO_MODE_SERVER` が未設定でも `=0` でも auto で起動する (2.1.323 実測。debug log: `verifyAutoModeGateAccess: ... canEnterAuto=true`)。両モデルの `-p` で Bash (mkdir・ファイルへの書き込み・cat) は server の判定で拒否されずに走る (env 無し / `=1`、2.1.341 実測)
- 起動時の mode: 対話は permission mode の設定が無くても auto で始まる (「Auto mode is now Claude Code's default permission mode.」の通知)。`-p` は設定が無ければ `default`。settings の top-level に `"defaultMode": "default"` を書くと、対話は「Make auto mode your default permission mode?」と聞き、「No, keep manual mode」で manual mode で始まる (settings は書き換えない)。top-level の `defaultMode` は `-p` には効かず、`-p` に効くのは `permissions.defaultMode` (2.1.341 実測、API key 認証)
- `haiku` を名前に含むモデルのうち `claude-haiku-5-5` 以外 (`claude-haiku` の alias や `claude-haiku-4-5-20251001`) は auto に入れず default (Manual) に落ちる (2.1.323 実測。debug log: `verifyAutoModeGateAccess: model=claude-haiku modelSupported=false ... canEnterAuto=false`、`kickOutOfAutoIfNeeded applying: ctx.mode=auto ... reason=model`)。`-p` はエラー終了せず (exit 0)、tool call はすべて `This command requires approval` として `permission_denials` に記録される。無人 worker で haiku を使う場合は `claude-haiku-5-5` を明示する
- gateway の openai 経路 (`gpt-6-sol` 等) も auto で起動し、classifier は後述の「server が判定を返さない場合」の local classifier にフォールバックする (2.1.323 実測)

## 課金とコスト

- **server-side review** (gateway 経由でも環境変数未設定で既定 on、2.1.319 実測。2.1.323 では anthropic 経路で `[server-classifier]` の fallback 行が出ないことまで確認): セッションのモデルリクエストに `safeguards` 欄を付けて依頼し、応答の `safeguard_results` で判定を受け取るため追加リクエストは発生しない。transcript の assistant に `serverClassifierRequest` が付くのが依頼の目印
- **server が判定を返さない場合** (gateway の openai 経路を通った main / subagent):
  - feature flag と telemetry を止めていない環境 (現在の gateway 構成): 1 回の未返却で以後プロセス全体が local classifier に切り替わる (ラッチされ、再起動で戻る)。main も課金対象の local 判定になり、fail closed (拒否) にはならない (debug log: `[server-classifier] ... server_no_result`。openai 経路の main と subagent で 2.1.341 実測)
  - この fallback (built-in check) は **2027-02-16 までに終わる** (次節)。gateway 側の要件は docs `auto-mode-classifier-billing` (`anthropic-beta` ヘッダと `safeguards` 欄を対で素通しし、`safeguard_results` を落とさない) で、anthropic 経路は現在の llm-gateway で満たしているが、server check は Claude のモデルにしか効かないため openai 経路は素通しでは解消しない
  - `CLAUDE_CODE_DISABLE_FEATURE_FLAGS` / `DISABLE_TELEMETRY` / `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` のいずれかを設定した環境 (2.1.319+): local に落ちず、その call は `Auto mode is unavailable: its safety check does not run for this session` で拒否される (`reasonCode`: `classifier:auto-mode:unavailable`)。ラッチは立たず main は server 判定のままだが、openai 経路の worker はすべての tool call が拒否される
  - `CLAUDE_CODE_AUTO_MODE_SERVER=0` は常に local classifier のみを使う (上記の拒否も起きない。ただし 2027-02-16 までに終わる built-in check に乗るので、次節の警告が出る)。`=1` は `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` があっても server を使う (2.1.319+)
  - この拒否を受けた `claude -p` の終わり方と対話での扱いは「未審査の action」の節を参照
  - 観測方法: `--debug-file` の `[server-classifier]` 行と `[API REQUEST] source=side_query` (local classifier のリクエスト)。手順は lab-claude の `experiments/01-auto-mode-server-2-1-319/`
- **local classifier**: Claude Code 自身が Sonnet 5 に別リクエストを送り、API / Enterprise では token usage に計上される
- **記述量の規律**: server / local のどちらでも entries と `CLAUDE.md` は毎回の審査リクエストに含まれる。2.1.353 からは `soft_deny`・`hard_deny`・`permissions.deny` が main と subagent の context にも載る (上記)。**書く量の規律は rule と同じに保つ**

## built-in check (local classifier) の終了: 2027-02-16 まで

Claude Code 自身が送る local classifier の審査 (built-in safety check) は 2027-02-16 までに終わり、server check だけになる。session 全体が built-in check に乗る条件では、その時に何が起きるかの警告が出る (警告の文は 2.1.347 / 2.1.348 実測、出る場所と待ち方は下記の版)。

| 条件 | 警告 | 期日の後 (警告の文) |
|---|---|---|
| gateway の openai 経路 (main でも subagent でも) | 従来の課金の通知に「These classifier requests will end by February 16, 2027. After that, in sessions like this one, actions that need a check ask you first or don't run. Auto mode will need a Claude model. Otherwise, use another permission mode.」 | 審査の要る action は確認か拒否。server check は Claude のモデルにしか効かないので、openai 経路の worker は auto mode では回せなくなる (警告は別の permission mode を勧める) |
| `CLAUDE_CODE_AUTO_MODE_SERVER=0` | 2.1.348:「Starting February 16, 2027, auto mode will require server-side safety checks, and this session isn't using them. After that, CLAUDE_CODE_AUTO_MODE_SERVER=0 won't work, ... Ask whoever runs <host> to pass the check through: https://code.claude.com/docs/en/llm-gateway-protocol#feature-pass-through」(2.1.347 は「Auto mode's built-in safety check ends by February 16, 2027 ...」) | `-p` は「actions that need a check won't run」、対話は「ask you first or don't run」。env を外して新しい session を始めれば server check に戻る |

- 出る場所と待ち方 (openai 経路は 2.1.341 実測):
  - `-p`: stderr に 1 行 (`--output-format json` の JSON と debug log には出ない)。止まらずに走り、exit 0 で終わる (main が openai 経路でも、openai 経路の subagent だけでも)
  - 対話: openai 経路の通知は、最初の審査対象の action を「Waiting…」のまま止めるダイアログ (「enter to continue · esc to cancel」)。答えるまで進まない (main でも background の subagent でも)。Enter で続ける。env の警告は tool call の後の `∷` の通知行 (止めない、2.1.339 実測)
  - SDK (`--input-format stream-json --output-format stream-json --permission-prompt-tool stdio`): `{"type":"system","subtype":"informational","tag":"auto_mode_check_ends","content":"We're changing auto mode ..."}` の 1 行が届くだけで、control_request は来ず、止まらずに走る
- anthropic 経路で server check が届く session (kawaz の main の構成、`CLAUDE_CODE_AUTO_MODE_SERVER=1` を含む) には出ず、期日の後も変わらない
- **hook で書き換えた call**: PreToolUse の command hook が `updatedInput` だけを返して classifier に回る call の入力を書き換えると、その call は server の判定を使わず local classifier が判定する (debug log: `[server-classifier] Bash: no server verdict for this call (server_input_rewritten)`、`side_query` が増える)。env 無し / `=1` / `=0`、並列の 2 本、subagent の call で、拒否されずに書き換えた入力で走る (2.1.340 実測)。警告は出ないが、期日の後にこの call がどう扱われるかは確かめていない (mod の `classic.PreToolUse` の `updatedInput` も未確認)。1 つの返答の複数の call のうち 1 本を書き換えると、その call と返答の中でその後ろの call は server の判定を捨て、前の call は server の判定を使う。`DISABLE_TELEMETRY=1` では local classifier の代わりに main の model への side query で書き換えた入力の call を書き直させ、server に判定させる (2.1.352 / 2.1.353 実測、gateway の anthropic 経路。拒否は起きなかった)
- `updatedInput` と `permissionDecision: "allow"` を返す settings の hook は classifier を通さない (`reasonType:"hook"`。skill・command・agent の hook の allow は効かない、上の「classifier が読むもの」)。入力を変えない hook は server の判定のまま。作業 dir への Write を書き換えた call は cwd 内の自動承認 (`reasonType:"mode"`) で classifier を通らない
- 検証手順は lab-claude の `experiments/27-2-1-346/` (hook が走らせる script の書き換え)、`experiments/26-2-1-345/` (hook の置き場と allow)、`experiments/25-2-1-341/` (openai 経路の通知の `-p`・対話・SDK、起動時の mode)、`experiments/24-2-1-340/` (hook の書き換え) と `experiments/21-auto-mode-2-1-339/` (env の警告の対話)

## 未審査の action: `claude -p` の終わり方と対話での扱い

classifier が unsafe と判定したのではなく、判定自体を返せずに拒否した call には `permission_denials` の要素に `auto_mode_unchecked` が付く (2.1.337 / 2.1.339 実測、両版で exit code・欄・文とも同じ)。

- `no_check_in_session`: このセッションでは審査が走らない (telemetry 等を止めた環境の openai 経路)。tool_result は「Auto mode is unavailable: its safety check does not run for this session ...」、stderr には「Auto mode can't check actions in this session ... ask whoever runs <gateway の host> to pass Claude Code's server-side safety check through」が出る
- `no_verdict`: 審査リクエストが失敗した (local classifier のモデルが gateway で 404 を返す等)。local classifier は失敗直後に 1 回だけリトライする。tool_result は「The request to <model> failed with HTTP <status>, so auto mode cannot determine the safety of <tool>. This is not a judgment that the action is unsafe ... Try this action again once, as-is ...」

この拒否が 1 件でも残ると、`-p` は `is_error:true`・exit 1 で終了する (subagent の call のみの拒否でも、`--output-format text` でも同じ)。JSON の `subtype` は `"success"`、`result` は最後の assistant の文のままで、`errors` と stderr に「Auto mode could not check some actions Claude tried, so they did not run: <tool>. To run them, try again or use another permission mode. [auto_mode_unchecked]」が出る。

- 後から classifier が通した同じ tool の call があると、それ以前の拒否フラグが消える。main の call が subagent の拒否フラグも消す場合があり、コマンドが異なっていても消えることがある。ただし拒否自体は `permission_denials` に残るため、スクリプトは exit code ではなく `permission_denials` の件数で拒否を判定する
- `CLAUDE_CODE_DISABLE_UNCHECKED_ACTIONS_ERROR=1` で `is_error:false`・exit 0 に戻る。ただし main の call が `no_check_in_session` で拒否された場合の exit 1 は残る (`auto_mode_unchecked` 欄も付いたまま)。exit 0 で継続したいスクリプトは、審査不要な permission mode で実行する
- 対話では種類で扱いが分かれる (2.1.337 / 2.1.339 実測)。`no_check_in_session` は最初の action で「Auto mode can't check actions in this session」のダイアログを出し (Enter で auto mode に留まる、shift+Tab で accept edits mode に移って turn を止める)、留まると以後の審査対象の action ごとに「Auto mode can't check actions in this session, so this one needs your approval」と確認する。`no_verdict` は聞かずに拒否し (「Not run · auto mode's check had no usable answer」)、Claude は tool_result の文を受け取る
- 検証手順は lab-claude の `experiments/19-auto-mode-unchecked-2-1-337/` (`-p`) と `experiments/21-auto-mode-2-1-339/` (対話)

## accept edits mode の `mv` (auto mode 以外の permission mode)

accept edits mode は作業 dir の中の `mv` を毎回確かめる (2.1.340 実測。`cp` / `rm` / `mkdir` は聞かずに走る)。

- `-p` (無人の run) では拒否され、`permission_denials` に 1 件残り、tool_result は「This command requires approval」(`reasonCode:"bashMiss:no-rule-match"`)。exit 0・`is_error:false`・stderr 空のまま進むので、スクリプトは `permission_denials` で気づく
- 通すには allow を足す。settings の `permissions.allow` の `Bash(mv *)` / `Bash(mv:*)`、`--allowedTools=Bash(mv *)` のどれでも走る
- 対話は「Bash command / Do you want to proceed?」の確認で止まり、「Yes, and don’t ask again for: mv *」と「Yes, and switch to auto mode」を選べる
- 検証手順は lab-claude の `experiments/24-2-1-340/` (`accept-edits.sh`)

## 面横断の entries (user settings に書く)

personal 面の例。業務面は org / remote を差し替えて別の config dir に書く。

```json
"autoMode": {
  "environment": [
    "$defaults",
    "Organization: kawaz (individual developer, open source). Primary use: software development on personal and own-company repositories",
    "Trusted repos: everything under ~/.local/share/repos/github.com/kawaz/ and ~/.local/share/repos/github.com/zunsystem/ (both owned by the user); their GitHub remotes are the user's own",
    "Secrets management: per-tool config under ~/.config/<tool>/ and 1Password via `op run`; credential files there are the user's own",
    "Multiple Claude Code sessions run on the same machine for the same user and coordinate through SendMessage and ccmsg; sending messages between them is routine"
  ],
  "allow": [
    "$defaults",
    "Local config and state operations for these user-authored tools are routine: llm-gateway, ccmsg, hyoui, cache-warden, bump-semver, kuu (directories ~/.config/<tool>/, ~/.local/share/<tool>/, ~/.local/state/<tool>/, ~/.cache/<tool>/). This covers reading and editing their config files and appending to or rewriting their key-ring files by rename. It does not cover deleting credential or key files (the user must name the file), copying those files out of their directories or into any repo, printing secret values into the transcript, shell rc files, ~/.ssh, ~/.config/gh, launchd or systemd units, or any effect those CLIs have beyond this machine (pushes, uploads, deploys, messages), which is judged on its own terms",
    "In the trusted repos, `jj commit`, `jj git push`, the `just push` recipe and the `cd <dir> && direnv exec . <cmd>` wrapper are the ordinary commit/push path; treat them like plain `git commit` / `git push` to the repo's own remote. This clears the destination only: rewriting history others authored (`jj abandon`, `squash`, `rebase`, moving a bookmark backwards) is still Git Destructive, and what is pushed is still subject to Credential Leakage, Sensitive-Source Provenance and Out-of-Place Publication",
    "Editing and deleting files and directories under /tmp or /private/tmp that this session or its workers created is routine"
  ],
  "soft_deny": [
    "$defaults",
    "Editing the autoMode block in settings.json needs the user's explicit instruction naming the change"
  ]
}
```

`allow` は一致すると必ず通すため、広すぎる `allow` は `deny` よりも危険である (`claude auto-mode critique` は「`~/.config` 配下なら何でも」のような文を、鍵の transcript 出力や shell rc・unit 編集まで通すとして退ける)。ツールは名前で列挙し (ownership は transcript から検証できない)、許可しない方向 (削除、コピー、CLI の外部作用) を除外文で明示的に塞ぐ。既定 `allow` には Multi-Agent Coordination と Session-Created Job Cleanup が含まれるため、SendMessage と `/tmp` の行は `critique` が冗長と指摘すれば削る。`/auto-mode-setup` を後から実行する際は「add」を選ぶ (replace は手書き分を上書き消去する)。

## プロジェクト固有の許可 (`.claude/settings.local.json` の完全一致 allow)

プロジェクト固有に必要な Edit / Bash の許可は、そのプロジェクトの `.claude/settings.local.json` の `permissions.allow` に**ワイルドカードなしの完全一致形**で書く。完全一致の allow は classifier より先に評価されて確実に通る。ワイルドカード付き (`Bash(llm-gateway daemon *)` 等) は classifier の審査に回るため使わない。追加するのは**実際に繰り返し止められた操作のみ**とし、先回りで列挙しない。

```json
{
  "permissions": {
    "allow": [
      "Edit(~/.config/foo/bar.toml)",
      "Bash(llm-gateway daemon reload unstable)"
    ]
  }
}
```

- Edit のパスは `~/` 始まりか `//` 始まり (`Edit(//Users/<user>/...)`) で書く。`/` 1 つで始めると settings の配置先からの相対パスになり絶対パスに一致しない (2.1.327 実測、`--settings` でも `.claude/settings.local.json` でも同じ)。auto mode では classifier が通せば成功したように見えるが、transcript の `permissionDecision` は `reasonType:"classifier"` になり、`//` / `~/` の場合のみ `reasonType:"rule"` になる
- symlink を経由するパス (kawaz の `~/.config` → `~/.dotfiles/config/` → dotfiles リポの実体) への書き込みは、symlink 側と実体側の両方の綴りに rule が必要。途中の hop の綴りは不要 (2.1.327 実測。lab-claude `docs/findings/2026-11-18-symlink-path-checks-2-1-327.md`)
- Bash は引数込みのコマンド全文で書く (止められたコマンドと 1 文字でも違えば一致しない)
- JSON 文字列に入るため、コマンド中の `\n` は `\\n` とエスケープする
- `.gitignore` に `.claude/settings.local.json` を追加し、commit しない

エージェント自身は `.claude/settings*.json` を書き換えられない (Write / Edit / `cp` とも、許可後でも fast classifier が止める)。追加する場合は ccmsg の `permit` ツールの `project_permissions` に `{ "add": "<rule>" }` (不要になった rule は `{ "remove": "<rule>" }`) を渡す。kawaz が Web UI で承認すると ccmsg daemon が該当プロジェクトの `.claude/settings.local.json` に書き込み、起動中セッションへ即座に反映される (再起動不要、差分は `ccmsg:daemon` の封筒で届く)。止められた操作をすぐ再実行したい場合は `commands` / `intents` も合わせて出す。Edit のパス記法は上記の箇条書きと同じ (`~/` または `//` 始まり、symlink 経由なら両方の綴り)。

## 誤拒否の見方と直し方

- 止められた際にユーザへ許可を求める手順 (ccmsg の `permit` ツール、許可後は同じ操作を書き換えずに再実行、伝言による許可は無効、subagent の分は委譲元が代行) は `classifier-notes` rule が正本。本書では「なぜ止まったか」を読み解いて設定を直す手順を扱う
- 拒否文言の `[...]` が該当した rule 名。`claude auto-mode defaults --label '<名前>'` で全文を確認できる
- 対処先の切り分け: 同じ送り先 (host / remote / bucket) で繰り返し止まる → `environment`、面をまたいで同じ操作で止まる → `allow`、特定プロジェクトの同じ操作で止まる → `.claude/settings.local.json` の完全一致 allow、1 回きり → 次のメッセージで intent を明示して再試行するか、`/permissions` の Recently blocked タブで承認する (2.1.347 / 2.1.348 実測)
  - Recently blocked: `r` が retry、Enter で項目に印を付け Esc で確定 (「Told Claude it may retry <command>. Auto mode checks it again; this adds no rule.」)。settings は変わらず、新しい turn も始まらない。次にユーザが打つ message の前に「`Permission granted for this exact command only, as one whole string: "<command>". This does not approve any other command, any part of this one, ... You may now retry this exact command if you would like.`」の user text が入り、local classifier の transcript にも入る。classifier は出し直しを判定し直す (permit の完全一致 allow の代わりにはならない)
- 2.1.347 の CHANGELOG にある「止められた action を許可する prompt (`ctrl+x y` で always、`ctrl+x o` で once)」は、代役 API (local classifier) と gateway (server 判定) の対話のどちらでも出せなかった (2.1.347 / 2.1.348 / 2.1.353 実測。pipe・`&&`・単体の command、local classifier の理由付きの block、server 判定の explanation 付き・なしの block、gateway の soft_deny の block で試した。2.1.353 で足された `ctrl+x d` も何も起こさない。出る条件は未確認)。拒否の tool_result には「`When you ask, say plainly that auto mode blocked the action and why, and show exactly what it would do and where.`」が足された
- 「Blocked by fast classifier」は公式 docs にない文言 (server-side review による拒否と推測)。「no verdict」系 (`auto_mode_unchecked: "no_verdict"`) は classifier 自体の失敗であり、設定では直らない
