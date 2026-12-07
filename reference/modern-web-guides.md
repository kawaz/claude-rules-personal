# モダンな Web 標準の実装ガイドを引く

HTML / CSS / クライアント側 JS で UI を実装・修正する前に、該当する機能の実装ガイドを引く。Google Chrome チームの modern-web-guidance (dialog, popover, anchor positioning, container queries, view transitions, scroll-driven animations, forms, アクセシビリティ, Core Web Vitals, セキュリティ, passkeys など約 200 本) を、kawaz の private リポジトリ `kawaz/modern-web-guides` に取り込んである。ブラウザ標準機能で書く手順と避けるべき書き方が 1 機能 1 ファイルでまとまっている。

置き場: `~/.local/share/repos/github.com/kawaz/modern-web-guides/main/`

## 引き方

1. 置き場の `index.md` をキーワードで Grep する。キーワードは UI 部品や機能の英語名詞 (`dialog`, `tooltip`, `table`, `scroll`, `validation`, `LCP` など)。1 回で当たらなければ同義語でもう 1 回引く。
2. 用途の説明が作業に合う行の `guides/<category>/<id>.md` を Read する。複数の機能にまたがる作業は機能ごとに引く。
3. ガイド本文に出てくる他ガイドの id も、同じく `index.md` で引ける。
4. 実装したら、読んだガイドの MANDATORY と DON'T に照らして確認する。

`index.md` の各行にある数字は本文のトークン数。`accessibility` / `security` / `performance` のような分野全体のガイドは 1 万を超えるため、個別機能のガイドで足りるときは読まない。合うガイドが無ければ、無理に近いものを当てはめずに進める。

worker に webui 実装を委譲するときは、置き場のパスとこの引き方を委譲プロンプトに明記する。

上流の CLI (`npx modern-web-guidance`) は検索クエリを外部へ送信するため実行しない。

## 対象ブラウザの読み替え

ガイドは「Baseline Widely available でない機能には fallback を付ける」前提で書かれている。kawaz の webui の対象は最新の Chrome と Safari のみ (memory の `webui-modern-platform-first`) なので、次のように読み替える。

- 最新の Chrome と Safari の両方で使える機能: fallback も polyfill も付けない。
- どちらかで使えない機能: ガイドの fallback に従う。ただし外部依存の追加や数十行超の大きな fallback になる場合は、付ける前に kawaz へ確認する。

プロジェクトの CLAUDE.md や DR に対象ブラウザの定めがあれば、そちらを優先する。

## 置き場が無い・古いとき

- 置き場が無いマシンでは、reference の `vcs/jj-colocate-setup` の「既存リポジトリの clone」に従い `kawaz/modern-web-guides` を clone する。
- 上流の版を上げる手順は置き場の `README.md` にある (`./sync.sh latest` で最新版を確認し、版を書き換えて `./sync.sh` を実行)。
