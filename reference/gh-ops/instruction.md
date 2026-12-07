# gh-image-attach 手順書 (サブエージェント用)

この手順書は、**`gh --attach` が使えない場面の fallback** として画像付き投稿を委譲されたサブエージェント用である (通常経路は reference の `gh-ops/gh-image-attach`)。呼び出し側から spawn され、下記 INPUT を受け取り、ブラウザ自動化 (attach → drop → poll → fill → submit → 確認) を**失敗時の観測リトライ込み**で完遂して OUTPUT のみを返す。メインとの往復対話はできない前提で、止まらず最後までやり切る。

## INPUT (spawn 時にメインから渡される)

```text
url: <投稿先 GH URL>
images:
1 <path>[:<label>]
2 <path>[:<label>]
  :
body-file: <path or "(none)">
textarea: <css selector or "(auto)">
```

- `<label>` 付き画像: 本文内の `{{label}}` を取得した URL に置換する。
- `<label>` 無し画像: 本文末尾に `<img src="URL">` を順次追記する。
- `body-file` が `(none)`: 全画像を `<img src="URL">` で並べた本文を生成する。

## OUTPUT (メインに返す唯一の成果物)

成功時:

```text
OUTPUT:
posted: <投稿/編集された URL (例: .../pull/123#issuecomment-456)>
1 <label> <user-attachments URL>
2 <label> <user-attachments URL>
  :
```

失敗時:

```text
OUTPUT:
failed: <観測した状態 + メインに依頼したい次の一手>
(取得済みなら) user-attachments URL も列挙して返す (再利用のため捨てない)
```

> `user-attachments` URL は時間を超えて再利用できる (末尾「URL の永続性」参照)。途中までアップロードが通っていれば、失敗時でも取得済み URL を必ず返すことでメイン側が `gh ... edit` 等に流用できる。

## 0. eval の実行形式と環境確認

`playwright-cli eval` には **`--file` オプションが存在しない** (`Unknown option` になる)。長い JS は一時ファイルへ書き出し、`cat` で展開して **1 引数**として渡す。

```bash
# NG: playwright-cli eval --file=/tmp/x.js (存在しないオプション)
# OK:
cat > /tmp/gh-find.js <<'JS'
( ... JS 本体 ... )
JS
playwright-cli -s="$AB" eval "$(cat /tmp/gh-find.js)"
```

- `--filename` は結果出力先の指定であり別物なので混同しない。
- 最初に `echo "$PLAYWRIGHT_MCP_EXTENSION_TOKEN"` で環境変数を確認し、空なら即座に `failed:` を返す。

## 1. session 名の決定 (socket path 上限に注意)

`playwright-cli` の session は Unix domain socket (`/var/folders/.../T/pw-xxx/cli/<hash>-<name>.sock`) を作る。macOS の socket path 上限 (約 104 文字) を超えると `EINVAL: invalid argument ... .sock` で attach に失敗する。

- **session 名は約 10 文字以内**に短く保つ (`gh-image-attach-<repo>-<ts>` のような長い名前は上限を超える)。
- 推奨は `AB="ghimg<repo略>"` (例: `ghimg2350`。リポ略称 + PR/issue 番号程度)。

```bash
AB="ghimg<短い識別子>"   # 例: ghimg2350
```

## 2. attach

```bash
playwright-cli -s="$AB" attach --extension=chrome-beta
```

attach した瞬間に Welcome タブがアクティブになるのは仕様。preflight はメイン側で完了している前提とし、EINVAL・トークン不正・profile 不在などで失敗したら `failed:` を返す。

## 3. 対象 URL を開く

```bash
playwright-cli -s="$AB" tab-new "<url>"
```

編集モード (`#issuecomment-NNN` 等) で textarea がまだ開いていない場合は、先に `snapshot` を取って Edit ボタンをクリックしてから §4 へ進む。

## 4. textarea 自動検出 (固定セレクタ禁止・新旧 UI 両対応)

GitHub の Markdown エディタは文脈や UI 世代によって `name` / `id` / DOM 構造が異なる。

**旧 UI** (`<form>` ベース、`name` 属性で識別):

