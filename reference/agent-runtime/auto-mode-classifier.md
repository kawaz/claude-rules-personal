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
    RO -->|"はい (classifyAllShell: true を除く)"| ALLOW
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

### classifier が読むもの

- **設定**: user settings (`$CLAUDE_CONFIG_DIR/settings.json`) の `autoMode`、managed settings、`--settings` の inline JSON。**プロジェクトの `.claude/settings.json` / `.claude/settings.local.json` の `autoMode` は読まれない** (リポジトリに commit された設定から allow を注入できないようにするため。2.1.330 で実測)。プロジェクトごとに設定が必要な場合は、ccmsg の Status タブの `autoMode` を使う (起動時に `--settings` で渡される)
- **無効な記述先**: `CLAUDE.md` や `.claude/rules/` の本文は classifier に**効かない** (`.claude/rules/` に allow を書いても同じ操作が止められ続けた、2026-11-08 実測)。効くのはユーザの発言、`autoMode`、および完全一致の `permissions.allow` のみ
- **transcript**: ユーザメッセージと read-only 以外の tool call。tool result は除去される (ファイルや Web の内容による classifier の誘導を防ぐため)
- **評価順**: `permissions.allow/ask/deny` → read-only / cwd 内の自動承認 → classifier。**`Bash(*)` のような広い allow は auto mode では無効化され classifier が走るが、狭い完全一致 (`Bash(bun test)`) は classifier をスキップする**。`autoMode.classifyAllShell: true` を設定すると全シェル実行を classifier 経由にできる
- **会話で示した境界の寿命**: 「push 前に確認」のように会話で伝えた境界は transcript から読まれるため、compaction で消えると効かなくなる。恒久化するには `autoMode` または `permissions.deny` に書く

### `autoMode` の 4 区分 (`claude auto-mode defaults` で既定を表示)

| 区分 | 意味 | 既定 |
|---|---|---|
| `hard_deny` | 無条件ブロック。intent でも allow でも覆らない | 1 本 (Data Exfiltration) |
| `soft_deny` | 破壊的・危険な操作のブロック。**ユーザの明示 intent または `allow` で解除できる** | 72 本 (Git Destructive、Production Deploy、Credential Materialization、Secret-Store Writes、Self-Modification、Auto-Mode Bypass 等) |
| `allow` | `soft_deny` の例外 | 17 本 (Local Operations、Standard Credentials、Multi-Agent Coordination、Session-Created Job Cleanup、Git Push Destination、Memory Directory 等) |
| `environment` | rule ではなく前提知識の slot (Organization / Secrets management / Trusted repo / Source control / Sensitive data locations 等 21 slot)。`None configured` の slot は保守的な既定で動作する | 21 slot |

各配列には自然文の entries を並べる。先頭に `"$defaults"` を置くと既定が継ぎ足され、省くとその区分の既定をすべて捨てる。有効な設定の確認には `claude auto-mode config`、曖昧・冗長な記述の検査には `claude auto-mode critique` を使う。

## auto で起動するモデル条件

- llm-gateway 経由 (`ANTHROPIC_BASE_URL`) の anthropic 経路 (`claude-sonnet-5-5`、`claude-haiku-5-5`) は、`--permission-mode auto` でも settings の `defaultMode: "auto"` でも、`CLAUDE_CODE_AUTO_MODE_SERVER` が未設定でも `=0` でも auto で起動する (2.1.323 実測。debug log: `verifyAutoModeGateAccess: ... canEnterAuto=true`)
- `haiku` を名前に含むモデルのうち `claude-haiku-5-5` 以外 (`claude-haiku` の alias や `claude-haiku-4-5-20251001`) は auto に入れず default (Manual) に落ちる (2.1.323 実測。debug log: `verifyAutoModeGateAccess: model=claude-haiku modelSupported=false ... canEnterAuto=false`、`kickOutOfAutoIfNeeded applying: ctx.mode=auto ... reason=model`)。`-p` はエラー終了せず (exit 0)、tool call はすべて `This command requires approval` として `permission_denials` に記録される。無人 worker で haiku を使う場合は `claude-haiku-5-5` を明示する
- gateway の openai 経路 (`gpt-6-sol` 等) も auto で起動し、classifier は後述の「server が判定を返さない場合」の local classifier にフォールバックする (2.1.323 実測)

## 課金とコスト

