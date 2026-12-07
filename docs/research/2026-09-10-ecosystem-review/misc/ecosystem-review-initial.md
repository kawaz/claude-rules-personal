# kawaz エコシステム全体評価 (2026-09-09)

## 0. 対象と方法

GitHub から clone して直接読んだのは次の 13 リポジトリである: `claude-rules-personal` / `claude-session-analysis` / `bump-semver` / `cache-warden` / `hyoui` / `claude-ccmsg` / `ccmsg` / `ccmsg-protocol` / `llm-gateway` / `stable-which` / `die` / `kuu` / `kuu.mbt`。`privacy-*` は public に見当たらず（private と推定）未読であり、overlay の `claude-rules-emrd` 等も同様である。

「この数日のブラッシュアップ」としては、`claude-rules-personal` の 9/1 以降 50 コミット（v0.7.0 → v0.8.10）を対象にした。

## 1. 総評

個人のツールエコシステムとしては上位の完成度である。特に (a) 13 リポジトリで docs 標準（DESIGN / DR / issue / findings / journal / QUESTIONS）が揃っている点、(b) `bump-semver` を全 justfile が dogfood するハブ構造、(c) `ccmsg` v2 の DESIGN が「増やさないもの M1〜M6 を目的と同格に置き、テストで固定する」水準まで実践している点の 3 つは他では滅多に見ない。

一方で、ルールリポジトリが掲げる規律（`no-hard-wrap` / `test-integrity` / `no-historical-noise`）が、ルールリポジトリ自身や主要プロダクトの実態に追いついていない箇所が目立つ。ルールの質は高いが、遵守を機械的に検査する層（lint / push gate）の網がルールの進化速度に対して薄い。以下、優先順に整理する。

## 2. 横断的な課題

### 2.1 `no-hard-wrap` が自リポジトリで効いていない (最優先)

行末が句読点でない文中改行を機械的に集計した結果は以下のとおり。

| 場所 | hard-wrap を含むファイル |
|---|---|
| `for-all/rules` + `for-me/rules`（常時ロード） | 12 / 40 |
| `reference/` + `memory/` | 25 |
| `ccmsg` `docs/DESIGN-ja.md`、`llm-gateway` `README.md` | 全面的に hard-wrap |

`no-hard-wrap.md` は「既存ファイルは触ったついでに直す（一括 reflow はしない）」と定めているが、当日 skill から `reference/` へ移設した 25 ファイルは編集したのに直っておらず、方針不履行の実例が同日に出ている。`lint-rules` にも hard-wrap 検査が無い。

提案: `lint-rules` に (h) 文中改行の warning を追加する（句読点・記号で終わらない行の直後に地の文が続くケースを検出し、コード・表・箇条書きは除外）。あるいは「一括 reflow は 1 回だけ許す」と方針を変えて片付ける。現状のままではチャット応答やエージェント間メッセージにも hard-wrap の癖が学習源から伝播する。

### 2.2 メッセージング基盤が 3 世代並存している

| 世代 | リポジトリ | 状態 |
|---|---|---|
| p2p | `claude-cmux-msg` (`cmux-msg`) | `for-all/plugins.json` に現役として残存。`reference/justfile/push-watch.md` の `cmux-msg notify --self` が依存 |
| v1 中央 daemon | `claude-ccmsg` | src 約 41,700 行。README は「cmux-msg は parity まで維持」 |
| v2 契約ファースト | `ccmsg` + `ccmsg-protocol` | src 約 19,300 行 / test 約 14,000 行、9/9 に v0.2.1 |

3 世代すべてが動いており、他リポジトリからの言及も分散している（`claude-ccmsg` → `ccmsg` 234 件、`rules-personal` → `cmux-msg` 7 件）。`docs/runbooks/repo-retirement.md` は用意されているため、v2 の parity 条件と `cmux-msg` / v1 の退役順を 1 本の issue に固定する時期である。v2 の DESIGN §9 に「v1 との互換: 両受けしない」とある以上、退役計画が無ければ 3 世代並存が恒久化する。

### 2.3 `test-integrity` ルールと `hyoui` 実態の乖離

