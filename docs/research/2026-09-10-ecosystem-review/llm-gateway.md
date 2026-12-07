# エコシステムレビュー指摘 — llm-gateway

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9)

強みは次の 5 点である。(1) README の「何をしないか」節で、前身（CLIProxyAPI）の実障害を根拠に介入最小化を言い切っている点、(2) DR-0014 の判定基準「core は provider の名前を 1 つも知らない」が実装でほぼ守られている点（core crate の非テスト部で provider 名が出るのは DR-0025 で正当化済みの `RequestOrigin::Codex` と `config.rs` の doc 例のみ）、(3) テスト密度の高さ（1,091 tests、`gateway.rs` は実装 1,870 行に対しテスト 5,200 行）、(4) CI が OS マトリクス + MSRV + `cargo-audit` を備え `just ci` が push gate になっている点、(5) findings の実測（TTL refresh on hit、nonce 遵守率 32.6% → 98%）で自身の DR を素早く覆せる点。

課題は「決めたのに実装が追いついていない DR」と「実装したのに未確定事項を閉じていない DR」の 2 点に集約される。

## 指摘一覧

### L-1 ★1 `README-ja.md` の翻訳ペア

- 指摘: 他リポジトリでは `README.md` / `README-ja.md` の翻訳ペアが標準だが、llm-gateway は日本語の `README.md` 1 本のみである。
- 修正案: `translation-pairs.md` の規約に従い `README-ja.md` を原本、 `README.md` を英訳に整備する。急がない。

### L-3 ★3 DR-0027 (keepalive replay) を Accept して着手するか、見送りを明記する

- 指摘: DR-0027 は 9/8 以降 Proposed のままである。未確定事項は 9/9 の findings で回答済み（再送は本文そのまま + `max_tokens=1` に確定）のため Accept できる状態だが、同日に合図方式のバグ修正（`keepalive-foreign-standby-fires-immediately`、`spent` 語彙追加）へ工数を投じており、DR-0027 が通れば丸ごと消える機能を直している。
- 併せて矛盾: `docs/issue/2026-09-08-keepalive-via-messaging-socket.md`（design、open）は合図の注入経路の改善案であり、DR-0027 の「合図方式を廃す」と両立しないにもかかわらず、同日に両方が open になっている。
- 修正案: DR-0027 を Accepted にして実装に入る。順序は §3（本文をファイルに置く）→ §1（replay）→ §6（観測に出す）→ §7（ccmsg 受け口と rules-personal の `llm-gateway-cache-keepalive` rule を廃止）とする。`keepalive-via-messaging-socket` は DR-0027 採択を理由に discard する。見送る場合は DR-0027 に見送り理由と再開条件を明記し、合図方式の修正を続ける根拠を残す。
- 旧 L-2（rule の 2 行圧縮）の統合: DR-0027 §7 で rule 自体が消えるため、圧縮は着手しないなら不要、着手するなら削除で済む。

### L-4 ★2 DR-0028 の「未確定 (実装前に確かめる)」を実装後に閉じる

- 指摘: DR-0028 は 9/9 に実装完了して決定 7・9 を追加したが、「未確定」節の 3 項目（子のログ配置とローテーション / 監督者が落ちた時の子の扱い / systemd 側の検証）が未回答のまま残っている。新 issue `daemon-restart-order-and-grace` と bug `service-status-running-false-while-loaded` はこの未確定部分の延長で発生している。
- 修正案: 3 項目それぞれについて実装の振る舞いを決定 10〜12 として DR に記す。「監督者が落ちた時の子」は実装を読んで道連れか孤児かの確定事実を書き、systemd が未検証なら「未検証、macOS のみ実証」と適用範囲外に明記する。本 DR は `cli-daemon-subcommands` reference の元ネタであるため、ここで閉じた結論は reference 側にも還元される。

### L-5 ★1 `gateway.rs` 7,070 行 / `llm-gateway-server/src/lib.rs` 4,089 行

- 指摘: DR-0014 は ingress / egress / exchange の三境界を定めたが、`gateway.rs`（実装 1,870 行）と server crate（単一ファイル）はその境界でファイル分割されていない。テストが厚いため急ぐ必要はない。
- 修正案: 次に `gateway.rs` を大きく触るタイミングで DR-0014 §1 の語彙に沿って分割する（ingress = server crate の parse / authorize、exchange = 観測フック）。テスト移動で diff が読めなくなるため、分割だけの PR は作らない。
