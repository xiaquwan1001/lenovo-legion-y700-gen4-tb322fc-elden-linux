#!/usr/bin/env bash
# r116 lane B (LIMBUS-U124)：r96 未测零改动只读三件 U1/U2/U4（同一次 device-lock 窗）
# 边界：只读、不 launch limbus、不重启 cell、不写设备盘；写面只在本机 out/limbus-u124-r116-20261216/。
# 全程由 scripts/device-lock.sh -w 1200 持锁调用；每次外部命令套 timeout -k。
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-u124-r116-20261216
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
  timeout -k 5 120 ssh elden-root "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'echo $b64 | base64 -d | sh'" 2>&1
}

say "0. lock evidence / host date"
{
  echo "=== nested device-lock --status (must show BUSY + holder) ==="
  timeout -k 5 20 scripts/device-lock.sh --status 2>&1
  echo "=== host date -u / uname ==="
  date -u; uname -a
} | tee "$OUT/step0-lock.log"

say "1. device identity (read-only)"
r 'uname -r; uptime; echo "systemctl_failed=$(systemctl --failed --no-legend | wc -l)"; echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"' 2>&1 | tee "$OUT/step1-device-id.log"

say "2. tool availability on device host"
{
  echo "=== root: which adb droidloomctl ==="
  r 'command -v adb; command -v droidloomctl' 2>&1
  echo "=== elden(1001): which adb droidloomctl ==="
  u 'command -v adb; command -v droidloomctl' 2>&1
} | tee "$OUT/step2-tools.log"

say "3. cell status gate (read-only)"
{
  echo "=== droidloomctl status (root) ==="
  r 'timeout -k 5 60 droidloomctl status' 2>&1
  echo "=== droidloomctl status (user 1001) ==="
  u 'timeout -k 5 60 droidloomctl status' 2>&1
  echo "=== adb devices -l (root) ==="
  r "ADB_GUARD_TIMEOUT=40 adb devices -l" 2>&1
} | tee "$OUT/step3-cell-status.log"

READY=$(r 'timeout -k 5 60 droidloomctl status' 2>&1; u 'timeout -k 5 60 droidloomctl status' 2>&1)
if ! printf '%s' "$READY" | grep -q 'Android is ready'; then
  say "CELL_NOT_READY: droidloomctl status 未报 Android is ready；按只读边界停止。"
  echo "CELL_NOT_READY" > "$OUT/CELL_NOT_READY"
  exit 0
fi

say "4. cell basic state (read-only)"
acell 'echo "uid=$(id)"
echo "sys.boot_completed=$(getprop sys.boot_completed)"
echo "ro.product.name=$(getprop ro.product.name)"
echo "ro.build.version.release=$(getprop ro.build.version.release)"
echo "getenforce=$(getenforce)"
echo "pidof_limbus=$(pidof '"$PKG"' 2>/dev/null)"' | tee "$OUT/step4-cell-basic.log"

say "5. U1 sealing_reports on host-side droidloom storage"
{
  echo "=== ls -laR REP_ROOT ==="
  r "ls -laR --time-style=full-iso $REP_ROOT" 2>&1
  echo "=== find all files mtime/size ==="
  r "find $REP_ROOT -type f -printf '%TY-%Tm-%TdT%TH:%TM:%TS %s %p\n' 2>/dev/null | sort" 2>&1
  echo "=== sha256 all files ==="
  r "find $REP_ROOT -type f -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum" 2>&1
  echo "=== extension counts ==="
  r "find $REP_ROOT -type f -printf '%f\n' 2>/dev/null | sed 's/.*\(\.[a-zA-Z0-9_]\{1,\}\)\$/\1/' | sort | uniq -c | sort -rn" 2>&1
  echo "=== file count ==="
  r "find $REP_ROOT -type f 2>/dev/null | wc -l" 2>&1
  echo "=== app data top-level ==="
  r "ls -la --time-style=full-iso $APP_DATA" 2>&1
  echo "=== find sealing* under droidloom user 1001 (maxdepth 8) ==="
  r "timeout -k 5 40 find /var/lib/droidloom/users/1001 -maxdepth 8 -iname '*sealing*' 2>/dev/null | head -200" 2>&1
  echo "=== find sealing* under /var/lib/droidloom (maxdepth 6) ==="
  r "timeout -k 5 40 find /var/lib/droidloom -maxdepth 6 -iname '*sealing*' 2>/dev/null | head -200" 2>&1
  echo "=== find sealing* under /data (maxdepth 5) ==="
  r "timeout -k 5 30 find /data -maxdepth 5 -iname '*sealing*' 2>/dev/null | head -100" 2>&1
} | tee "$OUT/step5-U1-host.log"

say "6. U1 tar sealing_reports dir (device read-only, local write to out/)"
r "tar -czf - -C $(dirname $REP_ROOT) .sealing_reports" > "$OUT/sealing_reports.tar.gz" 2> "$OUT/sealing_reports.tar.err"
ls -l "$OUT/sealing_reports.tar.gz"; cat "$OUT/sealing_reports.tar.err"
r "tar -czf - -C $(dirname $REP_ROOT) .sealing_reports_info" > "$OUT/sealing_reports_info.tar.gz" 2> "$OUT/sealing_reports_info.tar.err"
ls -l "$OUT/sealing_reports_info.tar.gz"; cat "$OUT/sealing_reports_info.tar.err"

