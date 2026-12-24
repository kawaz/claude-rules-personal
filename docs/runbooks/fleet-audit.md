# Runbook: 全リポ横断の定期監査

- Last Updated: 2026-07-03

## 目的

全ローカルリポを横断し、単一リポの作業では気づきにくい **移行漏れ・参照不整合・未整理の残置** をまとめて検出する。

頻度目安は **週次〜隔週**。自動化は保守コストが見合わないため見送りとし（[fleet-audit 自動化の判断記録](../issue/archive/2026-07-03-fleet-audit-automation.md)）、本 runbook による手動運用を正とする。

## 前提

- `gh` CLI が個人用・業務用の両 owner で認証済みである（`GH_CONFIG_DIR` による面切替に注意）
- `rg` / `jj` / `just` / `bump-semver` が PATH 上にある

## 手順

1. **rules リポの lint**
   ```bash
   (cd ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main && just lint-rules)
   ```
   FATAL（越境リンク・自己参照・`.draft-` 配置・HTML コメント・索引不整合など）が出たら即座に修正する。5KB 超などの warning は常時ロード肥大の検討材料として推移を観察する。

2. **各リポ `docs/issue/` の鮮度と形式確認**
   ```bash
   # 一覧は各リポの docs/issue/INDEX.md を読む (local-issue plugin が生成する)
   for d in ~/.local/share/repos/github.com/kawaz/*/main; do
     ls "$d/docs/issue"/*.md >/dev/null 2>&1 && echo "$d に issue あり"
   done
   ```
   `INDEX.md` が無い、または frontmatter 形式が揃っていないリポは、そのリポで `local-issue` plugin が有効なセッションを起動して整備する。

3. **marketplace / `plugins.json` の参照整合**
   ```bash
   # 旧プラグイン名 (rename 前の名前) が残っていないか横断検索 (rg)
   rg -n '{旧プラグイン名の候補}' ~/.local/share/repos/github.com/kawaz/*/main/.claude-plugin/marketplace.json \
      ~/.local/share/repos/github.com/kawaz/claude-rules-personal/main/for-all/plugins.json
   ```
   バンドル配布か独立リポ配布かを区別し、marketplace 名・plugin 名が各リポの `.claude-plugin/plugin.json` の `name` と一致しているか確認する（違っていれば参照している側を `plugin.json` の `name` に合わせる）。

4. **`homebrew-tap` のローカルと GitHub の同期確認**
   ```bash
   (cd ~/.local/share/repos/github.com/kawaz/homebrew-tap/main && \
     git fetch origin && git status -sb && git log --oneline origin/HEAD..HEAD)
   ```
   ローカルに未 push の formula 変更が溜まっていないか、GitHub 側と差分がないか確認する。

5. **各リポの release workflow 型の確認（旧 tag-push 待ち型の検出）**
   ```bash
   # on: push: tags: を待つ旧型は仕組みのバグとして修正対象 (reference/justfile/release-pipeline.md)
   rg -l -A3 'on:\s*\n?.*push' ~/.local/share/repos/github.com/kawaz/*/main/.github/workflows/release.yml 2>/dev/null
   rg -n 'tags:' ~/.local/share/repos/github.com/kawaz/*/main/.github/workflows/*.yml 2>/dev/null
   ```
   `on: push: tags:` で手動 tag push を待つ構成を見つけたら、`bump-semver` の `release.yml` テンプレート（`VERSION` bump + `main` push で自動 release される標準構成）へ書き換えるよう提案する。

6. **未 push commit・未 describe working copy の残置検出**
   ```bash
   for d in ~/.local/share/repos/github.com/kawaz/*/main; do
     (cd "$d" && jj log -r '@ | remote_bookmarks()..@' --no-pager 2>/dev/null \
       | rg -q 'no description|remote_bookmarks' && echo "要確認: $d")
   done
   ```
   未 describe の working copy や未 push commit が残っていたら、内容を確認して commit（固定）するか破棄する。

7. **ローカルクローンと GitHub 実体の突合**
   ```bash
   # rename リダイレクトや archived を検出 (origin の実体と名前がズレていないか)
   for d in ~/.local/share/repos/github.com/kawaz/*/; do
     name=$(basename "$d")
     gh repo view "kawaz/$name" --json name,isArchived,nameWithOwner 2>/dev/null \
       | rg -q "\"name\":\"$name\"" || echo "要確認 (rename/archived/不在?): $name"
   done
   ```
   rename リダイレクトにより実体名が変わっているクローンや、archived 済みリポを洗い出す。該当リポは [repo-retirement.md](repo-retirement.md) に従って後始末する。

8. **open issue の偏在確認**
   ```bash
   for d in ~/.local/share/repos/github.com/kawaz/*/main; do
     n=$(ls "$d/docs/issue"/*.md 2>/dev/null | rg -v INDEX | wc -l | tr -d ' ')
     [ "${n:-0}" -gt 10 ] && echo "triage フラグ ($n 件): $d"
   done
   ```
   **10 件超** を目安に triage フラグを立て、溜まっているリポは close や知見の昇華で棚卸しする。

## 確認・失敗時の切り分け

| 症状 | 原因 | 対処 |
|---|---|---|
| `gh repo view` が全リポで空になる | `GH_CONFIG_DIR` の面がズレて認証先が異なる | 個人用・業務用の面を確認して再実行する |
| `lint-rules` が FATAL になる | rule や参照知識の構造規約違反 | 本 runbook ではなく該当 rule・参照ファイルを修正する |
| workflow の rg 検索が誤検出する | `on: push` に paths filter が付いた正常型を拾っている | `release.yml` を目視し、tag 待ちか `VERSION` 起動か判別する |

## 関連

- [repo-retirement.md](repo-retirement.md) — 引退リポの後始末手順（手順 7 の受け皿）
- [release-pipeline.md](../../reference/justfile/release-pipeline.md) — release workflow の標準型（手順 5）
- [push-workflow.md](../../for-me/rules/push-workflow.md) — 未 push 残置の扱い（手順 6）
