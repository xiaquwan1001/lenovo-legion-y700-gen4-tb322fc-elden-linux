#!/usr/bin/env bash
# 2026-12-04 第七轮 gate：L0 只做机器可判的廉价锚点
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 90   # 脚本在 .pi/plans/<轮次>/ 里 ⇒ 上三层才是仓根

lane="${1:-all}"
if [ "$lane" = "--lane" ]; then lane="--lane ${2:-}"; fi

need() { [ -s "$1" ] || { echo "MISS: $1 缺失或空"; return 1; }; echo "ok: $1 ($(wc -c <"$1") B)"; }

lane_a() {
  local r=0
  need reports/d10-monitor-20261204-b.md || r=1
  grep -q '零外发' reports/d10-monitor-20261204-b.md || { echo "MISS: lane a 未声明零外发"; r=1; }
  grep -qE '窗口.*UTC' reports/d10-monitor-20261204-b.md || { echo "MISS: lane a 未写窗口起止 UTC"; r=1; }
  grep -qi 'IMAP' reports/d10-monitor-20261204-b.md || { echo "MISS: lane a 未做 IMAP 面"; r=1; }
  return $r
}
lane_b() {
  local r=0
  need reports/bot-review-sweep-20261204-b.md || r=1
  grep -qiE 'self-test|self_test|自检' reports/bot-review-sweep-20261204-b.md || { echo "MISS: lane b 未记 self-test"; r=1; }
  grep -q '15051099' reports/bot-review-sweep-20261204-b.md || { echo "MISS: lane b 未核新系列 15051099"; r=1; }
  return $r
}
lane_c() {
  local r=0
  need archive/20261219-reports-old/upstream-rebase-prep-20261204.md || r=1
  local n
  n=$(ls patches/upstream/rebase-20261204/*.patch 2>/dev/null | wc -l)
  if [ "$n" -ge 1 ]; then echo "ok: rebase 备料 $n 枚补丁"; else echo "MISS: patches/upstream/rebase-20261204/ 下无 .patch"; r=1; fi
  grep -q 'git apply --check' archive/20261219-reports-old/upstream-rebase-prep-20261204.md || { echo "MISS: lane c 未记 apply --check 读数"; r=1; }
  # 越界：在飞系列既有补丁内容必须冻结
  # 排除项：本 lane 自己的新目录 + L0 本轮实发后改写的已发系列台账（README/SEND.sh）
  if ! git diff --quiet -- patches/upstream/ ':!patches/upstream/rebase-20261204' ':!patches/upstream/drm-panel-failed-state-v5-20261204'; then
    echo "MISS: 在飞系列既有补丁被改动"; r=1; else echo "ok: 既有系列补丁冻结"; fi
  return $r
}
lane_d() {
  local r=0
  need archive/20261219-reports-old/bot-review-series-backfill-20261204.md || r=1
  python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())" || { echo "MISS: bot-review-check.py 语法"; r=1; }
  if python3 scripts/bot-review-check.py --self-test >/tmp/gate-lane-d-selftest.log 2>&1; then
    echo "ok: bot-review-check --self-test rc=0"
  else
    echo "MISS: bot-review-check --self-test 非 0（log=/tmp/gate-lane-d-selftest.log）"; r=1
  fi
  grep -qi 'patchwork' archive/20261219-reports-old/bot-review-series-backfill-20261204.md || { echo "MISS: lane d 未写 patchwork 反查"; r=1; }
  return $r
}
lane_e() {
  local r=0
  need archive/20261219-reports-old/t100-osk-draggable-20261204.md || r=1
  grep -q 'draggable' archive/20261219-reports-old/t100-osk-draggable-20261204.md || { echo "MISS: lane e 未处理 draggable"; r=1; }
  grep -qE '[A-Za-z0-9_-]+\.(c|h):[0-9]+' archive/20261219-reports-old/t100-osk-draggable-20261204.md || { echo "MISS: lane e 无 文件:行号"; r=1; }
  return $r
}
lane_f() {  local r=0
  need archive/20261219-reports-old/drm-misc-next-tree-20261204.md || r=1
  [ -s scripts/fetch-drm-misc-next.sh ] && echo "ok: scripts/fetch-drm-misc-next.sh" || { echo "MISS: fetch-drm-misc-next.sh"; r=1; }
  bash -n scripts/fetch-drm-misc-next.sh || { echo "MISS: 脚本语法"; r=1; }
  grep -qE 'PREFLIGHT_(OK|FAIL)' archive/20261219-reports-old/drm-misc-next-tree-20261204.md || { echo "MISS: lane f 未记 preflight verdict（拿不到树也必须如实写 rc）"; r=1; }
  # 越界：preflight 本体与在飞补丁不许动
  if ! git diff --quiet -- scripts/send-preflight.sh patches/upstream/ ':!patches/upstream/rebase-20261204' ':!patches/upstream/drm-panel-failed-state-v5-20261204'; then
    echo "MISS: send-preflight.sh 或在飞补丁被改"; r=1; else echo "ok: send-preflight.sh 与在飞补丁冻结"; fi
  return $r
}
lane_g() {
  local r=0
  need archive/20261219-reports-old/send-approval-fixes-20261204.md || r=1
  bash -n scripts/send-approval.sh || { echo "MISS: send-approval.sh 语法"; r=1; }
  if scripts/send-approval.sh --self-test >/tmp/gate-lane-g-selftest.log 2>&1; then
    echo "ok: send-approval --self-test rc=0"
  else
    echo "MISS: send-approval --self-test 非 0（log=/tmp/gate-lane-g-selftest.log）"; r=1
  fi
  grep -qE 'PREFLIGHT_(OK|FAIL)' archive/20261219-reports-old/send-approval-fixes-20261204.md || { echo "MISS: lane g 未记新申请单结论行"; r=1; }
  grep -q '957a2ef6' archive/20261219-reports-old/send-approval-fixes-20261204.md || { echo "MISS: lane g 未证明指纹不变"; r=1; }
  return $r
}
lane_h() {
  local r=0
  local rep; rep=$(ls -1 reports/droidloom-rebase-*-20261204.md 2>/dev/null | head -1)
  if [ -n "$rep" ]; then echo "ok: $rep ($(wc -c <"$rep") B)"; else echo "MISS: reports/droidloom-rebase-*-20261204.md"; r=1; fi
  if [ -n "$rep" ]; then
    grep -qiE '上游已含|already upstream' "$rep" || { echo "MISS: lane h 未标注上游已含项"; r=1; }
    grep -qiE 'WAYLAND_DEBUG' "$rep" || { echo "MISS: lane h 未给 #74 复测协议"; r=1; }
    grep -qiE '退役' "$rep" || { echo "MISS: lane h 未给本地改动退役判据"; r=1; }
  fi
  # 越界：不许 push/发帖的痕迹（只看工作区；fork 分支落后/领先由报告写）
  local st; st=$(git -C ~/src/droidloom status --porcelain 2>/dev/null | wc -l)
  echo "note: ~/src/droidloom 工作区 $st 项变更（允许 rebase 中间态，报告里要写）"
  return $r
}

case "$lane" in
  --lane\ a) lane_a; exit $? ;;
  --lane\ b) lane_b; exit $? ;;
  --lane\ c) lane_c; exit $? ;;
  --lane\ d) lane_d; exit $? ;;
  --lane\ e) lane_e; exit $? ;;
  --lane\ f) lane_f; exit $? ;;
  --lane\ g) lane_g; exit $? ;;
  --lane\ h) lane_h; exit $? ;;
  all) ;;
  *) echo "用法: $0 [--lane a|b|c|d|e|f|g|h]"; exit 90 ;;
esac

rc_all=0
lane_a || rc_all=1
lane_b || rc_all=1
lane_c || rc_all=1
lane_d || rc_all=1
lane_e || rc_all=1
lane_f || rc_all=1
lane_g || rc_all=1
lane_h || rc_all=1
if ! git diff --quiet -- TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md; then
  echo "MISS: 任务状态文件被 lane 改动"; rc_all=1
fi
echo "== 汇总: rc=$rc_all =="
exit $rc_all
