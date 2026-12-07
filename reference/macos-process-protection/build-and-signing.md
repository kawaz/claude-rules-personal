# ビルドと署名の必須条件 (M1〜M3)

macOS で秘密をメモリに持つプロセスを同じ uid の他プロセスから守るための、ビルド・署名フェーズの必須条件 (MUST)。脅威モデル、観測環境 (特記がなければ macOS 26.5.2 (25F84)・SIP 有効・開発者モード無効、観測基準日 2026-11-15)、根拠の 3 区分、および一次資料 URL 一覧は [overview](overview.md) を参照。

M1〜M3 は 1 つでも欠けると他の保護が抜ける。署名の直後に `check_hardened` (M3) で機械的に検証する。

## M1: hardened runtime で署名する

- 条件: 配布・インストールする実行ファイルを `codesign --options runtime` で署名する
- 守るもの
  - 起動時のライブラリ差し込み (`DYLD_INSERT_LIBRARIES`)。M2 も満たしている時
  - 宣言済みのデバッガからの task port 取得。M2 も満たしている時。利用者の認可があっても拒否される
  - entitlement を持たないプロセスからの task port 取得と ptrace 接続 (これは M2 だけでも拒否される)
  - 起動後に `dlopen` するライブラリファイルを、別の Team ID で署名されたもの (ad-hoc 署名を含む) に差し替えること。M2 の `disable-library-validation` もない時。Developer ID と hardened runtime で署名した試験プログラムは、同じ Team ID で署名した元のライブラリは読み込み、ad-hoc 署名のものに差し替えると拒否した。dyld の理由は `mapping process and mapped file (non-platform) have different Team IDs` (procline の lean4 の観測、2026-11-25)。ad-hoc 署名と hardened runtime のプロセスは Team ID を持たないため、元のライブラリも差し替えたものも同じ理由で拒否した (同)
- 守らないもの
  - 起動後に `dlopen` するライブラリを、同じ Team ID で署名した別のライブラリ (古いバージョンなど) に差し替えること → 未観測 ([verification-and-hardening](verification-and-hardening.md) の「未調査・未観測の経路」)
  - バイナリ自身が「入力をコードとして実行する口」(インタプリタ起動、Electron の `RunAsNode`、プラグイン) を持つこと。その口から渡したコードは、hardened runtime があってもこのバイナリの署名の身元で動く → [M5](secrets-and-boundaries.md)
  - Apple の診断ツール (`com.apple.system-task-ports.read.safe` を持つもの) が対象の書き込み可能なメモリを読むこと。カーネルは拒否しない。中身が相手に渡らないのはツールが出力しない実装に依存する → 担当項目なし ([S2・S3](verification-and-hardening.md) が被害を減らす)
  - `get-task-allow` が付いている時の、宣言済みのデバッガ、差し込み (library validation だけが残る)、コアダンプ → M2
  - コアダンプ。hardened runtime の有無は関係しない → M2、[S1](verification-and-hardening.md)
  - 同じ身元で hardened runtime なしに署名された別ビルドを通じて、コードの身元で渡される秘密を読むこと → M3
  - 秘密を置いたファイルや Keychain 項目を別の経路で読むこと → [M4](secrets-and-boundaries.md)
  - 入口から秘密を出させること → [M5](secrets-and-boundaries.md)。argv や環境変数から読むこと → [M6](secrets-and-boundaries.md)
  - プロセスにシグナルを送ること → 担当項目なし
- なぜ守られるか
  - task port: 相手が task port を求めた時 (`task_for_pid` 等、ptrace 接続) に、カーネルの AMFI が対象の署名フラグ (hardened runtime か)、entitlement (`get-task-allow` があるか)、呼び出し側が宣言済みのデバッガか root かを見て判定する。`mach_vm_read` や `mach_vm_write` でメモリを読み書きするには task port が要るため、port が渡らなければこの手段は使えない
  - 差し込み: プロセス起動時の `main` より前に、dyld が対象の署名を見て `DYLD_` で始まる環境変数を扱うか決める。hardened runtime で `get-task-allow` もない対象では、ライブラリを開こうとした痕跡がログに出ない (変数を読んでいないと見られる)
