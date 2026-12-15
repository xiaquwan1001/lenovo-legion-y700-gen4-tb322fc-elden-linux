#!/usr/bin/env bash
# r108 lane D 补读（第四锁窗）：只读拉取 app_payload_lib（AppSealing 运行期落盘的 payload dex）做主机静态扫描
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-r108
APP_DATA=/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
r(){ timeout -k 5 90 ssh elden-root "$@"; }

say "P4-1. app_payload_lib sha256 + small files content"
{
  echo "=== sha256 app_payload_lib ==="
  r "find $APP_DATA/app_payload_lib -type f -print0 | sort -z | xargs -0 -r sha256sum" 2>&1
  echo "=== meta / sealeh.bdc / empty_classes.dex head ==="
  r "echo '--- .meta'; cat $APP_DATA/app_payload_lib/.com_ProjectMoon_LimbusCompany.meta; echo; echo '--- sealeh.bdc hex'; od -An -tx1 -v $APP_DATA/app_payload_lib/com_ProjectMoon_LimbusCompany/sealeh.bdc; echo '--- empty_classes.dex sha'; sha256sum $APP_DATA/app_payload_lib/empty_classes.dex $APP_DATA/app_payload_lib/empty_classes.zip" 2>&1
} | tee "$OUT/step2e-app_payload_lib.log"

say "P4-2. tar app_payload_lib (device read-only)"
r "tar -czf - -C $APP_DATA app_payload_lib" > "$OUT/app_payload_lib.tar.gz" 2> "$OUT/app_payload_lib.tar.err"
ls -l "$OUT/app_payload_lib.tar.gz"; cat "$OUT/app_payload_lib.tar.err"

say "DONE4 (read-only; no launch, no cell restart)"
