# プロセス再起動後の teammate は `agentId` 宛なら transcript 込みで再開できる

Claude Code のプロセスを再起動して resume すると、Agent tool で spawn した teammate は `ListAgents` に現れず、名前宛の `SendMessage` は reachable でないエラーになる。spawn 時に返った **`agentId`** (`a<name>-<hex>`) 宛に送ると、過去メッセージの transcript を持った in-process teammate として resume され、以後は従来どおり会話できる (2026-11-02 実測、96 メッセージの文脈を保持)。

- 再開後の teammate は再起動前の癖 (同一返信の重複など) も引き継ぐ
- 名前しか控えていないと復帰できないため、長く使う teammate は `agentId` を控える
- Workflow tool の `resumeFromRunId` が再起動後に効くかは未検証
