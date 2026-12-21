#!/usr/bin/env bash
# 2026-12-04 第六轮 gate：L0 只做机器可判的廉价锚点
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 90   # 脚本在 .pi/plans/<轮次>/ 里 ⇒ 上三层才是仓根
rc_all=0
need() { [ -s "$1" ] || { echo "MISS: $1 缺失或空"; return 1; }; echo "ok: $1 ($(wc -c <"$1") B)"; }
# 接受两种写法：`gate.sh "--lane d"`（空格在同一个参数里）与 `gate.sh --lane d`（两个参数）
lane="${1:-all}"
if [ "$lane" = "--lane" ]; then lane="--lane ${2:-}"; fi

lane_a() {
  local r=0
  need reports/d10-monitor-20261204-a.md || r=1
  grep -q '零外发' reports/d10-monitor-20261204-a.md || { echo "MISS: lane a 未声明零外发"; r=1; }
  grep -qE '窗口.*UTC' reports/d10-monitor-20261204-a.md || { echo "MISS: lane a 未写窗口起止 UTC"; r=1; }
  return $r
}
lane_b() {
  local r=0
  need reports/bot-review-sweep-20261204.md || r=1
  grep -qE 'self-test|self_test|自检' reports/bot-review-sweep-20261204.md || { echo "MISS: lane b 未记 self-test"; r=1; }
  return $r
}
lane_c() {
  local r=0
  need archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md || r=1
  grep -q '0x800' archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md || { echo "MISS: lane c 未处理 stream 0x800"; r=1; }
  # 越界：已发那枚（15051099，v1）内容必须冻结；lane H 另出 v5 目录属授权范围
  if ! git diff --quiet -- patches/upstream/drm-panel-failed-state-20261203/0001-drm-panel-skip-enable-after-a-failed-prepare.patch; then
    echo "MISS: 已发的 panel core v1 补丁被改动"; r=1; else echo "ok: 已发 v1 补丁冻结"; fi
  return $r
}
lane_d() {
  local r=0
  need archive/20261219-reports-old/t80-tool-gaps-20261204.md || r=1
  if [ -f scripts/a11y-click.py ]; then echo "ok: scripts/a11y-click.py"; else echo "MISS: scripts/a11y-click.py"; r=1; fi
  bash -n scripts/device-ctl || { echo "MISS: scripts/device-ctl 语法"; r=1; }
  grep -q 'kill-by-name' scripts/device-ctl || { echo "MISS: device-ctl 无 kill-by-name"; r=1; }
  return $r
}

case "$lane" in
  --lane\ a) lane_a; exit $? ;;
  --lane\ b) lane_b; exit $? ;;
  --lane\ c) lane_c; exit $? ;;
  --lane\ d) lane_d; exit $? ;;
  all) ;;
  *) echo "用法: $0 [--lane a|b|c|d]"; exit 90 ;;
esac
lane_a || rc_all=1
lane_b || rc_all=1
lane_c || rc_all=1
lane_d || rc_all=1
if ! git diff --quiet -- TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md; then
  echo "MISS: 任务状态文件被 lane 改动"; rc_all=1
fi
echo "== 汇总: rc=$rc_all =="
exit $rc_all
