# アプリのファイル置き場

新しいファイルを書き出すコードを書く前に、そのファイルがどのカテゴリに属するかを決める。カテゴリの定義と環境変数の既定値は XDG Base Directory Specification v0.8 (2021-05) に従う。なお、リポジトリ内の `docs/` 配置は reference の `docs-authoring/docs-layout` を参照し、ここでは実行時にアプリが読み書きするファイルを扱う。

## 5 カテゴリの判断軸

```mermaid
flowchart TD
    Q1["人が手で編集する宣言的な設定か?"]
    Q2["消えても再生成でき、いつ消されても正しく動き、再構築コストも許容できるか?"]
    Q3["ログインセッションに寿命が縛られる file object (socket・pid・lock 等) か?"]
    Q4["失うと取り返せないユーザ資産か?"]
    C["config (XDG_CONFIG_HOME)"]
    CA["cache (XDG_CACHE_HOME)"]
    R["runtime (XDG_RUNTIME_DIR / 代替、無ければ state)"]
    D["data (XDG_DATA_HOME)"]
    S["state (XDG_STATE_HOME)"]

    Q1 -->|はい| C
    Q1 -->|いいえ| Q3
    Q3 -->|はい| R
    Q3 -->|いいえ| Q2
    Q2 -->|はい| CA
    Q2 -->|いいえ| Q4
    Q4 -->|はい| D
    Q4 -->|いいえ| S
```

| カテゴリ | 環境変数 (既定値) | 判断軸 | 例 |
|---|---|---|---|
| config | `XDG_CONFIG_HOME` (`~/.config`) | **人が手で編集する宣言的な設定**。アプリが勝手に書き換えないもの | `config.json`, 許可 origin リスト, プロファイル定義 |
| data | `XDG_DATA_HOME` (`~/.local/share`) | **失うと取り返せない**ユーザ資産。再生成不能 | 蓄積ログ本体, ユーザが作った文書, エクスポート/dump 出力 |
| state | `XDG_STATE_HOME` (`~/.local/state`) | 再起動をまたいで**残ってほしいが、失っても不便なだけ**。data ほど重要でも可搬でもない | 実行ログ, コマンド履歴, 最近使ったもの, 前回のウィンドウ配置, undo 履歴, pid/lock/sock |
| cache | `XDG_CACHE_HOME` (`~/.cache`) | **消えても再生成できる**。いつ消されても正しく動く必要がある | ダウンロード済みアーティファクト, 変換結果, index |
| runtime | `XDG_RUNTIME_DIR` (既定値なし) | **ログインセッションに寿命が縛られる** file object | Unix socket, named pipe, pid/lock |

spec 原文の要点:

- state の例として spec 自身が挙げるのは "actions history (logs, history, recently used files, …)" と "current state of the application that can be reused on a restart (view, layout, open files, undo history, …)"。**ログと履歴は state** が公式の線引き。
- cache は "user-specific non-essential data files"。**non-essential** が判定語になる。
- 検索パス系 (`XDG_DATA_DIRS` 既定 `/usr/local/share/:/usr/share/`、`XDG_CONFIG_DIRS` 既定 `/etc/xdg`) は、システム側にも同名の設定・データが置かれうるアプリだけで使う。単一ユーザ向け CLI では通常不要。先頭が最優先で、`XDG_CONFIG_HOME` は `XDG_CONFIG_DIRS` の全てに優先する。
- **これらの環境変数に入る値は絶対パス必須**。相対パスなら無効として無視し、既定値にフォールバックする (`${XDG_STATE_HOME}` 等を無検証で使わない)。

## フォールバックは 3 段で書く

```
${APP_X_DIR:-${XDG_X_HOME:-$HOME/デフォルト}/appname}
```

1. **アプリ個別 env** (`CCMSG_STATE_DIR` 等) — テストや一時的な隔離で丸ごと差し替える直接指定。指定パスをそのまま使い、`appname` は足さない。
2. **XDG env** — 指定があればその下に `appname/` を掘る。
3. **spec 既定値** — `$HOME/.config` 等。

実例 (`kawaz/ccmsg` の `packages/protocol/src/paths.ts`):

```ts
export function resolveStateDir(env = process.env): string {
  if (env.CCMSG_STATE_DIR) return env.CCMSG_STATE_DIR;
  const base = env.XDG_STATE_HOME || path.join(os.homedir(), ".local", "state");
  return path.join(base, "ccmsg");
}
```

同型の `resolveConfigDir` / `resolveDataDir` を並べ、`resolvePaths()` で個々のファイル名まで解決して返す。**パス組み立てをアプリ全体で 1 箇所に集約する**のが要点で、各所で `path.join` を書くと必ずズレる。ファイルごとに「なぜこのカテゴリか」を型のコメントへ 1〜2 行残す。

## macOS の runtime: `XDG_RUNTIME_DIR` は無い

環境変数からパスを導く daemon を launchd / systemd に登録すると、shell と daemon で環境変数が食い違う罠がある。対処は reference の `cli-design/daemon-subcommands` の「`service register` は場所を決める env を unit に固定し、変わったら止まる」を参照。

