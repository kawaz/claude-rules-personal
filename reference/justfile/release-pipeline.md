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

基準実装は `kawaz/bump-semver` の `.github/workflows/release.yml` (全体の流れと公開) と `.github/workflows/build.yml` (ビルドと attestation)。

```mermaid
flowchart TD
    A["変更完了後: just push (直 push は hook が誘導)"] --> B{"check-version-bumped"}
    B -- "未 bump" --> C["just bump-version (VERSION 等を更新して commit)"]
    C --> A
    B -- "bump 済み" --> D["main へ push"]
    D --> E["release workflow 起動 (on: push main + paths: VERSION 等)"]
    E --> F{"既存 tag より大きい semver か?"}
    F -- "いいえ" --> G["スキップ / 失敗終了"]
    F -- "はい" --> K["build.yml: ビルド -> .sha256 -> attestation"]
    K --> H["gh release create vVERSION (tag も自動作成)"]
    H --> I["後段 job (Homebrew tap 更新など)"]
```

1. `git push` / `jj git push` の直叩きは hook ガードが捕まえ、リポの push task へ誘導する。
2. push task は deps で version check を実行し、プロダクトコード変更時に未 bump なら `bump-version` を促して止める。
3. `bump-version` task が `VERSION` (または `Cargo.toml` の `[package].version`、`package.json` の `$.version` 等) を更新して commit する。
4. `main` に push されると、VERSION ファイルの変更をトリガーに release workflow が起動する (`on: push: branches: [main]` + `paths: [VERSION]` など)。
5. workflow 内で「既存 tag より大きい semver か」を検証する。
6. 検証を通過したら `build.yml` を呼んでビルドと attestation を済ませ、`gh release create "v${VERSION}"` を実行する (`gh release create` は tag が無ければ自動で作るため、workflow 自身が tag + GitHub Release を作成する)。
7. 後段 job (Homebrew tap 更新など) が release artifact を参照して配布を完了する。

## 成果物の attestation

GitHub Release でファイルを配るリポは、成果物に `actions/attest` で build provenance を付ける。どの commit からどの workflow がビルドしたかを、利用者が `gh attestation verify` で確かめられるようになる。証明するのはビルド元だけで、コードが安全かどうかは保証しない。

### 構成

- **`build.yml`** (`on: workflow_call`): ビルド job と `attest` job を持つ。`attest` job が成果物を集め、`.sha256` を作り、全部に attestation を付ける
- **`release.yml`**: `build.yml` を呼び、終わった成果物を `gh release create` に全部渡す

守れるのは SLSA Build Level 2 まで。reusable workflow への分離は Level 3 の構成だが、同じリポの 2 ファイルは同じ権限で書き換えられるので、形式としての意味しか無い。`build.yml` の冒頭にこの限界を書いておく (文面は基準実装を写す)。

### 決まり

- **`actions/attest@v4` を直接使う**: `actions/attest-build-provenance` は、これを呼ぶだけの wrapper
- **`gh release create` より前に付ける**: attestation を付けられなかった成果物を公開しない
- **同じファイルをレジストリにも出すなら、publish より前に付ける**: publish は取り消せないので、後に置くと attestation に失敗した版がレジストリにだけ出る
- **publish の job が元から `id-token: write` を持ち、同じ job でビルドする小さなリポは、`build.yml` に分けず `actions/attest` の step を足すだけでよい**: 分けても署名の権限を依存のコードから切り離せない (実例: `kawaz/ccmsg` の publish.yml)
- **配る形になってから付ける**: 署名・notarize・圧縮でファイルのハッシュが変わるため、全部終わった後のファイルを対象にする
- **権限は `attest` job だけで使う**: `contents: read`、`id-token: write`、`attestations: write`。呼び出し側の `release.yml` の job にも同じ 3 つを書く (呼ばれる側は、渡された権限を減らすことしかできない)
- **private リポでは飛ばす**: step に `if: ${{ !github.event.repository.private }}` を付ける。user 所有の private リポでは attestation を作れず、job ごと落ちる
- **公開した後に成果物を足さない**: `gh release create` は下書きに添付し終えてから公開するので、ファイルを全部渡せば immutable releases が有効でも通る。後から `gh release upload` する step は通らなくなる

### 既存のリポに入れる手順

1. `release.yml` のビルドの job を `build.yml` に移し、`attest` job を足す (基準実装から写し、ビルドの中身だけそのリポの物にする)
2. `actionlint` を通す
3. README のインストールの節に検証コマンドを書く。`--signer-workflow` は付けず `--repo` だけにする (署名元のファイルが変わっても同じコマンドで通る)
4. リリースの予定を待たずに push する。`build.yml` は version を上げた push でしか動かないので、動作は未確認だと issue に残す (壊れていても tag を作る前に止まる)
5. 次のリリースで、公開された成果物を全部検証して issue を閉じる

```bash
d=$(mktemp -d) && gh release download "v$V" -R "kawaz/$REPO" -D "$d"
for f in "$d"/*; do
  gh attestation verify "$f" --repo "kawaz/$REPO" \
    --signer-workflow "kawaz/$REPO/.github/workflows/build.yml" >/dev/null 2>&1 || echo "NG: $f"
done
```

Homebrew の formula がバイナリをそのまま置くリポでは、`brew upgrade` 後のファイルも同じコマンドで検証できる。

## 初めて触るリポで確認する観点

新規リポやリリースフローを未確認のリポを触る時は、先に以下を読んで把握する。

1. `.github/workflows/*.yml` 全体 (特に release 系 workflow の `on:` 句)
2. タスクランナーの `push` task (`justfile` / `package.json` の scripts)
3. `bump-version` task の有無と、bump 対象の version file

## 標準型から外れたリポを見つけた時

`on: push: tags: ...` で**手動 tag push を待つ構成**を見つけたら、仕組み側のバグとして `kawaz/bump-semver` の `release.yml` をテンプレートに書き換える提案を出す。

- 書き換え中に Claude が `git tag` / `jj tag` / `gh release create` を手で打って穴埋めしない (自動化が完成するまでリリースを出さないのが筋。緊急時は kawaz に確認する)。
- 書き換え後は標準ループに乗るため、以降は VERSION bump と `main` push だけでリリースされる。
