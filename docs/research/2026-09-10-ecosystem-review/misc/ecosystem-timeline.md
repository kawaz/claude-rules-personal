# kawaz エコシステム年表 — 2025-12-17 → 2026-09-10 (9 か月) v2

clone した 24 リポジトリの git 履歴（計 8,309 commits）と、この 2 日間の会話で kawaz から聞いた来歴を合わせた年表である。日付は git の初回コミットまたは該当コミット日を示し、git に残らない出来事（セッションログ側の議論、転職、使い方の変化）には「(談)」を付した。会話に挙がらなかった `claude-*` プラグイン群、`kazahana-*`、dotfiles、業務側（private）は含まない。

改訂履歴:

- **v1 → v2**: 2 月の空白を「仕事が忙しかった月 (談)」へ訂正（設計が進んでいた月という v1 の推測は外れ）。ホームスピーカーの来歴を「談として聞いた背景」節に追加。

## 月別の活動量

| 月 | commits | 主なリポジトリ | 一言 |
|---|---|---|---|
| 2025-12 | 161 | `markdown.mbt` 137、csa 15、`ssh-agent-router` 9 | MoonBit と Claude Code の両方が始まる |
| 2026-01 | 164 | `authsock-filter` 143 | ssh agent フィルタ。`claude` ブランチの PR を人が merge する協働 |
| 2026-02 | 44 | csa 32 | 仕事が忙しく個人リポジトリは静か (談) |
| 2026-03 | 675 | `kuu.mbt` (v0) 410、csa 92、`grapheme.mbt` 65 | `kuu-v0` に集中。DR / research / ペルソナレビュー / raw log が始まる |
| 2026-04 | 182 | `authsock-warden` 141、`stable-which` 24 | warden 第 3 世代が daily use に到達 |
| 2026-05 | 547 | `hyoui` 286、`bump-semver` 235 | docs 標準の原型（`bump-semver`）と findings / journal（`hyoui`） |
| 2026-06 | 793 | `bump-semver` 193、`cache-warden` 147、`hyoui` 145、`kuu.mbt` 84 | 既存リポジトリへ docs 標準を一斉適用。rules central と `die` が生まれる |
| 2026-07 | 3,612 | `kuu` 1,088、`claude-ccmsg` 986、`kuu.mbt` 717、`hyoui` 241 | 最多の月。`kuu` 再設計と `ccmsg` v1 が並行進行 |
| 2026-08 | 1,357 | `kuu.mbt` 304、`claude-ccmsg` 297、`kuu` 280、`llm-gateway` 186 | `llm-gateway` が CLIProxyAPI を置き換え |
| 2026-09 (10 日間) | 774 | `claude-ccmsg` 252、`llm-gateway` 201、`ccmsg` 139、rules 113 | `ccmsg` v2、daemon / service 体系、rules 再編が 2 日に集中 |

## 年表

### 2025-12

- 12-17 **`markdown.mbt`** — CST ベースの増分 Markdown パーサ。MoonBit 系の最古。
- 12-28 **`claude-session-analysis`** — Claude Code の jsonl を読む skill。当初は idea-storage 用（セッションログから knowledge を拾う、業務日誌を書かせる）だった (談)。
- 12-31 **`ssh-agent-router`** — 1 つの agent から fingerprint 別の socket を作る。warden 系譜の第 1 世代。動機は 1Password の agent が数十本の鍵を全部出して MaxAuthTries で出禁になる問題だった (談)。

### 2026-01

- 01-01 **`authsock-filter`** — フィルタ + ログ。1 月だけで 143 commits。`claude/*` ブランチからの PR を kawaz が merge する形で AI との協働が始まる。
- 1 月頃、`kuu` の設計議論がセッションログ側で始まる (談)。git 上の実体は 3 月から。

### 2026-02

- 仕事が忙しかった月 (談)。csa に 32 commits のみ。

### 2026-03

