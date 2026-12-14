# 開発版 (-dev) と公開版のリポジトリ

新規プロダクトは `<name>-dev` (private) で開発し、公開対象だけを `<name>` (public) へ反映して公開する。全プロジェクト共通の標準形として複数リポジトリで試行しながら洗練しているため、各リポジトリに過渡期の構成が残っていてよい。各リポジトリの issue 等に残る過去の裁定は判断材料にとどめ、本トピックの記載を優先する。

- [repo-split](repo-split.md) — 開発版と公開版のリポジトリ分割、識別子とビルド設定の分離、署名、秘密情報と暗号。
  -dev を作る, 新しいプロダクト, bundle ID, com.github.kawaz.dev, identity.env, 開発版と公開版で識別子を分ける, Keychain の access group
- [publish-scope](publish-scope.md) — 公開対象の範囲と基本原則、`docs/` の `-private` 配置、種別ごとの扱い、書き分け開始時期、PoC、リポジトリごとの裁量。
  公開してよいか, どこに置く, decisions-private, findings-private, runbooks-private, 公開しない文書を指している, 非公開文書を参照, PoC を出すか, AGENTS.md, CLAUDE.md
- [publish-tooling](publish-tooling.md) — 公開版への反映・公開前検査ツールの実体 (`hyoui-dev`) と手順、自動検査の検出対象、検出語リストの運用。
  公開版へ反映, 公開版へ写す, 公開前の検査, 許可リスト, 検査が当たった, 検出語リスト, 語のリスト, ホスト名が混ざった
