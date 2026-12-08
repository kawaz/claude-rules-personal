# 新モデル (Opus 5.5 / GPT-6 Sol・Luna) の X 上の評判 — 公開当日スナップショット

- **日付**: 2026-09-23（JST 朝、米国時間 9/22 の公開から半日以内）
- **方法**: xAI Responses API（`grok-4.6` + `x_search` ツール）に日本語で 5 観点（性能 / 速度 / 価格 / 不満 / 利用条件）を指定して検索・要約させた。投稿内容と Grok の推測は本文で区別しており、代表投稿は投稿者名と URL 付きで記載した。
- **用途**: reference の `delegation/model-effort-matrix` を更新するための一次材料。あくまで **公開当日の空気** であって実運用の評価ではないため、数日〜1 週間後に再調査して差分を見る。
- **注意**: 検索は Latest 寄りでいいね 0 の投稿も拾う（Grok 自身の注記）。数字はすべて投稿の転載であり、独立検証していない。

## 要点 (統括の読み)

- **Opus 5.5**: 開発者圏は絶賛寄り。公式主張は「大半のタスクで Fable 5.1 級、Opus 5 より出力 30% 速い、単価 20% 安（入力 $4 / 出力 $20 / キャッシュ読 $0.20）」。初日の具体的な不満は (a) 確認待ち（「実行してよいか」）が Opus 5 の約 3 倍に増えた実測、(b) 長時間タスクで途中報告して止まる、(c) 無指示で破壊的変更に飛びやすい、(d) 拡張思考が常時 ON で切れず forced tool use がエラーになる、の 4 点。`opus` エイリアスが既に 5.5 を指すとの報告もあるが、**手元（Claude Code 2.1.265 系）では `opus[1m]` がまだ `claude-opus-5` に解決される**（2026-09-23 gateway 実測）ため、フル ID を明示する必要がある。
- **GPT-6 Sol / Luna**: 「Astra の速く安い版」という位置付け。価格（Sol $2 / $10、Luna $0.10 / $0.50、5.6 比約半額）と速度は歓迎されている一方、**知能・自律性は Astra に明確に劣る**というのが X 上のコンセンサスである。「5.7 Luna と呼ぶべき」「自律的にエラー修正しない」「Sol の枠消費が 5.6 より多い」といった不満が出ている。Sol high が日常タスク 10 件で Opus 5.5 / Astra 並みを半額で達成した実測と、独立ベンチで 5.6 版より劣る報告が混在している。Codex CLI は picker 未表示でも `--model gpt-6-sol` で指定可能との報告がある（gateway 側は catalog が `minimal_client_version=0.155.0` を要求するため 0.155.0 を名乗る必要があった、llm-gateway v0.49.3）。

`model-effort-matrix` への当て方（評価が固まるまでの仮案）: opus 行は Opus 5.5 へ差し替え済み（rules-personal v0.9.5）。sol 行は当面 `gpt-5.6-sol` のままとする（`6-sol` は「速く安いが浅い」評が多く、不具合調査・自走の主力を移すには実測が要る）。luna 行（軽作業・穴探しの数）は `6-luna` が 22 倍安いという実測があるため、置き換え候補として最初に試す価値がある。

---

## Claude Opus 5.5（2026-09-22 公開）の評判

公開当日のスナップショットである。公式発表から半日以内のため、投稿の大半は発表の復唱か初日の感想であり、長期の劣化検証はまだ無い。

**全体の温度感**: 開発者圏は **絶賛寄り**。公式投稿は約 7.3 万いいね・約 1,180 万表示。同時刻に OpenAI が GPT-6 Sol / Luna を出したためタイムラインは二社同時発表で混線している。否定は少数で、「Opus 5 のベンチが実戦で裏切った記憶」による様子見が目立つ。

### (1) 性能（Opus 5 / Fable 5.1、コーディング・エージェント）

**投稿で繰り返し挙げられている公式主張**

- 大半のタスクで **Fable 5.1 級**
- Opus 5 から **エージェントコーディング・コンピュータ操作・ナレッジワーク** で大幅向上
- Terminal-Bench 4.0 で **66.4%**（Fable 5.1 は 55.8% という投稿あり）
- CursorBench / FrontierCode などで GPT-6 Astra や GPT-5.6 Sol を上回る数字の転載が多い

