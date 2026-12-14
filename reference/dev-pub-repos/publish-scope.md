# 公開対象の範囲と文書の配置

`<name>-dev` (private) から `<name>` (public) へ反映する対象の範囲と、公開前提の執筆・配置ルール。リポジトリ分割の前提は [repo-split](repo-split.md)、反映・検査ツールは [publish-tooling](publish-tooling.md) を参照する。

```mermaid
flowchart LR
    subgraph Pub["公開側 (許可リストに記載)"]
        direction TB
        PubDocs["README / docs/DESIGN 等 / decisions/ / findings/ / runbooks/"]
        PubCode["公開コード・コメント"]
    end
    subgraph Priv["非公開側 (許可リスト外)"]
        direction TB
        PrivDocs["*-private/ / issue/ / journal/ / QUESTIONS.md"]
        PrivPoC["非公開 PoC"]
    end
    Priv -->|"参照 OK"| Pub
    Pub -.->|"参照禁止"| Priv
```

## 基本原則

- **許可リストに記載したものだけ公開する**: リスト外のファイル (`issue/`・`journal/`・`*-private/`・新設ディレクトリ等) は公開されない。記載漏れは安全側 (非公開) に倒れる
- **公開側から非公開側を参照しない**: パスやファイル名の明記、相対リンク、日付で issue を指す表現、質問番号やレビュー指摘番号の記載を含めて禁止する。逆方向 (非公開 → 公開) の参照は自由。非公開側への参照を外すと読めなくなる文書は非公開側に置く
- **反映時に内容を変換しない**: 公開対象は開発版の段階から公開品質で書き、lint で確認する
- **公開成果物としてサニタイズする**: `sanitize-work-identifiers` rule と `sanitize-local-paths` rule を適用する。加えて、個人環境のツール・構成名 (通知ツール・reverse proxy・tailnet・公開ホスト名・自身の他プロダクト名) を書かない
- **自宅・家族などの固有名詞は設定値にする**: 部屋・機器・家族の呼び名は文書やコードに直書きせず、利用者ごとの設定値として設計する

## `docs/` の配置ルール

既存の `docs/` 構造 (reference の `docs-authoring/docs-layout`) を土台とし、非公開文書は種別ディレクトリの隣に `-private` を付けたディレクトリへ置く。

```text
docs/
  decisions/            # 公開
  decisions-private/    # 非公開
  findings/             # 公開
  findings-private/     # 非公開
  runbooks/             # 公開
  runbooks-private/     # 非公開
```

- `-private` ディレクトリは必要な種別だけに作る
- 1 つの文書は公開側か `-private` 側のどちらか一方にだけ置き、同名ファイルを両方に置かない。公開できるようになったら `-private` から公開側へ移動する
- 過渡的に両方に置きたい時期がある場合のみ、`-private` 側のファイルに下書きと分かる接尾辞を付ける
- 採番 (DR 番号等) は公開側と `-private` 側にまたがる 1 系列にする。公開側で番号が飛んでも気にしない

## 種別ごとの扱い

| 種別 | 公開 | 配置・方針 |
|---|---|---|
| DR | 原則公開 | 基本は `decisions/`。公開できないものだけ `decisions-private/` に置く |
| findings | 件ごとに判断 | 調査 1 件 (1 ファイル) 単位で `findings/` と `findings-private/` を使い分ける |
| runbook | 用途で分離 | 利用者向け手順は `runbooks/`、開発者自身の運用手順は `runbooks-private/` に置く |
| issue・journal | 非公開 | 既存ディレクトリ名のまま運用する (非公開側なので `-private` は付けない)。公開用の issue 置き場は作らない |
| `docs/QUESTIONS.md` | 非公開 | 開発版のみに置く |
| `docs/` 直下の標準文書 (`DESIGN`・`STRUCTURE`・`ROADMAP`・`MANUAL`) | 公開 | 公開前提で書く。標準外の内部メモは直下に置かず `-private` ディレクトリに置く |
| リポジトリ直下 (`README`・`CHANGELOG`・`LICENSE`) | 公開 | 公開前提で書く |
| `docs/` 外の利用者向け文書 (例: `sockat` の `pages/`) | 公開 | 最初から公開対象として許可リストに載せる |
| コード | 対象のみ公開 | 許可リストに載せたコードはコメントも公開されるため、コメントから非公開文書を参照しない |

## 公開前提で書き始める時期

プロダクト規模で決める。

- 早期に公開できそうなものは、最初から公開前提で書く
- 公開まで時間がかかる大きなものは、開発中は制約を気にせず書き、公開前に開発版側でまとめて整えてから許可リストへ載せる (反映時の変換は行わない)

## PoC

- PoC は原則として公開しない。技術的価値があるものだけ、`docs/` 配下等に置き場を設けて公開する
- 非公開の PoC を根拠とする findings は、結果そのものを `findings/` 側に記載し、PoC を参照しない

## リポジトリごとの裁量

- 反映の粒度 (リリースごとに 1 commit にまとめるか等。[repo-split](repo-split.md))
- 開発版と公開版の識別子・config・state・runtime の具体的な分け方 (分離自体は必須。[repo-split](repo-split.md))
- PoC 用の識別子を設けるか
- 同一マシン上で開発版と公開版を同時実行したときの扱い
- 未修正の弱点に関する記述をいつ公開するか
- `AGENTS.md` / `CLAUDE.md` の類を置くか: 中身が必要かで判断する (`docs/` に把握用文書があれば作業者は自分で読める)。不要なら削除し、残すなら非公開側に置く
