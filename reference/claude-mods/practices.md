# Claude Mods の設計指針

mod を設計するときの判断軸をまとめる。event の仕様や `$` の制限の正本は [capabilities.md](capabilities.md) / [capabilities-ops-classic.md](capabilities-ops-classic.md) / [dollar-api.md](dollar-api.md) / [dollar-api-limits.md](dollar-api-limits.md) を参照。本稿は 2026-10-14 に Claude Code 2.1.299 で作成した（`lasts: 'transcript'` は 2.1.333、描画拒否の挙動は 2.1.336 で追記）。Mods の API はバージョン進行で変わり得るため、記載の日付とバージョンを鮮度の目安とする。

## リクエストの単位

- Claude Code の基本ループは「全 context を送信 → response を受信」の繰り返しである。この 1 往復全体が `turn.step` であり、すべての往復をここで捕捉できる。
- `tool.call` / `prompt.submit` / `turn.complete` / `classic.*` などは、その往復の特定箇所や前後だけを選び取るための event である（選び方は [capabilities.md](capabilities.md) を参照）。
- `turn.step` は streaming event のため、hook は `async function*` で記述し `const r = yield* next(e)` で chunk を素通しする。`.catch` handler も `async function* ($, e, next) { return yield* next(e) }` の形にする。通常の関数で `next(e)` を返すと型エラーになる（型定義より）。

## main と subagent の見分け方

- subagent（worker）の往復でも main と同じ event が発火する。
- `e.agentId` が無ければ main、あれば subagent である。main のみを対象にするなら `e.agentId === undefined` で絞る。
- `$.session.append` 等に `agentId` を渡すと、該当 subagent の会話が対象になる。届くのは実行中の subagent のみで、終了後は reject される（[dollar-api.md](dollar-api.md) 参照）。
- `$.tool.register` で登録した tool の handler では、subagent からの呼び出しでも `$.session.id()` が main の session id を返す。呼び出し元の区別には必ず `e.agentId` を使う。

## model に文脈を足す

- `$.session.append({ message: { type: 'user', content: [{ type: 'text', text }] } })` で会話に 1 行追加できる。追加した行は以後の request に載るが、compaction で要約に置き換わる。compaction の chain 内で追加した行は消え、`turn.start` で追加した行はその turn の最初の request に間に合わない（[dollar-api.md](dollar-api.md) 参照）。
- `type: 'system'` はユーザー向けの画面通知であり、model には渡らない。
- event の結果欄（`tool.call` の `context` 等）は、その event の文脈に直接結び付けたい場合にのみ使う（一覧は [capabilities.md](capabilities.md) の「model に文脈を渡したい時の event の選び方」を参照）。
- append した行は model からユーザーメッセージとして見えるため、通知であれば `[plugin名]` の接頭辞を付けて出所を明示する。

### 初回・compact 後に確実に文脈を載せるパターン

```mermaid
flowchart LR
  PS["prompt.submit (before)"] --> CHK{"$.state に注入済み印あり?"}
  CHK -->|"なし (初回 / /clear / resume / compact後)"| APP["$.session.append で文脈追加 + 印をセット"]
  CHK -->|"あり (通常 turn / hot-reload後)"| NEXT["next(e) をそのまま実行"]
  APP --> NEXT
  SC["session.compact (after)"] --> CLR["compact 済み印をセット (次 turn で再注入)"]
```

- session の最初の request に文脈を載せるには、`prompt.submit` の before で `$.state` に印が無ければ `$.session.append` して印を置く。さらに `session.compact` の after で「compact 済み」の印を置き、次の `prompt.submit` で足し直す。
- 実測（2.1.299、代役 API へ送られた request body で確認。[lab-setup.md](lab-setup.md) 参照）: 対話と `-p`、および startup / resume / continue / `/clear` / compact のすべてで次の request に載り、人の prompt と同じ user message 内の prompt 直前に配置される。
  - `/clear` と `--resume` / `--continue` では `$.state` が空になるため印が自然に消えて再注入され、hot-reload では残るため重複しない。
  - resume のたびに 1 行ずつ増える（以前追加した行も残るため）。
  - 自動 compact は turn 途中（`turn.start` の後）に起きるため、再注入は次の turn の request からになる。
  - `session.start` で追加する方式は `/clear` と compact の後に載らず hot-reload で重複する。また、`prompt.context` の独自 block は resume 時に再計算されない（[capabilities.md](capabilities.md) 参照）。

## 状態の置き場

| 置き場 | 書き込み主体 | 寿命と境界 |
|---|---|---|
| `$.state` | plugin | session の間（compact と hot-reload は跨ぐ。`/clear`・`--resume` / `--continue`・終了で消える。session 内の `/resume <sid>` は未観測） |
| `$.state`（`lasts: 'transcript'`） | plugin | 会話（transcript）に付随する。resume・fork で復元され、rewind ではその時点の値に戻り、compaction を跨ぐ。`/clear` では持ち越さない。最後の書き込み設定が有効で、`lasts` なしで上書きすると復元されなくなる。1 値 10 万字、plugin あたり 256 値・40 万字まで（2.1.333 型定義） |
| `$.store` | plugin | config home 単位で永続。同じ config home の全 session で共有 |
| plugin data dir | ユーザー | plugin の update を跨いで永続。ユーザーがエディタで直接編集するファイル向け |

