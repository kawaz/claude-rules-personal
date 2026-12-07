# エコシステムレビュー指摘 — stable-which

外部レビュー (2026-09-09〜10) のうち本リポジトリ向けの指摘をまとめた。温度感と共通指摘は [README.md](README.md) と [common.md](common.md) を参照。

優先度: ★3（次の作業で） / ★2（近いうちに） / ★1（気づいた時に）。「裁定待ち」は kawaz の判断が必要な項目。各項目は「指摘 → 修正案」の形式で記す。

## 単体評価 (9/9)

ライブラリ crate は依存ゼロで crates.io に公開済み、テスト 163 本。DR-016 の durability モデル（参照パスと realpath を別々に判定し、allow-list 方式で Unknown は安全側に倒す）が製品の核であり、その根拠が findings `binary-path-durability-matrix`（Homebrew / nix / mise / aqua / rye / claude / cursor-agent の実機調査）にある。

DR-003「安定性は不安定パターンの不在で判定」から DR-016「durable は肯定条件のみ」へと判定の向きを反転させた経緯が DR に残っている点も優れている。利用側 3 リポジトリ（`llm-gateway` の `executable.rs`、`hyoui` DR-0031、`cache-warden` DR-0019）が「判定は stable-which に任せる」方針で揃っており、dogfood から生まれたライブラリとして役割が定着している。7/9 以降更新が無いが完成に近いため問題ではなく、指摘はいずれも軽微である。

## 指摘一覧

### SW-1 ★1 CLI の引数パーサ

- 指摘: `stable-which-cli/src/main.rs` は 266 行の手書きパーサであり、issue `2026-06-13-cli-arg-separator`（`--` 未対応）が open のまま残っている。`--format` / `--policy` の値検証も文字列 match で行っている。
- 修正案: kuu が使える段階になったら、`kuu.mbt` ではなく Rust 側の薄い引数定義へ置き換える。それまでは `--` 対応だけ 10 行程度で追加して issue を閉じる。

### SW-2 ★1 docs の命名・形式の揺れ

- 指摘: DR ファイル名が `DR-001`（3 桁）なのに INDEX 冒頭には「`DR-NNNN`（4 桁連番）」とある。また issue のメタデータが `- Status: open` 形式（6/13 の 2 本）と YAML frontmatter 形式（6/28 の 1 本）で混在しており、6/13 の「docs-structure 標準への再構成」コミットで揃え切れていない。
- 修正案: DR 16 本を 4 桁連番へ改名し（リンク更新は INDEX と DESIGN のみ）、issue 2 本を YAML frontmatter に統一する。テンプレートに沿って揃えるだけの作業である。

### SW-3 ★1 実装コメントの未来予告

- 指摘: `durability.rs` の doc comment に「planned for 0.5.x. See `docs/issue/` for the tracking issue」が 2 箇所ある。これは `no-historical-noise` の未来予告にあたり、issue への参照だけで十分である。
- 修正案: 「Windows-native durable surfaces are not in the allow-list (issue: windows-durable-location)」のように改める。docs.rs に掲載される文面のため、版番号の予告は特に腐りやすい。

### SW-4 ★1 既知の限界を README に明記する

- 指摘: findings 5 で「shebang 埋め込み型の versioned 依存（rye の script エントリポイント等）はパス文字列だけでは検出不能」と確定しており、`durability.rs` の doc comment にも Known limitations が書かれているが、README には記載が無い。利用側が `durable` を「絶対に壊れない」と誤解するリスクがある。
- 修正案: README の Durability 節末尾に「判定はパス文字列ベースであり、shebang 内のバージョン付きパスやシム先の差し替えは検出しない」と 1 段落追記する。
