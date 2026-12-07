# ルール記述ガイドライン

rule・skill・参照知識 (`reference` / `memory` / `privacy`) を編集・新設・改廃する時は、先に reference の `rules-authoring` を読む (常時ロード / skill / 参照知識の分類、索引書式、構成と分割、移行手順)。

## 禁則 (読まずに踏むと事故る)

- **`.draft-` を `rules/` 配下に置かない**: 常時ロードされるため、下書きは `docs/issue/` に置く
- **`for-all/rules/` から `for-me/rules/` を wikilink で参照しない**: overlay 越境で dead link になる
- **自己参照しない**: 自ファイル内で `[[自分の slug]]` を参照しない
- **本文と索引を同じ変更で更新する**: 参照知識の `_index.md` と rules のフェーズ別 index の双方
- **行長を揃える改行をしない**: [[no-hard-wrap]]
- **HTML コメント `<!-- -->` を書かない**: [[no-md-html-comments]]

これらと「5KB 超 rule」「常時ロード合計予算」は `just lint-rules` が機械検査する (push の依存タスクで自動実行)。

## 「該当なし」「やらないこと」の明示基準

[[no-historical-noise]] の「除外リストを書かない」と、reference の `testing/test-coverage-checklist` の「該当なしを明示する」は文書種別で切り分ける。

- **網羅性の主張に価値がある文書** (テスト・検証記録・タスクのスコープアンカー): 漏れと意図的除外を区別するため「該当なし: 理由」「やらないこと」を明示する
- **恒常的に参照される文書** (rule・runbook・spec・trigger 定義): 包含側 (該当するもの) だけを書く ([[no-historical-noise]])
