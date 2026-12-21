#!/usr/bin/env bash
# r108 lane D 补读（第二锁窗）：U1 的 .sealing_reports_info / app 数据目录只读枚举（不写设备）
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-r108
ADB=10.177.0.2:5555
PKG=com.ProjectMoon.LimbusCompany
APP_DATA=/var/lib/droidloom/users/1001/data/data/data/$PKG
INFO_DIR=$APP_DATA/.sealing_reports_info
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
r(){ timeout -k 5 90 ssh elden-root "$@"; }
acell(){
  local b64
  b64=$(printf '%s\n' "$1" | base64 -w0)
  timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'echo $b64 | base64 -d | sh'" 2>&1
}

say "P2-1. sealing_reports_info on host-side storage"
{
  echo "=== ls -laR .sealing_reports_info ==="
  r "ls -laR --time-style=full-iso $INFO_DIR" 2>&1
  echo "=== find all files mtime/size (info) ==="
  r "find $INFO_DIR -type f -printf '%TY-%Tm-%TdT%TH:%TM:%TS %s %p\n' 2>/dev/null | sort" 2>&1
  echo "=== sha256 all files (info) ==="
  r "find $INFO_DIR -type f -print0 2>/dev/null | sort -z | xargs -0 -r sha256sum" 2>&1
  echo "=== cat all regular files <= 8192 bytes (info) ==="
  r "find $INFO_DIR -type f -size -8193c -print0 2>/dev/null | sort -z | xargs -0 -r -I{} sh -c 'echo \"--- {}\"; cat \"{}\"; echo'" 2>&1
  echo "=== file types/hexdump of any binary in info ==="
  r "find $INFO_DIR -type f -size -8193c -print0 2>/dev/null | xargs -0 -r -I{} sh -c 'echo \"--- {}\"; od -An -tx1 -v \"{}\" | head -5'" 2>&1
} | tee "$OUT/step2b-sealing_reports_info.log"

say "P2-2. tar .sealing_reports_info + listed app data subdirs (device read-only)"
r "tar -czf - -C $APP_DATA .sealing_reports_info" > "$OUT/sealing_reports_info.tar.gz" 2> "$OUT/sealing_reports_info.tar.err"
ls -l "$OUT/sealing_reports_info.tar.gz"; cat "$OUT/sealing_reports_info.tar.err"

say "P2-3. app data directory tree (names/sizes, bounded)"
{
  echo "=== app_payload_lib ==="
  r "ls -laR --time-style=full-iso $APP_DATA/app_payload_lib" 2>&1
  echo "=== files ==="
  r "ls -laR --time-style=full-iso $APP_DATA/files" 2>&1
  echo "=== shared_prefs ==="
  r "ls -la --time-style=full-iso $APP_DATA/shared_prefs" 2>&1
  echo "=== databases ==="
  r "ls -la --time-style=full-iso $APP_DATA/databases" 2>&1
  echo "=== cache (top) ==="
  r "ls -la --time-style=full-iso $APP_DATA/cache" 2>&1
  echo "=== du -sh each ==="
  r "du -sh $APP_DATA/app_payload_lib $APP_DATA/files $APP_DATA/shared_prefs $APP_DATA/databases $APP_DATA/cache $APP_DATA/.sealing_reports $APP_DATA/.sealing_reports_info 2>&1" 2>&1
  echo "=== find *covault* *appsec* *hkr* *seal* under user 1001 (maxdepth 8) ==="
  r "timeout -k 5 40 find /var/lib/droidloom/users/1001 -maxdepth 8 \( -iname '*covault*' -o -iname '*appsec*' -o -iname '*hkr*' -o -iname '*seal*' \) 2>/dev/null | grep -v '/.sealing_reports/' | head -200" 2>&1
  echo "=== shared_prefs xml content (if text) ==="
  r "for f in $APP_DATA/shared_prefs/*; do echo \"--- \$f\"; head -c 2000 \"\$f\"; echo; done" 2>&1
} | tee "$OUT/step2c-appdata-tree.log"

say "P2-4. cell-side check of /data/.sealing_reports_info & package data listing (adb shell uid=2000)"
acell 'echo "=== ls package dirs ==="; ls -la /data/user/0/'"$PKG"' /data/user_de/0/'"$PKG"' 2>&1
echo "=== try info dir ==="; ls -la /data/user/0/'"$PKG"'/.sealing_reports_info /data/data/'"$PKG"'/.sealing_reports_info 2>&1
echo "=== sdcard Android/data tree ==="; ls -laR /sdcard/Android/data/'"$PKG"' 2>&1 | head -60' \
  | tee "$OUT/step2d-appdata-cell.log"

say "DONE2 (read-only; no launch, no cell restart)"
