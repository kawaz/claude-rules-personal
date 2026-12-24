# kawaz `docs/` 構造標準

`kawaz/*` の各リポジトリで `docs/` 構成を揃えるためのルール。新規ファイル作成時は `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/docs-authoring/templates/` 配下のテンプレートを起点に使う。いつ何を書くかのタイミングは [knowledge-timing](knowledge-timing.md) を参照。

## 置き場所の選び方

```mermaid
flowchart TD
    Q0["誰が・何のために読む文書か?"]
    Q0 -->|エンドユーザ / リポ入口| U["リポ直下: README / CHANGELOG ・ docs/ 直下: MANUAL"]
    Q0 -->|現在の設計・構造・将来案| C["docs/ 直下 (大文字): DESIGN / STRUCTURE / ROADMAP ・ 詳細分割: docs/design/"]
    Q0 -->|設計判断の記録| DR["docs/decisions/DR-NNNN-title.md"]
    Q0 -->|運用・復旧手順| RB["docs/runbooks/topic.md"]
    Q0 -->|TODO・依頼・裁定待ち| T["タスク / 依頼: docs/issue/ ・ 裁定・確認待ち: docs/QUESTIONS.md"]
    Q0 -->|調査・日々の記録・長期知見| L["確定事実: findings/ ・ 深掘り: research/ ・ 生記録: journal/ ・ 長期知見: knowledge/"]
```

## 命名規則

- **リポジトリ直下に置く文書は `README{,-ja}.md` と任意の `CHANGELOG.md`**: Unix 慣例に従い、`LICENSE` も直下に置く。`CHANGELOG.md` は GitHub が直下のものを特別扱いし、版の見出しアンカーで外部から飛べるため直下に置く (無くてもよい)。
- **`docs/` 直下の文書は大文字 + `.md`**: `DESIGN.md`、`STRUCTURE.md`、`ROADMAP.md`、`MANUAL.md`。大文字にすることで小文字のサブディレクトリと視覚的に区別できる。
- **`docs/` 配下のサブディレクトリは小文字**: `decisions/`、`findings/`、`journal/`、`research/`、`knowledge/`、`runbooks/`、`issue/`、`design/`。
- **時系列記録のサブディレクトリ (`findings/`、`journal/`、`research/`、`knowledge/`、`issue/`) のファイル名は `YYYY-MM-DD-<slug>.md`**: ファイルが増えたときに気付きやすく、jj/git rebase で当てにならないタイムスタンプに頼らず済む。slug に内容があるため日付を付けても情報量は減らない。
  - 現在専用に保守する文書には日付を付けない: `decisions/DR-NNNN-title.md` (4 桁ゼロパディング)、`design/<topic>-<sub>.md` (ハイフン付き複合名)、`runbooks/<topic>.md` (手順は書いた日ではなく現在の正しさで読むため、日付があると鮮度を誤読させる)。
- **索引の名前は `docs/` 配下では `INDEX.md`**: `docs/` 直下の大文字文書の延長で「読むべき文書」を示す。reference / memory の索引は `_index.md` (`_` で本文でなく索引であることを示し `ls` 先頭に来る)。木ごとに由来が違うため混ぜず、揃えもしない (`docs/` 側の既存リポと `claude-local-issue` plugin が `INDEX.md` で通っているため)。

## ディレクトリ構造

```
README{,-ja}.md         ユーザ向けの最初の窓口 (リポジトリ直下、英訳必須)
CHANGELOG.md            版ごとの簡潔な変更点 (任意、Keep a Changelog の体裁、1 版 = 数行)
LICENSE                 MIT License (kawaz リポジトリの規約)
docs/
  DESIGN{,-ja}.md       現実装の説明 (ドメイン + アーキテクチャ、英訳必須)
  STRUCTURE.md          リポジトリの物理構造
  ROADMAP.md            将来検討項目
  MANUAL{,-ja}.md       エンドユーザ向けマニュアル (任意、英訳必須)
  decisions/            設計判断の記録 (DR)。する / しないの決定ごとに 1 本、理由込みで書く
    DR-NNNN-title.md    DR 本体 (4 桁ゼロパディング)
    INDEX.md            DR 一覧 (必須)
  research/<f>          中期テーマの深掘り (長文)。長文調査が出てきたら
  findings/<f>          単発調査の確定事実
  journal/<f>           日々の生記録 (ハマり所 → 解決策のペア、コマンド・設定値)。non-stop 作業が多いプロジェクトで特に有用
  knowledge/<f>         時系列依存しない長期ナレッジ (OS 挙動などストックしたい知見)
  runbooks/<topic>.md   運用・復旧手順 (運用フェーズに入ったら。現在専用に保守するため日付なし)
  issue/<f>             自リポ TODO + 他プロジェクトから受けた依頼/要望 (依頼受付窓口)
  design/<topic>.md     設計の付随詳細 (ハイフン付き複合名、日付なし、単一 DESIGN.md で収まらないとき)

# <f> = YYYY-MM-DD-<slug>.md
```

