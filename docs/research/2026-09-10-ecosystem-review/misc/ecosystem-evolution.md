# kawaz エコシステム — 設計・デザインパターンの変遷 (2025-12 → 2026-09) v4

clone した 17 リポジトリの git 履歴から、各パターンの初出コミット日を抽出して時系列に整理した記録である。日付は `git log -G` / `--diff-filter=A` で機械的に取得した初出であり、設計セッション自体はそれ以前から行われていることが多い（kuu は 5 月の設計セッションを 7/4 に docs へ投入している）。

改訂履歴:

- **v3 → v4**: §11 に「違和感駆動開発」（kawaz の自己説明）と、その痕跡としての DR supersede 数、「いつかやるリスト」の消化を追加。
- **v2 → v3**: §10 に kawaz 自身が自覚している設計パターン 4 つをリポジトリ上の証拠と照合して追加。§9 の「2 つ目が来た時に境界を引く」は本人無自覚とのことなので「規律」から「観察」へ格下げ。
- **v1 → v2**: `kuu.mbt` の `kuu-v0` ブランチ（2026-03-04〜06-29、494 commits、DR 61 本、捨てた v0）と `slice` ブランチを取得し、3 月の設計活動を年表に組み込んだ。これにより DR 体系・ペルソナレビュー・逐語記録の発生源が 4〜5 月から **3 月の kuu-v0** へ繰り上がった。MoonBit 系の前史（`markdown.mbt` 2025-12-17 / `sandbox-moonbit` 03-04 / `timespec.mbt` 03-16 / `grapheme.mbt` 03-17）も追加。なお kuu の議論自体は 1 月から（git 外のセッションログ側）と kawaz から補足あり。

## 0. リポジトリ作成順の年表

| 初回 commit | リポジトリ | 最終 | commits | DR | 一言 |
|---|---|---|---|---|---|
| 2025-12-17 | `markdown.mbt` | 04-10 | 171 | 0 | MoonBit 系の最古 |
| 2025-12-28 | `claude-session-analysis` | 07-03 | 163 | 1 | jsonl を読む。docs 標準の移行先になった最初のリポジトリ |
| 2025-12-31 | `ssh-agent-router` | 07-26 | 12 | 0 | warden 系譜の第 1 世代 |
| 2026-01-01 | `authsock-filter` | 06-10 | 156 | 0 | 第 2 世代。`claude` ブランチからの PR merge（3 件）が AI 協働の最初の形 |
| 2026-03-04 | **`kuu.mbt` (`kuu-v0`)** | 06-29 | 494 | 61 | 3 月に 410 commits。既存 CLI パーサ調査（mega-survey）、shimux 分析、combinator ベースのパーサを実装。**DR 4 桁、superseded 運用、5 ペルソナ並列レビュー（03-10）、raw chat log の archive DR 化、`research/` がすべてここで始まる**。07-04 にトップダウン再設計で廃棄 |
| 2026-03-04 | `kuu` (spec) | 08-17 | 1,369 | 140 | 空コミットで確保、実体は 07-04。「5 月の設計セッション（全要素は同型、2 層 AST）」を 07-04 に docs へ投入。議論は 1 月から（git 外） |
| 2026-03-16 / 17 | `timespec.mbt` / `grapheme.mbt` | 06 | 69 / 94 | 0 | kuu の周辺部品（引数に時刻、サロゲートペア → DR-0049） |
| 2026-03-31 | `stable-which` | 07-09 | 43 | 16 | 最初の DR（04-09）、最初の lib / cli workspace、最初の「不採用」節 |
| 2026-04-02 | `authsock-warden` | 05-09 | 151 | 18 | 第 3 世代。daily use に到達 |
| 2026-04-10 | `cache-warden` | 08-16 | 392 | 37 | 第 4 世代。9 crates |
| 2026-05-09 | `bump-semver` | 08-01 | 459 | 43 | docs 標準（issue / DR / README-ja）が初日から揃う最初のリポジトリ |
| 2026-05-27 | `hyoui` | 08-25 | 735 | 33 | findings / journal / REVIEW-BACKLOG / CBOR が初日から揃う |
| 2026-06-25 | `claude-rules-personal` | 09-09 | 421 | 0 | ルールの central リポジトリ。skills / agents は 07-26 に追加 |
| 2026-06-27 | `die` | 06-29 | 69 | 9 | 3 日で完成。テストの実験場 |
| 2026-06-29 | `claude-ccmsg` | 09-09 | 1,539 | 33 | 最多 commit。逐語 research（07-03）、origin pinning（07-09）、QUESTIONS 👺（07-20）、inbox（07-16） |
| 2026-07-04 | `kuu.mbt` (`main`) | 08-17 | 925 | 6 | v0 を捨てて spec の参照実装として作り直し。conformance fixture 駆動。`slice` ブランチ（07-04〜06、97 commits）は v0 の一部を spec に合わせて切り出す中間試行 |
| 2026-07-12 | `canddy-app-proxy` | 08-16 | 22 | 0 | eTLD+1 2 本構成、wss 前段 |
| 2026-07-28 | `llm-gateway` | 09-09 | 531 | 28 | 三境界 + provider preset、daemon / service 体系の元ネタ |
| 2026-09-08 | `ccmsg` | 09-09 | 139 | 1 | v2。DESIGN の定型が完成 |
| 2026-09-08 | `ccmsg-protocol` | 09-09 | 69 | 0 | 契約リポジトリ |