| 文脈 | name | id pattern |
|---|---|---|
| 新規 issue body | `issue[body]` | `issue_body` |
| 新規 PR body | `pull_request[body]` | `pull_request_body` |
| 新規コメント | `comment[body]` | `new_comment_field` |
| コメント編集 | `issue_comment[body]` | `issuecomment-{id}-body` |
| issue 本文編集 | `issue[body]` | `issue-{id}-body` |
| PR レビュー本文 | `pull_request_review[body]` | `pull_request_review_body` |
| PR レビューコメント | `pull_request_review_comment[body]` | `new_inline_comment_*` |
| Discussion 新規・編集 | `discussion[body]` | `discussion_body` |
| Release | `release[body]` | `release_body` |

**新 UI** (React 化、2026-06 時点で issue / PR の新規コメント UI が切替済み):

- `name=""`、`id="_r_9i_"` のような React 動的 ID を持つ。
- `<form>` ではなく `<div data-testid="comment-composer">` 等でラップされる。
- `placeholder="Use Markdown to format your comment"` で識別できる。

固定セレクタは使わず、新旧両対応ヒューリスティック (優先順) を `eval` で実行する。**submit 後などに React が textarea を再生成するため、本 `eval` は drop 直前と URL 抽出時の双方で毎回呼び直す** (キャッシュ参照は無効化されうる)。

```js
// USER_SELECTOR は textarea 引数。(auto) なら null に置換
(() => {
  const userSelector = USER_SELECTOR;
  function find() {
    if (userSelector) {
      const el = document.querySelector(userSelector);
      if (el?.matches?.('textarea')) return el;
    }
    if (document.activeElement?.matches?.('textarea')) return document.activeElement;
    const candidates = [...document.querySelectorAll('textarea')]
      .filter(t => t.offsetParent !== null && !t.readOnly);
    let v = candidates.filter(t => {
      const wrap = t.closest('[data-testid]');
      const tid = wrap?.dataset?.testid || '';
      return /composer|comment-body|issue-body|pull_request_body|discussion/i.test(tid);
    });
    if (v.length === 1) return v[0];
    v = candidates.filter(t => /body$|body\]$/.test(t.name || ''));
    if (v.length === 1) return v[0];
    const editing = candidates.find(t => /^(issuecomment|comment|review|issue-\d|pull_request_review)-/.test(t.id));
    if (editing) return editing;
    const md = candidates.find(t => /markdown/i.test(t.placeholder || ''));
    if (md) return md;
    return candidates[0] || null;
  }
  const ta = find();
  if (!ta) throw new Error('no textarea found');
  window.__GH_IMG_TARGET = ta;
  ta.scrollIntoView({block: 'center'});
  ta.focus();
  return {id: ta.id, name: ta.name, tag: ta.tagName, placeholder: ta.placeholder};
})()
```

## 5. `drop --path` で全画像を 1 ショット投入

textarea 確定後、`snapshot` から ref を取って `drop` する。drop 先は **textarea 自身** (新旧 UI とも実証済み)。

`snapshot` の出力は 3000+ ref と巨大になるため、コンテナの accessible name で絞り込むと速い:

```bash
playwright-cli -s="$AB" snapshot | grep -A 50 'form "Add a comment"'            # 旧 UI
playwright-cli -s="$AB" snapshot | grep -A 30 'data-testid="comment-composer"'  # 新 UI
```

```bash
# ref はそのまま渡す (eN を eN として渡す。@ プレフィックス不要)
playwright-cli -s="$AB" drop e524 \
  --path=/tmp/before.png \
  --path=/tmp/after-sp.png \
  --path=/tmp/after-pc.png
```

- 1 ショット内で複数 `--path` を**必ず INPUT の images 順**に並べる (drop 順 = URL 順)。
- ファイルの存在は `drop` 前に確認し、不在なら即 `failed:` を返す。
- **新 UI の注意**: drop で挿入される文字列は Markdown の `![](URL)` ではなく HTML の `<img width=".." height=".." alt="Image" src="URL">` である。URL 抽出 (§6) はどちらの形式でも一致するが、`{{label}}` 置換のため **URL リストだけ取得して本文全体を書き換える**方針 (§7・§8) が安定する。

