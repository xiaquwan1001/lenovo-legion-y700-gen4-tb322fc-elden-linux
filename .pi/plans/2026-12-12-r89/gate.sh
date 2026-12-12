#!/bin/bash
# gate: 第八十九轮（droidloom 64 升级 / #119 评论 / 传感器立项）
# 用法: bash .pi/plans/2026-12-12-r89/gate.sh [-s 跳过设备段]
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
FAIL=0; SKIP=0
ok(){ echo "  [ok] $*"; }
bad(){ echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }
skip(){ echo "  [skip] $*"; SKIP=$((SKIP+1)); }

echo "== 报告在位"
for R in reports/droidloom-64-land-r89-20261212.md reports/droidloom-119-comment-r89-20261212.md \
         reports/droidloom-sensors-project-r89-20261212.md TASKS/next/T131.md; do
  [ -e "$R" ] && ok "$R" || bad "缺 $R"
done

echo "== D droidloom 设备侧（release / cell / 相机）"
if [ "${1:-}" = "-s" ]; then skip "设备段被 -s 跳过"
elif ! timeout -k 5 20 scripts/device-ctl who >/dev/null 2>&1; then skip "设备不可达"
else
  OUT=$(timeout -k 10 180 scripts/device-lock.sh -w 120 ssh -o ConnectTimeout=8 root@192.168.7.1 '
    grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json
    systemctl --failed --no-legend | wc -l
    adb -s 10.177.0.2:5555 shell dumpsys media.camera 2>/dev/null | grep -m1 "Number of camera devices"
  ' 2>/dev/null | grep -v '^\[lock\]' | grep -v '^[[:space:]]*$')
  REL=$(echo "$OUT" | grep -o '"release": [0-9]*' | head -1 | grep -oE '[0-9]+$')
  FAILED=$(echo "$OUT" | grep -E '^[0-9]+$' | head -1)
  if [ "${REL:-}" = "64" ]; then ok "droidloom release = 64"; else bad "release = ${REL:-未取到}（期望 64）"; fi
  if [ "${FAILED:-}" = "0" ]; then ok "systemctl --failed = 0"; else bad "systemctl --failed = ${FAILED:-未取到}"; fi
  N=$(echo "$OUT" | grep 'Number of camera devices' | grep -oE '[0-9]+$')
  if [ "${N:-}" = "1" ]; then ok "相机设备数仍为 1"; else bad "相机设备数 = ${N:-未取到}（升级后应为 1）"; fi
fi

echo "== P #119 评论（上游回读）"
if [ -f patches-userland/droidloom-camera-stub-20261212/SENT.md ]; then ok "SENT.md 在位"; else bad "缺 SENT.md"; fi
C=$(timeout -k 20 120 gh api repos/denialwm/droidloom/issues/119 --jq '.comments' 2>/dev/null)
case "${C:-}" in
  ''|*[!0-9]*) skip "拿不到评论数（gh 不可达）" ;;
  *) [ "$C" -ge 1 ] && ok "#119 评论数 = $C（已投）" || bad "#119 评论数 = 0（未投）" ;;
esac
if [ -f reports/droidloom-119-comment-r89-20261212.md ]; then
  grep -qE "comment|评论" reports/droidloom-119-comment-r89-20261212.md && ok "报告含评论指针" || bad "报告无 comment/评论 字段"
  if [ -f out/droidloom-119/comment-body.txt ]; then
  if grep -qE "/home/xuqianhui|TB322FC|Lenovo Legion" out/droidloom-119/comment-body.txt; then bad "投出去的评论正文含本机路径/机型"
  else ok "评论正文无本机路径/机型泄漏（$(wc -c < out/droidloom-119/comment-body.txt) B）"; fi
else skip "out/droidloom-119/comment-body.txt 不在（正文本地副本未落盘）"; fi
fi

echo "== S 传感器立项件"
if [ -f TASKS/next/T131.md ]; then
  grep -q "devInitCheck" TASKS/next/T131.md && ok "含链路判据（devInitCheck）" || bad "T131 无 devInitCheck 判据"
  grep -qE "gyro|陀螺" TASKS/next/T131.md && ok "含 gyro 诚实边界" || bad "T131 无 gyro 边界"
fi

echo "== doctor"
dout=$(timeout -k 10 300 bash scripts/check-doctor.sh 2>&1)
found=$(echo "$dout" | grep -E "^== 汇总")
if [ -n "$found" ]; then echo "  $found"; case "$found" in *FAIL=0*) ok "doctor FAIL=0" ;; *) bad "doctor 有 FAIL" ;; esac
else bad "doctor 无汇总行"; fi

echo "== gate 汇总: FAIL=$FAIL SKIP=$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
[ "$SKIP" -eq 0 ] || exit 3
exit 0
