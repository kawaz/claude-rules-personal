# macOS のプロセス保護: 概要・脅威モデル・観測の要点

macOS で秘密 (鍵、token、認証可否などの判定結果) をメモリに持つプロセス (常駐 daemon、agent、CLI) が、同じ uid で動く他のコードに秘密を読まれない・書き換えられない・乗っ取られないための最低限の条件の一覧。設計とレビューで 1 項目ずつ照合する。対象は macOS のみで、Linux は扱わない。

カーネルが拒否するのは、Apple 専用の entitlement を持たないプロセスからの読み書きまで。Apple の診断ツールは対象のメモリを読めるが、その中身が相手に渡らないことはツール側の実装に依存する (後述「Apple の診断ツール」)。

## このリストの読み方

- **満たせば安全というリストではなく、最低限満たすべきリスト**。MUST の項目 ([build-and-signing](build-and-signing.md) の M1〜M3、[secrets-and-boundaries](secrets-and-boundaries.md) の M4〜M8) は必要条件で、1 つでも欠けると他を全部満たしていても守りにならない (守りの強さは一番低い穴で決まる)
- **意味を理解せずに項目を満たしても守りにならない**。どの項目にも守る経路と守らない経路がある。各項目の「守らないもの」を読み、自分の設計で開いたままの経路を確かめる
- リストにない経路が存在しないとは言っていない。確認していない経路は [verification-and-hardening](verification-and-hardening.md) の「未調査・未観測の経路」に置いている
- MUST は、欠けた時に同じ uid のプロセスが秘密を読む・書く・プロセスを乗っ取る経路が開くことを、観測か一次資料で確認したもの。SHOULD ([verification-and-hardening](verification-and-hardening.md) の S1〜S4) は前提が崩れた時の被害を減らすか守りを重ねるもので、単独では境界にならない
- 根拠は項目ごとに 3 種類で書き分ける
  - **一次資料**: Apple の公式ドキュメント、man、SDK のヘッダ
  - **観測**: 実機で確認したもの
  - **推定**: 観測や資料からの推論で、実機確認していないもの
- 観測は特記がなければ macOS 26.5.2 (25F84)、SIP 有効、開発者モード無効 (`DevToolsSecurity -status`) の Mac での結果。**プロセスの守りの観測基準日: 2026-11-15** (再観測したら、この日付・OS バージョン・各項目の根拠も同時に更新する)。項目内に別の日付を書いた観測も、その日に同じバージョン・同じ設定の Mac で実施したもの。OS のバージョンが変われば結果は変わりうる
- data protection keychain と access group の観測 (以下「pam-passkey の観測」) は、`kawaz/pam-passkey` の `docs/findings/2026-11-15-data-protection-keychain-stage1.md` (試験プログラムは同リポの `poc/dpk`) による。2026-11-15、macOS 26.5.2 (25F84)、SIP 有効、Apple silicon、利用者 (uid 501) の GUI セッション内の端末から sudo なしで実施。全試行を通じてダイアログは 1 度も出なかった
- 次の 4 件の観測 (以下「procline の lean4 の観測」) は、`kawaz/procline` の lean4 作業の `docs/findings/` による (main 未合流、2026-11-27 時点)。いずれも 2026-11-25、macOS 26.5.2、arm64 の Mac で、利用者 (uid 501、admin) の権限で実施した (ビルド番号 25F84 はライブラリ差し替え・Electron・hard link の 3 件に記載、admin であることは書き込み権限の件に記載)。hard link と書き込み権限の 2 件は root 所有ファイルを置く箇所のみ sudo を使用。SIP と開発者モードの状態は findings に記載がない
  - `2026-11-25-late-dlopen-library-replacement.md`: 起動後に `dlopen` するライブラリファイルの差し替え (M1、M2、M3)
  - `2026-11-25-electron-run-as-node-satisfies-strong-binary.md`: Electron の `ELECTRON_RUN_AS_NODE` で署名済みアプリに任意の JavaScript を実行させる (M4、M5、M7)
  - `2026-11-25-pidpath-follows-hard-link-names.md`: hard link 経由の起動と `proc_pidpath` が返すパス (M4、M5、M7)
  - `2026-11-25-path-meta-misses-acl-and-extra-groups.md`: ACL と資格情報に入らないグループで書き込める場所 (M7)

