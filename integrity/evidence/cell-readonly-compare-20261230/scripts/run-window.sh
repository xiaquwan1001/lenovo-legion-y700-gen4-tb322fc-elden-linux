#!/bin/bash
# Host-side driver for the cell read-only comparison window (task t-20261230-252db4).
# MUST be launched under device/scripts/device-lock.sh (whole window holds the lock).
# Read-only wrt cell/slot: no slot switch, no app launch, no .sealing_reports read/write/delete.
set -uo pipefail
EVID=$(cd "$(dirname "$0")/.." && pwd)
ROOT=$(cd "$EVID/../../.." && pwd)
CTL="$ROOT/device/scripts/device-ctl"
TAB=root@192.168.7.1
LOG="$EVID/logs"
RAW="$EVID/raw"
mkdir -p "$LOG" "$RAW"
export DEVICE_LOCK_HELD=1
export S_TIMEOUT=300

step() {
	local name=$1; shift
	echo "=== [$name start $(date -u +%FT%TZ)] ==="
	{ "$@" 2>&1; echo "__STEP_RC=$?"; } > "$LOG/$name.log"
	local rc
	rc=$(grep -o '__STEP_RC=[0-9]*' "$LOG/$name.log" | tail -1 | cut -d= -f2)
	echo "[$name done $(date -u +%FT%TZ)] rc=${rc:-?}"
	return "${rc:-1}"
}

step 00-preflight "$ROOT/device/scripts/device-ctl" who
step 00b-preflight-extra bash -c "
echo '--- lock status ---'
'$ROOT/device/scripts/device-lock.sh' --status
echo '--- tablet /tmp our-name residue (pre) ---'
ssh $TAB 'ls -d /tmp/cell-readonly-compare* /tmp/cell-ro-* 2>&1; echo pre_residue=\$(ls -d /tmp/cell-readonly-compare* /tmp/cell-ro-* 2>/dev/null | wc -l); echo tmp_listing_count=\$(ls /tmp 2>/dev/null | wc -l); ls /tmp 2>/dev/null'
echo '--- tablet screen state (pre, read-only adapter status) ---'
FIXTURE_OUT='$EVID' '$ROOT/device/fixtures/adapters/screen.sh' status pre
echo '--- tablet local time / boot_id ---'
ssh $TAB 'date -u +%FT%TZ; cat /proc/sys/kernel/random/boot_id'
"

step 01-capture bash -c "ssh $TAB 'sh -s' < '$EVID/scripts/cell-readonly.sh'"

step 02-libc-copy bash -c "
set -e
CAND=\$(grep -oE 'APEX_FOUND [^ ]+' '$LOG/01-capture.log' | head -1 | awk '{print \$2}')
[ -z \"\$CAND\" ] && CAND=/apex/com.android.runtime/lib64/bionic/libc.so
echo \"copying \$CAND\"
ssh $TAB \"adb -s 10.177.0.2:5555 exec-out cat \$CAND\" > '$RAW/cell-libc.so'
SZ=\$(stat -c %s '$RAW/cell-libc.so')
echo \"copied_bytes=\$SZ\"
if [ \"\$SZ\" -le 2097152 ] && [ \"\$SZ\" -gt 500000 ]; then
  sha256sum '$RAW/cell-libc.so'
else
  echo \"size out of expected libc range; removing copy\"; rm -f '$RAW/cell-libc.so'
fi
"

step 03-postcheck bash -c "
echo '--- who ---'
'$ROOT/device/scripts/device-ctl' who
echo '--- tablet /tmp residue (post) ---'
ssh $TAB 'ls -d /tmp/cell-readonly-compare* /tmp/cell-ro-* 2>&1; echo post_residue=\$(ls -d /tmp/cell-readonly-compare* /tmp/cell-ro-* 2>/dev/null | wc -l); echo tmp_listing_count=\$(ls /tmp 2>/dev/null | wc -l); ls /tmp 2>/dev/null'
echo '--- tablet screen state (post, read-only adapter status) ---'
FIXTURE_OUT='$EVID' '$ROOT/device/fixtures/adapters/screen.sh' status post
echo '--- lock status ---'
'$ROOT/device/scripts/device-lock.sh' --status
echo '--- boot_id ---'
ssh $TAB 'date -u +%FT%TZ; cat /proc/sys/kernel/random/boot_id'
"
echo "WINDOW DONE $(date -u +%FT%TZ)"
