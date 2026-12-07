# jj の復旧と bookmark / push のハマりどころ

## bookmark は保険

- bookmark さえ付いていれば、そのコミットは失われない。
- 無理に `main` へマージせず、独立ブランチで育てて必要な時に合流すればよい。
- `jj abandon` しても bookmark 付きコミットは visible のまま残る。

## 最終手段: `jj op restore`

ツリーもワークスペースも崩れたら、`jj op log -s` で安全だった時点を探して `jj op restore <op>` で一発復元する。

```bash
jj op log -s                   # 操作履歴を確認 (-s でコンパクト表示)
jj op restore <きれいだった時点>  # 完全復元
```

`-s` を付けないと実行コマンドやスナップショットのファイル名が表示されず判別しにくいため、基本は `-s` 付きで読む。

## bookmark 移動と push のハマりどころ

### `--allow-backwards` を安易に使わない

`jj bookmark set main` が `Refusing to move bookmark backwards or sideways` で拒否された時、`--allow-backwards` で強引に動かすと**別ブランチのマージを失う**。まず `jj log` で `main` と `@` の祖先関係を確認する。

### `main` が自分の祖先でない場合 (マージが必要)

`review@` などから `main` にマージされた変更があると、自分の `@` は `main` の子孫ではなくなる。この場合はマージコミットを作って進める:

```bash
jj new @ main              # @ と main をマージした新コミットを作成
jj bookmark set main -r @  # main をマージコミットへ移動
jj git push
```

### `@git` と `main` がズレている場合

`jj bookmark list` で `@git (behind by ...)` と表示されたら、jj 側の bookmark 位置を git 側へ反映する:

```bash
jj git export
```

### bookmark conflict (`Name is conflicted`)

fetch 後に `Error: Name main is conflicted` が出たら、ローカルとリモートで bookmark が別コミットを指している。正しいリビジョンへ付け直して push する:

```bash
jj bookmark set main -r <正しいリビジョン>
jj git push
```

IDE の `git fetch` が原因で bookmark conflict が起きた場合も、`jj git fetch` で解消する。

### 誤った push 後の復旧

```bash
jj op log -s                   # 安全だった操作を探す
jj op restore <push前のop-id>  # 復元してから正しい手順で push し直す
```

### "stale info" エラー / tag が jj 側に見えない

git bare + jj workspace 方式のセットアップ直後に起きやすい、fetch refspec や `tagOpt` 不足による 2 症状。原因と対処コマンドは reference の `vcs/jj-bare-workspace-setup` のトラブルシューティング節が正本。

### リモートブックマーク (ブランチ) の削除

リモート上のブックマークを直接消す方法はない。**track → delete → push** の順で操作する:

```bash
# リモートブランチを fetch して確認
jj fetch --all-remotes
jj bookmark list --all-remotes

# ローカルブックマークとして track → delete → push
jj bookmark track --remote origin great_feature
jj bookmark delete great_feature
jj git push --deleted

# 削除を確認
jj bookmark list --all-remotes
```

## fork リポジトリで upstream に追従

fork 元を `upstream` リモートとして登録している場合、upstream の最新へ自分の作業を乗せ直す:

```bash
jj git fetch --remote upstream
jj rebase --branch @ --onto main@upstream
```

`--branch @` は `@` と `main@upstream` の共通祖先から先を自動選択するため、自分の作業コミット全体が `main@upstream` の先頭へ移動する。

`origin` にも反映する場合:

```bash
jj bookmark set main -r main@upstream
jj git push
```
