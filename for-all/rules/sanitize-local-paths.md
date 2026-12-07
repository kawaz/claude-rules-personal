# ローカルパスのサニタイズ

公開ファイル (コミット対象) にローカルのフルパスが含まれている場合、プロジェクトルートからの相対パスへ変換するか確認する。

## 例

- `/Users/kawaz/.dotfiles/local/share/repos/github.com/kawaz/project/src/foo.js` → `src/foo.js`
- `file:///Users/kawaz/.../project/benchmarks/test.js` → `benchmarks/test.js`

## 適用タイミング

- コミット前に公開ファイル内のパスを確認する
- cpuprofile・ログファイル・生成ファイルは特に注意する