`guide` という単語は**避ける**。開発者向けかユーザ向けかが読み取れないため、エンドユーザ向けは `MANUAL.md`、開発者向けは `docs/` 直下のフラットなファイルで扱う。

## テンプレファイル一覧

新規ファイル作成時は `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/docs-authoring/templates/` 配下のテンプレートを起点にし、placeholder を実値に置換する。`docs/` 構造自体は言語非依存で全プロジェクト種別共通 (言語固有要素は `justfile` 等のビルド設定側で吸収する)。

以下のパスは `reference/docs-authoring/templates/` からの相対パス。

| 用途 | テンプレ |
|---|---|
| README ja (リポ直下) | `README-ja.template.md` |
| README en (リポ直下) | `README.template.md` |
| DESIGN ja | `DESIGN-ja.template.md` |
| DESIGN en | `DESIGN.template.md` |
| STRUCTURE | `STRUCTURE.template.md` |
| ROADMAP | `ROADMAP.template.md` |
| MANUAL ja | `MANUAL-ja.template.md` |
| MANUAL en | `MANUAL.template.md` |
| DR 本体 | `decisions/DR-NNNN-template.md` |
| DR INDEX | `decisions/INDEX.template.md` |
| DR archive INDEX | `decisions/archive/INDEX.template.md` |
| issue | `issue/YYYY-MM-DD-template.md` (`docs/issue/YYYY-MM-DD-<slug>.md` に写して書く。frontmatter の残りは `claude-local-issue` plugin が揃える) |
| journal | `journal/YYYY-MM-DD-template.md` |
| findings | `findings/YYYY-MM-DD-template.md` |
| runbooks (汎用) | `runbooks/topic-template.md` |
| runbooks (worktree 合流・push) | `runbooks/worktree-workflow.template.md` |
| research | `research/YYYY-MM-DD-template.md` |
| knowledge | `knowledge/YYYY-MM-DD-template.md` |
| design 付随詳細 | `design/topic-template.md` |
| QUESTIONS (裁定・確認待ち) | `QUESTIONS.template.md` (運用は [questions-registry](questions-registry.md)) |

テンプレート内の placeholder (`{PROJECT_NAME}`、`{タイトル}`、`YYYY-MM-DD`、`NNNN` 等) は実値に置換して配置する。`worktree-workflow.template.md` のように中身が確定済みのテンプレートは placeholder 置換がほぼ不要で、そのまま配置先の命名規則に合わせて置く。

## 各カテゴリの運用

### `decisions/`

- `INDEX.md` の表は `| DR | 状態 | 説明 |` の 3 列にする。状態欄は**絵文字とラベルだけ**とし、日付・Phase・裁定内訳は各 DR 本文の `Status:` 行に書く:
  - `💭 提案`: Decision が未裁定。**実装に着手しない** (本文の `Status: Proposed`)。
  - `✅ 実装済`: Decision の全部に実装エビデンスがある。
  - `🟡 部分実装`: 一部のみ実装済み。
  - `⬜ 未実装`: 裁定済み・設計のみ (着手してよい)。
  - `🚧 進行中`: 実装の途中。
  - `N/A`: 実装対象でない (命名・思想・プロセス等)。
  - `❌ 撤退`: 撤退判断済み。
  - `💭` と `⬜` の区別は「裁定済みかどうか」であり、記憶のない新規セッションが未裁定の提案を実装し始める事故を防ぐ。状態を変えるときは DR 本文の `Status:` 行と `INDEX.md` を同じ commit で更新する (実例: `kawaz/hyoui`)。
- `INDEX.md` には現役の DR だけを載せる。`archive/` や `research/` に移した DR は載せず、番号飛びを許容する。退避した DR は `archive/INDEX.md` に「番号 / 説明 / 置き換え先」の表でまとめ、現役の `INDEX.md` からはそこへの 1 行リンクだけを張る。
- 後続 DR に上書きされた DR は `Status: Superseded by DR-NNNN` を書いて `decisions/archive/` に退避する (番号とファイル名はそのまま移動)。複数の DR を続けて読まないと分からない状態は残さず、新しい 1 本に統合して古い方を退避する。
- DR が議論ログ・調査寄りに育って判断記録の体を成さなくなったら `research/YYYY-MM-DD-<slug>.md` に降格する。
- 現役の文書 (DESIGN / `src` の doc / 現役の DR) から `archive/` や `research/` に移した DR を番号で名指ししない。指すなら置き換え先の現役 DR を指す。「DR-A は DR-B を置き換えた」の類は経緯 (`no-historical-noise` rule) なので書かない。名指ししてよいのは archive 側の `Status:` 行と `archive/INDEX.md` だけ。

### `issue/`

