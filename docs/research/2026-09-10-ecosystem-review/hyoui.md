# エコシステムレビュー指摘 — hyoui

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9、depth 350 で 5 月末以降を確認)

強みは次の 4 点である。(1) DR INDEX に Status 列（✅ 実装済 / 🟡 部分 / ⬜ 未実装 / 🔁 Superseded）を持ち、DR と実装の双方向整合を INDEX 自体で表現している点（`design-impl-bidirectional-check` の実装例として他リポジトリより進んでいる）、(2) CLAUDE.md に介入判断 self-check と「最低 3 カテゴリ（alt screen / line-oriented / REPL）で検証」「観測道具にバグがあれば最優先で直す」という検証規律を持つ点、(3) 実際にやらかした anti-pattern を名指しで記録している点、(4) テスト 1,184 本と findings 21 本（PTY / signal / job control の実測記録は資産）を備える点。

一方の課題は、検証主義を掲げながら CI の恒常 red を隠している点と、CLAUDE.md が rules-personal の当日の再編に追随していない点である。

## 指摘一覧

### H-1 ★3 CI の恒常 red を止め、flaky 系 issue を `test-integrity` の形で片付ける

- 指摘: `ci.yml` の `ignored-tests` ジョブに `continue-on-error: true` が付いており、issue `2026-07-26-bug-ignored-tests-job-permanently-red` の直近 12 run 集計では ubuntu・macOS ともに 100% fail である。flaky ではなく恒常 red であり、ubuntu 側は毎回 31.0s でテスト内 deadline hang、macOS 側は 0.14〜0.28s で即死する決定的失敗になっている。issue は 8/21 に wip となったまま 8/24 に「flaky サンプル 4 件目」を追記して停止している。他にも `06-02 flaky-serve-propagates-child-exit-code`・`07-03 macos-ci-flaky-pty-tests`・`07-25 flaky-serve-ro-lock-acquire-rejected` が open のままであり、当日ようやく常時ロードへ昇格した `test-integrity` の最大の違反者が、検証主義を掲げる主力プロダクトになってしまっている。
- 修正案: (1) 緑を作るためではなく red を可視化するために `continue-on-error` を外す。(2) 恒常 fail の固定 2 本（`serve_backpressure_disconnects_slow_client` / `notify_default_does_not_resume_self_stopped_child`）は `#[ignore = "<理由 + issue ref>"]` で明示 skip にし、ignored ジョブが本当に flaky なテストだけを回す状態に戻す。(3) 4 本の issue それぞれについて `reference/testing/flaky-accountability` の 5 項目を埋める作業を worker（opus-high、実機必須のため macOS 側は kawaz 手元）に委譲し、埋まらないものは「調査未完了」として真因調査に戻す。順序は (1)(2) でゲートを復活させた後に (3) を実施する。

### H-2 ★1 open issue 42 本の棚卸し (注記: 停滞は目的達成による優先順位低下、kawaz 談)

- 指摘: 8/25 以降更新が無い。ccmsg v2 が `hyoui input` に依存し始めたため、hyoui の停滞は ccmsg に波及する。
- 修正案: 42 本を「ccmsg v2 が必要とするもの」と「それ以外」の 2 値に仕分け（sonnet-medium で十分）、前者だけを hyoui の次の作業単位とする。

### H-8 ★1 README の位置付けを「ccmsg の実行基盤」に更新する

- 判明: hyoui 当初の目的「claude の TUI からの解放」は、TTY 分離・detach/attach の安定・webui・embed モードまで到達して達成された。現在は ccmsg の webui から new / continue / resume / fork を起動する launcher（`direnv exec "$CWD" hyoui run --detached -- claude …`）の裏で動く実行基盤となっており、hyoui を直接触ることは無くなった。単品の完成度は本人も「雑にも程がある」と認めた上で優先順位を下げている。
- 指摘: README は「`claude` / REPL / TUI を外側から CLI で」と単品ツールとして書かれており、ccmsg との関係（launcher から呼ばれる、`hyoui input` が配送経路、embed モードが webui に載る）が書かれていない。ccmsg v2 の launcher 設定を読む後発が README から hyoui の役割を掴めない。
- 修正案: README の Status に「現在の主用途: ccmsg のセッション実行基盤（launcher / input / embed）。単品 CLI としての改善は優先度低」と 1 段落追加する。H-2 の仕分けもこの位置付けを前提にする。

### H-3 ★1 [時期: ccmsg 安定後] daemon/service 体系のバックポート (訂正)

