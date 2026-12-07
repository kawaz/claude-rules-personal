# kawaz エコシステム外部レビュー (2026-09-09〜10)

別セッションで kawaz のルール・プロダクト群を横断レビューした成果物を、宛先ごとに分割して収録したものである。

## 温度感 (必読)

初版の指摘から個別プロジェクトのレビューを進めるたびに認識が改まり、指摘が覆されたケースが多い（各ファイル内の「(削除)」「(訂正)」「(取り下げ)」がその痕跡）。**全面的に鵜呑みにせず、各リポジトリで実物と照合してから採否を決めること**。「裁定待ち」の項目は kawaz の判断が必要である。

## エコシステム全体像

レビュー対象リポジトリ間の主な依存関係・移行関係は次のとおり。

```mermaid
flowchart LR
  rules["claude-rules-personal (rules / skills / reference)"]
  bump["bump-semver (justfile 共通基盤)"]
  sw["stable-which (パス耐久性判定)"]
  canddy["canddy-app-proxy (TLS / eTLD+1 前段)"]

  subgraph msg["メッセージング・実行基盤"]
    proto["ccmsg-protocol (契約)"]
    ccmsg["ccmsg v2"]
    v1["claude-ccmsg v1"]
    csa["claude-session-analysis"]
    hyoui["hyoui (実行基盤)"]
    gw["llm-gateway"]
  end

  subgraph others["独立ツール・仕様駆動"]
    cw["cache-warden (秘密値 KV)"]
    die["die (単体バイナリ)"]
    kuu["kuu (仕様)"]
    kuumbt["kuu.mbt (参照実装)"]
  end

  proto -->|"契約・fixture"| ccmsg
  v1 -.->|"v2 へ移行予定"| ccmsg
  csa -.->|"ccmsg dump へ役割移行"| ccmsg
  ccmsg -->|"launcher / input / embed"| hyoui
  canddy -->|"https / wss 公開"| ccmsg
  canddy -->|"https / wss 公開"| hyoui
  canddy -->|"https / wss 公開"| gw
  sw -->|"実行パス判定"| gw
  sw -->|"実行パス判定"| hyoui
  sw -->|"実行パス判定"| cw
  kuu -->|"conformance fixture"| kuumbt
  rules -.->|"設計標準・バックポート"| msg
  bump -.->|"justfile で dogfood"| msg
```

## 構成

読む順の目安: 自リポジトリのファイル → [common.md](common.md) → [misc/](misc/)。

- [common.md](common.md) — 全プロジェクト共通: バックポート候補パターン P-1〜P-48（良い形を reference / rule に標準化する候補）と未評価リスト
- リポジトリ別の指摘（各リポジトリの担当セッションが読む）:
  - [claude-rules-personal.md](claude-rules-personal.md)
  - [ccmsg.md](ccmsg.md)
  - [claude-ccmsg.md](claude-ccmsg.md)
  - [hyoui.md](hyoui.md)
  - [cache-warden.md](cache-warden.md)
  - [bump-semver.md](bump-semver.md)
  - [stable-which.md](stable-which.md)
  - [die.md](die.md)
  - [llm-gateway.md](llm-gateway.md)
  - [canddy-app-proxy.md](canddy-app-proxy.md)
  - [claude-session-analysis.md](claude-session-analysis.md)
  - [kuu.md](kuu.md)
- [misc/](misc/) — 指摘以外の記録: 設計パターンの変遷（[ecosystem-evolution.md](misc/ecosystem-evolution.md)）、9 か月の年表（[ecosystem-timeline.md](misc/ecosystem-timeline.md)）、初日の全体評価（[ecosystem-review-initial.md](misc/ecosystem-review-initial.md)、後の会話で訂正済みの内容を含む）
