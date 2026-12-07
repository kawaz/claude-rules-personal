---
name: commit-push-scope-by-repo-kind
description: リポジトリ種別ごとの commit / push 許可範囲 (rules・privacy は push 可、プロダクトは原則 docs の commit まで)
metadata:
  type: feedback
---

kawaz の裁定 (2026-09-19):

- **rules 系 (`claude-rules-*`)・privacy 系リポジトリ**: commit も push も行ってよい (リリース概念がなく、配備は `just setup` で手元に反映するだけのため副作用がない)
- **プロダクト系リポジトリ**: ドキュメント系の変更なら commit まで行ってよい。push はそのリポジトリに他の未 push commit (コード変更等) が無い場合のみ可とし、他にある場合は次の push に相乗りさせる (push が CI・release workflow・tag 作成の引き金になりうるため)

適用: 他リポジトリへの issue 起票・sanitize・docs 修正はパス指定の local commit で止め、push 可否は `QUESTIONS.md` へ載せず `jj log -r 'main & ~remote_bookmarks()'` で自分の commit 以外の未 push 有無を見て判断する。「止まる理由がなければ作業系は進める」という一般則より、この種別ごとの線引きを優先する。
