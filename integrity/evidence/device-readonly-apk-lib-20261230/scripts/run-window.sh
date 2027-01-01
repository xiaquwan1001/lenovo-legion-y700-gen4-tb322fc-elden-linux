#!/bin/bash
# Host-side driver: read-only window pulling cell Limbus base.apk / split_config +
# cell libandroid_runtime.so, then read-only ZUXOS slot-a libandroid_runtime/libc sha,
# then back to Linux _b with screen-teardown / residue / lock assertions.
# Task: t-20261230-bee2c1. MUST be launched under device/scripts/device-lock.sh
# (whole window holds the lock; DEVICE_LOCK_HELD=1).
# Zero writes to device partitions/config; cell access strictly read-only;
# never touches other adb serials (P40 / vivo); never touches .sealing_reports.
set -uo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
# Post-run guard: preserve the original capture and never replay its cleanup.
if [[ -e "$EVID/raw/window-meta.txt" ]]; then
	echo 'Archived device window. Use python3 scripts/verify-host.py for offline verification.' >&2
	exit 64
fi
ROOT=$(cd "$EVID/../../.." && pwd)
CTL="$ROOT/device/scripts/device-ctl"
OUT="$ROOT/device/out/limbus-apk-20261230"
LOG="$EVID/logs"
RAW="$EVID/raw"
TAB=${TAB:-root@192.168.7.1}
CELL_ADB="adb -s 10.177.0.2:5555"
PKG=com.ProjectMoon.LimbusCompany

EXP_BASE_SIZE=34559864
EXP_BASE_SHA=27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df
EXP_CFG_SIZE=70592496
EXP_CFG_SHA=a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18
EXP_Z_LR_SIZE=3105472
EXP_Z_LR_SHA=0bc74694edb1e6beeaf83a5fcef702056a169894185ba472c83534b7685389cf
EXP_Z_LIBC_SHA=62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970
EXP_CELL_LIBC_SHA=ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6

if [ "${DEVICE_LOCK_HELD:-0}" != 1 ]; then
	echo "[run-window] ❌ must be launched under device/scripts/device-lock.sh (DEVICE_LOCK_HELD!=1)" >&2
	exit 90
fi

mkdir -p "$LOG" "$RAW" "$EVID/effects" "$OUT"
WSTART=$(date -u +%FT%TZ)
echo "window_start=$WSTART pid=$$" > "$RAW/window-meta.txt"

step() {
	local name=$1; shift
	echo "=== [$name start $(date -u +%FT%TZ)] ==="
	{ "$@" 2>&1; echo "__STEP_RC=$?"; } > "$LOG/$name.log"
	local rc
	rc=$(grep -o '__STEP_RC=[0-9]*' "$LOG/$name.log" | tail -1 | cut -d= -f2)
	echo "[$name done $(date -u +%FT%TZ)] rc=${rc:-?}"
	return "${rc:-1}"
}

sshx() { timeout 20 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "$@"; }

screen_readback() {
	sshx 'for f in /sys/class/drm/card*-DSI-*/dpms /sys/class/backlight/*/bl_power /sys/class/backlight/*/actual_brightness /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>&1)"; done' 2>&1
}

# ---------- 00 preflight (Linux _b read-only) ----------
echo "=== [00-preflight $(date -u +%FT%TZ)] ==="
{
	echo "preflight_utc=$(date -u +%FT%TZ)"
	echo "DEVICE_LOCK_HELD=$DEVICE_LOCK_HELD"
	echo "--- device-lock --status (self-held => BUSY expected) ---"
	"$ROOT/device/scripts/device-lock.sh" --status 2>&1 || true
	echo "--- device-ctl who ---"
	timeout 30 "$CTL" who 2>&1 || true
	echo "--- adb devices -l (host snapshot; other devices NOT touched) ---"
	timeout 10 adb devices -l 2>&1 || true
	echo "--- tablet identity ---"
	sshx 'echo boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1); echo uname=$(uname -a 2>&1); echo uptime=$(uptime 2>&1); echo qbootctl_c=$(qbootctl -c 2>&1); echo qbootctl_n_b=$(qbootctl -n b 2>&1 | tr "\n" "|"); echo qbootctl_n_a=$(qbootctl -n a 2>&1 | tr "\n" "|"); echo slot_cmdline=$(tr " " "\n" < /proc/cmdline | grep -E "androidboot.slot_suffix|androidboot.serialno" | tr "\n" " ")' 2>&1 || true
} > "$LOG/00-preflight.log" 2>&1
echo "[00-preflight done $(date -u +%FT%TZ)]"
screen_readback > "$EVID/effects/screen-status-pre.txt" 2>&1 || true
sshx 'ls -1A /tmp 2>/dev/null | sort' > "$RAW/tablet-tmp-pre-switch.txt" 2>&1 || true
echo "tablet_tmp_pre_switch_count=$(wc -l < "$RAW/tablet-tmp-pre-switch.txt")" >> "$RAW/window-meta.txt"

