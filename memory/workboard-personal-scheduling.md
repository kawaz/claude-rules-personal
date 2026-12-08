---
name: workboard-personal-scheduling
description: 翌日以降の予定・締切・「1 週間後に確認」は workboard-personal/main のセッションに ccmsg で送る
metadata:
  type: feedback
---

翌日以降の予定ができたら自分で抱え込まず、**`workboard-personal/main` で動いているセッション** (`peers` で `workboard-personal@main` を探す) へ ccmsg で送る。期日・タスク内容・条件・実行方法を書き、「期日になったら `session_id <自分の id>` を ccmsg で起こして (不在なら kawaz へ通知で可)」と添えると、当日に kawaz へ音声通知しつつ自セッションを起こしてくれる。

Why: kawaz のタスクと予定はすべてそこに集約され締切管理されている。各セッションが個別に cron や memory で抱えると漏れる。

適用: 例えば「旧環境の削除を 1 週間後に確認する」といった依頼は `workboard-personal` 側で予定 item として登録され、指定日時に通知・起床が走る (実例: 10/22 に登録した item は、1 週間後の 10/29 09:00 に通知して依頼元のセッションを起こす予定になった)。登録完了の返信が来たら ack を返す。