`hyoui` には open issue が 42 本あり、うち flaky 系 3 本（`06-02 flaky-serve-propagates-child-exit-code`、`07-03 macos-ci-flaky-pty-tests`、`07-25 flaky-serve-ro-lock-acquire-rejected`）と `07-26 ignored-tests-job-permanently-red` が 2〜3 か月放置されている。当日ようやく常時ロードへ昇格した `test-integrity.md` の「flaky と書きたくなった瞬間が手抜きシグナル」「全部書けないなら調査未完了」は正しいが、既存負債への遡及日程が無い。ルールを立てた日に最大の違反者が自らの主力プロダクトである状態は、ルールの説得力を削ぐ。

### 2.4 「常時ロード予算」が統括の実コストを表していない

`lint-rules` の予算 81,920 bytes は `for-*/rules` のみを計測している（実測 78,597 bytes、96%、余裕 3.3KB）。しかし統括セッションは起動時に `reference/role-main/_index.md` 経由で 5 ファイル + 索引 2 本（計 36.7KB）を Read し、agent 定義（22KB のうち description 分）と skill description も載る。統括の実効起動コストは約 120KB で予算の 1.5 倍に達する。さらに overlay リポジトリの rules も加算されるが lint からは見えない（justfile コメントで自認済み）。

「rules 予算」と「統括起動コスト」を別の指標として計測し、後者にも閾値を引くべきである。当日 `docs-structure`（19KB）を `docs-layout`（数 KB）へ置き換えたのは正しい方向であり、`main-role-playbook` や `model-effort-matrix` など次の圧縮対象を決める材料になる。

### 2.5 hook のテストが push gate に入っていない

`hooks/tests/vcs-guide.test.sh` は 27 件すべて pass する（実行確認済み）が、`just push` の依存タスク（`check-on-default-branch ensure-clean lint-rules lint-agents validate check-versions check-version-bumped`）に含まれていない。9/9 に `vcs-guide.sh` を 5 回改訂していることからも、まさにこの日にゲートが必要だった。さらにテスト冒頭コメントに「許可リスト (/github.com/kawaz/) を通るパス」と v0.8.2 で廃止した仕様への言及が残り、`no-historical-noise` に抵触している。

### 2.6 小さな課題

- `lint-rules` は wikilink・越境・サイズ・索引 1:1 対応を検査するが、hook が名指しする reference パスの存在は検査していない（今回は 7 パスすべて存在）。移設が続く間は (i) として追加する価値がある。
- `reference/justfile/recipes.md` に「bump-semver / cmux-msg / session-analysis の justfile が recipe の正本」とあるが、`claude-session-analysis` は 7/3 から更新が無く、正本に留める理由が薄い。

## 3. `claude-rules-personal` ブラッシュアップの個別評価

### 3.1 実施内容 (9/1〜9/9)

- 3 分類原則を「常時 / skill / 参照知識」へ改訂し、skill をユーザ起動の実行系として再定義した。
- skill 34 本のうち 21 本を `reference/` の 8 トピックへ移設した（`jj-tips` 23KB 等）。skill は 11 本に減少。
- 思想 3 件を常時ロードへ昇格した（`test-integrity` 新設、`design-thinking` に「目的と責務から書く」節、`role-based-skill-loading` に「自律進行」節）。
- 常時ロード rule の knowledge 降格 14 件を精査・実施し、常時ロードを 128KB → 78.6KB に圧縮した。
- `vcs-skill-autoload` を `vcs-guide` に改名して colocate 誘導を追加し、許可リストをローカル設定へ外出しした。
- agent 命名を `<role>-<model>-<effort>` に統一し、description を最小化、モデル ID から版番号を除去した。
- delegation 系 reference を圧縮した（playbook 153 → 70 行、phases 83 → 58 行）。
- `auth-patterns/`（passkey 登録 / peer 認証 / self 確定）を `ccmsg` の設計から汎用知識として切り出した。

### 3.2 良い点

