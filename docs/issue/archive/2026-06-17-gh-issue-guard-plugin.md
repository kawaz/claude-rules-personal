---
title: "kawaz/* リポでの `gh issue create` ガード hook"
status: resolved
category: design
created: 2026-06-17T13:37:50+09:00
last_read:
open_entered: 2026-06-17T13:37:50+09:00
wip_entered:
blocked_entered:
pending_entered:
discarded_entered:
resolved_entered: 2026-07-29T00:05:33+09:00
discard_reason:
pending_reason:
close_reason: ["implemented:kawaz/claude-gh-issue-guard (https://github.com/kawaz/claude-gh-issue-guard, main=5219dea9)","done:PreToolUse(Bash)+if:Bash(gh *) 前段フィルタ、owner=kawaz 判定 (--repo 優先/origin fallback/判定不能 fail-open)、CLAUDE_ALLOW_GH_ISSUE=1 override、31ケーステスト全PASS","discarded:marketplace metadata.license (現行 validator が unknown field 警告のため不採用、LICENSE ファイルが正)","done:~/.claude-personal/settings.json に marketplace + enabledPlugins 登録済み","pending:数日運用してのfalse positive観測(発生したら新issueで)"]
blocked_by:
origin:
---

# kawaz/* リポでの `gh issue create` ガード hook

Status: 仕様確定 (2026-06-02)。push-guard と同じパターンで **独立 plugin リポ化** する方針が確定済みで、実装着手待ち。

## TODO

- [x] 仕様確定 (2026-06-02)
- [ ] `kawaz/claude-gh-issue-guard` plugin リポ作成
- [ ] `hooks/gh-issue-guard.sh` 実装 + tests
- [ ] `~/.claude-personal/settings.json` に marketplace + enabledPlugins 追加
- [ ] 数日運用して false positive / 過剰 block を観察し、regex を調整

## 背景

kawaz の運用ルール:

- `kawaz/*` 自己所有リポでは **未解決 issue を `docs/issue/<file>.md` でローカル起票** する
- GitHub Issues 機能は使わず、ローカルファイルで運用する
- 参考: `docs-knowledge-flow.md` ルール

しかし Claude (agent) はデフォルトで `gh issue create` を使いがちで、違反しやすい。実例として bump-semver セッションで Claude が `gh issue create --repo kawaz/claude-gh-monitor` を実行した。当時は `docs/issue/` が無かったため kawaz が「ここは gh issue でいい」と許容したが、2026-06-02 時点で `claude-gh-monitor` も `docs/issue/` を採用済みであり、当初の例外論拠は失効している。

## 方針: 所有者ベースのシンプル判定

allow list を保守するモデルは捨て、**所有者だけで分岐する**:

| owner | 判定 | 振る舞い |
|---|---|---|
| kawaz (個人 OSS 本体) | guard 対象 | block + `docs/issue/<slug>.md` への redirect hint |
| kawaz 個人面 overlay 系 (`kawaz/claude-rules-*` 等) | guard 対象 | 同上 (すべて `owner=kawaz` のため 1 列で覆われる) |
| 業務用アカウント | guard 対象外 | 通常通り (業務 issue は GH Issues を利用) |
| その他第三者 (外部 OSS、非 kawaz owner) | guard 対象外 | 通常通り |

「kawaz が自己所有 (`owner=kawaz`)」ならローカル起票、それ以外なら通常通り、という単純な基準にする。`docs/issue/` ディレクトリの実体有無は判定に使わない。未採用だが運用予定のリポでも guard を効かせて誘導した方がルール定着に資するため。

### kawaz 自己所有 owner の列挙 (判定リスト)

現時点で「kawaz owner」と判定すべきもの:

- `kawaz` (個人 OSS 本体 + 個人面 overlay リポ群すべて)

リストを将来増やす必要があるか確認したところ、kawaz 個人面で持つ overlay 系リポ (`kawaz/claude-rules-personal`、`kawaz/claude-rules-*` 等) はすべて `owner = kawaz` なので、owner 1 種類で全部カバーでき、余計なリスト保守は不要。

将来別の overlay account (仮に `kawaz-owner-X`) を持ったら、その owner も判定リストに追加する。

### 業務用アカウントの扱い

- 業務用 owner は **guard 対象外** とし、`gh issue create` を通常通り通す
- 業務リポの運用は GH Issues 主体であり、業務用アカウントでの個人作業も慣習的に GH Issues を利用する
- 同 hook 内で `owner != kawaz` なら早期 exit し、別 hook は作らずシンプルに保つ

