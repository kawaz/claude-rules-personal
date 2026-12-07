# リリースフロー

## 禁則 (リリース成果物を持つプロジェクト)

kawaz リポでは **tag の作成と GitHub Release の作成は CI/CD の責務**であり、ローカルから手動で行わない。

- 人 (kawaz) もエージェント (Claude) も **`git tag` / `jj tag` を打たない**。
- **`gh release create` を手で実行しない** (workflow 自身が tag と Release を作る)。
- リリースは VERSION 系ファイルの bump と `main` への push だけで自動的に出る。
- workflow や push task の挙動が読み取れない場合は、本文の箇条書きで kawaz に確認し、黙って push しない。
- リリース不要なプロジェクトでは、`release.yml` が無いことをバグと判定せず、「リリースが完成しない」報告や push 後の release workflow 待ちもしない。

## 版番号の方針: publish しても 1.0 にしない

- 初版は `0.x.y` で出す。初回 publish はレジストリ上の名前確保が主目的であり、公開したからといって安定版を意味しない。
- `0.x` の間は後方互換性を考慮しない。方針を変えたら不要な API もファイルも躊躇なく削除し、削除した経緯をコードコメントなどに残さない (`no-historical-noise` rule)。
- `1.0` に上げるのは、互換性を守る段階に入ると kawaz が決めた時だけにする。

## 自動化の標準ループ

基準実装は `kawaz/bump-semver/.github/workflows/release.yml`。

```mermaid
flowchart TD
    A["変更完了後: just push (直 push は hook が誘導)"] --> B{"check-version-bumped"}
    B -- "未 bump" --> C["just bump-version (VERSION 等を更新して commit)"]
    C --> A
    B -- "bump 済み" --> D["main へ push"]
    D --> E["release workflow 起動 (on: push main + paths: VERSION 等)"]
    E --> F{"既存 tag より大きい semver か?"}
    F -- "いいえ" --> G["スキップ / 失敗終了"]
    F -- "はい" --> H["build -> gh release create vVERSION (tag も自動作成)"]
    H --> I["後段 job (Homebrew tap 更新など)"]
```

1. `git push` / `jj git push` の直叩きは hook ガードが捕まえ、リポの push task へ誘導する。
2. push task は deps で version check を実行し、プロダクトコード変更時に未 bump なら `bump-version` を促して止める。
3. `bump-version` task が `VERSION` (または `Cargo.toml` の `[package].version`、`package.json` の `$.version` 等) を更新して commit する。
4. `main` に push されると、VERSION ファイルの変更をトリガーに release workflow が起動する (`on: push: branches: [main]` + `paths: [VERSION]` など)。
5. workflow 内で「既存 tag より大きい semver か」を検証する。
6. 検証を通過したら build し、`gh release create "v${VERSION}"` を実行する (`gh release create` は tag が無ければ自動で作るため、workflow 自身が tag + GitHub Release を作成する)。
7. 後段 job (Homebrew tap 更新など) が release artifact を参照して配布を完了する。

## 初めて触るリポで確認する観点

新規リポやリリースフローを未確認のリポを触る時は、先に以下を読んで把握する。

1. `.github/workflows/*.yml` 全体 (特に release 系 workflow の `on:` 句)
2. タスクランナーの `push` task (`justfile` / `package.json` の scripts)
3. `bump-version` task の有無と、bump 対象の version file

## 標準型から外れたリポを見つけた時

`on: push: tags: ...` で**手動 tag push を待つ構成**を見つけたら、仕組み側のバグとして `kawaz/bump-semver` の `release.yml` をテンプレートに書き換える提案を出す。

- 書き換え中に Claude が `git tag` / `jj tag` / `gh release create` を手で打って穴埋めしない (自動化が完成するまでリリースを出さないのが筋。緊急時は kawaz に確認する)。
- 書き換え後は標準ループに乗るため、以降は VERSION bump と `main` push だけでリリースされる。
