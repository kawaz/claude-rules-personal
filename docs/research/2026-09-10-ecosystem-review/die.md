# エコシステムレビュー指摘 — die

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9)

875 行の単一ファイル（Zig）に unit test 67 本、bash の e2e テスト 799 行（133 の expect）を備え、CI は 3 OS マトリクスで Windows CRT の CRLF→LF 変換と Cygwin pty の TTY 判定まで実機で通している。DR 9 本で「option を撤廃した設計」「`-n` は cat 同等 / default はカーソルが崩れないだけ」「exit code を制御したい場面は別経路で書ける」と機能を足さない理由を明文化している。

4 言語（Go / MoonBit / Rust / Zig）を並行実装してレビューした上で Zig を選び、他を archive bookmark に残した過程が findings 7 本に記録されている。「小さい・断定的・予測可能」の見本であり、完成品として扱ってよい。指摘 3 件はいずれも軽微である。

## 指摘一覧

### D-1 ★1 `buildArgOutput` と `joinArgs` / `appendLfStr` の重複を解消する

- 指摘: 本番経路の `buildArgOutput`（固定長 `Buf`、alloc 無し）とテスト専用の `joinArgs` + `appendLfStr`（allocator 使用）で、同じ trim / sep / LF 補完ロジックが二重に書かれている。unit test 67 本のうち join 系 17 本と appendLf 系 10 本はテスト専用関数側を検証しており、本番経路の `buildArgOutput` は e2e からしか覆われていない。`.all` の in-place trim（`buf.ptr[k] = buf.ptr[start + k]`）は本番固有コードのため unit test の外にある。
- 修正案: `joinArgs` / `appendLfStr` を削除し、unit test を `buildArgOutput` に直接当てる。`Buf` は固定長なので allocator 不要でテストからそのまま使える。テスト側で `rest_args` の型（`[]const [:0]const u8`）を組む手間はあるが、`comptime` 文字列リテラルは sentinel 付きのため `&[_][:0]const u8{ "a", "b" }` で足りる。これにより本番経路の in-place trim が unit test に入り重複も消える。issue を起票せずそのまま修正してよい規模である。

### D-2 ★1 README の「exit code は常に 1」を DR-0009 に合わせる

- 指摘: `README-ja.md` の動作節が「exit code は **常に 1** (option / env で変更不可)」と言い切っているが、DR-0009 で `--help` / `--version`（明示の meta query）は exit 0 に改訂されている。`DESIGN-ja.md` は正しく書き分けており、README だけ v0.3.0 以前のまま残っている。
- 修正案: 「exit code は die 本来の動作では常に 1（変更不可）。`--help` / `--version` だけ exit 0」の 1 行に改める。英訳の `README.md` も同様に更新する。

### D-3 ★1 findings 7 本のうち言語比較系を `research/` へ移す

- 指摘: `docs/findings/2026-06-27-{language-comparison,review-go,review-mbt,review-rust,review-zig,optimisation-synthesis,final-recommendation}.md` は DR-0007 で決着した比較の一次資料であり、検証記録（findings）よりも判断材料（research）にあたる。`docs-layout` の区分では `research/` 向きで、`tty-detection-cross-os.md` だけが findings として残る形が自然である。
- 修正案: 7 本を `docs/research/` へ移し、DR-0007 からのリンクを追随させる。INDEX から辿れているため実害は無く、急がない。