- **実測（`/clear` 直後の `$.state`、2.1.299）**: `/clear` の後、`classic.SessionStart (clear)` の hook 入口では前 session の `$.state` の一部がまだ読めることがあり、次の `prompt.submit` 時点で完全に消える。「この session で済ませた」の印は `prompt.submit` 以降で読む。
- **実測（`lasts: 'transcript'`、2.1.333）**: `lasts: 'transcript'` で書いた値は、`/compact` 後に `/exit` して別プロセスの `--resume <id>` で開くと、`session.start` の前に engine の `state.set`（`next.origin` は engine、`ifVersion: 0`）として復元され、`session.start` の `$.state.get` で読めた（version は 1 から）。同時に `lasts` なしで書いた値は復元されなかった。`$.session.load` の branch でも engine が同じ `state.set` を発火した。transcript には `name: 'state:kept'`・`data: { key, value }` の notice として残り、model も人も読み書きできる場所のため、秘密情報や権限フラグは置かない。2.1.332 は `lasts` を黙って捨てて復元しない。fork・rewind は未確認。
- **`$.store` の運用**: session 別に持つ値はキーに session id を含め、古いキーは掃除する（全体上限 4 MiB）。project ディレクトリは境界にならないため、分けたければキーに含める。
- **開発版と install 版の分離**: `--plugin-dir` の開発版と install 版は plugin id が異なるため、`$.store` も data dir も別になる。
- **data dir の算出**: data dir を mod から取得する正規 API は無い。`$.plugin.root` が `<plugins>/cache/<marketplace>/<plugin>/<version>` の場合、`<plugins>/data/<plugin>-<marketplace>` が対応する（install 経路で実測一致）。engine の配置規則への依存のため、採用する場合は `Design rationale:` を残す。

## skill と tool の分担

- **決定的な処理**（検証、変換、状態読み出し）は `$.tool.register` の tool に置き、**判断や分岐を伴う手順**は skill Markdown に書く。
- **入力の検証**: tool の入力は `inputSchema`（JSON Schema）で model に示すが、engine はこれを使って入力を検証しないため、handler の入口で必ず parse する（[dollar-api.md](dollar-api.md) の `tool` 節）。出力に schema を付ける API は無い。
- **skill からの呼び出し名**: skill の手順には完全名 `mcp__<plugin>__<name>` で記載する。ToolSearch は名前が分かっている tool の schema を後から引く仕組みであり、使うべき tool の見当を付けてくれるわけではない。
- **context 消費を抑える schema 設計**: tool の `description` と `inputSchema` は context を消費する。skill が完全名で使い方を書く plugin 専用 tool（発見性が不要なもの）は**型と制御性のためだけ**に tool 化する。
  - tool の `description` は省略するか 3 語程度にとどめる。
  - field の `description` は名前から中身が定まらないもの（例: `resume` が session id を指す）にのみ 3 語程度で付ける。
  - 型は `string` / `boolean` / `enum` と `required` のみにし、`minLength` / `pattern` / `format` 等の細則や、`$schema` / `$id` / `title` / `additionalProperties` のようなメタキーは省く（省略可否は `required` で分かる）。細則は handler 側の schema で検査し、外れたら簡潔なエラー文で言い直させる。
  - model に渡す JSON Schema は handler 側の schema から変換して生成し、変換時に細則を落とす（別 schema を手書きしない）。汎用ツールとして配布する plugin では tool 説明を適度に書いてよいが、自明な規則を書かない方針は同じ。
- **`isDeferred: true`**: 呼ばれたときだけ schema を context に載せる。ただし `ANTHROPIC_BASE_URL` が first-party でないなど ToolSearch 無効環境では全文が載る（[dollar-api.md](dollar-api.md) の `tool` 節）。

## npm パッケージと bundle

- module は相対 `import` と `"claude-code"` のみ解決できる（bare specifier は validate が拒否する）。npm パッケージを使う場合は plugin 内に配置して相対 `import` する（`dist` を直接置いて動作することを実測済み）。
- 依存が多い場合は bundler で 1 ファイルにまとめる。ただし `claude plugin validate` は `on(...)` の pattern、`$.noun.method`、`$.env` の変数名、`$.state` の参照を静的に走査し、実行時もその列挙外の呼び出しを拒否する。識別子の短縮や空白削除は影響しないが、文字列の変数括り出し、`$.store` 等の別名化、event 名の定数化で呼び出し形やリテラルが崩れると実行時に拒否される（bundle + minify の実機確認は未実施。bundle 後に `claude plugin validate` を実行し、`calls` / `env` / `state` の列挙が bundle 前と一致することを確認する）。
- parse する構造が少ない場合はバリデーションライブラリを同梱せず、境界（設定ファイル、`$.store` の読み戻し）に手書き parse を 1 か所ずつ置き、`Design rationale:` に非同梱の理由を書く。

## 実機で確かめる

- 「model に届くか」「transcript に残るか」は型定義だけでは判断できない。隔離環境（[lab-setup.md](lab-setup.md)）で合言葉を注入して復唱させ、transcript と `--debug` ログを確認する。
- `-p` と対話で挙動が異なる event がある（[events.md](events.md) 参照）。
- 型定義や公式 README の文言が実装より古いことがある。また、`validate` は描画時の拒否までは検査しない（例: 2.1.336 の `validate` は `any` で書いた module の `overflowY` を通過させ、描画時に拒否する）。
