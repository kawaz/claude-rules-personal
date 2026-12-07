# Runbook: 外部 skill の手動セットアップ

## 目的

ベンダー製ツールに同梱される外部 skill を `$CLAUDE_CONFIG_DIR/skills/` に手動配置する手順をまとめる。

`scripts/rules.sh`（`just rules-setup`）は overlay リポ内の自作 skill（`for-*/skills/<slug>/`）を `$CLAUDE_CONFIG_DIR/skills/<repo>-<slug>` へ symlink 配備する。一方、ベンダー製ツール同梱の skill は、データ駆動の配備構成を崩さないため `scripts/rules.sh` にはハードコードせず、本 runbook で手動配置する。

## 前提

- 対象の `$CLAUDE_CONFIG_DIR` が決まっている（利用したい `$CLAUDE_CONFIG_DIR` ごとに 1 回ずつ実行する）
- 対象のベンダー製ツール（例: `@playwright/cli`）がインストールされ、PATH 上にある
- `readlink -f` が利用できる（macOS 標準の `readlink` で `-f` が使えない環境では coreutils の `greadlink -f` を使う）

## 手順: `playwright-cli`

`@playwright/cli` パッケージは `skills/playwright-cli/` を同梱している（`playwright-cli install --skills` が配置するものと同一）。コピーすると更新に追従できなくなるため、symlink で配置する。

```bash
mkdir -p "$CLAUDE_CONFIG_DIR/skills"

# @playwright/cli パッケージのディレクトリを導出 (パスのハードコードを避ける)
pkg_dir=$(dirname "$(readlink -f "$(command -v playwright-cli)")")

# $CLAUDE_CONFIG_DIR/skills/playwright-cli に symlink
ln -sfn "$pkg_dir/skills/playwright-cli" "$CLAUDE_CONFIG_DIR/skills/playwright-cli"
```

## 確認・注意点

- 配置確認: `ls -l "$CLAUDE_CONFIG_DIR/skills/playwright-cli"` でリンク先がパッケージ内の `skills/playwright-cli` を指していることを確認する。
- 自動追従: symlink のため、`@playwright/cli` をパッケージ更新すると skill も自動で最新化される。
- アンインストール時の掃除: `@playwright/cli` を削除してリンク切れ（dangling symlink）になっても、次回の `scripts/rules.sh setup` 実行時に `prune_dangling` が `$CLAUDE_CONFIG_DIR/skills/` 直下から自動で除去する。
- 命名の区別: skill 名はプレフィックス無しの `playwright-cli` とする。自作 skill の `<repo>-<slug>` 命名と分けることで、ベンダー製 skill であることが名前から判別できる。

## 補足: 外部 skill が増えた場合

管理対象の外部 skill が複数になった段階で、`scripts/rules.sh` をデータ駆動（`external-skills.json` 等）に拡張することを検討する。現状は対象が少ないため本 runbook の手動手順で運用する。
