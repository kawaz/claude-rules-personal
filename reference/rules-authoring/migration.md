# rule / skill を参照知識へ降ろす

分類 ([classification](classification.md)) で「常時ロードでない」「ユーザ起動でない」と判定したものを `reference/` へ移す手順。

## rule → reference

1. 降ろす範囲を決める。**行動制約 (禁則・自警・評価軸) は rule に残し**、手順・表・テンプレ・コマンド列を降ろす
2. `reference/<topic>/` を作り、使う場面ごとに分割して本文を書く (分割粒度は [reference-layout](reference-layout.md))
3. rule を「禁則」と「**その作業をする時は reference の `<topic>` を読む**」の 1 行に縮める。rule 側に残す禁則は、参照知識を読まずに踏むと事故るものだけにとどめる
4. 縮めた rule を他の rule が `[[…]]` で参照していないか確認する (節ごと消すと参照が宙に浮く)
5. `reference/<topic>/_index.md` とトップの `reference/_index.md` にエントリを足す。rule を消した場合は `for-*/rules/_index.md` からも消す ([index-conventions](index-conventions.md))

## skill → reference

1. `SKILL.md` の本文を `reference/<topic>/` へ分割して移す。name / description / allowed-tools は skill の起動用メタなので、**frontmatter は外す**
2. `scripts/` 等の付属ファイルはディレクトリごと同じトピックへ移し、索引には載せない ([reference-layout](reference-layout.md))
3. skill 名で参照している箇所を洗い出して書き換える:

   ```bash
   rg -n '<name>' <リポ>/for-*/rules <リポ>/skills <リポ>/reference
   ```

   「`<name>` skill」は「reference の `<topic>`」へ改める。**`[[<skill 名>]]` の wikilink は必ず名前参照に直す** (skill ディレクトリを消した時点で dead wikilink になり lint が FATAL になる)
4. **skill ディレクトリごと削除して `just plugin-release`** を通す。案内だけの `SKILL.md` は残さない (既存セッションは古い plugin スナップショットを見ているため案内に到達せず、新しいセッションは書き換え済みの rule や索引から reference を辿るため案内が効く場面が無い)
5. 他リポからの参照は影響範囲が異なるため、勝手に直さず所有者に報告する

## 配布の差 (どこまでやれば効くか)

| 配布物 | 経路 | 反映 |
|---|---|---|
| `for-*/rules/` | `just rules-setup` の symlink | 実体を直接読むので保存した時点で効く |
| `reference/` `memory/` | なし (絶対パスで Read) | 同上 |
| `skills/` `.claude-plugin/` | marketplace 経由の plugin | `just plugin-release` (bump → commit → push → update) が要る |

skill を編集しただけでは install 済みのスナップショットが古いままで効かない (version が同じだと `plugin update` も最新扱いで何もしない)。plugin 側の反映には Claude Code の再起動か `/reload-plugins` も必要。

**skill を削除する変更も plugin 配布物の変更**なので release を通す。rule と reference だけを触った変更に release は不要。

## 既存リポの移行

一括では動かさず、**触ったついでに**その 1 本だけ移す。未移行のものが混在している状態は正常であり、混在を理由に一括移行を始めない。
