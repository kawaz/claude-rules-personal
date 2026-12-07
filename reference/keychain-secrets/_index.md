# 無人実行ツールの secret を macOS Keychain に置く

launchd・定期実行・CLI ツールの既定読み口など、自作ツールが API トークン等を無人で読む場合は macOS Keychain の generic password に保存し `/usr/bin/security` で読み出す。人が対話的に使う secret は 1Password の `op run` を使う ([op-run-secret-injection](../op-run-secret-injection.md))。個人アカウントの `op` は launchd 配下で Touch ID 承認が届かず無人実行できない (1Password Service Account トークンなら無人実行できるが、結局そのトークン自体を無人読み可能な Keychain へ置くことになる)。

secret の渡し方と置き場の選定フローは次の通り。

![人が対話で使うなら op run、無人で読むならキーチェーン、読み手を絞るなら M4 を選ぶ流れ](assets/secret-placement-decision.svg)

実例は、登録・読み出しを 1 スクリプトに閉じた観測スクリプトの認証口と、[artifacts/share](../artifacts/share.md) の `load_settings` / `load_credentials`。

## 項目の命名規則

- **service**: 値を読むツール名。ツールごとに 1 つ (例: `artifacts-share`)
- **account**: そのツール内の用途名 (例: `r2-token`, `settings`)
- 1 ツールが複数サービスの値を持つ場合は `<連携先>/<名前>` 形式にする (例: `github/token`)
- `label` は付与しない

service と account をこの規約で固定すれば、外部に項目対応表を持たずに済む。

## 登録手順

人が対話で登録する場合は `-w` の後ろに値を付けず末尾に置く (`man security` 推奨の対話プロンプト方式。`-U` で既存上書き)。

```bash
security add-generic-password -U -s <service> -a <account> -w
```

スクリプトから値を登録する場合は、`security -i` (対話モード) の標準入力へコマンドを流し、値は `-X` (16 進) で渡す (`-w <値>` を引数へ書くと `ps` に露出する)。16 進渡しなら引用符やバックスラッシュのエスケープも不要であり、`printf` は bash builtin のため `ps` にも残らない。

```bash
hex=$(printf '%s' "$value" | od -An -v -tx1 | tr -d ' \n')
printf 'add-generic-password -U -s %s -a %s -X %s\n' "$service" "$account" "$hex" |
  /usr/bin/security -i >/dev/null 2>&1
```

`security -i` はエラー時に入力行をそのまま出力する場合があるため出力を捨てる。登録確認は `-w` を付けずに `find-generic-password` を実行する (属性のみ確認し値は出力しない)。

```bash
security find-generic-password -s <service> -a <account> >/dev/null && echo 入った
```

## 読み出し手順

- `/usr/bin/security find-generic-password -s <service> -a <account> -w` を引数配列で子プロセス起動し、stdout のみ受け取る (シェル文字列結合はしない)
- 終了コード `44` (`errSecItemNotFound`) は項目未登録として登録手順を案内する。それ以外の非 0 は Keychain ロック等の障害であり、「項目がない」と誤案内しない
- `-w` の出力末尾には改行が 1 つ付く。1 つ取り除いたうえで空でないことを検証する
- エラーやログには `service`・`account`・終了コードのみ記録し、値は絶対に出さない

```bash
rc=0
value=$(/usr/bin/security find-generic-password -s "$service" -a "$account" -w 2>/dev/null) || rc=$?
case $rc in
  0) ;;
  44) die "未登録: $service / $account (登録は security add-generic-password -U -s $service -a $account -w)" ;;
  *) die "キーチェーンを引けない ($service / $account、終了コード $rc。ロック等を確認)" ;;
esac
[[ -n $value ]] || die "値が空: $service / $account"
```

bash の `$(…)` は末尾の改行をすべて除去する。末尾の `\n` を厳密に 1 つだけ落としたい場合は他言語で stdout をバイト列として受け取り末尾 1 バイトを削る。

## 非秘密の設定も同一 service に置ける

アカウント ID・バケット名・公開ドメインのように秘密ではないが公開リポジトリへ直書きしたくない設定は、同一 `service` の別 `account` (例: `settings`) に JSON で格納できる。読み出し側で各キーの型と形式を検証してから使う (`artifacts-share` の `load_settings` は `jq` で型・正規表現を検査し、不正時は該当キー名を出して停止する)。

## 守りの限界

`security` コマンドで作成した項目は、同一ユーザの任意プロセスが確認なしで `find-generic-password -w` により読み取れる (実測済み、launchd agent からも読める)。Keychain 自体は読み手を絞る防御にならないため、**格納するトークン側の権限を最小化する** (読み取り専用、特定バケットや単一プロジェクト限定など)。漏洩時の被害が許容範囲に収まるトークンのみを置き、個人アカウントの全権トークンや広い書き込み権限のトークンは置かない。

読み手を自作バイナリのみに限定したい場合は `security` コマンド運用をやめ、自作バイナリの身元にのみアクセスを許す項目を作る (reference の `macos-process-protection` の M4)。
