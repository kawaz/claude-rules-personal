# 開発版 (-dev) と公開版のリポ

新しいプロダクトは `<name>-dev` (private) で開発し、公開する物だけを `<name>` (public) へ写して出す。全プロジェクトで揃える形として、いくつかのリポで試しながら直していくため、リポごとに途中の形が残っていてよい。各リポの issue などに残るこれより前の裁定は、途中の形として判断材料の 1 つにし、ここに書いた形より優先しない。

- [repo-split](repo-split.md) — 開発版と公開版のリポの分け方、bundle ID と build の設定、署名、秘密と暗号。
  -dev を作る, 新しいプロダクト, bundle ID, com.github.kawaz.dev, identity.env, 開発版と公開版で識別子を分ける, Keychain の access group
- [publish-scope](publish-scope.md) — 公開する物の決め方、docs の `-private` の置き場、種別ごとの扱い、書き始める時点、PoC、リポごとに決めてよい事。
  公開してよいか, どこに置く, decisions-private, findings-private, runbooks-private, 公開しない文書を指している, PoC を出すか, AGENTS.md, CLAUDE.md
- [publish-tooling](publish-tooling.md) — 公開版へ写す・検査する道具の実物 (hyoui-dev) と流れ、検査の語のリストの置き場。
  公開版へ写す, 公開前の検査, 許可リスト, 検査が当たった, 語のリスト, 手元のホスト名が混ざった
