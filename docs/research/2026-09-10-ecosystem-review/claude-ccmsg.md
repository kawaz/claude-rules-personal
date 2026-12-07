# エコシステムレビュー指摘 — claude-ccmsg (v1)

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9、depth 450 で 8/12 以降すべて確認)

4 週間で 450 コミット、daemon は src 20k 行 / test 31k 行、webui は src 16k 行 / test 26k 行と、テストが実装量を上回っている。DR 33 本、findings 25 本に加え、`docs/research/` には kawaz 本人の設計発言を逐語収録した一次資料があり、「DR はこれを正本として参照し、パラフレーズで意図が変質したらこちらが優先」と位置付けている。DR INDEX には全 DR に v2 での行き先（「契約に吸収」「webui へ移管」「置き換わる予定」「据え置き」）が付いており、v1 → v2 の移行計画を INDEX 自体が持っている。

DR-0032（作り直し）は webui 37k 行の負債を実測（全状態購読 7 個、参照 0 の export 37 個など）してから踏み切っており、`design-principles-audit`（9/8）では自身の DR 群を kawaz の設計規範で監査して 61 件の指摘を 13 commit で修正している。findings の半分（transcript の形、empty thinking signature、task notification の切り詰め、checkpoint rewind、messaging socket、ネイティブ `SendMessage` との比較）は Claude Code 内部の実測記録であり、ccmsg に閉じない資産価値がある。

## 指摘一覧

### V1-1 (訂正) 退役条件は DR INDEX が持っている

- v1 では「v1 の退役条件がどこにも無い」と指摘したが、DR INDEX の「v2 での扱い」列（契約に吸収 / webui へ移管 / 置き換わる予定 / 据え置き / 対象外）がそれに該当するため訂正した。残る作業は「v1 を止める条件」（例: v2 の webui が DR-0010/0020/0021/0022/0027 相当を備えた時点）を DR-0032 §2.2 か README の Status に 1 行追記するのみで、別 issue は不要である。
- README の「cmux-msg は parity まで維持」という記述は `cmux-msg` 退役済みのため書き換える（R-3 と同時）。

### V1-2 ★2 open issue 18 本を INDEX と同じ 4 値で仕分ける

- 指摘: 18 本の中に webui 機能要望（hover toolbar、session list sections、connection log id、keepalive pause button）と v2 設計（`multi-host-cluster`、`messaging-socket-direct-write`）が混在している。DR には 4 値で行き先が付いているが、issue には付いていない。
- 修正案: issue INDEX に「v2 での扱い」列を追加し、「v2 リポジトリへ移す（ccmsg / webui のどちらか） / v1 で対応 / discard」で仕分ける。移すものは v2 側に同名 issue を立てて v1 側を archive する（sonnet-medium で対応可能）。

### V1-3 ★1 「Proposed (実装済み)」の 3 本を閉じる

- 指摘: DR-0015 / DR-0025 / DR-0028 が「Proposed (実装済み)、webui へ移管 (裁定待ち)」のまま止まっている。実装済みなら Accepted とすべきであり、移管先決定まで Proposed のまま残す理由が無い。
- 修正案: 3 本を Accepted にして「webui へ移管」の注記だけ残す。別途裁定待ちの中身があるなら `QUESTIONS.md` へ移す。

### V1-4 ★1 `docs/inbox/` の運用を rules-personal 側へ

- 指摘: 「kawaz が雑なメモ・指示を置き、AI が手が空いた時に拾って issue 化か即対応し、処理後は削除する」という運用が v1 リポジトリの README にしか書かれておらず、v2 リポジトリや他リポジトリに同じ経路が無い。
- 修正案: 使い続けるなら `reference/docs-authoring/docs-layout.md` に `docs/inbox/` を「先行運用」として 1 節追加する。使わないなら v2 へ持ち込まず廃止する（裁定待ち）。