実測 (macOS 26.5.2, 2026-11-27): `XDG_RUNTIME_DIR` は**未設定**。systemd の pam モジュールが設定する変数なので、Linux 以外では期待できない。spec も「未設定なら同等の代替ディレクトリを使い warning を出せ」としか定めていないため、代替は自前で決める。

**代替: `${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/{appname}-{uid}`**

```sh
runtime_base="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
runtime_dir="$runtime_base/myapp-$(id -u)"
mkdir -p "$runtime_dir" && chmod 700 "$runtime_dir"
```

根拠 (同環境で実測):

- macOS の `TMPDIR` は **per-user** (`confstr(_CS_DARWIN_USER_TEMP_DIR)` 由来で、`getconf DARWIN_USER_TEMP_DIR` でも同値が取れる)。実測値 `/var/folders/dh/.../T/` は `ls -ld` で `drwx------` の 0700 自分専用であり、macOS では `TMPDIR` 自体が `XDG_RUNTIME_DIR` の要件をほぼ満たす。
- **`-{uid}` を付ける理由**: `TMPDIR` が per-user でない環境 (Linux の `/tmp`、コンテナ、`TMPDIR` 未設定時の `/tmp`) では全ユーザ共有になる。uid 込みの名前にしておけば、他ユーザが先に `myapp/` を作って居座る乗っ取りを防げる。ユーザ名ではなく **uid** を使うのは、ユーザ名にパス不正文字が入りうるため。
- **`chmod 700` は自分で行う** (spec: "Its Unix access mode MUST be 0700")。親ディレクトリが 0700 でも当てにしない。
- spec は「reboot や完全ログアウトで消えて**よい**」と定めている。runtime に置くのは**消えても再取得できるもの限定** (socket, pid, lock) で、再起動後も必要な情報は state に置く。

### Unix socket のパス長制限

`sun_path` の上限は macOS で **104 bytes** (`sys/un.h` で実測)、Linux で 108 bytes。macOS の `TMPDIR` は `/var/folders/xx/<28文字>/T/` と長いため、`$TMPDIR/myapp-501/daemon.sock` で上限に迫る。長いパスのまま bind / connect する手順は reference の `unix-socket-path` を参照。

## 迷いやすい判例

| 対象 | 置き場 | 理由 |
|---|---|---|
| `config.json` (人が編集) | config | 宣言的設定。**アプリが起動時に自動生成して書き戻すもの**でも、人が編集する前提なら config |
| 許可リスト・プロファイル定義 | config | 同上。消えたらユーザが書き直す性質 |
| API token / 認証情報 | 専用扱い | 平文で config に置かない。macOS のキーチェーンでも、`security` コマンドで入れた項目は 0600 のファイルと同じく同一 uid の任意プロセスから読める (reference の `keychain-secrets`)。読み手を自コードに絞るなら reference の `macos-process-protection` の M4。絞れないなら、漏れても損失の狭い権限の token だけを置く。やむなくファイルにするなら 0600 で state か専用ディレクトリ |
| Unix socket / pid / lock | runtime (無ければ state) | セッション寿命。**state に置く判断も可** (ccmsg は単一マシン常駐 daemon で TMPDIR 掃除による消失を避けるため、`daemon.sock`/`pid`/`lock` を state に置いている。どちらを選んでもよいが理由をコメントに残す) |
| 実行ログ (`daemon.log`) | state | spec が "logs" を state の例に明記 |
| コマンド履歴 | state | 同上 ("history") |
| 蓄積されるメッセージ・ルーム等の本体 | data | 失うとユーザの情報が消える |
| `dump` / `export` の出力 | data | パスを人に渡して後で読み返す前提で、失ってはいけない |
| 前回接続していたセッション一覧 | state | 再起動をまたぐ必要はあるが、失っても不便なだけ ("recently used" と同カテゴリ) |
| ダウンロードキャッシュ・変換結果 | cache | 消えても再生成可 |
| DB / index (再構築に数時間) | data か cache | **再構築可能でもコストが許容できないなら data**。「消されても正しく動く」だけでは cache の条件を満たさない |

**代表的な誤配置**: `config.json` を data に置く。「アプリが JSON を書き込んでいる」ことを根拠に data と判断してしまう罠 (実例: ccmsg で config へ移設して解消)。判断軸は書き込みの有無ではなく、**誰が書き換える前提か**である。

## 置き場を変えるとき (移行)

パスを変えたら、旧パスからの自動移行を入れる。定石は次の 4 点:

1. 解決した新パスに対象が**無く**、旧パスに**ある**ときだけ発動する。
2. `rename(2)` で移動を試み、cross-device なら copy + unlink にフォールバックする。
3. 移動した事実を 1 行 stderr に出す (黙って動かすとユーザが探せなくなる)。
4. cache カテゴリは移行しない (再生成させる方が安い)。

移行コードは発動条件を満たさなければ何もしないため恒久的に残して構わない。ただし毎起動の同期 I/O を避けるため、新パスが既に存在する場合の early return を先に置く。