- 欠けた時に起きること
  - `DYLD_INSERT_LIBRARIES` を付けて起動するとライブラリが読み込まれ、ライブラリの constructor が `main` より前にそのプロセスのコードの身元で動く (ファイル型 Keychain の ACL も通る (観測)。data protection keychain の access group でも読み込まれたコードは本体と区別されない (一次資料: Apple DTS の回答 thread/724013「an in-memory plug-in is indistinguishable from the host app」。観測: hardened runtime のない Apple Development 署名の bundle に差し込んだライブラリが、`main` より前に group の項目を読み書きし、Secure Enclave の鍵で署名できた。pam-passkey の観測)。M3)
  - 宣言済みのデバッガの task port 要求がカーネルを通り、利用者の認可の段に進む。認可があれば port が渡りメモリを読み書きできる。認可は 1 度下りると共有され、以降は別プロセスもダイアログなしで通る。守りは「利用者がその瞬間に何のダイアログかを見分けること」に依存する ([overview](overview.md) の「利用者の認可は強い境界ではない」)
  - 起動後に `dlopen` するライブラリファイルを差し替えると、別署名 (ad-hoc 署名で identifier も異なる) のライブラリが読み込まれ、その constructor が動いた。ad-hoc 署名のプロセスでも Developer ID 署名のプロセスでも同じだった (procline の lean4 の観測、2026-11-25)。動作中のプロセスを、利用者の認可も `DYLD_` 環境変数も使わずに乗っ取れる。利用者が書き込める場所からライブラリを読み込むプロセスなら、そのファイルを差し替えるだけでよい。どこから読み込むかは署名からは分からない
- 確認方法: `codesign -d -v <ファイルか pid>` の `CodeDirectory` 行の `flags` に `runtime` (0x10000) があること
- 根拠: 観測 (差し込み、宣言済みのデバッガ、認可の有無、起動後読み込みの差し替え)、一次資料 (Hardened Runtime。保護は「SIP と組で」と明記)

## M2: 保護を緩める entitlement を付けない

- 条件: 次の 4 つの key を署名に入れない。値が false でも key が存在すれば不合格にする (一次資料の Hardened Runtime は false の entitlement を書かないよう求めている)
  - `com.apple.security.get-task-allow`
  - `com.apple.security.cs.allow-dyld-environment-variables`
  - `com.apple.security.cs.disable-library-validation`
  - `com.apple.security.cs.disable-executable-page-protection`
- 守るもの
  - コアダンプに写るメモリ (`get-task-allow` がなければ上限によらず書かれない)
  - entitlement を持たないプロセスからの task port 取得と ptrace 接続 (`get-task-allow` がなければ M1 がなくても拒否される)
  - M1 と合わせて、宣言済みのデバッガからの task port 取得と起動時の差し込み
  - Apple の診断ツールが中身を出力すること (ツールは `get-task-allow` のある対象の中身を出力する。ツール側の実装に依存)
- 守らないもの
  - hardened runtime がない時の差し込みと宣言済みのデバッガ → M1
  - Apple の診断ツールが対象の書き込み可能なメモリを読むこと自体 → 担当項目なし (M1 と同じ)
  - M1 が守らない経路と同じ (別ビルド → M3、置き場 → [M4](secrets-and-boundaries.md)、入口 → [M5](secrets-and-boundaries.md)、argv・環境変数 → [M6](secrets-and-boundaries.md)、シグナル → 担当項目なし)
- なぜ守られるか: M1 と同じ時点で同じ仕組み (AMFI、dyld) が entitlement を確認する。コアダンプは、コアダンプを起こすシグナルを対象が受けた時に AMFI が `get-task-allow` を確認して拒否する
- 欠けた時に起きること
  - `get-task-allow` (観測): hardened runtime があっても dyld が `DYLD_` 変数を読むようになり (残る守りは library validation のみ)、宣言済みのデバッガの要求をカーネルが拒否しなくなり (認可があれば読み書き可能)、上限 (`ulimit -c`) が許せばコアダンプが書かれ、Apple の診断ツールが中身を出力する。hardened runtime もなければ、entitlement を持たないプロセスがそのままメモリを読み書きできる
  - `allow-dyld-environment-variables` (一次資料): dyld が `DYLD_` 変数を読むようになる
  - `disable-library-validation` (一次資料、観測): Apple または同じ Team ID の署名でないライブラリも読み込むようになる。Developer ID と hardened runtime で署名した試験プログラムにこれを付けると、起動後に ad-hoc 署名のものへ差し替えたライブラリを読み込んだ (procline の lean4 の観測、2026-11-25)
  - `disable-executable-page-protection` (一次資料): コード署名の保護がすべて外れ、実行コードを検出されずに書き換えられる
