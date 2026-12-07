# CLI の daemon / service サブコマンド体系

kawaz 製 CLI に共通の常駐プロセス向けサブコマンド体系。設定ファイルの場所を知らなくても、起動済み daemon の status 確認や再起動に到達できるようにする。オプションや `--help` の基本方針は [preferences](preferences.md) を参照。

この体系は kawaz 製の他プロダクトへ持ち帰る (バックポートする) 前提の標準である。各リポジトリの DESIGN や DR は独自に書き起こさず、ここを正本として参照し差分だけを書く。

```
<tool> — one instance per <unit>

USAGE
  <tool> <command> [subcommand] [options] [--] [args...]
  引数なし / --help はテキストの help。それ以外の出力は JSON または JSONL (エラーも JSON、stderr、exit≠0)
  子を持つレベルと必須引数のあるコマンドは、引数なしで help。省略可能な引数だけのコマンドは実行

COMMANDS
  daemon      instance (1 <unit>) のプロセス操作
  service     OS への常駐登録 (launchd / systemd --user)。監督者を登録する
  version     置いてある版と走っている版を並べる (--version は自分の版 1 行)
  ...         ツール固有のコマンド

<tool> daemon
  run [unit]                この unit の instance を foreground で起動する (unit の名前に既定値を持たせるかは案件が決める)
  supervise                 foreground の監督者: 登録された instance を子として run で起動し、落ちたら上げる
  add <unit>                登録する
  remove <unit>             登録を外す
  list                      → [{id, unit, running, pid}]
  start <unit> | --all      supervise に instance の起動を要求する
  stop <unit> | --all       supervise に停止を要求する (停止を待つ --wait や --force の追加は要件次第)
  restart <unit> | --all    stop → start
  status [<unit>] | --all   [{id, unit, running, pid, version, ...}]
  log [<unit>] | --all      instance のログ

  start / stop / restart / status は起動中の supervise に対する操作。supervise が未起動ならエラー終了。
  unit = 登録の単位で、案件ドメインが決める (dir / config ファイル / id など)。
  unit に `default` という名前を付けない (既定値を管理しているように見える)。既定値を持たせない案件では、unit を省いた run は help。
  reload (設定再読み込み、再起動なし) や graceful_upgrade など、要件に応じたサブコマンドの追加・削除はしてよい。

<tool> service
  register | unregister     監督者 (`<tool> daemon supervise`) を launchd / systemd に登録する
  start | stop              監督者の起動 / 停止
  status                    → {registered, running, pid, service: {launchd / systemd 側から取れる情報 (loaded, running, pid, last_exit など)}, instances: [...]}
  log [--follow]            監督者と OS 側のログ

OPTIONS (共通)
  --all         登録 instance 全部を対象にする
  --follow      log で追従する
  --help        そのレベルの help
```

## `daemon start` / `stop` と `service start` / `stop` の違い

どちらも起動・停止だが、動かす対象と書き換える状態が違う。

- **`daemon start` / `stop`**: 起動中の監督者への要求で、unit の desired state (`enabled`) を書き換える。プロセスを直接 spawn / kill するのは監督者であり、CLI は依頼するだけ。`stop` した unit は異常終了ではないため監督者は再起動しない。書き換えは登録簿に残るので、監督者や OS が再起動しても止まったままになる。OS への常駐登録には一切触れない。
- **`service start` / `stop`**: OS (launchd / systemd) に監督者 1 プロセスの起動・停止を依頼する。unit の `enabled` は書き換えないため、`service stop` → `service start` で監督者が戻ると `enabled` な unit はすべて上げ直される。`service register` / `unregister` はさらに外側で、OS に監督者を常駐させる登録自体を作る・消す。
- **`daemon run` / `supervise`**: foreground で自分自身がそのプロセスになる。OS 登録も監督者も介さない開発・障害切り分け用の入口。

| 操作 | 動かすもの | 書き換える状態 | OS 登録 |
|---|---|---|---|
| `daemon start` / `stop` | 監督者の子 (unit) | 登録簿の `enabled` | 触れない |
| `service start` / `stop` | 監督者 | なし (OS 側の起動状態のみ) | 使う (登録済みが前提) |
| `service register` / `unregister` | なし | OS 側の unit ファイル | 作る / 消す |