## 想定する相手

- 同じ uid で動く非 root プロセス。任意のコードを実行でき、自分のバイナリを ad-hoc 署名できる
- ad-hoc 署名のバイナリは `com.apple.security.cs.debugger` を自分に付けて起動でき、カーネルはこれを「宣言済みのデバッガ」として扱う。`lldb` (Apple の `debugserver`) も宣言済みのデバッガに当たる (観測)
- ad-hoc 署名のバイナリは Apple 専用の entitlement を自分に付けられない。`com.apple.system-task-ports.read` と `com.apple.system-task-ports.read.safe` はどちらも起動時に kill された (観測。`.read.safe` は 2026-11-27。終了コード 137、amfid ログ: `The file is adhoc signed but contains restricted entitlements`)
- `gcore` が持つ `com.apple.security.cs.debugger.read.root` は、ad-hoc 署名で自分に付けても起動を止められなかった (観測、2026-11-27)。この entitlement で何ができるかは未観測 ([verification-and-hardening](verification-and-hardening.md) の「未調査・未観測の経路」)
- Apple の診断ツールを実行でき、ツールの出力を取得できる
- 宣言済みのデバッガを使って、hardened runtime がない対象や `get-task-allow` のある対象の task port を要求し、利用者の画面に認可ダイアログを出させられる
- 扱わない相手: root、カーネル、SIP を無効化できる者、Mac に物理的に触れられる者。プロセス自身の不具合 (入力解釈の誤りによる乗っ取り) も扱わない

## 観測の要点

### 署名の組み合わせと 4 つの手段

署名だけを変えた同じ試験プログラム (ヒープとスタックに目印を置いて待機) に対し、同じ uid から 4 つの手段を試した結果。[build-and-signing](build-and-signing.md) の M1 と M2 はこの表に基づいている。

| 対象の署名 | entitlement を持たないプロセスからの task port と ptrace | 宣言済みのデバッガからの task port | 起動時の `DYLD_INSERT_LIBRARIES` | コアダンプ (`ulimit -c unlimited`) |
|---|---|---|---|---|
| hardened runtime なし、`get-task-allow` なし | カーネルが拒否 | カーネルを通り、利用者の認可の段に進む。認可があれば取得でき、読み書き可能 | 読み込まれる | カーネルが拒否 |
| hardened runtime あり、`get-task-allow` なし (満たすべき形) | カーネルが拒否 | カーネルが拒否 (認可があっても拒否) | 読み込まれない | カーネルが拒否 |
| hardened runtime あり、`get-task-allow` あり | カーネルが拒否 | カーネルが拒否しない。認可があれば取得でき、読み書き可能 (認可がない時は止まる) | dyld が変数を読み、library validation が Team ID の不一致で拒否 | 書かれる (ヒープの目印を含む) |
| hardened runtime なし、`get-task-allow` あり | 取得可能。メモリを読み書きでき、ptrace も接続可能 | 同上 | 読み込まれる | 書かれる (ヒープの目印を含む) |

- 拒否するのはカーネル (AMFI) で、理由が unified log に出る。満たすべき形の対象では、呼び出し側が宣言済みのデバッガであることを認めた上で拒否する: `macOSTaskPolicy: (<呼び出し側>) may not get the task control port of (<対象>) (pid: <pid>): (<対象>) is hardened, (<対象>) doesn't have get-task-allow, (<呼び出し側>) is a declared debugger…`。この拒否は taskgated と利用者の認可 (`system.privilege.taskport`) より前に起きるためダイアログは出ない。認可がある状態でも拒否された
- 拒否される時は task port の control / read / inspect のいずれも拒否される。name port だけは取れるが、name port ではメモリの読み書きも領域一覧の取得もできない
- 満たすべき形の結果は、Developer ID で署名した実バイナリでも同じだった。認可がない時の task port・ptrace・`lldb` は、利用者が起動したものと、root プロセスがユーザ権限に永久降格してから exec したものの両方で確認した。認可がある時と起動時の差し込みは利用者起動のもののみ、コアダンプは試験プログラムのみで観測した
- コアダンプは `get-task-allow` の有無で決まり、hardened runtime の有無は関係しない。`get-task-allow` のない対象は `ulimit -c` が 0 でも unlimited でもカーネルが拒否する (`AMFI: Denying core dump for pid <pid>`)

