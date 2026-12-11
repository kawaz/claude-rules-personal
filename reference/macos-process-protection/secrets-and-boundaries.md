# 秘密の置き場・公開入口・信頼境界の必須条件 (M4〜M8)

ビルド・署名の条件 ([build-and-signing](build-and-signing.md) の M1〜M3) を満たしていても、保存先の Keychain、公開入口、argv や環境変数、結論を受け取る信頼境界、あるいは OS の SIP 前提が欠けると秘密は漏れる・偽造される。脅威モデル、観測環境 (特記がなければ macOS 26.5.2 (25F84)・SIP 有効・開発者モード無効、観測基準日 2026-11-15)、根拠の 3 区分、および一次資料 URL 一覧は [overview](overview.md) を参照。

## M4: 保存する秘密は、自分のコードの身元にだけ読ませる Keychain の項目に置く

置き場は 2 通りあり、プロセスが動く文脈で選ぶ。**Keychain の置き場 選定判断基準日: 2026-11-27** (選定を変えたらこの日付と根拠も同時に更新する)。

| 動く文脈 | 置き場 |
|---|---|
| 利用者のログインセッション (app、LaunchAgent) で動き、app 形式の bundle に provisioning profile を埋め込める | (a) data protection keychain と access group |
| launchd daemon (system の文脈)、root で動くもの (PAM モジュール等)、bundle にできない CLI | (b) ファイル型の Keychain の ACL |

data protection keychain はログインセッション内でしか使えず、launchd daemon はファイル型を使うしかない (一次資料: TN3137)。root で動く PAM モジュールが (a) を使えないことは TN3137 からの推定 (未観測)。ファイル型 Keychain の API (`SecTrustedApplicationCreateFromPath`、`SecAccessCreate`、`SecACLSetContents` を含む SecKeychain 系) は非推奨であり、Apple はファイル型を「on the road to deprecation」としている (一次資料: SDK ヘッダの `API_DEPRECATED("SecKeychain is deprecated", macos(10.x, 10.10))`、TN3137)。(a) を使えない文脈でのみ (b) を選ぶ。

読み手の身元を固定できない場合 (後述「(a) と (b) に共通」) も含めて、置き場の選び方を辿ると次の通り。

![読み手の身元を固定できるかと動く文脈で、(a) / (b) / 権限を絞った token を選ぶ流れ](assets/keychain-placement-decision.svg)

### (a) data protection keychain と access group

- 条件
  - app 形式の bundle (`Contents/MacOS/` と `Contents/embedded.provisionprofile`) にして Developer ID で署名する。provisioning profile が許す範囲で、自分だけが名乗る access group を `keychain-access-groups` (または `com.apple.application-identifier` の既定の group) として entitlement に入れる
  - 項目は SecItem API で `kSecUseDataProtectionKeychain` を true にし、その group (`kSecAttrAccessGroup`) を指定して作成・読み出しする
  - その group を名乗るビルドはすべて [M1〜M3](build-and-signing.md) の対象にする
- 守るもの: 保存してある秘密と Secure Enclave の鍵を、group を名乗らないコード (別のバイナリ、`security` コマンド、スクリプト、同じ Team で別 group を名乗る bundle) が読む・書く・更新する・消す・使うこと
  - 観測: 同じ uid の上記 3 通りの相手は、持ち主の group の項目を読めず、書けず、更新できず、消せず、Secure Enclave の鍵の参照も取れなかった。group を指定した操作はすべて `errSecMissingEntitlement` (-34018)、group を指定しない読み出しは `errSecItemNotFound` (-25300)、`security find-generic-password` は終了コード 44。試行後も持ち主の値と鍵は元のままで、ダイアログは出なかった (pam-passkey の観測。Developer ID 署名の持ち主と Apple Development 署名の持ち主の両方で同じ)
  - 観測: entitlement を名乗る実行ファイルを bundle の外にコピーしたものと、同じ entitlement と profile を ad-hoc 署名で名乗る bundle は起動時点で kill された (終了コード 137。amfid の `-420 The signature on the file is invalid` / `-427 Unable to retrieve certificate chain`。pam-passkey の観測)
