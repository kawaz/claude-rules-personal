# 越境作業の SSH 認証 / commit signing 切替

別環境 (`CLAUDE_CONFIG_DIR=~/.claude-X` で起動中のセッションから、別環境 Y のリポ) で push や commit signing を伴う操作を行う手順。**SSH 系の認証には 2 経路あり、切替の仕組みが異なる**。

環境分離の概念 (`~/.claude` の通常ファイル化、環境ごとの `CLAUDE_CONFIG_DIR`、越境操作の一般形) は [[claude-config-dir-isolation]] を参照する。

```mermaid
flowchart LR
    OP["越境リポでの操作"] --> A["経路 A: git push / jj git fetch (ssh コマンド)"]
    OP --> B["経路 B: commit signing (ssh-keygen -Y sign)"]
    A --> A1["~/.ssh/config の Match exec が cwd / remote を判定"]
    A1 --> A2["IdentityAgent 自動切替 (SSH_AUTH_SOCK は無視)"]
    B --> B1["~/.ssh/config を見ない"]
    B1 --> B2["SSH_AUTH_SOCK の agent と直接通信 (手動切替 or signing.key override が必要)"]
```

## 越境の基本形

```bash
# 環境 Y のリポで実行すると以下が切り替わる:
#   - direnv exec . が .envrc を適用し環境変数 (GH_CONFIG_DIR 等) を切替 (非対話 shell では必須)
#   - ~/.ssh/config の Match exec 句が cwd / git remote を判定して IdentityAgent を切替
# サブシェル (( ... )) で囲み、cwd や環境変数を元セッションへ残さない
(cd /path/to/env-Y/<repo> && direnv exec . <command>)
```

ただし **commit signing (経路 B) は `cd` だけでは切り替わらない** (後述)。

## 経路 A: `ssh` コマンド経由 (`git push` / `git fetch` 等)

`~/.ssh/config` の `Host` / `Match` 句が効く。`IdentityAgent` が指定されていれば `SSH_AUTH_SOCK` 環境変数は**無視される**。

```sshconfig
# ~/.ssh/config 抜粋
Match exec "pwd | grep -qE 'github.com/(env-Y-account)' || git remote get-url origin 2>/dev/null | grep -qE 'github.com[/:](env-Y-org|env-Y-account)/'"
  IdentityAgent ~/.ssh/agent-env-Y.sock

Host *
  IdentityAgent ~/.ssh/agent-default.sock  # 個人面用
```

このため `/path/to/env-Y/<repo>` へ `cd` した状態 (ssh コマンドの cwd が変わった状態) で実行すれば、`Match exec` により `IdentityAgent` が動的に切り替わる。経路 A のために `SSH_AUTH_SOCK` を export する必要はない (`~/.ssh/config` が優先されるため無意味)。

## 経路 B: `ssh-keygen -Y sign` 経由 (jj / git の commit signing)

**`~/.ssh/config` を参照せず、`SSH_AUTH_SOCK` 環境変数が指す ssh-agent と直接通信する**。`Match exec` は発動しないため、cwd を変えただけでは署名鍵は切り替わらない。

```text
# 失敗例: SSH_AUTH_SOCK=agent-A (鍵 A) のセッションで、
# signing.key = 鍵 B (kawaz 個人鍵) を要求した場合
Internal error: Could not write object of type commit
Caused by: Signing error / SSH sign failed
  No private key found for "/var/folders/.../jj-signing-key-..."
```

### 対策

越境作業で署名を伴う操作 (`jj git push`、`git commit -S` 等) を行う時は、**`SSH_AUTH_SOCK` を一時的に対象環境の agent へ切り替える**か、`signing.key` を repo-local で上書きする。

```bash
# 案 1: SSH_AUTH_SOCK を一時切替 (signing.key は global 設定を尊重)
SSH_AUTH_SOCK=~/.ssh/agent-env-Y.sock jj git push

# 案 2: repo-local で signing.key を対象 agent の公開鍵に固定
cd /path/to/env-Y/<repo>
SSH_AUTH_SOCK=~/.ssh/agent-env-Y.sock jj config set --repo signing.key "$(SSH_AUTH_SOCK=~/.ssh/agent-env-Y.sock ssh-add -L | head -1 | awk '{print $1, $2}')"
```

- **デフォルト環境 (個人面) のリポは `signing.key` を上書きしない** (global config の `signing.key` がそのまま使われ、対応する鍵は default agent が持つ)。
- **別アカウント鍵で署名すべきリポ**で global `signing.key` が個人鍵を指している場合は、初回に repo-local の上書きを行う。

## その他の注意点

- **Claude Code セッション自体の `CLAUDE_CONFIG_DIR` は変わらない** (起動時固定)。越境作業中もセッションの rules / settings / memory は元環境のものを参照する。
- **memory は越境しない**: 各環境の `$CLAUDE_CONFIG_DIR/projects/.../memory/` は別々に管理される。
- **rules は越境する**: 概念 rule (`claude-config-dir-isolation`) は `for-all/rules/` にあり、全環境 (personal / emrd 等) の `rules/for-all-from-personal/` へ symlink で注入されている。
- 各環境固有の越境手順 (emrd での gh トークン・SSH 鍵・`signing.key` の具体指定など) は、当該 overlay の `for-all/rules/` を参照する。
