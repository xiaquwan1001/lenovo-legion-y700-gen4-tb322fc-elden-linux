#!/bin/bash
# gate: 第八十八轮（H49 cell-net 落位 / H50 相机枚举桩 / H48 口径更新）
# 用法: bash .pi/plans/2026-12-12-r88/gate.sh [-s 跳过设备段]
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
FAIL=0; SKIP=0
ok(){ echo "  [ok] $*"; }
bad(){ echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }
skip(){ echo "  [skip] $*"; SKIP=$((SKIP+1)); }

echo "== 报告在位"
for R in reports/h49-h50-land-r88-20261212.md reports/h48-upstream-refresh-r88-20261212.md; do
  [ -f "$R" ] && ok "$R" || { [ "${1:-}" = "-s" ] && skip "缺 $R" || bad "缺 $R"; }
done

echo "== H49 设备件 sha（主机件 = scripts/droidloom-cell-net.sh）"
HOSTSHA=$(sha256sum scripts/droidloom-cell-net.sh | awk '{print $1}')
if [ "${1:-}" = "-s" ]; then skip "设备段被 -s 跳过"
elif ! timeout -k 5 20 scripts/device-ctl who >/dev/null 2>&1; then skip "设备不可达"
else
  DEVSHA=$(timeout -k 10 120 scripts/device-lock.sh -w 300 ssh -o ConnectTimeout=8 root@192.168.7.1 'sha256sum /usr/local/sbin/droidloom-cell-net.sh' 2>/dev/null | grep -oE '^[0-9a-f]{64}' | head -1)
  if [ -n "$DEVSHA" ] && [ "$DEVSHA" = "$HOSTSHA" ]; then ok "设备件 sha = 主机件（${HOSTSHA:0:12}…）"
  else bad "设备件 sha=${DEVSHA:-?} ≠ 主机件 ${HOSTSHA:0:12}…"; fi

  echo "== H50 cell 相机设备数"
  N=$(timeout -k 15 180 scripts/device-lock.sh -w 300 ssh -o ConnectTimeout=8 root@192.168.7.1 \
        'adb -s 10.177.0.2:5555 shell dumpsys media.camera' 2>/dev/null | grep -m1 'Number of camera devices' | grep -oE '[0-9]+$')
  if [ "${N:-}" = "1" ]; then ok "Number of camera devices = 1"
  else bad "Number of camera devices = ${N:-未取到}（期望 1）"; fi
fi

echo "== H48 口径（报告必须给四路现查，且不许把「7.0」当既有事实）"
if [ -f reports/h48-upstream-refresh-r88-20261212.md ]; then
  grep -qE "releases|tags" reports/h48-upstream-refresh-r88-20261212.md && ok "含 releases/tags 现查" || bad "报告无 releases/tags 现查"
  grep -qE "0\.1\.0-6[0-9]|0\.1\.0-7[0-9]|最大" reports/h48-upstream-refresh-r88-20261212.md && ok "给出代次数字" || bad "报告无代次数字"
else skip "H48 报告未落盘"; fi

echo "== PI 口径（用户 2026-12-12：暂不做）"
grep -q "暂不做" TASKS/next/T113.md 2>/dev/null && ok "T113 已记「暂不做」" || skip "T113 未记「暂不做」（若 U lane 未落盘则 SKIP）"

echo "== doctor"
dout=$(timeout -k 10 300 bash scripts/check-doctor.sh 2>&1)
found=$(echo "$dout" | grep -E "^== 汇总")
if [ -n "$found" ]; then
  echo "  $found"
  case "$found" in *FAIL=0*) ok "doctor FAIL=0" ;; *) bad "doctor 有 FAIL" ;; esac
else bad "doctor 无汇总行"; fi

echo "== gate 汇总: FAIL=$FAIL SKIP=$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
[ "$SKIP" -eq 0 ] || exit 3
exit 0