- 守らないもの
  - group を名乗るプロセス内で動くコード。差し込まれたライブラリは本体と区別されない → [M1〜M3](build-and-signing.md)
  - 同じ Team ID で profile が同じ group を許す別アプリや開発用ビルド → [M3](build-and-signing.md)
  - group を名乗るバイナリを起動して入口から出させること → M5。bundle の外の symlink からも hard link (同じ inode) からも、空の環境と cwd `/` でも、起動すると項目を読めた (pam-passkey の観測。コピーは止められ hard link は通る理由は未観測)。どの形でも動くのは同じ署名済みコードなので「署名済みバイナリを誰でも起動できること」(M5) の範囲に収まる。ただし起動場所から読む入力は相手が選べる。利用者は自分の物でない root 所有の app の実行ファイルにも同じ volume の自分の bundle 内から hard link を張れ、そこから起動したプロセスは署名検査を本物と同じに通したまま利用者の bundle の resource を読んだ (procline の lean4 の観測、2026-11-25。Keychain 項目は読ませていない)。group を名乗るバイナリが bundle の resource や隣のファイルを読むなら、それも M5 の入口になる
  - メモリに読んだ後の秘密 → [M1・M2](build-and-signing.md)
- なぜ守られるか: Keychain が要求元プロセスの署名 entitlement から読める group を決める。entitlement は provisioning profile が許すものに限られ、他の開発者は同じ group を名乗れない (一次資料: TN3137、Apple DTS の回答 thread/685723)
- 確認方法: `codesign -d --entitlements - --xml <app>` に `keychain-access-groups` (または `com.apple.application-identifier`) があり、`<app>/Contents/embedded.provisionprofile` があること。unified log に `taskgated-helper` の `allowing entitlement(s) for <bundle id> due to provisioning profile` が出ること。group を名乗らないバイナリから同じ項目の読み出し・書き込み・更新・削除を試し、-34018 か -25300 で拒否されて持ち主の値が変わらないことを確認する
- 使えること: Developer ID Application 署名、`--options runtime`、Explicit の App ID の profile を持つ bundle で、group を名乗って generic password の追加・読み出し・更新・削除と、Secure Enclave の鍵 (`privateKeyUsage` のみ) の作成・署名・削除ができた。Apple Development 署名と wildcard の App ID の profile でも同じ。作成した項目の accessible は `WhenUnlockedThisDeviceOnly` だった (pam-passkey の観測)
- 画面のロックと再起動
  - 申告: 一度ログインした後は画面のロック中も読める。再起動やログアウトの後はログインするまで読めない (kawaz が複数プロダクトで繰り返し確認した結果、2026-12-04 申告。項目の accessible の種類は記録がない)
  - 観測: 項目の accessible が `AfterFirstUnlockThisDeviceOnly` なら、画面ロック中に読み出し・更新・追加・削除がすべて通った。`WhenUnlockedThisDeviceOnly` の項目はロック中の追加が `errSecInteractionNotAllowed` (-25308) で失敗した。同じ group の項目に入れた Secure Enclave の鍵の blob も、鍵の保護クラスと項目の accessible がともに `AfterFirstUnlockThisDeviceOnly` なら、ロック中に読み出し・復元・使用ができ、ロック中の鍵の作成も通った (`WhenUnlocked` の鍵の作成は -25308。鍵の種類ごとの結果は reference の `crypto-key-management-glossary/hardware-and-implementation` の Secure Enclave 節)。環境は MacBook Pro (M1 Max)、macOS 26.5.2、2026-12-11、Developer ID 署名・hardened runtime・Explicit の App ID の profile の bundle で、同じ GUI セッションの LaunchAgent と端末からの直接の実行の両方で同じ結果 (kawaz/cache-warden-dev の `docs/findings/2026-12-11-lockscreen-se-keychain-first-run.md`)
  - 設計への当てはめ: 利用者が離れている間 (画面ロック中) も読み書きする設計は、項目と Secure Enclave の鍵を `AfterFirstUnlockThisDeviceOnly` で作る。`WhenUnlocked` の項目と鍵を解錠中に作ってからロック中に読む・使えるかは未観測 (上の申告がこれに当たるかも記録がない)
  - 再起動の後で一度も解錠していない間は `AfterFirstUnlock` の項目と鍵も使えない見込みだが、未観測の推定。再起動後はログインまで止まる前提で作る
