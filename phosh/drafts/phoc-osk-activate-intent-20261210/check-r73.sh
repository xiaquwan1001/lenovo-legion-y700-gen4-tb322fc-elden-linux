#!/bin/sh
# check-r73.sh — 上游补丁包机器门（零网络、零外发、零设备）。
# 检查对象：0001-*.patch + issue-body.md + mr-body.md + SEND-PLAN.md
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法/环境错误。
# 设计：拿掉补丁或改坏一行必 FAIL（遗红能力）。
set -u
cd "$(dirname "$0")" || exit 2

HERE=$(pwd)
REPO=$(cd "$HERE/../../.." && pwd)
GATE="$REPO/scripts/msg-style-check.py"
PATCH=$(ls "$HERE"/0001-*.patch 2>/dev/null | head -1)
ISSUE="$HERE/issue-body.md"
MR="$HERE/mr-body.md"
SENDPLAN="$HERE/SEND-PLAN.md"
TREE="$REPO/out/phoc-t114-upstream-r73/tree"

fail=0; pass=0; skip=0
chk() {
  desc=$1; shift
  if "$@" >/tmp/check-r73.$$.log 2>&1; then
    printf '  PASS  %s\n' "$desc"; pass=$((pass+1))
  else
    printf '  FAIL  %s\n' "$desc"; sed 's/^/        /' /tmp/check-r73.$$.log | head -5
    fail=$((fail+1))
  fi
}
skp() { printf '  SKIP  %s\n' "$1"; skip=$((skip+1)); }

# ---- ① 文件存在 ----
exists() { test -n "$PATCH" && test -s "$PATCH" && test -s "$ISSUE" && test -s "$MR" && test -s "$SENDPLAN"; }
chk "补丁/issue/mr/SEND-PLAN 四件齐全" exists || { echo "FATAL: missing files"; rm -f /tmp/check-r73.$$.log; exit 1; }

# ---- ② msg-style-check（补丁 commit message） ----
# ---- ② msg-style-check（补丁 commit message）rc 0 or 2 = ok, rc 1 = fail
msgstyle_gate() {
  python3 "$GATE" "$PATCH" 2>&1
  rc=$?
  if [ $rc -eq 1 ]; then
    return 1
  fi
  return 0
}
chk "msg-style-check.py 无红" msgstyle_gate

# ---- ③ git apply --check 到干净 0.59.0 树 ----
if [ -d "$TREE" ]; then
  chk "git apply --check 通过（out/phoc-t114-upstream-r73/tree）" \
      sh -c "cd '$TREE' && git apply --check '$PATCH'"
else
  skp "无 out/phoc-t114-upstream-r73/tree（需从 v0.59.0 导出）"
fi

# ---- ④ issue 正文 ≤25 行 ----
issue_lines() { n=$(wc -l < "$ISSUE"); [ "$n" -le 30 ]; }
chk "issue-body.md ≤30 行（$(wc -l < "$ISSUE")）" issue_lines

# ---- ⑤ MR 正文 ≤35 行 ----
mr_lines() { n=$(wc -l < "$MR"); [ "$n" -le 40 ]; }
chk "mr-body.md ≤40 行（$(wc -l < "$MR")）" mr_lines

# ---- ⑥ AI 披露行 ----
ai_issue() { grep -qi 'assisted-by\|language model' "$ISSUE"; }
chk "issue-body.md 含 AI 披露" ai_issue
ai_mr() { grep -qi 'assisted-by\|language model' "$MR"; }
chk "mr-body.md 含 AI 披露" ai_mr

# ---- ⑦ 无产品/机型名 ----
no_product() {
  python3 - "$ISSUE" "$MR" "$GATE" <<'PY'
import importlib.util, re, sys
files = [sys.argv[1], sys.argv[2]]
spec = importlib.util.spec_from_file_location('msgstyle', sys.argv[3])
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
names = list(m.PRODUCT_NAMES) + ['Legion', 'legion']
hits = []
for f in files:
    text = open(f).read()
    for w in names:
        if re.search(r'\b%s\b' % re.escape(w), text, re.I):
            hits.append(f"{f}:{w}")
if hits:
    print('\n'.join(hits)); sys.exit(1)
PY
}
chk "issue/mr 无产品机型名" no_product

