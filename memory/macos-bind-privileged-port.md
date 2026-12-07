# macOS で特権ポートを特定 IP に bind できない時は全 IF listen と `remote_ip` で絞る

macOS は非 root プロセスによる「特定 IP + ポート 1024 未満」の bind を許さず、ワイルドカード bind のみ許可する。tailnet IP へ bind 固定して到達性を絞る設計は、非 root のままでは 443 / 80 で成り立たない。

- 全インターフェースで listen し、送信元 IP の matcher を一次防御にする (Caddy なら `remote_ip` matcher + `abort`。例は `caddy-app-proxy` リポジトリの Caddyfile の `tailnet_only` snippet)
- root の LaunchDaemon で特定 IP へ bind するより安全側 (root 実行すると `~/.aws` 等の秘密へ root 権限で触れることになる)
- Caddy では `abort` が既定順序で `handle` / `reverse_proxy` より後に評価されるため、global options に `order abort first` を置く (無いと host 一致リクエストが送信元検査に届かず応答してしまう)
