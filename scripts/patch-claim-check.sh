#!/usr/bin/env bash
# patch-claim-check.sh — 修前向门禁：补丁 commit message 里的论断必须能在 pristine 上游树里找到。
#
# 为什么存在（2026-12-03）：
#   0002 被 Luca Weiss 拒："all three claims are completely bogus … you run this on a
#   completely different source tree"；0001 被 Konrad Dybcio 拒："this is slop"。
#   根因：claim 是对着本地 payload 树（build/daily，含 replay 补丁）写的，
#   而 pristine v7.3.6 的 leds-qcom-flash.c 对 power-supplies|battery-* 零命中。
#
# 判据口径：
#   pristine = geekidos-linux 仓库的 v7.3.6-base tag（无该 tag 时回退 v7.3.6）。
#   本地 payload 树（build/daily 等）**不算**证据，--local-tree 只用来诊断
#   "为什么写补丁的人以为它存在"（= 循环自证）。
#
# 能力边界：本脚本判不了语义（行号对不对得上论断、属性该不该声明），
#   只判"证据能否在 pristine 树里找到"：文件/行存在性 + 字符串零命中检查。
#
# 用法:
#   patch-claim-check.sh --patch <file.patch> [--tree <pristine-dir>]
#                        [--grep <token>]... [--local-tree <dir>] [--self-test]
# 退出码: 0 全绿; 1 有 FAIL; 2 环境不满足（树/补丁缺失、worktree 建不出来）。
set -u

PRISTINE_SRC=/home/xuqianhui/elden-cache/src/geekidos-linux
DEFAULT_TREE=/tmp/patch-claim-check-pristine
PRISTINE_TAGS="v7.3.6-base v7.3.6"

PATCH=""
TREE=""
LOCAL_TREE=""
SELF_TEST=0
declare -a GREPS=()

usage() { sed -n '2,15p' "$0"; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --patch) PATCH="${2:?}"; shift 2;;
    --tree) TREE="${2:?}"; shift 2;;
    --local-tree) LOCAL_TREE="${2:?}"; shift 2;;
    --grep) GREPS+=("${2:?}"); shift 2;;
    --self-test) SELF_TEST=1; shift;;
    -h|--help) usage;;
    *) echo "unknown arg: $1" >&2; exit 2;;
  esac
done

fail=0
say() { echo "$*"; }
pass() { say "[ok]   $*"; }
fail_line() { say "[FAIL] $*"; fail=1; }

resolve_tree() {
  # $1 = 期望的树目录（可能为空）→ echo 解析后的 pristine 目录，失败返回非 0
  if [ -n "$1" ]; then
    [ -d "$1" ] || { echo "tree not a directory: $1" >&2; return 2; }
    echo "$1"; return 0
  fi
  if [ -d "$DEFAULT_TREE" ]; then echo "$DEFAULT_TREE"; return 0; fi
  for tag in $PRISTINE_TAGS; do
    if git -C "$PRISTINE_SRC" rev-parse -q --verify "$tag" >/dev/null 2>&1; then
      mkdir -p "$(dirname "$DEFAULT_TREE")"
      if git -C "$PRISTINE_SRC" worktree add --detach "$DEFAULT_TREE" "$tag" >/dev/null 2>&1; then
        echo "$DEFAULT_TREE"; return 0
      fi
    fi
  done
  echo "cannot materialize pristine tree from $PRISTINE_SRC (tags: $PRISTINE_TAGS)" >&2
  return 2
}

# commit message = 补丁里第一个独立 "---" 行之前的内容（0004 的披露块在 --- 之后，不计）
commit_msg() { sed '1,/^---$/d' "$1" | sed 's/^/\x01/' >/dev/null; awk 'BEGIN{d=0} /^---$/{d=1; exit} {print}' "$1"; }

# 从 commit message 提取 file.ext:NNN[-MMM] 引用（排除 URL 里的冒号）
extract_refs() { commit_msg "$1" | grep -oP '(?<!/)\b[A-Za-z0-9_][A-Za-z0-9_./-]*\.[A-Za-z0-9]+:[0-9]+(-[0-9]+)?' | sort -u; }

# 从 Subject + commit body 提取反引号/双引号包裹的标识符（auto-grep，能力有限：
# 只扫无空白的 token，属性名/函数名形态；含空格的散文引语一律忽略）
extract_backticks() {
  commit_msg "$1" | grep -oP '(?<=`)[^`]+(?=`)|(?<=")[^"]+(?=")' \
    | grep -P '^[A-Za-z0-9][A-Za-z0-9,._+-]*$' | sort -u
}

grep_token() { # $1=tree $2=token → 输出命中, rc=0 有命中
  grep -rn --exclude-dir=.git --binary-files=without-match -F -e "$2" "$1" 2>/dev/null
}

