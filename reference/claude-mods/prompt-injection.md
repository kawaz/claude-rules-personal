# 外部から「人の入力」として prompt を入れる

外部プロセスが生成した文を、engine から見て人が打鍵した prompt（`origin.kind: 'composer'`）として session へ投入する手順をまとめる。人が書きかけていた文は退避し、送信直後に composer へ復元する。各 API の仕様は Claude Code 2.1.299 の型定義、一連の動作は 2.1.284 の対話 session での実測に基づく。

## なぜ `$.prompt.submit` では足りないのか

`$.prompt.submit({ text })` は `origin` が `{ kind: 'plugin', name }` となり、model には `"The <name> plugin sent a message: ..."` の枠付きで渡る。`$.prompt.submit({ text, asUser: true })` なら model は枠なしで人の言葉として読むが、hook や provenance 判定が見る `origin` は `{ kind: 'plugin', name, asUser: true }` のままで、transcript にも plugin 名が記録される。また、plugin 経由の prompt では `@file` の mention と貼り付け画像が展開されない（`asUser: true` でも同様）。

| 目的 | 使う手段 |
|---|---|
| model に人の言葉として読ませれば十分 | `$.prompt.submit({ text, asUser: true })`（session が idle になってから自前の turn として開始） |
| hook・transcript からも人の入力（`origin.kind: 'composer'`）に見せ、`@file` も展開させる | 本稿の手順（composer にセットして端末から Enter を送出） |
| 実行中 turn の次の request に割り込ませる | `$.prompt.submit({ text, wait: false })`（model は role `system` の `"sent a message while you were working"` として読む。2.1.333 で実測、[dollar-api.md](dollar-api.md) の `$.prompt.submit` 節を参照） |
| 人のボタン押下や `/command` 実行の続きとして「人が始めた turn」扱いにする | `$.prompt.submit({ text, consent: '<人の操作>' })`（`next.origin.isByPerson: true` が付く。`origin` は `plugin` のまま。2.1.333） |

`origin.kind` は閉じた集合であり、plugin が `composer` を名乗る API は存在しない。`composer` を得るには composer に文を置き、Enter を端末のキー入力として送る必要がある。

## 使用する部品

- **`$.prompt.read()`**: `{ text, cursor }` を返す。書きかけが無ければ `{ text: '', cursor: 0 }`。reject しない。
- **`$.prompt.fill({ text, mode, decorations? })`**: `{ isFilled, text, cursor, refusal? }` を返す。`mode` は `replace`（既定）/ `append` / `insert`（cursor 位置）。ダイアログ表示中は `refusal: 'dialog'`、`-p` / SDK や自前 composer の surface では `refusal: 'no_composer'`。他 plugin の `prompt.fill` hook が拒否した場合は `refusal` が付かない（原因不明として扱い、composer 不在とは見なさない）。戻り値の `text` / `cursor` は module 内で `$.prompt.read` を呼んでいる plugin にのみ入り、それ以外には空の値が返る。端末で描画されない code point は除去される。`decorations`（`{ start, end, color?, bold?, italic?, ... }`）で文字装飾を付けられる（次の編集で消える）。
- **`prompt.submit` hook**: `await next(e)` は prompt が session に入り turn が開始した時点（実測 2〜8ms）で resolve し、model の応答完了は待たない。tool 実行中の Enter でもその時点で発火して数 ms で resolve し、実行中 turn の次の request に入る（2.1.299 実測。応答 stream 中の Enter は未確認。詳細は [events.md](events.md) を参照）。
- **投入成功の確認**: `prompt.submit` の `e.origin.kind === 'composer'` と、fill した文との一致で判定する。実測では `classic.UserPromptSubmit` の `prompt` は末尾の空白類（改行・空白・タブ・全角空白）を除去した形で届く（2.1.293）。`prompt.submit` の `e.text` も同じかは未確認。
- **Enter の送出**: mod の外で行う。端末へキーを送れるツール（tmux の `send-keys` や hyoui の `key:Enter` 等）を使う。

## 注入と復元の手順

