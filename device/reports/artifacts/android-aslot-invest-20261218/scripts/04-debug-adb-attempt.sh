#!/bin/bash
# 安卓 a 槽专线 E-H（debug 补丁）：从 fastboot 进 EDL，把 5 个 4K 块（system/vendor build.prop + qcom usb rc）
# 写回 super（只改 20 KiB），reset 后抢 adb 通道抓 logcat/dmesg 定位 system_server 卡在哪。
# 用法：scripts/device-lock.sh -w 900 bash out/android-aslot-invest-20261218/04-debug-adb-attempt.sh
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; export SER=$S
OUT=out/android-aslot-invest-20261218
DP=$OUT/debug-patch
LOG=reports/artifacts/android-aslot-invest-20261218/debug-adb-attempt.log
mkdir -p "$OUT/debug" "$(dirname "$LOG")"
exec > >(tee "$LOG") 2>&1
. scripts/lib-hosttools.sh; ensure_hosttools --quiet
. scripts/lib-fastboot.sh
ADB=${ADB_BIN:-adb}
QDL=/tmp/qdl-build/qdl
LOADER=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
log() { echo "[$(date +%T)] $*"; }
wait_9008() { for i in $(seq 1 60); do sleep 2; lsusb -d 05c6:9008 >/dev/null 2>&1 && { echo "9008 up"; return 0; }; done; return 1; }

echo "===== E-H debug-adb start $(date -Is) ====="
fbdevices "$S" || { echo "!! 设备不在 fastboot（需用户按键）"; exit 2; }
fbx getvar current-slot; echo "$_FB_OUT"
fbx oem edl; echo "$_FB_OUT"
wait_9008 || { echo "!! 等不到 9008"; exit 4; }

echo "== [1] EDL 备份原始 5 块并写 debug 补丁 =="
mkdir -p "$DP/pre"
ARGS=()
while IFS=$'\t' read -r op lba fn; do
  [ -n "$op" ] || continue
  rng=${lba#0/}   # 490538
  if [ "$op" = write ]; then
    base=$(basename "$fn")
    ARGS+=(read "0/${rng}+1" "$DP/pre/${base#b_}")
    ARGS+=(write "$lba" "$fn")
    ARGS+=(read "0/${rng}+1" "$DP/$(basename "$fn" | sed 's/^b_/rb_/')")
  fi
done < "$DP/qdl_commands.txt"
timeout -k 15 300 "$QDL" -s ufs -R "$LOADER" "${ARGS[@]}" 2>&1 | tail -25
ok=1
for f in "$DP"/blocks/b_*.bin; do
  base=$(basename "$f"); rb="$DP/${base/b_/rb_}"
  if [ ! -s "$rb" ]; then echo "FAIL missing readback $rb"; ok=0; continue; fi
  if cmp -s "$f" "$rb"; then echo "OK readback $base"; else echo "FAIL readback mismatch $base"; ok=0; fi
done
[ "$ok" = 1 ] || { echo "!! readback failed, 不 reset"; exit 5; }
echo "PATCH_READBACK_OK (5 blocks = 20 KiB)"

echo "== [2] EDL reset → 观察 adb/枚举（≤300 s）=="
timeout -k 10 120 "$QDL" -s ufs "$LOADER" reset 2>&1 | tail -2 || true
T0=$(date +%s); MODE=none
while :; do
  EL=$(( $(date +%s) - T0 ))
  [ "$EL" -ge 300 ] && { MODE=timeout; break; }
  ADBL=$(timeout -k 2 6 "$ADB" devices 2>/dev/null | awk 'NR>1 && NF{print $1":"$2}' | tr '\n' ' ')
  if printf '%s' "$ADBL" | grep -q "$S"; then MODE=adb_present; break; fi
  if [ $((EL % 12)) -lt 4 ]; then
    echo "[$(date +%T)] +${EL}s adb=[$ADBL] usb=$(lsusb 2>/dev/null | grep -cE '18d1|05c6|17ef')" | tee -a "$OUT/debug/observe.log"
  fi
  sleep 4
done
echo "MODE=$MODE elapsed=$EL" | tee "$OUT/debug/result.txt"
if [ "$MODE" = adb_present ]; then
  echo "== [3] adb present: capture =="
  timeout -k 2 10 "$ADB" -s "$S" shell 'getprop sys.boot_completed; getprop ro.boot.veritymode; getprop init.svc.zygote; getprop init.svc.surfaceflinger; getprop init.svc.bootanim; uptime' | tee "$OUT/debug/state.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'ps -A | head -80' > "$OUT/debug/ps.txt" 2>&1 || true
  timeout -k 5 30 "$ADB" -s "$S" logcat -d -b all > "$OUT/debug/logcat.txt" 2>&1 || true
  timeout -k 5 20 "$ADB" -s "$S" shell 'dmesg' > "$OUT/debug/dmesg.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'dumpsys activity processes | head -80' > "$OUT/debug/dumpsys-act.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell 'dumpsys window | grep -E "mCurrentFocus|mFocusedApp" | head' > "$OUT/debug/focus.txt" 2>&1 || true
  timeout -k 2 10 "$ADB" -s "$S" shell getprop > "$OUT/debug/getprop.txt" 2>&1 || true
  echo "-- state --"; cat "$OUT/debug/state.txt"
  echo "-- focus --"; cat "$OUT/debug/focus.txt"
  echo "-- logcat errors --"; grep -iE 'FATAL|ANR in|WATCHDOG|system_server|Zygote.*died|Exception|BootAnimation|preinstall' "$OUT/debug/logcat.txt" 2>/dev/null | head -30
else
  echo "!! adb 未出现（外设枚举 usb=$(lsusb | grep -cE '18d1|05c6|17ef')）"
fi
echo "===== E-H end $(date -Is) MODE=$MODE ====="
