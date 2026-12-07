# Homebrew Tap Deploy Key

`kawaz/<project>` から `kawaz/homebrew-tap` への自動 push を有効にするための deploy key 運用手順。

```mermaid
flowchart LR
    TMP["一時ディレクトリ (mktemp + trap で自動破棄)"] -- "秘密鍵を登録" --> FROM["kawaz/{project}: Secret HOMEBREW_TAP_DEPLOY_KEY"]
    TMP -- "公開鍵を write 権限付きで登録" --> TAP["kawaz/homebrew-tap: Deploy Key '{project} release'"]
    FROM -. "release.yml から push" .-> TAP
```

## 適用ケース

- 新規 kawaz リポの `release.yml` が `secrets.HOMEBREW_TAP_DEPLOY_KEY` を参照しているが secret 未設定。
- GitHub Actions の失敗ログに `Permission to kawaz/homebrew-tap.git denied to github-actions[bot]` が出ている。
- 初回リリース前の事前準備として deploy key の不在を検知した。

## 運用方針

- **FROM リポごとに独立した使い捨て deploy key を生成する** (1 鍵 = 1 FROM リポ)。
  - 漏洩時の影響範囲を最小化でき、tap 側でも `<project> release` のタイトルで一覧化されてローテーション単位が明確になる。
  - GitHub は同一公開鍵を別リポの deploy key として再登録できないため、共通鍵の使い回しは技術的にも成立しない。
- 鍵は `~/.ssh` 等に残さず、`mktemp` + `trap` で「生成 → 登録 → 破棄」を 1 セッション内で完結させる。
- deploy key のタイトルは `<project> release` で統一し、既存の `kawaz/homebrew-tap` 登録分と揃える。

## 実行前の承認

作業前に **kawaz へ 1 回だけ Yes/No を本文の箇条書きで確認**する (自由回答歓迎)。承認を得たら手順を中断せず最後まで実行する。

確認文例: 「`kawaz/<project>` 用の `HOMEBREW_TAP_DEPLOY_KEY` セットアップ (鍵生成 → secret 登録 → tap の deploy key 登録 → 失敗 run の rerun) を進めて良いですか？」

## 手順

```bash
PROJECT=<project-name>  # 例: bump-semver
TMPKEY=$(mktemp -d)
trap 'rm -rf "$TMPKEY"' EXIT

# 1. ed25519 鍵ペアを一時ディレクトリに生成
ssh-keygen -t ed25519 -N '' \
  -C "kawaz/$PROJECT -> kawaz/homebrew-tap deploy key" \
  -f "$TMPKEY/key"

# 2. 秘密鍵を FROM リポの secret に登録
gh secret set HOMEBREW_TAP_DEPLOY_KEY \
  --repo "kawaz/$PROJECT" \
  < "$TMPKEY/key"

# 3. 公開鍵を kawaz/homebrew-tap の deploy key に write 権限付きで登録
gh repo deploy-key add "$TMPKEY/key.pub" \
  --repo kawaz/homebrew-tap \
  --title "$PROJECT release" \
  --allow-write
# trap により TMPKEY は自動削除される
```

## 完了後の検証

直近で失敗した `release.yml` を再実行して監視する:

```bash
failed_run=$(gh run list --repo "kawaz/$PROJECT" \
  --workflow=release.yml --status=failure --limit 1 \
  --json databaseId -q '.[0].databaseId')
gh run rerun "$failed_run" --repo "kawaz/$PROJECT" --failed
gh run watch "$failed_run" --repo "kawaz/$PROJECT"
```

Formula の反映を確認する:

```bash
brew install kawaz/tap/$PROJECT && $PROJECT --version
```

## dotfiles 側の `brews` 登録 (`darwin-rebuild` での自動 uninstall 対策)

kawaz の macOS 環境では **nix-darwin** で brew formula を宣言的に管理している。`dotfiles/darwin/default.nix` の `brews = [...]` リストに載っていない formula は、**`darwin-rebuild switch` のたびに自動 uninstall される**。新しい kawaz リポを brew で配布開始したら、自環境に永続インストールするために dotfiles へ必ず登録する。

### 登録手順

1. `~/.dotfiles/darwin/default.nix` を開く。
2. `brews = [` 内の適切なグループ ("kawaz utilities" / "System tools" 等、既存の並びに合わせる) に `"kawaz/tap/<project>"` を 1 行追加する。
3. dotfiles を通常手順で commit・push し、`darwin-rebuild switch` を適用する。
4. 適用後、`brew list | grep <project>` で永続化を確認する。

既存例として、`dotfiles/darwin/default.nix` の `brews = [...]` には `kawaz/tap/authsock-filter`・`authsock-warden`・`bump-semver`・`hyoui`・`stable-which` が登録されている。新規追加もこれらに揃える。

### 登録忘れの徴候

- 手動で `brew install kawaz/tap/<project>` した後にしばらくして `command not found: <project>` になる (`darwin-rebuild switch` で uninstall された)。
- `just on-success-release` の `brew upgrade` が `Error: kawaz/tap/<project> not installed` で失敗する。

これらが起きたら dotfiles への登録忘れを疑う。

## ローテーション・廃止

通常は不要。鍵漏洩の懸念がある場合、または FROM リポ廃止時のみ以下で削除する:

```bash
# tap 側: title 一覧から id を確認して削除
gh repo deploy-key list --repo kawaz/homebrew-tap
gh repo deploy-key delete <id> --repo kawaz/homebrew-tap

# FROM リポ側
gh secret delete HOMEBREW_TAP_DEPLOY_KEY --repo "kawaz/$PROJECT"
```