```mermaid
sequenceDiagram
  participant Ext as 外部プロセス
  participant Mod as Mod (hooks)
  participant Comp as Composer / Engine
  Ext->>Mod: 1. 注入テキストを通知 (ファイル poll / spawn)
  Mod->>Comp: 2. $.prompt.read() で書きかけを取得・退避
  Mod->>Comp: 3. $.prompt.fill(text, replace)
  Comp-->>Mod: isFilled: true
  Mod-->>Ext: fill 完了を通知
  Ext->>Comp: 4. 端末へ Enter キーを送出
  Comp->>Mod: 5. prompt.submit (origin.kind = composer)
  Mod->>Comp: next(e) で turn 開始 (数 ms で resolve)
  Mod->>Comp: 6. $.prompt.fill(退避文, replace) で復元
```

1. 外部プロセスが mod へ投入したい文を伝える。実測ではファイル（`{"op":"fill","text":"..."}`）へ書き出し、mod が `session.start` で開始した `$.clock.every(2000)` で読み取った。`$.process.spawn` で session 寿命の子プロセスを持ち、その出力で受けてもよい。
2. mod が `$.prompt.read()` で composer の中身を読み、`text` が空でなければ退避する。
3. mod が `$.prompt.fill({ text, mode: 'replace' })` を呼ぶ。`isFilled: false` の場合（ダイアログ表示中など）は外部プロセスへ失敗を返して待機するか別経路へ切り替える。
4. 外部プロセスが端末へ Enter を送る。
5. mod の `prompt.submit` hook が `await next(e)` の直後に、退避した文を `$.prompt.fill` で復元する。

```ts
let stash: string | undefined

async function inject($, text: string) {
  const box = await $.prompt.read()
  if (box.text !== '') stash = box.text
  return $.prompt.fill({ text, mode: 'replace' })
}

on('prompt.submit', async ($, e, next) => {
  const r = await next(e)
  if (stash !== undefined) {
    const text = stash
    stash = undefined
    await $.prompt.fill({ text, mode: 'replace' })
  }
  return r
})
```

## 実測結果

| 項目 | 書きかけ無し | 書きかけ有り |
|---|---|---|
| `read()` | `{ text: '', cursor: 0 }` | `{ text: 'half-typed draft 書きかけ', cursor: 21 }` |
| `fill()` | `isFilled: true` | `isFilled: true` |
| `prompt.submit` の `e.origin` | `{ kind: 'composer' }` | `{ kind: 'composer' }` |
| `prompt.submit` の `next.origin` | `{ plugin: 'engine', tier: 'core' }` | 同じ |
| 復元 | 対象なし | submit の 6ms 後に `isFilled: true`。応答完了後も composer に残る |

- 注入された文は transcript でも hook でも人の入力と区別が付かない（`UserMessage` の `props.origin` も `composer`）。
- slash command（`$.command.register` で登録した `/name`）の実行中に fill しても同様に成立し、`command.run` の `origin` は `composer` になる。
- AskUserQuestion 表示中の fill は `{ isFilled: false, refusal: 'dialog' }` を返す。
- `$.clock.every` の callback から呼んだ fill は自 plugin の `*` hook には現れない。一方、`prompt.submit` hook 内から呼んだ復元用の fill は `prompt.fill` event（`origin: { kind: 'plugin', name }`）として現れる。

## 注意点

- fill から Enter 送出までの間に人が打鍵すると文字列が混ざる。人が TUI を操作しない運用にするか、打鍵と衝突しないタイミングを選ぶ必要がある。
- 退避先を module 変数にしていると、fill と Enter の間に hot-reload が挟まった場合に失われる。確実性を高めるなら `$.state` に保存する。
- Enter を送る前に `isFilled` の結果を外部プロセスへ伝える仕組み（結果ファイルへの書き出し等）を用意する。`refusal: 'dialog'` のまま Enter を送ると、Enter がダイアログに届いて選択中項目を確定させてしまう可能性がある（ダイアログがキー入力を受け持つ仕様からの推測、未検証）。
