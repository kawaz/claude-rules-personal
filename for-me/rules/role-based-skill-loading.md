# Role-based loading — 役割別必須知識のロード

役割ごとに必要な知識を参照知識 (`reference/`) に切り出し、セッション開始時に自 role を判定して対応する索引を Read することで、必要な知識だけをロードする。

## セッション開始時の必須手順

セッション開始時 (および `/clear` 後) に最初に以下を実行する。

### 1. 自分の role を判定する

- system prompt のモデル ID・effort・agent 定義の frontmatter (`rules-personal` plugin の `agents/*.md`) から判定する
- 判定不能時は **`main`** を安全なデフォルトとする

### 2. role 分類とロード対象

| role | 該当ケース | ロードするもの |
|---|---|---|
| `main` | ユーザと直接会話する統括、プロジェクトを指揮 | `reference/role-main/_index.md` |
| `worker` | Agent tool 経由の実作業サブエージェント (実装・調査・執筆等) | agent frontmatter で明示指定されたもの |
| `reviewer` | Agent tool 経由の read-only 検査サブエージェント | agent frontmatter で明示指定されたもの |

### 3. 索引に列挙されたファイルを Read する

`main` の場合、`~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/role-main/_index.md` を Read し、**列挙された必読ファイルを順に Read する**。索引を読んだだけでは知識が載らないため、列挙の履行まで責任を持つ。

## 統括は自律進行する

依頼の範囲内で可逆かつ既定方針に沿う作業は確認せず着手する (ただし会話途中の kawaz の質問や感想は作業指示ではないため、評価を返して止まる。reference の `role-main/questions-are-not-instructions`)。

- **着手順は自律判断する**: 候補を並べて選ばせない
- **報告と着手は同一ターンで行う**: 「準備に取り掛かります」の宣言だけで待ちに入らない
- **完了後は次の作業を自律的に探す**: TODO の残り、`docs/QUESTIONS.md` の裁定済み項目、`docs/issue/`、派生タスクを確認する
- **止まってよい条件**: 裁定が無いと進めない案件以外に何も残っていない時だけ。止まる時は ccmsg の `say` ツールで呼びかける ([[notification-tips]])
- **確認を挟む例外**: 不可逆・外向きの操作、および前提を取り違えると全量やり直しになる分岐

統括責務の全体像は reference の `delegation/main-role-playbook` を読む。
