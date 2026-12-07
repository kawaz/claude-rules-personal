---
title: for-all/rules/_index.md の要旨に発火条件 (該当する時 / しない時) を書くと機械判定に使える
status: open
category: design
created: 2026-09-19T08:12:03+09:00
origin: sandbox-jev
---

# for-all/rules/_index.md の要旨に発火条件 (該当する時 / しない時) を書くと機械判定に使える

## 保留の理由

- kawaz 指示 (2026-09-23): 一旦保留。`sandbox-jev` の `docs-lint` を発展させて rules リポを再整理する方向性の検討結果に従属させる。

## 概要

`sandbox-jev` リポの実験で、rule の適用判定（fan-out）を `_index.md` の 1 行要旨だけで行うと誤検知・取りこぼしが出た。要旨を「発火語の羅列」から「発火条件 + 非発火条件」の形式へ書き換えると機械判定の精度が上がり、人間の想起にも効く見込みがある。

## 背景

`sandbox-jev` の実験 06（33 rule を noul で fan-out、criteria は `_index.md` の 1 行要旨をそのまま使用）で以下の問題が見つかった。

- 誤検知: `public-repo-contribution` が「public OSS」という語だけで 0.65 に誤反応した
- 取りこぼし: `sanitize-work-identifiers` が 0.59、`retreat-is-last-resort` が 0.19 に留まった

続く実験 07 で、5 本の rule のみ instructions に `fires_when` / `does_not_fire_when` を追加した結果は以下の通り。

- `sanitize-work-identifiers`: 0.59 → 0.94 に改善
- `retreat-is-last-resort`: 0.19 → 0.83 に改善
- `public-repo-contribution` の誤検知: 0.65 → 0.07 / 0.74 → 0.09 に解消

一方 `tooling-tips` は該当場面で改善（0.23 → 0.70）したものの、関係の薄い場面でも 0.46 → 0.62 / 0.37 → 0.59 と反応が広がった（`fires_when` の「`!` を含むコマンド」という条件が広すぎた疑い）。

変更していない残り 28 rule はほぼ値が動かず、criteria 変更の影響が局所的であることを確認した。

詳細は `sandbox-jev` リポの以下を参照。

- `docs/findings/2026-09-18-exp06-rule-fanout.md`
- `docs/findings/2026-09-19-exp07-rule-fanout-criteria.md`

## 提案

1. `_index.md` の各行を「発火語の羅列」から「発火条件 + 非発火条件」へ書き換える（人間の想起にも効く）
2. Jev による rule ロード判定（禁則系は常時ロード、判断系は fan-out で選別）の導入を検討する

担当: kawaz 裁定待ち。

## 受け入れ条件

- [ ] `fires_when` / `does_not_fire_when` 形式で書き換える rule の範囲が決まっている
- [ ] `tooling-tips` のような条件の過剰な広がりを防ぐ書き方の指針が決まっている
- [ ] Jev のロード判定方式（常時ロード vs fan-out 選別）の採否が決まっている
