# 言語ポリシーと翻訳ペア運用

OSS (公開リポジトリ) では、以下の**必須対象**を日本語原本 + 英語翻訳のペアで運用する:

- `README.md` (英訳) + `README-ja.md` (原本)
- `docs/DESIGN.md` (英訳) + `docs/DESIGN-ja.md` (原本)
- `docs/MANUAL.md` (英訳) + `docs/MANUAL-ja.md` (原本) — 作成する場合

その他 (`docs/` 配下のサブディレクトリすべて: DR / research / findings / journal / knowledge / runbooks / issue / design) は**日本語のみ**とし、kawaz 自身の読みやすさを優先する。

## 開発フロー (英語版の更新タイミング)

ローカル作業中は英語版の翻訳を行わない (コンテキストの無駄を防ぐ)。**push 時ガードで更新漏れを防ぐ**:

```mermaid
flowchart LR
    EDIT["*-ja.md を編集・commit"] --> PUSH["just push"]
    PUSH --> GATE["check-outdated-translations (bump-semver vcs outdated)"]
    GATE -->|英訳が最新| OK["push 実行"]
    GATE -->|日本語版の方が新しい| ERR["エラーで停止"]
    ERR --> TRANS["英語版 *.md を翻訳更新・commit"]
    TRANS --> PUSH
```

1. ローカル作業中は `*-ja.md` のみ編集する。
2. `just push` 実行時に `check-outdated-translations` (justfile recipe) が「英語版 (`*.md`) が日本語版 (`*-ja.md`) より古い」状態を検出してエラー終了する。
3. その時点で英語版を翻訳更新・commit し、push を再試行する。

## 相互リンクの書式

タイトル直下に `>` blockquote で配置する (末尾だと存在に気付きにくいため)。リンク先は**同じディレクトリ内の対応ファイル** (`README` ↔ `README-ja`、`DESIGN` ↔ `DESIGN-ja`、`MANUAL` ↔ `MANUAL-ja`)。

各テンプレート (`~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/docs-authoring/templates/README{,-ja}.template.md` 等) の冒頭に埋め込み済みのため、テンプレートから作れば意識不要。手書きで新規作成する場合の書式 (`{NAME}` は `README` / `DESIGN` / `MANUAL`):

- 英語版 (`{NAME}.md`):
  ```markdown
  # Title

  > English | [日本語](./{NAME}-ja.md)
  ```
- 日本語版 (`{NAME}-ja.md`):
  ```markdown
  # Title

  > [English](./{NAME}.md) | 日本語
  ```

## 実装

翻訳ペアの検証は `bump-semver vcs outdated` を justfile recipe (例: `check-outdated-translations`) として組み込み、`push` recipe の依存に置く。

- **内容の変更は `*-ja.md` に入れ** (kawaz 慣習)、同 basename の `*.md` (en) はそこから翻訳して更新する。glob + proxy 規則で 1:1 に対応する。
- `*-ja.md` の最終 commit が `*.md` の最終 commit より新しければ翻訳遅れ (lag) として検出し、失敗させる。
- timestamp は **jj/git log** から取得する (`stat` の mtime は jj workspace 切替で揺れるため使わない)。
- 未コミット状態で timestamp 比較しても意味がないため、`ensure-clean` を依存に挟む。
- 冒頭 5 行の相互リンク存在チェックを併用したいリポジトリでは別 recipe を立てる。

詳細は **`kawaz/bump-semver` の `justfile`** (`check-outdated-translations` recipe) と `bump-semver vcs outdated --help` を参照。
