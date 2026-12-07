# `bun install` が IPv6 断で止まる時の回避 (localhost レジストリ proxy)

## 症状

`bun install` / `bun add` が "Resolving dependencies" で止まる。`lsof -p <pid>` で registry (Cloudflare の `2606:4700::...`) への TCP が `SYN_SENT` のまま、`curl -6 https://registry.npmjs.org/` はタイムアウトし、`curl -4` は 200 を返す (LAN の IPv6 上流が死んでいて RA だけ生きている状態)。

bun 1.3.x は IPv6 ブラックホールでも IPv4 へフォールバックせず、`--dns-result-order=ipv4first` も install の fetch には効かない (`--offline` は未キャッシュのパッケージで使えない)。

## 回避手順

Node (v20+、Happy Eyeballs で IPv4 へフォールバックする) で localhost のレジストリ proxy を立て、`bun` に `--registry` で向ける。JSON 内の tarball URL も自分宛てに書き換える必要がある。

```js
// $TMPDIR/bun-registry-proxy.mjs
import { createServer } from "node:http";
const UPSTREAM = "https://registry.npmjs.org";
const PORT = Number(process.argv[2] ?? 4873);
const SELF = `http://127.0.0.1:${PORT}`;
createServer((req, res) => {
  fetch(UPSTREAM + (req.url ?? "/"), { headers: { accept: req.headers.accept ?? "*/*" } })
    .then(async (upstream) => {
      const type = upstream.headers.get("content-type") ?? "application/octet-stream";
      if (type.includes("json")) {
        const text = (await upstream.text()).replaceAll(UPSTREAM, SELF);
        res.writeHead(upstream.status, { "content-type": type }); res.end(text); return;
      }
      res.writeHead(upstream.status, { "content-type": type });
      res.end(Buffer.from(await upstream.arrayBuffer()));
    })
    .catch((cause) => { res.writeHead(502); res.end(String(cause)); });
}).listen(PORT, "127.0.0.1");
```

```bash
node "$TMPDIR/bun-registry-proxy.mjs" 4873 > "$TMPDIR/bun-registry-proxy.log" 2>&1 &
bun add --registry http://127.0.0.1:4873 <pkg>
# tarball URL ごと既定表現 (空文字) に戻す (区切りは #。s{}{} は zsh で中括弧が壊れる)
# prefix だけ消すと相対値が残り CI の bun install が落ちる
perl -pi -e 's#, "http://127\.0\.0\.1:4873/[^"]*\.tgz", \{#, "", {#g' bun.lock
bun install --frozen-lockfile --offline   # "no changes" を確認
grep -c 127.0.0.1 bun.lock                # 0 を確認してから commit
kill %1
```

lockfile の `127.0.0.1` を消し忘れると proxy URL がコミットされる。恒久対策は IPv6 経路の修復 (`networksetup -setv6off Wi-Fi` で一時停止も可、管理者操作)。