- Xcode は開発用ビルドに `get-task-allow` を自動で付与する (`CODE_SIGN_INJECT_BASE_ENTITLEMENTS`。一次資料: Resolving common notarization issues)。配布用ビルドで外れていることを確認する
- 確認方法: `codesign -d --entitlements - --xml <ファイル>` の出力に上の 4 つの key が含まれないこと
- 根拠: `get-task-allow` は観測、`disable-library-validation` は一次資料と起動後読み込み差し替えの観測。他の 2 つは一次資料 (各 entitlement の公式ドキュメント。個別の観測は行っていない)

## M3: 保護のない署名済みビルドを作らない・残さない

- 条件
  - 秘密の置き場が自分の身元として認めるビルド (下の 2 種類) のうち、M1 と M2 を満たさないものを署名済みのまま 1 つも残さない・配らない
    - ファイル型 Keychain の ACL ([M4 の (b)](secrets-and-boundaries.md)): 配布用証明書 (Developer ID) と同じ identifier のビルド
    - data protection keychain の access group ([M4 の (a)](secrets-and-boundaries.md)): その group を名乗れるすべてのビルド。access group は署名の entitlement で決まり、同じ Team ID で profile が許す別アプリや開発用ビルド (Apple Development 署名) も同じ group を名乗れる
  - ビルドは署名の直後に M1 と M2 を検査し、落ちたら署名済みファイルを消す
  - デバッグ用ビルドは ad-hoc 署名か別の identifier にする。access group を使うなら、デバッグ用ビルドに本番の group を名乗らせない (profile と entitlement から外す)。Xcode は開発用ビルドに `get-task-allow` を自動付与する (M2) ため、本番の group を名乗る開発用ビルドはそのまま保護のないビルドになる
- 守るもの: コードの身元を条件に渡される秘密 (ファイル型 Keychain の ACL 項目、data protection keychain の access group 項目) が、保護のないビルドに差し込んだコードから読まれること
- 守らないもの
  - すでに外へ出てしまった保護のないビルド。手元のファイルを消してもコピーの署名は有効なまま → 担当項目なし
  - 署名用証明書の秘密鍵漏洩 (相手が自分で同じ身元のビルドを作れる) → 担当項目なし
  - 保護のあるビルドの入口から秘密を出させること → [M5](secrets-and-boundaries.md)
  - M1 と M2 を満たしたビルドが「入力をコードとして実行する口」を持つこと。その口から渡したコードは、そのビルドの身元で置き場を通る → [M5](secrets-and-boundaries.md)
  - コードの身元に依らない置き場 (ファイル、全アプリ可の項目) → [M4](secrets-and-boundaries.md)
- なぜ要るか: OS はこの経路を止めない
  - ファイル型 Keychain の ACL は、項目を読む要求が来た時に要求元プロセスのコード署名を requirement に照らして判定する。見るのはプロセス本体の身元だけで、読み込まれたライブラリは見ない (観測)
  - その requirement は信頼アプリの designated requirement (identifier、Apple 発行の証明書、Team ID) になる。requirement 言語には署名フラグの条件がなく、hardened runtime を条件に書けない (一次資料: Code Signing Requirement Language。公開 API で信頼アプリを作る関数は SDK の `SecTrustedApplicationCreateFromPath` のみ)
  - data protection keychain は、プロセス署名の entitlement (`keychain-access-groups` 等) から読める group を決める。entitlement は provisioning profile が許すものに限られ、開発用 profile は `<Team ID>.*` のような wildcard で group を許しうる。読み込まれたライブラリは本体と区別されない (一次資料: Apple DTS の回答 thread/685723、thread/724013)
