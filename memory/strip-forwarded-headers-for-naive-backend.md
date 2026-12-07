# 転送ヘッダを誤認する backend には reverse proxy で全転送ヘッダを剥がす

backend が `X-Forwarded-For` 等を実クライアント情報と取り違えて認可やログを誤る場合は、Caddy の `reverse_proxy` で転送ヘッダをすべて剥がし、127.0.0.1 からの直接接続として見せる。

```caddyfile
reverse_proxy 127.0.0.1:8080 {
	header_up -X-Forwarded-For
	header_up -X-Forwarded-Proto
	header_up -X-Forwarded-Host
	header_up -X-Real-IP
	header_up -Via
	header_up -Forwarded
}
```