# ---------- 01 cell read-only capture ----------
echo "=== [01-cell-capture $(date -u +%FT%TZ)] ==="
timeout 300 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" 'sh -s' < "$EVID/scripts/cell-capture.sh" > "$LOG/01-cell-capture.log" 2>&1
C1_RC=$?
echo "cell_capture_rc=$C1_RC" >> "$RAW/window-meta.txt"
echo "[01-cell-capture done $(date -u +%FT%TZ)] rc=$C1_RC"
BASE=$(sed -n 's/^BASE=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)
CFG=$(sed -n 's/^CFG=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)
CELL_LR_REAL=$(sed -n 's/^readlink_f=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)
CELL_LR_LINK=$(sed -n 's/^readlink=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)
CELL_LIBC_SHA=$(sed -n 's/^apex_libc_sha256=\([0-9a-f]\{64\}\).*/\1/p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)
CELL_TMP_LS=$(sed -n '/^--- cell \/data\/local\/tmp listing/,/^--- cell identity/p' "$LOG/01-cell-capture.log" | grep -v '^---' | tr -d '\r')
echo "cell_base_path=$BASE" >> "$RAW/window-meta.txt"
echo "cell_cfg_path=$CFG" >> "$RAW/window-meta.txt"
echo "cell_lr_real=$CELL_LR_REAL" >> "$RAW/window-meta.txt"
echo "cell_lr_link=$CELL_LR_LINK" >> "$RAW/window-meta.txt"
echo "cell_lr_real=$CELL_LR_REAL" > "$RAW/cell-lr-path.txt"
echo "cell_lr_link=$CELL_LR_LINK" >> "$RAW/cell-lr-path.txt"
if [ -z "$BASE" ] || [ -z "$CFG" ]; then
	echo "HALT: pm path did not yield base/split_config paths" | tee -a "$RAW/window-meta.txt"
	touch "$RAW/APK-MISMATCH.txt"
	echo "reason=missing_pm_path base='$BASE' cfg='$CFG'" >> "$RAW/APK-MISMATCH.txt"
	exit 2
fi

# ---------- 02 copy cell APKs to host device/out (ignored dir) ----------
echo "=== [02-copy-cell-apks $(date -u +%FT%TZ)] ==="
copy_cell_to_ignored() {
	local src=$1 dst=$2 label=$3 t0 t1 rc
	t0=$(date +%s)
	echo "[copy] $label src=$src dst=$dst"
	timeout 900 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -o ServerAliveInterval=15 "$TAB" \
		"$CELL_ADB exec-out cat '$src'" > "$dst"
	rc=$?
	t1=$(date +%s)
	echo "[copy] $label rc=$rc elapsed_s=$((t1 - t0)) bytes=$(stat -c %s "$dst" 2>/dev/null || echo 0)"
	return $rc
}
{
	copy_cell_to_ignored "$BASE" "$OUT/base.apk" base_apk
} > "$LOG/02-copy-base.log" 2>&1
BASE_COPY_RC=$?
{
	copy_cell_to_ignored "$CFG" "$OUT/split_config.arm64_v8a.apk" split_config
} > "$LOG/02-copy-split.log" 2>&1
CFG_COPY_RC=$?
cat "$LOG/02-copy-base.log" "$LOG/02-copy-split.log"

{
	bsz=$(stat -c %s "$OUT/base.apk" 2>/dev/null || echo 0)
	bsha=$(sha256sum "$OUT/base.apk" 2>/dev/null | awk '{print $1}')
	csz=$(stat -c %s "$OUT/split_config.arm64_v8a.apk" 2>/dev/null || echo 0)
	csha=$(sha256sum "$OUT/split_config.arm64_v8a.apk" 2>/dev/null | awk '{print $1}')
	echo "base_apk_copy_rc=$BASE_COPY_RC path=$OUT/base.apk"
	echo "base_apk_host_size=$bsz expected_size=$EXP_BASE_SIZE"
	echo "base_apk_host_sha256=$bsha expected_sha256=$EXP_BASE_SHA"
	if [ "$bsz" = "$EXP_BASE_SIZE" ] && [ "$bsha" = "$EXP_BASE_SHA" ] && [ "$BASE_COPY_RC" = 0 ]; then
		echo "base_apk_match=yes"
	else
		echo "base_apk_match=no"
	fi
	echo "split_config_copy_rc=$CFG_COPY_RC path=$OUT/split_config.arm64_v8a.apk"
	echo "split_config_host_size=$csz expected_size=$EXP_CFG_SIZE"
	echo "split_config_host_sha256=$csha expected_sha256=$EXP_CFG_SHA"
	if [ "$csz" = "$EXP_CFG_SIZE" ] && [ "$csha" = "$EXP_CFG_SHA" ] && [ "$CFG_COPY_RC" = 0 ]; then
		echo "split_config_match=yes"
	else
		echo "split_config_match=no"
	fi
	echo "cell_base_sha_from_cell=$(grep -A3 '^--- base.apk' "$LOG/01-cell-capture.log" | sed -n 's/^\([0-9a-f]\{64\}\) .*/\1/p' | head -1)"
	echo "cell_cfg_sha_from_cell=$(grep -A3 '^--- split_config' "$LOG/01-cell-capture.log" | sed -n 's/^\([0-9a-f]\{64\}\) .*/\1/p' | head -1)"
} > "$RAW/apk-verify.txt"
cat "$RAW/apk-verify.txt"
{
	echo "copy_base_rc=$BASE_COPY_RC copy_split_rc=$CFG_COPY_RC"
	grep '^base_apk_match=' "$RAW/apk-verify.txt"
	grep '^split_config_match=' "$RAW/apk-verify.txt"
} >> "$RAW/window-meta.txt"
if ! grep -q '^base_apk_match=yes$' "$RAW/apk-verify.txt" || ! grep -q '^split_config_match=yes$' "$RAW/apk-verify.txt"; then
	echo "HALT: APK sha/size mismatch — recorded, stopping (no fabrication)" | tee -a "$RAW/window-meta.txt"
	cp "$RAW/apk-verify.txt" "$RAW/APK-MISMATCH.txt"
	echo "window_aborted=apk_mismatch" >> "$RAW/window-meta.txt"
	exit 2
fi
echo "[02-copy-cell-apks done $(date -u +%FT%TZ)]"

# ---------- 03 copy cell libandroid_runtime.so + record libc ----------
echo "=== [03-cell-lib $(date -u +%FT%TZ)] ==="
CELL_LR_PATH="$CELL_LR_REAL"
case "$CELL_LR_PATH" in
	/*) : ;;
	*) CELL_LR_PATH="$CELL_LR_LINK" ;;
esac
case "$CELL_LR_PATH" in
	/*) : ;;
	*) CELL_LR_PATH=/system/lib64/libandroid_runtime.so ;;
esac
echo "cell_lr_chosen_path=$CELL_LR_PATH" >> "$RAW/cell-lr-path.txt"
echo "[03-cell-lib] chosen path=$CELL_LR_PATH"
timeout 600 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 -o ServerAliveInterval=15 "$TAB" \
	"$CELL_ADB exec-out cat '$CELL_LR_PATH'" > "$OUT/cell-libandroid_runtime.so" 2> "$LOG/03-copy-cell-lr.err"
CLR_RC=$?
CLR_SIZE=$(stat -c %s "$OUT/cell-libandroid_runtime.so" 2>/dev/null || echo 0)
CLR_SHA=$(sha256sum "$OUT/cell-libandroid_runtime.so" 2>/dev/null | awk '{print $1}')
CLR_BUILDID=$(readelf -n "$OUT/cell-libandroid_runtime.so" 2>/dev/null | awk '/Build ID/{print $3; exit}')
[ -z "$CLR_BUILDID" ] && CLR_BUILDID=$(readelf -n "$OUT/cell-libandroid_runtime.so" 2>/dev/null | sed -n 's/.*Build ID: \([0-9a-f]*\).*/\1/p' | head -1)
CLR_FILE=$(file -b "$OUT/cell-libandroid_runtime.so" 2>/dev/null)
{
	echo "cell_copy_rc=$CLR_RC path=$OUT/cell-libandroid_runtime.so"
	echo "cell_lr_real_path=$CELL_LR_PATH"
	echo "cell_lr_link=$CELL_LR_LINK"
	echo "cell_lr_stat_s=$(sed -n 's/^stat_s=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)"
	echo "cell_lr_stat_Ls=$(sed -n 's/^stat_Ls=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)"
	echo "cell_lr_sha256_from_cell=$(sed -n 's/^sha256=\([0-9a-f]\{64\}\).*/\1/p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)"
	echo "cell_lr_host_size=$CLR_SIZE"
	echo "cell_lr_host_sha256=$CLR_SHA"
	echo "cell_lr_host_build_id=$CLR_BUILDID"
	echo "cell_lr_host_file=$CLR_FILE"
	echo "cell_libc_system_readlink=$(sed -n 's/^system_libc_readlink=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)"
	echo "cell_libc_apex_size=$(sed -n 's/^apex_libc_stat=//p' "$LOG/01-cell-capture.log" | tr -d '\r' | head -1)"
	echo "cell_libc_apex_sha256=$CELL_LIBC_SHA"
	echo "cell_libc_expected_sha256=$EXP_CELL_LIBC_SHA"
	if [ "$CELL_LIBC_SHA" = "$EXP_CELL_LIBC_SHA" ]; then echo "cell_libc_match=yes"; else echo "cell_libc_match=no"; fi
	echo "cell_tmp_listing_initial:"
	printf '%s\n' "$CELL_TMP_LS" | sed 's/^/  /'
} > "$RAW/cell-lib-info.txt"
cat "$RAW/cell-lib-info.txt"
echo "cell_lr_copy_rc=$CLR_RC" >> "$RAW/window-meta.txt"
if [ "$CLR_RC" != 0 ] || [ "$CLR_SIZE" = 0 ]; then
	echo "HALT: cell libandroid_runtime copy failed rc=$CLR_RC size=$CLR_SIZE" | tee -a "$RAW/window-meta.txt"
	exit 3
fi
echo "[03-cell-lib done $(date -u +%FT%TZ)]"

# ---------- 04 pre-switch snapshot ----------
echo "=== [04-pre-switch $(date -u +%FT%TZ)] ==="
timeout 10 adb devices -l > "$LOG/04-adb-devices-host.log" 2>&1 || true
timeout 30 "$CTL" who > "$LOG/04-who.log" 2>&1 || true
cat "$LOG/04-adb-devices-host.log"

# ---------- 05 switch to ZUXOS slot a ----------
echo "=== [05-slot-switch-a $(date -u +%FT%TZ)] ==="
timeout 600 bash "$ROOT/device/scripts/slot-switch.sh" a --reboot > "$LOG/05-slot-switch-a.log" 2>&1
SWA_RC=$?
echo "slot_switch_a_rc=$SWA_RC" | tee -a "$LOG/05-slot-switch-a.log"
echo "slot_switch_a_rc=$SWA_RC" >> "$RAW/window-meta.txt"
echo "[05-slot-switch-a done $(date -u +%FT%TZ)] rc=$SWA_RC"

# ---------- 06 detect ZUXOS serial from adb devices (never issue adb to others) ----------
echo "=== [06-zuxos-read $(date -u +%FT%TZ)] ==="
detect_zuxos_serial() {
	timeout 10 adb devices -l 2>/dev/null | awk 'NR>1 && $2=="device"' \
		| grep -Ei 'product:TB322FC|model:TB322FC|elden|ZUXOS' \
		| awk '{print $1}' | head -1
}
SER=""
for i in $(seq 1 20); do
	SER=$(detect_zuxos_serial)
	[ -n "$SER" ] && break
	sleep 3
done
{
	echo "detect_utc=$(date -u +%FT%TZ)"
	echo "--- adb devices -l ---"
	timeout 10 adb devices -l 2>&1 || true
	echo "zuxos_serial=$SER"
} > "$LOG/06-detect-serial.log"
cat "$LOG/06-detect-serial.log"
if [ -z "$SER" ]; then
	echo "HALT: could not detect ZUXOS serial from adb devices -l" | tee -a "$RAW/window-meta.txt"
	echo "window_aborted=no_zuxos_serial" >> "$RAW/window-meta.txt"
	exit 4
fi
echo "zuxos_serial=$SER" >> "$RAW/window-meta.txt"

adb_shell_str() { timeout 40 adb -s "$SER" shell "$1" 2>&1 | tr -d '\r'; }

BOOT_OK=0
BC=""
for i in $(seq 1 60); do
	BC=$(timeout 15 adb -s "$SER" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
	if [ "$BC" = "1" ]; then BOOT_OK=1; break; fi
	sleep 3
done
{
	echo "serial=$SER"
	echo "date_utc=$(date -u +%FT%TZ)"
	echo "slot_suffix=$(adb_shell_str 'getprop ro.boot.slot_suffix')"
	echo "sdk=$(adb_shell_str 'getprop ro.build.version.sdk')"
	echo "fingerprint=$(adb_shell_str 'getprop ro.build.fingerprint')"
	echo "getenforce=$(adb_shell_str 'getenforce')"
	echo "boot_id=$(adb_shell_str 'cat /proc/sys/kernel/random/boot_id')"
	echo "boot_completed=$BC boot_ok=$BOOT_OK"
} > "$RAW/zuxos-identity.txt"
cat "$RAW/zuxos-identity.txt"

{
	echo "date_utc=$(date -u +%FT%TZ)"
	echo "lr_ls=$(adb_shell_str 'ls -l /system/lib64/libandroid_runtime.so')"
	echo "lr_readlink=$(adb_shell_str 'readlink /system/lib64/libandroid_runtime.so')"
	echo "lr_stat_s=$(adb_shell_str 'stat -c %s /system/lib64/libandroid_runtime.so')"
	echo "lr_stat_Ls=$(adb_shell_str 'stat -Lc %s /system/lib64/libandroid_runtime.so')"
	echo "lr_sha256=$(adb_shell_str 'sha256sum /system/lib64/libandroid_runtime.so')"
	echo "libc_readlink=$(adb_shell_str 'readlink /system/lib64/libc.so')"
	echo "libc_ls=$(adb_shell_str 'ls -l /system/lib64/libc.so')"
	echo "apex_libc_stat=$(adb_shell_str 'stat -c %s /apex/com.android.runtime/lib64/bionic/libc.so')"
	echo "apex_libc_sha256=$(adb_shell_str 'sha256sum /apex/com.android.runtime/lib64/bionic/libc.so')"
} > "$RAW/zuxos-lib-info.txt"
cat "$RAW/zuxos-lib-info.txt"

Z_LR_SIZE=$(sed -n 's/^lr_stat_s=//p' "$RAW/zuxos-lib-info.txt" | tr -d '\r' | head -1)
Z_LR_SHA=$(sed -n 's/^lr_sha256=\([0-9a-f]\{64\}\).*/\1/p' "$RAW/zuxos-lib-info.txt" | tr -d '\r' | head -1)
Z_LIBC_LINK=$(sed -n 's/^libc_readlink=//p' "$RAW/zuxos-lib-info.txt" | tr -d '\r' | head -1)
Z_LIBC_SHA=$(sed -n 's/^apex_libc_sha256=\([0-9a-f]\{64\}\).*/\1/p' "$RAW/zuxos-lib-info.txt" | tr -d '\r' | head -1)
{
	echo "zuxos_lr_stat_s=$Z_LR_SIZE expected_size=$EXP_Z_LR_SIZE"
	echo "zuxos_lr_sha256=$Z_LR_SHA expected_sha256=$EXP_Z_LR_SHA"
	if [ "$Z_LR_SIZE" = "$EXP_Z_LR_SIZE" ] && [ "$Z_LR_SHA" = "$EXP_Z_LR_SHA" ]; then echo "zuxos_lr_match=yes"; else echo "zuxos_lr_match=no"; fi
	echo "zuxos_libc_readlink=$Z_LIBC_LINK"
	echo "zuxos_libc_sha256=$Z_LIBC_SHA expected_sha256=$EXP_Z_LIBC_SHA"
	if [ "$Z_LIBC_SHA" = "$EXP_Z_LIBC_SHA" ]; then echo "zuxos_libc_match=yes"; else echo "zuxos_libc_match=no"; fi
} > "$RAW/zuxos-verdicts.txt"
cat "$RAW/zuxos-verdicts.txt"
echo "[06-zuxos-read done $(date -u +%FT%TZ)]"

# ---------- 07 switch back to Linux slot b ----------
echo "=== [07-slot-switch-b $(date -u +%FT%TZ)] ==="
SER="$SER" timeout 600 bash "$ROOT/device/scripts/slot-switch.sh" b --reboot > "$LOG/07-slot-switch-b.log" 2>&1
SWB_RC=$?
echo "slot_switch_b_rc=$SWB_RC (rc=1 may be known slot-attr/partlun misjudgment; verify via ssh/who/qbootctl)" | tee -a "$LOG/07-slot-switch-b.log"
echo "slot_switch_b_rc=$SWB_RC" >> "$RAW/window-meta.txt"

for i in $(seq 1 60); do
	if timeout 8 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$TAB" 'echo up' 2>/dev/null | grep -qx up; then
		echo "linux ssh up after ~$((i*4))s"
		break
	fi
	sleep 4
done

# ---------- 08 post-return Linux read-only state ----------
echo "=== [08-linux-post $(date -u +%FT%TZ)] ==="
{
	echo "post_utc=$(date -u +%FT%TZ)"
	echo "--- device-ctl who ---"
	timeout 30 "$CTL" who 2>&1 || true
	echo "--- adb devices -l ---"
	timeout 10 adb devices -l 2>&1 || true
	echo "--- tablet state ---"
	sshx 'echo date_utc=$(date -u +%FT%TZ); echo boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1); echo uname=$(uname -a 2>&1); echo uptime=$(uptime 2>&1); echo slot_cmdline=$(tr " " "\n" < /proc/cmdline | grep -E "androidboot.slot_suffix|androidboot.serialno" | tr "\n" " "); echo qbootctl_c=$(qbootctl -c 2>&1); echo qbootctl_n_b=$(qbootctl -n b 2>&1 | tr "\n" "|"); echo qbootctl_n_a=$(qbootctl -n a 2>&1 | tr "\n" "|"); echo qbootctl_x=$(qbootctl -x 2>&1 | tr "\n" "|")' 2>&1 || true
} > "$LOG/08-linux-post.log" 2>&1
cat "$LOG/08-linux-post.log"

# cell /data/local/tmp residue check after return (read-only; wait/reconnect if needed)
{
	echo "check_utc=$(date -u +%FT%TZ)"
	CELL_UP=0
	for i in $(seq 1 20); do
		if timeout 20 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "$CELL_ADB devices" 2>&1 | grep -q '10.177.0.2:5555'; then CELL_UP=1; break; fi
		timeout 20 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "$CELL_ADB connect 10.177.0.2:5555" >/dev/null 2>&1 || true
		sleep 3
	done
	echo "cell_adb_up=$CELL_UP"
	timeout 20 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "$CELL_ADB devices" 2>&1 | tr -d '\r'
	timeout 30 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "$CELL_ADB shell 'ls -1A /data/local/tmp 2>&1; echo ls_rc=\$?'" 2>&1 | tr -d '\r'
} > "$RAW/cell-tmp-post.txt"
cat "$RAW/cell-tmp-post.txt"

# ---------- 09 screen teardown (blank + readback PASS) ----------
echo "=== [09-screen-teardown $(date -u +%FT%TZ)] ==="
sshx 'ls -1A /tmp 2>/dev/null | sort' > "$RAW/tablet-tmp-post-return.txt" 2>&1 || true
"$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$EVID" --name device-readonly-apk-lib --mode blank > "$LOG/09-screen-teardown.log" 2>&1
TEARDOWN_RC=$?
cat "$LOG/09-screen-teardown.log"
echo "screen_teardown_rc=$TEARDOWN_RC" >> "$RAW/window-meta.txt"
screen_readback > "$EVID/effects/screen-status-final.txt" 2>&1 || true

# ---------- 10 /tmp cleanup (remove only entries added this window since reboot baseline) ----------
echo "=== [10-tmp-cleanup $(date -u +%FT%TZ)] ==="
sshx 'ls -1A /tmp 2>/dev/null | sort' > "$RAW/tablet-tmp-before-clean.txt" 2>&1 || true
comm -13 "$RAW/tablet-tmp-post-return.txt" "$RAW/tablet-tmp-before-clean.txt" > "$RAW/tablet-tmp-added.txt" 2>&1 || true
{
	echo "tmp_post_return_count=$(wc -l < "$RAW/tablet-tmp-post-return.txt")"
	echo "tmp_before_clean_count=$(wc -l < "$RAW/tablet-tmp-before-clean.txt")"
	echo "--- added since post-return (ours / teardown tool) ---"
	cat "$RAW/tablet-tmp-added.txt"
	echo "--- removing added entries ---"
	while IFS= read -r name; do
		[ -z "$name" ] && continue
		case "$name" in
			*/*|*\'*|*\"*|*' '*) echo "SKIP_UNSAFE name=[$name]"; continue ;;
		esac
		timeout 15 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 "$TAB" "rm -rf -- '/tmp/$name'; echo removed_[$name]_rc=\$?" 2>&1
	done < "$RAW/tablet-tmp-added.txt"
} > "$LOG/10-tmp-cleanup.log" 2>&1
cat "$LOG/10-tmp-cleanup.log"
sshx 'ls -1A /tmp 2>/dev/null | sort' > "$RAW/tablet-tmp-post.txt" 2>&1 || true
comm -13 "$RAW/tablet-tmp-post-return.txt" "$RAW/tablet-tmp-post.txt" > "$RAW/tablet-tmp-new-residue.txt" 2>&1 || true
echo "tablet_tmp_new_residue_count=$(wc -l < "$RAW/tablet-tmp-new-residue.txt")" >> "$RAW/window-meta.txt"
echo "tablet_tmp_final_count=$(wc -l < "$RAW/tablet-tmp-post.txt")" >> "$RAW/window-meta.txt"
cat "$RAW/tablet-tmp-new-residue.txt"
echo "tablet_tmp_new_residue_count=$(wc -l < "$RAW/tablet-tmp-new-residue.txt")"

# cell tmp residue judgement
{
	echo "cell_tmp_post_listing:"
	cat "$RAW/cell-tmp-post.txt"
	echo "our_prefix_matches=$(grep -Ec 'device-readonly-apk-lib|limbus-apk|cell-libandroid' "$RAW/cell-tmp-post.txt" || true)"
} > "$RAW/cell-tmp-residue.txt"
cat "$RAW/cell-tmp-residue.txt"

WEND=$(date -u +%FT%TZ)
echo "window_end=$WEND" >> "$RAW/window-meta.txt"
echo "WINDOW DONE start=$WSTART end=$WEND swa_rc=$SWA_RC swb_rc=$SWB_RC teardown_rc=$TEARDOWN_RC"
