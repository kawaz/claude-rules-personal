# claude-rules-personal justfile
#
# 配布は 2 系統:
#   - rules (for-*/rules/): scripts/rules.sh が各 $CLAUDE_CONFIG_DIR へ symlink 配備
#     (plugin には rule を注入する仕組みがないため symlink を使う)
#   - plugin (hooks/ types/ skills/ agents/): rules-personal plugin として配布
#     (`claude plugin update` が参照するため manifest に version を持つ)

set shell := ["bash", "-euo", "pipefail", "-c"]

set positional-arguments

# デフォルト (レシピ一覧を表示)
default: list

# レシピ一覧を表示
list:
    @just --list --unsorted

# 未コミットの変更がないか確認
[private]
ensure-clean:
    bump-semver vcs is clean

# 現在の bookmark / branch が default branch (main) 上にあるか確認
# default 以外なら sync → promote → push の手順を案内して exit 1。
# jj 運用では main workspace 自体が secondary workspace になり得るため、
# `vcs is worktree` の誤検出を避けて `vcs is on-default-branch` で判定する。
[private]
[script]
check-on-default-branch:
    if ! bump-semver vcs is on-default-branch; then
        bn=$(bump-semver vcs get default-branch)
        printf >&2 "⚠ default branch (%s) に合流してから push してください\n  1. just sync         # %s@origin に rebase\n  2. just promote      # %s bookmark を current commit に forward\n  3. %s ワークスペースに移動して just push\n" "$bn" "$bn" "$bn" "$bn"
        exit 1
    fi

# 現在の worktree を origin の default branch に rebase
sync:
    bump-semver vcs sync --onto $(bump-semver vcs get default-branch)@origin

# default branch を現在の commit に進める (push はしない)
promote:
    bump-semver vcs promote

