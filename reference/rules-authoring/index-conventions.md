# 索引の規約と機械検査

## 参照知識の索引エントリ

`reference/`・`memory/` とその下のトピックディレクトリは、同ディレクトリの `_index.md` に本文 1 件につき 1 エントリを持つ。索引は 2 段あり、ロードのコストが異なるため書式も変える。

**常時ロードの索引** (`reference/_index.md`・`memory/_index.md`。統括が起動時に読む): 用途別の見出し (心得 / 成果物の書き方 / 設計パターン / 特定ツール 等) の下に、1 エントリ 1 行の要旨だけを置く。発火語の行は持たず、語を足すなら要旨の括弧内に 2〜3 語にとどめる。構造ではなく用途で引くため、トピックと単独ファイルを見出しで分けない。

```markdown
- [<slug>](<slug>.md または <topic>/_index.md) — 1 行要旨 (必要なら 2〜3 語)。
```

**トピックの索引** (`<topic>/_index.md`。必要時にだけ読む): 複数の本文からどれを開くかを決める段なので、要旨の次行に発火語 (その知識が要る場面で出てくる語) を並べる。2 行目に語が並んでいれば発火語と分かるため、ラベルは付けない。

```markdown
- [<slug>](<slug>.md) — 1 行要旨。
  そのトピックを読むべき場面で口に出る語, 別の語, エラーメッセージの一部
```

- 発火語にはドキュメントの見出し語ではなく、困りごとの語・エラー文字列・コマンド名など、現場で実際に出る語を並べる
- トピックの索引に手順や判断の本文を書かない。索引は指すだけにし、書きたい内容は本文へ移して 1 行で指す
- スクリプト・テンプレ・付属ファイルは載せない ([reference-layout](reference-layout.md))

## 本文と索引の 1:1 整合

本文 `<slug>.md` と `_index.md` のエントリは 1:1 に保つ。片方だけ触ると「本文はあるが辿れない」「リンク先が無い」状態になるため、**追加・削除・改名は両方を同じ変更で**行う。

本文が 1 枚で付属ファイル (図など) を持つトピックは、`_index.md` が本文を兼ねて索引のエントリを持たない ([reference-layout](reference-layout.md))。そのトピックに 2 枚目の本文を足す時は、同じ変更で本文を `<slug>.md` に移し、`_index.md` を索引にする。

## private 層の写し

privacy リポの本文は private のまま、**索引だけを public 側の `reference/_index.md` の「private 層」節に写す**。privacy 側の `reference/_index.md` を更新したら、同じ変更で public 側の写しも更新する。本文が別リポにあるため、リンクはフルパスで書く。

## 常時ロード rule のフェーズ別 index

`for-*/rules/_index.md` は rule をフェーズ (設計 / 実装 / コミット / CI / レビュー / 運用 / メタ) で引くための索引。rule を追加・削除・改名したら同じ変更でここも更新する。同じ rule が複数フェーズに載るのは正常なので、**多重所属なら全フェーズ分**を直す。

## `just lint-rules` が検査する項目

claude-rules-personal リポと各 overlay リポの `lint-rules` recipe が機械検査する (`just push` の依存で自動実行される)。

| 検査 | 結果 |
|---|---|
| `for-all/rules/` の wikilink が `for-me/rules/` を指す (overlay 越境で dead link 化) | FATAL (central のみ) |
| rule が `[[自分の slug]]` で自身を参照 | FATAL |
| `.draft-` が rules 配下に存在 | FATAL |
| wikilink が rule ファイル名 / skill ディレクトリ名 / `.lint-external-slugs` のどれにも解決できない | FATAL |
| 参照知識のディレクトリに `_index.md` が無い / 本文が索引に無い / 索引のリンク先が実在しない | FATAL |
| リポ内の `.md` に HTML コメント `<!--` がある (コードフェンス・インラインコード内は除く。`no-md-html-comments` rule) | FATAL |
| 5KB 超の rule | WARN (省コンテキストの検討材料) |
| 常時ロード rules の合計が予算超過 | WARN (central のみ) |

overlay リポの rule から central (claude-rules-personal) の rule を wikilink で参照する場合は、overlay の `.lint-external-slugs` に slug を足す。central の rule を増減したら overlay 側も更新する。

機械検査できない以下は目視で確認する。

- 参照知識・skill への参照を名前で書いているか (「reference の `<topic>/<slug>`」「`<name>` skill」)
- 未来予告・過去 narrative が混ざっていないか (`no-historical-noise` rule)
