# 参照知識の置き場と書き先

実行資源を伴わない読むだけの知識は 3 層に平置きする。索引は統括が起動時に読み込み、本文は必要時に該当ファイルだけ Read する。

| 層 | パス | 役割 |
|---|---|---|
| reference | `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/reference/` | 公開可能な体系知識 (public git) |
| memory | `~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/memory/` | rule 化するほど一般化していないが別プロジェクトでも効く横断メモ |
| privacy | `~/.local/share/repos/github.com/kawaz/privacy-personal/main/` (`reference/` + `memory/`、同構造) | 個人情報系 (本人の表記・アカウント名・連絡先、private git)。業務面は各 overlay の rule が案内する `privacy-<面>` リポジトリ |

索引はどの層・リポジトリでも `reference/_index.md` と `memory/_index.md` に置く。書き先の判定・分割・索引更新・commit 手順の正本は reference の `rules-authoring` を読む。
