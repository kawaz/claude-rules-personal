# 裁定・確認待ち一覧（ユーザ用）

## 運用規約

<details>
<summary>ゼロコンテキストエージェント向け（本セクションは消さない）</summary>

- 裁定・確認待ち項目は「1 項目 = 1 ラベル = 1 セクション」で記載する
- ラベル形式は `XX-Q1` とする（`XX` は 2〜3 文字でバッチやセッション内で一意、`Qn` 単独の使い回しは禁止、長期一意性は不要）
- 依頼時は「👺XX-Q1 の裁定お願いします」と書く（参照用途ではラベルに `👺` を付けない。誤検出がユーザのハイライトや通知を汚すため）
- チャット提示と同一ターンで本ファイルに記録し、path 指定で commit する（push はリリース窓に同乗）
- 裁定が下りたら該当セクションを即削除し、内容は正規の記録先（DR / issue / journal / `close_reason`）へ反映する。本ファイルには常に「現在待ち」だけを残す
- 参照リンクは `[]()` で示す（リポ内は相対パス、リポ外はフルパス）
- 初版の質問・依頼は長文にしない（ユーザが説明を求めたら本ファイルに追記し、チャットで `👺` ラベル付きで再依頼する）
- **選択肢・確認項目は `- [ ] a: …` 形式（チェックボックス + ラベル）で書く**。Q / C で記法を分けない。回答はチェックを付ける形でも `XX-Q1a` と返す形でもよい（複数まとめてチェックして一言で返す運用を想定）
- **選択肢のラベルは半角の英小文字と数字だけを使う**。`a`, `b`, `c` … と振り、掘り下げる時は親ラベルにハイフンで子を付け、英字と数字を交互に使う（例: `a1` の子は `a1-a`, `a1-b`, `a1-c`、`a1-b` の子は `a1b-1`, `a1b-2`, `a1b-3`）。`α` `β` `γ` や丸数字など入力しにくい文字は使わない

</details>

## 裁定待ち

出所はすべて [ecosystem-review-2026-09](issue/2026-09-10-ecosystem-review-2026-09.md) の「kawaz 裁定待ち群」。

### ER-Q2: 常時ロード rule（`for-all` / `for-me` の `rules/*.md`）を削除する基準を設けるか (R-13)

外部レビューの指摘 R-13。`rules-authoring` には rule を追加・`reference/` へ降格する手順はあるが、使われなくなった rule を削除する基準が無い。特定の rule ではなく rule 全般の棚卸し方針を決める。

- [ ] a: 設けない（従来通り、触ったついでに気づいたら削除する）
- [ ] b: 設ける（「N か月間、該当場面での発火が無い rule は削除候補」の N と棚卸し周期を kawaz が決める）

### ER-Q4: rule 本文の節構成の最小型（禁則 / 対極 / reference 誘導）を定めるか (R-15)

ER-Q3 は `a`（`根拠:` 行は必須化しない）で裁定済みのため、型に根拠は含めない。

- [ ] a: 定めない
- [ ] b: 定める（禁則 / 対極 / reference 誘導の 3 節を `rules-authoring` に記載する）

## 確認待ち

### AS-C1: Apple のサイトで用意してほしい物 (公開用の証明書、API キー、identifier と profile)

署名と notarize を使うリポを洗い出した結果、今足りない物の全部。背景と、後で要る物は [issue](issue/2026-12-17-apple-signing-dev-release-split.md)。サイトでは 1 → 3 → 4 の順に進める (4 は 1 の証明書を選ぶため)。2 は別のサイトなので、いつでもよい。

**1. 公開用の証明書** (Certificates の「+」→ Software の Developer ID → 中間の CA を聞かれたら `G2 Sub-CA (Xcode 11.4.1 or later)`。手順は Apple の [help](https://developer.apple.com/help/account/certificates/create-developer-id-certificates))

| | 種類 | アップロードする CSR |
|---|---|---|
| a | Developer ID Application | `~/.local/share/repos/github.com/kawaz/zuninput-dev/main/tmp.local/78f13f44-8e76-468d-b5b4-fe3fcb2bfbf6/release-csr/release-application.csr` |
| b | Developer ID Installer | 同じディレクトリの `release-installer.csr` |

ダウンロードした `.cer` はダブルクリックしない (手元のキーチェーンに公開用の証明書を入れないため)。

**2. notarize の API キー** (手順: [api-key-steps](https://artifacts-kawaz-claude-rules-personal.kawaz-mbp.tmpspace.net/reference/macos-signing/assets/api-key-steps.html?key=notarize%40gha%3A+authsock-warden&key=notarize%40gha%3A+hyoui&key=notarize%40gha%3A+llm-gateway&key=notarize%40gha%3A+findmy&key=notarize%40gha%3A+shhcast))。アクセスはどれも Developer

| | キーの名前 | 必要な理由 |
|---|---|---|
| c | `notarize@gha: authsock-warden` | SSH agent の鍵を扱う |
| d | `notarize@gha: hyoui` | web の認証情報を持ち、端末へ入力を送る |
| e | `notarize@gha: llm-gateway` | LLM の API の認証情報を持つ |
| f | `notarize@gha: findmy` | Apple Account の認証情報を keychain に持つ (配る段で使う) |
| g | `notarize@gha: shhcast` | keychain の access group に秘密を持つ予定 (配る段で使う) |

**3・4. identifier と Developer ID の profile** (keychain の access group を名乗るため。入力する値は、cache-warden は cache-warden-dev の CW-C1、hyoui は hyoui-dev の DR-0046 に書いてある)

| | 環境 | 製品 | 選ぶ証明書 | 手順 |
|---|---|---|---|---|
| h | 開発用 | cache-warden、hyoui | 今の Developer ID Application (期限 2030-10-25) | [開発用](https://artifacts-kawaz-claude-rules-personal.kawaz-mbp.tmpspace.net/reference/macos-signing/assets/provisioning-profile-steps.html?team_id=3QMEVK549R&cert=ZunSystem+Inc.&cert_expires=2030-10-25&app=%E9%96%8B%E7%99%BA%E7%94%A8:Dev+cache-warden:com.github.kawaz.dev.cache-warden&app=%E9%96%8B%E7%99%BA%E7%94%A8:Dev+hyoui:com.github.kawaz.dev.hyoui) |
| i | 本番用 | cache-warden、hyoui | 1-a で作った公開用 (期限が 1 年後の方) | [本番用](https://artifacts-kawaz-claude-rules-personal.kawaz-mbp.tmpspace.net/reference/macos-signing/assets/provisioning-profile-steps.html?team_id=3QMEVK549R&cert=ZunSystem+Inc.&app=%E6%9C%AC%E7%95%AA%E7%94%A8:cache-warden:com.github.kawaz.cache-warden&app=%E6%9C%AC%E7%95%AA%E7%94%A8:hyoui:com.github.kawaz.hyoui) |

- [ ] a: 公開用の Developer ID Application を作り、`.cer` をダウンロードした
- [ ] b: 公開用の Developer ID Installer を作り、`.cer` をダウンロードした
- [ ] c〜g: API キー 5 つを作り、1Password の `AppleDeveloper: APIKey: <キーの名前>` に入れた
- [ ] h: 開発用の identifier 2 つと profile 2 つを作った
- [ ] i: 本番用の identifier 2 つと profile 2 つを作った
- [ ] j: ダウンロードした `.cer` 2 つと `.provisionprofile` 4 つのパスを教える (`.cer` は公開用の p12 にして 1Password に入れた後、手元の鍵と一緒に消す)