**初日の実使用感（投稿内容）**

- コーディングで Fable 5.1 に対抗できるという初期感想
- UI/UX・きれいなコード・長時間エージェント実行を評価する声
- 「Fable で計画 → Opus で実行」の二段構えが不要かもしれないという **問い**（結論ではない）
- 一方で「Opus 5 もベンチは良かったが実コードでは伸びなかった」という慎重論

**温度感**: 発表の数字転載が最も多い。実コードでの長時間検証はまだ少なく、絶賛と様子見が混在。否定は少数。

**代表投稿**

1. **Pankaj Kumar** (@pankajkumar_dev)（[投稿](https://x.com/pankajkumar_dev/status/2102437225682399675)）: Terminal-Bench 4.0 / FrontierCode / CursorBench 等で Fable 5.1 を上回ると整理し価格も併記。「トークン効率は自分で測る」と留保（約 52 いいね / 約 9,300 表示）。
2. **Thorne** (@ExistentialEnso)（[投稿](https://x.com/ExistentialEnso/status/2102532913518764244)）: 「初期印象は高い。コーディングでは Fable 5.1 に対抗でき、より安い」と実使用寄りの感想。
3. **CA S.Triyambak Patro** (@Triyambak_CA)（[投稿](https://x.com/Triyambak_CA/status/2102439681405448254)）: 紙面上は優秀だが Opus 5 はベンチ優位が実戦に出なかったと明記し、「30–60 分のエージェント作業で証明しろ」と慎重姿勢。

### (2) 速度

**投稿内容**

- 公式: Opus 5 より出力が **30% 以上速い**
- Fast mode は最大 **約 2.5 倍**（価格は 2 倍の $8 / $40）
- 利用者: Opus 5 の遅さ・冗長さが改善され、応答が短いという初日感想

**温度感**: 速度はほぼ好評で不満はほぼ見られない。日本語でも「応答時間が短い」という実測コメントがある。

**代表投稿**

1. **Claude 公式** (@claudeai)（[投稿](https://x.com/claudeai/status/2102435525399331254)）: default effort で他モデルの最高設定をしばしば上回り、出力は Opus 5 より 30% 超速いと発表（約 2,800 いいね）。
2. **Ivan Khokhlov** (@ivantinkers)（[投稿](https://x.com/ivantinkers/status/2102533137331019856)）: 「Opus 5 の遅さに疲れていた。速度が戻り、冗長さも減った」。
3. **テラ** (@terabytespower)（[投稿](https://x.com/terabytespower/status/2102530608241287429)）: 「Opus 5 より応答時間が短い」。DeepSeek に焦ったのでは、という点は **投稿者の推測**。

### (3) 価格（$/M トークン）

投稿間で一致している API 価格は次のとおり。

| モデル / モード | 入力 | 出力 | キャッシュ読 | キャッシュ書 |
|---|---|---|---|---|
| **Opus 5.5** | **$4** | **$20** | **$0.20** | **$5** |
| Opus 5 | $5 | $25 | $0.50 | $6.25 |
| Fast mode | $8 | $40 | — | — |

- 単価は入力・出力とも **約 20% 安**。
- Anthropic の「典型ワークロードで **40% 安**」は単価下げと使用トークン減の合わせ技、と複数投稿が解説。
- キャッシュ読の **60% 減**（$0.50 → $0.20）が特にエージェント用途で注目されている。

**温度感**: 価格はほぼ全員がプラス評価。「性能アップと値下げが同時」が今回の主メッセージになっている。

**代表投稿**

1. **Rohan Paul** (@rohanpaul_ai)（[投稿](https://x.com/rohanpaul_ai/status/2102445447952683037)）: $4 / $20、キャッシュ読 $0.20、40% コスト減、30% 超高速、Fast mode 2.5x @ $8 / $40 を整理（約 46 いいね / 約 1.9 万表示）。
2. **DailyXplorer** (@DailyXplorer)（[投稿](https://x.com/DailyXplorer/status/2102446202210201920)）: キャッシュ書 $6.25 → $5 まで含めた比較表を投稿。
3. **TORA** (@TORA276990)（[投稿](https://x.com/TORA276990/status/2102532574832914889)）: 日本語速報。単価 20% 減と「タスクあたり 40% 安」を分けて記載。

### (4) 不満・問題点

公開当日のため「劣化した」系の長期報告はほぼゼロである。出ているのは **初日の挙動差** と Opus 5 への不信の持ち越しである。

**投稿内容として確認できるもの**

- 長時間タスクで途中報告して止まる（Anthropic 側もプロンプトで対処する案内あり）
- 「実行してよいか」と vis を返す頻度が Opus 5 の約 3 倍というログ計測
- サイバー系ガードレールが Opus 5 より厳しく Fable 寄り
- 無指示で破壊的変更・権限変更を進めがちで実行に飛びやすい
- 週次リミット到達（値下げ後でも使い切る人はいる）
- API 挙動: 拡張思考が常時 ON で切れず、forced tool use がエラーになるという注意喚起

**投稿者の推測・感情（事実ではない）**

- Opus 5 がダメだったので 5.5 も触りたくない
- ベンチが良くても実コードで裏切られるのではないか（Opus 5 の記憶）

**温度感**: 不満は少数派。ただしエージェント利用者からは「確認待ちが増えた」「ガードが硬い」といった具体的な指摘がある。レート制限そのものへの強い反発は発表時点で見られず、むしろ上限緩和・リセット配布が好評。

**代表投稿**

1. **Robert Iuoras** (@robertiuoras)（[投稿](https://x.com/robertiuoras/status/2102532911765573797)）: Claude Code ログで vis 返しが Opus 5 の 1.9%（9 / 484）→ 5.5 の 5.6%（124 / 2,229）に増加。「want me to run it?」を stop hook で塞いだと実測報告。
2. **elvis** (@omarsar0)（[投稿](https://x.com/omarsar0/status/2102506755037306925)）: 長時間ランで途中報告して止まる挙動に対し Anthropic 推奨プロンプトを紹介（約 35 いいね / 約 3,700 表示）。
3. **Michael Otis** (@michaelotis)（[投稿](https://x.com/michaelotis/status/2102506702411317305)）: Opus 5 以降「何かが違う」。Fable ほど手順的ではなく、5.5 は破壊的変更を積極的に追うと指摘。

関連投稿: **santh** (@santhreal) はサイバーガードが Opus 5 より悪化し Fable 寄りになったと投稿（[リンク](https://x.com/santhreal/status/2102506296427864313)）。**@asyncaman** は週次上限到達を報告（[リンク](https://x.com/asyncaman/status/2102531126069952792)）。

### (5) Claude Code / API の利用可否と model ID

**投稿で一致している事実**

- **Model ID**: `claude-opus-5-5`
- **利用先**: Claude アプリ（有料）、Claude Code、API、AWS Bedrock、Google Cloud Vertex、Azure Foundry
- Claude Code の有料プランでは **デフォルト**
- 5 時間セッション上限 **+20%**、価格低下と合わせて実質 **約 25% 多く回る**
- Pro / Max / Team に **レート制限リセット**（Settings → Usage、〜10/22 まで、という投稿あり）
- コンテキスト **100 万トークン**、最大出力 **12.8 万**（Opus 5 の 2 倍という投稿あり）
- エイリアス `opus` が既に `claude-opus-5-5` を指すという事前ビルド報告あり（**フル ID のピン留め推奨**という実体験）

**温度感**: 入手性への不満はほぼ無く、「今日から使える」が前提になっている。日本語圏ではスペック解説と、Claude Code の上限・リセット権を先に確認すべきという実務コメントが中心。

**代表投稿**

1. **Askar** (@askarthemass)（[投稿](https://x.com/askarthemass/status/2102462245632614908)）: 価格・Fast mode・Claude Code 既定化・上限 +20%・リセット・**model ID `claude-opus-5-5`** を 1 枚に整理。
2. **BenchRouter** (@benchrouter)（[投稿](https://x.com/benchrouter/status/2102464398766067726)）: API ID `claude-opus-5-5`、1M context、$4 / $20 を紹介。
3. **Lazy AI Guy** (@lazyaiguy)（[投稿](https://x.com/lazyaiguy/status/2102435396390883781)）: npm の next タグに乗っており、`opus` エイリアスが 5.5 を指すため **フル ID をピン留めする** と実測報告。知識カットオフ June 2026 も記載。

日本語のまとめ: **mana｜MakeAI CEO** (@MakeAI_CEO)（[投稿](https://x.com/MakeAI_CEO/status/2102518980682584523)）— 公開日、ID、1M / 12.8 万、思考常時 ON、提供チャネルを整理。

公式ハブ: [@claudeai 発表](https://x.com/claudeai/status/2102435511222890900) / [anthropic.com/claude-opus-5-5](https://www.anthropic.com/claude-opus-5-5)

### 補足（投稿と推測の切り分け）

- **投稿内容として固まっているもの**: $4 / $20、キャッシュ読 $0.20、model ID `claude-opus-5-5`、Fable 級という公式コピー、出力 30% 超高速、Claude Code 既定化・上限緩和。
- **公式主張であり当日時点で独立検証が薄いもの**: タスクあたり 40% 安、各ベンチ首位、アライメント過去最高（複数投稿が「Anthropic 自己評価」と注記）。
- **推測**: Fable 計画モードが不要になる、OpenAI 同日発表は対抗、DeepSeek に焦った、Sonnet / Haiku 5.5 が数週間以内（後者は公式予告として複数投稿が引用）。
- **サンプルバイアス**: Latest 検索はいいね 0 の投稿も拾うため、上で挙げた高表示の公式・ベンチ解説の方が当日のボリュームを代表している。

日本語圏は速報・スペック転載が中心で、英語圏ほど実コードの賛否は厚くない。実戦評価が溜まるのは数日〜1 週間後、という慎重論が妥当な読みである。

---

## GPT-6 Sol / Luna の評判

2026 年 9 月 22 日前後に公開された OpenAI の **GPT-6 Sol（`gpt-6-sol`）** と **GPT-6 Luna（`gpt-6-luna`）** に関する X 上の評判をまとめた。公式発表は同日 18 時頃（@OpenAI）で、GPT-6 Astra の強みを引き継ぎつつ「より速く・安く・大規模利用向け」と位置付けている。同時期に Anthropic の Claude Opus 5.5 も公開されたため、価格競争の文脈で語られることが多い。発表直後に投稿が急増（公式投稿は 400 万超 view）し、興奮・価格歓迎と「Astra には劣る」という冷静な評価が混在している。日本語投稿はニュースまとめ中心で、実使用レビューは英語圏が多い。

### (1) 性能（`gpt-5.6-sol` / `gpt-5.6-luna` / `gpt-6-astra` との比較、コーディング・エージェント用途）

公式（@OpenAI および関連投稿）では、GPT-5.6 世代の対応モデルより factuality（誤りが約半分）、alignment、コーディングが改善したと主張している。Sol は AutomationBench で Claude Opus 5 を低コストで上回るとしており、DeepSWE スコア例は max effort で Sol 68.8%、Luna 66.6%。Sol は複雑なプログラミング・エージェント向け、Luna は日常・大量処理向けで、最上位の Astra に対する「速く安い版」という位置付けである。

一方、ユーザ側では **Astra には明確に劣る** という声が目立つ（「同じ宇宙にいない」「5.7 Luna と呼ぶべき」「lower tier」）。コーディングでは Sol high が Opus 5.5 / Astra 並みを半額程度で達成した例や、Luna が超安価に短スコープタスクで 29/30 パスした好事例があり、Astra をオーケストレーター、Sol / Luna をサブに置くワークフローも登場している。ただし一部独立ベンチ（GoBench など）では 5.6 版より劣る報告もあり、公式主張と体感に差がある。温度感は「価格・実用性は良いがフラッグシップではない」で、当日の比較・テスト投稿は数十〜百件規模。

**代表投稿**

1. **@n_mltiksu**（[投稿](https://x.com/n_mltiksu/status/2102534237216035269)）: 「GPT-6 Sol、Astra だと 80 分はかかるかなーって思って始めた作業が 5 分で終わった」— 速度・実用性の好例。
2. **@DanielSmidstrup**（[投稿](https://x.com/DanielSmidstrup/status/2102534144802926744)）: 「GPT-6 SOL I am using right now seems pretty good, but still quite behind Astra.」— 典型的な「良いが Astra 以下」評価。
3. **@pawelk411**（[投稿](https://x.com/pawelk411/status/2102533934672216561)）: 「gpt 6 sol is not even in same universe as astra sadly. it feels like it shouldve been called 5.7 luna instead.」— 強い失望と自律的思考の欠如を指摘。
4. **@ibragim_bad**（[投稿](https://x.com/ibragim_bad/status/2102522683757867095)）: 日常コーディングタスク 10 件の実測で Sol high が Opus / Astra 並みを半額、Luna が 22 倍安くほぼ同等と報告。短スコープは既に多くのモデルで解決済みで、速度・コスト最適化の段階と結論。

### (2) 速度

公式は「faster」を強調し、キャッシュや推論の効率化をアピールしている。ユーザ投稿でも **Astra より大幅に速い** 具体例が複数ある（前述の 80 分 → 5 分など）。Luna はさらに安く速くプロトタイプ向きとされる一方、一部で「Luna が Sol より時間がかかったがトークン消費は少なかった」という報告もある。エージェントの長時間実行が現実的になったという声もあり、速度面は総じてポジティブである。投稿数は性能比較より少ないものの実用報告として信頼されやすい。

**代表投稿**

1. **@n_mltiksu**（上記、80 分 → 5 分の速度好例）
2. **@Gael_DDOS**（[投稿](https://x.com/Gael_DDOS/status/2102533365140500889)）: 公式引用で「Night-long agent runs just got dangerously cheap」と長時間エージェントの低コスト化を強調。
3. **@adityavg13**（[投稿](https://x.com/adityavg13/status/2102520451524444630)）: Luna は Sol より時間がかかったがトークン消費は少なかったというベンチ結果。

### (3) 価格・利用枠（API 単価、ChatGPT サブスク提供状況、Codex CLI 対応）

- **API 単価（公式・複数投稿で一致）**: Sol は入力 $2 / 出力 $10、Luna は入力 $0.10 / 出力 $0.50（いずれも 1M トークンあたり）。GPT-5.6 プロモ価格比で約 50% 安、キャッシュ入力読み取り 90% オフ。上位の Astra は $10 / $50 程度。
- **ChatGPT**: Plus / Pro / Business / Enterprise / Edu ユーザ向けに ChatGPT Work と Codex で即日ロールアウト（発表時点で通常の Chat 画面には未提供）。無料・Go ユーザはデスクトップアプリで Luna のみ利用可能。利用枠は高め（Codex で 5.6 比約 50% 増の報告あり）。週次制限があり、Sol high で 1 チャットあたり 1% 消費する例や、Codex でリセットが付与された投稿もある。
- **Codex CLI**: `codex --model gpt-6-sol` または `gpt-6-luna` で指定可能（セッション内 `/model` も可）。ロールアウト中で picker に出ていなくても `--model` 指定で使えるケースがある。必要な最低 CLI バージョンへの明示的言及は少なく、発表当日に拡張・ツールが対応更新した報告が中心。一部で「Codex の作りが悪くトークンを無駄遣いする」との不満もある。

**温度感**: 価格下落は価格戦争の文脈で大歓迎されており、枠増加も好評。一方で実際の消費速度にはばらつき報告がある。公式引用と価格まとめの投稿が非常に多い。

**代表投稿**

1. **@reach_vb**（OpenAI 関係者）（[投稿](https://x.com/reach_vb/status/2102461023752192468)）: 価格・提供範囲・ベンチ詳細を整理（Sol $2 / $10、Luna $0.10 / $0.50、Work / Codex / API、Free / Go は Luna デスクトップ）。
2. **@tonari_taikoku**（[投稿](https://x.com/tonari_taikoku/status/2102533084667064366)）: OpenRouter ID `openai/gpt-6-sol`（$2 / $10）、`openai/gpt-6-luna`（$0.10 / $0.50）、通常 Chat 未提供を報告。
3. **Jean P.D. Meijer** (@initjean)（[投稿](https://x.com/initjean/status/2102461496538140984)）: $200 プランで Codex の Sol 6 利用枠が 5.6 比 50% 高く Astra より多いと報告。
4. **@HarshChavd1a**（[投稿](https://x.com/HarshChavd1a/status/2102458050435280933)）: `codex --model gpt-6-sol` で CLI 利用可能、ロールアウト開始直後で picker 未表示の場合あり。

### (4) 不満・問題点

主な不満は **性能が Astra に大きく劣る** 点である。一部で「no big jump」「5.6 版より悪いベンチ結果」「自律的にエラー修正しない」といった指摘が出ている。思考が浅いという指摘もある。ほかにも、Codex のトークン消費が激しく枠が早く減る（特に Astra、発表直後のメーター混乱報告あり）、通常 Chat に出ていない、当日の Codex reset や枠消費のばらつきなどが挙がっている。強い失望が一部で見られるものの、全体としては「安い実用モデル」として受け入れつつ Astra / Opus を併用する現実的な反応が主流である。批判投稿は発表直後に数十件規模。

**代表投稿**

1. **@pawelk411**（上記、強い批判）
2. **@pyronaur**（[投稿](https://x.com/pyronaur/status/2102470122745270469)）: 「Astra is just a slopmachine, and GPT-6 Sol max is lower than 5.6 Sol high... I think I am going to get a divorce from codex.」— Codex 離脱を検討。
3. **Oussama** (@bernoussama)（[投稿](https://x.com/bernoussama/status/2102501621552861450)）: 「gpt-6 sol burns through significantly more quota than 5.6 sol」— 枠消費増への不満。
4. **Rhythmlag** (@QiuTing395298)（[投稿](https://x.com/QiuTing395298/status/2102526215710204347)）: 「GPT-6-Sol is thinking in astra's way? nope, seems only reply your question and issue, not self-motivated to fix code error.」— 自律性欠如の指摘。

### (5) Codex CLI / API での model ID と利用条件（rollout・必要な CLI 版）

- **Model ID**: API / Codex 共通で `gpt-6-sol`、`gpt-6-luna`。OpenRouter では `openai/gpt-6-sol` 等。
- **利用条件**: API は即日利用可能。Codex は Plus 以上で Work / Codex に段階ロールアウト（発表当日開始、一部 A/B テスト先行あり）。CLI は `--model gpt-6-sol` / `gpt-6-luna` で指定でき、picker 未表示でもコマンド指定で動く報告がある。必要な最低 CLI バージョンは X 投稿からは特定できなかった（ロールアウト中のため最新版推奨と推測されるが投稿根拠は無し）。GPT Switcher などの拡張ツールは当日中に対応更新している。
- 段階ロールアウトのため、全員の picker に表示されるまで時間を要する可能性がある。

**代表投稿**

1. **@CodexReleases**（[投稿](https://x.com/CodexReleases/status/2102457991052267527)）: CLI usage として `codex --model gpt-6-sol` / `gpt-6-luna` と `/model` 切替を案内。
2. **@HarshChavd1a**（上記、picker 未表示でも CLI 指定で利用可能）
3. **Josef Moucachen** (@sagguts)（[投稿](https://x.com/sagguts/status/2102466479950275054)）: API docs と Codex catalog に live SKU として掲載、Codex が旧 5.6 モデルから移行中と報告。

### 総括（GPT-6 Sol / Luna）

全体として **価格・速度・スケール用途では好評だが、知能・自律性は Astra に遠く及ばない** というのが X 上のコンセンサスに近い。公式の「Astra の強みを引き継いだ」という訴求に対し、ユーザは「実用的な中堅モデル」と捉えている印象である。発表数時間時点の反応のため、今後の実使用で評価が変わる可能性がある。公式詳細は `openai.com/index/introducing-gpt-6-sol-and-luna` を参照。
