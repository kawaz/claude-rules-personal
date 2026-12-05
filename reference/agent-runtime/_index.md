# エージェント実行環境の運用

- [event-driven-alternatives](event-driven-alternatives.md) — sleep / polling の代替 primitive を言語・環境別に引き、正当な例外 4 種を判定する。
  sleep で待つ, polling, event-driven, 完了を待つ, Monitor tool, fswatch, inotify, wait $pid
- [playwright-chrome-profiles](playwright-chrome-profiles.md) — playwright-cli を Chrome Beta の複数プロファイルに attach する手順と後始末・トラブル対処。
  playwright-cli, PLAYWRIGHT_MCP_EXTENSION_TOKEN, Chrome プロファイル, ブラウザ自動化, attach --extension, タブグループ, Playwright Extension
- [auto-mode-classifier](auto-mode-classifier.md) — auto で始まるモデル、classifier が読むもの、`autoMode` の 4 区分、check できなかった action での `claude -p` の終わり方、プロジェクト固有の完全一致 allow (`settings.local.json`)、誤拒否の直し方。
  auto mode, classifier, Blocked by classifier, Auto mode could not check some actions, auto_mode_unchecked, no_verdict, no_check_in_session, is_error, exit 1, CLAUDE_CODE_DISABLE_UNCHECKED_ACTIONS_ERROR, This command requires approval, auto に入らない, Manual で始まる, haiku, canEnterAuto=false, server_no_result, We're changing auto mode, billed classifier, removes this fallback, Credential Materialization, Secret-Store Writes, autoMode, environment, allow, soft_deny, hard_deny, /auto-mode-setup, settings.local.json, permissions.allow, 完全一致, Edit(//, ~/ と / の違い, symlink の綴り, 誤拒否
