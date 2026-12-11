# 検証の決まり・補助策 (S1〜S4)・未調査の経路

[build-and-signing](build-and-signing.md) (M1〜M3) と [secrets-and-boundaries](secrets-and-boundaries.md) (M4〜M8) の守りを実機で検証する際の必須規約、MUST の前提が崩れた時の被害軽減策 (SHOULD S1〜S4)、やっても守りに数えない対策、および未調査・未観測の経路をまとめる。脅威モデル・観測環境 (特記がなければ macOS 26.5.2 (25F84)・SIP 有効・開発者モード無効、観測基準日 2026-11-15)・一次資料 URL 一覧は [overview](overview.md) を参照。

## 検証の決まり (MUST)

守りが効いていることを実機で確かめる時は、次のすべてを守る。1 つでも欠けた検証結果は守りの根拠にしない。

- **Apple の診断ツールの結果を証拠にしない**。`vmmap`、`heap`、`stringdups` 等は Apple 専用の entitlement (`com.apple.system-task-ports.read.safe`) を持ち、満たすべき形の対象でもカーネルから read port を受け取って書き込み可能なメモリを読んでいる。中身を出さないのはツール側の判断であり、カーネルが拒否した結果ではない。「ツールで読めなかった」は守りの証拠にならず、「ツールで読めた」は普通のプロセスが読める証拠にならない。ツールの entitlement は `codesign -d --entitlements - /usr/bin/heap` で確認できる
- **陽性対照を置く**。同じ検査手段が、守りのない対象 (hardened runtime なし、`get-task-allow` あり) で成功することを同じ回に確認する。拒否された結果だけでは、守りが効いたのか検査が壊れているのかを区別できない
- **拒否理由をカーネルログで確かめる**。戻り値だけでは、拒否したのがカーネルか利用者の認可不足かを区別できない (`lldb` は `Not allowed to attach to process` で断られることも認可待ちで止まることもあり、表示だけでは理由が分からない)
  - task port と ptrace: `/usr/bin/log show --last 5m --style compact --predicate 'eventMessage CONTAINS "macOSTaskPolicy"'`
  - 差し込みとコアダンプ: `/usr/bin/log show --last 5m --style compact --predicate 'sender == "AppleMobileFileIntegrity" OR process == "amfid"'` (`Library Validation failed`、`Denying core dump`)
  - 認可の段に進んだか、認可が下りたか: `/usr/bin/log show --last 5m --style compact --predicate 'process == "taskgated" OR process == "authd"'`
  - `log` は zsh の組み込みコマンドと名前が衝突するため絶対パスで呼ぶ
- **呼び出し側を 2 種類にする**。entitlement を持たない検査プログラムと、`com.apple.security.cs.debugger` を自分で付けた ad-hoc 署名の検査プログラム (加えて `lldb -p <pid>`)。片方だけでは hardened runtime の寄与が見えない
- **対象は自作の試験プログラムと自分のバイナリだけにする**。他のプロセスには当てない。root は使わない
- **署名の組み合わせで寄与を切り分ける**。試験プログラムを hardened runtime の有無と `get-task-allow` の有無の 4 通りに署名し、実物のバイナリを加える。plist は該当 key (`com.apple.security.get-task-allow`、`com.apple.security.cs.debugger`) を true にした dict だけのものを使う

  ```bash
  codesign -s - --force <対象>                                                         # hardened runtime なし
  codesign -s - --force --options runtime <対象>                                       # 満たすべき形
  codesign -s - --force --options runtime --entitlements get-task-allow.plist <対象>
  codesign -s - --force --entitlements get-task-allow.plist <対象>                     # 陽性対照
  codesign -s - --force --entitlements debugger.plist <検査プログラム>                 # 宣言済みのデバッガ
  ```