- issue は `docs/issue/YYYY-MM-DD-<slug>.md` を Read / Write / Edit で直接読み書きする。**[claude-local-issue plugin](https://github.com/kawaz/claude-local-issue)** (mod 1 つ) がツール実行後に frontmatter の正規化、`INDEX.md` の生成、close した issue の `archive/` 移動を行う。本節は運用方針のみを扱い、frontmatter の欄・status・archive の機械的詳細は plugin の `README-ja.md` と DR-0006 を参照する。`INDEX.md` は手で編集しない。
- 用途は (a) 自リポの TODO、(b) **他プロジェクトから受けた依頼・要望** (自リポを依頼受付窓口として運用)、(c) **ゆるいメモ置き場・セッション跨ぎ議論記録**の 3 方向。
- **GitHub flow のような厳密な issue 管理ではなく、一段ゆるい運用**を想定する。今すぐ着手しない大きな改修アイデアのメモ、後回しにしたいタスク、別リポジトリへの非同期メッセージ、セッションを跨いで議論を追記して育てるメモとして使える。
- 起票の重さに幅を持たせてよい:
  - **small issue**: 数行のメモ・1 セッションで解決できるもの。過剰に構造化しない。
  - **large issue**: 設計検討を含む長文。複数セッションで議論を追記しながら成熟させる。
  - frontmatter は `title` / `status` / `category` / `created` が必要 (`created` と `title` はファイル名と見出しから補われる)。不足や不正値は plugin が補完・指摘する。
- **他プロジェクトへ依頼する場合は相手プロジェクトの `docs/issue/` に書く** (自リポに書くと相手が見つけられない)。書いたセッションが相手リポでパスを絞って commit する (push は相手リポの決まりに従う)。
- 想定する「相手プロジェクト」は kawaz 自身が管理するリポジトリに限定する。相手リポが `docs/issue/` 慣習を持っていない場合は、依頼自体を新ルール (`docs/issue/YYYY-MM-DD-<slug>.md`) で起票し、同時に「`docs/` 構造標準への移行依頼」を別 issue として相手リポに作成する。
- 解決した issue は frontmatter の `status` を `resolved` か `discarded` にして `close_reason` を書く。plugin が `docs/issue/archive/<file>.md` へ移動し、過去経緯は `rg '<語>' docs/issue/archive/` で参照できる。
- archive 移動の前に、内容に応じて `decisions/`、`runbooks/`、`journal/` に記録を残す ([knowledge-timing](knowledge-timing.md) を参照)。

### `journal/` と `findings/` の境界

- **journal**: 日々の生記録、ハマり所と解決策のペア、コマンド・設定値など、後日読み返して状況復元できる粒度。non-stop 作業直後の確認に膨大なチャットログより向く。
- **findings**: 単発調査の確定事実中心。検証の詳細と結論を残す。

## 配布物の付随ドキュメント

ランタイムが symlink で参照するドキュメント (データディレクトリ各階層に貼る README 等) は `docs/design/` 配下にソースを置き、ランタイムが `.docs/v<version>/` にコピー → `.docs/latest` symlink → 各階層 `README.md` symlink で参照する。

`/usr/share/doc/` のような OS 配布物スタイルは探されず見に行かれないため避ける。一方、データディレクトリ自身が `cd` / `ls` 動線で自己言及する形は推奨する。

## 既存リポのマイグレーション

既存リポジトリは**触ったついで**に揃える。一気に移行する必要はない。

ありがちな移行作業:

- `docs/` 直下のファイルを大文字化する (`design.md` → `DESIGN.md` 等)。
- リポジトリ直下にあった `DESIGN.md`、`STRUCTURE.md`、`ROADMAP.md`、`MANUAL.md` を `docs/` 配下へ移す (`README.md` だけ直下に残す)。
- DR を `dr-NNN-...md` (3 桁・小文字) から `DR-NNNN-title.md` (4 桁・大文字) に改名する。
- 旧位置 (`docs/dr-...md`、`docs/archives/dr-...md` 等) から `docs/decisions/` 配下へ移動する。
- `INDEX.md` を新設する。
- サブディレクトリ内のファイル名を `YYYY-MM-DD-<slug>.md` に揃える。
- `docs/layout/` のような単発ディレクトリは `docs/design/` 配下のハイフン付きファイルへ吸収する。

## 参考実装

- **kawaz/bump-semver**: `justfile` の **canonical**。task runner、翻訳 check (`check-outdated-translations`)、version bump gate (`check-version-bumped`)、push gate の基準実装。構造変更はまずここから直し、他リポは追従する。
- **kawaz/authsock-warden**: `docs/decisions/INDEX.md`、`docs/research/`、DR の書き方。
- **kawaz/kuu.mbt**: 50+ DR の運用、`decisions/archive/` への退避、`research/` への降格。
- **kawaz/zunsystem の業務リポジトリ**: `docs/journal/` 運用、`docs/todo/`、`docs/references/`。
- **kawaz/idea-storage**: `docs/issue/` 運用検討。