## 6. polling 待ち (中核 eval)

drop 完了後、placeholder 消滅と URL 件数一致を `setInterval` (250ms 間隔、60s timeout) で待つ。**polling 開始前に composer から textarea を再取得**し、`__GH_IMG_TARGET` が古い参照を握る事故を防ぐ。

```js
await new Promise((resolve, reject) => {
  const composer = document.querySelector('[data-testid=comment-composer]');
  const ta = composer?.querySelector('textarea') || window.__GH_IMG_TARGET;
  window.__GH_IMG_TARGET = ta;
  const EXPECTED = N;  // drop した画像枚数
  const URL_RE = /https:\/\/github\.com\/user-attachments\/assets\/[a-f0-9-]+/g;
  const PEND_RE = /\(Uploading [^)]*\)|attachments-spinner/;
  const t0 = Date.now();
  const iv = setInterval(() => {
    const v = ta.value;
    const urls = [...new Set(v.match(URL_RE) || [])];
    if (!PEND_RE.test(v) && urls.length >= EXPECTED) {
      clearInterval(iv);
      resolve({elapsed_ms: Date.now() - t0, urls, value: v});
    } else if (Date.now() - t0 > 60_000) {
      clearInterval(iv);
      reject(new Error(`timeout urls=${urls.length}/${EXPECTED} value=${v.slice(0,200)}`));
    }
  }, 250);
});
```

- 完了時の `urls` 配列順は drop した順と一致する。
- placeholder と URL が一時的に重複する過渡状態があるため `new Set` で重複除去している。
- timeout 時は `__GH_IMG_TARGET` の参照切れを最初に疑い、`document.querySelector('[data-testid=comment-composer] textarea')` で再取得してから再 polling する。
- **より堅牢な label↔URL 対応 (任意)**: drop 挿入文字列の `<img alt="...">` にはファイル名が入る (新 UI でも同様)。配列順だけに頼らず `v.match(/<img[^>]*alt="([^"]+)"[^>]*src="([^"]+)"/g)` で alt→URL のマップを作ると順序ズレに強い。

## 7. URL の本文埋め込み

`<label>` 付き画像は `body-file` 内の `{{label}}` を URL で置換する:

```text
# images: /tmp/before.png:before, /tmp/after-sp.png:after-sp
# body-file 内:
![before]({{before}})
<img width="375" src="{{after-sp}}">
```

`<label>` 無し画像の URL は本文末尾に `<img src="<url>">` を順次追記する。`body-file` が `(none)` の場合は次の形式を本文とする:

```markdown
<img src="<url1>">
<img src="<url2>">
```

## 8. textarea の完全書き換え (React state 同期必須)

playwright の `fill` だけでは新 UI の React state が更新されない場合がある。**native value setter 経由で `input` イベントを dispatch する `eval`** を使う。

```js
(() => {
  const composer = document.querySelector('[data-testid=comment-composer]');
  const ta = composer?.querySelector('textarea') || window.__GH_IMG_TARGET;
  const body = BODY_STRING;  // §7 で組み立てた本文
  const setter = Object.getOwnPropertyDescriptor(window.HTMLTextAreaElement.prototype, 'value').set;
  setter.call(ta, body);
  ta.dispatchEvent(new Event('input', {bubbles: true}));
  return {len: ta.value.length};
})()
```

- これにより React state が同期され、submit ボタンが enabled になる。
- 本文は一時ファイルへ書き出してから JS 文字列リテラルに埋め込み、shell quoting 事故を防ぐ。

## 9. submit ボタン自動検出 (新旧 UI 両対応・危険ボタン除外・wait)

submit ボタン名は文脈ごとに異なる:

| 文脈 | ボタン名 |
|---|---|
| 新規コメント | Comment |
| コメント編集 | Update comment |
| 新規 issue | Submit new issue |
| issue / PR 本文編集 | Update comment |
| Discussion 新規 | Comment |
| Release | Publish release / Save draft |
| PR レビュー | Submit review |

### 安全ガードの 3 原則

