# Runbook: リポ引退チェックリスト

- Last Updated: 2026-07-03

## 目的

リポを **後継リポで置き換えた**・**開発終了を決めた**・**rename した** ときの後始末を漏れなく行う。放置すると marketplace の旧参照残存、rename 後の化石ローカルクローン、廃止記録なしの不使用化などが再発するため、本チェックリストで一括処理する。

docs 先行で実装を断念したリポ（実装ゼロ）にも同じ手順を適用する。README に「着手せず廃止」と後継・代替を明記したうえで archive する。

## 前提

- `gh` CLI が対象リポの owner に対応するアカウントで認証済みである
- ローカルクローンは規約パス `${XDG_DATA_HOME:-$HOME/.local/share}/repos/{host}/{owner}/{repo}/` に配置されている

## 全体の流れ

archive 後はリポへ書き込めなくなるため、知見の移送と README 更新を先に済ませる。

```mermaid
flowchart LR
    A["1. 未 push・知見の確認と移送"] --> B["2. README に後継と理由を明記"]
    B --> C["3. GitHub で archive"]
    C --> D["4. 参照元の一括更新"]
    D --> E["5. ローカルクローンの整理"]
    E --> F["6. rename 時は設定ファイルの旧名更新"]
```

## 手順

1. **未 push commit・未整理 issue の確認と後継への移送**
   ```bash
   # 未 push の変更が残っていないか (jj / git)
   jj log -r 'remote_bookmarks()..@' 2>/dev/null || git log --branches --not --remotes --oneline
   # 未整理の local issue
   ls docs/issue/*.md 2>/dev/null
   ```
   後継リポで生きる知見（未解決 issue・DR・findings）は **archive する前に** 後継リポへ移送する。archive 後は対象リポへ書き込めない。

2. **README 冒頭に後継と理由を明記して push**
   - 記載例（`kawaz/authsock-filter` の README 冒頭）:
     `> **This project is no longer maintained. Successor: authsock-warden**`
   - 「なぜ引退するか」と「代替として何を使うか」を 1〜2 行で書き、旧リポに辿り着いた読者を即座に後継へ誘導する。

3. **GitHub で archive**
   ```bash
   gh repo archive {owner}/{repo}
   ```
   リポが read-only になり、以降の push や issue 作成が不可となって「現役」と誤認されなくなる。破壊操作ではなく、必要に応じていつでも `unarchive` できる。

4. **参照元の一括更新**
   ```bash
   # ローカルの全 kawaz リポを旧リポ名 / 旧プラグイン名で横断検索 (rg)
   rg -l '{旧リポ名}|{旧プラグイン名}' ~/.local/share/repos/github.com/kawaz/*/main
   ```
   主な更新対象:
   - `claude-rules-personal` の `for-all/plugins.json` にある marketplace / plugin 参照
   - 各 plugin リポの `.claude-plugin/marketplace.json`
   - `kawaz/homebrew-tap` の formula（旧 tap 名・URL）
   - 他リポの `docs/` や README 内の旧名言及

5. **ローカルクローンの整理**
   - 使わないと判断した時点で引退リポの作業ツリーを畳み、化石クローンを放置しない。
   - rename 済みなら旧名ディレクトリが残っていないか確認する。
     ```bash
     ls -d ~/.local/share/repos/github.com/kawaz/{旧リポ名} 2>/dev/null && echo "化石クローンあり"
     ```

6. **rename 時の追加更新（設定ファイル内の旧名参照）**
   - GitHub の rename は旧 URL を自動リダイレクトするが、ローカル設定や manifest 内の旧名は自動追従しない。
   - `.jj/repo/store` や `git remote -v` の origin URL、CI secrets の参照名、`homebrew-tap` の source URL を新名に揃える。

## 確認・失敗時の切り分け

| 症状 | 原因 | 対処 |
|---|---|---|
| archive 後に知見の移送漏れに気づいた | 手順 1 を飛ばして archive した | `gh repo unarchive` で一時解除し、移送後に再 archive する |
| 他リポの CI が旧プラグイン名で install 失敗する | 手順 4 の参照更新が漏れている | 旧名で全リポを rg で検索し直して更新する |
| brew 配布物で `command not found` が後から発生する | `homebrew-tap` や dotfiles に旧名が残っている | tap formula と dotfiles の brews リストを新名に更新する |

## 関連

- [fleet-audit.md](fleet-audit.md) — 引退漏れを定期検出する横断監査
- [dogfooding-feedback-upstream.md](../../for-me/rules/dogfooding-feedback-upstream.md) — 後継リポへの知見還元スタンス