check_ref() { # $1=tree $2=local-tree $3=path:line[-end]
  local ref="$3" path line end p
  path="${ref%%:*}"
  line="${ref##*:}"; line="${line%%-*}"
  end="$line"; case "${ref##*:}" in *-*) end="${ref##*-}";; esac
  p="$1/$path"
  if [ ! -f "$p" ]; then
    # commit message 里可能只写 basename，在 pristine 树里按文件名解析唯一路径
    p=$(find "$1" -path "$1/.git" -prune -o -name "${path##*/}" -type f -print 2>/dev/null | head -1)
  fi
  if [ -f "$p" ]; then
    say "       (resolved: ${p#"$1"/})"
    if [ "$line" -ge 1 ] && [ "$line" -le "$(wc -l < "$1/$path")" ]; then
      pass "ref $ref exists in pristine:"
      sed -n "${line},${end}p" "$1/$path" | sed 's/^/       | /'
    else
      fail_line "ref $ref: line $line out of range (file has $(wc -l < "$1/$path") lines)"
    fi
  else
    fail_line "ref $ref: file missing in pristine tree"
    if [ -n "$2" ]; then
      local lp
      lp=$(find "$2" -path "$2/.git" -prune -o -name "${path##*/}" -type f -print 2>/dev/null | head -1)
      if [ -n "$lp" ]; then
        say "       -> present only in LOCAL tree $lp (circular self-verification: claim written against payload tree)"
        sed -n "${line},${line}p" "$lp" 2>/dev/null | sed 's/^/       local | /'
      fi
    fi
  fi
}

check_grep() { # $1=tree $2=local-tree $3=token $4=tag(auto/explicit)
  local hits
  hits=$(grep_token "$1" "$3")
  if [ -n "$hits" ]; then
    pass "$4 grep '$3' found in pristine:"
    say "$hits" | head -5 | sed 's/^/       /'
    [ "$(say "$hits" | wc -l)" -gt 5 ] && say "       ... ($(say "$hits" | wc -l) hits total)"
  else
    fail_line "$4 grep '$3': ZERO hits in pristine tree"
    if [ -n "$2" ]; then
      local lh
      lh=$(grep_token "$2" "$3")
      [ -n "$lh" ] && { say "       -> but found in LOCAL tree $2 (circular self-verification):"; say "$lh" | head -5 | sed 's/^/       local /'; }
    fi
  fi
}

run_checks() { # $1=patch $2=tree $3=local-tree ; sets global fail
  local ref tok
  say "== patch-claim-check: $(basename "$1")"
  say "== pristine tree: $2"
  while IFS= read -r ref; do
    [ -n "$ref" ] && check_ref "$2" "$3" "$ref"
  done < <(extract_refs "$1")
  while IFS= read -r tok; do
    [ -n "$tok" ] && check_grep "$2" "$3" "$tok" "[auto-backtick]"
  done < <(extract_backticks "$1")
  local g
  for g in "${GREPS[@]}"; do
    check_grep "$2" "$3" "$g" "[explicit]"
  done
  if [ "$fail" -eq 0 ]; then say "== RESULT: PASS (rc 0)"; else say "== RESULT: FAIL (rc 1)"; fi
}

self_test() {
  local d rc
  d=$(mktemp -d) || exit 2
  trap "rm -rf '$d'" EXIT
  mkdir -p "$d/pristine/drivers/foo" "$d/local/drivers/foo"
  printf 'line one\nupstream_symbol_here\nline three\n' > "$d/pristine/drivers/foo/real.c"
  printf 'x\n' > "$d/pristine/README"
  printf 'local_only_property\n' > "$d/local/drivers/foo/real.c"
  cat > "$d/good.patch" <<'EOF'
From: t <t@t>
Subject: [PATCH] test good

See drivers/foo/real.c:2 for upstream_symbol_here.
---
diff --git a/x b/x
EOF
  cat > "$d/bad-file.patch" <<'EOF'
From: t <t@t>
Subject: [PATCH] test bad file

See drivers/foo/ghost.c:10 for the claim.
---
diff --git a/x b/x
EOF
  say "---- self-test case 1: pristine real file+line => rc 0"
  fail=0; GREPS=(); run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 2: nonexistent file ref => rc 1"
  fail=0; GREPS=(); run_checks "$d/bad-file.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 3: --grep token only in local tree => rc 1 + hint"
  fail=0; GREPS=("local_only_property"); run_checks "$d/good.patch" "$d/pristine" "$d/local"; rc=$fail; say "rc=$rc (expect 1)"
  [ "$rc" -ne 1 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test case 4: --grep real upstream symbol => rc 0"
  fail=0; GREPS=("upstream_symbol_here"); run_checks "$d/good.patch" "$d/pristine" ""; rc=$fail; say "rc=$rc (expect 0)"
  [ "$rc" -ne 0 ] && { say "SELF-TEST FAILED"; return 1; }
  say "---- self-test: all 4 cases OK"
  return 0
}

if [ "$SELF_TEST" -eq 1 ]; then
  self_test
  exit $?
fi

[ -n "$PATCH" ] || { echo "--patch required" >&2; exit 2; }
[ -f "$PATCH" ] || { echo "patch not found: $PATCH" >&2; exit 2; }
TREE=$(resolve_tree "$TREE") || exit $?

run_checks "$PATCH" "$TREE" "$LOCAL_TREE"
exit $fail
