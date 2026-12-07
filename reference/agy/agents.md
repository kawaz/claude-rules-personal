# agy の agent 定義・subagent・workflow

agy は会話内で作業を別 agent に委譲でき、独自の agent 定義も追加できる。

検証済みバージョン: 1.5.13〜1.5.15 (macOS、2026-11-21〜25)。「ドキュメント」は agy 同梱の `antigravity-guide` skill が参照する公式 docs (`antigravity.google/docs` の `subagents`、`customization-discovery`、`dynamic-workflows`、`cli/headless`) を指す。

## agent を定義する

配置場所 (ドキュメントより):

| スコープ | パス |
|---|---|
| プロジェクト | `.agents/agents/<名前>.md` または `.agents/agents/<名前>/agent.md`。作業ディレクトリ (および `--add-dir`) からリポジトリルートまで遡って探索 |
| ユーザ | `~/.gemini/config/agents/<名前>.md` または `~/.gemini/config/agents/<名前>/agent.md` |
| plugin | `<plugin ルート>/agents/<名前>.md` |

ファイルは YAML frontmatter とシステムプロンプト本文で構成する。

```markdown
---
name: sheller
description: Runs shell commands on request and reports the raw output.
tools:
  - run_command
  - view_file
  - list_dir
commandExecutionPolicy: auto
---

You run the shell commands the user asks for and report their raw output.
```

- frontmatter フィールド (ドキュメントより): `name`・`description` (必須)、`tools`、`mainAgent` (`--agent` で指定可能か。既定 true)、`subagent` (他 agent から呼べるか。既定 true)、`model` (`inherit` / `flash_lite` / `flash` / `pro`)、`commandExecutionPolicy` (`off` / `auto` / `eager` / `sandbox`)、`mcpServers`、`skills`、`plugins`、`inheritMcp`、`inheritCustomizations`
- `tools` を省略すると利用可能なツールが最小限 (`send_message, read_file, search_web, schedule, generate_image, manage_task`) に絞られ、全許可 (`--dangerously-skip-permissions`) で起動してもシェルを使えない。シェル実行やファイル編集をさせる場合は `tools` に `run_command` 等を明記する
- `tools` に `run_command` を含めても実行権限は別途必要。全許可なしでは `uname -s` でも拒否された
- 起動は `agy -p '…' --agent <名前>`。存在しない名前を指定すると `unknown agent` で終了する
- `agy agents` の一覧には作業ディレクトリ配置の定義が表示されなかったが、`--agent` で指定すれば利用できた

## 組み込み subagent

`research` (読み取り専用調査)、`browser` (ブラウザ操作)、`self` (自身の複製) が組み込まれている。会話内で `invoke_subagent` ツールから呼ぶもので、`--agent research` のように起動引数では指定できない (`unknown agent`)。

- 全許可で「research subagent に作業ディレクトリの一覧を作らせて」と依頼すると、subagent が実行され結果まで返った (約 40 秒)
- 全許可なしでは subagent は起動するものの、`-p` は結果を待たずに終了した (「終わったら知らせが来る」と返すのみ)

## workflow (`run_workflow`)

Python スクリプトで多数の agent を並列・段階実行し、結果を集約する機能 (ドキュメントの Dynamic Workflows)。スクリプト内の `agent(...)` は独立した会話として動作し、JSON Schema に沿った結果をスクリプトへ返す。`type_name` には組み込み agent 名または独自定義の agent 名を指定できる。

- 全許可で「alpha と beta を返す agent を 2 本並列に」と依頼すると、`['alpha', 'beta']` を集約して返した (Gemini で約 25 秒、Claude Sonnet で約 9 秒)
- 全許可なしでは `RunWorkflow` が拒否され会話が打ち切られる (応答は前置きの 1 行のみ、ログに `CancelCascadeInvocation`)

## その他のインターフェース

- `agy acp`: Agent Client Protocol (エディタからエージェントを操作する JSON-RPC) サーバ。標準入力へ `initialize` を送ると応答し、会話の保存・再開・一覧等の機能とログイン方式 4 種を返した。クライアント側は自前実装が必要
- `--remote-agent`: リモート環境で会話を実行する。`-p` とは併用不可 (`--remote-agent does not support --print yet`)
- `-i` / `--prompt-interactive`、`--remote-control`: 対話画面を開くオプション。非対話実行では使わない