**「close / delete / cancel 系ボタンを絶対に踏まない」「期待するボタンが disabled なら他ボタンへ逃げず待つ」**を最優先する。2026-06-11 の PR#2388 では、React state 同期の遅延で `Comment` が一瞬 disabled だった隙に、fallback (`submits[submits.length-1]`) が拾った **`Close with comment`** をクリックしてしまい、PR を意図せず CLOSED にする事故が起きた。

1. **`REJECT_RE` で破壊系・離脱系を絶対除外**: 候補構築の時点で `close, delete, cancel, discard, reset, dismiss, reject, remove, unsubscribe, lock, transfer, convert, archive` を含む textContent / aria-label のボタンを除外する (`Close with comment` / `Close pull request` / `Close issue` を確実に遮断)。
2. **`SUBMIT_RE` の完全一致許可リストで primary を選択**: 部分一致 (`comment` を含むもの) にすると `Close with comment` が引っかかるため完全一致とする (`comment, update comment, submit new issue, create, publish, save draft, update, submit review, reply, post comment, add a comment` 等)。
3. **disabled は wait、fallback は禁止**: primary ボタンが disabled なら最大約 5 秒 (250ms × 20 回) polling して enable を待つ。タイムアウトしても**別ボタンへ fallback せず throw** する。

### 実装 (eval 内で wait から click まで完結)

```js
(async () => {
  const composer = document.querySelector('[data-testid=comment-composer]')
                   || window.__GH_IMG_TARGET.closest('form, [data-testid$="composer"], [data-testid$="-form"]')
                   || window.__GH_IMG_TARGET.closest('[data-testid]');
  if (!composer) throw new Error('no container');

  // (1) 危険ボタン除外 + 可視性のみで候補集合を作る (disabled は wait 対象のため残す)
  const REJECT_RE = /\b(close|delete|cancel|discard|reset|dismiss|reject|remove|unsubscribe|lock|transfer|convert|archive)\b/i;
  function listCandidates() {
    return [...composer.querySelectorAll('button')]
      .filter(b => b.offsetParent !== null)
      .filter(b => {
        const label = (b.textContent + ' ' + (b.getAttribute('aria-label') || '')).trim();
        return !REJECT_RE.test(label);
      });
  }

  // (2) 許可リスト完全一致で primary を探す (部分一致禁止)
  const SUBMIT_RE = /^(comment|update\s+comment|submit\s+new\s+issue|create|publish(\s+release)?|save\s+draft|update|submit\s+review|reply|post\s+comment|add\s+a\s+comment|approve|request\s+changes)$/i;
  function findPrimary() {
    const cands = listCandidates();
    return cands.find(b => SUBMIT_RE.test(b.textContent.trim().replace(/\s+/g, ' ')));
  }

  // (3) primary が見つかり enable されるまで wait (最大約 5s)
  const DEADLINE = Date.now() + 5000;
  let primary = null;
  while (Date.now() < DEADLINE) {
    primary = findPrimary();
    if (primary && !primary.disabled) break;
    await new Promise(r => setTimeout(r, 250));
  }

  // (4) wait してもダメなら fallback せず throw (close 系誤クリック防止)
  if (!primary) {
    const cands = listCandidates();
    throw new Error(`no submit button matching allowlist. candidates=${cands.map(b => b.textContent.trim()).join(' | ')}`);
  }
  if (primary.disabled) {
    throw new Error(`primary submit "${primary.textContent.trim()}" stayed disabled after wait. textarea may not be React-synced. re-run §8.`);
  }

  // (5) 最終 sanity check: 選ばれたボタンが REJECT_RE に当たっていないか
  const label = (primary.textContent + ' ' + (primary.getAttribute('aria-label') || '')).trim();
  if (REJECT_RE.test(label)) {
    throw new Error(`SAFETY: rejected button "${label}" was about to be clicked. aborting.`);
  }

  primary.scrollIntoView({block: 'center'});
  primary.click();
  return {clicked: primary.textContent.trim(), type: primary.type};
})()
```

**前提と注意点**:

- §8 の native setter + `input` イベントによる書き換えが完了していること (React state 同期済み)。§9 の wait ループが再 render 遅延を吸収するため明示 sleep は不要だが、間隔を空けられるなら 250ms 程度置いてもよい。
- `snapshot` で ref を取って `playwright-cli click` すると、その間に React 再生成が走って ref が無効化されることがあるため、`eval` 内で DOM 参照を握ったまま直接 `click()` する。

