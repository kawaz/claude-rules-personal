# codex plugin の broker・background・結果取得機構

- 起票: 2026-06-15
- 対象: `openai/codex-plugin-cc`（commit: clone 時点の HEAD）
- 動機: 「codex にレビューさせて」と依頼すると `/codex:status` → `/codex:result` を手動実行させられ、`/codex:setup` すると詰まりが解消することがある。この因果関係を憶測なく特定する。

> ラベル規約（`claude-plugin-reference` 準拠）: `[コード確定]` = companion script のコードで確認、`[spec]` = 公式ドキュメント、`[未検証]` = 実機未確認（要検証 → 格上げ）、`[推論]` = 確定事実からの演繹

## 判明した事実

### F1. 素の `/codex:setup` は永続 state を書かない

`buildSetupReport` は node / npm / codex の有無・auth・review gate を点検して返すのみである。state file に書き込むのは `--enable-review-gate` / `--disable-review-gate` 指定時の `config.stopReviewGate` に限られ、素の `/codex:setup` は state を一切変更しない。[コード確定]

したがって、毎セッションの予防的 setup は無意味であり、review gate も project 単位で永続するため 1 回の設定で足りる。[コード確定]

### F2. 「setup すると協調する」の正体は broker（session runtime）の確立

`/codex:setup` は `getCodexAuthStatus` 内で `CodexAppServerClient.connect` を呼び、これが broker（codex app-server プロセス）に接続する副作用を持つ。[コード確定]

- broker は `os.tmpdir()` に `mkdtempSync` で作られた一時ディレクトリで動く実プロセスで、endpoint・pid・log を持つ。[コード確定]
- broker session file は `resolveStateDir(cwd)/<BROKER_STATE_FILE>` に保存されるが、本体プロセスが死ねば再利用できない。[コード確定]
- `session-lifecycle-hook.mjs` の `handleSessionEnd` が `teardownBrokerSession` を呼ぶため、broker は session 終了時に破棄され、セッション単位で揮発する。[コード確定]

つまり setup 自体が協調を生むのではなく、setup が broker を温める契機になっており、詰まった時の手動 setup は事実上「broker リセットボタン」として機能していた。[推論]

### F3. status / result は `session_id` 紐付けで job を解決する

`getCurrentClaudeSessionId()` は環境変数 `CODEX_COMPANION_SESSION_ID` を読む。この変数は `handleSessionStart`（SessionStart hook）が `CLAUDE_ENV_FILE` 経由で書き込む。[コード確定]

- `session_id` が無い場合（hook 未発火・`CLAUDE_ENV_FILE` 不在）、`filterJobsForCurrentClaudeSession` はフィルタせず全 job を返す（null 時 fallback）。[コード確定]
- 紐付けが曖昧な状態では Claude が「このセッションの job」と確信できず、`status` / `result` の実行を kawaz に振りやすくなる。[推論]

### F4. background 実行は detached worker で別プロセスに broker を立てる（詰まりの主因）

`--background` 指定時、`enqueueBackgroundTask` → `spawnDetachedTaskWorker` が `spawn(..., { detached: true, stdio: "ignore" })` と `child.unref()` で完全に切り離された別プロセスを起動する。[コード確定]

帰結（すべて `[コード確定]` からの `[推論]`）:

- detached worker は自プロセスで broker を立てるため、メインの Claude session と broker が非共有になり、メイン側からは runtime が `direct` のまま見える（詰まりの一因）。
- `child.unref()` により親は待たず即リターンし、結果は worker が非同期にファイルへ書き出すため、`status` / `result` を叩く以外に取得経路が無くなる。
- 一方 foreground（`handleReviewCommand` や `--background` なしの `handleTask`）は同一プロセスで broker を立て、結果をそのまま返す。つまり broker がメインで立つのは foreground 実行時のみである。[コード確定: `handleTask` の background 分岐は `options.background` ガード内のみ]

