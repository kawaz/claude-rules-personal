# 通知と 1Password エラーの対応

## 音声通知 (ccmsg の say ツール)

作業の区切り・判断依頼・停止時など kawaz に音声で呼びかける時は、ccmsg の `say` ツールを使う。英単語や頭字語の誤読は `say` が発声直前に `${XDG_CONFIG_HOME:-~/.config}/ccmsg/say-dictionary.tsv` (`word<TAB>読み`) で補正するため、本文は普通に書く。誤読に気づいたら辞書に 1 行追加する (次回発声から反映)。

## 1Password エラー時の対応

git / jj / ssh の署名操作は通常タイムアウトしない。`1Password: failed to fill whole buffer` が出た場合のみ次を行う。

1. ccmsg の `say` ツールで「1Password のエラーで困ってます。気づいて！」と音声通知する
2. ユーザ在席と判断できる場合のみ、チャット本文で再試行の可否を尋ねる (推奨: 再試行、自由文回答可)
3. 不在推定時 (「離席する」「寝る」等の直前発言、`/remote-control` 中、フルオートモード) は問い返さず、音声通知だけ出して push をスキップし他の作業を続ける

jj 管理リポジトリでは `git.sign-on-push` により `jj git push` 時にまとめて署名するため、commit 時の 1Password エラーは無視し push 時のみ上記対応を行う。
