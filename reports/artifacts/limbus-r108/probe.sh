#!/usr/bin/env bash
# r108 lane D (LIMBUS-EVIDENCE0)：droidloom cell 上 r96 未测零改动只读三件（U1/U2/U4）+ U6（可选）
# 边界：只读、不 launch limbus、不重启 cell、不写设备盘；写面只在本机 out/limbus-r108/。
# 全程由 scripts/device-lock.sh 持锁调用。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-r108
ADB=10.177.0.2:5555
PKG=com.ProjectMoon.LimbusCompany
APP_DATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
REP_ROOT=$APP_DATA/.sealing_reports

say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
r(){ timeout -k 5 90 ssh elden-root "$@"; }
u(){ timeout -k 5 90 ssh elden "$@"; }
# 把 cell 侧 shell 脚本 base64 后经 adb shell 执行，避免多层 ssh 引号地狱
acell(){
  local b64
  b64=$(printf '%s\n' "$1" | base64 -w0)
  timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'echo $b64 | base64 -d | sh'" 2>&1
}

say "0. host date / identity"; date -u; uname -a

say "1. device identity (read-only)"
r 'uname -r; uptime; systemctl --failed --no-legend | wc -l; cat /proc/sys/kernel/random/boot_id' 2>&1

say "2. droidloomctl status / adb devices / cell ready gate"
{
  echo "=== droidloomctl status ==="
  u 'timeout -k 5 60 droidloomctl status' 2>&1
  echo "=== adb devices ==="
  timeout -k 5 60 ssh elden "ADB_GUARD_TIMEOUT=40 adb -s $ADB devices" 2>&1
  timeout -k 5 60 ssh elden "ADB_GUARD_TIMEOUT=40 adb devices -l" 2>&1
} | tee "$OUT/step0-status.log"

READY=$(u 'timeout -k 5 60 droidloomctl status' 2>&1)
if ! printf '%s' "$READY" | grep -q 'Android is ready'; then
  say "CELL_NOT_READY: droidloomctl status 未报 Android is ready；按只读边界停止。"
  echo "CELL_NOT_READY" > "$OUT/CELL_NOT_READY"
  exit 0
fi

say "3. cell basic state (read-only)"
acell 'id; echo "---"; getprop sys.boot_completed; getprop ro.product.name; getprop ro.build.version.release; getenforce; echo "pidof_limbus=$(pidof '"$PKG"' 2>/dev/null)"; echo "which_base64=$(command -v base64)"' \
  | tee "$OUT/step1-cell-basic.log"

say "4. U1 sealing_reports on host-side droidloom storage"
{
  echo "=== ls -laR REP_ROOT ==="
  r "ls -laR --time-style=full-iso $REP_ROOT" 2>&1
  echo "=== find all files mtime/size ==="
  r "find $REP_ROOT -type f -printf '%TY-%Tm-%TdT%TH:%TM:%TS %s %p\n' 2>/dev/null | sort" 2>&1
  echo "=== sha256 all files ==="
  r "find $REP_ROOT -type f -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum" 2>&1
  echo "=== extension counts ==="
  r "find $REP_ROOT -type f -printf '%f\n' 2>/dev/null | sed 's/.*\(\.[a-zA-Z0-9_]\{1,\}\)\$/\1/' | sort | uniq -c | sort -rn" 2>&1
  echo "=== app data top-level ==="
  r "ls -la --time-style=full-iso $APP_DATA" 2>&1
  echo "=== find sealing* under droidloom user 1001 (maxdepth 8) ==="
  r "timeout -k 5 40 find /var/lib/droidloom/users/1001 -maxdepth 8 -iname '*sealing*' 2>/dev/null | head -200" 2>&1
  echo "=== find sealing* under /var/lib/droidloom (maxdepth 6) ==="
  r "timeout -k 5 40 find /var/lib/droidloom -maxdepth 6 -iname '*sealing*' 2>/dev/null | head -200" 2>&1
  echo "=== find sealing* under /data (maxdepth 5, any droidloom data dirs) ==="
  r "timeout -k 5 30 find /data -maxdepth 5 -iname '*sealing*' 2>/dev/null | head -100" 2>&1
} | tee "$OUT/step2-U1-host.log"

