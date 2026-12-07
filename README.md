# claude-rules-personal

kawaz の Claude Code 用ルール・スキル・参照知識を管理する **central リポジトリ**。複数の `claude-rules-*` overlay リポジトリを束ね、`just setup` で各 `CLAUDE_CONFIG_DIR` へ配備する。

```mermaid
flowchart LR
  subgraph Repos["リポジトリ群"]
    Central["claude-rules-personal (central)"]
    Overlay["claude-rules-* (overlay / private)"]
    Privacy["privacy-personal (private)"]
  end

  subgraph Deploy["配備・参照経路"]
    Rules["just rules-setup (symlink)"]
    Plugins["just plugins-setup (plugin install)"]
    Read["必要時に直接 Read"]
  end

  subgraph Homes["各 CLAUDE_CONFIG_DIR"]
    Personal["~/.claude-personal"]
    Work["~/.claude-work 等"]
    Bare["~/.claude-bare (plugin のみ)"]
  end

  Central --> Rules --> Personal
  Central --> Rules --> Work
  Overlay --> Rules --> Work
  Central --> Plugins --> Personal
  Central --> Plugins --> Work
  Central --> Plugins --> Bare
  Overlay --> Plugins --> Work
  Central -. "reference/ · memory/" .-> Read
  Privacy -. "個人情報系 (索引のみ central に写す)" .-> Read
```

## リポジトリ群の構成

ルール群は 1 つの central リポジトリと複数の overlay リポジトリで構成する。

| リポジトリ | 役割 | 専用環境 (`CLAUDE_CONFIG_DIR`) |
|---|---|---|
| **kawaz/claude-rules-personal** (本リポジトリ) | central。全 overlay を束ね、配備 recipe (`justfile` + `scripts/`) を持つ。環境一覧 `repos_mapping.local.json` は gitignore 対象で各マシンに配置 (雛形は `repos_mapping.example.json`) | `~/.claude-personal` |
| 業務用 overlay (private) | 業務面のルール差分 | 専用環境 |
| kawaz/claude-rules-zunsystem | zunsystem 識別子 overlay (private) | なし |
| 業務識別子 overlay (private) | 特定業務面の識別子差分 | なし |

運用上の原則:

- 配備 recipe は本リポジトリのみに置き、二重管理しない (`repos_mapping.local.json` は追跡しない)
- どの overlay を変更しても、反映は本リポジトリで `just setup` を実行する
- 設計判断・課題・運用手順などのドキュメントは本リポジトリの `docs/` に集約する

## ディレクトリ構成

### 各リポジトリ共通

- `for-all/rules/` — 全環境向けルール (全 `~/.claude*/rules/` に symlink 注入)
- `for-all/plugins.json` — 全環境に入れる Claude Code plugin の宣言 (`just plugins-setup` で install)
- `for-me/rules/` — その面の専用環境だけに注入するルール (`for-me` の "me" は「個人 vs 他者」ではなく、kawaz が持つ複数の面のうちその overlay の面を指す)
- `for-me/plugins.json` — その面の専用環境だけに入れる plugin の宣言。plugin の skill / agent description は全セッションの context に載るため、面固有の plugin はこちらに分離する
- `for-others/rules/` — 他環境から参照されるルール (固有名詞リスト等のサニタイズ規定)

### plugin としての配布 (`skills/`・`agents/`・`hooks/`)

skill・agent・hook はリポジトリ自体を Claude Code plugin (`.claude-plugin/plugin.json`) として配布する。各リポジトリの `for-all/plugins.json` に自リポジトリを宣言し、`just plugins-setup` で install する。

- **`skills/<slug>/`**: ユーザが `/名前` で起動する実行系だけを置く (Skill tool からは `<plugin名>:<slug>`、例: `rules-personal:eli5` で呼ぶ)。AI の自動起動を避けるユーザ専用 skill は frontmatter に `disable-model-invocation: true` を付け、本文は `reference/` の該当ファイルを読ませる 1〜2 行に留める
- **`agents/`**: サブエージェント定義
- **`hooks/`**: command hook (`*.sh`) と mod (`*.ts`、`hooks.json` の `modules`、`$.state` の型契約は `types/index.d.ts`)。`just test-hooks` で両方を検査する

### 参照知識とメモ (`reference/`・`memory/`)

読むだけの知識や手順書は skill にせず、本リポジトリ直下に「索引 (`_index.md`) と本文」の 2 段構成で平置きし、必要時だけ本文を Read する (分類と書き先の基準は `for-all/rules/rule-writing-guidelines.md` と `for-all/rules/knowledge-guide.md`)。

- `reference/` — 公開可能な体系知識 (索引: `reference/_index.md`)
- `memory/` — rule にするほど一般化していない横断メモ (索引: `memory/_index.md`)

個人情報系 (本人の表記・アカウント名・連絡先) は公開候補の本リポジトリではなく private リポジトリ `kawaz/privacy-personal` に同構造で置き、索引だけを `reference/_index.md` の「private 層」節へ写す。業務面限定の知識は各 overlay の `for-me/` に置く。

### personal リポジトリ固有

- `scripts/rules.sh` / `scripts/plugins.sh` — 配備スクリプト (`justfile` の recipe から呼び出す)
- `repos_mapping.local.json` — 全 overlay リポジトリと各 `home` (`CLAUDE_CONFIG_DIR`) の定義
- `docs/` — 課題 (`docs/issue/`)、調査結果 (`docs/findings/`, `docs/research/`)、運用手順 (`docs/runbooks/`) 等

## セットアップと配備

配備は `just` の recipe で行う。subject (`rules` / `plugins`) ごとに `<subject>-{setup,check,update}` があり、`setup` / `check` / `update` がそれらを束ねる。`home` 引数を省略すると `repos_mapping.local.json` に宣言された全面が対象になる。

```bash
just setup                        # 全面: rules の symlink 配備 + plugin の install
just check                        # 全面: 配備状態の検査 (変更しない)
just update                       # 全面: plugin の update
just rules-setup ~/.claude-<面>   # 指定した 1 面だけ配備
```

- `rules-setup` / `rules-check`: `for-*/rules/` を `$HOME_DIR/rules/` 配下へディレクトリ symlink し、dangling link を掃除する (`rules-check` はリンクの欠落・破損を検査)
- `plugins-setup` / `plugins-check`: `for-all/plugins.json` (全リポジトリ) と自面の `for-me/plugins.json` に宣言された plugin を `marketplace add` + `install` する。bare 面 (`~/.claude-bare`) には `repos_mapping.local.json` の `pluginOnlyHomes` に列挙した ccmsg のみを入れる (`plugins-check` は rules 面では不足のみ、bare 面では ccmsg 以外の混入も検査する)。宣言外に手動で入れた plugin や enable / disable 状態は変更しない

## サニタイズ

業務固有名詞は公開候補の本リポジトリには置かず、各 overlay リポジトリ (private) で管理する。共通サニタイズの仕組みは `for-all/rules/sanitize-work-identifiers.md` を参照。
