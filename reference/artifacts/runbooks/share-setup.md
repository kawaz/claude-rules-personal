# artifacts-share の置き場を作る・トークンを作り直す

[share](../share.md) が利用する R2 バケット・API トークン・macOS Keychain 2 項目の構築手順。バケット作成・ライフサイクル設定・公開切替・トークン発行は、kawaz がログイン済みの Cloudflare CLI (`cf`、`cf auth login` 済み) で行う。セッション切れで `Could not refresh your stored OAuth token` が出た場合は、エージェント自身で再ログインせず kawaz に `! cf auth login` を依頼する。

## 値の扱い

- トークン値は**表示しない・コマンド引数に出さない・ファイルへ書かない**。`cf user tokens create` の応答を変数へ受け、`security -i` の標準入力へ 16 進 (`-X`) で渡して Keychain に登録する (`security add-generic-password -w <値>` は `ps` に露出する。一般形は [keychain-secrets](../../keychain-secrets/_index.md))。変数展開結果を `echo` しない
- アカウント ID・バケット名・公開ドメイン・トークン ID は秘密情報ではないが公開リポジトリへは書かず、Keychain の `settings` 項目にのみ保持する

## トークンを作り直す (バケットは維持)

トークンの漏洩・失効時はこの手順のみ実行する。設定の `token_id` も新しい ID へ更新する。

```bash
cfg=$(security find-generic-password -s artifacts-share -a settings -w)
A=$(jq -r .account_id <<<"$cfg"); B=$(jq -r .bucket <<<"$cfg"); jq -r '.token_id // "(なし)"' <<<"$cfg"   # 古いトークンの id (後で消す)
# 権限グループ Workers R2 Storage Bucket Item Write (オブジェクトの読み書き・一覧・削除) を、このバケット 1 つだけに
POL="[{\"effect\":\"allow\",\"permission_groups\":[{\"id\":\"2efd5506f9c8494dacb1fa10a3e7d5b6\"}],\"resources\":{\"com.cloudflare.edge.r2.bucket.${A}_default_${B}\":\"*\"}}]"
resp=$(cf user tokens create --name "artifacts-share ($B objects)" --policies "$POL" 2>/dev/null)
printf 'add-generic-password -U -s artifacts-share -a r2-token -X %s\n' "$(jq -j .value <<<"$resp" | od -An -v -tx1 | tr -d ' \n')" | security -i >/dev/null 2>&1
NEW=$(jq -r .id <<<"$resp"); unset resp
security add-generic-password -U -s artifacts-share -a settings -w "$(jq -c --arg id "$NEW" '.token_id = $id' <<<"$cfg")"
security find-generic-password -s artifacts-share -a r2-token >/dev/null && echo "r2-token: 入った"   # -w を付けないので値は出ない
```

- アカウントトークン (`cf accounts tokens`) は現在のログイン権限では作成不可 (403) のため、ユーザトークン (`cf user tokens`) で作成する
- 旧トークンは kawaz が Cloudflare ダッシュボード (My Profile → API Tokens) から削除する。現在の `cf` ログインはトークン作成のみ可能で、一覧・更新 (無効化)・削除は 403 (`cf user tokens delete` も不可)
- トークンに有効期限は設定していない。漏洩時は上記手順で再発行し、旧トークンをダッシュボードで削除する
- `security -i` の出力はエラー時に入力行をそのまま出力する場合があるため破棄する

## owner を足す

公開を許可するリポジトリの owner は設定の `owners` (owner 名の配列) で管理する。kawaz が承認したものだけを追加する。

```bash
cfg=$(security find-generic-password -s artifacts-share -a settings -w)
security add-generic-password -U -s artifacts-share -a settings -w "$(jq -c '.owners += ["<owner>"] | .owners |= unique' <<<"$cfg")"
```

## バケットから新規作成する

```bash
B=<バケット名>
A=$(cf accounts list | jq -r '.[0].id')   # アカウント ID (アカウントが 1 つの前提。複数なら選ぶ)
cf r2 buckets create --name "$B"
# ルール: 途中で止まったアップロードの片付け (作成時からある) + ttl-1d〜ttl-30d + 全体 30 日
RULES=$(jq -cn '[{id:"Default Multipart Abort Rule",enabled:true,conditions:{},abortMultipartUploadsTransition:{condition:{type:"Age",maxAge:604800}}}]
  + [range(1;31) as $d | {id:"ttl-\($d)d",enabled:true,conditions:{prefix:"ttl-\($d)d/"},deleteObjectsTransition:{condition:{type:"Age",maxAge:($d*86400)}}}]
  + [{id:"all-30d",enabled:true,conditions:{prefix:""},deleteObjectsTransition:{condition:{type:"Age",maxAge:2592000}}}]')
cf r2 buckets lifecycle update "$B" --rules "$RULES" --force   # ルールの更新は全体の置き換え
D=$(cf r2 buckets domains managed update "$B" --enabled --force | jq -r .domain)   # r2.dev で公開。これが公開ドメイン
security add-generic-password -U -s artifacts-share -a settings \
  -w "$(jq -cn --arg a "$A" --arg b "$B" --arg u "https://$D" '{account_id: $a, bucket: $b, public_url: $u, owners: ["<owner>"]}')"
```

続けて上記の「トークンを作り直す」を実行し、設定へ `token_id` を書き込む。

動作確認:

```bash
cf r2 buckets lifecycle get "$B" | jq '.rules | length'   # 32
security find-generic-password -s artifacts-share -a settings -w | jq .
```

最後に、artifacts workspace 配下の検証用ディレクトリで `new` → 公開 URL への `curl -sI` → `prune` を通して疎通を確認する。
