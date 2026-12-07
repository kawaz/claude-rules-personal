# agy の権限と書き込み範囲の隔離

非対話実行 (`-p`、stream-json) では agy はユーザへ権限確認できない。確認が必要なツールを使おうとするとその場で拒否される (終了コード 0、`status` は `SUCCESS` のまま。判定方法は [headless.md](headless.md) の「失敗の見分け方」を参照)。

検証済みバージョン: 1.5.13〜1.5.15 (macOS、2026-11-21〜25)。

## モード別の許可範囲

| 指定 | ファイル読み取り | ファイル書き込み | シェル実行 | `run_workflow` |
|---|---|---|---|---|
| 指定なし | 可 | 不可 | 不可 | 不可 (拒否されて会話打ち切り) |
| `--mode plan` | 可 | 不可 | 不可 | 未確認 |
| `--mode accept-edits` | 可 | 可 | 不可 | 未確認 |
| `--mode auto` | 個人アカウントでは利用不可 (`--mode auto is not available for this account` を出して既定モードで動作) | | | |
| `--dangerously-skip-permissions` | 可 | 可 | 可 | 可 |

- 別ディレクトリへの書き込みも許可する場合は `--add-dir <ディレクトリ>` と書き込み許可 (`--mode accept-edits` または全許可) を併用する
- プロンプト本文に「シェルコマンドは使えない。ファイル読み取り・検索・書き込みツールのみ使う」と明記すると概ね守られるが、コマンド実行を試みて何も書かず終了するケースもある

## 特定コマンドのみ許可 (`--settings`)

`--settings` に JSON 文字列またはファイルパスを渡すと、その実行限定の設定を注入できる。`permissions.allow` に `command(<コマンド>)` を指定すると、全許可にせず対象コマンドのみ許可できる。

```bash
agy -p 'Run `uname -s`.' --settings '{"permissions":{"allow":["command(uname -s)"]}}'
```

テスト・lint・build など固定コマンドだけを使わせたい場合は全許可よりこちらを選ぶ。

## `--sandbox` の制約

| 指定 | 結果 |
|---|---|
| `--sandbox` + `--dangerously-skip-permissions` | 隔離が効かない。作業ディレクトリ外 (`/tmp` 含む) への書き込み、`/etc/hosts` 読み取り、外部 HTTP 通信がすべて通過した |
| `--sandbox` 単体、または `--settings` での許可コマンド併用 | シェルコマンドが `sandbox-exec` 内で実行されようとしてシェル自体の起動に失敗する (`sandbox-exec: execvp() of '/etc/profiles/per-user/<user>/bin/zsh' failed: Operation not permitted`、終了コード 71)。ログインシェルが nix プロファイル配下にあり sandbox の許可パス外であることが原因と推測 (未確認) |

- `stream-json` の `init` に出る `permission_mode` は全許可時が `always-proceed`、それ以外が `proceed-in-sandbox` だった。既定値は `~/.gemini/antigravity-cli/settings.json` の `toolPermission` 由来 (ドキュメントでは既定を `request-review` と記載)
- 全許可実行時に書き込み範囲を強制する仕組みは agy 側にはない。作業ディレクトリ指定はモデルへの指示にとどまる

## 全許可時の外部隔離 (案・未検証)

シェルを禁止すると検索・リネーム・削除・各種検査コマンドが使えず依頼可能な作業が大きく狭まる。全許可で動かす場合は実行環境の外側で範囲を隔離する。

- コンテナに必要なディレクトリのみをマウントし、参照対象は読み取り専用、出力先のみ書き込み可とする
- 要検証事項: Linux 版 `agy` のコンテナ動作、ログイン資格情報の受け渡し方。資格情報をコンテナ内へ置くと全許可エージェントから読めるうえ API 通信用にネットワークも開くため、コンテナ内から読める情報は外部送信され得る前提で見せる範囲を絞る

## 入力の保護

元リポジトリを直接渡さず、複製 (`git archive` 展開または `clone`) を作って作業させる。

- 参照のみの依頼は複製を書き込み禁止 (`chmod -R a-w`) にする
- 修正依頼は `clone` の push 先を削除しておき、変更は clone 内のコミットとして受け取って採用分だけを元リポジトリへ取り込む
- 送信データは外部サービスへ渡るため、個人情報や業務情報を含むリポジトリは所有者の明示的な指示がある場合にのみ渡す