## 採用ポリシー: 候補 A + C (確定)

> Decision: 候補 A (hard block) + 候補 C (env flag override 専用) の組合せで進める (kawaz 承認済)。
> 候補 B (warn + 確認プロンプト) は採用しない。

### 候補 A: hard block

| 観点 | 評価 |
|---|---|
| 安全性 | ◎ 違反を完全に防げる |
| 体感 | △ block 通知が出ると Claude が別経路 (`docs/issue/`) を試すため redirect が効きやすい |
| 突破口 | env flag `CLAUDE_ALLOW_GH_ISSUE=1` を 1 回ずつ明示して許可 |

### 候補 C: env flag override 専用 (allow-list 完全廃止)

| 観点 | 評価 |
|---|---|
| 安全性 | ◎ 明示的な opt-in が必要 |
| 体感 | ◎ リスト保守が不要 |
| 突破口 | `CLAUDE_ALLOW_GH_ISSUE=1 gh issue create ...` のみ通過 |

### 候補 B (不採用): warn + 確認プロンプト

| 観点 | 評価 |
|---|---|
| 安全性 | △ 確認をスルーすると違反が成立する |
| 体感 | × AskUserQuestion フローが増えてテンポが悪化する |
| 突破口 | 確認 yes/no。運用上は block と大差ない |

### 採用根拠

- 候補 A 単体だと、`kawaz/claude-gh-monitor` の併用フェーズのような過渡期で詰む
- env flag override (候補 C) を併用すれば、過渡期も flag 付きで明示して進められる
- 静的 allow-list を持たず owner 1 種で判定するため、保守ポイントが 0 で済む

## kawaz/* リポの `docs/issue/` 採用状況 (参考データ)

判定には使わないが、kawaz の運用実態把握として残す。スキャン日: 2026-06-02、対象: 上位 52 件 (active 寄り)。全 200 件はスキャン未完。

### `docs/issue/` 採用済 (ルール定着リポ)

bump-semver, hyoui, idea-storage, claude-gh-monitor, claude-plugin-reference, claude-session-analysis, claude-cmux-msg, claude-rules-personal, pkf-tasks, claude-plugin-force-bun, template-claude-plugin, claude-statusline, claude-plugin-jj, claude-bash-safety, authsock-warden, port-peeker

guard が正しく効くリポ群。Claude が `gh issue create` を打ったら block + redirect する。

### `docs/issue/` 未採用 + GH Issues に open あり (過渡期 / 設計違いリポ)

| リポ | open issues | コメント |
|---|---|---|
| authsock-filter | 2 | nixpkgs 連携要望、他者起票歓迎の OSS |
| config-ghostty | 1 | |
| zunlib | 2 | 検討事項中心 |
| claude-cmux-msg | 1 | `docs/issue/` 採用済だが GH Issues も併用 |
| claude-plugin-jj | 2 | template 整備フェーズ |
| claude-gh-monitor | 1 | 当初例外 → `docs/issue/` 採用済、open 1 件は併用フェーズ |
| jj-worktree | 1 | |

これらは所有者ベースルールでは guard 対象となり block される。過渡期は `CLAUDE_ALLOW_GH_ISSUE=1` で 1 回ずつ明示突破し、安定したら自然に `docs/issue/` に集約する。

### `docs/issue/` 未採用 + open 0 (小規模 / sandbox / template)

homebrew-tap, jwt, claude-plugins, claude-rules-source-guard, claude-plugin-force-uv, claude-push-guard, pkfire, claude-plugin-hooks-debugger, template-* (3 種), kuu.mbt, timespec.mbt, mdp, markdown.mbt, mermaid-aa, cache-warden, stable-which, sandbox-autocomplete, template-repo, zsh-cd-repos, grapheme.mbt, zwtext, claude-plugin-unlimited-task, voice-agent, zsh-history-duckdb, gmux, zsh-typo-complete, ssh-agent-router, eslint-plugin-prefer-bind, jj, security-agent-focus

guard 対象だが、issue 起票機会自体が少ないため影響は軽微。

### 第三者所有 (スコープ外、参考)

LaserGuide (7 open), go-zunproxy (6), boku-no-saikyo-tab (2), blog (1), zenn (1) 等。これらは `owner != kawaz` で自然に通る。

## hook 実装方針: push-guard と同パターン (独立 plugin リポ化、確定)

### push-guard の構成調査 (参照パターン)

push-guard plugin (`~/.local/share/repos/github.com/kawaz/claude-push-guard/main/`) の構成:

```
claude-push-guard/main/
├── .claude-plugin/
│   ├── plugin.json          # name / version / repository
│   └── marketplace.json     # marketplace 自己宣言 (= source: "./")
├── hooks/
│   ├── hooks.json           # PreToolUse(Bash) registration, command = ${CLAUDE_PLUGIN_ROOT}/hooks/push-guard.sh
│   ├── push-guard.sh        # 実 hook (stdin JSON → exit 0/2)
│   └── push-migration-hint.md  # block 時の参照 doc
├── tests/
│   └── push-guard.test.sh
├── Taskfile.pkl
├── README.md / README-ja.md / CHANGELOG.md / LICENSE
```

deploy 経路:

- `~/.claude-personal/settings.json` の `extraKnownMarketplaces.push-guard` で `github:kawaz/claude-push-guard` を登録
- 同 `enabledPlugins["push-guard@push-guard"]: true` で有効化
- Claude Code が起動時に marketplace を解決し、`~/.claude-personal/plugins/marketplaces/` 配下に plugin として展開・インストールする
- hook は `${CLAUDE_PLUGIN_ROOT}/hooks/<name>.sh` で参照される (`settings.json` 直書きではなく `hooks.json` 経由で plugin スコープに閉じる)

### 結論: 本 guard も独立 plugin リポ化する

理由:

- push-guard、force-bun、force-uv、claude-rules-source-guard、bash-safety 等の既存 PreToolUse hook はすべて plugin リポ化されており、一貫したパターンになっている
- rule リポ (`claude-rules-personal`) に直配置すると hooks の自動デプロイ経路がなく、`settings.json` を手書きしないとロードされず自動更新も効かない
- plugin リポ化すれば marketplace 経由で auto-update も効く

以上より、**新規リポ `kawaz/claude-gh-issue-guard` を作成** し、push-guard と同じ構成で実装する。

### 想定リポ structure

```
claude-gh-issue-guard/main/
├── .claude-plugin/
│   ├── plugin.json
│   └── marketplace.json
├── hooks/
│   ├── hooks.json
│   ├── gh-issue-guard.sh
│   └── gh-issue-redirect-hint.md   # block 時に「docs/issue/ で起票して」の手順詳細
├── tests/
│   └── gh-issue-guard.test.sh
├── Taskfile.pkl
└── README.md / LICENSE
```

### `.claude-plugin/plugin.json`

```json
{
  "name": "gh-issue-guard",
  "description": "Block `gh issue create` toward kawaz-owned repos and steer Claude Code toward local docs/issue/<slug>.md issue tracking.",
  "version": "0.1.0",
  "author": { "name": "kawaz" },
  "license": "MIT",
  "repository": "https://github.com/kawaz/claude-gh-issue-guard"
}
```

### `.claude-plugin/marketplace.json`

```json
{
  "name": "gh-issue-guard",
  "owner": { "name": "kawaz" },
  "metadata": {
    "description": "PreToolUse(Bash) hook that blocks `gh issue create` toward kawaz-owned repos so Claude routes to docs/issue/<slug>.md local tracking.",
    "version": "0.1.0",
    "license": "MIT"
  },
  "plugins": [
    {
      "name": "gh-issue-guard",
      "description": "Block `gh issue create` for owner == kawaz, allow env-flag override (CLAUDE_ALLOW_GH_ISSUE=1).",
      "source": "./"
    }
  ]
}
```

### `hooks/hooks.json`

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/hooks/gh-issue-guard.sh"
          }
        ]
      }
    ]
  }
}
```

### `hooks/gh-issue-guard.sh` (sketch)

```bash
#!/bin/bash
# PreToolUse(Bash) hook: block `gh issue create` (and aliases) toward kawaz-owned repos.
# Routes Claude to docs/issue/<slug>.md local tracking (= docs-knowledge-flow.md rule).
#
# stdin: JSON { tool_input: { command: "<bash command>" } }
# exit 0 = proceed, exit 2 = block
#
# NOTE: push-guard と同じ流儀で `set -e` は使わない。hook 自体の不具合は通過 (= ユーザの作業を巻き込まない)。

# Env flag override (= ad-hoc opt-in, 過渡期 / 第三者連動起票用)
[ "${CLAUDE_ALLOW_GH_ISSUE:-0}" = "1" ] && exit 0

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null) || exit 0
[ -n "$cmd" ] || exit 0

