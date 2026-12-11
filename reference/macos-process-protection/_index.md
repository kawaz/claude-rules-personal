# macOS のプロセス保護

macOS で秘密 (鍵、token、認証可否などの判定結果) をメモリに持つ常駐 daemon・agent・CLI を、同じ uid の他プロセスから守るための最低限の条件 (M1〜M8)、補助策 (S1〜S4)、検証規約。設計・レビュー・実装の場面ごとに該当ファイルを開いて照合する (対象は macOS のみ)。

- [overview](overview.md) — 読み方、想定する相手 (脅威モデル)、実測の要点 (署名 4 パターン・認可ダイアログ・Apple 診断ツール)、攻撃経路と M1〜M8 の対応表、一次資料 URL 一覧。
  脅威モデル, 想定する相手, 観測の要点, task port, AMFI, macOSTaskPolicy, system.privilege.taskport, 認可ダイアログ, Developer Tools Access, Apple 診断ツール, vmmap, heap, leaks, 経路と担当項目, 一次資料
- [build-and-signing](build-and-signing.md) — ビルド・署名の必須条件 M1〜M3 (hardened runtime、禁止 entitlement 4 種、保護のない署名済みビルドを残さない、`check_hardened` 関数)。
  M1, M2, M3, hardened runtime, --options runtime, get-task-allow, allow-dyld-environment-variables, disable-library-validation, disable-executable-page-protection, DYLD_INSERT_LIBRARIES, dlopen, check_hardened, universal binary, 署名検査
- [secrets-and-boundaries](secrets-and-boundaries.md) — 秘密の置き場・公開入口・信頼境界の必須条件 M4〜M8 (data protection keychain と access group、ファイル型 Keychain の ACL、入口設計・Electron RunAsNode・hard link・audit token、argv/環境変数、起動後 pid 署名検証、SIP)。
  M4, M5, M6, M7, M8, data protection keychain, keychain-access-groups, embedded.provisionprofile, Keychain ACL, SecTrustedApplicationCreateFromPath, 入力をコードとして実行する口, ELECTRON_RUN_AS_NODE, RunAsNode, hard link, proc_pidpath, LOCAL_PEERTOKEN, audit token, pidversion, argv, KERN_PROCARGS2, ps -Eww, SecCodeCopyGuestWithAttributes, designated requirement, SIP, csrutil, 画面ロック, AfterFirstUnlock, WhenUnlocked, errSecInteractionNotAllowed, -25308
- [verification-and-hardening](verification-and-hardening.md) — 実機検証の必須規約 (陽性対照・AMFI ログ・2 種の呼び出し側・認可ダイアログ対策)、補助策 S1〜S4、守りに数えない対策、未調査・未観測の経路。
  検証の決まり, 陽性対照, /usr/bin/log show, lldb, S1, S2, S3, S4, setrlimit, RLIMIT_CORE, zeroize, secrecy, Secure Enclave, 守りに数えない, PT_DENY_ATTACH, 自己検査, 未調査, 未観測
