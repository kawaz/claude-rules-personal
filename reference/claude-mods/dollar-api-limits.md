# Claude Mods の `$` 実行制限と外部プロセス連携

`$` のサイズ上限・型制約・HTTP / 子プロセス（`process.run` / `spawn` / `open`）の挙動・hook の時間予算（`HookBudget`）・外部プロセスとの接続パターンをまとめる。各 noun のメソッド一覧と `ui` / `session` / `tool` の詳細は [dollar-api.md](dollar-api.md) を参照。

## データのサイズ上限と値制約

- **`fs.read` / `fs.write`**: 4 MiB を超えると reject される。追記 API は無いため、ログを `read` + `write` で伸ばす設計は 4 MiB で停止する（ファイル分割が必要）。ネットワーク越しパス表記は触らず reject。
- **`store`**: plugin ごとに config dir 配下の単一 JSON ファイルへ保存され、全体上限は JSON 4 MiB。4 MiB は reject の閾値であり設計前提ではない（毎回ファイル全体を読み書きするため最小限に保つ）。関数・循環参照は reject、`Date` は ISO 文字列、`undefined` 欄は欠落、`Map` / `Set` は `{}` になる。
- **静的走査によるリテラル必須**: `env.get` / `env.set` の変数名と、`state.get` / `state.set` の `plugin` / `key` は文字列リテラル必須（validate 列挙外は実行時に拒否）。
- **境界を渡る値の深さ・特殊キー**: hook が `next()` や `$` に渡す／返す値で 28,000 階層を超える入れ子は上限明示で拒否される。getter が `RangeError` を投げた key のみ拒否。`__proto__` は通常の own data key として維持される。長い文字列は切り詰めてログ出力される。

## HTTP（`$.http.fetch` / `$.http.stream`）

- 対応プロトコルは `http:` / `https:` のみ（WebSocket・生 socket は非対応）。body は文字列のみ。
- **`http.fetch`**: 応答 body を全量読み切ってから `{ status, ok, headers, text }` を返す。body 上限は 4 MiB（`Content-Length` 超過で拒否。`HEAD`・`204` / `205` / `304` を除く）。timeout の仕様は型定義に記載なし。
- **`http.stream(url, init?, { as?, signal? })`**: 応答 body を断片（`{ text }` または `as: 'bytes'` で `{ base64 }`）で stream し、末尾に `{ status, ok, headers }`（`text` は空、`.result` にも格納）を返す。ただし `fetch` と同じ 4 MiB 上限と timeout の制約下にあり、op event は `http.fetch` として発火する。1 つでも `http.fetch` を hook する plugin がいると body は 1 片にまとまる（型定義。2.1.336 実測: `*` hook 存在下で 1 片 + `{ status: 200, ok: true, headers, text: '' }`）。
- **長期接続（SSE の継続購読・再接続など）**: 4 MiB と timeout 制約があるため `$.http` ではなく `$.process.spawn` / `$.process.open` の子プロセス側に置き、再接続も子終了を検知して再起動する module 側ループで制御する。
- **ポリシーと Unix socket**: 組織の web-fetch policy に従い、`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` 下では built-in request と `auth` 付き request が拒否される。`socketPath` で Unix domain socket 越しの HTTP 通信ができる（絶対パス、約 100 byte まで。redirect も同 socket、proxy 無し、`https:` は URL の host 名で TLS 検証）。

## 子プロセス（`$.process.run` / `spawn` / `open`）

### `$.process.run(argv, { cwd, env, stdin, timeoutMs })`

- プロセス終了後に出力をまとめて返す。`env` は host プロセス環境の上にマージされる（`spawn` も同様）。
- stdout / stderr は各先頭 4 MiB 上限（超過時は `isStdoutTruncated` / `isStderrTruncated`）。
- `timeoutMs` は既定 30 秒・最大 10 分。バックグラウンドに残って書き続ける子がいると timeout まで返らない。実測: stdio を ignore して detached で孫プロセスを起動し即終了する子なら孫を待たずに返却（25〜26 ms、2 回。孫が turn 後も生存していたことを 1 回確認）。
- git 実行時は repo hooks が無効化される。signal で終了した子は `exitCode: 1`（実測）。

### `$.process.spawn({ argv, cwd, env, input })`

- 出力を `{ stream, text }` の断片で stream し、終了時に `{ code, signal }` を返す。
- ループ脱出・`return()`・`next.signal` abort・module unload で子が kill される。hook が return しても子は生存するため、終了させるにはループを終える。
- `input` は 1 回書き込んで即 stdin を閉じる。`input` 省略時は最初から閉じている（2.1.336 実測: `spawn({ argv: ['cat'] })` は出力なしで 4 ms で終了）。継続的に stdin へ書き込む場合は `process.open` を使う。
- 子実行後に上位 plugin が deny すると「実行済みだが plugin が結果を伏せた」旨で reject される。

