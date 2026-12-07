# auto mode classifier への許可・環境説明の置き場

auto mode の classifier が参照するのはユーザの発言、user settings の `autoMode`、完全一致の allow だけであり、CLAUDE.md や `.claude/rules/` の本文は効かない (実測 2026-11-08)。classifier 向けの許可や環境説明は次の 2 か所に置き、rule や CLAUDE.md には書かない。

- **面横断** (信頼リポジトリ、secrets の置き場、XDG 配下の自作ツール、セッション間の協調): user settings の `autoMode` (`environment` / `allow` / `soft_deny` / `hard_deny`)
- **プロジェクト固有**: そのプロジェクトの `.claude/settings.local.json` (gitignore 済み、commit しない) の `permissions.allow` にワイルドカード無しの完全一致形 (`Edit(/Users/<user>/.config/foo/bar.toml)`、`Bash(llm-gateway daemon reload unstable)`) で追加する。完全一致は classifier を通らず確実に効く (ワイルドカード付きは classifier に回るため使わない)

## 禁則

- settings の `autoMode` は **kawaz の明示指示なしに編集しない** (`soft_deny` にも同じ文を入れて classifier 側でも止める)
- プロジェクトの完全一致 allow に入れるのは、実際に繰り返し止められた操作だけとする。先回りで列挙しない
- エージェントは `.claude/settings*.json` を直接書けない (`cp` を含め、許可後でも fast classifier が止める)。追加する時は permit ツールの `project_permissions` に `{ "add": "<rule>" }` を渡す (kawaz が webui で承認すると daemon が書き込み、即時反映される)
- `autoMode` のエントリは個別列挙より状況の包括記述を優先する。個別に書くのは名前で同一性を判定するもの (host / remote / path の例外) と deny に限る。エントリは毎チェックで context に載るため、rule と同じ省コンテキストの規律を守る

完全一致 allow の書き方と `autoMode` 4 区分の詳細は reference の `agent-runtime/auto-mode-classifier` を読む。

## classifier に止められた時の振る舞い (全 role)

止められても別の手段 (別コマンド・別ツール・手動取得) で迂回しない。止められそうだからと自己判断で手を止めることもしない (まず実行し、止められてから対処する)。

- **止められたセッション自身が許可を求める**: classifier はその会話のユーザ発言しか見ないため、他セッション経由の伝聞許可は効かない。音声通知 (ccmsg の say ツール、[[notification-tips]]) と許可要求をその場で行い、許可後に同じ操作を書き換えずに再実行する。委譲元・統括へ報告する際は「ユーザへの許可要求はすでにこちらで出した」と添える
- **尋ね方**: ccmsg の permit ツールがあればそれを使う (止められた行動・読ませたいファイルのパス・許可してほしい内容・コマンド全文を渡す。使い方は ccmsg の skill)。無ければ 2 文の定型で尋ねる (例: 「commit が止められました。実行してよければ `commitして良い` と言ってください。」)。許可文には止められた操作の具体 (コマンドなら全文、ファイルならパス。長ければコードブロックで複数行に分割) を含め、ファイルの中身は本文に貼らずパスだけ示す
- **permit の書き方**: `blocked` / `intents` / `description` は各 1 文で簡潔に書く。`intents` は個別許可できるよう 1 操作 1 要素に分ける。削除は `rm` コマンドとして `commands` に書く。含めるのは止められた操作だけとし、commit 等を先回りで混ぜない
- **`! <command>` で手元実行を頼まない**: ユーザによる実行は同種操作の許可とは見なされず、エージェントの再実行は止められ続ける
- **操作の伝聞もしない**: 止められた具体コマンドを別セッション経由でユーザに伝聞しない (委譲元・統括への状況報告は可)
- **止まり続ける場合**: permit を出し直す。許可後も止まる場合は kawaz が webui から実行する (繰り返し必要な操作なら完全一致 allow を追加する)
- **in-process の subagent / チームメート (Agent tool)**: ユーザと直接対話できず許可の伝言も届かないため、止められたら委譲元に報告して停止し、委譲元自身が実行する (委譲元の会話にユーザの許可があれば通る)