- 欠けた時に起きること
  - hardened runtime でないバイナリにライブラリを差し込むと、そのバイナリだけを許す ACL 項目をライブラリの constructor が読めた。hardened runtime のバイナリでは読み込まれず読めなかった (観測。ad-hoc 署名バイナリと試験用 keychain)
  - したがって、保護のない署名済みビルドが 1 つでもあれば、相手はそのファイルを持ち込み (守りたい Mac に元から存在する必要はない)、ライブラリを差し込んで ACL を通り秘密を読める見込み
  - access group でも観測で確認した。持ち主と同じ entitlement と profile で hardened runtime を付けずに Apple Development 署名した bundle に、`DYLD_INSERT_LIBRARIES` でライブラリ (entitlement なし。ad-hoc 署名でも同じ Team の Apple Development 署名でも可) を差し込むと、ライブラリは `main` より前に持ち主の group の項目を読み書きし、Secure Enclave の鍵 (本人確認なし) で署名できた。hardened runtime を付けた bundle には読み込まれなかった (pam-passkey の観測)。開発用 profile は wildcard の App ID で group を許していたため、どの group を名乗らせるかは署名する側が決められる。Developer ID 署名で hardened runtime のないビルドで Keychain 項目を読めるかは確かめていない (作らない)。なお Developer ID 署名で hardened runtime のない試験プログラムが、起動後に差し替えた別署名のライブラリを読み込み、その constructor が動いたことは観測済み (procline の lean4 の観測、2026-11-25)
- 確認方法: 下の `check_hardened` を署名の直後に実行ファイルごとに呼ぶ (.app は中の実行ファイルを 1 つずつ渡す)。universal binary は arch ごとに調べる (`codesign -d -v` は `--arch` がないと実行中 Mac の arch しか表示しない)。条件を満たすファイルは残り、hardened runtime のないもの、`get-task-allow` 付きのもの、一部 arch だけ hardened runtime のない universal binary、Mach-O でないファイルは削除されて失敗する (観測。最後の 2 つは 2026-11-27、bash 3.2)

  ```bash
  # 署名の直後に、実行ファイルごとに呼ぶ。条件を満たさなければ、署名済みのファイルを消して失敗する
  check_hardened() {
    local file=$1 archs arch info flags entitlements key
    if ! archs=$(lipo -archs "$file" 2>&1); then
      rm -f "$file"
      echo "$file: Mach-O の実行ファイルではない ($archs)" >&2
      return 1
    fi
    for arch in $archs; do
      if ! info=$(codesign -d -v --arch "$arch" "$file" 2>&1); then
        rm -f "$file"
        echo "$info" >&2
        return 1
      fi
      flags=$(sed -nE 's/^CodeDirectory .* flags=0x([0-9a-fA-F]+).*/\1/p' <<<"$info")
      if [[ -z $flags ]] || (( (16#$flags & 0x10000) == 0 )); then
        rm -f "$file"
        echo "$file ($arch): hardened runtime のフラグが無い (--options runtime で署名する)" >&2
        return 1
      fi
      entitlements=$(codesign -d --entitlements - --xml --arch "$arch" "$file" 2>/dev/null)
      for key in \
        com.apple.security.get-task-allow \
        com.apple.security.cs.allow-dyld-environment-variables \
        com.apple.security.cs.disable-library-validation \
        com.apple.security.cs.disable-executable-page-protection; do
        if grep -qF "<key>$key</key>" <<<"$entitlements"; then
          rm -f "$file"
          echo "$file ($arch): 保護を緩める entitlement $key がある" >&2
          return 1
        fi
      done
    done
  }
  ```

- access group を使うなら、配布前に `codesign -d --entitlements - --xml <ファイル>` で `keychain-access-groups` を確認し、本番の group を名乗るビルドを把握する。同じ group を名乗る開発用ビルドや別アプリにもこの検査を当てる
- 根拠: 観測 (差し込んだライブラリが ACL を通ること: ACL の requirement が cdhash になる ad-hoc 署名で確認。差し込んだライブラリが access group を通ること: Apple Development 署名で pam-passkey の観測)、一次資料 (requirement に hardened runtime を書けないこと。access group が entitlement と profile で決まり、差し込まれたコードが本体と区別されないこと)、推定 (Developer ID の designated requirement の ACL でも、Developer ID 署名の access group でも同じになること)
