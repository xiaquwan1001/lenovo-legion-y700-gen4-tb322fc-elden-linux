#!/usr/bin/env bash
# 2026-12-04 第十轮 gate：L0 只核廉价锚点（报告在 / 声明在 / 越界 diff / 门退出码）
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 90

lane="${1:-all}"; [ "$lane" = "--lane" ] && lane="--lane ${2:-}"

need() { [ -s "$1" ] || { echo "MISS: $1 缺失或空"; return 1; }; echo "ok: $1 ($(wc -c <"$1") B)"; }
has()  { grep -qiE "$2" "$1" || { echo "MISS: $1 缺 $3"; return 1; }; echo "ok: $1 含 $3"; }

lane_a() {
  local r=0
  need archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md || r=1
  has archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md '88e8000' '88e8000 锚点' || r=1
  has archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md 'qmp-combo|qmp_combo' 'qmp-combo 锚点' || r=1
  has archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md 'rc=0|rc 0' '编译 rc 读数' || r=1
  has archive/20261219-reports-old/t101-lts72-qmpphy-gap-20261204.md '零设备|不碰设备|未碰设备' '零设备声明' || r=1
  [ -d patches/replay-20261204-lts ] && echo "ok: 补件目录在" || { echo "MISS: patches/replay-20261204-lts 未建"; r=1; }
  # 2026-12-04 第十二轮改（父代理 L0 授权）：原 `git diff --quiet -- TASKS/` 比工作区 vs index，
  # 任何后续轮次合法改 TASKS/ 都会让本断言随时间必红（台账 D6 本体）。改为按该轮自己的提交判。
  local ROUND_COMMIT=1a6f0a8f1d
  # 只许 L0 动 TASKS：断言该轮提交没有改 SSOT 数字文件（README/G1/G2），工作区状态不判
  if git show --name-only --format='' "$ROUND_COMMIT" | grep -qE '^TASKS/(README\.md|G1\.md|G2\.md)$'; then
    echo "MISS: 该轮提交改了 TASKS SSOT 数字文件"; r=1
  else echo "ok: 该轮提交未改 TASKS SSOT 数字文件（工作区不判）"; fi
  git diff --quiet -- patches/upstream/ && echo "ok: 在飞补丁冻结" || { echo "MISS: patches/upstream 被改"; r=1; }
  return $r
}

lane_b() {
  local r=0
  need archive/20261219-reports-old/vk-ledger-debt-20261204.md || r=1
  has archive/20261219-reports-old/vk-ledger-debt-20261204.md 'FAIL 20|20 →|20->|20→' '改前 FAIL=20 读数' || r=1
  if timeout 300 bash scripts/check-doctor.sh --only 05 >/tmp/gate10-b.log 2>&1; then
    echo "ok: --only 05 rc=0"; else echo "MISS: --only 05 仍红（/tmp/gate10-b.log）"; r=1; fi
  grep -qE '汇总: FAIL=0' /tmp/gate10-b.log && echo "ok: 05 汇总 FAIL=0" || { echo "MISS: 05 汇总非 FAIL=0"; r=1; }
  if git diff --quiet -- patches/upstream/; then echo "ok: 在飞补丁冻结"; else echo "MISS: patches/upstream 被改"; r=1; fi
  # 身份表必须仍在版本控制下且非空（防「清空整表」式收口）
  git ls-files --error-unmatch versions/vk-kernel-identity.tsv >/dev/null 2>&1 && echo "ok: 身份表受跟踪" || { echo "MISS: 身份表不受跟踪"; r=1; }
  local n; n=$(wc -l < versions/vk-kernel-identity.tsv 2>/dev/null || echo 0)
  [ "$n" -ge 100 ] && echo "ok: 身份表 $n 行（≥100）" || { echo "MISS: 身份表仅 $n 行（疑似被清空）"; r=1; }
  return $r
}

lane_c() {
  local r=0
  need reports/d10-monitor-20261204-e.md || r=1
  has reports/d10-monitor-20261204-e.md '零外发' '零外发声明' || r=1
  has reports/d10-monitor-20261204-e.md '窗口.*UTC' '窗口 UTC 起止' || r=1
  has reports/d10-monitor-20261204-e.md 'IMAP' 'IMAP 面' || r=1
  return $r
}

lane_d() {
  local r=0
  need reports/bot-review-sweep-20261204-e.md || r=1
  has reports/bot-review-sweep-20261204-e.md 'self.?test|自检' 'self-test 读数' || r=1
  has reports/bot-review-sweep-20261204-e.md '未核' '未核计数（诚实口径）' || r=1
  python3 -c "import ast;ast.parse(open('scripts/bot-review-check.py').read())" || { echo "MISS: bot-review-check.py 语法"; r=1; }
  if timeout 300 python3 scripts/bot-review-check.py --self-test >/tmp/gate10-d.log 2>&1; then
    echo "ok: bot-review-check --self-test rc=0"; else echo "MISS: --self-test 非 0（/tmp/gate10-d.log）"; r=1; fi
  return $r
}

case "$lane" in
  --lane\ a) lane_a; exit $? ;;
  --lane\ b) lane_b; exit $? ;;
  --lane\ c) lane_c; exit $? ;;
  --lane\ d) lane_d; exit $? ;;
  all) r=0; for f in lane_a lane_b lane_c lane_d; do $f || r=1; done; echo "== gate all rc=$r"; exit $r ;;
  *) echo "用法: gate.sh [--lane a|b|c|d|all]"; exit 90 ;;
esac
