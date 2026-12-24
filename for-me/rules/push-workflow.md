# Push ワークフロー (禁則)

## 常にパス指定で commit してから push する

push の前提は固定された commit である。**自分が修正したファイルだけを `<files...>` でパス指定して固定する**。パスなしの `jj commit -m "msg"`、`git commit -am`、`git add .` は、別セッション・別ワークスペースの未認識変更を巻き込む事故源 (双方向) になる。

- **jj リポジトリ**: `jj commit -m "msg" <files...>` を必須とする (`jj split` も同様)。`jj describe` 単体は `@` に説明を付けるだけで固定にならない。詳細は reference の `vcs/jj-commit-basics` と `vcs/jj-restructure`
- **git リポジトリ**: `git commit -m "msg" <files...>` を使い、`-a` や `git add .` は避ける
- **例外**: `@` の全ファイルが自セッション生成かつ他セッションの接触なしと確認できた場合のみパス省略可。通常は確認コストの方が高いため常にパス指定する

## push 直前の残存ファイル確認

`jj status` (または `git status`) で `@` に他セッションのファイルが残っていないか確認する。残っていれば放置せず中身を読み、必要なら別 commit で固定、不要なら削除する。

## push 経路と後処理

- `jj git push` / `git push` を直接実行せず、リポジトリの push タスク (`justfile` 等) を使う (直接 push しても push-guard plugin の hook がブロックする)
- rules リポジトリでは push の依存タスクで `just lint-rules` が自動実行される (検査される禁則は [[rule-writing-guidelines]])
- push 後に会話へ `Monitor で 'just watch' を起動して` が届いたら (ccmsg の `notify --self` が module 経由で注入)、タスク名そのまま Monitor (`persistent=true`) で起動する。watch 運用の詳細と手動手順は reference の `justfile/push-watch` を参照
