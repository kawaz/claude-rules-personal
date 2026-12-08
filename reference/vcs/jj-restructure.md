# jj でのコミットの組み替え

`split` / `squash` / `rebase` / `duplicate` を使った履歴の組み替えパターン。リビジョン指定オプションの網羅は reference の `vcs/jj-rebase-options` を参照する。

## `jj split` — 過去コミットの分割

`x-y-z-@` の履歴で、`y` に `docs/aaa.md` と `src/bbb.ts` が混在している場合:

```bash
jj split -r y -m "docs: add aaa" docs/aaa.md
```

結果は `x-y1-y2-z-@` (`y1` に `docs/aaa.md`、`y2` に `src/bbb.ts`) になる。`y2` の description は元の `y` (例: `"add aaa bbb"`) のまま残るため、必要に応じて書き換える:

```bash
jj describe -r y2 -m "feat: bbb"
```

`y2` を `y1` の前へ並べ替えたい場合:

```bash
jj rebase -r y2 --before y1
# 結果: x-y2-y1-z-@
```

## `jj squash` — コミットの合体

`split` の逆操作で、git の `amend` に相当する作業に使う。

```bash
jj squash                                 # @ の差分を親 (@-) に吸収 (amend 相当)
jj squash -r target --onto dest           # target を dest に吸収
jj squash -r target --insert-before dest  # dest の前にマージコミットを作成
jj squash -r target --insert-after dest   # dest の後にマージコミットを作成
```

マージコミット自体は `jj new x y z` のように 2 つ以上の親を指定しても作れる。

## コミット整理の基本パターン

### 安全枝を生やして集める

コミットが散らばっている場合は、`restore` や `revert` で中身を書き換えるより、コミットごと移動・複製する方が安全で速い。

1. `jj new -r <安全な起点>` で安全な枝を生やす。
2. `split` / `rebase` / `duplicate` + `rebase` で必要な変更を集める。
3. 不要になったコミットは `jj abandon` で消す。

### `new` と `duplicate` の使い分け

- 対象コミット自体は触らず、その子 (支流) を生やしたい → `jj new`
- 対象コミット自体を加工して試したい → `jj duplicate`

**`jj new` で支流を生やす**:

```bash
# x-y-z-@ の状態から
jj new -r x               # x の子として空コミット t を作成 (x 自体は触らない)
# → x-y-z-@
#   └-t (empty)
# t 側へ rebase / split 等で必要な変更を集める
```

**`jj duplicate` で安全に試す** (`duplicate` は同じ親を持つ同一内容の複製を作る):

```bash
# x-y-z-@ の状態から
jj duplicate -r y          # y の複製 yy を作成
# → x-y-z-@
#   └-yy

jj split -r yy -m "docs: add aaa" docs/aaa.md   # 複製側で split を試す
# → x-y-z-@
#   └-yy1-yy2

# 結果が良ければ yy2 の先へ移動
jj new yy2
# → x-y-z-u
#   └-yy1-yy2-@

# 元の枝が不要なら abandon (abandon 前なら jj edit u で即座に戻れる)
jj abandon y z u
# → x-yy1-yy2-@
```

### 中間コミットの削除と並べ替え

不要なマージコミットや空コミットは `jj abandon` するだけで前後が自動接続される。

```bash
jj rebase -r X --before Y   # X を Y の前に挿入
jj rebase -r X --after Y    # X を Y の後に挿入
jj rebase -r X -d Y         # X 単体を Y の子に移動 (子孫は残る)
jj rebase -s X -d Y         # X とその子孫ごと移動
```

## immutable コミットの書き換え

`trunk()` (概ね `origin/HEAD`) の祖先は immutable として保護される。force push を許容して書き換える場合は `--ignore-immutable` を付ける。

```bash
jj rebase -r X --before Y --ignore-immutable
```

## 過去コミットから特定パスを完全除去 (split で隔離 ws へ逃がす)

`dist/` や生成物などを全過去コミットから除去する jj 流の手順。git の `git filter-repo --path dist --invert-paths --force` (または `git filter-branch --index-filter 'git rm --cached -rf --ignore-unmatch dist' -- --all`) に相当する操作を、各 change から対象ファイルだけ `split` して隔離 workspace へ逃がす形で実現する。

```bash
drop_filesets="dist/**"
drop_ws="drop-$(printf %s "$drop_filesets" | sha256sum | perl -pe's/ .*//')"

# 1. 隔離先 workspace を root() に作成
jj workspace add ../$drop_ws -r 'root()' -m "不要ファイルの隔離先: $drop_filesets"

# 2. 対象ファイルを含む change を列挙 (隔離 ws の子孫は除外して冪等性を保つ)
change_ids=($(jj log -r "files('$drop_filesets') ~ $drop_ws@::" --no-graph -T 'change_id++"\n"'))

# 3. 各 change から対象ファイルだけ切り出して隔離 ws の後ろへ挿入
for change_id in "${change_ids[@]}"; do
  jj split -r $change_id "$drop_filesets" \
    -m "drop $drop_filesets FROM $change_id" \
    --insert-after $drop_ws@ \
    --ignore-immutable
done
```

ポイント:

- `--ignore-immutable` で immutable 境界を超えて過去コミットを書き換える。
- `--insert-after $drop_ws@` により、対象ファイルだけの change を隔離 ws の子孫へ集約できる。
- `jj log` は既定で子孫 → 祖先 (新しい順) に列挙するため、ループ各時点で未書き換えの `change_id` をそのまま処理できる (祖先から先に書き換えると子孫の `change_id` がズレて破綻する)。
- **multi-branch でループ途中に conflict が出ても中断せず最後まで回し切る**: 並列 ws や並列 branch がある状態で `main` 系のコミットを書き換えると、別 branch の子孫が auto rebase の 3-way merge で衝突することがある。しかし conflict marker は drop 対象ファイル内に書き込まれるため、後続のループでその change を `split` すると marker ごと隔離 ws へ移動し、最終的に全 change から対象ファイルと conflict が同時に消える。途中の `jj log` に `(conflict)` が並んでも全 `change_ids` 分を完了させる。
- 検証: `jj log -r "::main & files('$drop_filesets')"` が空なら `main` 系統から完全に消えている。
- 後始末: `jj workspace forget $drop_ws && rm -rf ../$drop_ws && jj abandon -r 'descendants(<隔離先のcid>)' --include-roots`。

git との違い:

- git の `filter-repo` / `filter-branch` は履歴全体の commit hash が変わり、tag・branch の追従や ref 更新が必要になる。
- jj でも commit_id (と change_id) は振り直されるが、`jj log` の子孫 → 祖先順と自動 rebase により列挙時点の `change_id` でそのまま処理し切れる。
- 隔離 ws を残しておけば、`jj op restore` や `duplicate` でやり直しも容易。
- リモートへの push が履歴書き換え (force 相当) になる点は git と同じ。

## 外から作業中の ws に事故なく change を送り込む (隔離 ws + `--insert-after`)

別 workspace (例: `main`) で誰か (kawaz 本人または別エージェント) が作業中に、外側から無関係な change (docs 追記やフィードバック起票など) を入れたい時、対象 ws へ直接 Write してはいけない。jj は自動スナップショットするため一見書けたように見えるが、所有者が `jj edit` 等で `@` を動かした瞬間に変更が `@` から外れて消えたように見える (実体は op log に残るが復旧に手間がかかる)。

代わりに隔離 ws でコミットを作り、`main` bookmark の直後へ `--insert-after` で差し込む。

```mermaid
flowchart LR
    subgraph Before["投入前"]
        B1["main bookmark"] --> B2["対象 ws の @ (作業中)"]
        B1 --> B3["隔離 ws の MY_CHANGE (確定済み)"]
    end
    subgraph After["jj rebase -r MY_CHANGE --insert-after main 後"]
        A1["main bookmark (移動しない)"] --> A2["MY_CHANGE"] --> A3["対象 ws の @ (自動 rebase で親だけ更新)"]
    end
```

```bash
# 1. 対象 ws の @ と兄弟になる隔離 ws を作成
(cd $REPO/main && jj workspace add ../wip-<topic>)
# 隔離 ws の @ は対象 ws の親 (@-) の子として作られる (main@ と兄弟の空 change)

# 2. 隔離 ws 側で Write / Edit (対象 ws には一切触れない)
# (Write / Edit ツールで $REPO/wip-<topic>/... を編集)

# 3. 編集を確定 + 空 @ を作成 (describe + new ではなく commit 1 発)
(cd $REPO/wip-<topic> && jj commit -m "docs(...): ...")
# これで @- が確定した自分の change、@ が空 change になる

# 4. 確定した change (@-) を main bookmark の直後へ挿入
MY_CHANGE=$(cd $REPO/wip-<topic> && jj log -r '@-' --no-graph -T 'change_id.short() ++ "\n"' | head -1)
(cd $REPO/wip-<topic> && jj rebase -r "$MY_CHANGE" --insert-after main)
# 対象 ws の @ は自動 rebase で MY_CHANGE を親に持つ状態になる
# main bookmark 自体は動かない (push で進める責務は所有者に残す)

# 5. 隔離 ws を片付け (commit 後の空 @ も一緒に消える)
(cd $REPO/main && jj workspace forget wip-<topic>)
rm -rf "$REPO/wip-<topic>"
```

なぜ `main@` ではなく bookmark 名 (`main`) と `--insert-after` を使うのか:

- `main@` (対象 ws の `@`) は所有者が一時的に `jj edit` で他 change へ移っていると意図しないコミットを指す。bookmark 名 (`main`) なら合流点が安定する。
- `--insert-before main` にすると `main` 自体が自分の change の子へ rebase されて force push 相当になるため、通常は `--insert-after main` を選ぶ。

ポイントと回避できる事故:

- 対象 ws の `@` が空 change なら所有者の working copy は完全に安全 (自分の change は `@` の親に乗るのみ)。`@` に未コミットの編集があっても、jj の自動 rebase により作業内容は失われない (commit ID のみ振り直される)。
- `jj new -r <親>` で支流を生やす方法もあるが、Write ツール等の外側ツールが現在の cwd の working copy を見るため、隔離 ws を分ける方が衝突しない。自リポでも複数エージェント並列時の事故防止策として常用できる。
- 回避できる事故: ①所有者が `jj edit` / `jj new` で `@` を動かした瞬間に外から書いた内容が `@` から外れる、②所有者が編集中のファイルを外側の Write が上書きする。隔離 ws なら所有者が `@` をどれだけ動かしても自分の change は独立して残る。