# Match `gh issue create` and LLM-likely aliases.
# 採用: (create|new|open)
#   - create = canonical (gh の正規サブコマンド)
#   - new    = よくある LLM 揺れ (= `gh issue new` を打ちがち、実在しない)
#   - open   = 念のため (= GitHub UI 的に「Open issue」と書かれているため LLM が引っ張られる)
# 不採用: add / make / file (= 観測例なし、false positive リスクの方が大)
# 行頭 / `&&` / `;` / `||` / `|` 直後のみマッチ (= heredoc 内文字列を誤検知しない)。
if ! printf '%s' "$cmd" | grep -qE '(^|&&|;|\|\|?)\s*(env\s+[A-Z_]+=[^ ]+\s+)*gh\s+(.*\s+)?issue\s+(create|new|open)\b'; then
  exit 0
fi

# Determine target repo:
#   1. --repo <owner>/<repo> 引数優先
#   2. なければ cwd の git remote origin URL を解析
repo=$(printf '%s' "$cmd" | grep -oE -- '--repo[= ][^ ]+' | head -1 | sed -E 's/--repo[= ]//')
if [ -z "$repo" ]; then
  remote=$(git -C "${CLAUDE_PROJECT_DIR:-$PWD}" remote get-url origin 2>/dev/null || true)
  repo=$(printf '%s' "$remote" | sed -nE 's#.*github\.com[:/]([^/]+/[^/.]+)(\.git)?#\1#p')
fi
[ -z "$repo" ] && exit 0  # 判定不能 → 通す (= 過剰 block 回避)

owner=${repo%%/*}
name=${repo##*/}

# === 所有者ベース判定 ===
# kawaz 自己所有 owner 一覧 (= 個人 OSS 本体 + 個人面 overlay。全部 owner=kawaz)
case "$owner" in
  kawaz) ;;  # guard 対象、続行
  *) exit 0 ;;  # 第三者 / 業務用 owner → 通す
esac

HINT_FILE="$(cd "$(dirname "$0")" && pwd)/gh-issue-redirect-hint.md"

cat >&2 <<EOF
BLOCK: \`gh issue create\` toward $owner/$name は直接実行できません。

kawaz 自己所有リポでは GitHub Issues を使わず、リポ内 \`docs/issue/<slug>.md\` で
ローカル起票する運用です (= docs-knowledge-flow.md ルール)。

- 起票: \`docs/issue/\$(date +%Y-%m-%d)-<slug>.md\` を作成
- 解決時のフロー / DR / runbook との使い分けは下記参照:

  ${HINT_FILE}

どうしても GH Issue が必要な過渡期 (= claude-gh-monitor のように移行中、または
第三者起票と連動する場合) は、明示的に env flag を付けて再実行してください:

  CLAUDE_ALLOW_GH_ISSUE=1 gh issue create ...
EOF
exit 2
```

### regex に含めた alias の根拠

| alias | 含める? | 根拠 |
|---|---|---|
| `gh issue create` | ◯ | canonical (`gh` の正規サブコマンド) |
| `gh issue new` | ◯ | 他の多くの CLI が `new` を使うため LLM が類推して打ちがち |
| `gh issue open` | ◯ | GitHub UI の「Open issue」表記に LLM が引っ張られる可能性 |
| `gh issue add` | × | 観測例なし、false positive リスクが高い |
| `gh issue make` | × | 同上 |
| `gh issue file` | × | 同上 |

不採用の alias は false positive リスクの方が大きいため、運用後に観測例が出たら追加する方針。

### sketch の限界 (実装時に詰める)

- `gh api repos/.../issues` POST (REST 直叩き) は未対応。Claude が REST 直叩きする頻度は低いため、必要なら別 hook を追加する
- regex の false positive (heredoc やコメント内文字列での誤発火) は env flag で回避できる
- `--repo $REPO` 等の変数展開は過剰 block を避けるため通す側にフォールバックする
- 業務面 (`CLAUDE_CONFIG_DIR=~/.claude-emrd`) でも plugin が有効なら hook が走るが、`owner=kawaz` のケースは越境作業時のみと稀であり、走っても正しく動く

### 実装時の検討: トリガ判定を hook の `if` field に寄せられないか (2026-06-13 追記)

上記 sketch は「全 Bash で起動し、script 内で自前 regex パース (`gh ... issue (create|new|open)`) を行う」設計だが、PreToolUse hook の **`if` field** (`Bash(<glob>)`) を使うと、ランタイムが shell 構文を解析してサブコマンド単位で判定してくれる (先頭の `VAR=value` 除去や `$()` / backtick 内判定)。自前 regex の取りこぼしや誤爆を減らせる可能性がある (push-guard でも同じ検討を `kawaz/claude-push-guard` の `docs/issue/2026-06-13-bash-if-matcher-for-trigger.md` に起票済み)。

