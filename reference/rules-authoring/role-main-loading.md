# ロードリストの規律 (role-main)

統括メインがセッション開始時に読むものは、2 段のロードリストで決まる。読む対象は各段の索引に載せたものだけで、増減する時はその索引を編集する。

```mermaid
flowchart LR
    Start["統括メイン起動"] --> S1["段 1: claude-rules-personal の role-main/_index.md"]
    S1 --> S2["段 2: 面の overlay リポの role-main/_index.md"]
    S1 -.-> Must1["必読を順に Read (reference / memory 索引含む)"]
    S2 -.-> Must2["面固有の必読を順に Read"]
    Start -.-> CWD["cwd の CLAUDE.md (ハーネス自動読込)"]
    Must1 --> Work["作業中: 必要時リストを発火語で引いて 1 ファイル Read"]
    Must2 --> Work
```

| 段 | 場所 | 内容 |
|---|---|---|
| 段 1 | claude-rules-personal の `reference/role-main/_index.md` | 面によらず共通 |
| 段 2 | 現在の面の overlay ルールリポの `reference/role-main/_index.md` | その面の業務知識 |

段 1 → 段 2 の順に辿る。プロジェクト固有の指示は cwd の `CLAUDE.md` に書く (ハーネスが自動で読み込むため、ロードリストには載せない)。段 2 の overlay のパスは、その面の rule が案内する (面の判別と越境は `claude-config-dir-isolation` rule)。

worker / reviewer role はこのリストを読まない。必要なものは agent 定義の frontmatter で明示指定する。

## 必読 / 必要時の 2 節構成

**全段の index を同じ 2 節構成で書く**。

- **必読** — 載っていないと事故るもの。セッション開始時に順に Read する
- **必要時に読む** — その作業に入ってから読めば足りるもの。エントリには参照知識と同じ発火語を付ける ([index-conventions](index-conventions.md))

索引 2 本 (`reference/_index.md` と `memory/_index.md`) は必読に置く。本文は必要時に該当する 1 ファイルだけ Read する。

## 必要時 → 必読への昇格

必要時側に置いたドキュメントについて、kawaz から「ちゃんと読まずに作業してる?」「それってやり方違わない?」「どっかにあったよね?」「決めた気がする」のようなシグナルが出たら、その対象が必要時リストにあるかを確認する。あれば **kawaz に確認したうえで必読へ移す** (「必要時に置いていたが読まずに事故ったので必読へ上げてよいか」と聞く)。kawaz が「まだ様子見」と言えば移さない。

昇格は必読側を太らせるため、上げたものが本当に毎セッション効くかを確認する。特定の作業でしか効かないものは、必要時に残したまま発火語を足す方が効く。読まれなかった原因は「リストに無い」より「発火語で引けない」ことが多い。