# rules・参照知識・索引の整合性とサイズ予算を検査
lint-rules:
    #!/usr/bin/env bash
    set -uo pipefail
    fatal=0
    # (a) 越境リンク (fatal): for-all/rules/*.md の [[name]] が for-me/rules/<name>.md を参照
    while IFS= read -r f; do
        while IFS= read -r name; do
            if [ -n "$name" ] && [ -f "for-me/rules/${name}.md" ]; then
                echo "FATAL 越境リンク: $f の [[${name}]] が for-me/rules/${name}.md を指す"
                fatal=1
            fi
        done < <(rg -o '\[\[([^\]]+)\]\]' -r '$1' "$f")
    done < <(rg -l '\[\[' for-all/rules/ || true)
    # (b) 自己参照 (fatal): rule ファイルが自身の [[slug]] を参照
    for f in for-all/rules/*.md for-me/rules/*.md; do
        base=$(basename "$f" .md)
        if rg -q "\[\[${base}\]\]" "$f"; then
            echo "FATAL 自己参照: $f が [[${base}]] で自身を参照"
            fatal=1
        fi
    done
    # (c) .draft- 配置 (fatal): rules 配下に .draft-*.md が残っていないか検査 (draft は docs/issue/ へ)
    drafts=$(ls for-all/rules/.draft-*.md for-me/rules/.draft-*.md 2>/dev/null || true)
    if [ -n "$drafts" ]; then
        echo "FATAL .draft- が rules 配下に存在:"
        printf '%s\n' "$drafts" | sed 's/^/  /'
        fatal=1
    fi
    # (e) dead wikilink (fatal): [[slug]] が rules・skills・外部 overlay 許容リストのいずれにも解決できない
    #     同一ファイル内アンカー ([[#見出し]]) とバッククォート内の記法例示 (`[[名前]]`) は除外
    { ls for-all/rules/ for-me/rules/ 2>/dev/null | grep '\.md$' | sed 's/\.md$//'
      ls -d skills/*/ 2>/dev/null | xargs -n1 basename
      grep -vE '^[[:space:]]*(#|$)' .lint-external-slugs 2>/dev/null
    } | sort -u > /tmp/lint-known-slugs.$$
    # POSIX 文字クラス ([[:space:]] 等) の誤検知を除外
    grep -rhoE '\[\[[^]]+\]\]' for-all/ for-me/ skills/ agents/ 2>/dev/null |
        sed 's/^\[\[//; s/\]\]$//' | grep -v '^#' | grep -v '^:.*:$' | sort -u > /tmp/lint-used-slugs.$$
    dead=$(comm -23 /tmp/lint-used-slugs.$$ /tmp/lint-known-slugs.$$)
    rm -f /tmp/lint-known-slugs.$$ /tmp/lint-used-slugs.$$
    while IFS= read -r slug; do
        [ -n "$slug" ] || continue
        # バッククォート内の記法例示 (`[[名前]]` 等) は対象外
        if rg -qF "\`[[${slug}]]\`" for-all/rules/ for-me/rules/ 2>/dev/null; then continue; fi
        echo "FATAL dead wikilink: [[${slug}]] が解決できない"
        rg -n --no-heading -F "[[${slug}]]" for-all/ for-me/ skills/ agents/ 2>/dev/null | sed 's/^/    /'
        echo "  → 改名なら参照を直す / 外部 overlay の rule なら .lint-external-slugs に追加"
        fatal=1
    done <<< "$dead"
    # (j) 文中改行 (warning のみ。Markdown の構造・コード・frontmatter は対象外)
    python3 - <<'PY'
    from pathlib import Path
    import re

    paths = sorted([*Path('for-all/rules').glob('*.md'), *Path('for-me/rules').glob('*.md'), *Path('reference').rglob('*.md'), *Path('memory').glob('*.md')])
    ending = re.compile(r'[。．.!?！？、，,:：;；)）\]】」』`>]$')
    structure = re.compile(r'^\s*(?:#|>|\||```|~~~|[-*+]\s|\d+[.)]\s|<[^>]+>)')
    warnings = 0
    for path in paths:
        lines = path.read_text().splitlines()
        frontmatter = bool(lines and lines[0] == '---')
        fenced = False
        for number, (line, following) in enumerate(zip(lines, lines[1:]), 1):
            if frontmatter:
                if number > 1 and line == '---':
                    frontmatter = False
                continue
            if re.match(r'^\s*(```|~~~)', line):
                fenced = not fenced
                continue
            if fenced or not line.strip() or not following.strip():
                continue
            if structure.match(line) and not re.match(r'^\s*(?:[-*+]\s|\d+[.)]\s)', line):
                continue
            if structure.match(following) or ending.search(line.rstrip()):
                continue
            print(f'WARN 文中改行: {path}:{number}: {line.strip()} / {following.strip()}')
            warnings += 1
    print(f'文中改行 warning {warnings} 件')
    PY
    # (k) Markdown の HTML コメント (fatal、no-md-html-comments rule)
    #     コードフェンス内とインラインコード内は対象外。rg --files で .gitignore と隠しディレクトリを除く全 .md を走査。
    #     LINT_MD_ROOT で走査起点を差し替え可能 (検査の動作確認用)。
    if ! python3 - "${LINT_MD_ROOT:-.}" <<'PY'
    import re
    import subprocess
    import sys

    root = sys.argv[1]
    files = subprocess.run(['rg', '--files', '-g', '*.md', root], capture_output=True, text=True).stdout.split()
    fence_open = re.compile(r'^\s*(`{3,}|~{3,})')
    inline_code = re.compile(r'(`+).+?\1')
    found = 0
    for path in sorted(files):
        fence = None
        with open(path, encoding='utf-8') as f:
            for number, line in enumerate(f, 1):
                m = fence_open.match(line)
                if m:
                    marker = m.group(1)
                    if fence is None:
                        fence = marker
                    elif marker[0] == fence[0] and len(marker) >= len(fence) and not line.strip()[len(marker):].strip():
                        fence = None
                    continue
                if fence is not None:
                    continue
                if '<!--' in inline_code.sub('', line):
                    print(f'FATAL HTML コメント: {path}:{number}: {line.strip()}')
                    found += 1
    if found:
        print(f'  → 見せたい補足は本文の文・<details>・注記の節で書く (no-md-html-comments rule)')
        sys.exit(1)
    PY
    then
        fatal=1
    fi
    # (d) 5KB 超 rule (warning のみ、常時ロード肥大の検討材料)
    big=$(find for-all/rules for-me/rules -name '*.md' -size +5k | sort)
    if [ -n "$big" ]; then
        n=$(printf '%s\n' "$big" | wc -l | tr -d ' ')
        echo "WARN 5KB 超の rule ${n} 件 (rule-writing-guidelines の省コンテキスト検討):"
        while IFS= read -r bf; do
            echo "  $bf ($(wc -c < "$bf" | tr -d ' ') bytes)"
        done <<< "$big"
    fi
    # (f) 常時ロード合計のサイズ予算 (warning のみ、80KB)
    #     現況を下回ると常時 warning になって形骸化するため、増加検知の閾値として設定。
    #     検査対象は自リポの rules のみ (他 overlay の rules は対象外)。
    total=$(cat for-all/rules/*.md for-me/rules/*.md 2>/dev/null | wc -c | tr -d ' ')
    budget=81920
    if [ "$total" -gt "$budget" ]; then
        echo "WARN 常時ロード rules 合計 ${total} bytes が予算 ${budget} を超過 (skill への降格を検討)"
    fi
    # (i) 統括起動時の必読ファイル合計 (欠落は fatal、120KB 超は warning)
    role_total=0
    while IFS= read -r rel; do
        file="reference/role-main/$rel"
        if [ ! -f "$file" ]; then
            echo "FATAL 統括必読ファイルの欠落: $file"
            fatal=1
            continue
        fi
        role_total=$((role_total + $(wc -c < "$file")))
    done < <(sed -n '/^## 必読$/,/^## 必要時に読む$/p' reference/role-main/_index.md | rg -o '\]\(([^)]+\.md)\)' -r '$1')
    for file in reference/_index.md memory/_index.md; do
        role_total=$((role_total + $(wc -c < "$file")))
    done
    role_budget=122880
    echo "統括起動時の必読ファイル合計 ${role_total} bytes (予算 ${role_budget} bytes)"
    if [ "$role_total" -gt "$role_budget" ]; then
        echo "WARN 統括起動時の必読ファイル合計 ${role_total} bytes が予算 ${role_budget} を超過"
    fi
    # (g) 参照知識の索引整合 (fatal): reference/ と memory/ 配下で *.md およびサブディレクトリの
    #     _index.md が親の _index.md と 1:1 で対応しているか検査。
    #     外部・private 層の絶対パス (/ や ~ 始まり) と scripts/ templates/ assets/ runbooks/ は対象外
    #     (runbooks/ は索引に載せず、本文からのリンク有無を (h) で検査)。
    while IFS= read -r dir; do
        case "$dir" in */scripts|*/scripts/*|*/templates|*/templates/*|*/assets|*/assets/*|*/runbooks|*/runbooks/*) continue ;; esac
        idx="$dir/_index.md"
        if [ ! -f "$idx" ]; then
            echo "FATAL 参照知識の索引欠落: $dir/ に _index.md が無い"
            fatal=1; continue
        fi
        for f in "$dir"/*.md; do
            [ -f "$f" ] || continue
            slug=$(basename "$f" .md)
            [ "$slug" = "_index" ] && continue
            if ! rg -qF "(${slug}.md)" "$idx"; then
                echo "FATAL 参照知識の索引漏れ: $f が $idx に無い"
                fatal=1
            fi
        done
        for sub in "$dir"/*/; do
            [ -d "$sub" ] || continue
            sub=$(basename "$sub")
            case "$sub" in scripts|templates|assets|runbooks) continue ;; esac
            if ! rg -qF "(${sub}/_index.md)" "$idx"; then
                echo "FATAL 参照知識の索引漏れ: $dir/$sub/_index.md が $idx に無い"
                fatal=1
            fi
        done
        while IFS= read -r rel; do
            [ -n "$rel" ] || continue
            case "$rel" in *'<'*) continue ;; esac
            if [ ! -f "$dir/$rel" ]; then
                echo "FATAL 参照知識の dead link: $idx の $rel が実在しない"
                fatal=1
            fi
        done < <(rg -o '^- \[[^]]+\]\(([^)~/][^)]*\.md)\)' -r '$1' "$idx" 2>/dev/null | sort -u)
    done < <(find reference memory -type d 2>/dev/null | sort)
    # (h) runbooks/ 孤立検査 (fatal): 索引に載らない runbooks/*.md が同一 topic の本文 (_index.md 以外)
    #     から少なくとも 1 箇所リンクされているか確認。
    while IFS= read -r f; do
        topic=$(dirname "$(dirname "$f")")
        name=$(basename "$f")
        if ! rg -qF "runbooks/${name})" --glob '!_index.md' --glob '!runbooks/**' "$topic" 2>/dev/null; then
            echo "FATAL runbook の置き去り: $f が $topic/ の本文からリンクされていない"
            fatal=1
        fi
    done < <(find reference memory -path '*/runbooks/*.md' -type f -not -path '*/templates/*' 2>/dev/null | sort)
    if [ "$fatal" -ne 0 ]; then
        echo "lint-rules: FATAL 違反あり (上記参照)" >&2
        exit 1
    fi
    echo "lint-rules: OK (fatal 違反なし)"

