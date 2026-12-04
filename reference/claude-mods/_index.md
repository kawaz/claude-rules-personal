# Claude Mods (function hooks)

Claude Code の plugin が持てる TypeScript / JavaScript の hook module。engine の event と描画を `($, e, next)` の middleware で書き換え、外界へは `$` を通して届く。

- [overview](overview.md) — plugin の構成、`register`、pattern と tier、`next`、失敗の扱い、他の拡張手段との差。
  mod の基本, next.origin, pluginId, isOfficial, isByPerson, tool_use_id が origin に, hooks module の書き方, session.start の中で on(), on() is for register(), tier, fail open, command hook との違い, MCP との違い, on() の重複, registered twice without a matcher, $ itself is passed as an argument, PluginState, is not declared, 相対 import
- [develop](develop.md) — built-in mod 一覧、一時読み込みと `engines` の版範囲、validate (型検査・noun の列挙) / test / hot-reload、型定義。
  --plugin-dir, skills-dir, Turn on the mods Claude writes, claude plugin validate, claude plugin test, reload されない, 型が合わない, no implementation for session.start, engines, not loaded: needs Claude Code, engine-range-unsatisfied, error TS2322, outside its form, adds to $, --strict, Runs:, rows named, state kept, may register what it does not spell, names one hooks module per plugin, is not an event, hooks module did not load, is not an event of the engine's, declared again (shadowed), engines で古い版を外す, built-in mod 一覧, cc-plugin-, @builtin, Built-in タブ, reloaded in full, the set was refolded in part, /plugin disable で全部読み直される
- [events](events.md) — hook できる event の全一覧と選び方、1 turn の発火順、`-p` との差、`/clear` の意味論。
  event 一覧, 発火順, どの event で拾う, /clear を拾う, /clear を止める, /resume を拾う, session.load, session.state, busy / idle, waitingFor, compact の順, door compaction, /compact の出力を拾う, session.end unload, plugin を off にした時, Esc を拾う, 中断を拾う, session.stop, source と via, Interrupt hook, classic.Interrupt, interrupted_by, a hook may not register hooks, tool.offer, tool を隠す, tool.judge, classifier を覆す, agent.report, 報告を書き換える, prompt.change, ui.tip, tip を足す, ui.offer, upsell を消す, ui.pointer, vcs.detect, vcs.isolate, git 以外の VCS, worktree を作る, turn.recache, ui.title, ui.verbs, /model を拾う, busy 中の Enter, hot reload で重複, -p で動かない
- [capabilities](capabilities.md) — event ごとに読める・書き換えられる・文脈を足せる欄の表と、thinking の扱い。
  model に文脈を渡す, context を足す, additionalContext, additionalContext of the wrong type, isError が効かない, API error の表示文, 書き換えたのに効かない, 組織管理下で効かない, thinking を読む, tool.run, content で画像を返す, isEnd で turn を終える, tool.list, model の tool 一覧を変える, classic.Interrupt の欄, isOffered, breakPromptCache, decision を覆す, consumed, isScrolledBack, スクロールしているか, props.view, engine.create, noun が undefined, which it only observes, hooks module did not load
- [practices](practices.md) — mod 設計の選び方: 計測単位、subagent の見分け、状態の置き場、skill と tool の分担。
  mod の設計, 状態をどこに持つ, $.state の寿命, lasts: "transcript", resume で state を戻す, 最初の turn の前に注入, compact 後に足し直す, turn.step の書き方, skill と tool の分担, tool の description を短く, inputSchema の細則, bundle, 公式 README が古い
- [dollar-api](dollar-api.md) — `$` の noun ごとのメソッドと制限、noun の足し方、外部プロセスとの接続、`$.store`、state ライブラリ。
  $ で何ができる, noun を足す, $.session.load, $.session.info, messages({ name }), messages({ id }), append の name と data, wait: false, consent, called from a command.run hook, tool の traits, dispose(), $.store, $.http, $.process, $.process.open, stdin に書き続ける, 子プロセスと双方向, token, takes a token this hooks module holds open, $.process.open is not a function, $.http.stream, $.model.stream, $.agent.call, $.agent.limits, $.session.redact, $.session.machine, $.session.waitUntil, headless の終了を待たせる, $.fs.remove, $.fs.rename, $.fs.copy, $.process.hookEnv, $.ui.place, $.ui.view, $.prompt.paint, $.theme.set, $.vcs, $.wasm.compile, not person-initiated, no session is bound in this process, 4 MiB, 予算, ran past its 10s budget, compact 中の append, subagent に append, no running loop, $.tool.register, no tool.call hook answered, a mod's own call can't ask for it, ToolSearch, Text の折り返し, maxLines, wrap="clip", overflowX
- [dialogs](dialogs.md) — permission 等のダイアログで読める・割り込める・返せるもの、deny rule との優先関係。
  permission ダイアログ, ダイアログを外から答える, deny rule が効く, Elicitation
- [prompt-injection](prompt-injection.md) — `$.prompt.submit` と `asUser` の使い分け、外からの入力投入、書きかけの退避・復元。
  prompt を外から入れる, 人の入力として送る, 走行中の turn に割り込ませる, 書きかけの退避, 受け付けの確認
- [lab-setup](lab-setup.md) — 隔離環境での起動・trust・debug log、全 event を記録する観測 mod、peer socket 送信。
  mod を試す, 隔離環境, --debug, 全 event を記録, uds-send, 代役 API, ANTHROPIC_BASE_URL, 初回ダイアログを飛ばす, tmux
