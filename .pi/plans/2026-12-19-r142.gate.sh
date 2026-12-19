#!/bin/bash
# gate: 第 142 轮（phoc v2 原型 / GTK client+补丁整理 / 外发草稿 / Qt toy 尝试）
# 用法: bash .pi/plans/2026-12-19-r142.gate.sh [--lane A|B|C|D]
set -uo pipefail
. "${GATEKIT:-$HOME/.pi/agent/bin/gatekit.sh}"
gk_init '2026-12-19-r142 gate'
cd "$(dirname "$0")/../.." || exit 1
LANE=""
[ "${1:-}" = "--lane" ] && LANE="${2:-}"

leg_a() {
  local R=reports/phoc-nav-v2-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 3000 ] || { echo "A report too small"; return 1; }
  grep -q "wp_navigation_intent" "$R" || { echo "A missing wp_navigation_intent"; return 1; }
  ls patches/phoc-nav-v2-20261219/* >/dev/null 2>&1 || { echo "A missing patch dir"; return 1; }
  local P; P=$(ls patches/phoc-nav-v2-20261219/*.patch 2>/dev/null | head -1)
  [ -n "$P" ] || { echo "A missing .patch"; return 1; }
  grep -q "wp_navigation_intent" "$P" || { echo "A patch lacks wp_navigation_intent"; return 1; }
  if grep -qE "xdg_nav_v1|phase\b" "$P"; then echo "A patch still has xdg_nav_v1/phase"; return 1; fi
  grep -qE "rc=0|ninja|meson" "$R" || { echo "A missing build evidence"; return 1; }
  grep -qE "intent|bound|manager" "$R" || { echo "A missing roundtrip evidence"; return 1; }
  echo "ok A ($(wc -c < "$R") B)"
}
leg_b() {
  local R=reports/gtk-nav-client-upstreamize-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 3000 ] || { echo "B report too small"; return 1; }
  ls patches-userland/wayland-nav-gdk-client-20261219/* >/dev/null 2>&1 || { echo "B missing client dir"; return 1; }
  [ -f patches-userland/wayland-nav-gdk-client-20261219/build.sh ] || { echo "B missing build.sh"; return 1; }
  grep -qE 'built out/wayland-nav-gdk-client-20261219/nav-gdk-client|rc=0' out/wayland-nav-gdk-client-20261219/build.log 2>/dev/null || { echo "B build.log lacks built/rc=0"; return 1; }
  local P; P=$(ls patches-userland/wayland-nav-gdk-20261219/*.patch 2>/dev/null | head -1)
  [ -n "$P" ] || { echo "B missing gdk patch"; return 1; }
  grep -q "^From:" "$P" || { echo "B patch lacks From:"; return 1; }
  grep -q "^Subject:" "$P" || { echo "B patch lacks Subject:"; return 1; }
  grep -q "^Signed-off-by:" "$P" || { echo "B patch lacks Signed-off-by:"; return 1; }
  if grep -q "Assisted-by:" "$P"; then echo "B patch has forbidden Assisted-by:"; return 1; fi
  grep -qE "git apply --check|apply --check" "$R" || { echo "B missing apply --check evidence"; return 1; }
  grep -qE "rc=0|manager=absent" "$R" || { echo "B missing build/smoke evidence"; return 1; }
  echo "ok B ($(wc -c < "$R") B)"
}
leg_c() {
  local R=reports/wayland-outreach-drafts-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 3000 ] || { echo "C report too small"; return 1; }
  for f in patches-userland/upstream-outreach-20261219/gtk-issue.md patches-userland/upstream-outreach-20261219/qtbug-suggestion.md; do
    [ -f "$f" ] || { echo "C missing $f"; return 1; }
    grep -qE "未发送|待批准|not sent|pending approval" "$f" || { echo "C $f lacks no-send statement"; return 1; }
  done
  grep -qE "153353" patches-userland/upstream-outreach-20261219/qtbug-suggestion.md || { echo "C qt draft lacks 153353 boundary"; return 1; }
  if grep -rqE "glpat-|password|token=" patches-userland/upstream-outreach-20261219 out/wayland-outreach-20261219 2>/dev/null; then echo "C token leak"; return 1; fi
  local M=patches/upstream/wayland-navigation-intent-20261129/draft-20261219/mr-description.md
  grep -q "!229" "$M" && grep -q "!526" "$M" || { echo "C mr-description missing !229/!526"; return 1; }
  local N; N=$(python3 -c "import sys; print(len(open(sys.argv[1]).read()))" "$M")
  [ "$N" -le 1200 ] || { echo "C mr-description too long: $N"; return 1; }
  echo "ok C ($(wc -c < "$R") B)"
}
leg_d() {
  local R=reports/qt-toy-nav-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 2000 ] || { echo "D report too small"; return 1; }
  for f in patches-userland/wayland-nav-toy-qt-20261219/main.cpp patches-userland/wayland-nav-toy-qt-20261219/README.md; do
    [ -f "$f" ] || { echo "D missing $f"; return 1; }
  done
  grep -qE "BUILT|BLOCKED" "$R" || { echo "D report lacks BUILT/BLOCKED status"; return 1; }
  if grep -q "BUILT" "$R"; then grep -qE "rc=0|manager=absent" "$R" || { echo "D BUILT lacks smoke evidence"; return 1; }; fi
  echo "ok D ($(wc -c < "$R") B)"
}

run_one() {
  local name="$1" fn="$2" out rc
  out=$(timeout -k 5 120 bash -c "$(declare -f "$fn"); $fn" 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "$name" "$(echo "$out" | tail -1)"; else ko "$name" "$(echo "$out" | tail -3 | tr '\n' ' ')"; fi
  return $rc
}
if [ -n "$LANE" ]; then
  case "$LANE" in A|a) leg_a;; B|b) leg_b;; C|c) leg_c;; D|d) leg_d;; *) echo "unknown lane $LANE"; exit 2;; esac
  exit $?
fi
run_one "A-phoc-nav-v2" leg_a
run_one "B-gtk-client-patch" leg_b
run_one "C-outreach-drafts" leg_c
run_one "D-qt-toy" leg_d
gk_summary
rc=$?
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
[ "$SKIP" -eq 0 ] || exit 3
exit 0
