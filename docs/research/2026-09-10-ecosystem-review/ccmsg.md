# エコシステムレビュー指摘 — ccmsg / ccmsg-protocol (v2)

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/10)

9/8 開始から 2 日間で 139 コミット、src 19.3k 行、test 36 ファイル 14k 行。DESIGN §11.3 の「増やさないもの M1〜M6 をテストで固定する」がすべて実装されている（`no-role-branch.test.ts` が M1、`periodic.test.ts` が M3、`instance.test.ts` に M4 / M6、`single-push.test.ts` と `topics.test.ts` に M5）。時計を instance に注入して進め、WS が閉じるのを観測するテスト（期限の決定的テスト化）や、契約リポジトリの fixture を daemon のテストが直接読む形（§11.1）も組み込まれている。`ccmsg-protocol` は 1.1k 行と `conventions.test.ts`（表記規約の機械検査）で構成される。open issue 7 本はすべて 9/9 起票（設計 4 / bug 3）。webui は別リポジトリで着手したばかりのため未確認。

## 指摘一覧

### C-1 ★2 契約の版付けを設計段階に合わせる

- 指摘: 9/9 の 1 日だけで `@ccmsg/protocol` を 1.0.0 → 1.4.0 と 4 回 minor bump している。設計中の契約に semver minor を連打すると、後からどの minor が破壊的だったかを辿れなくなる。実際 1.2.0（`endpoint` の optional 化）では消費側の型が変わっている。
- 修正案 (裁定待ち): v2 が確定するまでは `0.x` または `1.0.0-alpha.N` で運用し、ccmsg 側の依存は `workspace:` か exact pin とする。1.0.0 は daemon の主要経路がこの契約で e2e を通った時点で打つ。

### C-2 (削除)

- v13 で挙げた「mesh の信頼の根が実装ではまだ無い」は取り下げた。mesh は wss のみで、TLS 終端は `canddy-app-proxy` が担い、認証は passkey（人）と peer-auth（instance）の設計が完了して実装段階にある。issue `mesh-tls-trust-root` に作業 3 件が既に整理されており、tailnet が経路到達性だけで認証を保証しない点も設計（canddy §7 の二層構造）に明記されている。

### C-4 ★2 dump / TL におけるサブエージェント (sidechain) の扱い

- 指摘: `claude-session-analysis` から引き継ぐ論点である。統括が委譲した worker の thinking / response を diary 用 dump にどう出力するか（統括の turn として畳む / 別セッションとして分ける / 除外）は日記の「私」が誰かに関わるため、dump の設計判断として決める必要がある。
- 修正案: 実機の jsonl でサブエージェントの記録形式（同一 jsonl に `isSidechain` で混ざるか、別ファイルか）を確認して findings に残し、dump の出力仕様（DESIGN §3.3 の transcript fold の隣）に「sidechain の扱い」を 1 節追加する。既定は「統括の turn には畳まず、A (Agent) の子として 1 段インデント」が日記として読みやすい（裁定待ち）。

### C-5 ★2 テストが spawn した daemon が孤児として残る

- 指摘: issue `test-spawned-daemons-outlive-the-run`（9/9）。テスト基盤の問題であり、CI で残存すると次回実行の socket / port と衝突し、flaky に見える失敗を引き起こす。hyoui の H-1 と同じ経路を辿って flaky ラベルが付く前に潰すべきである。
- 修正案: `test/harness.ts` で spawn した daemon を `afterAll` で確実に SIGTERM → 猶予 → SIGKILL し、残存プロセスを harness 自身が検出して fail にする（残っていたらテスト成功としない）。これにより DESIGN §8.5（停止の順序）をテストで踏む形にもなる。

### C-6 ★2 「instance は対等、セッションは優劣付き」を前提に書く

- 指摘: mesh（§7）は instance 同士を対等に扱い、どこに繋いでも全体が見える構造である。一方、セッション間の会話規約（P-32）は優劣付きだが、これは plugin の skill 側にしか書かれていない。この 2 層の違いは kawaz の実体験（対等な会議が崩れたため優劣付きとし、複数ホストは対等に統合）に由来する判断だが、DESIGN に記載が無い。
- 修正案: DESIGN §2 の前提に「instance 間は対等（どの instance に繋いでも同じ集合が見える）。一方、セッション間の会話は対等ではなく、受け取り規約は plugin の skill が定める（基本サブエージェント扱い、社交辞令なし、人へのリレー報告なし）」を 1 行追加する。後発が mesh の対等性を会話規約まで拡大解釈するのを防ぐ境界になる。

### C-3 ★1 DESIGN-ja.md の hard-wrap

- 指摘: 69KB の設計文書が全面的に hard-wrap されている。`no-hard-wrap` は rule / skill / docs のファイルを対象に含む。
- 修正案: v2 の設計が落ち着いたタイミングで 1 回 reflow する（§12 の裁定表は表形式のため影響なし）。英訳ペアの `DESIGN.md` も同時に整える。