- 03-04 **`kuu.mbt` (`kuu-v0`)** — 「initial empty commit」の直後に「既存 CLI パーサ調査」「色々調査」を投入し `research/` が始まる。同日 **`sandbox-moonbit`**、**`kuu`**（空コミットで確保）。
- 03-04〜03-20 `kuu-v0` に 410 commits。combinator ベースの引数パーサを実装。03-10 に **5 ペルソナ並列レビュー**を DR-0038 として記録し、03-20 に `docs/records/` を `docs/decisions/` へフラット化して **DR 4 桁 + superseded 表 + raw chat log の archive DR** を整えた（DR 61 本）。ここが docs 体系の発生源 (談: DR や findings を始めたのは `kuu`)。
- 03-16 **`timespec.mbt`**、03-17 **`grapheme.mbt`** — `kuu` の周辺部品。
- 03-31 **`stable-which`** — 4 つ目の常駐 CLI を作る中で「焼き込むパスが upgrade で壊れる」痛みから生まれた。dotfiles 整理で nix / mise / brew / go / npm の配置を整理していた時期と重なる (談)。

### 2026-04

- 04-02 **`authsock-warden`** — `op` 統合、プロセス認証、4 状態ライフサイクル、mlock / zeroize。5 月まで 151 commits で daily use に到達。
- 04-09 `stable-which` DR-001（lib / cli の workspace 分離）、DR-003（「安定性は不安定パターンの不在で判定」）。
- 04-10 **`cache-warden`** — DR-0001（外部 volatile ソケットの安定 symlink 提供）で開始。この時点ではまだ warden の後継ではなかった。

### 2026-05

- 05-09 **`bump-semver`** — 初日から issue / DR / README-ja / justfile が揃う docs 標準の原型。動機は justfile に書くと数十行になる version bump や vcs 操作を 1 行にすること (談)。
- 05-11 `bump-semver` に「増やさない」の語が初出。
- 05-27 **`hyoui`** — PoC を全削除して DR-0001 / 0002 から再開。findings / journal / REVIEW-BACKLOG（8 ペルソナ + Codex + Gemini の itumono レビュー）/ CBOR protocol が初日から揃う。前身は shimux → cmux-msg → die の TTY 実験であり、動機は「claude の TUI からの解放」(談)。
- 05-29 csa「docs-structure 標準へ移行」— 標準の名前が付いた最初のコミット。
- 05-30 `bump-semver` DR-0020: `vcs` サブコマンド群。ローカルは jj、CI は git という差を吸収する層が必要で、リモートとの version 比較とも重なるため分離しなかった (談)。

### 2026-06

- 06-01〜06-18 各リポジトリの justfile が `bump-semver vcs` を dogfood する形に収束（`hyoui` 06-02、`cache-warden` 06-10、`stable-which` 06-13、csa 06-18）。
- 06-10 `cache-warden` DR-0004: `authsock-warden` の後継・吸収を宣言し、コアを「秘密値のセキュア KV キャッシュ」に一般化。同日 `authsock-filter` に unmaintained 表示。
- 06-13 `stable-which` DR-016: durability モデル（allow-list、Unknown は安全側）。findings に Homebrew / nix / mise / aqua / rye の実機調査を記録。
- 06-14 `cache-warden` DR-0022 に「Codex review」を記録。
- 06-16 `cache-warden` DR-0024: capability-based access gate。
- 06-25 **`claude-rules-personal`** — common / personal / work-overlay の 3 層 + `install.sh` で開始。
- 06-27〜29 **`die`** — 3 日で完成。4 言語並行実装 → Zig 採用、unit 67 + e2e 133、3 OS マトリクス、わざと落とすリリースでゲートを実証。テストの実験場だった (談)。
- 06-29 **`claude-ccmsg`** — `cmux-msg`（p2p）の書き直しとして DR-0001（中央 daemon + room）で開始。room 概念は、対等な複数セッション会議が発言リレー・社交辞令・エコーチャンバーで崩れた実害から生まれた (談)。
- 06-29 `kuu-v0` の最終コミット（test / ci）。同日 arggen 第 0 フェーズ議論（別セッション、談）。