活動の重心は、3 月が `kuu-v0`（410 commits で同月活動のほぼ全体）、4〜5 月が warden 系譜と `bump-semver`、5 月末〜6 月が `hyoui` と docs 標準の一斉適用、7 月が `claude-ccmsg` と `kuu`、8 月が `llm-gateway` と `cache-warden`、9 月が rules 再編と `ccmsg` v2 である。

## 1. 文書体系の変遷

| 時期 | 段階 | 初出 |
|---|---|---|
| 03-04 | `research/` に調査文書（既存 CLI パーサの mega-survey、shimux 分析、utf8 実験）。「不採用」節も同日に登場 | `kuu-v0` |
| 03-10 | 5 ペルソナ並列コードレビューを DR（`type: review`）として記録 | `kuu-v0` DR-0038 |
| 03-20 | `docs/records/` を `docs/decisions/` にフラット化し、DR 4 桁・INDEX の superseded 表・Phase 1-3 の PoC 記録と raw chat log の archive DR 化を実施（DR 61 本） | `kuu-v0` |
| 04-02 / 04-09 | 他リポジトリで DR を単発導入。番号は 3 桁で `kuu-v0` の 4 桁から一時退行 | `authsock-warden`、`stable-which` |
| 05-09 | docs 標準の原型: issue / DR / README-ja / justfile が初日から揃う | `bump-semver` |
| 05-27 | findings / journal / REVIEW-BACKLOG が加わり、DR INDEX に Status 列（✅ / 🟡 / ⬜）を導入 | `hyoui` |
| 05-29 | 「docs-structure 標準へ移行」を明示したコミット。既存リポジトリへの適用が始まる | `claude-session-analysis` |
| 06-10〜06-18 | 既存リポジトリへ一斉適用（`cache-warden` 06-10、`stable-which` 06-13、csa 06-18）。README-ja と `vcs outdated` の翻訳ペア検出が同時に入る | — |
| 07-03 | `research/` に kawaz 発言の逐語集。「DR はこれを正本として参照し、パラフレーズで変質したら逐語優先」 | `claude-ccmsg` |
| 07-14 / 07-20 | `QUESTIONS.md`（裁定待ち / 確認待ち）と 👺 ラベル運用 | `claude-ccmsg`、`kuu` |
| 07-16 | `docs/inbox`（kawaz の雑メモを AI が拾う経路） | `claude-ccmsg` |
| 07-28 | 初日から docs 標準 + `knowledge/` + MANUAL | `llm-gateway` |
| 09-08 | DESIGN の定型が完成: 目的 → 増やさないもの（目的と同格、定義と反例）→ 前提表（「満たさない場合」列つき、初出）→ 層と責務 → 責務外（理由と目的への紐づけ）→ 不採用表 → テスト方針（増やさないものをテストで固定）→ 確定した判断（裁定表） | `ccmsg` |
| 09-08 | 規範（`design-spec-authoring`）で自身の DR 群を監査（61 件、13 commit） | `claude-ccmsg` |
| 09-09 | rules の 3 分類（常時 / skill / reference）を確立し、`design-spec` / `testing` / `delegation` を reference 化 | `claude-rules-personal` |

観察: 「不採用」節・DR・superseded・ペルソナレビュー・raw log 記録はすべて 3 月の `kuu-v0` が初出であり、4 月以降の他リポジトリはそれを薄い形（DR 3 桁・単発）で持ち込み、5〜6 月の `bump-semver` / `hyoui` で docs 標準として再構成された。`kuu-v0` は docs 体系の **原型** であり、捨てた実装の代わりに docs の型だけが生き残っている。「不採用」節は 03-04（`kuu-v0`）が最古で以後ほぼ全リポジトリに存在する。「増やさない」は 05-11（`bump-semver`）に初出し、`hyoui`（05-27）、`cache-warden`（06-11）、`claude-ccmsg`（06-29）を経て 09-08 に「目的と同格の表 + 定義 + 反例 + テスト固定」の形へ到達した。4 か月かけて「書く」から「検出する」へ移行している。

## 2. アーキテクチャ様式の変遷

