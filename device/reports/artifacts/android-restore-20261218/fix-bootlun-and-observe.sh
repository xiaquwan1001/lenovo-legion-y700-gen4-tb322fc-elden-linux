#!/bin/bash
# 第 5 步：logfs 活记录定因 = `Boot lun: 2 and BootableSlot: _a do not match`（ABL FindBootableSlot）
# 修复 = 同槽 fastboot --set-active=a 触发 UFS boot LUN 2→1（PITFALLS #697 §3③），然后 reboot 观测 Android。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E; Q=/home/xuqianhui/edl/qdl/build/qdl; L=backup/official-rom-15.10.259/xbl_s_devprg_ns.melf
LOG=reports/artifacts/android-restore-20261218/fix-bootlun-observe.log
OUT=out/android-restore-20261218
mkdir -p "$OUT"
exec > >(tee "$LOG") 2>&1
log() { echo "[$(date +%T)] $*"; }
echo "===== bootlun fix + observe start $(date -Is) ====="
# 若在 EDL，先 reset 出来
if lsusb -d 05c6:9008 >/dev/null 2>&1; then
  log "in EDL -> reset"
  timeout -k 10 120 "$Q" -s ufs "$L" reset 2>&1 | tail -2 || true
fi
# 等 fastboot
FB=""
for i in $(seq 1 30); do sleep 2; FB=$(timeout -k 2 5 fastboot devices 2>/dev/null | awk -v s="$S" '$1==s{print $1}' | head -1); [ -n "$FB" ] && break; done
if [ -z "$FB" ]; then log "no fastboot; check adb/ssh"; timeout -k 2 6 adb devices; exit 2; fi
log "fastboot $FB; current=$(timeout -k 3 6 fastboot -s "$S" getvar current-slot 2>&1 | head -1)"
# 同槽 --set-active=a：只触发 boot LUN 切到 1，不交换 GUID
log "run fastboot --set-active=a (same slot -> boot LUN switch)"
timeout -k 5 30 fastboot -s "$S" --set-active=a 2>&1 | tail -3
log "after: $(timeout -k 3 6 fastboot -s "$S" getvar current-slot 2>&1 | head -1)"
# reboot 并观测 360s
timeout -k 5 30 fastboot -s "$S" reboot 2>&1 | tail -2 || true
T0=$(date +%s); MODE=timeout; LAST=""
while :; do
  EL=$(( $(date +%s) - T0 ))
  [ "$EL" -ge 360 ] && break
  ADB=$(timeout -k 2 5 adb devices 2>/dev/null | awk -v s="$S" '$1==s{print $2}' | head -1)
  if [ "$ADB" = "device" ]; then
    BC=$(timeout -k 2 8 adb -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    ZY=$(timeout -k 2 8 adb -s "$S" shell getprop init.svc.zygote 2>/dev/null | tr -d '\r\n ')
    CUR="adb=device boot_completed=[$BC] zygote=[$ZY]"
    [ "$CUR" != "$LAST" ] && { log "+${EL}s $CUR"; LAST="$CUR"; }
    if [ "$BC" = "1" ]; then MODE=android; break; fi
  else
    SSHP=$(timeout -k 2 4 ssh -o BatchMode=yes -o ConnectTimeout=3 root@192.168.7.1 true 2>/dev/null && echo yes || echo no)
    FB2=$(timeout -k 2 5 fastboot devices 2>/dev/null | awk -v s="$S" '$1==s{print $1}' | head -1)
    CUR="adb=none ssh=$SSHP fb=${FB2:-none}"
    [ "$CUR" != "$LAST" ] && { log "+${EL}s $CUR"; LAST="$CUR"; }
    if [ -n "$FB2" ] && [ "$EL" -gt 30 ]; then MODE=fastboot; break; fi
    if [ "$SSHP" = yes ] && [ "$EL" -gt 30 ]; then MODE=linux; break; fi
  fi
  sleep 5
done
echo "MODE=$MODE elapsed=$(( $(date +%s) - T0 ))s" | tee "$OUT/bootlun-result.txt"
if [ "$MODE" = android ]; then
  {
    echo "--- props ---"
    timeout -k 2 10 adb -s "$S" shell 'getprop sys.boot_completed; getprop ro.boot.slot_suffix; getprop ro.boot.veritymode; getprop init.svc.zygote; getprop init.svc.surfaceflinger; getprop init.svc.bootanim; getprop ro.build.display.id; uptime' 2>&1
    echo "--- apex/ps ---"
    timeout -k 2 10 adb -s "$S" shell 'ls -ld /apex/com.android.ondevicepersonalization 2>&1; ps -A | grep -E "system_server|zygote"' 2>&1
  } | tee "$OUT/android-state.txt"
  timeout -k 5 30 adb -s "$S" logcat -d -b all > "$OUT/android-logcat.txt" 2>&1 || true
  echo "--- logcat fatal grep ---"
  grep -iE 'FATAL EXCEPTION|System zygote died|NoClassDefFoundError|Unexpected component count' "$OUT/android-logcat.txt" | head -10 || true
fi
echo "===== bootlun fix + observe end $(date -Is) MODE=$MODE ====="