### `$.process.open` と双方向 5 動詞（2.1.336 から）

`spawn` と同じ request（`input` 除く）で子プロセスを起動し、stdin・stdout / stderr を開いたまま `{ token, pid }` を返す（実測: token は `tok_` + 48 桁 16 進文字列）。2.1.334 / 2.1.335 には存在せず呼ぶと `$.process.open is not a function` の TypeError になるため、使う mod は `engines: { "claude-code": ">=2.1.336" }` を指定する。

| メソッド | 役割と制限 |
|---|---|
| `send({ token, text })` / `send({ token, base64 })` | 1 回 4 MiB まで呼び出し順に書き込み。待機が 256 件または 16 MiB を超えると reject |
| `end({ token })` | stdin を閉じる |
| `read({ token, as? })` | 次の 1 piece（`{ stream, text }`、`as: 'bytes'` で `{ stream, base64 }`）、子終了後は `{ exit: { code, signal } }` |
| `signal({ token, signal, to? })` | signal を送信。`to: 'group'` で子が率いる process group 全体へ送る |
| `close({ token })` | 子プロセスツリーごと終了させる |

2.1.336 / 2.1.337 での実測挙動:
- **piece の粒度**: 子の書き込み単位であり、行単位でも `send` 単位でもない（3 回 `send` した後の `read` で 1 行目のみ返り、残り 2 行が次 `read` で 1 piece になった）。非 UTF-8 byte を text 読みすると U+FFFD に置換される。
- **token の所有権と寿命**: 開いた hook の返却後も子は生存し、同一 load の別 hook（`turn.start`・`command.run`）から同じ token で操作できる。exit 読み取り後・`close` 後、および別 plugin が渡した token は `<plugin>: process.<動詞>: takes a token this hooks module holds open (host check)` で reject。寿命はその load に紐づき、hot-reload・`/plugin disable`・`-p` 完了・`/exit` で子は終了する（型定義では worker 喪失時も終了）。
- **process group の終了**: `close` と `signal(..., to: 'group')` は `sh -c 'sleep A & sleep B; wait'` の `sh` と 2 つの `sleep` すべてを終了させた。`signal` 終了後の `read` は `{ exit: { code: null, signal: 'SIGTERM' } }`。
- **op event としての見え方**: `open` と各 `send` は `process.spawn` としても発火し（`e.child` に `hch_<uuid>`、`send` は `input` に text、非 UTF-8 byte は `base64` 含む）、`input` の書き換えや特定 `send` のみの `{ deny }`（`$.process.spawn: <理由>` で reject、子は次の `send` を受け付ける）が可能。名前指定 hook の `process.open` / `send` / `end` / `read` / `signal` / `close` には `{ token, subject: { argv, cwd, pid } }` + 各動詞固有欄が渡る。`on('*')` は `open` / `send` を `process.spawn`、`read` を `process.read` として捕捉する（2.1.337 実測、claude-ccmsg の findings `2026-12-07-pipe-stage1`）。

## 時間予算（`HookBudget`）と中断・再入

