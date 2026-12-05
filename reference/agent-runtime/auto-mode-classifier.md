# auto mode classifier の設定と、プロジェクト固有の許可

auto mode では tool call を classifier (別モデル) が審査する。何を読み、どこに何を書けば誤拒否が減るかの正本。置き場の禁則は `classifier-notes` rule。

## classifier が読むもの

- user settings (`$CLAUDE_CONFIG_DIR/settings.json`) の `autoMode`、managed settings、`--settings` の inline JSON。**project の `.claude/settings.json` / `.claude/settings.local.json` は読まない** (リポに checked-in された設定が allow を注入できないようにするため。2.1.330 で実測)。プロジェクトごとに要るなら ccmsg の Status タブの autoMode (起動時に `--settings` で渡る)
- CLAUDE.md / `.claude/rules/` の本文は**効かない** (`.claude/rules/` に allow を書いても同じ操作が止められ続けた、実測 2026-11-08)。classifier に効くのはユーザの発言と `autoMode`、完全一致の allow だけ
- transcript: ユーザの message、read-only 以外の tool call。tool result は剥がされる (ファイルや web の内容で classifier を操作できない)
- 評価順: `permissions.allow/ask/deny` → read-only / cwd 内の自動承認 → classifier。**`Bash(*)` のような広い allow は auto mode では停止され classifier が走る。狭い完全一致 (`Bash(bun test)`) は classifier を飛ばす**。`autoMode.classifyAllShell: true` で全 shell を classifier 経由にできる
- 会話で述べた境界 (「push 前に確認」) は transcript から読まれるので、compaction で消えると効かなくなる。恒久にするなら `autoMode` か `permissions.deny`

## auto で始まるか (モデルによる)

- llm-gateway 経由 (`ANTHROPIC_BASE_URL`) の anthropic 経路 (`claude-sonnet-5-5`、`claude-haiku-5-5`) は、`--permission-mode auto` でも settings の `defaultMode: "auto"` でも、`CLAUDE_CODE_AUTO_MODE_SERVER` が未設定でも `=0` でも auto で始まる (2.1.323 で実測。debug log `verifyAutoModeGateAccess: ... canEnterAuto=true`)
- haiku を名前に含むモデルは `claude-haiku-5-5` 以外 (`claude-haiku` の alias、`claude-haiku-4-5-20251001`) auto に入れず、default (Manual) に落ちる (2.1.323 で実測)。debug log は `verifyAutoModeGateAccess: model=claude-haiku modelSupported=false ... canEnterAuto=false` と `kickOutOfAutoIfNeeded applying: ctx.mode=auto ... reason=model`。`-p` はエラー終了せず (exit 0)、tool call は全部 `This command requires approval` で `permission_denials` に載る。無人の worker で haiku を使うなら `claude-haiku-5-5` と書く
- gateway の openai 経路 (`gpt-6-sol` 等) も auto で始まり、classifier は下の「server が判定を返さない時」の local classifier に落ちる (2.1.323 で実測)

## `autoMode` の 4 区分 (`claude auto-mode defaults` で既定を印字)

| 区分 | 意味 | 既定 |
|---|---|---|
| `hard_deny` | 無条件 block。intent でも allow でも覆らない | 1 本 (Data Exfiltration) |
| `soft_deny` | 破壊的・危険な操作の block。**ユーザの明示 intent か `allow` で解除できる** | 72 本 (Git Destructive、Production Deploy、Credential Materialization、Secret-Store Writes、Self-Modification、Auto-Mode Bypass 等) |
| `allow` | soft_deny の例外 | 17 本 (Local Operations、Standard Credentials、Multi-Agent Coordination、Session-Created Job Cleanup、Git Push Destination、Memory Directory 等) |
| `environment` | rule でなく前提知識の slot (Organization / Secrets management / Trusted repo / Source control / Sensitive data locations 等 21 slot)。`None configured` の slot は保守側の既定で動く | 21 slot |

各配列は自然文の entries。先頭に `"$defaults"` を置くと既定が継ぎ足される (省くとその区分の既定を全部捨てる)。`claude auto-mode config` で effective、`claude auto-mode critique` で曖昧・冗長の指摘。

## 課金とコスト

