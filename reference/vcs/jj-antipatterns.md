# jj で AI がハマりやすいアンチパターン

## 読み取りスキャンに `--ignore-working-copy` を付け忘れる

`jj -R <repo> log` / `st` / `workspace list` は、**読み取りのつもりでも working copy のスナップショットを発生させる** (jj の通常仕様)。複数リポを一括スキャンすると各リポの `default` workspace が勝手にスナップショットされ、ビルド生成物などが working copy コミットへ取り込まれる (実測 2026-08-21: 一括スキャン中に別リポの `target/` 配下をスナップショットしかけ、巨大ファイルだけ size ガードで拒否された)。

```bash
# Bad — 観測のつもりで対象リポの状態を変えてしまう
jj -R /path/to/repo log -r '...'

# Good — スナップショットを発生させない
jj -R /path/to/repo --ignore-working-copy log -r '...'
```

調査・棚卸し・監視スクリプトなど「対象を変えない」はずの jj 呼び出しにはすべて `--ignore-working-copy` を付ける。

## `restore` / `revert` を多用する

git の癖で `jj restore` や revert 的な操作をしがちだが、jj では `new` + `rebase` / `split` で履歴を組み替える方が自然で安全。

## 複数エージェントが同じワークスペースへ書き込む

並列エージェントは必ず別ワークスペース (別プロセス推奨) で作業させる。同じ working copy を同時に触ると conflict や意図しないスナップショットが起きる。外側から作業中の ws へ安全に change を送り込む手順は reference の `vcs/jj-restructure` を参照する。

## マージコミットを急いで作る

独立した作業を無理にマージコミットでまとめない。bookmark で管理し、必要な時に合流すればよい (不要になったマージは `abandon` で消せる)。

## jj 管理リポジトリで `git` コマンドを混用する

jj 管理リポジトリでは `git` コマンドを使わない (jj が管理する状態と不整合が起きる)。**`jj-guard`** フックが jj 管理リポジトリでの `git` コマンド実行をブロックし、jj での代替を促す。

## パス指定なしの `jj commit` / `jj split`

他セッションの未認識変更を巻き込む禁則。詳細と予防策は reference の `vcs/jj-commit-basics` を参照する。

## `jj describe` だけ実行して終わる

`@` に説明文を付けるだけで新しい空の `@` が作られず、「コミットしたつもり」事故になる。詳細は reference の `vcs/jj-commit-basics` を参照する。
