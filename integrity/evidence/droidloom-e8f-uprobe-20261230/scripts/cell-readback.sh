#!/bin/sh
# E8-F v3 cell-side behavioural readback (tablet host side; READ-ONLY via adb -s 10.177.0.2:5555).
# Records raw toybox stat / ls / mounts / getenforce text and derives PASS|FAIL flags.
# usage: sh cell-readback.sh <BASELINE_SHELL_MOUNTS_LINES> <OUTDIR> [LABEL]
set -u
BASE=${1:?baseline mounts lines}; OUT=${2:?outdir}; LABEL=${3:-post-deploy}
ADB="adb -s 10.177.0.2:5555"
mkdir -p "$OUT"
S="$OUT"
echo "=== cell-readback $LABEL $(date -u +%FT%TZ) ==="
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>&1)"
echo "baseline_shell_mounts_lines=$BASE"
echo "--- adb devices ---"
timeout 30 $ADB devices 2>&1

capture() { # <file> <adb shell command...>
	_f=$1; shift
	timeout 60 $ADB shell "$*" > "$S/$_f" 2>&1
	echo "captured $S/$_f (rc=$?)"
}

capture "stat-load.txt"       'stat /sys/fs/selinux/load; echo __rc=$?'
capture "stat-enforce.txt"    'stat /sys/fs/selinux/enforce; echo __rc=$?'
capture "stat-dir.txt"        'stat /sys/fs/selinux; echo __rc=$?'
capture "ls-selinux.txt"      'ls -l /sys/fs/selinux; echo __rc=$?'
capture "stat-c-selinux.txt"  'stat -c "%a|%F|%X|%Y|%x|%y|%n" /sys/fs/selinux/load /sys/fs/selinux/enforce /sys/fs/selinux 2>&1; echo __rc=$?'
capture "mounts.txt"          'wc -l /proc/self/mounts; grep -c droidloom /proc/self/mounts; echo __dash; grep " /sys " /proc/self/mounts'
capture "getenforce.txt"      'getenforce; echo __rc=$?'
capture "selinux-version.txt" 'ls -l /selinux_version 2>&1; echo __rc=$?'
capture "mounts-sys.txt"      'grep " /sys " /proc/self/mounts'

rc_of() { sed -n 's/^__rc=\([0-9]*\)$/\1/p' "$S/$1" | tail -1; }
field() { # <stat-c-file> <path> <fieldno>
	awk -F'|' -v p="$2" -v n="$3" '$NF==p {print $n}' "$S/$1" | tail -1
}

LOAD_RC=$(rc_of stat-load.txt); LOAD_RC=${LOAD_RC:-9}
ENF_RC=$(rc_of stat-enforce.txt); ENF_RC=${ENF_RC:-9}
DIR_RC=$(rc_of stat-dir.txt); DIR_RC=${DIR_RC:-9}

LOAD_MODE=$(field stat-c-selinux.txt /sys/fs/selinux/load 1)
LOAD_TYPE=$(field stat-c-selinux.txt /sys/fs/selinux/load 2)
LOAD_AT=$(field stat-c-selinux.txt /sys/fs/selinux/load 3)
LOAD_MT=$(field stat-c-selinux.txt /sys/fs/selinux/load 4)
LOAD_ASTR=$(field stat-c-selinux.txt /sys/fs/selinux/load 5)
LOAD_MSTR=$(field stat-c-selinux.txt /sys/fs/selinux/load 6)

ENF_MODE=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 1)
ENF_TYPE=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 2)
ENF_AT=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 3)
ENF_MT=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 4)
ENF_ASTR=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 5)
ENF_MSTR=$(field stat-c-selinux.txt /sys/fs/selinux/enforce 6)

DIR_TYPE=$(field stat-c-selinux.txt /sys/fs/selinux 2)
DIR_AT=$(field stat-c-selinux.txt /sys/fs/selinux 3)
DIR_MT=$(field stat-c-selinux.txt /sys/fs/selinux 4)

MOUNTS_LINES=$(head -1 "$S/mounts.txt" | tr -dc '0-9')
DDL_LINES=$(sed -n '2p' "$S/mounts.txt" | tr -dc '0-9')
GETENFORCE=$(head -1 "$S/getenforce.txt" | tr -d '\r\n')
GETENFORCE_RC=$(rc_of getenforce.txt); GETENFORCE_RC=${GETENFORCE_RC:-9}
SELVER_RC=$(rc_of selinux-version.txt); SELVER_RC=${SELVER_RC:-9}

TS_EQ_LOAD=0; [ -n "$LOAD_ASTR" ] && [ "$LOAD_ASTR" = "$LOAD_MSTR" ] && TS_EQ_LOAD=1
TS_EQ_ENF=0;  [ -n "$ENF_ASTR" ] && [ "$ENF_ASTR" = "$ENF_MSTR" ] && TS_EQ_ENF=1

