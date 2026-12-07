# CLI 設計の好み

CLI (サブコマンド構成・`--help` の節構成・bool フラグ・引数位置・completion) を設計・変更する時は、reference の `cli-design/preferences` ([[knowledge-guide]] のパス) を読む。常駐プロセスを持つ CLI は同 `cli-design/daemon-subcommands` も読む。言語やパーサのデフォルトに無自覚に流れないため、好みの定義があることを常に意識する。

**実装 (option parser・振る舞い)・`--help` テキスト・completion 定義の 3 者は常に同時に追従させる。** 片方だけ更新して他が古くなるのは片面チェックの盲点 ([[self-written-rule-blind-spots]]) であり、3 者の整合を意識的に確認する。
