---
title: vcs-guide hook が colocate の恒久 workspace を旧方式と誤判定する
status: open
category: bug
created: 2026-09-30T09:46:48+09:00
last_read:
open_entered: 2026-09-30T09:46:48+09:00
wip_entered:
blocked_entered:
pending_entered:
discarded_entered:
resolved_entered:
discard_reason:
pending_reason:
close_reason:
blocked_by:
origin: workboard-personal
---

# vcs-guide hook が colocate の恒久 workspace を旧方式と誤判定する

## 概要

colocate 新標準の個人リポ（`{repo}/main/` + 恒久 workspace `{repo}/incubator/`）で `incubator/` を cwd にして `bump-semver vcs push --branch incubator` を実行したところ、PreToolUse の `vcs-guide` hook が「このリポは旧方式 (git bare + jj workspace) です」と誤案内した。同じリポの `main/` では正しく colocate と案内された。

## 背景 (観測 2026-09-30)

出力された案内文は hook の bare 分岐（135 行付近）のもので、`jj-bare-workspace-setup.md` と `jj-colocate-setup.md` の「移行（旧方式リポの入れ替え）」節を読んで colocate への移行を検討するよう促す内容だった。

## 一次資料

- `hooks/vcs-guide.sh:44-49` で `repo_root` を `git rev-parse --show-toplevel` で求め、`hooks/vcs-guide.sh:59-68` で `[ -d "$repo_root/.git" ] && [ -d "$repo_root/.jj" ]` なら colocate、`[ -e "$repo_root/.jj" ]` なら bare、それ以外は git-only と判定している。59〜60 行目のコメントは「secondary workspace では `.jj` が file のことがある」を bare 側の特性として想定している。
- 恒久 workspace `{repo}/<name>/` は `jj workspace add` で作成され `.jj` のみを持つ（`.git` は無い）ため、`repo_root=<name>/` の場合は 62 行目の条件を満たさず 64 行目の bare 分岐に落ちる（`repo_root` が `<name>/` になる点は `git rev-parse` の挙動依存のため裏取りが必要）。
- `reference/vcs/jj-colocate-setup.md` の「レイアウト」節では `<name>/`（`jj workspace add` で作る恒久 workspace）を colocate の正規レイアウトと定義し、「作業場所の使い分け（最重要）」節でも `main/` 内から `jj workspace add ../<name>` で作って中で `jj` を使う場所と定めている。すなわち正規レイアウトの作業場所が旧方式と誤判定されている。

## 要望

恒久 workspace を cwd にした場合も colocate として案内してほしい（`{repo}/main/.git` の有無や `jj workspace root` / `jj root` の結果を使うなど、判定方法の詳細は hook 側で判断する）。本 issue は問題提起のみのため、対象コードを読んで該当性を裏取りしてから修正採否を決める。

## 実機確認

上記観測 1 件（`incubator/` で誤案内、`main/` で正案内）。他リポの恒久 workspace でのマトリクス検証は未実施。

## 受け入れ条件

- [ ] hook 側のコードを読んで該当性を裏取りし、修正の採否を判断する
