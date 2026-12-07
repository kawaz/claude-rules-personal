# sleep / polling の代替と例外

症状と自警の正本は `sloppy-ai-patterns` rule (常時ロード)。本書は「代わりに何を使うか」と「いつなら許されるか」の詳細をまとめる。

## sleep / polling の代替 (言語・環境別の高レベル primitive)

| 環境 | 推奨 |
|---|---|
| shell | `inotifywait` (Linux), `fswatch` (macOS), named FIFO の `read` による blocking, `wait $pid` での子プロセス終了待ち, signal trap |
| Rust | `tokio::select!`, `notify` crate (file watch), `tokio::sync::Notify`, channel, `signal_hook` |
| JavaScript / Node | `await`, `Promise`, `EventTarget`, `AbortSignal`, `fs.watch` |
| Python | `asyncio` (`await`, `wait_for`), `selectors`, `inotify_simple` |
| Go | channel + `select`, `context.Done()`, `fsnotify` |
| Claude Code 自身 | **Monitor tool** (`tail -f` + grep / inotify / WebSocket frame 等を event stream として扱える)、`Bash` tool の `run_in_background` + 完了通知 |
| HTTP / API | Server-Sent Events (SSE) / WebSocket / long polling (server 側で blocking)。純粋なポーリングは最終手段 |

event-driven を優先する理由:

- **完了時刻を取りこぼさない**: polling は最大で次の poll 周期ぶん遅延する。event-driven なら真の状態遷移の瞬間を観測できる
- **間隔値の根拠が不要**: 短すぎれば idle 占有や false negative、長すぎれば反応性低下や外側タイムアウトを招く。event-driven ならこのトレードオフ自体がなくなる
- **race を見逃さない**: poll 間に「進んで戻った」遷移は polling では観測できない

## sleep / polling が正当な例外

- **真の定期実行**: cron / heartbeat / health probe のように「N 秒ごとに状態を確認する」こと自体が要件の場合。「待ち」ではなく「定期処理」という別カテゴリ
- **外部 API がポーリングしか提供していない**: サーバ側が event push を実装していない第三者 API。間隔は rate-limit や exponential backoff で正当化し、根拠を明記する
- **テスト中の deterministic sleep**: 時刻依存挙動のテストで、明示的に N 秒経過後の状態を作る場合 (時間そのものがテスト入力)
- **デバッグ時の一時コード**: 「まず動かしたい」段階の WIP コード。commit / push 前に event-driven へ置き換える

## 新パターンをここに足すときの様式

「症状 / なぜ駄目 / 代替 / 例外 / AI 自警」の 5 項目で書く。rule 側 (常時ロード) には症状と自警の約 10 行だけを置き、代替表と例外は本書に置く。
