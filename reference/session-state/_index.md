# セッション引き継ぎの索引

既定は旧セッションが生きたまま渡すライブ引き継ぎ ([handoff](handoff.md))。旧が生きていられない時や相手を今起こせない時だけ状態ファイル ([write](write.md) / [load](load.md)) を使う。

- [handoff](handoff.md) — 新セッションへ作業を渡す既定手順 (同 cwd へ `session` の `launch` で起こして本文を `send` で渡すライブ引き継ぎ、テンプレと継続作業指示の書式、閉じる範囲の分割、受け側のラベル分岐)。
  引き継ぎ, 新しいセッションに渡す, セッションを交代, session, launch, send で渡す, 引き継ぎの本文, 継続作業指示, 出どころラベル, 触らないで, 自分で閉じる, 引き継ぎを受けた
- [write](write.md) — 旧セッションが生きていられない時に状態ファイルを書く手順 (条件・前提チェック・保存先とテンプレ・10 セクション・compaction 前の力点)。
  pre-clear, pre-compact, 状態を保存, clear の前, compaction の前, ハーネス再起動, 状態ファイルを書く, latest.md を書く
- [load](load.md) — 状態ファイルを見つけて 1 回だけ引き継ぐ手順 (探す条件・場所・cwd 照合・鮮度チェック・`loaded_by` 記録)。
  セッション開始, latest.md, 状態ファイル, claude-session-state, loaded_by, clear の後, compaction の後, 旧セッションが落ちた