- 根拠: 観測 (pam-passkey の観測、cache-warden-dev の観測)、一次資料 (TN3137、Apple DTS の回答)

### (b) ファイル型の Keychain の ACL

- 条件
  - 項目は ACL の信頼アプリを自分のバイナリだけにして作る (`SecTrustedApplicationCreateFromPath` (自分の実行パス) → `SecAccessCreate` → 復号の ACL に `SecACLSetContents`)
  - バイナリは Developer ID で署名する。ad-hoc 署名では requirement が cdhash になり、ビルドのたびに ACL から外れる
  - 読み出しは非対話にする (ダイアログを出さない)。項目を同名で作り直されていると自分の読み出しでもダイアログになるため、利用者にこの種のダイアログを見せない
- 守るもの: 保存してある秘密を、ACL 外のコード (別のバイナリ、`security` コマンド、スクリプト) が読むこと
- 守らないもの
  - ACL を満たすプロセス内で動くコード。差し込まれたライブラリは本体の身元で読める → [M1〜M3](build-and-signing.md)
  - ACL を満たすバイナリを起動して入口から出させること → M5
  - 項目の削除と同名での作り直し。読んだ値が自分の書いた値であることは ACL では保証されない (必要なら値に署名を付ける) → 担当項目なし
  - ACL 外の相手が読もうとした時に出るパスワード付きダイアログで利用者が「常に許可」を押すこと (その相手が ACL に加わる) → 担当項目なし
  - メモリに読んだ後の秘密 → [M1・M2](build-and-signing.md)
- なぜ守られるか: 項目の復号を求められた時に Keychain が要求元プロセスのコード署名を ACL の requirement に照合する。満たさなければ、ダイアログを出すか (対話が許されている時) 失敗を返す
- 確認方法: 同じ作り方で試験用項目を作り、ACL 外のバイナリ (`security find-generic-password -s <service> -a <account> -w`) から読んで失敗するかダイアログになることを確認する。ダイアログでは「拒否」を押す
- 根拠: 観測 (2026-11-06 と 2026-11-15。Developer ID 署名バイナリの項目と ad-hoc 署名の試験用項目)
- バックアップと移行: macOS 26.4 以降、ファイル型 keychain のファイルは `/var/db/SystemKeys` にある protected entropy file を参照することがあり、その場合は keychain のパスワードとそのファイルの両方がないと開けない。keychain のファイルだけをコピーしたりバックアップから戻したりしても使えないことがある。`/var/db/SystemKeys` は root でも直接読めない (一次資料: TN3137 の "Backing up a file-based keychain"、2026-09-24 改訂)。置き場を (b) にする時は、別 Mac への移行やバックアップ復元でこの項目が使えるかを前提として確認する

### (a) と (b) に共通

- 欠けた時に起きること: `security` コマンドで作った項目や「全アプリ可」の ACL 項目は、同じ uid の任意のプロセスが確認なしで読める (観測)。モード 600 のファイルも同じ uid から読める。メモリを守っても置き場から読まれる
- 守らないもの: 読み手を絞れるのはコードの身元までで、その身元で動くコードが何を実行するかまでは絞れない。group を名乗るバイナリや ACL を満たすバイナリが「入力をコードとして実行する口」(インタプリタ起動、Electron の `RunAsNode`、プラグイン) を持てば、その口から渡したコードがその身元で項目を読める → M5。[M1〜M3](build-and-signing.md) を満たすだけでは足りない。公証済みで hardened runtime があり M2 の 4 つの entitlement もない Electron アプリが、同じ uid のプロセスから渡された JavaScript を自分の署名の身元で動かした (procline の lean4 の観測、2026-11-25。Keychain 項目は読ませていない。読める見込みは推定)
- 読み手の身元を固定できない場合 (スクリプト、`security` コマンドで読むツール) はこの条件を満たせない。権限を絞った token だけを置く (reference の `keychain-secrets`)

## M5: 誰でも使える入口から、秘密を出さない・勝手に使わせない

