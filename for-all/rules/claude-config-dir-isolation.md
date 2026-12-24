# `CLAUDE_CONFIG_DIR` 運用と `~/.claude` 汚染対策 (禁則)

Claude Code の親ディレクトリ走査による設定汚染を防ぐため、`CLAUDE_CONFIG_DIR` を常時明示指定して運用する。セッションの面 (personal / 業務面等) は起動時の `CLAUDE_CONFIG_DIR` で決まり、途中で変わらない。

面が分かれていても、すべて kawaz 個人のルールである。業務面のルールもチーム共有ではなく、作業場所に応じた差分を持つ個人ルールにすぎない。分離の目的は情報の越境防止であり、worker の扱い・VCS 手順など場所に依らない規約は全環境で共通とする。

## 禁則

- **`~/.claude` をディレクトリとして作らない**: `~/.claude` は汚染防止のため意図的に通常ファイルとして置いてある。`mkdir ~/.claude` やディレクトリとしての再作成は禁止。`~/.claude/foo` を作ろうとするツールを見つけたら、そのツールを修正するかオプションで無効化する
- **`~/.claude` を symlink にしない**: `~/.claude -> ~/.claude-personal` のように symlink を置くと、walk-up 探索でヒットし `$HOME` 配下全域へ個人ルールが意図せず読み込まれる
- **環境一覧を rule に複製しない**: 環境ごとの `CLAUDE_CONFIG_DIR` は `~/.zshrc` (個人面のデフォルト) と各 overlay の `.envrc` (direnv) で設定し、一覧は `repos_mapping.local.json` に書く

## 越境作業

別環境のリポジトリを触る場合は `(cd /path/to/env-Y/<repo> && direnv exec . <command>)` を基本形とする (`direnv exec` を付ける・付けないの使い分けは [[tooling-tips]])。rules は全環境に注入されるが、memory は越境しない。push や commit signing を伴う越境では認証経路が 2 つあるため、reference の `vcs/cross-env-ssh-signing` ([[knowledge-guide]] のパス) を読む。