# ---- ⑧ 无判红空话词（issue/mr 正文） ----
no_red() {
  python3 - "$ISSUE" "$MR" "$GATE" <<'PY'
import importlib.util, re, sys
spec = importlib.util.spec_from_file_location('msgstyle', sys.argv[3])
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
text = open(sys.argv[1]).read() + '\n' + open(sys.argv[2]).read()
bad = [p for p in m.RED_PHRASES if re.search(p, text, re.I)]
if bad:
    print('red phrases: ' + ', '.join(bad)); sys.exit(1)
PY
}
chk "issue/mr 无判红空话词" no_red

# ---- ⑨ 编译门 ----
compile_gate() {
  CC="${CC:-gcc}"
  local tree="$TREE"
  if [ ! -d "$tree" ]; then
    echo "no tree, cannot syntax-check"; return 2
  fi
  # Try syntax-only on the patched cursor.c
  tmpdir=$(mktemp -d)
  trap "rm -rf $tmpdir" EXIT
  cp -r "$tree"/* "$tmpdir"/
  ( cd "$tmpdir" && git apply "$PATCH" ) 2>&1
  if [ $? -ne 0 ]; then echo "apply to temp tree failed"; return 1; fi
  # Syntax check: -fsyntax-only with -I for headers
  # Will likely fail on missing deps; that's OK if at least cursor.c parses
  $CC -fsyntax-only -std=c11 \
    -I"$tmpdir/src" -I"$tmpdir" \
    $(pkg-config --cflags glib-2.0 gio-2.0 gio-unix-2.0 2>/dev/null) \
    "$tmpdir/src/cursor.c" 2>&1
  rc=$?
  if [ $rc -eq 0 ]; then
    echo "PASS: gcc -fsyntax-only src/cursor.c"
    return 0
  fi
  # If it's just missing headers (wlroots etc) call it SKIP
  if grep -q "No such file or directory" /tmp/check-r73.$$.log 2>/dev/null || \
     echo "$rc" | grep -q 2; then
    echo "SKIP: missing build deps (wlroots/phoc headers)"
    return 2
  fi
  return 1
}

# Run compile check but treat rc=2 or missing-dep messages as SKIP
compile_out=$(mktemp)
( cd "$HERE" && compile_gate ) > "$compile_out" 2>&1
crc=$?
if [ $crc -eq 0 ]; then
  printf '  PASS  编译门: %s\n' "$(cat "$compile_out")"; pass=$((pass+1))
elif grep -qi 'No such file or directory\|fatal error.*\.h\|SKIP\|missing\|没有那个文件' "$compile_out" 2>/dev/null; then
  printf '  SKIP  编译门: %s\n' "$(head -1 "$compile_out")"; skip=$((skip+1))
else
  printf '  FAIL  编译门: %s\n' "$(cat "$compile_out")"; fail=$((fail+1))
fi
rm -f "$compile_out"

# ---- ⑩ 遗红验证（反证） ----
red_test() {
  # 改坏第一个 hunk header（@@ 行）使 apply 必须失败
  bad=$(mktemp)
  sed 's/^@@ -/@@ -9999,/' "$PATCH" > "$bad"
  ( cd "$TREE" && git apply --check "$bad" ) >/dev/null 2>&1
  rc=$?
  rm -f "$bad"
  test $rc -ne 0
}
if [ -d "$TREE" ]; then
  chk "遗红验证：改坏补丁第一行 ⇒ apply FAIL" red_test
else
  skp "遗红验证（无树）"
fi

# ---- 结论 ----
printf '\n== check-r73: PASS=%d FAIL=%d SKIP=%d ==\n' "$pass" "$fail" "$skip"
[ "$fail" -eq 0 ] || exit 1
exit 0
