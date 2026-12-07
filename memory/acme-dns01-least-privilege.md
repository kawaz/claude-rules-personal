# ACME DNS-01 用 IAM は対象ゾーンと TXT の `_acme-challenge.` 名に絞る

Route53 で ACME DNS-01 を行う IAM role は、対象ゾーンに限定したうえで `ChangeResourceRecordSets` を条件キーで絞る。

- `route53:ChangeResourceRecordSetsRecordTypes` で `TXT` のみに限定する
- `route53:ChangeResourceRecordSetsNormalizedRecordNames` で `_acme-challenge.<証明書名>` のみに限定する (ワイルドカード証明書なら `_acme-challenge.*.` 側の名前も含める)
- `ListResourceRecordSets` / `GetHostedZone` も対象ゾーンの resource に限定する (`ListHostedZones*` と `GetChange` は resource で絞れないため `*`)
- role の信頼ポリシーで MFA を必須にした場合、証明書更新 (Let's Encrypt なら約 60 日ごと) のたびに MFA 供給元 (1Password の `credential_process` 等) へのアクセスが必要になる
- 実例は `caddy-app-proxy` リポジトリの README の IAM 節を参照
