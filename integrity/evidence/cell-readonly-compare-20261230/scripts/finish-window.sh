#!/bin/bash
# Stage 2 of the cell read-only comparison window (task t-20261230-252db4):
#  * read-only listing of cell external-storage app dir (already proven readable)
#  * remove the one tool temp file uploaded by the read-only screen status adapter
#  * final residue / who / lock-free assertions (lock-free printed by outer lock wrapper)
set -uo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(cd "$EVID/../../.." && pwd)
TAB=root@192.168.7.1
LOG="$EVID/logs"
export DEVICE_LOCK_HELD=1

step() {
	local name=$1; shift
	echo "=== [$name start $(date -u +%FT%TZ)] ==="
	{ "$@" 2>&1; echo "__STEP_RC=$?"; } > "$LOG/$name.log"
	local rc
	rc=$(grep -o '__STEP_RC=[0-9]*' "$LOG/$name.log" | tail -1 | cut -d= -f2)
	echo "[$name done $(date -u +%FT%TZ)] rc=${rc:-?}"
	return "${rc:-1}"
}

step 04-ext-listing bash -c "
ssh $TAB \"adb -s 10.177.0.2:5555 shell 'echo === files ===; ls -la /sdcard/Android/data/com.ProjectMoon.LimbusCompany/files 2>&1; echo files_rc=\\\$?; echo === cache ===; ls -la /sdcard/Android/data/com.ProjectMoon.LimbusCompany/cache 2>&1; echo cache_rc=\\\$?; echo === kill-names ===; find /sdcard/Android/data/com.ProjectMoon.LimbusCompany -maxdepth 3 -iname \\\"*kill*\\\" 2>&1 | head -20; echo === sealing-name ===; ls -ld /sdcard/Android/data/com.ProjectMoon.LimbusCompany/files/.sealing_reports 2>&1'\" 2>&1
echo '--- cell /data/local/tmp ours (should be 0; we never wrote) ---'
ssh $TAB \"adb -s 10.177.0.2:5555 shell 'ls -d /data/local/tmp/cell-readonly* 2>&1; echo cell_tmp_residue=\\\$(ls -d /data/local/tmp/cell-readonly* 2>/dev/null | wc -l)'\" 2>&1
"

step 05-cleanup-tool-tmp bash -c "
ssh $TAB 'rm -f /tmp/fixture-readback-restore.sh; echo removed_rc=\$?; ls -d /tmp/fixture-* /tmp/cell-readonly* /tmp/cell-ro-* 2>&1; echo fixture_remaining=\$(ls /tmp/fixture-* 2>/dev/null | wc -l); echo our_residue=\$(ls -d /tmp/cell-readonly-compare* /tmp/cell-ro-* 2>/dev/null | wc -l); echo tmp_listing_count=\$(ls /tmp 2>/dev/null | wc -l)'
"

step 06-final-who bash -c "
'$ROOT/device/scripts/device-ctl' who
ssh $TAB 'date -u +%FT%TZ; cat /proc/sys/kernel/random/boot_id; for f in /sys/class/drm/card0-DSI-1/dpms /sys/class/backlight/aw99706-backlight/bl_power /sys/class/graphics/fb0/blank; do echo -n \"\$f=\"; cat \$f 2>&1; done'
"
echo "FINISH STAGE DONE $(date -u +%FT%TZ)"