| 時期 | 様式 | リポジトリ |
|---|---|---|
| 12〜01 | 単一 crate、`src/` 平置き | `ssh-agent-router`、`authsock-filter` |
| 04-09 | lib（依存最小、crates.io）/ cli（Homebrew）の workspace 分離 | `stable-which` DR-001 → `cache-warden` DR-0002 が踏襲 |
| 04〜08 | 多 crate 構成。汎用部品を独立 crate に分離（`macos-process-inspect` / `macos-tcc` / `cache-warden-webauthn`） | `cache-warden`（9 crates） |
| 05〜06 | Go 単一 `package main` 110 ファイル（分割は DR-0036 で意図的に見送り） | `bump-semver` |
| 07-28 | core / server / cli の 3 crate 構成。core は provider 名を知らない（grep で検査可能な不変条件） | `llm-gateway` DR-0014 |
| 09-07 | protocol / daemon / webui の **リポジトリ分離**、規約ファースト、契約のバージョニング | `claude-ccmsg` DR-0032 → `ccmsg` + `ccmsg-protocol` |

観察: 境界の置き場が crate 内 → crate 間 → リポジトリ間へと 1 段ずつ外へ広がっている。転機は `llm-gateway` で初めて provider が複数になった際に境界を語彙（ingress / egress / exchange）で定めたこと、次に `claude-ccmsg` でバージョンの異なる daemon 同士が同一契約で通信する必要が生じ契約を別リポジトリへ切り出したことである。いずれも「2 つ目が来た時」に境界を引いている。

## 3. プロトコル / wire の変遷

| 時期 | 形 | リポジトリ |
|---|---|---|
| 01〜05 | SSH agent protocol 準拠（既存プロトコルの中でフィルタ） | warden 系譜 |
| 05-27 | CBOR framing + cap flags。デバッグツール（cbor-diag、EDN、Wireshark dissector）を選定理由に挙げる | `hyoui` DR-0008 |
| 06 | JSON Lines over UDS、パーミッション 0600、stale 検知、二重起動拒否 | `cache-warden` DR-0009 |
| 07-09 | WebSocket + Origin 検証（identity pinning） | `claude-ccmsg` DR-0004 |
| 07-28〜08-04 | 内部正規形を Anthropic Messages とし、upstream 方言を `Wire` trait の変換表に閉じ込める | `llm-gateway` DR-0014 |
| 09-08 | JSON schema + op 属性表 + topic 属性表 + fixture。daemon は「引数が検証済み」の状態から処理を始める（M1） | `ccmsg-protocol` |

観察: wire 形式の選択（CBOR / JSON Lines / WS）よりも、「検証と認可をどこに 1 回だけ置くか」という変遷が一貫している。`cache-warden` の control socket → `llm-gateway` の `Wire` 変換表 → `ccmsg` の属性表 dispatch へと、方言や認可を 1 箇所に集約する設計が明確になっている。

## 4. 認証・認可の変遷

| 時期 | 形 | リポジトリ |
|---|---|---|
| 01 | fingerprint / comment / 鍵種でフィルタ | `authsock-filter` |
| 04 | プロセス認識（PID + プロセスツリー遡上）、socket 層と key 層の 2 層 `allowed_processes` | `authsock-warden` → `cache-warden` DR-0012 |
| 06-16 | capability ベースのアクセスゲート（raw 値読み出し API のゲート）と `with_exposed<F>` のスコープ限定アクセサ | `cache-warden` DR-0024 / DR-0028 |
| 07-09 | ブラウザ側の Origin 検証（identity pinning）。後に「許可する origin の設定」へ緩和（DR-0032） | `claude-ccmsg` DR-0004 |
| 07-10 | TouchID（`LocalAuthenticationEmbeddedUI`、ライブラリ採用）、リモート承認（passkey、WebRTC / GitHub Pages rpId）の draft | `cache-warden` draft-DR-0031 / 0032 |
| 07-12 | eTLD+1 を 2 本に分離（apps / sandbox）、passkey は各アプリで個別実装、forward-auth ゲート不採用、Related Origin Requests 禁止 | `canddy-app-proxy` |
| 09-08〜09 | 人: passkey（登録は CLI 発行 URL の jwt、token は opaque + family、単一 writer + tombstone）。instance: TLS を根にした peer 相互認証、id と endpoint の分離、probe による self 確定。op: 属性表 dispatch（M1） | `ccmsg` DR-0001、`reference/auth-patterns` |

観察: 「誰が来たか」の判定単位が、鍵 → プロセス → capability → origin → 人（passkey）/ instance（peer-auth）へと広がり、9 月に reference として横断化された。一貫しているのは「前段（VPN / forward-auth / IdP）に認証を寄せず自分で判定する」方針であり、`canddy-app-proxy` の forward-auth ゲート不採用（SPOF・SMTP 依存・全 YAML）と `ccmsg` の「前段の構成が利用者ごとに違うため daemon が誰かを知る形が揃わない」は、同じ判断を別の理由から述べている。