- 条件
  - 入口 (サブコマンド、引数、環境変数、標準入力、設定ファイル、socket や XPC で受ける要求) から秘密の値を出力しない
  - 入口から秘密の参照先 (どの項目を読むか、どこへ送るか) を切り替えさせない
  - 秘密を使う操作 (署名、復号、送信) を入口が代行するなら、OS が出す本人確認 (Touch ID 等) の後だけにするか、要求相手のコードの身元を検査する
  - 入力をコードとして実行する口を持たない。インタプリタとしての起動 (Electron の `RunAsNode` の fuse で開く `ELECTRON_RUN_AS_NODE`、`-e` でスクリプトを受ける起動)、プラグインやスクリプトの読み込み、環境変数や引数で読み込むコードを足す仕組みがこれに当たる。持てば、その口から渡したコードはこのバイナリの署名の身元で動き、[M1〜M3](build-and-signing.md) を満たしていても M4 の ACL・access group と M7 の検査を通る。この口の有無は署名の事実 (hardened runtime、entitlement) からは分からない
  - 起動場所に依る入力も入口に数える。作業ディレクトリ、`argv[0]`、実行ファイルの場所から相対的に探すファイル (app bundle の resource、隣のファイル) がこれに当たる。利用者は、同じ volume にある読めるファイルなら自分の物でない root 所有のものにも hard link を張って自分の bundle から起動できる。動くのは同じ署名のコードで署名検査も通るが、bundle の resource は利用者の物になる
  - 相手のコードの身元を検査する時、許す相手 (requirement に当たるバイナリ) にも「入力をコードとして実行する口」を持つものを入れない。そのバイナリの署名の身元は、同じ uid の誰のコードでも名乗れる
  - 相手の身元をパス (`proc_pidpath` のパス、実行ファイルの所有者と書き込み権限) で判定しない。`proc_pidpath` が返すのは exec した時のパスではなく実行ファイルの現在の名前の 1 つであり、利用者は hard link を張る・消すことでそれを変えられる (後述「欠けた時に起きること」)
  - 相手のコードの身元は pid ではなく audit token で引く。Unix socket なら `getsockopt` の `LOCAL_PEERTOKEN` で相手の audit token を取り、`SecCodeCopyGuestWithAttributes` に `kSecGuestAttributeAudit` で渡す (一次資料: SDK の `sys/un.h`、`Security/SecCode.h`)。pid は相手が終了して再利用されると別のプロセスを指す (観測: 利用者権限だけで fork を繰り返し、同じ数値の pid の再割り当てを 47.8 秒で起こせた。その後の `LOCAL_PEERPID` は同じ数値を返し、`LOCAL_PEERTOKEN` は無関係のそのプロセスの token を返したが、token の `pidversion` は元と異なった。`kawaz/procline` の `docs/findings/2026-11-15-socketpair-peer-after-fork-exec.md`、macOS 26.5.2)
  - `LOCAL_PEERPID` と `LOCAL_PEERTOKEN` が指すのは connect した時点のプロセスではなく、`getsockopt` を読んだ時点で相手側の端を最後に送受信に使ったプロセス。fd を fork や fd 渡しで引き継いだプロセスが送受信するとそちらに変わる。資格情報もその時点の値で、相手が setuid プログラムを exec すれば euid も変わる (同じ findings の観測)。したがって身元は判定に使う時点で token を読み直して確かめ、pid の数値だけを持ち回らない。token の `pidversion` を比べれば pid の再利用を見分けられる
- 守るもの: 相手がメモリも ACL も破らずに、正規の入口から秘密の値を得ること・秘密を使う操作をさせること
- 守らないもの
  - メモリと置き場への直接の経路 → [M1〜M3](build-and-signing.md)、M4
  - 本人確認を通した利用者自身の操作 (利用者が何の確認か見分けずに応じる) → 担当項目なし
  - 相手のコードの身元を検査する方法の抜け道のうち、上の条件 (入力をコードとして実行する口、起動場所に依る入力、パス) 以外のもの → 未調査 ([verification-and-hardening](verification-and-hardening.md) の「未調査・未観測の経路」)
