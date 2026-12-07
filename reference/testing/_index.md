# テストの参照知識

読む順: まず [why-we-test](why-we-test.md) (何のために書くか)、書くときは [test-coverage-checklist](test-coverage-checklist.md) (どの境界を引くか)、コメントは [test-as-spec-comments](test-as-spec-comments.md) (なぜをどう残すか)。落ちているテストに手を入れるなら [flaky-accountability](flaky-accountability.md)。テスト改変で green を作らない禁則そのものは `for-all/rules/test-integrity.md` が正本。

## 設計する

- [why-we-test](why-we-test.md) — 何のためにテストを書くか: 入出力の確認は最低ライン、境界を確定させる輪郭を描く作業、「なぜそうなるべきか」をテストの隣に残す。
  テストの目的, テストを書く意味, 何をテストするか, 回帰テスト, DR を見ろだけ, テストが落ちた時に直すのはどっちか
- [test-coverage-checklist](test-coverage-checklist.md) — RED 段階の網羅観点、観点 × 実行場所の表、書かない・削る判断、やりがちな失敗。
  テスト設計, TDD, RED, 境界値, 同値分割, デシジョンテーブル, 状態遷移テスト, カバレッジ, テストを削る
- [test-as-spec-comments](test-as-spec-comments.md) — テストを仕様書にするコメント様式、DR 参照の書き方、self-contained にする根拠。
  テストコメント, 動く仕様書, DR をテストに書く, テストだけで再現, 言語移植

## 失敗に対処する

- [flaky-accountability](flaky-accountability.md) — 偽 green の具体形、失敗時の手順、flaky 認定の 5 項目、timeout 延長の条件、`#[ignore]` 書式。
  テストが落ちる, flaky, たまに失敗する, 環境依存, timing 問題, timeout を伸ばす, ignore 化, 偽 green