- **server-side review** (gateway 経由でも環境変数未設定で既定 on、2.1.319 実測。2.1.323 では anthropic 経路で `[server-classifier]` の fallback 行が出ないことまで確認): セッションのモデルリクエストに `safeguards` 欄を付けて依頼し、応答の `safeguard_results` で判定を受け取るため追加リクエストは発生しない。transcript の assistant に `serverClassifierRequest` が付くのが依頼の目印
- **server が判定を返さない場合** (gateway の openai 経路を通った main / subagent):
  - feature flag と telemetry を止めていない環境 (現在の gateway 構成): 1 回の未返却で以後プロセス全体が local classifier に切り替わる (ラッチされ、再起動で戻る)。main も課金対象の local 判定になり、fail closed (拒否) にはならない (debug log: `[server-classifier] ... server_no_result`。openai 経路の main と subagent で 2.1.337 実測)
  - **fallback 廃止の予告**: 2.1.337 の通知 (`-p` では stderr、対話では最初の審査対象アクションを止めて Enter 待ち) に「Auto mode works for now, and its classifier requests are billed as before. These classifier requests will end. After that, in sessions like this one, you'll be asked to approve each action that needs a check, or it will be denied」と明記されている (終了時期は CLI バージョンと紐付いていない)。廃止後は openai 経路の審査対象アクションが確認待ちまたは拒否になり、対話できない subagent は拒否になる見込み。gateway 側の要件は docs `auto-mode-classifier-billing` (`anthropic-beta` ヘッダと `safeguards` 欄を対で素通しし、`safeguard_results` を落とさない) で、anthropic 経路は現在の llm-gateway で満たしているが、openai の upstream は判定できないため素通しでは解消しない
  - `CLAUDE_CODE_DISABLE_FEATURE_FLAGS` / `DISABLE_TELEMETRY` / `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` のいずれかを設定した環境 (2.1.319+): local に落ちず、その call は `Auto mode is unavailable: its safety check does not run for this session` で拒否される (`reasonCode`: `classifier:auto-mode:unavailable`)。ラッチは立たず main は server 判定のままだが、openai 経路の worker はすべての tool call が拒否される
  - `CLAUDE_CODE_AUTO_MODE_SERVER=0` は常に local classifier のみを使う (上記の拒否も起きない)。`=1` は `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` があっても server を使う (2.1.319+)
  - この拒否を受けた `claude -p` の終了挙動は次節を参照
  - 観測方法: `--debug-file` の `[server-classifier]` 行と `[API REQUEST] source=side_query` (local classifier のリクエスト)。手順は lab-claude の `experiments/01-auto-mode-server-2-1-319/`
- **local classifier**: Claude Code 自身が Sonnet 5 に別リクエストを送り、API / Enterprise では token usage に計上される
- **記述量の規律**: server / local のどちらでも entries と `CLAUDE.md` は毎回の審査リクエストに含まれる。**書く量の規律は rule と同じに保つ**

## 未審査の action と `claude -p` の終了挙動

classifier が unsafe と判定したのではなく、判定自体を返せずに拒否した call には `permission_denials` の要素に `auto_mode_unchecked` が付く (2.1.337 実測)。

- `no_check_in_session`: このセッションでは審査が走らない (telemetry 等を止めた環境の openai 経路)。tool_result は「Auto mode is unavailable: its safety check does not run for this session ...」、stderr には「Auto mode can't check actions in this session ... ask whoever runs <gateway の host> to pass Claude Code's server-side safety check through」が出る
- `no_verdict`: 審査リクエストが失敗した (local classifier のモデルが gateway で 404 を返す等)。local classifier は失敗直後に 1 回だけリトライする。tool_result は「The request to <model> failed with HTTP <status>, so auto mode cannot determine the safety of <tool>. This is not a judgment that the action is unsafe ... Try this action again once, as-is ...」

この拒否が 1 件でも残ると、`-p` は `is_error:true`・exit 1 で終了する (subagent の call のみの拒否でも、`--output-format text` でも同じ)。JSON の `subtype` は `"success"`、`result` は最後の assistant の文のままで、`errors` と stderr に「Auto mode could not check some actions Claude tried, so they did not run: <tool>. To run them, try again or use another permission mode. [auto_mode_unchecked]」が出る。

- 後から classifier が通した同じ tool の call があると、それ以前の拒否フラグが消える。main の call が subagent の拒否フラグも消す場合があり、コマンドが異なっていても消えることがある。ただし拒否自体は `permission_denials` に残るため、スクリプトは exit code ではなく `permission_denials` の件数で拒否を判定する
- `CLAUDE_CODE_DISABLE_UNCHECKED_ACTIONS_ERROR=1` で `is_error:false`・exit 0 に戻る。ただし main の call が `no_check_in_session` で拒否された場合の exit 1 は残る (`auto_mode_unchecked` 欄も付いたまま)。exit 0 で継続したいスクリプトは、審査不要な permission mode で実行する
- 検証手順は lab-claude の `experiments/19-auto-mode-unchecked-2-1-337/`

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
- 対処先の切り分け: 同じ送り先 (host / remote / bucket) で繰り返し止まる → `environment`、面をまたいで同じ操作で止まる → `allow`、特定プロジェクトの同じ操作で止まる → `.claude/settings.local.json` の完全一致 allow、1 回きり → 次のメッセージで intent を明示して再試行 (`/permissions` の Recently denied で `r`)
- 「Blocked by fast classifier」は公式 docs にない文言 (server-side review による拒否と推測)。「no verdict」系 (`auto_mode_unchecked: "no_verdict"`) は classifier 自体の失敗であり、設定では直らない