- なぜ要るか: OS はこの経路を止めない。Keychain の ACL はコードの身元で判定し、誰が起動したかを問わない (観測)。署名済みバイナリは同じ uid の誰でも起動でき、開いている socket には同じ uid の誰でも接続できる。署名が保証するのはディスク上で封印されたコードであり、そのコードが実行時に受け取って実行するものや起動場所から読むものではない
- 欠けた時に起きること
  - 入口が秘密を出す・使うなら、相手は M1〜M4 を 1 つも破らずに目的を果たす
  - 入力をコードとして実行する口 (procline の lean4 の観測、2026-11-25): 公証済みで hardened runtime があり M2 の 4 つの entitlement もない Visual Studio Code と Antigravity を、同じ uid のプロセスが環境変数 `ELECTRON_RUN_AS_NODE=1` と引数 `-e '<JavaScript>'` で起動すると、ウィンドウを開かずに渡した JavaScript がそのプロセスで動いた (`require("child_process")` も使用可能)。その最中のプロセスは、実行中コードの署名検査 (`SecCodeCheckValidity`) を通り、hardened runtime があり、デバッガにも接続されていなかった。`/Applications` の Electron アプリ 9 個のうち `RunAsNode` の fuse が有効なのはこの 2 個だった。2 個が持つ `cs.allow-jit` は無効な 7 個もすべて持っていたため、entitlement では区別できない
  - 起動場所に依る入力とパス (procline の lean4 の観測、2026-11-25): root 所有の場所に置いた Developer ID と hardened runtime で署名した app bundle の実行ファイルに対し、利用者が自作した bundle (`Info.plist` はコピー、resource は利用者が書いた物) の中から hard link を張って起動すると、プロセスは利用者の bundle の resource を読んだ。link を消した後、`proc_pidpath` は root の場所のパスを返し、そのパスは root 所有で利用者が書けず、実行中コードの署名検査は通り、identifier・Team ID・bundle ID も本物と同じで、本物の場所から起動したプロセスと見分けが付かなかった。link を張った後は、link を張る前から root のパスで動いていたプロセスに対しても `proc_pidpath` は link のパスを返した
- 確認方法
  - 入口の一覧 (help、引数パーサ、読む環境変数、受ける要求、入力をコードとして実行する口、起動場所から読むファイル) を作り、秘密に触れる箇所から逆に辿ってどの入口から到達できるかを見る。内部用の入口の数をテストで固定する
  - Electron アプリは Electron Framework 内の fuse を読む。印の文字列の後に、バージョンの 1 バイト、長さの 1 バイト、fuse ごとに `0` か `1` が並び、1 番目が `RunAsNode` (2026-11-27、`/Applications` の Electron アプリで procline の lean4 の観測と同じ値が読めることを確認した)

  ```bash
  fw="<app>/Contents/Frameworks/Electron Framework.framework/Electron Framework"
  off=$(rg -a -o -b -F dL7pKGdnNz796PbbjQWNKmHXBZaB9tsX "$fw" | head -1 | cut -d: -f1)
  dd if="$fw" bs=1 skip=$((off + 34)) count=1 2>/dev/null   # 1 なら RunAsNode が有効
  ```

- 根拠: 観測 (ACL の判定がコードの身元だけで決まること。Electron の `RunAsNode`、hard link 経由の起動と `proc_pidpath` は procline の lean4 の観測)。残りはそこからの帰結

## M6: 秘密を、プロセスの外から見える場所に置かない

- 条件: 秘密を argv、環境変数 (自分のものも起動する子のものも)、ログ、同じ uid が読めるファイルに置かない。子に渡すなら標準入力か、渡す相手だけが持つ fd にする
- 守るもの: 受け渡し途中の秘密が task port を使わない経路 (プロセスの引数と環境の一覧、ログ、ファイル) で読まれること
- 守らないもの
  - 渡した先のプロセス内の秘密。子も [M1・M2](build-and-signing.md) を満たしていなければ子のメモリから読まれる → 子側の M1・M2
  - 自分のメモリ内の秘密 → [M1・M2](build-and-signing.md)
- なぜ要るか: OS はこれらを同じ uid に見せる。argv と起動時の環境変数は、カーネルが `sysctl` (`KERN_PROCARGS2`) で同じ uid のプロセスに返す。hardened runtime の対象についても返す
- 欠けた時に起きること: entitlement を持たない同じ uid のプロセスが、hardened runtime の対象の argv と起動時の環境変数を読めた。argv は `ps` で別の uid からも見える (`/bin/ps` は setuid root)
- 確認方法: `ps -Eww -p <pid>` で、自分の引数と環境変数に秘密が出ないことを確認する。起動する子についても同様
- 根拠: 観測 (hardened runtime の ad-hoc 署名試験プログラム。別の uid の対象には同じ呼び出しが `EINVAL` で拒否された)