say "7. U1 cell-side sealing_reports paths (via adb shell, read-only)"
acell 'echo "=== cell uid ==="; id
echo "=== package data paths ==="
for d in /data/data/'"$PKG"' /data/user/0/'"$PKG"' /data/user_de/0/'"$PKG"' /sdcard/Android/data/'"$PKG"'; do echo "-- $d"; ls -ld "$d" 2>&1; done
echo "=== cell ls app .sealing_reports attempt ==="
ls -laR /data/user/0/'"$PKG"'/.sealing_reports /data/data/'"$PKG"'/.sealing_reports 2>&1 | head -40
echo "=== cell find sealing* in /data /sdcard (maxdepth 8) ==="
find /data -maxdepth 8 -iname "*sealing*" 2>/dev/null | head -50
find /sdcard /storage -maxdepth 8 -iname "*sealing*" 2>/dev/null | head -50' \
  | tee "$OUT/step7-U1-cell.log"

say "8. U2 pm list packages (cell-side, full)"
r "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages -f'" > "$OUT/pm-list-packages-f.txt" 2> "$OUT/pm-list-packages-f.err"
r "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages -3'" > "$OUT/pm-list-packages-3.txt" 2> "$OUT/pm-list-packages-3.err"
r "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'pm list packages'" > "$OUT/pm-list-packages.txt" 2> "$OUT/pm-list-packages.err"
wc -l "$OUT"/pm-list-packages*.txt; cat "$OUT"/pm-list-packages*.err

say "9. U4 cell-side /proc/modules /proc/kallsyms /sys/module + brand grep"
acell 'echo "=== cell /proc/version ==="; cat /proc/version
echo "=== cell /proc/cmdline ==="; cat /proc/cmdline
echo "=== cell /proc/modules ls -l ==="; ls -l /proc/modules 2>&1
echo "=== cell /proc/modules wc -l ==="; wc -l /proc/modules 2>&1
echo "=== cell /proc/modules head -40 ==="; head -40 /proc/modules 2>&1
echo "=== cell /proc/modules sha256 ==="; sha256sum /proc/modules 2>&1
echo "=== cell /proc/kallsyms ls -l ==="; ls -l /proc/kallsyms 2>&1
echo "=== cell /proc/kallsyms wc -l ==="; wc -l /proc/kallsyms 2>&1
echo "=== cell /proc/kallsyms head -5 ==="; head -5 /proc/kallsyms 2>&1
echo "=== cell /proc/kallsyms non-zero addr count ==="; grep -c "^[0-9a-f]\{16\} [tTrRdDbB] " /proc/kallsyms 2>&1
echo "=== cell /sys/module ls ==="; ls /sys/module 2>&1 | head -5; echo "sys_module_count=$(ls /sys/module 2>&1 | wc -l)"
echo "=== cell /sys top-level ==="; ls /sys 2>&1 | tr "\n" " "; echo
echo "=== cell grep brand in /proc/modules (count) ==="; for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/modules 2>/dev/null)"; done
echo "=== cell grep brand in /proc/modules (lines) ==="; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/modules 2>&1 | head -40
echo "=== cell grep brand in /proc/kallsyms (count) ==="; for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/kallsyms 2>/dev/null)"; done
echo "=== cell grep brand in /proc/kallsyms (lines) ==="; grep -iE "droidloom|elden|kernelsu|sukisu|rust" /proc/kallsyms 2>&1 | head -20
echo "=== cell grep brand in /sys/module ==="; ls /sys/module 2>&1 | grep -iE "droidloom|elden|kernelsu|sukisu|rust" 2>&1; echo "rc=$?"
echo "=== cell /proc/sys/kernel/kptr_restrict ==="; cat /proc/sys/kernel/kptr_restrict 2>&1
echo "=== cell /proc/sys/kernel/tainted ==="; cat /proc/sys/kernel/tainted 2>&1' \
  | tee "$OUT/step9-U4-cell.log"

say "10. U4 host-side counterpart (comparison baseline)"
{
  echo "=== host /proc/version ==="; r 'cat /proc/version' 2>&1
  echo "=== host /proc/cmdline ==="; r 'cat /proc/cmdline' 2>&1
  echo "=== host /proc/modules wc -l ==="; r 'wc -l /proc/modules' 2>&1
  echo "=== host /proc/modules sha256 ==="; r 'sha256sum /proc/modules' 2>&1
  echo "=== host /proc/modules head -10 ==="; r 'head -10 /proc/modules' 2>&1
  echo "=== host /proc/kallsyms wc -l ==="; r 'wc -l /proc/kallsyms' 2>&1
  echo "=== host /proc/kallsyms head -5 ==="; r 'head -5 /proc/kallsyms' 2>&1
  echo "=== host /sys/module count ==="; r 'ls /sys/module | wc -l' 2>&1
  echo "=== host grep brand in /proc/modules ==="; r 'for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/modules 2>/dev/null)"; done' 2>&1
  echo "=== host grep brand in /proc/kallsyms ==="; r 'for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/kallsyms 2>/dev/null)"; done' 2>&1
  echo "=== host grep brand in /sys/module ==="; r 'ls /sys/module | grep -iE "droidloom|elden|kernelsu|sukisu|rust" 2>&1; echo "rc=$?"' 2>&1
  echo "=== host kptr_restrict / tainted ==="; r 'cat /proc/sys/kernel/kptr_restrict /proc/sys/kernel/tainted' 2>&1
} | tee "$OUT/step10-U4-host.log"

say "11. closing read-only checks (device state unchanged)"
{
  echo "=== nested device-lock --status (still held) ==="
  timeout -k 5 20 scripts/device-lock.sh --status 2>&1
  echo "=== device identity re-check ==="
  r 'uname -r; echo "systemctl_failed=$(systemctl --failed --no-legend | wc -l)"; echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"' 2>&1
  echo "=== droidloomctl status re-check ==="
  u 'timeout -k 5 60 droidloomctl status' 2>&1
} | tee "$OUT/step11-closing.log"

say "DONE (read-only; no launch, no cell restart, no device write)"