ただし採否は実装時に一次資料で裏取りしてから決める:

- `if` の `Bash(...)` はコマンド名止まりパターン (`Bash(gh *)`) なら厳密判定だが、深いパターン (`Bash(gh issue create*)`) は `$()` / `$VAR` / パース不能で **fail-open (過剰発火)** する。guard では安全側だが「`if` だけで完璧」とは置けない
- 本 guard はマッチ後に repo owner 抽出・block 可否判定・文面生成も行うため、`if` は **第 1 段フィルタ** 止まりで script 側パースは残る公算が大きい
- 一次資料: `kawaz/claude-plugin-reference` の `reference/hooks.md` §3「`if` field」(実機検証済マトリクス)

## settings.json への登録 (plugin 導入後)

push-guard と同じパターンで `~/.claude-personal/settings.json` に追加する:

```jsonc
{
  "enabledPlugins": {
    // ... 既存 ...
    "gh-issue-guard@gh-issue-guard": true
  },
  "extraKnownMarketplaces": {
    // ... 既存 ...
    "gh-issue-guard": {
      "source": { "source": "github", "repo": "kawaz/claude-gh-issue-guard" }
    }
  }
}
```

`update-config` skill 経由で投入する想定。

## 既存 rule / plugin との関係

- `docs-knowledge-flow.md`: `docs/issue/<file>.md` の **解決時フロー** を規定。本 hook は **入口を強制** する
- `push-workflow.md`: push 時の品質ゲートと同じ「違反は仕組みで止める」思想
- `release-flow-awareness.md`: tag / release を Claude が打たないのと同じ「自動化に任せる」思想
- `account-isolation.md` (overlay 経由、emrd): owner 判定で `kawaz` 自己所有のみ block し、業務用 owner は通す
- `git-repo-management.md`: `kawaz` (public OSS) と業務用 owner (private) の所有者区別と整合する
- **`claude-push-guard` (兄弟 plugin)**: 本 guard の構成テンプレートであり、同じ marketplace パターンを採用

## Decision points (確定 / 未確定)

### 確定 (2026-06-02 kawaz 承認)

1. **guard 強度**: 候補 **A + C** (hard block + env flag 突破) で進める
2. **guard 対象 owner**: `kawaz` のみで足りる (overlay 系もすべて `owner=kawaz`)
3. **業務用アカウントの扱い**: guard 対象外 (業務面での GH Issues 利用は慣習通り)
4. **過渡期リポ (`claude-gh-monitor` 等)**: 個別特例は設けず、env flag で都度突破する
5. **hook 設置場所**: **push-guard と同じ独立 plugin リポ方式** とする (新規 `kawaz/claude-gh-issue-guard` を作成し、`claude-rules-personal/` 直配置は不採用)
   - 理由: 既存 hook 系 plugin (push-guard / force-bun / force-uv / bash-safety / claude-rules-source-guard) はすべて plugin リポ化されており一貫性がある
   - rule リポに直置きすると `settings.json` の手書きが必要になり、auto-update も効かない
6. **regex の alias 範囲**: `create | new | open` の 3 種を含めて LLM の揺れを吸収する (`add / make / file` は不採用)

### 未確定 (kawaz の手で実施)

7. **rename タイミング**: kawaz が plugin リポ作成・実装後、本 draft の `.draft-` prefix を外して `for-me/rules/gh-issue-kawaz-repo-guard.md` として land する。本 agent は draft 状態のまま commit する。

## 次のアクション (実装フェーズ)

1. `kawaz/claude-gh-issue-guard` を新規 public リポとして作成 (`git-repo-management.md` 規約に準拠)
   - LICENSE: MIT, Yoshiaki Kawazu (@kawaz)
   - push-guard の `Taskfile.pkl` / `README.md` / `tests/` 構成をコピーして肉付けする
2. `hooks/gh-issue-guard.sh` 実装 + `tests/gh-issue-guard.test.sh` で push-guard と同じ流儀の bats 風テストを書く
3. `update-config` skill で `~/.claude-personal/settings.json` に marketplace + enabledPlugins を追加する
4. 数日運用して false positive / 過剰 block を観察し、必要なら regex を調整する
5. 問題なければ本 draft の `.draft-` を外して `gh-issue-kawaz-repo-guard.md` として land する
