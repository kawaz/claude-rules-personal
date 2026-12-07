# `op run` の masking 挙動 (1Password CLI 2.34.1)

## 判明した事実

- **マスク解除フラグは `--no-masking`** である（`--reveal` ではなく、`--reveal` は `unknown flag` エラーになる）。
- **マスク対象は値そのもの**であり、フィールド種別（CONCEALED / STRING）に関係なく、inject されたすべての値が stdout / stderr で置換される。
- **子プロセス内では環境変数の値は実物**である（`sh` の `$VAR` 展開や `curl` 認証などは実値で動作する）。マスクは `op` が stdout / stderr を後処理して置換する方式である。
- 置換文字列は `<concealed by 1Password>`。
- **`$(op read "op://...")` 展開は masking を経由しない**ため、生値がシェル変数に入り Claude の context・log・history へ露出する経路になる。

## 実用的な示唆・ベストプラクティス

- 基本形は `op run --env-file=.env -- cmd` とする（`.env` に `op://...` 参照を記述）。
- **1 段目（デフォルト）**: 子プロセスは実値で動き、出力はマスクされるため AI が結果を読んでも値が context に乗らない。動作確認や認証経路の確認はこれで足りる。
- **2 段目（`--no-masking`）**: 値そのものが log・設定ファイル・子プロセスを跨ぐ pipe 等で必要な場合に限り、出力先（リダイレクト先）を確認したうえで使う。
- `$()` 展開は masking を素通しするため使わない。

## 検証の詳細

### 環境

- `op` CLI version: 2.34.1
- 検証日: 2026-06-17
- テスト vault: `sandbox`
- テスト item: `service-a`
  - `username` (STRING, 値: `"username"`)
  - `password` (CONCEALED, 値: `"password"`)

### 検証コマンドと結果

テスト用 `.env`:

```
TEST_USERNAME=op://sandbox/service-a/username
TEST_PASSWORD=op://sandbox/service-a/password
```

| ケース | コマンド | `TEST_USERNAME` 出力 | `TEST_PASSWORD` 出力 |
|---|---|---|---|
| A: デフォルト + `sh -c echo` | `op run --env-file=.env -- sh -c 'echo $TEST_USERNAME; echo $TEST_PASSWORD'` | `<concealed by 1Password>` | `<concealed by 1Password>` |
| B: `--no-masking` + `sh -c echo` | `op run --no-masking --env-file=.env -- sh -c '...'` | `username` | `password` |
| C: デフォルト + `printenv`（ヘルプ例の形） | `op run --env-file=.env -- printenv TEST_USERNAME TEST_PASSWORD` | `<concealed by 1Password>` | `<concealed by 1Password>` |
| D: `--reveal` 指定 | `op run --reveal --env-file=.env -- env` | （実行不可） | （実行不可）— `unknown flag: --reveal` |

### 考察

- ケース A vs C: コマンドが `sh` / `printenv` のどちらでも masking が効くため、子プロセスの種別ではなく `op` の stdout / stderr 後処理で置換している。
- ケース A vs B: `--no-masking` で STRING (`username`) も生値が出るため、「CONCEALED フィールドのみマスクされ STRING はそのまま」という理解は誤りであり、全 inject 値がマスク対象である。
- ケース D: `--reveal` は 1Password 8.x の文書や過去バージョンで見かける名称かもしれないが、`op` CLI 2.34.1 のヘルプ例では一貫して `--no-masking` が使われている。

### 影響範囲

- 本検証は `op` 2.34.1 単一バージョンのみであり、複数バージョンでの再検証は未実施（サンプル数原則 N=1）。`--reveal` が別バージョンで alias として残っている可能性は未確認。
- 検証コマンドは `sh -c echo` と `printenv` の 2 種類のみ。複雑な pipe・process substitution・`tee` 経由での masking 挙動は別途検証が必要。

## 関連

- `[[secret-hygiene]]` — 本 finding を運用ルール化したもの
- `[[empirical-verification]]` — N=1 で結論化しない原則（本 finding も N=1 のため、別バージョン・別コマンドでの追試余地あり）