- 訂正: v2 で「独自体系」と書いたが、DR-0031 で `hyoui web service register|unregister|status` が既にあり、常駐する web gateway 側は reference の `service` 体系にほぼ準拠している。差分は (a) unit が web gateway 1 つなので `web service` を `service` に簡略化できる点、(b) `daemon` 系（`run --detached` / `list` / `status` / `kill`）は unit = PTY session で reference の「1 instance = 1 unit」に乗る一方、子プロセス寿命に従属する `supervise`（落ちたら上げる）は適用外となる点である。
- 修正案 (裁定待ち): reference の `cli-daemon-subcommands` に「unit の寿命が子プロセス等の外部要因に従属する場合、`supervise` は対象外」と 1 行追加する。hyoui 側は `web service` → `service` の改名だけを issue 化して R-12 の表へ載せる。

### H-4 ★2 CLAUDE.md を rules-personal の再編に追随させる

- 指摘: CLAUDE.md（6.6KB、常時ロード）の「jj-workflow」節が `~/.claude-personal/rules/jj-workflow.md` と `jj-tips.md` を参照しているが、当日の再編で両方とも `reference/vcs/` へ移設済みのため参照切れになっている。同節の「git bare + jj workspace 方式」も旧方式で、`vcs-guide.sh` が colocate 化を促す対象である。また「push」「言語」節は rules-personal の `push-workflow` / hook と重複し、「検証主義」「撤退判断は最後の手段」も `empirical-verification` / `retreat-is-last-resort` と重複している。
- 修正案: hyoui 固有の内容（hyoui とは / 必読 DR 表 / 介入判断 self-check / 3 カテゴリ検証 / 観測コマンド表 / partial state の規律 / Anti-patterns / 道具揃った段階の運用）のみを残す。「jj-workflow」「push」「言語」節は削除して rules-personal の hook と rule に任せ、「検証主義」節は 3 カテゴリやマトリクスなど hyoui 固有部分だけ残して一般論は rule への 1 行参照にする。併せて colocate 化（`docs/issue/2026-08-21-colocate`）も進める。約 2KB 削減できる見込み。

### H-5 ★2 DR INDEX の Status 列から経緯を抜く

- 指摘: Status 列が「🟡 部分実装 (Phase A/B + scrollback layer 完了、Phase C 残: observe mode / multi-client resize モード / reflow / zstd 等)」「🚧 Active (2026-07-03、review 2 巡反映済 = 1 巡目 codex + ultracode 8 観点、2 巡目 ultracode 4 観点 + finding 別反…)」のように改訂履歴を抱え込み、`no-historical-noise` で避けるべき history narrative になっている。INDEX が 1 行 200 字を超えて一覧として読めない。
- 修正案: Status 列は「ラベル + 最終判定日」（例: `🟡 部分 (2026-08-21)`）のみとし、経緯は各 DR 本文の Status 節へ移す。説明列も 1 文に収める。Status 列の仕組み自体は有用なため、rules-personal の `docs-authoring/templates/decisions/INDEX.template.md` にも追加して他リポジトリへ横展開する価値がある（裁定待ち）。

### H-6 ★1 `docs/REVIEW-BACKLOG.md` の来歴節と `/tmp` symlink 互換

- 指摘: 619 行あるうち、「来歴」節（Round 4 が `Prompt is too long` で落ちた経緯、Codex が jj を認識できなかった件）は journal 向きの記録である。`/tmp/itumono-backlog-hyoui.md` symlink は itumono skill の規約に依存しており、その skill は当日の再編で `skills/itumono-*` に残ったため互換は生きているが、`/tmp` 固定は再起動で消える。
- 修正案: 来歴節を `docs/journal/2026-05-27-review-backlog-migration.md` へ移す。`/tmp` 互換は rules-personal 側の itumono skill 規約を `docs/REVIEW-BACKLOG.md` 正本へ改めた上で symlink を廃止する。

### H-7 ★2 [時期: ccmsg 安定後] DR-0028 (daemon graceful upgrade) の優先順位を ccmsg 依存の観点で決め直す

- 指摘: DR-0028 は 7/21 起草・方式裁定済み・未実装（Open Questions 3 件）。ccmsg v2 が `hyoui input` でセッションへ注入する構成になると、hyoui の upgrade でセッションが落ちた際に ccmsg の配送も止まる。現在は brew upgrade と gateway 再起動が前提になっている（QUESTIONS の LINK-C1）。
- 修正案: H-2 の仕分けで「ccmsg v2 が必要とするもの」に入れるかを先に決める。入れるなら Open Questions 3 件を裁定して着手し、入れないなら DR に「ccmsg 側は hyoui 再起動を許容する（再接続で復帰）」と前提を明記して ccmsg DESIGN §8 と整合させる。