表の task port の 2 列を、要求する側と対象の署名で辿ると次の流れになる。カーネル (AMFI) の判定が先にあり、利用者の認可はその後ろにしかない。

![要求する側と対象の署名で、task port の要求をカーネルが断るか、利用者の認可の段に進むか](assets/task-port-decision.svg)

### 利用者の認可は強い境界ではない

宣言済みのデバッガの要求がカーネルを通った先にあるのは、利用者の認可 (`system.privilege.taskport`) だけ。この認可には次の性質がある (観測)。

- ダイアログの文言は「Developer Tools Access はデバッグを続行するために別のプロセスを制御する必要があります」で、要求元のプログラムも対象プロセスも表示されない。Touch ID で応じられる
- 別の確認操作の最中にこのダイアログが出ると、利用者はその一部だと思って応じてしまう。同じ日に 2 回起きた (応じた本人の申告)
- 1 つの要求に認可が下りると、その後は別のプロセスもダイアログなしで同じ認可を使えた。設定は共有 (`shared`) で 10 時間 (`timeout: 36000`)、応じるには `_developer` グループの利用者としての認証が必要 (`authenticate-user`、`group: _developer`)。設定は `security authorizationdb read system.privilege.taskport` で確認した (2026-11-27 の値)。要求した検査プログラムを止めた後も、ダイアログは画面に残る
- `security authorize -d system.privilege.taskport` では取り消せなかった。ログアウトで消える見込み (推定)
- `lldb` (`debugserver`) は別の right (`system.privilege.taskport.debug`) を要求し、改めてダイアログが出た

したがって、認可の段まで進む対象 (上の表の 1 行目・3 行目・4 行目) の守りは、「利用者がダイアログを断ること」ですらなく、「利用者がその瞬間に何のダイアログかを見分けること」に依存する。

### Apple の診断ツール

- `com.apple.system-task-ports.read.safe` を持つ Apple の診断ツール (`vmmap`、`heap`、`leaks`、`stringdups`、`malloc_history`、`sample`、`atos`、`footprint`) は、満たすべき形の対象でもカーネルに拒否されず、書き込み可能なメモリを実際に読む。`leaks --debug=contents` はヒープブロックを指す値を対象の `__bss` とスタックから見つけ、その場所を出力した
- ツール側は `get-task-allow` のない対象のメモリの中身を出力にもファイルにも出さない (`Process <pid> is not debuggable. Due to security restrictions, ... can only show contents of readonly memory of restricted processes.`)。これはツール側の判断であり、カーネルによる強制ではない
- 中身が出うる使い方 (中身の説明、memory graph の保存と再読み込み、corpse、`leaks --debug` の各モード) をすべて試しても、満たすべき形の対象では目印は 1 つも出なかった。`get-task-allow` のある対象では同じ使い方で出力された
- ツールが出力するもの: 領域の一覧、malloc のノード数と型の集計、確保済みブロックを指す値がある場所
- `com.apple.system-task-ports.read` だけを持つツール (`lsmp`、`symbols`) と `gcore` は、満たすべき形の対象の read port をカーネルに拒否された
- ツールへのライブラリ差し込み (`DYLD_INSERT_LIBRARIES`) は効かず、対象の port を保持している最中のツールへの task port 要求もカーネルが拒否した