## 5. 常駐・運用の変遷

| 時期 | 形 | リポジトリ |
|---|---|---|
| 05 | launchd plist 手書き。runbook で `reload` と `register` の違いを説明 | `authsock-warden` |
| 06 | `daemon register / unregister / status`、macOS 署名 + notarize + `.app`（FDA 誘導、`macos-tcc` crate） | `cache-warden` DR-0019 / DR-0020 |
| 06-13〜 | `stable-which` で焼き込むパスを選定（3 リポジトリで同じ判断） | `stable-which` DR-016 → `hyoui` / `cache-warden` / `llm-gateway` |
| 07-21 | graceful upgrade（self-exec）の DR（未実装） | `hyoui` DR-0028 |
| 07-29 | `web service register`（常駐する gateway のみ OS 登録） | `hyoui` DR-0031 |
| 08 | supervisor が daemon を抱える構造 | `claude-ccmsg` DR-0002 |
| 09-09 | `daemon`（instance 操作: `run` / `supervise` / `add` / `list`…）と `service`（OS 登録は監督者 1 つのみ）の分離、unit = 設定ファイル、`register` の冪等化、「置いてある版 / 走っている版」の 2 面 | `llm-gateway` DR-0028 → `reference/cli-daemon-subcommands` |

観察: 「何を常駐させるか」の答えが、daemon 本体から「監督者 1 つ」へと収束した。バージョンアップごとに権限を要求される macOS の FDA / TCC の制約が「署名済み launcher を別途登録し supervise に徹する」構成を必要とし、それが reference 末尾の 1 段落に結実している。

## 6. テスト・レビューの変遷

| 時期 | 形 | リポジトリ |
|---|---|---|
| 01 | `claude` ブランチからの PR を人が merge | `authsock-filter` |
| 03-10 | 5 ペルソナ並列レビュー（MoonBit イディオム / コード品質など）を DR に記録 | `kuu-v0` DR-0038 |
| 05-27 | 8 ペルソナ + Codex + Gemini の並列レビュー（itumono）、`REVIEW-BACKLOG` に集約・dedup し CRITICAL / HIGH をバッチ消化 | `hyoui` |
| 06-14 | Codex review を DR の Status に記録 | `cache-warden` DR-0022 |
| 06-27〜29 | unit 67 + bash e2e 133 expect、3 OS マトリクス、わざと落とすリリースでゲートを実証 | `die` |
| 07-03 | DR INDEX の Status 列（✅ / 🟡 / ⬜）で DR と実装の双方向整合を管理 | `hyoui` |
| 07-26 | CI の `ignored-tests` ジョブが恒常 red を隠していることを GitHub API 集計で発見（issue、未解決） | `hyoui` |
| 08-14 | tri-review（3 系統レビュー） | `cache-warden` |
| 09-08 | 規範を物差しにした設計文書の監査 | `claude-ccmsg` |
| 09-08〜09 | 不変条件テスト M1〜M6、clock 注入、契約 fixture を実装テストが直接参照 | `ccmsg` |
| 09-09 | `test-integrity` を常時 rule へ昇格、`flaky-accountability` を reference 化 | `claude-rules-personal` |

観察: レビューは「複数の目で見る」（5 月）から「規範と照合する」（9 月）へ、テストは「振る舞いを確かめる」から「設計の不変条件を固定する」へと進化した。`die`（6 月）だけがテストの意味論を先行して完成させていたが、9/9 の rule 昇格まで 2 か月半は他リポジトリへ遡及していない（`hyoui` の恒常 red）。

## 7. AI との協働の形の変遷

| 時期 | 形 | 痕跡 |
|---|---|---|
| 01 | Claude がブランチを切って PR を出し、人が merge | `authsock-filter` の `claude/*` branch merge |
| 03 | 1 か月 410 commits の高密度セッション。設計議論の生ログを archive DR に保存（DR-0002「Phase 4 設計議論ログ」、DR-0003「raw chat log」）。逐語 research（07-03）の原型 | `kuu-v0` |
| 05〜06 | jj + justfile の push gate（`check-version-bumped` 等）で AI の push を機械的に制約。`bump-semver vcs` が全リポジトリの justfile に入る（06-01〜06-18） | `bump-semver`、各 justfile |
| 05-27 | ペルソナレビューの並列化（AI を複数の目にする） | `hyoui` |
| 06-25 | rules を central リポジトリへ集約し、overlay で面（personal / 業務）を分離 | `claude-rules-personal` |
| 07-03 | kawaz の発言を逐語で残し、AI のパラフレーズより優先 | `claude-ccmsg` research |
| 07-14〜20 | `QUESTIONS.md` と 👺 ラベル: 裁定待ちの間に AI が別作業を進められる運用 | `claude-ccmsg`、`kuu` |
| 07-16 | `docs/inbox`: 人が雑メモを置き AI が拾う運用 | `claude-ccmsg` |
| 07-26 | rules に skills / agents を追加、model × effort の worker 体系を導入 | `claude-rules-personal` |
| 08 | ccmsg の room で人と AI が同席。対等な会議が崩れたため会話規約を優劣付きへ | `claude-ccmsg` |
| 09-08〜09 | TUI をほぼ使わず ccmsg 経由へ移行。統括 / worker の分業を agents 10 本に固定し、role loader と reference の遅延ロードを導入 | `claude-rules-personal`、`ccmsg` |