### 2026-07

- 07-03 `hyoui` DR INDEX に Status 列（✅ / 🟡 / ⬜）。csa の最終コミット（v0.14.1）。
- 07-03 `claude-ccmsg` research に **kawaz 設計発言の逐語集** —「DR はこれを正本として参照、パラフレーズで変質したら逐語優先」。
- 07-04 **`kuu` 再設計** — 5 月の設計セッション（「全要素は同型」、2 層 AST）を docs へ投入。`kuu-v0` を捨て、`kuu`（spec-as-core）+ `kuu.mbt` main（参照実装）の 2 リポジトリ体制へ移行。`slice` ブランチで垂直スライス PoC（07-04〜06）。
- 07-09 `claude-ccmsg` DR-0004: webui の Origin 検証（identity pinning）。
- 07-10 `cache-warden` draft-DR-0031 / 0032: TouchID は 1Password の `.app` をリンク解析して `LocalAuthenticationEmbeddedUI` を採用（ライブラリ側を選んだ例、談）、リモート承認は WebRTC DataChannel + passkey。同日 `claude-ccmsg` issue に WebRTC transport を起票。
- 07-12 **`canddy-app-proxy`** — Caddy + tailscale + LE DNS-01 でローカルアプリを `*.kawaz.jp`（apps）と `*.tmpspace.net`（sandbox）の 2 eTLD+1 で https 公開。「localhost で満足しない」方針の実体 (談)。
- 07-14 / 07-20 `claude-ccmsg` と `kuu` に **`QUESTIONS.md`** と 👺 ラベル運用を導入。
- 07-15 **`kuu-cli`** を作成。
- 07-16 `claude-ccmsg` に `docs/inbox`（kawaz の雑メモを AI が拾う経路）。
- 07-21 `hyoui` DR-0028（graceful upgrade、未実装）。
- 07-26 `rules-personal` に skills / agents（model × effort の worker 体系）を追加。`ssh-agent-router` に unmaintained 表示。
- 07-28 **`llm-gateway`** — DR-0001「スコープとアーキテクチャ」。前身 CLIProxyAPI の偽装が実障害の原因だったため「介入は最小限」で開始。初日から docs 標準 + `knowledge/` + MANUAL を整備。
- 07-29 `hyoui` DR-0031: `web service register`（常駐する gateway のみ OS 登録）。

### 2026-08

- 08-01 `bump-semver` 最終（v0.48.2）。`hyoui` DR-0027 web gateway 実装完了、DR-0033 leader takeover。
- 08-04 `llm-gateway` DR-0014: 三境界（ingress / egress / exchange）+ provider preset、「core は provider の名前を 1 つも知らない」。provider が初めて複数になる（codex ネイティブ対応）契機。
- 08-11 `llm-gateway` に `ResponseAdmission`（本文先頭を見てからの採用判定）。
- 08-12 `claude-ccmsg` の commit 密度が急上昇（8 月 297、9 月 252）。TUI から Claude を触る機会が激減し ccmsg 経由が主になった (談: 開発開始から 1 週間経たずに)。
- 08-14 `cache-warden` に tri-review、draft-DR-0034（暗号化永続 vault）。08-16 が最終コミット。
- 08-16〜17 `kuu` / `kuu.mbt` に issue 20 本を棚卸し起票して停止（`kuu.mbt` v0.3.0、conformance green、`decoded=317` / `733 cases`）。
- 08-16 `canddy-app-proxy` 最終（SSE 中断 findings）。
- 08-21〜25 `hyoui`: attach 初回 redraw の契約、terminal link、scrollback 保持。08-25 が最終。TUI からの解放という目的を達成し、ccmsg の launcher の裏で動く実行基盤になった (談)。
- 08-27 `claude-ccmsg` findings: Claude Code ネイティブの `SendMessage` を実機確認し ccmsg との差分を記録。`SendMessage` 用にプロセス毎の unix socket が生えたことから、TUI でもツール通知でもない第 3 の配送ルートを発見 (談)。