この守りは 2 点に依存する。相手がその entitlement を自分のバイナリに付けられないこと (OS の強制) と、Apple の診断ツールが中身を出力しないこと (ツール側の実装であり、境界ではない)。

## 経路と担当項目 (M1〜M8)

相手が使える経路ごとに、どの必須項目が塞ぐかの全体像と対応表。項目を 1 つ外した時にどの経路が開くかは、下の表の「担当項目」から辿る。

```mermaid
flowchart LR
  subgraph build["ビルド・署名 (build-and-signing)"]
    M1["M1: hardened runtime"]
    M2["M2: 禁止 entitlement 4 種"]
    M3["M3: 保護のない署名済みビルドを残さない"]
  end
  subgraph boundary["置き場・入口・境界 (secrets-and-boundaries)"]
    M4["M4: Keychain 置き場 (access group / ACL)"]
    M5["M5: 公開入口・実行口・hard link・audit token"]
    M6["M6: argv・環境変数・ログ・ファイル"]
    M7["M7: 起動後 pid 署名検証・配置権限"]
    M8["M8: SIP 有効"]
  end
  A1["task port / ptrace / DYLD 差し込み / 起動後 dlopen 差し替え"] --> M1
  A1 --> M2
  A2["コアダンプ"] --> M2
  A3["保護のない別ビルドへの差し込み"] --> M3
  A4["保存先の直接読み取り"] --> M4
  A5["公開入口 / RunAsNode / hard link / proc_pidpath 偽装"] --> M5
  A5 --> M7
  A6["argv / 環境変数 / ログ / ファイル"] --> M6
  A7["信頼側への結論の偽造"] --> M7
  M8 -. "カーネル判定の前提" .-> M1
  M8 -. "カーネル判定の前提" .-> M2
```

| 経路 | 担当項目 | 根拠 |
|---|---|---|
| entitlement を持たないプロセスが task port か ptrace でメモリを読む・書く | [M1](build-and-signing.md) か、[M2](build-and-signing.md) のうち `get-task-allow` を付けないことのどちらか一方があれば拒否される。両方を外すと開く | 観測 |
| 宣言済みのデバッガが task port を取る | [M1](build-and-signing.md) と [M2](build-and-signing.md) の両方。片方でも欠けるとカーネルが拒否しなくなり、残るのは利用者の認可だけ (強い境界ではない) | 観測 |
| 起動時にライブラリを差し込む | [M1](build-and-signing.md) と [M2](build-and-signing.md) の両方。M1 だけだと (`get-task-allow` があると) library validation だけが残る | 観測 |
| 起動後に `dlopen` するライブラリファイルを別署名のものに差し替える | [M1](build-and-signing.md) と、[M2](build-and-signing.md) のうち `disable-library-validation` を付けないことの両方。同じ Team ID で署名した別ライブラリへの差し替えは未観測 | 観測 (procline の lean4 の観測) |
| 保護のない同じ身元の別ビルド (access group では同じ group を名乗れる別ビルド) を持ち込み、ライブラリを差し込んでコードの身元で渡される秘密を読む | [M3](build-and-signing.md) | 観測、一次資料、推定 |
| 署名済みバイナリが持つ「入力をコードとして実行する口」(インタプリタ起動、Electron の `RunAsNode`、プラグイン) からその署名の身元で自分のコードを動かす | [M5](secrets-and-boundaries.md)。M1〜M3 を満たし、M4 の ACL や access group、M7 の検査を通るバイナリでも開く | 観測 (procline の lean4 の観測) |
| 自分の bundle から hard link で正規バイナリを起動し、起動場所から読む入力 (bundle の resource) を自分のものにすり替える | [M5](secrets-and-boundaries.md) | 観測 (procline の lean4 の観測) |
| 身元をパス (`proc_pidpath`、実行ファイルの所有者と書き込み権限) で判定する側をすり抜ける | [M5](secrets-and-boundaries.md)、[M7](secrets-and-boundaries.md) (身元は署名で判定する。置き場の書き込み権限は ACL とグループまで含めて確認する) | 観測 (procline の lean4 の観測) |
| コアダンプに写ったメモリを読む | [M2](build-and-signing.md) (`get-task-allow` を付けない)。[S1](verification-and-hardening.md) が守りを重ねる | 観測 (試験プログラム) |
| 保存してある秘密を置き場から読む | [M4](secrets-and-boundaries.md) | 観測 (data protection keychain は pam-passkey の観測) |
| 入口から秘密を出させる・使わせる | [M5](secrets-and-boundaries.md) | 観測とそこからの帰結 |
| argv、環境変数、ログ、ファイルから読む | [M6](secrets-and-boundaries.md) | 観測 |
| 保護のないビルドや別コードの結論を信頼する側に受け取らせる | [M7](secrets-and-boundaries.md) | 観測、推定 |
| SIP を無効にした Mac で上の手段を使う | [M8](secrets-and-boundaries.md) | 一次資料 |