- **当てる手段**: `task_for_pid` / `task_read_for_pid` / `task_inspect_for_pid` / `task_name_for_pid`、取得できた port での `mach_vm_read_overwrite` と `mach_vm_write`、`ptrace(PT_ATTACHEXC)`、`DYLD_INSERT_LIBRARIES` (constructor が印を出すだけのライブラリ)、コアダンプ (`ulimit -c unlimited` で起動して `kill -QUIT`、`/cores` を確認)
- **認可ダイアログに備える**。宣言済みのデバッガを満たすべき形でない対象 (hardened runtime なし、または `get-task-allow` あり) に当てると、利用者の画面に認可ダイアログが出る
  - ダイアログが出うる試行の前に、Mac の前にいる利用者へ「このダイアログには応じない」と伝える。出たらキャンセルしてもらう。ダイアログは要求元も対象も示さないため、伝えていないと利用者は別の操作の確認だと思って応じてしまう
  - 検査には打ち切り (`timeout`) を付け、カーネルが拒否する見込みの組 (満たすべき形の対象) から先に試す。打ち切った後もダイアログは画面に残る
  - 応じてしまうと認可は共有されて 10 時間続き、その間は宣言済みのデバッガを名乗る任意のプロセスが満たすべき形でない対象をダイアログなしで読み書きできる。`security authorize -d` では取り消せなかったためログアウトする
  - 認可がある状態とない状態を分けて記録する (結果が変わる)
- **記録に環境を書く**。macOS のバージョン、SIP の状態、開発者モードの状態、認可の有無、日付。試していない組は「未観測」と書き、観測した組からの推論と区別する

## SHOULD (補助策 S1〜S4)

いずれも単独では境界にならない。MUST の前提が崩れた時の被害を減らすか守りを重ねるものであり、SHOULD を満たしても MUST の欠落は埋まらない。

### S1: コアダンプの上限を 0 にする

- 条件: 起動直後、秘密を読む前に `setrlimit(RLIMIT_CORE)` で soft と hard を 0 にし、設定できなければ何も読まずに終了する。別の権限から起動する側は exec 前の子プロセスで設定する
- 守るもの: コアダンプファイルに写るメモリ。[M2](build-and-signing.md) の観測 (カーネルが拒否する) が当てはまらない場合に備える 2 つ目の守り
- 守らないもの
  - 動作中のメモリの読み書き、差し込み → [M1・M2](build-and-signing.md)
  - コアダンプ以外のメモリの写しが残る場所 (スワップ等) → 後述「未調査・未観測の経路」
- なぜ守られるか: カーネルはコアダンプを書く時にそのプロセスの上限を見る。hard を 0 にすると特権のないプロセスは上げ直せない
- 境界にならない理由: `get-task-allow` のないプロセスのコアダンプは上限によらずカーネルが拒否する (試験プログラムでの観測)。M2 を満たしていればこの経路はすでに閉じている
- 根拠: 観測 (試験プログラム。実バイナリのコアダンプは未観測)、一次資料 (`setrlimit(2)`)

### S2: 秘密を、使い終わったら消える型で包む

- 条件: 秘密を素の文字列やバイト列で持たず、drop 時に 0 で上書きする型 (Rust なら `secrecy`、`zeroize`) で包む。ログやデバッグ出力に中身が出ない型を選ぶ
- 守るもの: 使い終わった後にメモリに残る写し。MUST の前提が崩れた時や Apple の診断ツールの仕様が変わって中身が出るようになった時に、読まれる秘密と時間を減らす
- 守らないもの
  - 使っている間の値。動作中のメモリを読める相手には読まれる → [M1・M2](build-and-signing.md)
  - 包んでも消せない写し (Keychain API の内部、JSON パーサの作業用バッファ、ライブラリが導出した鍵、再確保で解放された領域) → 担当項目なし
- なぜ守られるか: OS の仕組みではなく、型が drop 時に上書きする。読む経路を塞ぐものではない
- 根拠: 推定 (依存ライブラリのソースを読んだ範囲。メモリを読んで確かめてはいない)

### S3: メモリに持つ秘密を、読まれても致命的にならないものに絞る

- 条件
  - 読まれると承認の偽造や権限昇格に直結する鍵 (署名鍵、全権の token) を常駐プロセスに持たせない。使う操作の間だけ読む短命のプロセスに分ける
  - 常駐プロセスが持つのは、漏れても損失が狭い秘密 (権限を絞った token、要求ごとの使い捨て鍵) にする (reference の `keychain-secrets`)
  - 取り出せない鍵 (Keychain の非抽出鍵、Secure Enclave) は、前提が崩れた時に鍵の値の持ち出しを防ぐ選択肢