観察: 3 月の `kuu-v0` で「議論の生ログを DR に残す」「複数ペルソナで見る」が既に現れており、7 月の逐語 research と 5 月の itumono は再発明ではなく継承である。AI の位置付けが「PR を出す相手」→「ゲートで縛る対象」→「複数の目」→「裁定を仰ぐ部下」→「統括と worker の組織」と変わるにつれ、人側の道具も justfile gate → QUESTIONS → inbox → ccmsg webui と増えている。7 月の逐語記録と 👺 は「AI が人の言葉を変質させる」「AI が人を待たせる」という 2 つの摩擦への対処であり、同月に出たのは偶然ではないと思う。

## 8. パターンの発生源と流れ

各パターンの初出リポジトリから広がった先への流れを示す（逆向きの還流がバックポート）。

```mermaid
flowchart LR
  subgraph origin["先行・個別リポジトリでの発芽"]
    sw["stable-which (04-06)"]
    bs["bump-semver (05)"]
    hy["hyoui (05-07)"]
    cw["cache-warden (06-07)"]
    ca["canddy-app-proxy (07)"]
    v1["claude-ccmsg (07)"]
    gw["llm-gateway (07-09)"]
    cc["ccmsg v2 (09-08)"]
  end

  ref["claude-rules-personal / reference (09-09 標準化)"]

  sw -->|"lib/cli・durable判定"| cw
  sw -->|"durable判定"| hy
  sw -->|"durable判定"| gw
  bs -->|"docs標準・増やさない"| hy
  cw -->|"daemon/service 原型"| hy
  hy -->|"web service"| gw
  gw -->|"DR-0028 daemon/service"| ref
  cw -->|"passkey draft"| ca
  ca -->|"eTLD+1 2本・§7"| cc
  cc -->|"passkey・peer-auth・前提表"| ref
  v1 -->|"QUESTIONS 👺"| ref

  ref -.->|"バックポート予定"| cw
  ref -.->|"バックポート予定"| hy
```

- **lib / cli 分離**: `stable-which`（04）→ `cache-warden` → `llm-gateway`
- **docs 標準**: `bump-semver`（05）→ csa（05-29）→ 全リポジトリ（06）
- **不採用節**: `stable-which`（04）→ 全リポジトリ
- **増やさない**: `bump-semver`（05）→ `hyoui` → `cache-warden` → `claude-ccmsg` → `ccmsg` で「表 + テスト」へ（09）
- **Status 列**: `hyoui`（05〜07）→（未展開、P-5）
- **stable-which で焼き込む**: `stable-which`（06）→ `hyoui` / `cache-warden` / `llm-gateway`（未 reference 化、P-17）
- **逐語 research**: `claude-ccmsg`（07-03）→ `kuu`（07-21）→ `kuu.mbt`（08-02）→ `cache-warden`（07-11）
- **QUESTIONS 👺**: `claude-ccmsg` / `kuu`（07）→ `hyoui` / `bump-semver` / `cache-warden` / `llm-gateway` → `reference/docs-authoring`
- **eTLD+1 2 本**: `canddy-app-proxy`（07-12）→ `claude-ccmsg` DR-0030 → `ccmsg` / reference の RP ID 節
- **daemon / service**: `cache-warden` DR-0019（06）→ `hyoui` DR-0031（07）→ `llm-gateway` DR-0028（09-09）→ reference（09-09、逆向きに `cache-warden` / `hyoui` へ戻る予定）
- **passkey**: `cache-warden` draft（07-10）→ `canddy-app-proxy` §7（07-12）→ `ccmsg` DR-0001（09-08）→ reference（09-09、逆向きに `cache-warden` へ戻る予定）
- **前提表「満たさない場合」**: `ccmsg`（09-08）→ `reference/auth-patterns`（09-09、今後 DESIGN テンプレートへ展開）

