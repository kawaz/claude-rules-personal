# 別ディレクトリでコマンドを実行する形 (cd と direnv exec)

kawaz 環境では、プロジェクトごとに `.envrc` で環境変数 (`SSH_AUTH_SOCK` / `GH_CONFIG_DIR` / `CLAUDE_CONFIG_DIR` などの認証境界) を切り替えている。

セッション起動時の cwd には direnv がすでに適用されている (Claude 自身が direnv の効いた shell から起動されるため)。**cwd 内 (プロジェクトルート) で実行するコマンドには `cd` も `direnv exec` も付けない**。別ディレクトリで実行する場合は、移動先に適用される `.envrc` が現在のセッションと同じかどうかで形を変える。

## 実行形の選び方

```mermaid
flowchart TD
    A["実行先ディレクトリ"] --> B{"現在の cwd 内か?"}
    B -- "はい" --> C["そのまま実行: command"]
    B -- "いいえ" --> D{"移動先と cwd の最寄り .envrc は同じか?"}
    D -- "同じ (または direnv 管理外)" --> E["(cd /path/to/dir && command)"]
    D -- "異なる (別アカウント・独自 .envrc)" --> F["(cd /path/to/dir && direnv exec . command)"]
```

| 移動先 | 実行形 |
|---|---|
| 現在のセッションと同じ `.envrc` 配下 (同じ owner の隣のリポなど) | `(cd /path/to/dir && command)` (`direnv exec` は付けない) |
| 異なる `.envrc` 配下 (別の面・別アカウント、またはリポ独自の `.envrc` あり) | `(cd /path/to/dir && direnv exec . command)` |

- `.envrc` は通常 owner ディレクトリ (`~/.local/share/repos/github.com/<owner>/.envrc`) に置かれており、同じ owner 配下のリポ同士は同じ環境になる。ただしリポ自身が `.envrc` を持つ場合は別扱いとする。
- 見分け方は、移動先から親方向へ辿って最初に見つかる `.envrc` が、cwd から辿ったものと同一ファイルかどうか。
- 同じ `.envrc` 配下で `direnv exec` を付けても環境は変わらないうえ、auto mode の classifier が `cd <dir> && direnv exec . <push 等>` を止めることがある (実例 2026-11-24: 隣のリポの `just push` は `direnv exec` を外した形で通過)。
- 異なる `.envrc` 配下では、Claude の Bash が非対話 shell のため `cd` だけでは direnv hook が発火せず、逆に `direnv exec` だけでは環境変数を注入するだけで cwd が変わらない。そのため両方を組み合わせる。

## 書き方の例

```bash
# Good — cwd 内 (direnv は起動時に適用済み)
just push

# 不要 — cwd 内なのに wrap している (動くが「常に wrap する」手癖になる)
(cd "$PWD" && direnv exec . just push)
direnv exec "$PWD" just push

# Good — 別ディレクトリだが同じ .envrc 配下 (同じ owner の隣のリポ)
(cd /path/to/sibling-repo && just push)

# Good — 別ディレクトリで異なる .envrc 配下 (env と cwd の両方を揃える)
(cd /path/to/dir && direnv exec . command args...)

# Bad — env は切り替わるが cwd が呼び出し元のまま (jj / git や相対パスが別リポを誤観測する)
direnv exec /path/to/dir command args...

# Bad — `--` は不要かつ有害 (direnv が `--` をコマンド名として解釈しエラーになる)
direnv exec /path/to/dir -- command args...

# 許容 — direnv 管理外のディレクトリ、または .envrc に依存しない操作
(cd /path/to/dir && command)

# Bad — subshell 化しない裸の cd (セッションの cwd が変わる)
cd /path/to/dir && command
```

## 異なる `.envrc` 配下へ出る時の注意点

- `cd` だけで `git push` すると `SSH_AUTH_SOCK` が切り替わらず、別アカウントの鍵のまま実行される。
- `direnv exec` だけで `jj` を実行すると、呼び出し元リポの `@` を誤観測する。
- `git -C dir push` も `direnv exec` を通らないため避ける。
- **別の面・別アカウントへの `git push` / `gh` / `ssh` を伴う越境操作は `direnv exec` が必須**。
- direnv 未 allow のディレクトリでは `direnv exec` がエラーになる。勝手に `direnv allow` せず、ユーザの指示を仰ぐ。

## プロジェクト固有の scripts は自分で direnv を当てる

特定プロジェクトの環境 (その `.envrc` の認証境界や環境変数) を前提に動くスクリプト (`scripts/` 配下の観測・運用スクリプトなど) は、呼び出し側に `(cd && direnv exec .)` を要求せず、冒頭で自身のディレクトリへ `cd` して `direnv exec` し直す。別の `.envrc` が効いた場所から呼ばれても正しい環境に揃う。

```bash
set -euo pipefail
if [[ -z ${APPLIED_MY_DIRENV:-} ]]; then
  real0=$(realpath "$0")
  cd "$(dirname "$real0")" && APPLIED_MY_DIRENV=1 exec direnv exec . "$real0" "$@"
fi
unset APPLIED_MY_DIRENV
```

- 再入防止の目印は自前の変数で持つ (`DIRENV_DIR` では「いずれかの `.envrc` が適用済み」しか分からず、別リポから呼ばれた時に当て直せない)。
- `exec` で親プロセスを置き換え、戻ってきた親が本体を二重実行しないようにする (`cd` の失敗は `set -e` で止まる)。
- 対象は「そのプロジェクトの環境で動くスクリプト」に限る。`~/bin/` に置く汎用スクリプトのように呼び出し元の環境で動くべきものには入れない。
