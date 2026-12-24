# justfile 運用の参照知識

kawaz リポのタスクランナーは `justfile` を標準とする。用途に応じて以下の 3 つから開く。

- [recipes](recipes.md) — 標準 recipe の構成、push 順序と mutating lint、just 変数を避ける理由、push の各種 gate。
  justfile, just push, recipe, ensure-clean, check-version-bumped, bump-version, just 変数, worktree から push, on-default-branch
- [release-pipeline](release-pipeline.md) — tag / Release を手で作らない禁則、0.x の版番号方針、VERSION bump からの標準ループ、成果物の attestation。
  リリース, publish, 初版, 1.0, 0.x, 互換性, 破壊的変更, release.yml, gh release create, git tag, jj tag, リリースが出ない, tag が作られない, VERSION bump, attestation, actions/attest, gh attestation verify, SLSA, provenance, build.yml, immutable releases
- [push-watch](push-watch.md) — `ccmsg notify --self` からの Monitor 起動、SHA の取得方法、workflow が起動しない時の切り分け。
  just watch, Monitor で watch, watch-workflow.sh, push 後の監視, gh-monitor, on-success-release, workflow が起動しない
