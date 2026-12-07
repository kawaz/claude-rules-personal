# エコシステムレビュー指摘 — cache-warden (系譜: ssh-agent-router → authsock-filter → authsock-warden → cache-warden)

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 系譜評価 (9/10、4 リポジトリを clone)

| 世代 | 期間 | 規模 | 一般化の段 |
|---|---|---|---|
| `ssh-agent-router` | 2025-12-31〜2026-01 | Rust 978 行 / 12 commits | 1 つの upstream agent から fingerprint 別の複数 socket を作る（ルーティング） |
| `authsock-filter` | 2026-01〜04 | 7k 行 / 156 commits | フィルタ（fingerprint / comment / 鍵種 / GitHub user / keyfile、glob・regex）とログ。README の動機「agent は全鍵を出すので MaxAuthTries に当たる、意図しない identity 露出、GitHub で別アカウントに繋がる」がこの系譜の原点 |
| `authsock-warden` | 2026-04〜05 | 12k 行 / 151 commits | `op`（`op://`）からの鍵取得とローカル署名、プロセス認識アクセス制御（PID + プロセスツリー）、4 状態ライフサイクル（Not Loaded → Active → Locked → Forgotten）、remote re-auth、mlock / zeroize / ptrace 拒否、OS service。daily use に到達した最初の世代 |
| `cache-warden` | 2026-04-10〜08-16 | 79k 行 / 392 commits / 9 crates | コアを「秘密値のセキュア KV キャッシュ（soft / hard TTL、再認証で延長、プロセス認証）」へ一般化し、SSH 鍵は authsock アダプタとして載せる。DR-0004 で後継宣言、v0.24 で `authsock-warden` と parity（Phase 2）、dogfood（Phase 3） |

1 世代ごとに問題を 1 段だけ一般化し（ルーティング → フィルタ → 鍵のライフサイクルと `op` → 秘密値全般）、各世代が前世代を daily use で置き換えてから次へ進んでいる点が特徴的である。`cache-warden` は DR 29 本 + draft 5 本、テスト 1,635 件を持ち、`macos-process-inspect`・`macos-tcc`・`cache-warden-webauthn` を独立 crate に切り出している。TouchID については draft-DR-0031 で 1Password の `.app` をリンク解析（`otool`）して `LocalAuthenticationEmbeddedUI.framework` を突き止め、PrivateFrameworks ではない公開 API（macOS 12+）であることを実機ヘッダで確認した上で `objc2-local-authentication-embedded-ui` crate を採用しており、「自作せずライブラリを選んだ」側の好例である。8/16 以降は停止中。

## 指摘一覧

### CW-1 ★1 [時期: ccmsg 安定後] passkey 設計を reference の形へ寄せる (バックポート)

- 判明: passkey の初出は `cache-warden` だが進捗が止まり、`ccmsg` 側で登録・複製・ゲートのケースが出揃った結果が reference になった。`cache-warden` の旧設計（draft-DR-0032: WebRTC DataChannel + GitHub Pages を rpId とし、ブラウザから CLI を承認する向き、assertion 検証は `webauthn-rs`）は打ち消し候補である。
- 修正案: `docs/issue/` に backport issue を起票し、R-12 の表へリンクする。中身は (1) draft-DR-0032 を supersede する DR（向きを reference に合わせ、登録は CLI 発行 URL、承認は host の生体認証を任意ゲート (b) として積む）、(2) WebRTC / GitHub Pages 経路への supersede 注記、(3) 実装は再開時、とする。
- 注意: `cache-warden` の「TTL 延長を生体認証で行う」要件は登録時ではなく利用時の承認であるため、reference の任意ゲート (b) で足りるか先に確認し、足りなければ reference 側に「利用時の承認」を追加する。`webauthn-rs` と自作の比較は P-4 の比較フェーズ（ccmsg の自作を上げ切ってから）で判断する。

### CW-2 ★1 [時期: ccmsg 安定後] `daemon register` → `service register` 体系へ寄せる (バックポート)

- 指摘: 現状は `cw daemon register` で OS 登録まで行っており、`supervise` と `service` の分離が無い。README の FDA（Full Disk Access）言及は、reference 末尾の「署名済み launcher を別途登録し supervise の起動と死活監視に徹する」構成そのものである。
- 修正案: issue を起票して R-12 へリンクし、`service register/unregister/status` を追加して `daemon register` を alias 経由で非推奨化 → `daemon supervise` → FDA 回避の署名済み launcher 化、の順で進める。

### CW-3 ★2 draft DR 5 本 (0030〜0034) の Status を実態に合わせる

- 指摘: draft-DR-0031（TouchID dialog）と draft-DR-0032（リモート承認）は Status 行に「方向性 / 方式は kawaz 裁定済み (2026-07-10)」と書きながら 2 か月間 Draft のまま放置されている。0030（kv peer-identity guard）・0033（signed-by）・0034（暗号化永続 vault、tri-review 済み）も Draft のままである。裁定済みなら Accepted（未実装）にしてよく、hyoui の DR-0025 / DR-0028 と同じ「裁定は済んだが DR が Proposed/Draft で止まる」状態になっている。
- 修正案: 5 本を「Accepted（未実装）」か「Draft（裁定待ち: 未決事項を明記）」に振り分けて `draft-` プレフィックスを外す。0032 は CW-1 の supersede 対象のため、Accept せず backport issue へ回す。

### CW-4 ★1 `cache-warden-cli` crate 44k 行 (全体の 55%)

- 指摘: DR-0002「lib は依存最小、cli は Homebrew 配布」の裏返しとして、daemon 本体（`handler.rs` 6.8k / `server.rs` 4.9k / `authsock.rs` 4.8k）がすべて cli crate に入っている。DR-0008（単一デーモン直担）の設計自体は正しいが、crate 名と中身（ほぼ daemon 全体）がずれている。`stable-which` DR-0013 や `bump-semver` B-2 と同じ「名前と実態の乖離」である。
- 修正案: 再開時に `cache-warden-daemon` crate を切り出し、cli crate は本当に CLI だけにする。優先度は高くないので急がない。

### CW-5 ★1 e2e flaky 1 本

- 指摘: `2026-08-12-e2e-pin-reauth-flaky-once`（高負荷並列で 1 回だけ FAILED）が open のまま残っている。`test-integrity` の 5 項目（不安定さの軸 / 再現条件 / 真因仮説 / 即直せない理由 / 追跡）を埋める対象であり、hyoui H-1 や ccmsg C-5 と同じ課題である。
- 修正案: P-34（clock 注入）の適用候補である。pin や soft expiry は時間依存のため、`Date.now` 相当を注入して時計を進める形にすれば並列負荷に左右されなくなる。

### CW-6 ★1 系譜の終端をすべて `cache-warden` に向ける

- 指摘: `ssh-agent-router` と `authsock-filter` の README が「Successor: authsock-warden (in active daily use)」を指しており（`authsock-filter` は 6/10 に本文で `cache-warden` に触れたが冒頭は warden のまま）、`authsock-warden` の README には後継表示が無い。DR-0004 の Phase 4（`authsock-warden` 引退）に到達しているなら、3 リポジトリとも `cache-warden` を指すべきである。
- 修正案: `docs/runbooks/repo-retirement.md` の手順に従い、3 リポジトリの README 冒頭を「Successor: cache-warden」に統一し、`authsock-warden` に unmaintained 表示を追加する。DR-0004 にも Phase 4 到達日を記載する。
