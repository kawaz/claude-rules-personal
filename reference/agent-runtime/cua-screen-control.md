# 画面操作 (Cua Driver をコマンドで呼ぶ)

kawaz に画面操作 (アプリのクリック、キー入力、ウィンドウやメニューの操作) を頼まれた時は、Cua Spaces のアプリに同梱のドライバを、コマンドとして直接呼ぶ。MCP サーバとしては登録しない (登録すると、そのスコープの全セッションに画面操作のツールが載るため)。

## 前提

- Cua Spaces のアプリ (`/Applications/Cua Spaces.app`) が起動していること。起動中はソケット `~/.cua/run/cua-driver.sock` がある
- アクセシビリティと画面収録の権限は、アプリの側に付いている

## 呼び方

```bash
DRV="/Applications/Cua Spaces.app/Contents/Helpers/cua-driver"
SOCK="$HOME/.cua/run/cua-driver.sock"

"$DRV" list-tools                                   # ツールの一覧 (名前と 1 行の説明)
"$DRV" describe click                               # 1 つのツールの説明と引数の schema
"$DRV" call get_screen_size '{}' --socket "$SOCK"   # ツールを 1 回呼ぶ (引数は JSON オブジェクト)
"$DRV" call get_window_state '{"pid":844,"window_id":10725}' --socket "$SOCK" --screenshot-out-file "$TMPDIR/state.png"
"$DRV" call --text get_guide '{"topic":"overview"}' --socket "$SOCK"
```

- `call` には `--socket` を必ず付ける。付けないと既定のソケット (`~/Library/Caches/cua-driver/cua-driver.sock`) を見に行き、`Cua Driver daemon is not running` で失敗する
- スクリーンショットは `--screenshot-out-file <パス>` でファイルに落とし、Read で見る
- `--text` は、結果が文章のツール (`get_guide` など) の本文だけを出す

## 操作の進め方

操作を始める前に、Cua が置いた skill の本文 `~/.agents/skills/cua-driver/SKILL.md` を読む (macOS 固有の事は同じディレクトリの `MACOS.md`、ブラウザは `BROWSER.md`)。この skill は CLI での使い方を既定として書かれている。Claude Code の skill としては登録していないので、ファイルを直接 Read する。

## auto mode で止められた時

クリックやキー入力の呼び出しが classifier に止められたら、止められたセッションが kawaz に許可を求める (`classifier-notes` rule)。
