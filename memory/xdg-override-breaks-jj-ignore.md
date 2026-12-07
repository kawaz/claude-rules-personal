# `XDG_CONFIG_HOME` を上書きしたシェルで `jj` を実行すると ignore 対象が取り込まれる

実験用に `XDG_CONFIG_HOME` を一時ディレクトリへ向けたシェルのまま `jj status` 等を実行すると、`jj` がグローバル ignore 設定 (`$XDG_CONFIG_HOME/git/ignore`) と user config を読めず、普段 ignore されるファイル (`.claude/settings.local.json`, `*.local.code-workspace`, `.playwright-cli/` 等) を作業コピーへ自動 snapshot して track してしまう。読み取りだけのつもりで叩いた `jj status` 1 回でも起きる (出力に `Per-repo config not found. Generating an empty one` が出ていればこの状態)。

- **予防**: `XDG_*` の上書きはシェルに export せず、対象コマンドの起動時だけ付ける (`env XDG_CONFIG_HOME=<dir> <cmd>`)。worker への委譲プロンプトにも「`XDG_*` を上書きしたシェルで `jj` / `git` を実行しない」と明記する
- **戻し方**: 通常環境で `jj file untrack <path>...` (ディレクトリ指定可) を実行する。ディスク上のファイルは残り、ignore が効くため以後は取り込まれない (`jj op restore` は他の作業 snapshot まで巻き戻すため使わない)
- **確認**: パス指定 commit を使っていれば取り込まれたファイルは commit に入らず作業コピーの change に残るだけ。`jj file list -r <rev> | grep <path>` で確認できる
