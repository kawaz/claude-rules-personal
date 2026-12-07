---
name: ai-cli-pass-long-text-by-file
description: AI が長文 (メッセージ本文・state・issue 本文) を渡す CLI は、引数や stdin ではなくファイルパスで受ける
metadata:
  type: reference
---

AI が長文を渡す kawaz 製 CLI (ccmsg 本文、Jev の state、issue 本文など) は**ファイルパスで受ける** (必須なら位置パラメータ、任意なら `--body-file <path>` 等のオプション)。AI は `Write` tool で本文をファイルへ書いてからパスを渡す。

## Why

- 引数渡しは AI がシェル文字列を組み立てるため、ダブルクォート内のバッククォートがコマンド置換されたり、`$`・`!` 展開や glob エラーが起きたりする ([ccmsg-backtick-command-substitution](ccmsg-backtick-command-substitution.md))
- stdin 渡しもパイプ手前 (`echo '...' |` や heredoc) で引用が必要になり事故の場所が変わるだけ (シングルクォートは本文中の `'` で壊れる)
- `Write` tool は JSON パラメータで本文を受けるためシェル展開を通らずエスケープ責務がゼロになり、transcript に残るのもパスだけでコンテキストを節約できる

## 適用方法

- `-` (stdin の特別扱い) は用意しない (人間が手動で使う時は `/dev/stdin` を渡せば済む)
- 入力ファイルの置き場はセッションの一時置き場 (`$TMPDIR`) とする。CLI は入力ファイルを消さず、片付けは呼び出し側の責務にする
- 一時置き場はパスで発火する hook (`docs/issue/` の access guard 等) の監視対象外に置く
- transcript から本文を追えなくなるため、送信内容は CLI 側のログ (room log 等) に残す
