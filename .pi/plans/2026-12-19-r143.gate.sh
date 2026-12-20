#!/bin/bash
# gate: 第 143 轮（真机测 / 上游形状偏好 / 社区动向）
# 用法: bash .pi/plans/2026-12-19-r143.gate.sh [--lane A|B|C]
set -uo pipefail
. "${GATEKIT:-$HOME/.pi/agent/bin/gatekit.sh}"
gk_init '2026-12-19-r143 gate'
cd "$(dirname "$0")/../.." || exit 1
LANE=""
[ "${1:-}" = "--lane" ] && LANE="${2:-}"

leg_a() {
  local R=reports/device-nav-intent-test-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 3000 ] || { echo "A report too small"; return 1; }
  grep -q "device-lock" "$R" || { echo "A missing device-lock"; return 1; }
  grep -q "wp_navigation_intent" "$R" || { echo "A missing protocol evidence"; return 1; }
  grep -qE "回滚|恢复|rollback|restore" "$R" || { echo "A missing rollback/restore"; return 1; }
  grep -qE "ssh|192\.168\.7\.1|device-ctl" "$R" || { echo "A missing device commands"; return 1; }
  echo "ok A ($(wc -c < "$R") B)"
}
leg_b() {
  local R=reports/upstream-shape-preferences-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 4000 ] || { echo "B report too small"; return 1; }
  grep -qi "gtk" "$R" || { echo "B missing GTK"; return 1; }
  grep -qi "qt" "$R" || { echo "B missing Qt"; return 1; }
  grep -qE "wayland-protocols|wayland protocols|#343" "$R" || { echo "B missing wayland-protocols"; return 1; }
  grep -qE "https?://" "$R" || { echo "B missing URLs/evidence"; return 1; }
  [ -f patches-userland/upstream-outreach-20261219/gtk-issue.md ] && true
  for f in patches-userland/upstream-outreach-20261219/gtk-issue.md patches-userland/upstream-outreach-20261219/qtbug-suggestion.md; do
    [ -f "$f" ] || { echo "B missing $f"; return 1; }
    grep -qE "未发送|待批准|not sent|pending approval" "$f" || { echo "B $f lacks no-send statement"; return 1; }
  done
  echo "ok B ($(wc -c < "$R") B)"
}
leg_c() {
  local R=reports/nav-intent-community-scan-20261219.md
  [ -f "$R" ] || { echo "missing $R"; return 1; }
  [ "$(wc -c < "$R")" -ge 4000 ] || { echo "C report too small"; return 1; }
  grep -qi "gtk" "$R" || { echo "C missing GTK"; return 1; }
  grep -qi "qt" "$R" || { echo "C missing Qt"; return 1; }
  grep -qi "wayland" "$R" || { echo "C missing wayland"; return 1; }
  local U; U=$(grep -oE "https?://" "$R" | wc -l)
  [ "$U" -ge 8 ] || { echo "C too few URLs: $U (<8)"; return 1; }
  grep -qE "含义|影响|撞车|机会|风险" "$R" || { echo "C missing implications"; return 1; }
  echo "ok C ($(wc -c < "$R") B, urls=$U)"
}

run_one() {
  local name="$1" fn="$2" out rc
  out=$(timeout -k 5 120 bash -c "$(declare -f "$fn"); $fn" 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "$name" "$(echo "$out" | tail -1)"; else ko "$name" "$(echo "$out" | tail -3 | tr '\n' ' ')"; fi
  return $rc
}
if [ -n "$LANE" ]; then
  case "$LANE" in A|a) leg_a;; B|b) leg_b;; C|c) leg_c;; *) echo "unknown lane $LANE"; exit 2;; esac
  exit $?
fi
run_one "A-device-nav-test" leg_a
run_one "B-upstream-shape" leg_b
run_one "C-community-scan" leg_c
gk_summary
rc=$?
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
[ "$SKIP" -eq 0 ] || exit 3
exit 0