- server-side review (gateway 経由でも env 未設定で既定 on、2.1.319 で実測。2.1.323 は anthropic 経路で `[server-classifier]` の fallback 行が出ないことまで確認): session の model request の `safeguards` 欄で頼み、応答の `safeguard_results` で判定が返る。別 call は無い。transcript の assistant に `serverClassifierRequest` が付くのが頼んだ印
- server が判定を返さない時 (gateway の openai 経路を通った main / subagent):
  - feature flag と telemetry を止めていない環境 (kawaz の今の gateway 構成): その 1 本で以後プロセス全体が local classifier に切り替わる (ラッチ、再起動で戻る)。main も課金対象の local 判定になる。拒否 (fail closed) にはならない (debug log `[server-classifier] ... server_no_result`。openai 経路の main と subagent で 2.1.337 で実測)
  - この fallback は消える予告がある: 通知 (`-p` は stderr、対話は最初の checked action を止めて Enter を待つ) が 2.1.337 で「Auto mode works for now, and its classifier requests are billed as before. These classifier requests will end. After that, in sessions like this one, you'll be asked to approve each action that needs a check, or it will be denied」と書く (止める時期を CLI の版に結び付けていない)。消えると openai 経路の session の checked action は確認か拒否になり、人に聞けない subagent は拒否になる見込み。gateway 側の要件は docs `auto-mode-classifier-billing` (`anthropic-beta` header と `safeguards` 欄を対で素通し、`safeguard_results` を落とさない) で、anthropic 経路は今の llm-gateway で満たしている。openai の upstream は判定できないので素通しでは直らない
  - `CLAUDE_CODE_DISABLE_FEATURE_FLAGS` / `DISABLE_TELEMETRY` / `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` のどれかを設定した環境 (2.1.319+): local に落ちず、その call は `Auto mode is unavailable: its safety check does not run for this session` で拒否 (`reasonCode` `classifier:auto-mode:unavailable`)。ラッチは立たず main は server 判定のまま。openai 経路の worker の tool call は全部拒否になる
  - `CLAUDE_CODE_AUTO_MODE_SERVER=0` は常に local classifier だけを使う (上の拒否も起きない)。`=1` は `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` があっても server を使う (2.1.319+)
  - この拒否を受けた `claude -p` の終わり方は下の「check できなかった action と `claude -p` の終わり方」
  - 観測: `--debug-file` の `[server-classifier]` 行と `[API REQUEST] source=side_query` (local classifier の request)。手順は lab-claude の `experiments/01-auto-mode-server-2-1-319/`
- local classifier: Claude Code 自身が Sonnet 5 に別 request を投げ、API / Enterprise では token usage に数える
- どちらでも entries と CLAUDE.md は毎 check の request に載る。**書く量の規律は rule と同じ**

## check できなかった action と `claude -p` の終わり方

classifier が判定を返せずに拒否した call (unsafe と判定されたのではない) は、`permission_denials` の要素に `auto_mode_unchecked` が付く (2.1.337 で実測):

- `no_check_in_session`: この session では check が走らない (上の telemetry 等を止めた環境の openai 経路)。tool_result は「Auto mode is unavailable: its safety check does not run for this session ...」。stderr に「Auto mode can't check actions in this session ... ask whoever runs <gateway の host> to pass Claude Code's server-side safety check through」
- `no_verdict`: check の request が失敗した (local classifier の model が gateway で 404 等)。local classifier は失敗の直後に 1 回だけ送り直す。tool_result は「The request to <model> failed with HTTP <status>, so auto mode cannot determine the safety of <tool>. This is not a judgment that the action is unsafe ... Try this action again once, as-is ...」

この拒否が 1 本でも残ると、`-p` は `is_error:true` と exit 1 で終わる。subagent の call だけの拒否でも、`--output-format text` でも同じ。JSON の `subtype` は `"success"`、`result` は最後の assistant の文のままで、`errors` と stderr に「Auto mode could not check some actions Claude tried, so they did not run: <tool>. To run them, try again or use another permission mode. [auto_mode_unchecked]」が出る。

- 後で classifier が通した同じ tool の call があると、それより前の拒否の印が消える。main の call は subagent の拒否の印も消し、command が違っても消すことがある。拒否は `permission_denials` に残るので、script は exit code でなく `permission_denials` の件数で拒否を見る
- `CLAUDE_CODE_DISABLE_UNCHECKED_ACTIONS_ERROR=1` で `is_error:false` と exit 0 に戻る。ただし main の call が `no_check_in_session` で拒否された時の exit 1 は残る (`auto_mode_unchecked` の欄も付いたまま)。exit 0 で続けたい script は、check の要らない permission mode で回す
- 手順は lab-claude の `experiments/19-auto-mode-unchecked-2-1-337/`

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

