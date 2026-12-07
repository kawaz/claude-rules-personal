# jj リビジョン指定オプション (v0.38.0)

## 概要: 2 つの軸

jj コマンドのリビジョン指定は、大きく 2 つの軸に分かれる。

1. **対象指定 (何を)**: 操作対象とするコミットの選択 (`-r` / `-s` / `-b` / `-f`)
2. **場所指定 (どこへ)**: コミットの配置先 (`--onto` / `--insert-after` / `--insert-before`) や差分の転送先 (`--into` / `--to`)

大半のコマンドは対象指定のみを持つ。場所指定 (配置 3 兄弟) も持つのは `rebase`・`duplicate`・`split`・`squash`・`revert`・`new` の 6 コマンド。

### 図解: `rebase` の対象指定 (`-r` / `-s` / `-b`) と場所指定 (`-o` / `-A` / `-B`)

```mermaid
flowchart LR
    subgraph Orig["元のグラフ"]
        direction LR
        O_A["A"] --> O_B["B"] --> O_C["C"] --> O_D["D"]
        O_A --> O_X["X"] --> O_Y["Y"]
    end
    subgraph OptR["-r C -o Y (C 単体のみ)"]
        direction LR
        R_A["A"] --> R_B["B"] --> R_D["D (B へ穴埋め)"]
        R_A --> R_X["X"] --> R_Y["Y"] --> R_C["C"]
    end
    subgraph OptS["-s C -o Y (C と全子孫)"]
        direction LR
        S_A["A"] --> S_B["B"]
        S_A --> S_X["X"] --> S_Y["Y"] --> S_C["C"] --> S_D["D"]
    end
    subgraph OptB["-b D -o Y (共通祖先 A の直後から)"]
        direction LR
        B_A["A"] --> B_X["X"] --> B_Y["Y"] --> B_B["B"] --> B_C["C"] --> B_D["D"]
    end
```

```mermaid
flowchart LR
    subgraph Onto["--onto Q (-o / -d): Q の子として並べる"]
        direction LR
        O_P["P"] --> O_Q["Q"] --> O_R["R (影響なし)"]
        O_Q --> O_X["X"]
    end
    subgraph After["--insert-after Q (-A): Q の直後に差し込む"]
        direction LR
        A_P["P"] --> A_Q["Q"] --> A_X["X"] --> A_R["R (X の子へ再接続)"]
    end
    subgraph Before["--insert-before Q (-B): Q の直前に差し込む"]
        direction LR
        B_P["P"] --> B_X["X"] --> B_Q["Q (X の子へ再接続)"] --> B_R["R"]
    end
```

## 対象指定 (何を)

### `-r` / 位置引数: 個別コミット指定

ほぼ全コマンド共通。位置引数と `-r` は同一 (`-r` は位置引数のエイリアス)。

| コマンド | 単数 / 複数 | デフォルト | 備考 |
|---|---|---|---|
| `abandon` | 複数 | `@` | |
| `describe` | 複数 | `@` | |
| `duplicate` | 複数 | `@` | |
| `edit` | 単数 | なし (必須) | `@` の移動先 (カレントコミットの向き先) |
| `metaedit` | 複数 | `@` | |
| `new` | 複数 | `@` | 位置引数 = `-r` = `-o` (すべて同一)。新コミットの親指定 |
| `parallelize` | 複数 | なし | |
| `show` | 単数 | `@` | |
| `split` | 単数 | `@` | |
| `squash` | 単数 | `@` | `-o` / `-A` / `-B` と排他 |
| `rebase` | 複数 | なし | `--source` / `--branch` と排他 |
| `revert` | 複数 | なし | |
| `sign` / `unsign` | 複数 | 設定依存 | |
| `bookmark set` / `create` | 単数 | `@` | alias: `--to` |
| `bookmark list` | 複数 | なし | フィルタ用 |
| `tag list` | 複数 | なし | フィルタ用 |
| `log` | 複数 | 設定依存 | フィルタ用 |
| `evolog` | 複数 | `@` | |
| `diff` | 複数 | `@` | `--from` / `--to` と使い分け |
| `diffedit` | 単数 | `@` | `--from` / `--to` と使い分け |
| `resolve` | 単数 | `@` | |
| `fix` | なし | — | `--source` のみ |
| `simplify-parents` | 複数 | 設定依存 | `--source` と併用可 |
| `file show` / `list` / `chmod` / `search` / `annotate` | 単数 | `@` | |
| `git push` | 複数 | なし | bookmark フィルタ用 |
| `workspace add` | 複数 | なし | 新 WC の親 |

#### `edit` / `new` の特殊性

`edit` と `new` も `-r` を取るが、他コマンドとはレイヤーが異なる。どちらも「カレントコミット (`@`) の向き先を変える」操作であり、指定コミット自体を書き換えるわけではない。

- **他コマンド**: 指定コミット自体を操作する (`describe` で説明を書く、`split` で分割するなど)。
- **`edit`**: `@` を指定コミットへ移動する (ワークスペースの切替)。
- **`new`**: 指定コミットを親に持つ空コミットを作り、`@` をそこへ移動する。