# hook が案内する reference ファイルの実在を検査
lint-hooks:
    #!/usr/bin/env bash
    set -uo pipefail
    fatal=0
    count=0
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        count=$((count + 1))
        if [ ! -f "reference/vcs/$name" ]; then
            echo "FATAL hook の参照先が無い: reference/vcs/$name"
            fatal=1
        fi
    done < <(rg -o '\$ref_dir/[[:alnum:]_-]+\.md' hooks/vcs-guide.sh | cut -d/ -f2 | sort -u)
    if [ "$count" -eq 0 ]; then
        echo 'FATAL hook の参照先が検出できない'
        fatal=1
    fi
    if [ "$fatal" -ne 0 ]; then exit 1; fi
    echo "lint-hooks: OK (${count} 件)"

# 全 hook テストと plugin manifest 検証を実行
test-hooks:
    #!/usr/bin/env bash
    set -euo pipefail
    tests=(hooks/tests/*.test.sh)
    [ -f "${tests[0]}" ] || { printf '%s\n' 'FATAL hook テストが見つからない' >&2; exit 1; }
    for test in "${tests[@]}"; do bash "$test"; done
    claude plugin validate . >/dev/null || { claude plugin validate .; exit 1; }
    claude plugin test .

# agent 定義を検査 (name・description 必須、name 重複、0 件検出)
lint-agents:
    #!/usr/bin/env bash
    set -uo pipefail
    fatal=0
    names=""
    count=0
    for f in agents/*.md; do
        [ -f "$f" ] || continue
        count=$((count + 1))
        name=$(awk '/^---$/{n++;next} n==1 && /^name:/{sub(/^name:[ ]*/,"");print;exit}' "$f")
        if [ -z "$name" ]; then
            echo "FATAL name 欠落: $f (frontmatter に name: が必須)"
            fatal=1
            continue
        fi
        if ! awk '/^---$/{n++;next} n==1 && /^description:/{found=1} END{exit !found}' "$f"; then
            echo "FATAL description 欠落: $f"
            fatal=1
        fi
        # Claude Code 仕様上、name が重複すると片方が黙って破棄されるため fatal
        if printf '%s\n' "$names" | grep -qx "$name"; then
            echo "FATAL name 重複: $name ($f) — 重複 agent は片方が黙って破棄される"
            fatal=1
        fi
        names="$names"$'\n'"$name"
    done
    # 0 件は glob 破綻や配置ミスによる無検査通過を防ぐため fatal
    if [ "$count" -eq 0 ]; then
        echo "FATAL agents/*.md が 1 件も見つからない (glob の破綻か移動漏れ)" >&2
        exit 1
    fi
    if [ "$fatal" -ne 0 ]; then
        echo "lint-agents: FATAL 違反あり (上記参照)" >&2
        exit 1
    fi
    echo "lint-agents: OK (${count} 件)"