各コマンドの依頼先と書き換え対象は次の通り (図の `tool` は `<tool>`)。OS が守るのは監督者 1 プロセス、監督者が守るのは登録された unit 群。

![OS、監督者、unit の階層と、各サブコマンドが頼む相手と書き換えるもの](assets/daemon-supervise-layers.svg)

## `daemon supervise` を置く目的

- **OS 登録の契約をバイナリ更新から切り離す**: 監督者は OS に「`<tool> daemon supervise` を常駐させる」という 1 点だけを約束する。unit の実体や数が変わっても、tool のバイナリを入れ替えても契約は変わらないため、バージョンアップのたびに plist / unit ファイルを書き換えて `service register` し直す必要がない。
  - なお macOS の TCC 許可 (FDA 等) はこの契約だけでは保たれない。TCC は launchd から起きたプロセスの許可を、client (`.app` の Bundle ID か、symlink 解決後の実体パス) と許可時の署名 requirement の組で保持する (reference の `macos-signing/tcc-app-bundle`)。plist が変わらなくても、更新で実体パスが変わる (Homebrew の Cellar の版付きディレクトリなど。`/opt/homebrew/bin/<tool>` の symlink を登録しても実体で判定される) か、署名 requirement が変わる (ad-hoc 署名の作り直し) と許可は外れる。更新をまたいで許可を保つには、監督者を Bundle ID と designated requirement が変わらない `.app` に収めるか、後述の「署名済み launcher」を使う。
- **status とログのスコープを分離する**: `service` はサービスとしての面 (OS 登録の有無、監督者の起動状態、OS 側から取れる `last_exit` 等) に徹し、`daemon` は子である instance の生存と再起動だけを担う。見る対象が階層で分かれており OS の機能と重複しない。
- **障害時の単一入口にする**: 複数 daemon を launchd だけで扱うと、急いで見たい場面で「どの unit がどの plist か」の確認や launchd の使い方から始めざるを得ない。`<tool> daemon status` / `log` / `restart` で全 unit を一発で扱えるようにし、状態確認・ログ確認・再起動へ即到達できるようにすることが第一の目的。
- **「監督者は OS の KeepAlive の再発明」ではない**: 守る対象が違う。OS の KeepAlive が守るのは監督者 1 プロセス、監督者が守るのは登録された unit 群。片方を省くともう片方が無監督になるため、どちらも要る。

## `version` / `daemon status` / `service status` の出力

3 つは別の問いであり、答えられる相手も違う。**版は走っている本人**、**子の生死は監督者**、**OS 登録は unit ファイルと launchctl / systemctl** しか知らない。知らないことは `null` にし、推測しない。

規約として固定するのは**考え方** (何と何を並記するか、答えられる相手がいないときどう返すか、どの条件で再起動要否を判定するか) である。以下の field 名は形を示す例示であり、命名は各ツールで判断する。時刻は ISO 8601 文字列か秒単位の整数とし、単位を名前に埋める形 (`_ms` suffix 等) は採らない。

### `<tool> version`

「置いてある版」と「走っている版」を並べる。`--version` (テキスト 1 行) はこの CLI 自身の版だけを返す口として残し、2 つを並べるのは `version` サブコマンドが担う。

| field | 意味 |
|---|---|
| `cli` | 今叩いた CLI 自身の版 (`--version` と同じ) |
| `supervisor` | 監督者の `{running, on_disk, binary_path, restart_needed}`。OS に登録していなければ `null` (監督者という対象自体が無い) |
| `units[]` | unit ごとの `{unit, running, on_disk, binary_path, restart_needed}` |
| `running` | 走っているプロセス自身が答えた版 (今処理している版)。監督者が不在、またはその口を持たない版が走っていれば `null` (異常ではない) |
| `on_disk` | 登録されたバイナリに `--version` を聞いた版 (次に上がるときの版)。消えている・名乗りが違う場合は `null` |
| `binary_path` | `on_disk` を読んだファイル。同名バイナリが複数ある環境で入れ替え対象を特定するため、版と並べて出す |
| `restart_needed` | `running` と `on_disk` の**両方が分かって**食い違うときだけ `true`。片方が `null` なら比較不能なので `false` |