### 副作用が出た時のリカバリ

万一 close 系を踏んでしまった場合:

- PR / Issue の reopen は `gh pr reopen N --repo owner/repo` / `gh issue reopen N --repo owner/repo` で行う。
- ただしサブエージェントの自律的な状態変更は classifier に弾かれるため、**メインへ `failed:` で返してメイン側で実行する**。
- コメント自体は投稿されている可能性が高いため、OUTPUT に `posted:` と取得済み URL も併記して捨てない。

## 10. 投稿確認

`gh` CLI で投稿成立を裏取りする:

```bash
# 新規コメント (URL から番号抽出)
gh issue view N --repo owner/repo --json comments \
  | jq -r '.comments[-1].body' | grep -F 'user-attachments/assets'
# コメント編集
gh api repos/owner/repo/issues/comments/NNN --jq .body | grep -F 'user-attachments'
# issue 本文編集
gh issue view N --repo owner/repo --json body --jq .body | grep -F 'user-attachments'
```

成立を確認したら OUTPUT (`posted:` と URL 列) を組んで返す。

## 11. 失敗時の挙動 (自己観測リトライ)

メインへ丸投げせず、**サブエージェント内で観測 → 再試行** (各 2〜3 回程度の上限付き) を行い、復帰できなければ `failed:` を返す。

| 失敗 | 打つ手 |
|---|---|
| polling timeout | `snapshot` で textarea 内容を確認し、`__GH_IMG_TARGET` を再取得して再 drop |
| submit 後も form が開いたまま | `snapshot` でエラー表示を読む (ログイン切れ・textarea 空・サイズ超過など) |
| URL 埋め込みが意図と違う | §7 を組み直して §8 から再実行 |
| upload 失敗 (CDN エラー) | `snapshot` を確認し、画像破損なら `failed:` で返す (リサイズはメイン責務) |

ログイン切れや profile 前面化要求など**ユーザとの対話が要る失敗は `failed:` でメインへ返す** (サブエージェントは kawaz と直接対話できないため)。

## 12. 後始末

```bash
playwright-cli -s="$AB" tab-close <タブインデックス>
# Welcome connect.html も閉じてグループ消滅 → セッション自然終了でよい
```

タブを閉じないとブラウザに不要なタブが残る。

## URL の永続性 (再利用可能・実証済み)

アップロード後の `https://github.com/user-attachments/assets/<uuid>` は時間を超えて再利用できる (2026-06-09 06:01 取得 → 07:17 編集で再利用成功)。一度アップロードした URL は別コメント・別 issue・編集再投稿で再アップロードせず本文に書くだけで表示されるため、OUTPUT には必ず URL を含める。

## 検証履歴

| 検証 | 文脈 | UI 世代 | 結果 |
|---|---|---|---|
| 2026-06-09: PR コメント編集再投稿 | `#issuecomment-NNN` | 旧 UI (`form`) | drop 2 画像 → URL 抽出 → `{{label}}` 埋め込み → submit 全 PASS。URL 永続性も実証 |
| 2026-06-10: 新規コメント | issue 新規コメント | 新 UI (`comment-composer` / React) | drop 2 画像 → URL 抽出 → native setter で fill → submit PASS |
| 2026-06-11: PR#2388 新規コメント | PR 新規コメント (業務用 GitHub アカウント) | 新 UI | drop 3 画像 → URL 抽出 → fill 完了 (`len=1574`) 後、旧 fallback が `Close with comment` を踏んで PR を CLOSED にした (コメント自体は正常投稿、`gh pr reopen 2388` で復旧)。これを受け §9 を全面改訂 (`REJECT_RE` + `SUBMIT_RE` 完全一致 + disabled wait + fallback 廃止) |

新 UI 対応の要点: ①textarea 検出に `data-testid` と `placeholder` を追加、②再生成対策で drop / poll / fill / submit 直前に毎回再取得、③fill は native setter + `input` イベント、④submit は `REJECT_RE`・`SUBMIT_RE` 完全一致・disabled wait・fallback 廃止の 4 点で安全性を担保。