- 守るもの: MUST の前提が崩れた時と、Apple の診断ツールの仕様が変わった時の被害の上限
- 守らないもの
  - 読まれること自体 → [M1〜M3](build-and-signing.md)、[M4〜M6](secrets-and-boundaries.md)
  - 取り出せない鍵でも、プロセスの制御を奪われた時に勝手に使われること。使うたびに生体認証を求める鍵でなければ防げない (推定)
- なぜ守られるか: 守る仕組みではなく、漏れるものを減らす設計
- 根拠: 推定 (取り出せない鍵と Secure Enclave のこの点は確かめていない)

### S4: 別の権限から起動する側は、呼び出し元の状態を子に持ち込まない

- 条件: 実行ファイルは絶対パスで指定し、環境変数は空にしてから必要なものだけを渡し、標準入出力以外の fd を閉じる
- 守るもの: 呼び出し元の環境変数や fd が子の入口 ([M5](secrets-and-boundaries.md)) になること
- 守らないもの
  - 差し込み。止めているのは [M1・M2](build-and-signing.md) であり環境を空にすることではない (相手は自分で環境変数を付けて起動できる) → M1・M2
  - 子が自分で開く入口 → [M5](secrets-and-boundaries.md)
- なぜ守られるか: 守る仕組みではなく、起動する側が渡すものを減らす設計
- 根拠: 推定

## やっても守りに数えないもの

- **プロセス内の自己検査** (起動時に自分の署名やフラグを確かめてから秘密を読む)。守りたい場面は hardened runtime でないビルドにライブラリを差し込まれた時だが、差し込まれた constructor は `main` より前に動き、検査を経ずに秘密を読む (観測)。この経路を受け持つのは [M3](build-and-signing.md)
- **対象側での接続・読み取りの検出** (検出したら終了する)。task port での読み取りは対象側からは何も見えない。見える副作用 (書き込み、停止の飛び、`CS_DEBUGGED`) はいずれも読まれた後にしか分からない。制御を取れる相手は検出スレッドを止めてから読み書きできた (観測)。満たすべき形の対象では接続自体をカーネルが拒否するため、検出が防ぐものはない
- **`ptrace(PT_DENY_ATTACH)`**。ptrace 接続と `lldb` は止めるが、task port での読み取りは止めない (観測。保護のない対象で呼んだ後も読めた)
- **利用者の認可ダイアログ**。満たすべき形でない対象の守りとしては数えない ([overview](overview.md) の「利用者の認可は強い境界ではない」)
- **Apple の診断ツールで中身が出ないことの確認** (上の「検証の決まり」)

## 未調査・未観測の経路

MUST をすべて満たしていても、次は確かめていない。

- Apple の診断ツールで中身を取り出す経路のうち試していないもの
  - `--help` に載らないオプションや、`DYLD_` 以外の環境変数でツールの出力制限を外せるか
  - 将来のバージョンのツールの挙動 (中身が出ないことはツールの実装に依存する)
  - Instruments と `xctrace` (Allocations 等)
  - root が必要なツール (`tailspin`、`spindump`、`trace`、`ktrace`、`fs_usage`、`powermetrics`、`dtrace`)
  - ツールが書く一時ファイルや、ツールが使う XPC サービス経由で中身が出るか
  - ツールが出す「確保済みブロックを指す値の場所」から秘密が漏れうるか (秘密の値がブロックのアドレスと一致する時だけ出る形なので乱数鍵ではまず起きないと見るが、推定)
