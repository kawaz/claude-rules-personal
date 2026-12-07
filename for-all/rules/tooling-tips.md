# ツール利用の tips

## Bash: 別ディレクトリでのコマンド実行

cwd 内のコマンドには `cd` も `direnv exec` も付けない (direnv は起動時に適用済み)。別ディレクトリへ出て実行する時は、行き先を支配する `.envrc` が現在セッションと同一かで使い分ける。

- **同じ `.envrc` 配下** (同 owner の隣のリポジトリ等): `(cd /path/to/dir && command args...)`。`direnv exec` は付けない (環境は同一であり、付けると auto mode classifier に止められる場合がある)
- **異なる `.envrc` 配下** (別面・別アカウントのリポジトリ、または独自の `.envrc` を持つディレクトリ): `(cd /path/to/dir && direnv exec . command args...)`。`cd` だけだと別アカウント鍵のまま push する事故、`direnv exec` だけだと呼び出し元 cwd の状態を見てしまう事故が起きる

`git -C dir` は cwd と env が揃わないため避ける。direnv 未 allow のディレクトリでは勝手に `direnv allow` せず指示を仰ぐ。見分け方と注意点の詳細は reference の `direnv-exec-cwd` ([[knowledge-guide]] のパス) を読む。