### 2026-09

- 09-02 `llm-gateway` knowledge: prompt cache と thinking の事実。
- 09-03 `llm-gateway` findings: prompt cache 調査。
- 09-07 `claude-ccmsg` findings 3 本（**daemon / protocol / webui component の inventory**）を同日に書き、DR-0032「リポ分離と規約ファーストの作り直し」を決定。webui 37k 行の密結合を実測して判断した。背景には multi-host cluster 構想（MBP と自宅サーバ、instance 間は対等でどこに繋いでも全部見える）があり、mesh のピア認証とセルフ判定の手順は kawaz が先にまとめてから AI と問答した (談)。
- 09-08 **`ccmsg` (v2) + `ccmsg-protocol`** — DESIGN の定型（目的 → 増やさないもの M1〜M6 → 前提表 → 層と責務 → 責務外 → 不採用 → テスト方針 → 確定判断）が完成。「満たさない場合」列を持つ前提表が初出。同日 `claude-ccmsg` は `design-principles-audit` を実施（規範で自身の DR 群を監査、61 件を 13 commit で修正）。
- 09-08 `llm-gateway` findings「cache TTL は hit で更新される」→ DR-0027（keepalive を合図方式から replay へ置換、Proposed）。
- 09-09 `llm-gateway` DR-0028: `daemon` / `service` サブコマンド体系、`register` の冪等化、「置いてある版 / 走っている版」。同日 v0.44.0〜0.44.2。
- 09-09 **`claude-rules-personal` 大幅整理** — findings 2 本（skill 34 本の仕分け、rule 14 件の降格候補）→ 3 分類（常時 / skill / reference）→ skill 21 本を reference 8 トピックへ移設 → 思想 3 件を常時に昇格（`test-integrity` 新設）→ `vcs-guide` hook → agents 命名統一 → `auth-patterns/` 3 本（passkey / peer-auth / self-endpoint）と `cli-daemon-subcommands` を「後発で見えた形を先行へ戻す」標準として抽出。常時ロードは 128KB → 78.6KB、v0.7.0 → v0.8.10（11 リリース）、起動時コンテキストは 130〜150k → 115k（実測、談）。
- 09-09 `ccmsg` v2 に DESIGN §11.3 の M1〜M6 テストがすべて揃う。契約 1.0.0 → 1.4.0（passkey の family / tombstone / 登録転送）。protocol と daemon で 2 日間 208 commits。
- 09-09〜10 本レビューを実施。指摘リスト v18（R / C / V1 / H / CW / CA / B / SW / D / S / L / K 項目、バックポート候補 P-1〜P-48）、変遷レポート v4。

## 数字で見る 9 か月

- リポジトリ数: 24（本年表の範囲）、総 commits: 8,309、うち 7 月が 3,612（43%）。
- DR 総数: **426 本**（`kuu` 140 + `kuu-v0` 61 + `bump-semver` 43 + `cache-warden` 37 + `hyoui` 33 + `claude-ccmsg` 33 + `llm-gateway` 28 + `authsock-warden` 18 + `stable-which` 16 + `die` 9 + `kuu.mbt` 6 + csa 1 + `ccmsg` 1）。
- 世代交代が起きた 4 系譜: warden 4 世代（12 月 → 4 月）、messaging 3 世代（`cmux-msg` → `claude-ccmsg` 6 月 → `ccmsg` 9 月）、kuu 2 世代（v0 3 月 → spec-as-core 7 月）、TTY 系譜（shimux → `cmux-msg` → `die` → `hyoui` 5 月）。
- 「全部捨てて作り直した」回数: 2 回（`kuu-v0` 07-04、`claude-ccmsg` 09-07）。いずれも廃棄前に実測がある。
- 使わなくなったもの: `cmux-msg`（`ccmsg` へ）、csa（`ccmsg dump` へ、8 月）、CLIProxyAPI（`llm-gateway` へ、7〜8 月）、`ssh-agent-router` / `authsock-filter` / `authsock-warden`（`cache-warden` へ）、TUI で Claude を触ること（8 月、談）。