allow は当たれば必ず通すので、広い allow は deny より危険 (`claude auto-mode critique` は「`~/.config` 配下なら何でも」の文を、鍵の中身を transcript に出す / shell rc や unit の編集まで通すとして退ける)。ツールは名前で列挙し (ownership は transcript から検証できない)、閉じていない方向 (削除、コピー、CLI の外向き効果) を除外文で全部塞ぐ。既定 allow に Multi-Agent Coordination と Session-Created Job Cleanup があるので、SendMessage と `/tmp` の行は `critique` が冗長と言えば削る。`/auto-mode-setup` を後から回す時は「add」を選ぶ (replace は手書き分を消す)。

## プロジェクト固有の許可 (`.claude/settings.local.json` の完全一致 allow)

プロジェクト固有に要る Edit / Bash の許可は、そのプロジェクトの `.claude/settings.local.json` の `permissions.allow` に**ワイルドカード無しの完全一致形**で書く。完全一致の allow は classifier より先に評価されて確実に通る。ワイルドカード付き (`Bash(llm-gateway daemon *)` 等) は classifier の判定に回るので使わない。入れるのは**実際に繰り返し止められた操作だけ** (先回りで列挙しない)。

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

- Edit の path は `~/` 始まりか `//` 始まり (`Edit(//Users/<user>/...)`) で書く。`/` 1 つで始めると settings の置き場からの相対になり、絶対パスとしては当たらない (2.1.327 で実測、`--settings` でも `.claude/settings.local.json` でも同じ)。auto mode では classifier が許せば通るので効いているように見えるが、transcript の `permissionDecision` は `reasonType:"classifier"` で、`//` / `~/` の時だけ `reasonType:"rule"` になる
- symlink を通る path (kawaz の `~/.config` → `~/.dotfiles/config/` → dotfiles リポの実体) への書き込みは、symlink 側と実体側の両方の綴りに rule が要る。途中の hop の綴りは要らない (2.1.327 で実測。lab-claude `docs/findings/2026-11-18-symlink-path-checks-2-1-327.md`)
- Bash は引数込みのコマンド全文で書く (止められたコマンドと 1 文字違えば当たらない)
- JSON の文字列に入るので、コマンド中の `\n` は `\\n` と書く
- `.gitignore` に `.claude/settings.local.json` を入れ、commit しない

エージェントは `.claude/settings*.json` を書けない (Write / Edit / `cp` とも、許可の後でも fast classifier が止める)。足す時は ccmsg の `permit` ツールの `project_permissions` に `{ "add": "<rule>" }` (要らなくなった rule は `{ "remove": "<rule>" }`) を書く。kawaz が webui で押すと ccmsg の daemon がそのセッションのプロジェクトの `.claude/settings.local.json` に書き、起動中のセッションにすぐ効く (再起動不要。差分が `ccmsg:daemon` の封筒で届く)。今止められた操作をすぐ再実行したい時は `commands` / `intents` も一緒に出す。Edit の rule の path の書き方は上の箇条と同じ (`~/` か `//` 始まり、symlink を通るなら両方の綴り)。

## 誤拒否の見方と直し方

- 止められた時にユーザへ許可を求める手順 (ccmsg の `permit` ツール、許可後は同じ操作を書き換えずに再実行、伝言の許可は効かない、subagent は委譲元が代行) は rule `classifier-notes` が正本。ここは「なぜ止まったか」を読んで設定を直す側
- 拒否文言の `[...]` が当たった rule 名。`claude auto-mode defaults --label '<名前>'` で全文
- 同じ送り先 (host / remote / bucket) で繰り返し止まる → `environment`、面をまたいで同じ操作で止まる → `allow`、そのプロジェクトの同じ操作で止まる → `.claude/settings.local.json` の完全一致 allow、1 回きり → 次の message で intent を名指しして再試行 (`/permissions` の Recently denied で `r`)
- 「Blocked by fast classifier」は docs に無い文言 (server-side review の拒否と推測)。「no verdict」系 (`auto_mode_unchecked: "no_verdict"`) は classifier 自体の失敗で、設定では直らない