# plugin manifest (plugin.json / marketplace.json) の schema を検証
validate:
    claude plugin validate .

# ---- 配備 (scripts/rules.sh と scripts/plugins.sh を setup / check / update で束ねる) ----
# home 省略時は repos_mapping.local.json に宣言された全面が対象。
# 手動追加した plugin や enable/disable 状態は触らない。

# 全対象を配備 (rules の symlink + plugin の install)
setup home="": (rules-setup home) (plugins-setup home)

# 全対象の配備状態を検査 (変更なし)
check home="": (rules-check home) (plugins-check home)

# plugin を更新 (rules は symlink のため対象外)
update home="": (plugins-update home)

# rules / skills を各 CLAUDE_CONFIG_DIR へ symlink 配備し、リンク切れを掃除
rules-setup home="":
    scripts/rules.sh setup {{ if home != "" { "--home " + home } else { "" } }}

# rules / skills の symlink 状態を検査 (未配備・リンク先誤り・リンク切れ)
rules-check home="":
    scripts/rules.sh check {{ if home != "" { "--home " + home } else { "" } }}

# 未導入の宣言済み plugin を marketplace 追加・install し、最後に check
plugins-setup home="":
    scripts/plugins.sh setup {{ if home != "" { "--home " + home } else { "" } }}

