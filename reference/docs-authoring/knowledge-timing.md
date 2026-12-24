# 知識保存フロー (いつ何を書くか)

構造定義 (どこに何を置くか) は [docs-layout](docs-layout.md) を参照。ここでは**いつ何を書くか**のタイミングと習慣を扱う。

issue ファイルの管理には **[claude-local-issue plugin](https://github.com/kawaz/claude-local-issue)** を使い、issue ファイルを直接読み書きすると plugin の mod が frontmatter の正規化、`INDEX.md` の生成、`archive/` への移動を行う。ここでは plugin が前提とする運用上の判断軸 (何をどこへ昇華するか) を定める。status / frontmatter / archive の機械的詳細は plugin 側の `README-ja.md` と DR-0006 を参照。

## issue 解決時のフロー

```mermaid
flowchart TD
    ISS["docs/issue/ (idea / open / wip / blocked)"] --> CHK["解決の性格を判定 (複数該当可)"]
    CHK -->|単純なコード修正のみ| CLOSE["status を resolved / discarded にして close_reason を書く"]
    CHK -->|設計判断あり| DR["docs/decisions/DR-NNNN に記録"]
    CHK -->|運用で再発しうる| RB["docs/runbooks/ に記録"]
    CHK -->|経緯・ハマり所あり| JN["docs/journal/ に記録"]
    DR --> CLOSE
    RB --> CLOSE
    JN --> CLOSE
    CLOSE --> ARC["plugin が docs/issue/archive/ へ移動"]
    JN -.->|同問題が再発| RB
```

`docs/issue/<file>.md` の解決は、**frontmatter の `status` を `resolved` か `discarded` にして `close_reason` を書く**ことで行う (plugin が `archive/` へ移動する)。close 前に、解決の性格に応じて以下へ記録を残す:

| 解決の性格 | 記録先 |
|---|---|
| 単純なコード修正のみ | 記録不要 (CHANGELOG / コミットメッセージで足りる) |
| 設計判断を伴う (構造変更、トレードオフ判断) | `docs/decisions/DR-NNNN-...md` |
| 運用上の再発可能性がある (手順化しておきたい) | `docs/runbooks/<topic>.md` |
| 経緯・試行錯誤・ハマり所を残したい | `docs/journal/YYYY-MM-DD-<slug>.md` |

複数該当する場合は複数に記録する。close 後の issue は `docs/issue/archive/` へ物理移動し、frontmatter の `close_reason` が残る。`INDEX.md` には載らないためメインコンテキストを圧迫せず、過去事例は `rg '<語>' docs/issue/archive/` で探せる。

## issue 運用の原則 (機械的処理は plugin に委譲)

- **frontmatter 正規化・`INDEX.md`・`archive/`** の機械的詳細は plugin に任せる (仕様は plugin の `README-ja.md` と DR-0006)。`INDEX.md` は手で編集しない。
- 仕掛中の issue は本文に `## TODO` チェックボックスを置いて進捗を可視化し、frontmatter の `status` を `wip` にする。
- `status` 値は plugin のスキーマで `idea` / `open` / `wip` / `blocked` / `resolved` / `discarded` に固定されている。状態遷移はユーザ意図なので、自由記述せず frontmatter の `status` を書き換えて明示する。
- 完了時は `status` を `resolved` か `discarded` にして `close_reason` を書くと、plugin が `archive/` へ移動する。

## 並列作業時の journal 習慣

AI エージェントが non-stop モードや複数タスクを並列で進める場合、チャットログは時系列で交錯して追いにくい。**作業内容ごとに slug 単位で journal を書く**ことで状況復元しやすくする。

作業の節目で `docs/journal/YYYY-MM-DD-<slug>.md` に以下を記録する:

- **ハマり所 → 解決策のペア**: 「X で詰まった、Y で解決」を明示する。
- **設定値・コマンド・変更点**: 後日コピペで再現できる粒度で残す。
- **議論の要点**: 結論だけでなく、その結論に至った経緯を残す。

`<slug>` は作業内容を表す短い名前を使う (例: `nitpick-strengthening`、`broadcast-id-introduction`、`docs-structure-finalization`)。

**並列作業時は slug ごとに別ファイルに分ける**。同じ日付に複数タスクが走っていても関心事ごとに整理され、後から「あの作業の話」を slug で引ける。

## DR (Decision Record) を立てるタイミング

設計判断を含む変更はその判断を DR で残す:

- 複数の選択肢から 1 つを選んだ (他を選ばなかった理由も含める)。
- 後方互換やコスト判断を上回る設計上の優位性で方針を決めた (`design-priority.md` ルールに該当する判断)。
- 過去の決定を覆す (`Superseded by DR-NNNN`)。

軽微なリファクタや単純な bug fix は DR 不要 (コミットメッセージで足りる)。

DR を立てる変更では、関連設計書 (`docs/DESIGN.md` 等) も同じ変更内で最新化する。不採用にした技術・選択肢は「なぜ使わないか」(API のスコープ差など) も DR に明記し、既存類似プロダクトを調査した場合はその結果も `research/` または `findings/` に残す (`research-documentation.md` 参照)。

DR の命名は `DR-NNNN-title.md` (4 桁)、一覧管理は `docs/decisions/INDEX.md`。詳細は [docs-layout](docs-layout.md) を参照。

## runbook を立てるタイミング

運用フェーズで再発しうる問題と対処手順は `docs/runbooks/<topic>.md` に残す。例:

- セットアップ時のハマり所と回避手順
- 障害時の切り分けと復旧コマンド
- 定期メンテナンス手順

journal で「同じ問題が複数回出てきた」と気づいたら runbook 化を検討する。journal が時系列の「物語」、runbook が手順の「整理済みレシピ」である。

## findings を立てるタイミング

単発調査の確定事実だけを残したい場合は `docs/findings/YYYY-MM-DD-title.md` に書く。journal が「経緯」中心、findings が「確定事実」中心と棲み分ける。

記録先と委譲の原則は `research-documentation` ルール、ファイル構成のテンプレートは reference の `findings-recording` に従う。