どの項目も受け持たない経路 (すべて満たしていても開いたまま):

| 経路 | 状態 | 根拠 |
|---|---|---|
| Apple の診断ツールが対象の書き込み可能なメモリを読む | カーネルは拒否しない。相手に渡るのはツールの出力 (領域一覧、型の集計、ブロックを指す値の場所) で、中身は出ない。中身が出ないことはツールの実装に依存する。[S2・S3](verification-and-hardening.md) が崩れた時の被害を減らす | 観測 |
| 利用者に認可ダイアログで応じさせる | M1 と M2 を満たした対象には届かない。満たさない対象では利用者が見分けることに依存する | 観測 |
| ファイル型 Keychain のダイアログで利用者に「常に許可」を押させる | 利用者の操作に依存する。data protection keychain ([M4 の (a)](secrets-and-boundaries.md)) では group 外の相手が試してもダイアログは出ず、そのまま拒否された (pam-passkey の観測) | 観測 |
| プロセスにシグナルを送って止める・殺す | 同じ uid のプロセスは送れる。可用性は守れない。結論の偽造にならないようにする点だけ [M7](secrets-and-boundaries.md) が受け持つ | 一次資料 (POSIX `kill()`) |
| ファイル型 Keychain の項目を消す・同名で作り直す | ACL 外の相手にもできる。data protection keychain ([M4 の (a)](secrets-and-boundaries.md)) では group 外の相手は持ち主の group の項目を消せず、更新できず、同名で書けなかった (pam-passkey の観測) | 観測 |
| [未調査・未観測の経路](verification-and-hardening.md) に挙げたもの | 確認していない | — |

## 一次資料の所在

本トピックの各ファイルが名前で指す一次資料の所在は以下の通り。

- Hardened Runtime: https://developer.apple.com/documentation/security/hardened-runtime
- Debugging tool entitlement (`com.apple.security.cs.debugger`): https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.cs.debugger
- Allow DYLD environment variables entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.cs.allow-dyld-environment-variables
- Disable Library Validation Entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.cs.disable-library-validation
- Disable Executable Memory Protection Entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.cs.disable-executable-page-protection
- Resolving common notarization issues (`get-task-allow` の節): https://developer.apple.com/documentation/security/resolving-common-notarization-issues
- Disabling and Enabling System Integrity Protection: https://developer.apple.com/documentation/security/disabling-and-enabling-system-integrity-protection
- Code Signing Requirement Language: https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/RequirementLang/RequirementLang.html
- TN3137 On Mac keychain APIs and implementations: https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains
- keychain access group と provisioning profile についての Apple DTS の回答: https://developer.apple.com/forums/thread/685723 、https://developer.apple.com/forums/thread/724013
- POSIX `kill()`: https://pubs.opengroup.org/onlinepubs/9799919799/functions/kill.html
- `taskgated(8)`、`DevToolsSecurity(8)`、`setrlimit(2)` は Mac の man
- SDK のヘッダ: `Security/CSCommon.h`、`Security/SecCode.h`、`Security/SecTrustedApplication.h`、`Security/SecAccess.h`、`sys/un.h`
