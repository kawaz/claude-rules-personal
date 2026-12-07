# push 後の workflow watch 運用

push の正規経路はリポの push task (`just push` 等) である。**push task の末尾で `ccmsg notify --self` を呼び、AI へ Monitor 起動を指示する形を標準とする**。通知は ccmsg の module がセッションの会話へ注入する (peer からの `send` と同じ封筒) ため、AI はその指示に従って `just watch` を Monitor で起動する。

```mermaid
sequenceDiagram
    participant AI as AI セッション
    participant Push as just push
    participant CC as ccmsg notify --self
    participant Mon as Monitor (just watch)
    participant GH as GitHub Actions

    AI->>Push: just push 実行
    Push->>GH: bump-semver vcs push
    Push->>CC: "Monitor で 'just watch' を起動して"
    CC-->>AI: 会話へ通知を注入
    AI->>Mon: Monitor(persistent=true) で just watch 起動
    Mon->>GH: watch-workflow.sh --sha SHA で監視
    GH-->>Mon: 全 check 完了 (release.yml 成功)
    Mon-->>AI: "[ACTION: just on-success-release]"
    AI->>AI: just on-success-release 実行 (tap pull + brew upgrade)
```

## `ccmsg notify --self` を標準にする理由

- `@echo "[hint] ..."` 経路では、AI が hint を読み飛ばしたり引数を勝手に改変したりする事故が起きやすい (`cache-warden` で実例を確認済み)。
- `ccmsg notify --self` なら自セッションの会話にテキストがそのまま届くため、AI は task 名をそのまま起動するだけで済み、誤解釈の余地がない。
- `sha`・`repo`・`on-success` などの watch 引数を `just watch` task 側へ集約できる。

## 基準実装 (`kawaz/bump-semver` の justfile)

```make
push: ci check-outdated-translations check-version-bumped
    bump-semver vcs push --branch "$(bump-semver vcs get default-branch)" --jj-bookmark-auto-advance
    ccmsg notify --self --text "Monitor で 'just watch' を起動して" 2>/dev/null || true

watch:
    watch-workflow.sh --sha $(bump-semver vcs get commit-id --rev "$(bump-semver vcs get default-branch)") --on-success release.yml 'just on-success-release' kawaz/bump-semver
```

`watch-workflow.sh` は kawaz の `gh-monitor` plugin が提供しており、plugin install 時の慣習で最新版の `scripts/` に PATH が通っている前提で呼ぶ。

### AI 側のアクション

1. push 後、会話に `Monitor で 'just watch' を起動して` が届いたら、**Monitor ツール** (`persistent=true`) で `just watch` を起動する。
2. `watch-workflow.sh` が CI / Release を SHA 固定で監視し、全 check が終了状態に到達すると自動で exit する。
3. `--on-success release.yml 'just on-success-release'` により `[ACTION:...]` イベントが発火したら、`just on-success-release` を実行する (Homebrew tap pull と `brew upgrade` で新バージョンを反映)。

## hint echo パターンが残っているリポ

`@echo "[hint] gh-monitor:watch-workflow --sha ..."` が残っているリポは、標準構成 (`ccmsg notify --self` + `just watch`) へ移行対象とする。見つけたら、その場で直すか issue を起票するか判断する。

## push task に notify も hint も無いリポ

AI が対象コミットの SHA を取得し、`gh-monitor:watch-workflow` skill を手動で起動する。**`gh run watch` や `gh run list` を直接叩かない**。

SHA の取得方法は VCS に応じて使い分ける。

- **git**: `git rev-parse HEAD`
- **jj**: `jj log -r 'heads((::@-) & (~empty() | merges()))' --no-graph -T commit_id`
  - `@` を除いた最新の固定コミットを取得する revset。`@-` 起点で未確定の working copy を除外し、`| merges()` で jj の空マージ ("merges without user modifications") を救済し、タイムスタンプではなくトポロジで選ぶため `heads()` を使う。
  - 素朴な `latest(::@ & ~empty())` はリモートに存在しない SHA を拾うことがあり、watch が no-match-timeout まで無駄に常駐する事故になる。

## 失敗時・workflow が起動しない時

- workflow が失敗したらその場で原因を調べて対処する。
- workflow が起動しない場合は理由を切り分ける (workflow ファイルの構文エラー、そもそも workflow を持たないリポ、`on: push` の `paths` フィルタに一致しない変更など)。
