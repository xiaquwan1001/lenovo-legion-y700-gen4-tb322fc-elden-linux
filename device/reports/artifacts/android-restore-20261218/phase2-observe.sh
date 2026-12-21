#!/bin/bash
# 第 6 步观测：BCB wipe_data reset 之后，跟踪 recovery → Android 启动，抓 adb 判据。
set -u
cd /home/xuqianhui/y700-elden || exit 1
S=HA2EXB0E
OUT=out/android-restore-20261218/phase2
LOG=reports/artifacts/android-restore-20261218/phase2-observe.log
mkdir -p "$OUT"
exec > >(tee "$LOG") 2>&1
log() { echo "[$(date +%T)] $*"; }
echo "===== phase2 observe start $(date -Is) ====="
T0=$(date +%s); MODE=timeout; LAST=""; GOTREC=0
while :; do
  EL=$(( $(date +%s) - T0 ))
  [ "$EL" -ge 900 ] && { MODE=timeout; break; }
  ADB=$(timeout -k 2 5 adb devices 2>/dev/null | awk -v s="$S" '$1==s{print $2}' | head -1)
  if [ "$ADB" = "recovery" ]; then
    if [ "$GOTREC" = 0 ]; then
      GOTREC=1
      log "+${EL}s ADB=recovery，抓现场"
      timeout -k 2 8 adb -s "$S" exec-out 'cat /proc/cmdline' > "$OUT/recovery-cmdline.txt" 2>&1 || true
      timeout -k 2 8 adb -s "$S" exec-out 'cat /tmp/recovery.log' > "$OUT/recovery-last.log" 2>&1 || true
      timeout -k 2 8 adb -s "$S" exec-out 'getprop | grep "^\[ro.boot\."' > "$OUT/recovery-props.txt" 2>&1 || true
    fi
    CUR="adb=recovery"
  elif [ "$ADB" = "device" ]; then
    BC=$(timeout -k 2 8 adb -s "$S" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n ')
    ZY=$(timeout -k 2 8 adb -s "$S" shell getprop init.svc.zygote 2>/dev/null | tr -d '\r\n ')
    BA=$(timeout -k 2 8 adb -s "$S" shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r\n ')
    SL=$(timeout -k 2 8 adb -s "$S" shell getprop ro.boot.slot_suffix 2>/dev/null | tr -d '\r\n ')
    SS=$(timeout -k 2 8 adb -s "$S" shell 'ps -A 2>/dev/null | grep -c system_server' 2>/dev/null | tr -d '\r\n ')
    CUR="adb=device boot_completed=[$BC] zygote=[$ZY] bootanim=[$BA] slot=[$SL] system_server_count=[$SS]"
    if [ "$BC" = "1" ] && [ "$ZY" = "running" ]; then
      [ "$CUR" != "$LAST" ] && log "+${EL}s $CUR"
      MODE=android; break
    fi
  else
    FB=$(timeout -k 2 5 fastboot devices 2>/dev/null | awk -v s="$S" '$1==s{print $1}' | head -1)
    SSHP=$(timeout -k 2 4 ssh -o BatchMode=yes -o ConnectTimeout=2 root@192.168.7.1 true 2>/dev/null && echo yes || echo no)
    USBN=$(lsusb 2>/dev/null | grep -cE '18d1|05c6|17ef')
    CUR="adb=none fastboot=${FB:-none} ssh=$SSHP usb=$USBN"
    if [ -n "$FB" ] && [ "$EL" -gt 60 ] && [ "$GOTREC" = 1 ]; then MODE=fastboot; [ "$CUR" != "$LAST" ] && log "+${EL}s $CUR"; break; fi
    if [ "$SSHP" = yes ] && [ "$EL" -gt 60 ]; then MODE=linux; [ "$CUR" != "$LAST" ] && log "+${EL}s $CUR"; break; fi
  fi
  if [ "$CUR" != "$LAST" ]; then log "+${EL}s $CUR"; LAST="$CUR"; fi
  sleep 5
done
echo "MODE=$MODE elapsed=$(( $(date +%s) - T0 ))s" | tee "$OUT/observe-result.txt"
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
elif [ "$MODE" = fastboot ]; then
  for v in current-slot slot-successful:a slot-unbootable:a slot-retry-count:a slot-successful:b slot-unbootable:b slot-retry-count:b; do
    timeout -k 3 8 fastboot -s "$S" getvar $v 2>&1 | grep -v '^Finished' | head -1
  done | tee "$OUT/fastboot-state.txt"
fi
echo "===== phase2 observe end $(date -Is) MODE=$MODE ====="
