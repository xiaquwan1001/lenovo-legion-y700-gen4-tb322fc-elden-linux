#!/usr/bin/env bash
# 2026-12-03 第四轮 gate. rc=0 才算过。
# 用法: gate.sh [--lane a|b|c|d|e] | gate.sh(all)
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 2   # d轮修复: 脚本在 .pi/plans/<dir>/ 下, 原 ../.. 只到 .pi, 相对路径全错

lanes="${1:-}"
want="${2:-}"

chk_file() { # $1 path, $2 min bytes
  [ -s "$1" ] || { echo "FAIL: 缺产物 $1"; return 1; }
  local sz; sz=$(stat -c %s "$1")
  [ "$sz" -ge "$2" ] || { echo "FAIL: $1 太小 ($sz < $2)"; return 1; }
  echo "ok: $1 ($sz B)"
}
chk_grep() { # $1 file, $2 pattern, $3 label
  grep -qE "$2" "$1" || { echo "FAIL: $1 缺 $3"; return 1; }
  echo "ok: $1 含 $3"
}

rc=0
run_lane() {
  local id="$1" r=0
  case "$id" in
    a) chk_file archive/20261219-reports-old/upstream-ready-check-20261203.md 3000 || r=1
       chk_grep archive/20261219-reports-old/upstream-ready-check-20261203.md '7\.4-rc[0-9]|mainline|基线' '基线现查' || r=1 ;;
    b) chk_file reports/d10-monitor-20261203-f.md 1500 || r=1
       chk_grep reports/d10-monitor-20261203-f.md '零外发|未外发' '零外发声明' || r=1
       chk_file TASKS/dim/D10.md 1000 || r=1 ;;
    c) chk_file reports/bot-review-sweep-20261203-d.md 1500 || r=1
       chk_grep reports/bot-review-sweep-20261203-d.md 'self-test|self_test|selftest' 'self-test 读数' || r=1 ;;
    d) chk_file archive/20261219-reports-old/droidloom-issue48-20261203.md 2000 || r=1
       chk_grep archive/20261219-reports-old/droidloom-issue48-20261203.md 'fork' 'forks 现查' || r=1 ;;
    e) chk_file archive/20261219-reports-old/cell-net-deploy-gate-20261203.md 1000 || r=1
       chk_grep scripts/deploy-desktop-shell.sh 'droidloom-cell-net' '部署门接线' || r=1 ;;
    *) echo "FAIL: 未知 lane '$id'"; r=2 ;;
  esac
  return $r
}

if [ "$lanes" = "--lane" ]; then
  run_lane "$want" || rc=$?
else
  for l in a b c d e; do
    echo "== lane $l"
    run_lane "$l" || rc=1
  done
  echo "== 越界检查（只允许 lane 边界内文件变动）"
  bad=$(git -c core.quotepath=false status --porcelain | awk '{print $NF}' | grep -vE '^(reports/(upstream-ready-check-20261203|d10-monitor-20261203-f|bot-review-sweep-20261203-d|droidloom-issue48-20261203|cell-net-deploy-gate-20261203|outbound-review-20261203|stevia-127-cleanup-mr-20261203|droid-juicer-g-e3-decisions-20261203)\.md|TASKS/(dim/D10|UPSTREAM)\.md|scripts/deploy-desktop-shell\.sh|out/gitlab-20261203/|patches-userland/(stevia-127-cleanup|droid-juicer-elden)-20261203/|\.pi/plans/2026-12-03-第四轮-域级派发/)' || true)
  if [ -n "$bad" ]; then echo "FAIL: 越界文件:"; echo "$bad"; rc=1; else echo "ok: 无越界"; fi
  echo "== 门禁"
  doc_out=$(bash scripts/check-doctor.sh --fast 2>&1); doc_rc=$?
  echo "$doc_out" | grep -q '汇总: FAIL=0' && echo 'ok: check-doctor --fast FAIL=0' || { echo "FAIL: check-doctor --fast 非 0 (rc=$doc_rc)"; rc=1; }
fi
exit $rc
