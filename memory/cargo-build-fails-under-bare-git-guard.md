# 自前 `.git` の無い jj workspace で `cargo build` が bare ガードに当たって失敗する

`~/.local/share/repos/github.com/kawaz/.git` は上位探索を止めるための bare 形式のガードである。自前の `.git` を持たない旧方式の jj workspace (例: `workboard-personal/incubator`) で `cargo build` すると、cargo (1.99 実測) が上位探索でこのガードに当たり `did not expect repo at .../kawaz/.git to be bare` で fingerprint 計算に失敗する (`cargo new --vcs none` でも同じ)。

回避: ソース (`Cargo.toml` / `Cargo.lock` / `build.rs` / `src`) を `mktemp -d` へ複製してビルドし、成果物だけを使う。colocate 方式 (`main/` に自前 `.git` がある) のリポジトリでは起きない。