観察: 2026-09-08〜09 の 2 日間に、DESIGN の定型（`ccmsg`）、daemon / service 体系（`llm-gateway`）、rules の 3 分類と reference 化、`auth-patterns` の抽出が同時発生している。これは偶然の集中ではなく、「後発で見えた形を標準にして先行へ戻す」運用がこの 2 日間で初めて仕組み（`reference/`）を得たことを意味する。それ以前のバックポートは各リポジトリの justfile や docs 標準のように手作業で全リポジトリを直す形だった。

## 9. 変遷から見える癖 (感想)

- **(観察、本人は意識していない) 2 つ目が来た時に境界を引いているように見える。** provider が 2 つ目（`llm-gateway`）、daemon のバージョンが 2 つ（`claude-ccmsg`）、Claude 環境が 2 つ（`ccmsg` v2 の mesh）。1 つのうちは抽象化しない規律が結果として守られている一方、2 つ目が来るまで境界を引かないため、到来時の作り直しは大きくなる（webui 37k 行）。
- **ボトムアップで作り切ってから捨て、トップダウンで作り直す。** `kuu-v0`（3 月、494 commits、combinator パーサ）→ `kuu`（7 月、spec-as-core、「全要素は同型」）。`claude-ccmsg`（6〜9 月、1,539 commits）→ `ccmsg`（9 月、契約ファースト）。いずれも廃棄時に前版の docs（DR 61 本 / DR 33 本）を残し、次版の DESIGN は前版の実測（v0 の divergence 台帳 / webui 37k 行の負債）を根拠にしている。捨てるのは実装であって知見ではない。
- **問題を 1 段ずつ一般化する。** warden 系譜（ルーティング → フィルタ → ライフサイクル → 秘密値全般）も messaging 系譜（p2p → 中央 daemon + room → 契約 + mesh）も 1 世代で 2 段進めていない。各世代を daily use で置き換えてから次へ進むため、前世代の README に「Successor」を書ける。
- **「やらないこと」の書き方が 4 か月で「宣言」から「検出」に変わった。** 4 月の不採用節 → 5 月の「増やさない」→ 9 月の M1〜M6 + テスト。AI 実装では文章で禁じても止まらないことを繰り返し観測した結果に見える（`ccmsg` DESIGN §11.3 の 1 行目にもそう記されている）。
- **道具は自分の痛みからしか作らない。** `stable-which`（4 つ目の常駐 CLI）、`bump-semver`（justfile のスクリプト化）、csa（jsonl が読めない）、`canddy-app-proxy`（localhost が嫌い）、warden（MaxAuthTries と業務アカウント）。どれも「世に無いから」ではなく「自分が n 回目に踏んだから」であり、n が 3〜4 になった時点でリポジトリが生まれている。
- **AI との摩擦がそのまま文書体系になっている。** 逐語 research（変質）、QUESTIONS 👺（待ち）、inbox（雑指示）、REVIEW-BACKLOG（`Prompt is too long` で消失）、Status 列（設計済み ≠ 実装済み）。docs 標準の各要素に、それを必要にした事故が 1 つずつ対応している。
- **一番古いパターンが一番弱い。** 「不採用節」（4 月）は全リポジトリにあるが、`hyoui` の恒常 red や `cache-warden` の draft DR 5 本のように、宣言だけで止まっている箇所は最古のパターンの周辺に残っている。9 月の仕組み（reference + テスト固定）が遡及するかどうかが今後の見どころだと思う。

## 10. kawaz が自覚している設計パターン (2026-09-10 の本人の言葉) とリポジトリ上の証拠

本人が「行動パターンとして何度もやっている」と挙げた 4 つを、git 上の証拠と照合した。

### 10.1 形式化してから進める — 必要なパーツを個別に詰め、集め終わってから組む

| 証拠 | 内容 |
|---|---|
| `kuu` (07-04〜) | 仕様 + fixture 454 + corpus を core とし、実装は「fixture を pass すること」で作る。パーツ（`grapheme.mbt` / `timespec.mbt`）を先に別リポジトリで詰めている |
| `ccmsg-protocol` (09-08) | 契約リポジトリを先に作り、daemon は「引数が検証済み」の状態から始める |
| `bump-semver` DR-0028 | glob-backref を言語非依存 spec v0.1.0 として `docs/specs/` に置いてから実装 |
| `die` (06-27〜29) | 仕様確定（DR-0001）→ 4 言語並行実装 → 選定、の順で進行 |
| `cache-warden` (04-10) | `macos-process-inspect` / `macos-tcc` / `cache-warden-webauthn` を独立 crate に切り出してから組み立て |

### 10.2 責務の明確化と IF 規約を先に作って徹底する — IF 以外の越境密結合は発見次第理由を詰め、根本問題なら全部壊して再設計する

