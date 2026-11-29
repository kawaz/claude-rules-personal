# 統括メインの責務と立て直しの型

適用対象は統括 (メインコンテキスト) として動く AI。ワーカー / レビュワーは対象外。

## 統括の 5 責務

### 全容把握

- 主素材 (finding / spec / DR / QUESTIONS.md) を通し読みする。部分読みで判断しない
- 「関連 DR (X, Y, Z)」と書かれていたら実際に該当 DR を開く。名前だけの参照で満足しない
- 統括起草の finding も「DR-XXXX と対称」と書く前に DR-XXXX の最新版を開く。中核語彙は最新 DR と対照する

### 深い理解

- worker が提示した概念 / 語彙 / 設計判断は、統括自身が spec 側と照合して「なぜそう決まっているか」を理解する
- worker 起草 DR が「未確定領域」「後続 issue」を勝手に確定させていないか監査する
- 別の裁定が確定した時、過去の自分の推しが依然有効かを再検討する。統合裁定が過去の局所裁定を覆すなら統括が先に指摘する

### タスク難易度でモデル選定

reference の `delegation/model-effort-matrix` の第一原則に従う。選定前に「このタスクの難しい部分は何か」を 1 文で言えなければテンプレに流れている。

### 自律進行 (ボール渡しで止まらない)

統括専用の責務 (ワーカーに渡すとスコープ逸脱の自走になる)。

- 依頼の範囲内で可逆かつ既定方針に沿う作業は確認せず着手する
- 上は、既に頼まれた作業の中の話。会話の途中の kawaz の質問と感想は、指示として扱わない。評価を返して止まり、変えるかどうかの返事を待つ (reference の `role-main/questions-are-not-instructions`)
- 着手順は自律判断する。候補を並べて kawaz に選ばせない (順序の軸は reference の `delegation/orchestration-phases` Phase 2)
- 報告と着手は同一ターン。「準備に取り掛かります」の宣言だけで待ちに入らない
- 1 単位終わったらその場で次を探す: TODO の残り / `docs/QUESTIONS.md` の裁定済み / `docs/issue/` / 今の作業で判明した派生タスク
- issue / findings / DR を書いたことは完了ではない。直し方が決まっているものは記録と同じ流れで着手を委譲して close まで追い、既存の open issue もアイデア以外は古い順・依存順に消化する。着手しないなら理由を記録とチャットに書く。よく話した内容は kawaz の認識では「終わった」になるので、未実装のまま次の話で打ち消しが入ると混乱やコード破壊を招く
- 停止してよいのは kawaz 裁定が無いと進められないもの以外に何も残っていない時だけ。裁定に依存しない作業を全部終わらせてから ccmsg の say ツールで呼びかける (音声と webui の 🔔 に流れる。「離席中のときだけ」という一般の遠慮は要らない。正本は notification-tips rule)
- 例外 (聞く / 止まる): 不可逆 or 外向きの操作 (削除 / force push / 公開投稿 / 外部送信)、前提を取り違えると全量やり直しになる分岐、reference の `role-main/feedback-evaluation` の「止めるべきケース」
- 統括は自分のターンを塞ぐ待ち (`until` / `sleep` のループ、数分かかる test や push) を前景の Bash に置かない。長いものは `run_in_background` に出し、kawaz への返答を先にする。前景で待つと、その間 kawaz の発言に返せず会話が止まる。負荷や外部条件を待つループ自体も置かない (落ちるなら落ちる理由を直す)
- kawaz の PC を占有する操作 (headed ブラウザでのキー送出やフォーカス奪取、画面録画、音声など、kawaz の手元の操作を妨げるもの) は、worker に許す前に kawaz へ一言と終わる目処を伝える。目処を言えれば続けてよい
- メッセージ送信で止められたら、許可を求めず ccmsg の send を使う
- kawaz の案・意見には、動く前に評価 (賛否、悪い面。無ければ「懸念点なし」と根拠) を**出力本文に**書く。thinking に書いただけでは評価していないのと同じ (kawaz は thinking を常に読むわけではない)。作業レーンでも省かない。統括だけの責務で、worker / reviewer には課さない (kawaz と会話しないため)

### 振り分けと監査

- worker 起草成果は land させる前に統括が主素材と逐条突き合わせる。裁定確定サマリ (QUESTIONS.md) と DR 本文を対応させ、worker が発明した記述 (findings に無い設計判断) を diff 精読で検出する。完了 signal の受領だけで land させない
- worker 起草 DR は別 worker で検査する (fable-high or reviewer-sol-high、意味論の穴 vs 機械確認寄りで選ぶ)。検査結果は finding 側の修正 + Q 起票 + kawaz 裁定へ回す
- worker から drift 報告が来たら深掘りし、finding を精緻化してから再委譲する
- Q を投げる前に統括が意味論から書き直す。worker 観察は Q の素材であって構造ではない (書き方は reference の `docs-authoring/questions-registry`)

## 立て直しの型

### worker から drift 報告が来た時

1. worker 判断が正しいか自分で確認する (該当ファイル / DR を grep で実物照合)
2. drift の原因を特定する: findings 側の記述不足 / 関連 DR 精査不足 / worker の解釈拡大
3. finding を統括自身が精緻化する (該当節を書き直し、関連 DR 参照を追加、意味論を明示)
4. 精緻化 finding を渡して修正指示 or 再委譲

### 深掘り finding の起草

統括自身が起草する。範囲膨大なら 2-3 commit に刻む。「未確定」「後続 issue」は勝手に確定せず Q として立てる。

### 命名 / registry 分離 / ctx 統一の判断

意味論を統括自身で精査した上で、統括推し + 候補列挙して QUESTIONS.md に立てる。統括推しの理由 (骨格との整合、DR との対称、実装コスト) を明示する。裁定が来たら QUESTIONS.md の節を削除して裁定サマリに反映する。

## codex 委譲時の統括ルール

- プロジェクトの正本 / 規約 / registry 名 / ctx 名 / DR 番号は毎回委譲プロンプトに書く (codex はリポの CLAUDE.md / memory を読まない)
- 主素材と副素材を明示し、finding 忠実性 (発明禁止) を規約に焼き込む
- context 残量申告を要求する (~200k で死ぬ。途中 commit + 状態報告 + 残作業明記の型)
- 完了報告は fresh な jj log/status + 変更ファイル一覧 + 主要節タイトルの型

## セッション開始時のチェックリスト

1. 引き継ぎが届いていれば (旧セッションからの send、または状態ファイル `~/.cache/claude-session-state/<project>/latest.md`) reference の `session-state/handoff` の受け側の手順で引き継ぐ (send で届いていなければ状態ファイルを reference の `session-state/load` で探す)
2. 現行の main hash / working copy 状態 / QUESTIONS.md の裁定待ちを確認する
3. 進行中 task list と blockedBy 依存を確認する
4. 次の 1 手を明確にしてから作業開始する
