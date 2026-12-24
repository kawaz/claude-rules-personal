# ルール群の編集規約

rule・skill・参照知識 (`reference/` / `memory/` / privacy) を書く・移す・消すときの規約と手順。まず [classification](classification.md) で置き場を決め、書式は [index-conventions](index-conventions.md)、`reference/` 内の構成は [reference-layout](reference-layout.md)、既存のものを動かすなら [migration](migration.md) を読む。

- [classification](classification.md) — 常時ロード / skill / 参照知識の判定、3 層の書き先、本文の書き方、commit・push までの完結手順。
  rule を書く, skill を作る, どこに書く, 常時ロードが重い, skill か reference か, memory に書く, 知識を残す
- [reference-layout](reference-layout.md) — トピックの階層化、分割粒度、スクリプト・テンプレ・図・runbook の同梱、索引で引けない時の rg フォールバック。
  reference の構成, トピックを作る, 分割, scripts を同梱, templates, runbooks, 索引に載せない, 見つからない, rg で探す, 図を置く, assets, SVG
- [index-conventions](index-conventions.md) — 索引エントリの書式と発火語、本文と索引の 1:1 整合、private 層の写し、`just lint-rules` の検査項目。
  _index.md, 索引, 発火語, 索引漏れ, lint-rules, FATAL, dead wikilink, .lint-external-slugs
- [role-main-loading](role-main-loading.md) — 統括メインの 2 段ロードリスト、必読 / 必要時の 2 節構成、必要時から必読への昇格基準。
  ロードリスト, role-main, 必読, 必要時, 段 1, 段 2, 昇格, 読んでない
- [migration](migration.md) — rule / skill を `reference/` へ降ろす手順、参照の書き換えと skill 削除、配布経路と反映の差。
  reference へ移す, skill をやめる, 降ろす, plugin-release, 反映されない, 触ったついで移行