- 認可がある状態で、root プロセスが降格して起動した対象への宣言済みのデバッガ (利用者が起動した対象では認可があっても拒否された)
- 認可がログアウトで消えるか
- 開発者モードを有効にした Mac (`DevToolsSecurity -enable`)。変わるのは利用者の認可の段であり、満たすべき形の対象への要求は認可より前にカーネルが拒否するため影響しない見込み (推定)。満たすべき形でない対象はダイアログなしで読まれうる (推定)
- カーネルログに出る `declared read-only debugger` に当たる entitlement とそれで何ができるか。候補は `gcore` が持つ `com.apple.security.cs.debugger.read.root` で、ad-hoc 署名で自分に付けても起動は止められなかった (観測、2026-11-27)。付けたプロセスから他プロセスの read port を求めた時の結果は未観測
- 認可設定にある `system.privilege.taskport.safe` (`class: allow`、つまりダイアログなしで許可。2026-11-27 に `security authorizationdb read` で取得した値)。どの要求がこの right を使い、満たすべき形でない対象の read port がダイアログなしで渡るか
- Developer ID 署名した実バイナリのコアダンプ (観測は試験プログラムのみ)。`get-task-allow` のある対象で `ulimit -c` が 0 の時
- Developer ID の designated requirement の ACL 項目を、同じ identifier と Team ID で hardened runtime なしに署名したビルドに差し込んだライブラリから読めるか ([M3](build-and-signing.md) の推定部分)。System Keychain 項目での同じ観測
- data protection keychain の access group ([M4 の (a)](secrets-and-boundaries.md)) のうち pam-passkey と cache-warden-dev の観測に入っていないもの
  - 画面ロック中の操作のうち、ロック中に始めた 1 回の計測 (同じ GUI セッションの LaunchAgent と直接の実行) に入っていないもの
    - 解錠中の対照
    - `WhenUnlocked` の項目と Secure Enclave の鍵を解錠中に作ってからロック中に読む・使う場合
    - ssh からの操作
    - 再起動の後で一度も解錠していない状態 (`AfterFirstUnlock` の意味から使えない見込みだが推定)
    - ロックして数分経った後
  - データベースファイル (`keychain-2.db`) を古いコピーに戻す差し戻しで、消した項目や古い値が戻るか (cache-warden の設計が当てにしている。未観測)
  - 本人確認を必須にした Secure Enclave 鍵を差し込まれたコードが使おうとした時 (ダイアログが出るか)
  - sudo の PAM から降格して exec したプロセス、ssh セッション、GUI セッションのないユーザから使えるか
  - root 所有の置き場に置いた bundle からの起動
  - bundle 外の hard link からの起動が通る理由 (同じ inode の署名検証結果が使い回されるのか、bundle を辿れているのか)
  - Developer ID 署名で hardened runtime のないビルドへの差し込み ([M3](build-and-signing.md) の推定部分。作らない)
  - Developer ID 署名で別 group を名乗る相手
- SIP を無効にした Mac での表の各手段の結果
- hardened runtime の他の例外 entitlement (`allow-jit`、`allow-unsigned-executable-memory`) が同じ uid からの経路を開くか
- 起動後に読み込むライブラリの差し替えのうち procline の lean4 の観測に入っていないもの
  - 同じ Team ID で署名した別のライブラリ (古いバージョンなど) への差し替え ([M1](build-and-signing.md) の守らないもの)
  - 公証済みアプリと、実在アプリが `dlopen` するプラグイン
  - `@rpath` や `DYLD_FALLBACK_LIBRARY_PATH` のように探索先を持つ読み込み
- 入力をコードとして実行する口のうち Electron の `ELECTRON_RUN_AS_NODE` 以外のもの ([M5](secrets-and-boundaries.md))
  - `NODE_OPTIONS` と Node の inspect 引数 (fuse で有効なアプリがある)
  - asar の完全性検査が無効なアプリで、bundle 内の resource を書き換えて起動すること
  - Electron 以外の外からコードを受ける起動方法 (Java の `JAVA_TOOL_OPTIONS`、Python の `PYTHONPATH` を読む署名済みアプリ等)
  - その口から渡したコードがそのアプリの身元で Keychain 項目 (ACL、access group) を読めるか (推定では読める)
- hard link とパスのうち procline の lean4 の観測に入っていないもの
  - hard link で置いた別のプログラムが元のパス名で起動された時の `proc_pidpath` の値
  - hard link を張れない別 volume にある実行ファイル
  - hard link 経由で起動した access group を名乗る bundle が、利用者の resource を読みながら項目を読めるか
- 置き場の書き込み権限のうち procline の lean4 の観測に入っていないもの
  - ACL の継承 (`file_inherit`、`directory_inherit`) で受けた場所
  - 17 件目以降のグループで書ける場所が、実際の Mac に実行ファイルを含む形で存在するか
- socket、XPC、Mach service で要求を受けるプロセスが相手のコードの身元を検査する方法の抜け道のうち、[M5](secrets-and-boundaries.md) の条件に挙げたもの (入力をコードとして実行する口、起動場所に依る入力、パス) 以外のもの
- スワップ、メモリ圧縮、休止イメージに写った秘密
- 画面やキー入力を介する経路 (Accessibility、Apple Events、画面読み取り)
- macOS の他のバージョン