# 宣言済み plugin の導入状態を検査 (rules 面は不足、bare 面は過不足)
plugins-check home="":
    scripts/plugins.sh check {{ if home != "" { "--home " + home } else { "" } }}

# 宣言済み plugin の marketplace と本体を更新
plugins-update home="":
    scripts/plugins.sh update {{ if home != "" { "--home " + home } else { "" } }}

# plugin.json と marketplace.json の version 一致を検査 (不一致時は bump-semver get が非 0 で終了)
[private]
check-versions:
    @bump-semver get .claude-plugin/plugin.json .claude-plugin/marketplace.json --no-hint >/dev/null

# plugin cache は各 $CLAUDE_CONFIG_DIR 配下に独立しているため、全環境で update が必要。
# 対象の環境は repos_mapping.local.json の repos[].home から読む (増減はこのファイルを編集する)。
# push 成功後の処理なので、update 失敗時も exit 0 (warn) に留め、push 失敗と誤認させない。
# リリース後に全 CLAUDE_CONFIG_DIR の plugin cache を更新 (単独再実行可)
[script]
on-success-release:
    fail=0
    while IFS= read -r home; do
        dir="${home/#\~/$HOME}"
        [ -d "$dir" ] || { echo "[skip] $home (dir 無し)"; continue; }
        echo "--- $home"
        CLAUDE_CONFIG_DIR="$dir" claude plugin marketplace update rules-personal || fail=1
        CLAUDE_CONFIG_DIR="$dir" claude plugin update rules-personal@rules-personal || fail=1
    done < <(jq -r '.repos[] | select(.home != null and .home != "") | .home' repos_mapping.local.json)
    if [ "$fail" -ne 0 ]; then
        echo "[warn] 一部環境で update 失敗。push は成功済み。'just on-success-release' で単独再実行可" >&2
    fi
    echo ""
    echo "[hint] 各環境のセッションで /reload-plugins すると restart 無しで反映される"

# plugin.json と marketplace.json の version を同時に更新して Release commit を作成 (push は別途 `just push`)
bump-version bump="patch": ensure-clean (_bump-version bump ".claude-plugin/plugin.json" ".claude-plugin/marketplace.json")

[private]
[script]
_bump-version bump *version_files:
    level="$1"; shift
    new_version=$(bump-semver "$level" "$@" --write --no-hint)
    bump-semver vcs commit -m "Release v${new_version}" "$@"

# plugin 配布物 (hooks/ types/ skills/ agents/) に差分があるのに version 未更新なら push を止める
# (rules/ や docs/ のみの変更では自動スキップ)
[private]
check-version-bumped: (_check-version-bumped "hooks/" "types/" "skills/" "agents/")

[private]
[script]
_check-version-bumped *trigger_paths:
    rc=0
    bump-semver vcs diff -q main@origin -- "$@" || rc=$?
    case "$rc" in
      0) exit 0 ;;
      1) ;;
      *) echo "ERROR: bump-semver vcs diff failed (rc=$rc). main@origin が track されていない可能性。先に 'jj git fetch' を試してください" >&2; exit 1 ;;
    esac
    # main@origin に manifest がまだ存在しない初回リリース時 (name-status が A) は比較対象がないため通す
    if bump-semver vcs diff -s main@origin .claude-plugin/plugin.json 2>/dev/null |
        grep -q '^A'; then
        exit 0
    fi
    bump-semver compare gt .claude-plugin/plugin.json vcs:main@origin:.claude-plugin/plugin.json --no-hint && exit 0
    echo 'ERROR: plugin 配布物 (hooks/ skills/ agents/) が変わっているが version 未 bump。"just bump-version" を実行してください' >&2
    exit 1

# 各種検証を通したうえで push し、各環境の plugin cache まで更新
push: check-on-default-branch ensure-clean lint-rules lint-hooks test-hooks lint-agents validate check-versions check-version-bumped
    bump-semver vcs push --branch main --jj-bookmark-auto-advance
    @just on-success-release