## M7: 他のプロセスの結論を信頼する側は、起動後の pid の署名を検査する

他のプロセスがこのプロセスの結論や出力を信頼する構成にのみ該当する (例: root で動く PAM モジュールが、ユーザ権限に降格した helper を起動して認証の可否を受け取る)。

- 条件: 信頼する側は起動後の pid について次を検査し、1 つでも満たさなければ結果を受け取らない
  - requirement: 配布する実物の designated requirement (`codesign -d -r- <ファイル>` の `designated =>` の右辺) を使う。Developer ID で署名したものは `identifier "<identifier>" and anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] /* exists */ and certificate leaf[field.1.2.840.113635.100.6.1.13] /* exists */ and certificate leaf[subject.OU] = "<Team ID>"` になる (観測)。2 つの OID の条件が Developer ID 証明書に絞り、Apple Development 等の同じ Team の別証明書を除外する (一次資料: TN3127 Inside Code Signing: Requirements は 6.2.6 を Developer ID Certification Authority の中間証明書、6.1.13 を Developer ID Application 証明書の印として説明し、Apple の Developer ID の CPS §4.11.2 は Application Code Signing 証明書の拡張に 6.1.13 を挙げる。Apple Development 等の開発用証明書は Worldwide Developer Relations の CPS §4.11.4 の 6.1.12 で、Developer ID の条件を満たさない。裏取りは `kawaz/procline` の DR-0011 に引用がある)
  - 手書きする場合は OID や OU の条件を `anchor apple generic` と `and` で結ぶ。`or` の枝に `anchor apple generic` のない OID や OU の条件を置かない (自己署名証明書でも OID や OU は名乗れるが `anchor apple generic` は満たせない)。`and` で結んだ条件の並び順は結果を変えない
  - hardened runtime のフラグ (`kSecCodeSignatureRuntime`) があること
  - 実行中のコードの状態が有効で (`kSecCodeStatusValid`)、デバッガに接続されていないこと (`kSecCodeStatusDebugged` が立たない)
  - [M2](build-and-signing.md) の 4 つの entitlement がないこと
  - 署名情報が読めない時や検証が失敗した時も不合格にする (実行中にディスク上のファイルが差し替えられると、返る署名情報は走っているコードのものではなくなる)
  - requirement が許すバイナリは「入力をコードとして実行する口」を持たないものに限る (M5)。持つバイナリは渡されたコードを動かしている最中も上の検査をすべて通る (procline の lean4 の観測。M5 の「欠けた時に起きること」)
  - 身元は署名で判定し、`proc_pidpath` のパスやそのパスの所有者と書き込み権限を根拠にしない (M5)
- あわせて守ること
  - 実行ファイルと親ディレクトリ (`/` まで) を、信頼する側の権限でしか書けない場所に置く。起動前のファイル検査は exec までの間に差し替えられうる (推定。差し替えの観測はしていない)
  - 書けない場所かどうかを、mode の bit とプロセス資格情報のグループ (`id -G`、カーネルが返すのは最大 16 件) だけで判定しない。カーネルは、root 所有で 755 のディレクトリに ACL (`user:<利用者> allow add_file,delete_child`) を付けた場所と、root 所有でグループが資格情報に入らない 17 件目の所属グループの 775 ディレクトリで、利用者に中の root 所有実行ファイルの置き換えを許した。ACL のない root 所有 755 ディレクトリでは拒否した (procline の lean4 の観測、2026-11-25。17 件目のグループは `com.apple.sharepoint.group.1` で、所属は `dsmemberutil checkmembership` で数えた)
  - したがって置き場は、各ディレクトリ (`/` まで) が所有者 = 信頼する側 (root)、group と other の書き込み bit なし、ACL なしの形にする (推定。観測で置き換えを拒否した対照の形)。ACL は `/bin/ls -lde <dir>` の 2 行目以降に出る (GNU の `ls` が先に見つかる環境では `/bin/ls` を絶対パスで呼ぶ)
  - 所有者が root であることは、その場所のファイルが自分の置いた物である証拠にならない。利用者が書ける場所には、利用者が自分の物でない root 所有のファイル (別のプログラム) を hard link で置け、置いたファイルは root 所有のままになる (procline の lean4 の観測、2026-11-25)
  - 結論は信頼する側が自分で作ったパイプで受け取り、明示的な成功だけを成功にする。無応答や終了を成功にしない