```mermaid
flowchart LR
  subgraph warden["warden 系譜 (4 世代)"]
    w1["ssh-agent-router (2025-12)"] --> w2["authsock-filter (2026-01)"] --> w3["authsock-warden (2026-04)"] --> w4["cache-warden (2026-04〜08)"]
  end

  subgraph msg["messaging 系譜 (3 世代)"]
    m1["cmux-msg (p2p)"] --> m2["claude-ccmsg v1 (2026-06)"] --> m3["ccmsg + ccmsg-protocol v2 (2026-09)"]
  end

  subgraph kuu_g["kuu 系譜 (2 世代)"]
    k1["kuu-v0 (2026-03)"] -->|"廃棄・再設計"| k2["kuu + kuu.mbt (2026-07)"]
  end

  subgraph tty["TTY 実験系譜"]
    t1["shimux"] --> t2["cmux-msg"] --> t3["die (2026-06)"] --> t4["hyoui (2026-05〜08)"]
  end
```

## 談として聞いた背景 (git に無い情報)

- **業務アカウントと warden 系譜の 2 つ目の動機**: 1 年半前に emrd へ転職して業務用 GitHub アカウントを分けた際、`github.com` で鍵だけ異なり ControlPath の再利用で個人鍵のまま業務リポジトリへ繋がり、git プロトコルに認証が無いせいで黙ってタイムアウトする問題に直面した。現在は ssh config の `Match exec` で `IdentityAgent` と `ControlPath` を切り替え、その 2 つの agent socket を warden が出す構成にしている。
- **diary レシピ**: csa timeline（現在は `ccmsg dump`）の出力を丸ごと渡し、セッションの出来事を業務日誌ではなく「何を感じたか、kawaz への気持ち（ネガティブも可）」の日記として AI に書かせるレシピが一番楽しいとのこと。
- **違和感駆動と形式化の使い分け**: 「いつかやるリスト = 絶対やらないリスト」がこの 1 年で AI のおかげで突然消化され始めた。未知の領域は雑な IF を AI に投げて違和感で設計を引き出す「違和感駆動」、既知の領域は inventory → IF 規約 → 実装の「形式化してから」で進めている。
- **ホームスピーカー（リポジトリ未公開、ローカル進行中）**: 5 部屋すべてに ReSpeaker XVF3800 + XIAO ESP32S3 を 1/4 球コーナー棚へ設置して日常的に dogfood 中。エッジ側で wake word を拾い、以降の音声をサーバ室へストリーミングして文字起こしし、家電操作コンテキスト付き LLM（Nature Remo / SwitchBot / BLE 照明 / 自作 API / カレンダー）で制御する（調べ物や雑談も対応、TTS は発話元の部屋へ返却）。定型パターンしか受け付けない既製品に対し、「ハードだけ完成品、ソフトは自作」で自由度を取っている。さらに BLE RSSI による在室検知を raw + 変化点の 2 層（Parquet / DuckDB）で蓄積する構想もあり、デバイス別時系列と実地確認により電池切れのスマホでも最後の電波からどの部屋のどのあたりか 2m 程度で特定でき、ホームスピーカーの LLM に音声で尋ねれば答える。
- **ccmsg の配布構想**: 自慢したいプロダクトだが、現状のセットアップは一般利用者には難しい。配布するなら `hyoui` は単一バイナリなので同梱、`llm-gateway` は任意（usage / quota / keepalive が無いだけ）、`canddy-app-proxy` は `tailscale serve` を最小構成とする案がある。さらに先には webui を Cloudflare の静的サイトにし、WebRTC DataChannel + candidate 付き URL + passkey で NAT 越しに 1 クリック接続する構想もある（signaling の返路は Worker + KV 等を拡張ポイントにする）。
