---
title: public リポに置く中身と質の取り決めを決める
status: open
category: task
created: 2026-12-07
origin: "claude-ccmsg のセッションでの kawaz の発言 (2026-12-07)"
---

# public リポに置く中身と質の取り決めを決める

## 概要

public リポに置くべきでない中身や質のものを置かないための取り決めを決める。文書の書き方の決まり (目線を読者で分ける等) の根幹に関わりうる。

## 背景

kawaz の発言 (2026-12-07、原文):

> あと、今の文書作成のルールの根幹にも影響するかもしれない話だが、そもそもpublicリポジトリに置くべきでない内容やクオリティは置かないなどの取り決めも別でいるかもですね。最近立てたリポジトリでは-dev付きのプライベートリポを作ってそこでは気にせずなんとさでも記録してもよく、publicリポに成果物として第三者が見て必要十分な内容とコードにして出すみたいなパターンや、QUESTIONやissueは .local. をつけてバージョン管理から外しても良いかなど。issueをもしlocalにするならlocai-issuseプラグインも直さないとなーなど。

同じ流れで出た、文書の目線の決まり (2026-11-30、原文):

> 何ならREADMEやデザイン（見るのは技術者ではあるだろうがレベルは期待できない新人や素人レベルも多いだろうからその程度の目線で）やマニュアル系もそうですね。drとかfindingsとかは技術者目線の言葉で良い。

今あるもの:

- reference の `dev-pub-repos`: 新しいプロダクトは `<name>-dev` の private リポで開発し、公開は `<name>` に出すパターン
- 既にある public リポ (開発の記録を public の中に持っているもの) で、何を置き何を置かないかの線は無い

## 論点

- 既にある public リポの扱い: `-dev` に分けるか、public の中で線を引くか
- `docs/QUESTIONS.md` と `docs/issue/` を `.local.` にして VCS から外す案
  - 外すと、public の履歴に裁定待ちのやりとりや思いつきのメモが残らず、書く側も気にせず書ける
  - 外すと、別の機械や clone から見えず、消えても戻せない。kawaz が作業するのは今は 1 台なので、見えないことは問題にならない (kawaz 2026-12-07)
  - issue を外すなら claude-local-issue plugin (INDEX の生成、archive への移動) の対応が要る
  - `-dev` を持つリポなら、issue と QUESTIONS を `-dev` 側に置く形もある
- 文書の種類ごとの目線 (README・DESIGN・MANUAL は新人や素人の目線、DR・findings は技術者の目線) を、どこに決まりとして書くか

## 受け入れ条件

- [ ] 上の論点に kawaz の裁定が出る
- [ ] 裁定を reference (`dev-pub-repos` か docs-authoring) と、要るなら rule に書く
- [ ] issue を `.local.` にするなら、claude-local-issue に依頼の issue を起票する
