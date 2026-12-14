---
title: "macos-process-protection の「hard link からも読めた」は、条件付きだった観測がある"
status: open
category: bug
created: 2026-12-15
origin: hyoui-dev のセッション (access group の検証用 bundle での実機検証、2026-12-15)
---

# macos-process-protection の「hard link からも読めた」は、条件付きだった観測がある

reference の `macos-process-protection/secrets-and-boundaries.md` は、M4 (a) と M5 で、access group を名乗る bundle 内の実行ファイルを bundle の外の hard link から起動しても項目を読めた、と書いている (pam-passkey の観測)。hyoui-dev で検証用の bundle を作って試したところ、これと合わない結果が出た。利用側からの報告なので、裏を取ってから採否を決めてほしい。

## 観測

環境は MacBook Pro (M1 Max)、macOS 26.5.2 (25F84)、SIP 有効、2026-12-15。bundle は Developer ID 署名、hardened runtime 付き、Explicit の App ID の profile。

- 一度も bundle のパスで起動していない inode は、hard link のどの形から起動しても起動時に kill された (終了コード 137)。launchd からも同じ
- 同じ inode を一度 bundle のパス (直接、または symlink 経由) で起動した後は、hard link からの起動が通った
- bundle を消した後に残った hard link は、一時は通る形があったが、数分後には全部 kill されるようになった
- symlink からの起動は、Developer ID 署名でも、一度も起動していない新しい bundle でも、端末からでも launchd の `ProgramArguments` からでも通った (reference では Developer ID 署名と symlink の組は未観測だった)

仕組みは確かめていない。pam-passkey の観測が、bundle のパスで先に起動した後のものだったかも確かめていない。

## 一次資料

- `kawaz/hyoui-dev` の `docs/findings/2026-12-15-keychain-access-group-poc.md` (手順、期待と実際の表、実出力)

## 検討してほしい事

- M4 (a) の「守らないもの」と M5 の hard link の記述に、通る条件を足すか、未確定として書き直すか
- 同じ findings には、ほかにも reference に無い観測がある (同じ Team で App ID の group だけを名乗る bundle からは読めない、`kSecAttrAccessGroup` を省いた時の既定の group、`security-framework` crate で保護クラスを指定する時の罠、起動の所要時間)。reference に取り込むかの判断も合わせて