ディスク上のファイル内容から稼働版を推測する経路は持たない。メモリ上で動いている版はプロセス本人にしか答えられず、それが分からないなら 2 つを並べる意味が無い。

### `<tool> daemon status [<unit>] | --all`

監督者への問い合わせ。unit 1 行の形は次の通り:

| field | 意味 |
|---|---|
| `id` | 登録簿の並び順での番号 |
| `unit` | unit 名 |
| `enabled` | 居てほしいか (登録簿が持つ desired state)。`start` / `stop` が書き換える |
| `running` | 今いるか (監督者が子を抱えているか) |
| `pid` | 今の子の pid。不在なら省略 |
| `started_at` | 今の子が起きた時刻 (ISO 8601)。不在なら省略 |
| `version` | 走っている本人が答えた版。答えない版なら `null` |
| `restarts` | 監督者が起こし直した回数 |
| `last_exit` | 最後に終わったときの様子。一度も終わっていなければ省略 |

`enabled: true` かつ `running: false` で `restarts` が増え続けているなら、起動失敗で backoff に入っている状態であり、`last_exit` が理由を示す。この 3 つが揃っていないと「止めてあるのか、上がらないのか」を見分けられない。

**監督者が不在なら `status` はエラー終了する**。`supervisor_not_running` 相当の kind と、`daemon supervise` / `service start` を案内する `hint` を添えて非 0 で終わる。監督者を飛ばして子を直接見に行く経路は持たない (生死の判定経路が 2 つに分岐するため)。

**`daemon list` は登録面を見る命令なので、監督者不在でもエラーにしない**。登録簿から `{id, unit, enabled, config, binary_path}` を出し、監督者に聞けたときだけ `running` / `pid` を足す。聞けていない台を「動いている」とは書かない。

### `<tool> service status`

登録・OS から見た生死・抱えている台の 3 つを 1 つの応答に並べる。

| field | 意味 |
|---|---|
| `registered` | OS 側の unit ファイル (plist / systemd unit) が実在するか |
| `running` | **監督者の頼み口に届いたか**。OS が `loaded` と言っていても頼み口が開いていなければ依頼できないため、届いたかどうかを正とする |
| `pid` | OS 側が答えた監督者の pid。分からなければ `null` |
| `label` / `path` | OS 側の label と unit ファイルのパス (人が launchctl / systemctl を直接叩くときの手がかり) |
| `service` | OS 側から取れる情報の入れ物: `{loaded, running, pid, last_exit}`。OS に聞けなくても `{loaded: false, running: false}` を返し、登録の有無までは答える |
| `instances[]` | 監督者が抱えている台の要約 (`daemon status` の行と同じ形)。聞けなければ空配列 |

`registered` と `service.loaded` は別物 (ファイルがあるのに OS に載っていない状態がありうる) であり、`service.running` と top-level の `running` も別物 (OS から見て生きていても頼み口が開いていない状態がありうる)。同じ語を階層で分けているのは、この食い違い自体を見せるため。

## OS 登録の名前 (launchd label / systemd unit)

逆引き DNS 名は「その名前空間を自分が管理している」ことが前提。**所有を確かめた名前空間だけを使う**。既定は `com.github.kawaz.<repo>[.<sub>...]` (例: `com.github.kawaz.hyoui.web.supervise`)。

