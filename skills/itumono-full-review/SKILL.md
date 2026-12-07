---
name: itumono-full-review
description: マルチペルソナ並列コードレビュー
---

引数: レビュー対象やレビュー観点（省略時は未コミットのdiff）

# マルチペルソナ並列コードレビュー

以下のレビュアーを**すべて並列に**起動してレビューし、結果を集約する。**残置 backlog ファイルを必ず読み込む**ことで、複数ラウンド間の指摘漏れを防ぐ。

```mermaid
flowchart TD
    Start["ラウンド開始: /tmp/itumono-backlog-{repo}.md を読込"] --> FanOut["全レビュアーを並列起動 (未対応 backlog を prompt に添付)"]
    FanOut --> P["ペルソナ 5 つ (専門家 4 + 非専門家 1 / model 明示)"]
    FanOut --> C["codex review (gpt-5.3-codex)"]
    FanOut --> G["gemini-2.5-pro"]
    G -->|"RATE_LIMIT_EXCEEDED"| GF["gemini-2.5-flash に fallback"]
    P --> Agg["結果集約: 過去 backlog 含め重複排除・マージ・severity 順出力"]
    C --> Agg
    G --> Agg
    GF --> Agg
    Agg --> End["ラウンド終了: backlog 追記・対応済みを削除 or [done]"]
```

## 残置 backlog（必須）

過去ラウンドの指摘（Critical / Warning / Info）は backlog ファイルに集約し、次ラウンドの先頭で読み込んで重複排除と再評価の対象に含める。これにより、ラウンド 1 の Warning をラウンド 3 で見落とす事故を防ぐ。

- パス規約: `/tmp/itumono-backlog-{repo_basename}.md`（例: `/tmp/itumono-backlog-hyoui.md`）
- `/tmp` 配下の作業ファイルであり、コミットしない

### ラウンド開始時

1. backlog ファイルを Read する（存在しなければ新規作成する）
2. backlog 内の未対応項目・Warning 残置を、今回ラウンドで再評価する集約候補リストに追加する
3. 各ペルソナおよび外部 AI の起動 prompt に backlog の内容を渡し、過去ラウンドの未対応指摘も再評価対象であることを明示する

### ラウンド終了時

1. 今回ラウンドで上がった指摘を、階層 Markdown でラウンド N の項目として backlog ファイルに追記する
2. 対応済みの指摘は backlog から削除するか `[done]` を付ける

## レビュアー構成

各レビュアーには最後に `VERDICT: PASS` または `VERDICT: ISSUES_FOUND` を出力させる。

### ペルソナ 5 つ（Task tool で並列起動）

- レビュー対象に適した専門家 4 名と非専門家 1 名を並列起動する。コード修正は禁止し、それ以外の調査手段は自由。ラウンドごとにペルソナを変えてよい
- 前ラウンドの残置 backlog があれば prompt に含めて再評価対象にする
- **`model` 指定は必須**: 未指定だとメインのモデルを継承するため、メインが Fable の場合は全ペルソナが最高コストで走ってしまう。以下の基準で明示する
  - 初期ラウンド・数を撒くスクリーニング → `opus`
  - 最終ラウンド・リリース判定・本質的な指摘が欲しいラウンド → `fable`（メインが Fable の場合）。本気の品質判定を劣る tier に委譲しない。`fable` ペルソナは観点分割で並列化するより、1 本に全方位を見せるほうが効果的（詳細は `top-tier-model-delegation` ルールを参照）

### 外部 AI ツール（codex / gemini CLI を並列実行）

- **codex**: モデルは `-c 'model="gpt-5.3-codex"'` で指定する（`codex review` の Code Review 機能は `gpt-5.3-codex` 専用で `-m` は不可）。「瑣末な点へのクソリプはしないで。致命的な点だけ指摘して」の指示を必ず含める。ただし `codex review --base SHA` はカスタムプロンプトを併用できないため、デフォルトプロンプトで実行し後処理で `VERDICT` を付与する
- **gemini**: `gemini-2.5-pro` が `RATE_LIMIT_EXCEEDED` で失敗したら、即座に `gemini -m gemini-2.5-flash -p ...` に fallback する（flash は別 quota で通ることが多い）
- **タイムアウトと遅延結果の扱い**: 外部ツールは 10〜15 分かかることがあるためタイムアウトを長めに設定する。他レビュアーと大きな時間差がある場合はバックグラウンドで待ちつつ、先に揃った結果で進行し、遅れた結果は到着時点で追加反映する

### 外部 AI の典型コマンド

```bash
# codex: 特定 base からの diff に絞る（custom prompt 不可のため default review prompt）
codex review -c 'model="gpt-5.3-codex"' --base <BASE_SHA>

# codex: 未コミット変更を custom prompt で評価
codex review -c 'model="gpt-5.3-codex"' "未コミットの変更をレビューして。瑣末な点へのクソリプはしないで。致命的な点だけ指摘して。"

# gemini: jj/git の diff を stdin で渡す
jj diff -r 'BASE..HEAD' --git | NODE_OPTIONS="--no-warnings=DEP0040" gemini -y -p "致命的な点だけ指摘して、最後に VERDICT: PASS or VERDICT: ISSUES_FOUND を出力"

# gemini pro が rate limit なら flash に fallback
jj diff -r 'BASE..HEAD' --git | NODE_OPTIONS="--no-warnings=DEP0040" gemini -m gemini-2.5-flash -y -p "..."
```

## レビュー観点

設計・ロジック・セキュリティなどの意味的な問題に集中する。コードスタイルや重複排除などの整理は `/simplify` の責務であり、レビューでは指摘しない。

## 結果集約

- 過去ラウンド backlog の未対応指摘も重複排除の対象に含める
- 同一箇所の類似指摘をマージし、指摘元を併記する
- 複数レビュアーが同じ箇所を指摘した項目は高確信度として扱う
- severity 順（critical > warning > info）で並べてレポートを出力する
- レポート出力後、今回ラウンドの結果を backlog ファイルに追記する（「残置 backlog」参照）