- **判定基準を機械条件ではなく意味に置いた。** 「付属ファイルがあれば skill」ではなく「この本文が invoke されること自体に意味があるか」を基準にした。findings では機械化すると取りこぼす 3 系統（`context: fork` / `$ARGUMENTS` / hook が名指し）を先に洗い出し、境界例（`itumono-review-*`、`push-watch`、`macos-signing`、`docs-structure` 分割）に両論を併記している。裁定後の実装は findings の「skill に残す 13 本」からさらに 2 本減らしており（`questions-registry` と `gh-image-attach` も reference へ）、裁定が精査結果を機械的になぞらず上書きしている。
- **移設の順序がリスク順になっている。** 「hook を先に直して skill を残したまま動作確認 → 次の commit で skill を消す」「rule 昇格を先に land してから対応 skill を移す」の 2 点により、案内先が消える空白期間を作っていない。実際のコミット列（14:18 一括移設 → 14:50 hook 改名 → 15:xx 手順書修正）もこの順に沿っている。
- **`vcs-guide.sh` の設計。** ブロックしない、状態確認（status・log・diff）は除外、1 セッション 1 リポジトリ 1 種別 1 回、`cd` 先を解決して越境実行も判定、git 専用運用の除外をリポジトリでなくローカル設定に置く、という構造が「jj を使わないセッションでは 1 字も食わない」目的をそのまま体現している。テスト 27 件を持つ hook はこのエコシステムでも珍しい。
- **findings 2 本の質が高い。** 「降格の可否は事故の重大度と発火語がそのターンに必ず現れるかの 2 軸」「対極節を各 rule に書き足すと肥大するため対極を 1 本に集約」「`_index.md` は索引対象が全部常時ロードなら二重掲載」など、今後の rule 追加に再利用できる判断基準そのものが抽出されている。
- **残件が消化されている。** findings が指摘した public リポジトリへの業務固有名詞混入（`kawaz-identity` / `git-repo-management`）と `role-based-skill-loading` の古い版注釈は、当日の版で除去済みである。

### 3.3 気になる点

- **予算の余裕が 3.3KB しかない。** findings の見込みは「14 件全実施で約 68,100 bytes」だったが実測は 78,597 bytes。`_index.md`（4.5KB）を残した判断と、昇格 3 件 + `knowledge-guide` 新設で相殺された形である。判断自体は妥当だが、次に思想を 1 本昇格させれば超過するため、§2.4 と合わせて予算の再定義が要る。
- **`model-effort-matrix` が reference の水準を満たしていない。** `knowledge-guide` は「reference の本文の質は rule と同水準」「雑に扱ってよいのは memory だけ」と定めるが、本文は「astra は sol の 2 倍コスト、未実測」「fable-medium が指揮では opus-high/xhigh より遥かに良い」「luna は xhigh にすると上位 tier と並ぶことが多い」とモデル更新で腐る実測値と主観評価で構成されている。統括が起動時に必ず Read するファイルであるため影響が大きい。判定分岐・禁則（reference に残す）と、モデル別の実測（日付を付けて memory または findings へ落とす）を分離すべきである。
- **role loader の履行率が計測されていない。** hook の echo → `role-main/_index.md` → 5 ファイル Read の 3 段間接であり、findings 自身も「Read の指示は skill invoke より履行が緩い弱点は残る」と認めている。session jsonl から「起動後 N ターン以内に 5 ファイルが Read されたか」を数えるのは `claude-session-analysis` の守備範囲であり、ここで dogfood すれば 7 月から止まっているリポジトリにも用途が戻る。
- **1 日 11 リリースと plugin 反映の非対称性。** rules は symlink で即時反映される一方、hooks / agents / skills は plugin として `claude plugin update` が要る。当日は hook を 5 回改訂して都度リリースしたが、各 `CLAUDE_CONFIG_DIR` で update を回さないと古い hook が動き続ける。findings でも「plugin reload 前なので description だけが context に残る」ラグが観測されている。`setup.sh` に update を含めるか、hook 側を reference と同様に symlink 参照へ寄せて非対称を解消する価値がある。
- **`vcs-guide.sh` の `git -C` 非対応。** `tooling-tips` が `git -C` を禁止しているため整合は取れているが、禁止を破った時こそ案内が必要な場面であり、この形だけ検出から漏れている。1 分岐追加するだけで対応できる。
- **`design-thinking.md` の思考設定節。** claude.ai 側の `userPreferences` との一致は確認済み（drift 無し）。ただし「正本: 本ファイル。claude.ai 側 userPreferences の「思考設定」は本節の手動\n複製」と、`no-hard-wrap` を掲げる同じリポジトリの常時ロード rule 自身が文中改行している。§2.1 の象徴例である。