- GitHub アカウント `kawaz` の所有と常に一致するため所有確認が要らない。自前ドメインは更新切れや手放しで正当性を失いうるうえ、所有していないドメイン (例: `kawaz.com`) を名乗る誤りを招く。
- 先頭をリポジトリ名にする (`<repo>-<sub>` のような別名を作らない)。label からリポジトリへ辿れ、XDG の置き場 (`$XDG_*_HOME/<repo>/`) とも軸が揃う。
- systemd の user unit も同じ文字列に `.service` を付け、OS ごとに名前を分けない。
- 署名・notarization する成果物 (`.app` や署名済み launcher) の bundle id と署名 identifier も既定は同じ `com.github.kawaz.<repo>[.<sub>...]` にする。Developer ID 証明書の組織名と名前空間が違っても署名・notarize でき、Gatekeeper に通る (観測、2026-11-27: cache-warden の `.app` は bundle id と launchd label がともに `com.github.kawaz.cache-warden` で、`spctl -a -vvv -t exec` が `accepted` / `source=Notarized Developer ID`)。他人の証明書で署名する成果物は持ち主の規約に従う。
- 一度配った bundle id と identifier は変えない。TCC 許可、Keychain の ACL と access group は署名の requirement (identifier を含む) や App ID で照合するため、変えると利用者が許可を与え直す羽目になり、保存した秘密にも届かなくなる (reference の `macos-signing/tcc-app-bundle`、`macos-process-protection` の M4)。
- provisioning profile を使う (access group を名乗る等) なら、profile は App ID (Team の App ID prefix と bundle id の組) に結びつく (一次資料: TN3125 Inside Code Signing: Provisioning Profiles)。bundle id をその App ID として Developer アカウントに登録する。

## `service register` は場所を決める env を unit に固定し、変わったら止まる

daemon が socket / state / config の場所を環境変数 (`XDG_RUNTIME_DIR` / `XDG_STATE_HOME` / `XDG_CONFIG_HOME` / `HOME` / `<TOOL>_STATE_DIR` 等) から導く場合、**launchd / systemd --user から起きた daemon と、shell から起きた client (CLI・hook・sidecar) で環境変数が食い違う**罠がある。`XDG_RUNTIME_DIR` 等は `.zshrc` 等の shell rc で export されるのが普通で、launchd は継承しない (macOS には元々 `XDG_RUNTIME_DIR` が無い。reference の `app-file-placement`)。食い違うと両者が別のディレクトリを見て、互いに「相手がいない」と判断し、どちらのログにも理由が出ない。

- **`service register` は場所の導出に効く env を register 時の値で unit (plist の `EnvironmentVariables` / systemd の `Environment=`) に固定する**。値が無い変数は書かないことで「無い」状態も固定される (launchd は継承しないので書かなければ無い)。これにより daemon 起動ごとの揺れが消え、shell 側と同じ値で導出される。
- **re-register 時に既存 unit の値と今の env が違えば差分を示して止まり、`--force` で上書きする**。固定しただけでは「register した shell の env が前回と違う」を検知できず結局ずれる。他に気づく手段が無いため、止まる側に倒す。
- **client 側にも検知を持つ**。daemon が名乗る場所 (status 応答等) と client の導出結果を比べ、違えば警告する。片側だけの検知では「永久に届かない・理由不明」が残る。
- `PATH` も同じ仕組みで固定されるが、register を繰り返すと重複が積もりやすい (実測: ccmsg の plist で plugin cache の bin が数十回重複)。register 時に正規化する。

固定する変数の一覧は、そのツールのパス導出コード (`paths` 相当) が読む変数を正とし、unit 生成側に別リストを持たない。

## 署名済み launcher

ドメイン要件によっては launchd に登録する署名済み launcher を別途用意し、launcher は `<tool> daemon supervise` の起動と死活監視に徹する構成も検討する。バージョンアップ毎の FDA 再要求を回避するためであり、launcher が responsible process になることで子の TCC 判定も launcher の Bundle ID と署名 requirement で行われ、tool を更新しても許可を求め直されない (responsible process の仕組みからの推定、未観測)。tool 自体を Bundle ID と designated requirement が変わらない `.app` として配れるなら (reference の `macos-signing/tcc-app-bundle`)、launcher は不要。

launcher は自身に与えられた許可 (FDA 等) を起動した子へ引き継ぐ。起動する tool の実行ファイルを同一 uid が書き換えられる場所 (Homebrew の prefix、`PATH` の探索) から取ると、そこに置かれた任意のバイナリが FDA の下で動いてしまう。

- tool は `PATH` で探さず絶対パスで起動する。
- 起動前にファイルの署名を requirement で検査し、起動後の pid も同様に検査して一致しなければ止める (reference の `macos-process-protection` の M7 と同じ検査)。
- それでも同一 uid が配置先を書き換えられる限り、検査〜exec や起動〜検査の隙間で別コードが FDA の下で動きうる (推定、未観測)。tool を置く場所の書き込み権限も含めて設計する (M7 の「あわせて守ること」)。
