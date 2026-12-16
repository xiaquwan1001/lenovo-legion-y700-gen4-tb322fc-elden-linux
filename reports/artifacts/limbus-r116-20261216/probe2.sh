#!/usr/bin/env bash
# r116 lane B (LIMBUS-U124) 附加只读修正窗：修正 probe.sh U4 的非零地址计数正则（原正则把 0000… 也算进非零）
# 只读；主采集（U1/U2/U4）已在 probe.sh 单窗完成，本窗只补计数。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-u124-r116-20261216
ADB=10.177.0.2:5555
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
acell(){
  local b64
  b64=$(printf '%s\n' "$1" | base64 -w0)
  timeout -k 5 120 ssh elden-root "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'echo $b64 | base64 -d | sh'" 2>&1
}
say "0. lock evidence"
timeout -k 5 20 scripts/device-lock.sh --status 2>&1 | tee "$OUT/step12-lock.log"
say "1. U4 cell corrected counts (read-only)"
acell 'echo "=== cell /proc/kallsyms addr counts ==="
echo "total=$(wc -l < /proc/kallsyms)"
echo "zero_addr=$(awk "\$1==\"0000000000000000\"{n++} END{print n+0}" /proc/kallsyms)"
echo "nonzero_addr=$(awk "\$1!=\"0000000000000000\"{n++} END{print n+0}" /proc/kallsyms)"
echo "=== cell rust token breakdown ==="
echo "rust_raw=$(grep -ic rust /proc/kallsyms)"
echo "rust_with_trust=$(grep -i rust /proc/kallsyms | grep -ic trust)"
echo "rust_no_trust=$(grep -i rust /proc/kallsyms | grep -iv trust | wc -l)"
echo "rust_real_syms=$(grep -i rust /proc/kallsyms | grep -iv trust | grep -cE "rust_binder|rust_helper|_RN|__rust__")"
echo "=== cell /proc/modules addr counts ==="
echo "total=$(wc -l < /proc/modules)"
echo "zero_addr=$(awk "\$NF==\"0x0000000000000000\"{n++} END{print n+0}" /proc/modules)"
echo "nonzero_addr=$(awk "\$NF!=\"0x0000000000000000\"{n++} END{print n+0}" /proc/modules)"
echo "=== cell /proc/modules full ==="
cat /proc/modules' | tee "$OUT/step12-U4-cell-fix.log"
say "2. device state re-check"
timeout -k 5 60 ssh elden-root 'uname -r; echo "systemctl_failed=$(systemctl --failed --no-legend | wc -l)"; echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"' 2>&1 | tee "$OUT/step12-device-recheck.log"
say "DONE (read-only)"