### F5. `review.md` のデフォルトは background に倒れやすい

`commands/review.md` の Execution mode rules は「明らかに小さい（1〜2 file）ときだけ wait を勧め、それ以外・規模不明を含むすべてで background を勧める」と定めている。[コード確定: `commands/review.md` 本文]

そのため kawaz が `--wait` / `--background` を指定せず「codex にレビューさせて」と頼むと、Claude は規模見積もりで background に倒れ、F4 の破綻連鎖に入る。[推論]

### F6. rescue subagent への prompt 文言が内側 background 判定を引っ張る（2026-06-15 反証イベントで確定）

`codex:codex-rescue` subagent は forwarding wrapper であり、prompt を内側 companion にそのまま渡す。内側は F5 のデフォルト判断（規模不明なら background）を引き継ぐため、prompt 内の示唆語が判定を強く引っ張る。[実機確定: 下記「P-TODO1 部分検証」参照]

- `--background` を直接書かなくても、「background で」「長時間 task OK」「放置で」「気長に」「並行で」などの示唆語があると内側が background に倒れ、F4 の detached worker 経路に入る。
- その結果、外側 Agent の `<result>` には job ID 文字列のみが返り、`status` / `result` の手動回収が発生する。

したがって二層構成（P2）の成立には「内側 background を発火させない prompt 文言ガード」が必須である。ルール `for-me/rules/plan-review-with-codex.md` の「prompt に書いてはいけない語」節として明示済み。

## 実用的な示唆・ベストプラクティス

### P1. 詰まりの根本原因

「background 実行 → detached worker → broker 非共有 → 結果ファイル送り → `status` / `result` 手動回収」という連鎖が原因である。kawaz が明示的に background を選ばなくても、`review.md` のデフォルト判断（F5）により Claude が background に倒れることで発生する。setup 不足が原因ではない。

### P2. 解決の核: rescue subagent による二層（外側 background / 内側 foreground）構成

`codex:codex-rescue` は Agent tool で起動する subagent である。以下のように外側と内側を分ける。

```mermaid
flowchart LR
    Main["メイン Claude セッション"] -->|"Agent tool (run_in_background: true)"| Rescue["codex:codex-rescue subagent"]
    Rescue -->|"foreground 同期実行 (background 示唆語を排除)"| Companion["codex companion + 同一プロセス broker"]
    Companion -->|"結果全文を返却"| Rescue
    Rescue -->|"task-notification の result で自動回収"| Main
```

- **メイン → rescue subagent**: `run_in_background: true` で起動し、メインを非ブロックに保つ（kawaz の「チャット常時開放」方針を満たす）。
- **rescue subagent → codex companion**: prompt に `--background` を渡さず、かつ background 示唆語を含めない（F6）。これにより `handleTask` が foreground 同期実行に流れ（F4 の background 分岐を踏まない）、subagent プロセス内で broker が立ち結果取得まで完走する。[コード確定: `handleTask`]
- 完了時、結果は `<task-notification>` の `<result>` でメインに返る。[部分検証済 (2026-06-15): F6 違反下では崩壊することを実機確認、文言ガード遵守下の完全動作は未検証]

外側を background・内側を foreground にすることで、非ブロックと broker の一貫性・結果自動回収を両立でき、`status` / `result` の手動回収を無くせる。[文言ガード前提、P-TODO1 残課題]

### P3. companion の直叩きは引き続き禁止

F4 / P2 は rescue subagent 経由が前提である。companion script の bash 直叩きは review contract・job tracking・broker 管理をバイパスするため、従来通り禁止する。

### P4. 残るトレードオフ

rescue subagent 内部が foreground で回る間、subagent 内の bash 経由 codex 実行は Claude Code の Bash tool 10 分制約を受けうる [spec: `BASH_MAX_TIMEOUT`]。大規模な一発レビューでは subagent 内部でタイムアウトしうるが、ループ用途（各周の差分が小さい場合）なら実害は出にくい。A / B / C どの設計でも完全には消せない構造的制約である。

