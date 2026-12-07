---
name: ccmsg-backtick-command-substitution
description: ccmsg のメッセージ本文をダブルクォートで渡すとバッククォート部分がコマンド置換されて消える
metadata:
  type: reference
---

`ccmsg post` / `ccmsg reply` の本文を**ダブルクォートで囲んで渡すと、本文中のバッククォートがシェルのコマンド置換として評価される**。中身がコマンドとして実行されて失敗し、その箇所が空文字になったまま送信が成功するため気づきにくい。

```bash
# 壊れる: `docs/QUESTIONS.local.md` の部分が消える
ccmsg reply r318m1 "… `docs/QUESTIONS.local.md` は gitignore 対象 …"
```

`??` のような glob もエラー (`no matches found`) になる。

## 対処

- 本文でバッククォートを使わず、素のテキストで書く
- バッククォートを使う場合は全体をシングルクォートで囲む (ただし本文中に `'` を書けない)
- 送信後に `ccmsg read <room><mid>` で読み返すと欠落を検知できる

Why: エージェント間メッセージはファイルパスや識別子を含みやすくバッククォートを使いたくなるが、送信自体は成功するため相手が読むまで欠落が露見しない。