say "5. U1 tar sealing_reports dir (device read-only, host-side write to out/)"
r "tar -czf - -C $(dirname $REP_ROOT) .sealing_reports" > "$OUT/sealing_reports.tar.gz" 2> "$OUT/sealing_reports.tar.err"
ls -l "$OUT/sealing_reports.tar.gz"; cat "$OUT/sealing_reports.tar.err"

say "6. U1 cell-side sealing_reports paths (via adb shell)"
acell 'echo "=== cell uid/pid ==="; id
echo "=== package data paths ==="
for d in /data/data/'"$PKG"' /data/user/0/'"$PKG"' /data/user_de/0/'"$PKG"' /data/app/*/'"$PKG"'*/ /sdcard/Android/data/'"$PKG"'; do echo "-- $d"; ls -ld "$d" 2>&1; done
echo "=== cell find sealing* in /data /sdcard (maxdepth 8) ==="
find /data -maxdepth 8 -iname "*sealing*" 2>/dev/null | head -100
find /data/user_de -maxdepth 8 -iname "*sealing*" 2>/dev/null | head -50
find /sdcard /storage -maxdepth 8 -iname "*sealing*" 2>/dev/null | head -50
echo "=== cell ls app .sealing_reports attempt ==="
ls -laR /data/user/0/'"$PKG"'/.sealing_reports /data/data/'"$PKG"'/.sealing_reports 2>&1 | head -80' \
  | tee "$OUT/step3-U1-cell.log"

say "7. U2 pm list packages (cell-side, full)"
timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages -f'" > "$OUT/pm-list-packages-f.txt" 2> "$OUT/pm-list-packages-f.err"
timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages -3'" > "$OUT/pm-list-packages-3.txt" 2> "$OUT/pm-list-packages-3.err"
timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages'" > "$OUT/pm-list-packages.txt" 2> "$OUT/pm-list-packages.err"
wc -l "$OUT"/pm-list-packages*.txt; cat "$OUT"/pm-list-packages*.err

say "8. U4 cell-side /proc/modules /proc/kallsyms /sys/module + brand grep"
acell 'echo "=== cell /proc/version ==="; cat /proc/version
echo "=== cell /proc/cmdline ==="; cat /proc/cmdline
echo "=== cell /proc/modules wc -l ==="; wc -l /proc/modules 2>&1
echo "=== cell /proc/modules head -40 ==="; head -40 /proc/modules 2>&1
echo "=== cell /proc/kallsyms wc -l ==="; wc -l /proc/kallsyms 2>&1
echo "=== cell /proc/kallsyms head -5 ==="; head -5 /proc/kallsyms 2>&1
echo "=== cell /sys/module count ==="; ls /sys/module 2>&1 | wc -l
echo "=== cell /sys/module list ==="; ls /sys/module 2>&1 | tr "\n" " "; echo
echo "=== cell grep brand in /proc/modules (count) ==="; grep -icE "droidloom|elden|kernelsu|sukisu|rust" /proc/modules 2>&1
echo "=== cell grep brand in /proc/modules (lines) ==="; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/modules 2>&1 | head -40
echo "=== cell grep brand in /proc/kallsyms (count) ==="; grep -icE "droidloom|elden|kernelsu|sukisu|rust" /proc/kallsyms 2>&1
echo "=== cell grep brand in /proc/kallsyms (lines) ==="; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/kallsyms 2>&1 | head -40
echo "=== cell grep brand in /sys/module ==="; ls /sys/module 2>&1 | grep -iE "droidloom|elden|kernelsu|sukisu|rust" 2>&1
echo "=== cell /proc/sys/kernel/kptr_restrict ==="; cat /proc/sys/kernel/kptr_restrict 2>&1
echo "=== cell /proc/sys/kernel/tainted ==="; cat /proc/sys/kernel/tainted 2>&1' \
  | tee "$OUT/step4-U4-cell.log"

