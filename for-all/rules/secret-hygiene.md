# Secret 取扱

## 原則: `op run` で透過的に渡す

機微情報 (`TOKEN` / `PASS` / `SECRET` / `KEY` / `CREDENTIAL` / 認証鍵) は `op run` の環境変数インジェクト経由で渡し、AI が生値を直接扱わない。

`op run` はデフォルトで子プロセスの stdout / stderr に現れた機微値を `<concealed by 1Password>` へ置換する (値ベースの後処理マスク、フィールド種別 CONCEALED / STRING 問わず)。子プロセス内では実値が渡るため API 呼び出し等は正常に動き、`--no-masking` を付けない限り出力を AI が読んでもコンテキストに露出しない。

- **NG**: `SOMEVAR=$(op read "op://...")` はマスクフィルタを通らず生値がシェル変数に入り、AI・ログ・履歴へ露出する。`op://` 参照は env に書いて `op run` 経由で渡す
- 具体手順 (env-file の書き方、`--no-masking` の使い分け) は reference の `op-run-secret-injection` ([[knowledge-guide]] のパス) を読む

## 反応すべき機微キーワード・ファイル

以下を扱う前に、`$()` 直展開をしていないか・`op://` 参照経由になっているかを確認する。

- 大文字略語 (単語境界マッチ): `TOKEN`, `PASSWORD`, `PASS`, `SECRET`, `KEY`, `CREDENTIAL`, `AUTH`, `PRIVATE` (`keyword` / `keymap` 等の一般語や `PUBLIC_KEY` は対象外)
- ファイル・パス: `.env*`, `*.pem`, `*.key`, `id_*` (SSH 鍵), `*credentials*`, `*secret*`

## ユーザが直接 credential を貼ってきた場合

Claude 側で勝手に rotate / revoke せず、kawaz に以下を依頼する。

1. **1Password への登録**: 該当 credential を vault に保存し、以降は `op://...` 参照へ切り替える
2. **セッションログの清掃**: 当該セッションの jsonl から該当値を削除する (残ると後続セッションで再露出する)
