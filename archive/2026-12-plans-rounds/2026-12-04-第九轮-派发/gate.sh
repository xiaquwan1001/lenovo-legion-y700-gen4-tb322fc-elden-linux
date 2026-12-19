#!/usr/bin/env bash
# 2026-12-04 第九轮 gate：只看机可判的廉价锚点（L0 复核用）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 90

lane="${1:-all}"; [ "$lane" = "--lane" ] && lane="--lane ${2:-}"

need() { [ -s "$1" ] || { echo "MISS: $1 缺失或空"; return 1; }; echo "ok: $1 ($(wc -c <"$1") B)"; }
has()  { grep -qiE "$2" "$1" || { echo "MISS: $1 缺 $3"; return 1; }; echo "ok: $1 含 $3"; }

lane_a() {
  local r=0
  need reports/d10-monitor-20261204-d.md || r=1
  has reports/d10-monitor-20261204-d.md '零外发' '零外发声明' || r=1
  has reports/d10-monitor-20261204-d.md '窗口.*UTC' '窗口起止 UTC' || r=1
  has reports/d10-monitor-20261204-d.md 'IMAP' 'IMAP 面' || r=1
  need reports/bot-review-sweep-20261204-d.md || r=1
  has reports/bot-review-sweep-20261204-d.md 'self.?test|自检' 'self-test 读数' || r=1
  python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())" || { echo "MISS: bot-review-check.py 语法"; r=1; }
  if timeout 300 python3 scripts/bot-review-check.py --self-test >/tmp/gate9-a.log 2>&1; then
    echo "ok: bot-review-check --self-test rc=0"; else echo "MISS: bot-review-check --self-test 非 0（/tmp/gate9-a.log）"; r=1; fi
  # 越界：TASKS 状态行与非 D10 台账
  if git diff --quiet -- TASKS/NEXT.md TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md; then
    echo "ok: TASKS 状态行未动"; else echo "MISS: TASKS 状态行被改（只许 L0）"; r=1; fi
  return $r
}

lane_b() {
  local r=0
  need archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md || r=1
  need archive/20261219-reports-old/upstream-rebase-gates-20261204.md || r=1
  need archive/20261219-reports-old/panel-v3-send-rereview-20261204.md || r=1
  bash -n scripts/send-preflight.sh || { echo "MISS: send-preflight.sh 语法"; r=1; }
  has archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md '5/5|self.?test' 'self-test 读数' || r=1
  has archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md 'undeterminable|rc=2' '不可判反例' || r=1
  has archive/20261219-reports-old/upstream-rebase-gates-20261204.md 'checkpatch' 'checkpatch 读数' || r=1
  has archive/20261219-reports-old/panel-v3-send-rereview-20261204.md 'drm-misc-next' 'drm-misc-next 基线' || r=1
  # 越界：在飞系列补丁冻结（只许新建目录）
  if git diff --quiet -- patches/upstream/; then echo "ok: 在飞补丁冻结"; else echo "MISS: patches/upstream 被改"; r=1; fi
  return $r
}

lane_c() {
  local r=0
  need scripts/atl-run.sh || r=1
  bash -n scripts/atl-run.sh 2>/dev/null && echo "ok: atl-run.sh 语法" || { echo "MISS: atl-run.sh 语法"; r=1; }
  need archive/20261219-reports-old/t105-atl-p1-20261204.md || r=1
  has archive/20261219-reports-old/t105-atl-p1-20261204.md '归因|六类' '六类归因' || r=1
  has archive/20261219-reports-old/t105-atl-p1-20261204.md 'APK' 'APK 读数' || r=1
  has archive/20261219-reports-old/t105-atl-p1-20261204.md '零设备|不碰设备|未碰设备' '零设备声明' || r=1
  return $r
}

case "$lane" in
  --lane\ a) lane_a; exit $? ;;
  --lane\ b) lane_b; exit $? ;;
  --lane\ c) lane_c; exit $? ;;
  all) r=0; for f in lane_a lane_b lane_c; do $f || r=1; done; echo "== gate all rc=$r"; exit $r ;;
  *) echo "用法: gate.sh [--lane a|b|c|all]"; exit 90 ;;
esac