### `--source` (`-s`): ツリー選択

指定コミットと全子孫をまとめて選択する。

| コマンド | 複数指定 | デフォルト |
|---|---|---|
| `rebase` | 可 | なし (`--branch` `@` がデフォルト) |
| `fix` | 可 | 設定依存 |
| `simplify-parents` | 可 | なし (`-r` と併用可) |

### `--branch` (`-b`): 共通祖先からの自動選択

移動先 (destination) との共通祖先を自動計算し、そこから先を選択する。`rebase` 専用であり、対象が destination に応じて動的に決まる唯一のモード。

| コマンド | 複数指定 | デフォルト |
|---|---|---|
| `rebase` | 可 | `@` (`-r` / `-s` 未指定時のデフォルト) |

### `--from` (`-f`): 変更の取得元

「このコミットの差分を取り出す」という意味の指定。

| コマンド | 単数 / 複数 | デフォルト |
|---|---|---|
| `squash` | 複数 | `@` |
| `restore` | 単数 | `@` の親 (`--into` 未指定時) |
| `absorb` | 単数 | `@` |
| `diff` | 単数 | なし |
| `diffedit` | 単数 | なし |
| `interdiff` | 単数 | `@` |
| `bookmark move` | 複数 | なし (現在位置で対象選択) |

### `rebase` の対象指定まとめ (排他的)

| モード | 対象範囲 | 子の扱い | デフォルト |
|---|---|---|---|
| `-r` | 指定コミットのみ (each) | 子は元の親に穴埋め接続 | — |
| `--source` (`-s`) | 指定コミット + 全子孫 (ツリー) | 一緒に移動 | — |
| `--branch` (`-b`) | destination との共通祖先から先 (自動ツリー) | 一緒に移動 | `@` (対象未指定時) |

## 場所指定 (どこへ)

### 配置 3 兄弟: `--onto` / `--insert-after` / `--insert-before`

コミットのグラフ上の配置先を決める。

| オプション | short | エイリアス | 動作 | 既存の子への影響 |
|---|---|---|---|---|
| `--onto` | `-o` | `-d`, `--destination`※ | 指定先の子として配置 | なし |
| `--insert-after` | `-A` | `--after` | 指定先の後に挿入 | 既存の子が挿入末端の子へ再接続 |
| `--insert-before` | `-B` | `--before` | 指定先の前に挿入 | 指定先が挿入末端の子へ再接続 |

※ `--destination` は `rebase` 以外 (`duplicate` / `split` / `squash` / `revert`) のみ。`rebase` は `-d` のみ (hidden alias)。

#### 配置 3 兄弟を持つコマンド

| コマンド | `--onto` | `-A` | `-B` | 必須 |
|---|---|---|---|---|
| `rebase` | ○ | ○ | ○ | いずれか 1 つ以上必須 |
| `revert` | ○ | ○ | ○ | いずれか 1 つ以上必須 |
| `duplicate` | ○ | ○ | ○ | 任意 (未指定時は既存の親を維持) |
| `split` | ○ | ○ | ○ | 任意 |
| `squash` | ○ | ○ | ○ | 任意 (EXPERIMENTAL) |
| `new` | — | ○ | ○ | 任意 |

#### `-r` で複数コミットを移動する時の挙動

| 配置オプション | 指定コミット間に親子関係あり | 親子関係なし |
|---|---|---|
| `--onto` | チェーン (直列) で配置 | 並列 (兄弟) で配置 (既存の子は影響なし) |
| `--insert-after` | チェーンで挿入 | 並列で挿入 (既存の子がマージコミット化) |
| `--insert-before` | チェーンで挿入 | 並列で挿入 (挿入先がマージコミット化) |

### 転送先: `--into` / `--to`

コミット配置ではなく、変更差分の反映先を指定する。

| コマンド | プライマリ名 | short | エイリアス | デフォルト |
|---|---|---|---|---|
| `squash` | `--into` | `-t` | `--to` | `@` |
| `restore` | `--into` | `-t` | `--to` | なし |
| `absorb` | `--into` | `-t` | `--to` | `mutable()` |
| `diff` | `--to` | `-t` | — | なし |
| `diffedit` | `--to` | `-t` | — | なし |
| `interdiff` | `--to` | `-t` | — | `@` |
| `bookmark move` | `--to` | `-t` | — | `@` |
| `bookmark set` / `create` | `--to` (alias) | — | `-r` のエイリアス | `@` |

## エイリアス一覧

| プライマリ名 | short | エイリアス | 備考 |
|---|---|---|---|
| `--onto` | `-o` | `-d`, `--destination` | `--destination` は `rebase` 以外のみ |
| `--insert-after` | `-A` | `--after` | |
| `--insert-before` | `-B` | `--before` | |
| `--source` | `-s` | — | |
| `--branch` | `-b` | — | `rebase` 専用 |
| `--from` | `-f` | — | |
| `--into` | `-t` | `--to` | `squash` / `restore` / `absorb` |
| `--to` | `-t` | — | `diff` / `diffedit` / `interdiff` / `bookmark move` |
| `--revision(s)` | `-r` | 位置引数の alias | |
