#!/bin/bash
# gate: 第八十七轮三 lane 验收（G 设备只读 / W1 ATL fail-fast / W2 cell-net 超时）
# 用法: bash .pi/plans/2026-12-12-r87/gate.sh [-s 跳过设备段]
set -uo pipefail
cd "$(dirname "$0")/../../.." || exit 1
FAIL=0; SKIP=0
ok(){ echo "  [ok] $*"; }
bad(){ echo "  [FAIL] $*"; FAIL=$((FAIL+1)); }
skip(){ echo "  [skip] $*"; SKIP=$((SKIP+1)); }

echo "== G 报告与判据键"
R=reports/g2-func-r87-20261212.md
if [ -f "$R" ]; then
  ok "报告在位 $R"
  for k in "service list" "am start -W" "mCurrentFocus" "widevine" "mediadrm" "No Sensors on the device" "ro.build.version.sdk" "blkio"; do
    if grep -q "$k" "$R"; then ok "判据键 '$k'"; else bad "报告缺判据键 '$k'"; fi
  done
  if grep -q "未验" "$R"; then ok "诚实标注未验项"; else bad "报告没有任何「未验」标注（可疑）"; fi
else bad "缺 $R"; fi

echo "== G 设备现查（只读，需锁）"
if [ "${1:-}" = "-s" ]; then skip "设备段被 -s 跳过"
elif ! timeout -k 5 20 scripts/device-ctl who >/dev/null 2>&1; then skip "设备不可达"
else
  out=$(timeout -k 10 120 scripts/device-lock.sh -w 60 ssh -o ConnectTimeout=8 root@192.168.7.1 \
    'echo mount=$(grep -c "binder /dev/binderfs" /proc/mounts); echo ready=$(journalctl -b --no-pager | grep -c "Android is ready")' 2>&1)
  echo "$out" | grep -q 'mount=[1-9]' && ok "binderfs 已挂载" || bad "binderfs 未挂载: $out"
  echo "$out" | grep -q 'ready=[1-9]' && ok "本 boot 有 'Android is ready'" || bad "本 boot 无 cell ready: $out"
fi

echo "== W1 ATL OpenXR fail-fast"
R=reports/atl-openxr-failfast-r87-20261212.md
if [ -f "$R" ]; then
  ok "报告在位"
  grep -q "139" "$R" && ok "保留改前阴性对照（139）" || bad "报告无改前 139 对照"
  grep -qE "XR_ERROR_RUNTIME_UNAVAILABLE" "$R" && ok "改后判据含错误码" || bad "报告无 XR_ERROR_RUNTIME_UNAVAILABLE 判据"
  grep -qE "未达成" "$R" && ok "未达成项已诚实标注" || bad "报告未诚实标注未达成项"
else bad "缺 $R"; fi
# 回归（能机检就机检：三枚语料的 verdict 文件夹必须存在且 ran_ok）
if [ -d out/atl-gap-r87 ]; then
  n=0
  for a in gles3jni demo_app ndk_sample_endless_tunnel; do
    if grep -q "attribution=ran_ok" "out/atl-gap-r87/reg-$a/$a/verdict.txt" 2>/dev/null; then n=$((n+1)); fi
  done
  [ "$n" -eq 3 ] && ok "ATL 回归 3/3 ran_ok（换 .so 未把非 XR 的 App 搞坏）" || bad "ATL 回归只有 $n/3 ran_ok"
else skip "out/atl-gap-r87 已清（回归读数只在报告 §7）"; fi
# 独立复核
if [ -f reports/r87-verify-20261212.md ]; then
  grep -qE "PASS" reports/r87-verify-20261212.md && ok "独立复核报告在位" || bad "复核报告无 PASS 行"
  grep -qE "FAIL\b.*锚点|\| \*\*FAIL\*\*" reports/r87-verify-20261212.md && bad "复核矩阵里有 FAIL 锚点" || ok "复核矩阵无 FAIL 锚点"
else skip "复核报告尚未落盘"; fi

echo "== W2 cell-net 超时加固"
S=scripts/droidloom-cell-net.sh
if bash -n "$S" 2>/dev/null; then ok "bash -n 干净"; else bad "bash -n 失败"; fi
if grep -q "date +%s\|SECONDS" "$S"; then ok "预算按挂钟"; else bad "预算未按挂钟"; fi
if grep -q "timeout" "$S"; then ok "外部调用套 timeout"; else bad "没有 timeout 包装"; fi
if [ -e "$S" ] && timeout -k 10 400 bash "$S" --selftest >/tmp/r87-cellnet-selftest.log 2>&1; then
  ok "selftest rc=0（$(grep -oE 'selftest 结果：[0-9]+ 通过 / [0-9]+ 失败' /tmp/r87-cellnet-selftest.log | tail -1)）"
else
  bad "selftest 未过或有误（见 /tmp/r87-cellnet-selftest.log）"; tail -5 /tmp/r87-cellnet-selftest.log
fi

echo "== doctor"
dout=$(timeout -k 10 300 bash scripts/check-doctor.sh 2>&1); drc=$?
found=$(echo "$dout" | grep -E "^== 汇总")
if [ -n "$found" ]; then
  echo "  $found"
  case "$found" in *FAIL=0*) ok "doctor FAIL=0" ;; *) bad "doctor 有 FAIL（rc=$drc）" ;; esac
else bad "doctor 无汇总行"; fi

echo "== gate 汇总: FAIL=$FAIL SKIP=$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
[ "$SKIP" -eq 0 ] || exit 3
exit 0
