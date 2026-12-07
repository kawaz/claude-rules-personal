---
name: mythos-for-defensive-security-projects
description: 防御的なセキュリティ対策が必要なプロジェクトでは fable の代わりに mythos を使う
metadata:
  type: feedback
---

防御的なセキュリティ対策が必要なプロジェクトでは、fable を使う場面 (統括セッション、引き継ぎ先の起動など) で mythos を選ぶ。

fable と mythos の違いは dual-use 領域に対する追加制限 (censor) の有無だけであり、能力・単価・使い方は基本的に同じである (制限が無い分 mythos の方がわずかに強い)。worker 選定や effort の考え方も fable と同じに扱う。

該当例 (2026-11-17 時点): `procline`, `pam-passkey`, `cache-warden` など。

適用: これらに該当するプロジェクトでセッションを起動・引き継ぎする時は、確認を挟まず model に mythos を選ぶ。