- 守るもの: [M1〜M3](build-and-signing.md) を満たさないビルド (別の配布経路のもの、手作業で署名したもの) や別身元のコードが出した結論を信頼する側が受け取ること
- 守らないもの
  - 検査の後に起きること。検査は起動直後の 1 回であり、その後に対象を守るのは [M1・M2](build-and-signing.md) のカーネル判定 → M1・M2
  - 対象を止める・殺すこと。同じ uid のプロセスはシグナルを送れる。結果は失敗かタイムアウトになり成功にはならない (上の「明示的な成功だけ」) → 可用性は担当項目なし
  - 検査を通ったビルド自身の不具合 → 扱わない
  - 検査を通ったビルドが「入力をコードとして実行する口」や起動場所から読む入力を持つこと → M5 (requirement で許すバイナリを絞る)
  - 対象が読む秘密の置き場 → [M3](build-and-signing.md)、M4
- なぜ守られるか: 信頼する側が起動直後に Security.framework でその pid で走っているコードの署名を調べる (`SecCodeCopyGuestWithAttributes` (pid) → `SecCodeCheckValidity` (requirement) → `SecCodeCopySigningInformation` (`kSecCSDynamicInformation`))。自分で起動してまだ `wait` していない子なので pid が他のプロセスを指すことはない。自分で起動していない相手 (socket で繋いでくる相手) は M5 の通り audit token で引く。OS が自動で行うものではなく検査を書いた側が呼ぶ。保護のないビルドは [overview](overview.md) の表の通り同じ uid から差し込める・書き換えられるため、この検査で受け取らないようにする
- 欠けた時に起きること: 保護のないビルドの結論を受け取ってしまう。そのプロセスには同じ uid からライブラリを差し込める・メモリを書き換えられるため、結論を偽造できる
- 確認方法: hardened runtime のない ad-hoc 署名バイナリと、M2 の 4 つの entitlement を 1 つずつ付けたバイナリを起動し、検査が不合格にすることをテストで固定する。手動では `codesign -v -R='<requirement>' <pid>` と `codesign -d -v --entitlements - <pid>`。置き場は実行ファイルの親ディレクトリから `/` まで `/bin/ls -lde` で所有者・mode・ACL を確認する
- 根拠: 観測 (保護のない対象が差し込まれ・書き換えられること、実行中プロセスに requirement と署名情報を評価できること、自己署名が `anchor apple generic` を満たさないこと、Developer ID の designated requirement の形。入力をコードとして実行する口を持つバイナリが署名検査を通ること、ACL と 17 件目のグループで書ける場所、hard link で置いた root 所有ファイルは procline の lean4 の観測)、一次資料 (POSIX `kill()`: 同じ uid はシグナルを送れる)、推定 (起動前の検査が差し替えに負けること、ACL もグループ書き込みもない置き場で足りること)

## M8: SIP が有効な Mac で動かす

- 条件: SIP が有効であること。無効なら [M1・M2](build-and-signing.md) の守りが効いていない前提で扱う
- 守るもの: M1 と M2 が依拠するカーネルの判定そのもの
- 守らないもの: SIP が有効でも M1〜M7 のどれかが欠けて開く経路はそのまま開く。SIP は他項目の代わりにならない
- なぜ要るか: 一次資料の Hardened Runtime は保護を「SIP と組で」と書き、Debugging tool entitlement は `get-task-allow` のないプロセスの task port が取れないことを「SIP に守られている」と書く。SIP は Recovery の `csrutil` でのみ切り替えられる
- Debugging tool entitlement のこの記述は、hardened runtime のない対象では観測と合わない。hardened runtime も `get-task-allow` もない対象の task port を、宣言済みのデバッガは利用者の認可があれば取得できた ([overview](overview.md) の表の 1 行目)。カーネルが拒否するのは、hardened runtime があり `get-task-allow` がない対象のみ
- 欠けた時に起きること: SIP を無効にした Mac での挙動は観測していない。一次資料の Disabling and Enabling System Integrity Protection は、無効のままにすると悪意あるコードに対して脆弱になると警告している
- 確認方法: `csrutil status`
- 根拠: 一次資料 (観測なし)