## 検証の詳細

### 確定事実の出典（companion script）

| 事実 | 関数・箇所 |
|---|---|
| F1 | `buildSetupReport` / `handleSetup`（`setConfig` は review-gate 時のみ） |
| F2 | `getSessionRuntimeStatus`, `getCodexAuthStatus` → `CodexAppServerClient.connect`, `broker-lifecycle.mjs` (`mkdtemp` / `teardownBrokerSession`), `session-lifecycle-hook.mjs` `handleSessionEnd` |
| F3 | `getCurrentClaudeSessionId`, `filterJobsForCurrentClaudeSession` (null fallback), `handleSessionStart` `appendEnvVar` |
| F4 | `spawnDetachedTaskWorker` (detached / unref), `enqueueBackgroundTask`, `handleReviewCommand`（foreground 同一プロセス）, `handleTask`（background ガード） |
| F5 | `commands/review.md` Execution mode rules |
| F6 | 下記「P-TODO1 部分検証」の実機観測 |

### P-TODO1 部分検証（2026-06-15、CC: Opus 4.7[1m]）

#### 観測イベント

`for-me/rules/plan-review-with-codex.md` 改訂作業の発注時、メイン（Fable 5）から rescue を以下の条件で起動した。

- 起動: `Agent({ subagent_type: "codex:codex-rescue", run_in_background: true, prompt: ... })`
- prompt 末尾に「長時間 task OK、background で進めてください」と記載

結果: `<task-notification>` の `<result>` には `"Codex Task started in the background as task-mqeik2ip-3ew8t7. Check /codex:status task-mqeik2ip-3ew8t7 for progress."` のみが返り、レビュー結果全文は載らず kawaz の手動回収が必要になった。

#### 解釈

- 外側 Agent は background だったためメイン非ブロックは確保された（二層構成の外側は成立）。
- 内側 rescue が detached background 経路（F4）に流れ、`<result>` が job ID 文字列のみになった。
- 原因は prompt の「長時間 task OK、background で進めてください」が F5（`review.md` デフォルト判断）を background 側へ倒したことにある。`--background` を直接書かなくても示唆語で同等の崩壊が起きる（F6）。
- P2 の二層構成自体は理論上成立しうるが、prompt 文言ガードは「`--background` を書かない」だけでは不十分であることが実機で確定した。

#### P-TODO1 の格上げ

- P-TODO1 は「F6 違反下で崩壊する」点を実機確定（ルールへの文言ガード追加の根拠）。
- 完全な肯定検証（文言ガード厳守時に `<result>` に全文が載ること）は別途必要。
- ルール `for-me/rules/plan-review-with-codex.md` に「prompt に書いてはいけない語」「prompt に書くべき語」節を新設し、禁則語リストと推奨文言を明示した。

### P-TODO（実機検証待ち → 検証後に格上げ）

- [x] **P-TODO1（反証側）**: F6 違反下で崩壊することを実機確定 (2026-06-15)。
  - [ ] **P-TODO1'（肯定側、要追検証）**: 文言ガード厳守時に `<result>` 全文が返るか確認する。
- [ ] **P-TODO2**: broker が新セッション間で生存し再利用されるか確認する（F2 では `handleSessionEnd` で teardown されるため揮発と読めるが、SessionEnd hook が毎回確実に発火するかは未観測。生存するなら「project で 1 回 review/task すれば以降のセッションも broker 再利用で協調」が成立しうる）。
- [ ] **P-TODO3**: rescue subagent 内部の foreground 実行が 10 分制約（P4）に実際に当たる規模の閾値を確認する。

## 関連

- ルール `for-me/rules/plan-review-with-codex.md` の根拠（F6 を反映した文言ガードを追加済み）。
- ルール `for-me/rules/codex-plugin-install.md` の「毎セッション setup」記述は F1 で否定済み（補足済み）。