## 4. リポジトリ別の簡評

| リポジトリ | 規模 / テスト | 評価 | 気になる点 |
|---|---|---|---|
| `ccmsg` (v2) + `ccmsg-protocol` | TS 19.3k 行 / test 14k 行、DR-0001 + 契約 v1.4.0 | DESIGN が最良。M1〜M6 → §9 責務外 → §10 不採用 → §11.3 で M1〜M6 をテスト固定と、目的から検証まで一本の線。contract-first で daemon 側に検証を持たない判断も一貫 | 9/9 だけで契約 1.0 → 1.4 の 4 段 bump。設計中の契約に semver minor を連打すると、どの minor が破壊的だったか辿れない。0.x か pre-release で回す方が正直 |
| `claude-ccmsg` (v1) | TS 41.7k 行 / test 166 ファイル、DR 33 | v2 の一次資料（daemon 棚卸し、socket 調査）を生んだ | §2.2。v2 parity 後の退役条件が無い |
| `llm-gateway` | Rust 50.9k 行 / 1,091 tests、DR 28、9/9 に v0.44.2 | README に「何をしないか」節を置き、CLIProxyAPI の失敗を根拠に介入最小化を明言。`cache-warden` / `stable-which` / `ccmsg` との依存が健全 | `README-ja.md` が無い（他リポジトリは翻訳ペアが標準）。`llm-gateway-cache-keepalive` が常時 rule に残る（findings は 2 行圧縮可能と指摘） |
| `hyoui` | Rust 65.2k 行 / 1,184 tests、DR 33 | 最大のプロダクト。PTY / signal / job control の findings 21 本は資産 | §2.3。open issue 42 本は多く、8/25 以降更新なし。`ccmsg` v2 が `hyoui input` に依存し始めたため放置は `ccmsg` に波及する |
| `cache-warden` | Rust 79.4k 行 / 1,635 tests、9 crates、DR 37 | 最大のコードベース。passkey / WebRTC の設計が `auth-patterns/` として reference に汎用化された | 8/16 以降更新なし。issue 16 本 |
| `bump-semver` | Go / 68 test files、DR 43 | エコシステムのハブ。全 justfile が `vcs is clean` / `on-default-branch` を dogfood | メモリにある「`vcs commit` が存在しないパスを黙って落とす」既知バグの扱いが issue 5 本に見当たらない（要確認） |
| `kuu` / `kuu.mbt` | 仕様 DR 140 / 実装 DR 6、conformance fixture | spec-as-core の構造が明快 | 8/17 以降停止。open issue 29 + 36 = 65 本は最多。仕様 DR 140 に対し実装 DR 6 の非対称は実装が仕様に追いついていない徴候 |
| `stable-which` | Rust 3.2k 行 / 163 tests、crates.io 公開 | 小さく完結。`cache-warden` / `llm-gateway` / `hyoui` が依存 | 特になし |
| `die` | Zig、DR 9 | 「shell 関数でなく OS の単体バイナリ」という目的が 1 行で言える。TDD の教訓源として rules に還流済み | メモリの「`buildArgOutput` vs `joinArgs` の重複が unit test で覆われていない」構造的ギャップが未 issue 化（issue 0 本） |
| `claude-session-analysis` | TS / 11 test files | セッション jsonl の分析基盤 | 7/3 以降停止。§3.3 の loader 履行率計測に使えば復活の口実になる |

## 5. 読めていないもの

- `privacy-personal` / `privacy-<面>` の 4 リポジトリと overlay 3 リポジトリ（private）。`knowledge-guide` の 3 層構造のうち第 3 層は構造のみ確認でき、中身は未評価。
- `claude-nandakke` / `claude-local-issue` / `claude-gh-*` 等の他プラグイン群は今回の対象外のため未読。
- 実際のセッションログ。ルールの履行率に関する指摘（§3.3）は構造からの推定であり実測ではない。
