# `op run` で secret を環境変数へ注入する

環境変数に `op://...` 参照を書き、`op run` に実行時解決させる手順。人が対話的に実行するコマンド向けの方法であり、launchd や定期ジョブなど無人で読むツールの secret は macOS Keychain に置く ([keychain-secrets](keychain-secrets/_index.md))。

```bash
# .env に op:// 参照を書く
SOMEVAR=op://Vault/Item/field

# 1 段目 (確認): masking 有効のまま動作確認
op run --env-file=.env -- <command>

# 2 段目 (本実行で生値が必要なときのみ): --no-masking を付与
op run --no-masking --env-file=.env -- <command>
```

**アンチパターン**: `SOMEVAR=$(op read "op://...")` は `op` の masking フィルタを経由せず生値がシェル変数に入るため、AI コンテキスト・ログ・履歴へ露出する。必ず `op://` 参照を環境変数へ書いて `op run` 経由で渡す。

## 2 段階の確認と実行

1. **1 段目 (確認実行)**: `--no-masking` なしで実行する。子プロセスへは実値が渡る一方、stdout / stderr はマスクされるため AI が結果を読んでもコンテキストに値が乗らない。コマンド形式・認証経路・正常動作をここで確認する
2. **2 段目 (本実行)**: ログ・設定ファイル・パイプ経由の下流プロセス等へ生値自体を渡す必要がある場合のみ `--no-masking` を付ける。実行前にリダイレクト先やログ出力先を必ず確認する

通常は 1 段目で完結する。2 段目へ進む前に「本当に生値の出力が必要か」を確認する。

## 防御の限界

`op run` は解決後の値を子プロセスの環境変数へ設定するため、子プロセス稼働中は同一 UID の別プロセスから参照できる (`ps -Eww -p <pid>` で子の環境変数が取得可能。macOS 26.5.2、2026-11-27 実測)。masking が保護するのは `op run` が中継する stdout / stderr のみ。

対話実行の一時コマンドなら許容範囲だが、同一 UID の他プロセスから秘密を隔離すべき常駐 daemon や信頼境界となる helper へは `op run` を使わず、標準入力または対象プロセス専用 fd で渡す (reference の `macos-process-protection` の M6)。