- **1 hook あたりの予算**: hook 自身のコード実行時間の上限（`HookBudget.ms`）は JIT の無い build で 40 秒、それ以外で 10 秒。実行時の値は `next.budget.ms` で読む。2.1.339（macOS arm64）は 40000 で、2.1.337 は 10000（実測）。`$` 呼び出しと `next(e)` の待機時間は計測対象外だが、`$.clock.sleep` は計測される。実測では `$.process.run` の 40 秒待機や during 配置での `next(e)` 20 秒保留は予算超過しなかった。
- **JIT なしの実行速度（2.1.339 から）**: mod 自身のコードは JIT なしで走る。同じ計算を `session.start` hook で測ると、再帰の fib(32) が 11 ms → 146 ms（約 13 倍）、剰余の loop 2000 万回が 117 ms → 242 ms（約 2 倍）、`JSON.stringify` + `parse` 20 万回が 86 ms → 102 ms、100 万個の文字列の join / split が 150 ms → 190 ms（2.1.337 → 2.1.339 実測）。関数呼び出しの多い重い計算は `$.process.run` か `$.wasm.compile` に出す。
- **module 内の素の Promise 待機（2.1.337 実測、予算 10 秒の版）**: その hook 自身が開始した `$` 呼び出しが未決の間は計測されず、そうでなければ計測される（例: 別 hook が開始した処理の完了を待つ Promise）。実測（`command.run`・`tool.call`、claude-ccmsg の findings `2026-12-05-process-open-stdio` / `2026-12-07-pipe-stage3`）: 同一 hook 内で始めた `$.process.read` ループが解決する Promise の 12 秒待機は超過しなかったが、`session.start` hook が始めた読み取りループが解決する Promise を `tool.call` hook で待つと予算の 10 秒で `hook failed closed` になった。常駐子プロセスとのやり取りを別 hook から待つ場合は、待機時間を予算（10 秒の build を含めるなら 10 秒）より十分短く設計する。
- **超過時の挙動（実測）**: `$.clock.sleep` で予算より長く待つ `tool.call` hook は、予算の時点で打ち切られる。`.catch` が無ければ 2.1.337 では `tool.call hook skipped: ran past its 10s budget` となってスキップされ core へフォールバックする（`$.tool.register` の tool なら許可ダイアログが出て Yes で `no tool.call hook answered`）。`.catch` があればその handler が `next.error: { kind: 'timeout', budget: <catchMs> }` で呼ばれ、debug log は `hook failed closed: <plugin>: errorKind=HooksError ... (tool.call; its .catch answered)`。handler の猶予（`HookBudget.catchMs`、`next.budget.ms`）は 2.1.339 で 15000、2.1.337 で 1000（2.1.339 は 40.0 秒、2.1.337 は 10.0 秒で handler が呼ばれた）。signal を無視して走り続けると debug log に `hook overran: <plugin>: still running 5000ms after its budget ran out; ignores its signal` が出る。
- **ユーザー Esc 中断（実測）**: hook が `$.process.run` を待つ間に Esc が押されると、`$.process.run` は `aborted` で即 reject して子が kill され、`next.signal.aborted` が `true`、`turn.complete` は `reason: 'aborted'` になる。
- **その他**: `$.clock.every` 等の callback から呼んだ `$` は同 plugin の `*` hook には現れない（実測）。plugin の reload・削除後も残存して走っている hook からの `$.agent.register` は拒否される。

## 外部プロセスとの接続パターン

```mermaid
flowchart TD
  Start["外部と通信したい"] --> Q1{"常駐プロセスが必要?"}
  Q1 -->|"いいえ (1回往復)"| Q2{"通信先の種類"}
  Q2 -->|"CLI コマンド"| Run["$.process.run (最大10分, 4MiB)"]
  Q2 -->|"HTTP / UDS HTTP"| Fetch["$.http.fetch (socketPath 可, 4MiB)"]
  Q2 -->|"別 Claude session"| Send["$.session.send (同一 CONFIG_DIR)"]
  Q1 -->|"はい (session 寿命)"| Q3{"通信の向き"}
  Q3 -->|"外 -> mod の片方向 stream"| Spawn["$.process.spawn (stdout を for await)"]
  Q3 -->|"双方向 (stdin 継続書込 + stdout 読取)"| Open["$.process.open + send / read (2.1.336+)"]
  Q3 -->|"簡易ファイル連携"| Poll["$.clock.every + $.fs.read"]
```

| 形態 | 使う API | 向き |
|---|---|---|
| CLI を 1 回実行 | `$.process.run(['tool', 'sub', ...])` | 往復 1 回 |
| session 寿命の監視子を持つ | `session.start` から `$.process.spawn` し `for await` で出力を購読（hook は待たずに返す） | 外 → mod（stream） |
| session 寿命の子と双方向通信 | `session.start` で `$.process.open` し token を保持して `send` / `read`（2.1.336 から） | 双方向 |
| HTTP / UDS サーバーへ問い合わせ | `$.http.fetch(url, { socketPath })` | 往復 1 回 |
| ファイルを定期監視 | `session.start` から `$.clock.every(ms, () => $.fs.read(...))` | 外 → mod |
| 別 Claude Code session へ送信 | `$.session.send({ to, text })` | mod → 別 session |
| OS 通知 | `$.ui.notify(text)`（届かなければ `$.ui.toast` へフォールバック） | mod → 人 |

`$.process.spawn` で session 寿命の子プロセスを持つ例（型定義の例と同形）:

```ts
on('session.start', async ($, e, next) => {
  const started = await next(e)
  void (async () => {
    const child = $.process.spawn({ argv: ['some-watcher', e.cwd] })
    for await (const { text } of child) $.ui.log(text, { to: 'debug' })
  })()
  return started
})
```

## 2026-10-14 時点の未確認事項

- `http.fetch` の `socketPath` の説明 `"one per session, in a private directory"` の正確な意味（任意の UDS に接続できるのか制約があるのか）。