echo "--- derived ---"
echo "load_stat_rc=$LOAD_RC load_mode=$LOAD_MODE load_type=$LOAD_TYPE load_atime_epoch=$LOAD_AT load_mtime_epoch=$LOAD_MT"
echo "load_atime_str=$LOAD_ASTR"
echo "load_mtime_str=$LOAD_MSTR"
echo "load_atime_eq_mtime_str=$TS_EQ_LOAD"
echo "enforce_stat_rc=$ENF_RC enforce_mode=$ENF_MODE enforce_type=$ENF_TYPE enforce_atime_epoch=$ENF_AT enforce_mtime_epoch=$ENF_MT"
echo "enforce_atime_str=$ENF_ASTR"
echo "enforce_mtime_str=$ENF_MSTR"
echo "enforce_atime_eq_mtime_str=$TS_EQ_ENF"
echo "dir_stat_rc=$DIR_RC dir_type=$DIR_TYPE dir_atime_epoch=$DIR_AT dir_mtime_epoch=$DIR_MT"
echo "mounts_lines=$MOUNTS_LINES baseline_shell_mounts_lines=$BASE droidloom_mount_lines=$DDL_LINES"
echo "getenforce=$GETENFORCE getenforce_rc=$GETENFORCE_RC"
echo "selinux_version_ls_rc=$SELVER_RC"
echo "--- /sys mount line ---"
cat "$S/mounts-sys.txt"
echo "--- raw toybox stat /sys/fs/selinux/load ---";    cat "$S/stat-load.txt"
echo "--- raw toybox stat /sys/fs/selinux/enforce ---"; cat "$S/stat-enforce.txt"
echo "--- raw toybox stat /sys/fs/selinux ---";         cat "$S/stat-dir.txt"
echo "--- raw ls -l /sys/fs/selinux ---";               cat "$S/ls-selinux.txt"
echo "--- raw ls -l /selinux_version ---";              cat "$S/selinux-version.txt"

# --- verdict: clean-exit candidate (E8-F v3 expected shape) ---
OK_LOAD=0;  [ "$LOAD_RC" = 0 ] && [ "$LOAD_MODE" = 444 ] && [ "$LOAD_AT" = 0 ] && [ "$LOAD_MT" = 0 ] && [ "$TS_EQ_LOAD" = 1 ] && OK_LOAD=1
OK_ENF=0;   [ "$ENF_RC" = 0 ] && [ "$ENF_MODE" = 444 ] && [ "$ENF_AT" = 0 ] && [ "$ENF_MT" = 0 ] && [ "$TS_EQ_ENF" = 1 ] && OK_ENF=1
OK_DIR=0;   [ "$DIR_RC" = 0 ] && [ "$DIR_TYPE" = directory ] && OK_DIR=1
OK_MOUNTS=0; [ -n "$MOUNTS_LINES" ] && [ "$MOUNTS_LINES" = "$BASE" ] && OK_MOUNTS=1
OK_GETENF=0; [ "$GETENFORCE" = Disabled ] && [ "$GETENFORCE_RC" = 0 ] && OK_GETENF=1
OK_SELVER=0; [ "$SELVER_RC" != 0 ] && OK_SELVER=1
SYS_RO=$(grep -c 'tmpfs /sys tmpfs ro,nosuid,nodev,noexec' "$S/mounts-sys.txt" 2>/dev/null); SYS_RO=${SYS_RO:-0}

echo "load_node_ok=$OK_LOAD enforce_node_ok=$OK_ENF dir_ok=$OK_DIR mounts_lines_ok=$OK_MOUNTS getenforce_disabled_ok=$OK_GETENF selinux_version_enoent_ok=$OK_SELVER sys_tmpfs_ro_line=$SYS_RO"

if [ "$LABEL" = "post-deploy" ]; then
	if [ "$OK_LOAD" = 1 ] && [ "$OK_ENF" = 1 ] && [ "$OK_DIR" = 1 ] && [ "$OK_MOUNTS" = 1 ] && [ "$OK_GETENF" = 1 ] && [ "$OK_SELVER" = 1 ]; then
		echo "READBACK_RESULT=PASS"
	else
		echo "READBACK_RESULT=MISMATCH"
	fi
else
	# post-rollback: selinux nodes must be ENOENT again
	if [ "$LOAD_RC" != 0 ] && [ "$ENF_RC" != 0 ] && [ "$SELVER_RC" != 0 ] && [ "$OK_MOUNTS" = 1 ] && [ "$OK_GETENF" = 1 ]; then
		echo "READBACK_RESULT=ROLLBACK_CLEAN"
	else
		echo "READBACK_RESULT=ROLLBACK_UNEXPECTED"
	fi
fi
echo "=== cell-readback $LABEL end $(date -u +%FT%TZ) ==="