| 証拠 | 内容 |
|---|---|
| `llm-gateway` DR-0014 (08-04) | 三境界（ingress / egress / exchange）の語彙を先に定め、「core は provider の名前を 1 つも知らない」を grep で検査可能な不変条件にした。越境が機械的に見つかる形 |
| `ccmsg` DESIGN §3 (09-08) | 4 層 + 永続化、「上の層は下の層を知らない」。M1〜M6 の「増やさない」を目的と同格に置いてテストで固定 |
| `claude-ccmsg` DR-0032 (09-07) | webui 37k 行の密結合を実測（全状態購読 7 個、`AppState` 39 フィールド、store 外のミニ store 10 箇所、参照 0 の export 37 個）してからリポ分離 + 契約ファーストで作り直し。「発見次第理由を詰めて、根本なら壊す」の最大の実例 |
| `kuu-v0` → `kuu` (07-04) | combinator パーサ 494 commits を捨てて AST 設計から再出発。「v0 のまま進めても今の形には辿り着けなかった」 |
| `hyoui` DR-0025 (07-03) | flaky の真因が境界の曖昧さにあったため、daemon を単一 reducer + IO boundary として形式化 |

### 10.3 アクション / メッセージを先に定義する — 内部と外部で必要な通信・操作・データを列挙し尽くし、全体を見て共通パターンで IF を決める

| 証拠 | 内容 |
|---|---|
| `claude-ccmsg` findings (09-07) | `daemon-inventory` / `protocol-inventory` / `webui-component-inventory` の 3 本を同日に書き、翌日 DR-0032 → 翌々日 `ccmsg` v2 DESIGN。「列挙し尽くしてから決める」手順そのもの |
| `claude-ccmsg` `protocol-v2-op-table.md` | op × role × capability × 転送先の表（163 行）を先に作り、それが `ccmsg-protocol` の `OP_ATTRIBUTES` / `TOPIC_ATTRIBUTES` になった |
| `hyoui` DR-0008 (05-27) | protocol を先行設計（CBOR framing + cap flags）し、PtyMux の語彙を借りて将来互換の枠を確保 |
| `cache-warden` DR-0009 (06) | control socket protocol v1 を先行定義（UDS / JSON Lines / `ping`・`status`・`kv.*`）し、以降の DR で拡張 |
| `llm-gateway` DR-0012 / DR-0020 | 「転送のたびに起きたこと」を events として先行定義し、`skipped` / `denials` を optional 追加のみで拡張 |

### 10.4 コンポーネントがメッシュにアクセスするのを切る — すべてを同じルートに、形式化した operation として投げて繋ぐ

| 証拠 | 内容 |
|---|---|
| `ccmsg` M1 / M2 (09-08) | 認可・capability・転送を 1 箇所の dispatch に集約し、「同じ情報の 2 経路目」を禁止。旧 daemon の実測（role 比較 95 箇所、同じ情報の 3 経路、push 抑制キャッシュ 3 実装）がメッシュアクセスの記録 |
| `llm-gateway` DR-0014 exchange | 1 転送の生涯を持つ型に観測フック（usage / stats / events）をすべて集約し、観測がモジュールごとに散るのを防ぐ |
| `hyoui` DR-0025 | 全 IO イベントを単一 reducer に通し、Effect layer で実 IO へ戻す |
| `bump-semver` DR-0031 | rev 翻訳を共通基盤化し、`vcs:` 入力と `vcs` サブコマンドの全 rev 受け口で同じ `translateRev` を通す |
| `cache-warden` DR-0024 | core の raw 値読み出しを capability gate の 1 箇所に集約 |

### 10.5 照合して分かったこと

- 4 パターンすべてが 2026-09-07〜08 の `claude-ccmsg` → `ccmsg` で **同時に全部** 現れている（inventory 3 本 → op table → DR-0032 → DESIGN の M1〜M6 → 契約リポジトリ）。本人が自覚できたのは、この 3 日間で 4 つを意識的に順番どおり実行したためと考えられる。
- それ以前は 1 リポジトリに 1〜2 つずつ現れていた（`llm-gateway` は 10.2 と 10.4、`hyoui` は 10.3 と 10.4、`kuu` は 10.1 と 10.2）。`ccmsg` v2 が全部入りの最初の例である。
- 10.2 の「壊して再設計」は `kuu-v0`（07-04）と `claude-ccmsg`（09-07）の 2 回あり、いずれも破壊前に実測（divergence 台帳 / inventory）が存在する。「壊すのを厭わない」は「根拠が数字で出たら」の条件付きである。
- 10.4 は ccmsg の会話規約（セッション間は優劣付き）とは別の層である。op の経路を 1 本にするのは daemon 内部の設計であり、セッション同士が対等かどうかとは独立している。
- 既存の用語を当てるなら、10.3 + 10.4 は単一 dispatch（action / reducer、CQRS の command 側）、10.2 の越境 grep 検出は architectural fitness function、10.1 は spec-first に近い。ただし本人はこれらの用語で考えていない（「そういうとこかな?」）ため、用語よりも「inventory → op table → DESIGN → 契約」という手順の方が後発リポジトリへの指示として再利用しやすい。