say "9. U4 host-side counterpart (comparison baseline)"
{
  echo "=== host /proc/version ==="; r 'cat /proc/version' 2>&1
  echo "=== host /proc/cmdline ==="; r 'cat /proc/cmdline' 2>&1
  echo "=== host /proc/modules wc -l ==="; r 'wc -l /proc/modules' 2>&1
  echo "=== host /proc/modules head -40 ==="; r 'head -40 /proc/modules' 2>&1
  echo "=== host /proc/kallsyms wc -l ==="; r 'wc -l /proc/kallsyms' 2>&1
  echo "=== host /proc/kallsyms head -5 ==="; r 'head -5 /proc/kallsyms' 2>&1
  echo "=== host /sys/module count ==="; r 'ls /sys/module' 2>&1 | wc -l
  echo "=== host /sys/module list ==="; r 'ls /sys/module | tr "\n" " "; echo' 2>&1
  echo "=== host grep brand in /proc/modules (count+lines) ==="; r 'grep -icE "droidloom|elden|kernelsu|sukisu|rust" /proc/modules; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/modules | head -40' 2>&1
  echo "=== host grep brand in /proc/kallsyms (count+lines) ==="; r 'grep -icE "droidloom|elden|kernelsu|sukisu|rust" /proc/kallsyms; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/kallsyms | head -40' 2>&1
  echo "=== host grep brand in /sys/module ==="; r 'ls /sys/module | grep -iE "droidloom|elden|kernelsu|sukisu|rust"' 2>&1
  echo "=== host kptr_restrict / tainted ==="; r 'cat /proc/sys/kernel/kptr_restrict /proc/sys/kernel/tainted' 2>&1
} | tee "$OUT/step4-U4-host.log"

say "10. U6 TracerPid baseline (cell shell + existing procs, no limbus launch)"
acell 'echo "=== adb shell self ==="; grep -E "^(Name|Pid|PPid|TracerPid):" /proc/self/status 2>&1
echo "=== selected existing procs ==="
for p in 1 $(pidof system_server 2>/dev/null) $(pidof adbd 2>/dev/null) $(pidof zygote64 2>/dev/null); do
  echo "-- pid=$p comm=$(cat /proc/$p/comm 2>/dev/null)"
  grep -E "^(Name|Pid|PPid|TracerPid):" /proc/$p/status 2>&1
done
echo "=== scan all cell /proc/*/status for non-zero TracerPid ==="
tot=0; nz=0
for f in /proc/[0-9]*/status; do
  tot=$((tot+1))
  t=$(grep -m1 "^TracerPid:" "$f" 2>/dev/null | awk "{print \$2}")
  if [ -n "$t" ] && [ "$t" != "0" ]; then nz=$((nz+1)); echo "NONZERO $f $(grep -m1 ^Name: "$f" 2>/dev/null) TracerPid=$t"; fi
done
echo "tracer_scan total_status_files=$tot nonzero=$nz"' \
  | tee "$OUT/step5-U6-tracerpid-cell.log"

say "11. U6 host-side TracerPid baseline (shell + init)"
{
  echo "=== host shell self ==="
  r 'grep -E "^(Name|Pid|PPid|TracerPid):" /proc/self/status; for p in 1; do echo "-- pid=$p $(cat /proc/$p/comm 2>/dev/null)"; grep -E "^(Name|Pid|PPid|TracerPid):" /proc/$p/status; done' 2>&1
} | tee "$OUT/step5-U6-tracerpid-host.log"

say "12. recent logcat AppSealing lines (read-only, context/baseline)"
acell 'logcat -d -t 400 2>/dev/null | grep -iE "AppSealing|Kill Process|LimbusCompany" | tail -n 15' \
  | tee "$OUT/step6-logcat-tail.log"

say "DONE (read-only; no launch, no cell restart)"
