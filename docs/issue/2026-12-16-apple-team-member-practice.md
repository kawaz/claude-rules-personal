---
title: "Apple Developer のチームに別の Apple ID を Developer の役割で招いて、見え方と個人キーでの notarize を試す"
status: open
category: idea
created: 2026-12-16
---

# Apple Developer のチームに別の Apple ID を Developer の役割で招いて、見え方と個人キーでの notarize を試す

依頼主の言葉 (2026-12-16): チームの管理の練習として、手元にある別の個人の Apple ID を開発者としてチームに登録し、どう見えるかや、その人の個人キーで notarize できるかを、気が向いた時に試す。今は急がない。

試すこと:

- [ ] 別の Apple ID を App Store Connect の「ユーザとアクセス」から Developer の役割で招き、招かれた側から見える物 (証明書・identifier・profile・キーの一覧、作れる物) を確かめる
- [ ] 招かれた側が「個人キー」(App Store Connect API の個人のキー) を作れるか、それで `notarytool` の notarize が通るか
- [ ] 招かれた側が Developer ID の証明書を作れるか (持ち主だけか、権限を付ければ作れるか)
- [ ] 分かったことを reference の `macos-signing` に反映する (チームの持ち主と開発者のアカウントを分ける時の手順)