## 11. 違和感駆動開発 — AI をガラポンの出汁にする (2026-09-10 の本人の言葉)

§10 の 4 パターンは「形式化してから進める」流儀だが、`kuu` のような未知の領域では逆のアプローチを取る。本人の説明は次のとおり。

> ふわっとした IF (人間が渡されたらブチ切れるレベルの雑さ) を AI にぶん投げ、AI が四苦八苦して無理矢理形にしてきたのを見て、違和感を持ったところに「これは違う、こうすりゃいいんじゃね?」を返す。これを繰り返す (ガラポン) となんとなくできてくる。自分で手を動かしていたら何年経っても何もできない。「いつかやるリスト = 絶対やらないリスト」がここ 1 年で突然消化でき始めた。

### 痕跡

- **DR の supersede 数**: `kuu-v0`（3 月）は 61 本中 7 本、`kuu`（7〜8 月）は 140 本中 17 本、`claude-ccmsg` は 33 本中 19 本（v2 移行の「置き換わる予定 / 契約に吸収」を含む）。対して `hyoui` 5 本、`bump-semver` 4 本、`llm-gateway` 3 本、`cache-warden` 2 本。`kuu` と `ccmsg` で突出しているのは、この 2 つが「ふわっとした IF から始めた」領域であり、他は問題が既に見えていた領域（warden 系譜、`bump-semver`、`llm-gateway`）だからである。
- **archive DR の raw chat log**（`kuu-v0` DR-0002 / DR-0003、3 月）: ガラポン 1 回分の生ログを捨てずに残しており、7 月の逐語 research の原型になっている。
- **`kuu-v0` → `kuu` の VISION 引用**: 「v0 のまま進めても今の形には辿り着けなかった」という記述は、ガラポンの結果を捨てて違和感の側から再設計した記録そのものである。
- **findings の「判明した事実」形式**: AI が形にした物への違和感を、感想ではなく実測で返す型である。`design-principles-audit`（09-08）の 61 件は「AI が書いた DR に kawaz の規範を当てて出た違和感」の一覧にあたる。

### §10 との関係

§10（形式化してから進める）と §11（雑に投げて違和感で直す）は矛盾ではなく、対象の既知度に応じた使い分けになっている。

```mermaid
flowchart LR
  s11["§11 違和感駆動 (未知領域: kuu-v0 / claude-ccmsg)"] -->|"雑な IF → 違和感の言語化・実測"| pivot["IF の発見・棚卸し (inventory / divergence 台帳)"]
  pivot -->|"実装を捨て知見を残す"| s10["§10 形式化・契約ファースト (kuu / ccmsg v2)"]
  known["既知領域 (warden / bump-semver / llm-gateway / canddy)"] -->|"最初から形式化"| s10
```

| 領域 | 既知度 | 進め方 |
|---|---|---|
| warden 系譜、`bump-semver`、`llm-gateway`、`canddy-app-proxy` | 問題が自分の痛みとして既に見えている | §10: inventory → IF → 実装。壊すのは実測が出た時 |
| `kuu`、`ccmsg` のルーム / mesh、`hyoui` の TTY | 「こんな処理マシーンに流し込めば全部同じ形に落ちるのでは」という直感だけ | §11: 雑に投げ、形になった物の違和感で IF を発見してから §10 へ移行する |

`kuu-v0`（§11 で 3 か月）→ `kuu`（§10 で spec-as-core）と、`claude-ccmsg`（§11 で 2 か月）→ `ccmsg`（§10 で契約ファースト）は、いずれも §11 から §10 への移行がリポジトリの切り替えとして表れている。§9 の「ボトムアップで作り切ってから捨て、トップダウンで作り直す」はこの移行の外形である。

### 感想

「いつかやるリスト = 絶対やらないリスト」が消化され始めたという実感は、2026-03 以降で 17 リポジトリ・約 6,000 commits という密度に数字として表れている。一方でその速さの代償として、`kuu`（v1 未リリース）、`cache-warden`（draft DR 5 本）、`hyoui`（open 42 本）のように「ガラポンの途中で次の違和感へ移った」状態のリポジトリが並ぶ。これ自体は違和感が出なくなれば止まる §11 の性質であり、止まっているのは今そこに違和感が無いからとも読める。逆に、`hyoui` の恒常 red や `kuu` の 5 プロファイルのように違和感が出にくい残作業は §11 では拾われにくい。そこを §10 側（テストによる固定、green の規範）が受け持つ構造になっており、9 月にその仕組みが整ったことで、§11 で作った物を §10 で仕上げる両輪が揃ったと思う。
