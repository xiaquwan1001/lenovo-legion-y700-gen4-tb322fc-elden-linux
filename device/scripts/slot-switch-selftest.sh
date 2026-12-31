#!/bin/bash
# Offline CLI regression: fake all three transports. No device or shared lock.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export FAKE_DIR=$tmp DEVICE_LOCK=$tmp/lock SER=slot-test TAB=slot-test.invalid FORCE=0
cat >"$tmp/fastboot" <<'EOF'
#!/bin/sh
set -eu
if [ "$1" = devices ]; then
    printf 'OTHER\tfastboot\n%s\tfastboot\n' "$SER"
    exit 0
fi
[ "$1 $2" = "-s $SER" ] || exit 91
shift 2
printf 'fb %s\n' "$*" >>"$FAKE_DIR/calls"
case "$1" in
  getvar)
    case "$2" in
      current-slot)
        if [ "$SCENE" = from-adb ] && [ ! -f "$FAKE_DIR/bl" ]; then exit 1; fi
        value=$(cat "$FAKE_DIR/slot") ;;
      slot-unbootable:*)
        value=no
        case "$SCENE" in
          unbootable) value=yes ;;
          missing) exit 0 ;;
          bad-key) echo 'slot-unbootable:a: no'; exit 0 ;;
          bad-rc) echo "$2: no"; exit 1 ;;
        esac ;;
      slot-retry-count:*) value=6; [ "$SCENE" != bad-retry ] || value='?' ;;
      slot-successful:*) value=yes ;;
      *) exit 92 ;;
    esac
    printf '%s: %s\r\nFinished. Total time: 0.004s\n' "$2" "$value" >&2 ;;
  --set-active=?)
    [ "$SCENE" = stale ] || echo "${1#*=}" >"$FAKE_DIR/slot"
    [ "$SCENE" != set-fail ] ;;
  reboot) [ "$SCENE" != reboot-fail ] ;;
  *) exit 93 ;;
esac
EOF
cat >"$tmp/ssh" <<'EOF'
#!/bin/sh
set -eu
for cmd do :; done
printf 'ssh %s\n' "$cmd" >>"$FAKE_DIR/calls"
case "$cmd" in
  'cut -d. -f1 /proc/uptime') echo 29 ;;
  'echo up') echo up ;;
  'qbootctl -a')
    if [ "$SCENE" = other-active ]; then echo 'Active slot: _a'; else echo 'Active slot: _b'; fi ;;
  'qbootctl -n b')
    case "$SCENE" in
      wrong-slot) echo 'SLOT _a: is marked successful'; exit 0 ;;
      suffix) echo _b; exit 0 ;;
      disconnect) echo 'SLOT _b: is marked successful'; exit 255 ;;
      ambiguous) echo 'SLOT _b: is not marked successful'; echo 'SLOT _b: is marked successful'; exit 0 ;;
      mark|no-change|mark-fail)
        if [ ! -f "$FAKE_DIR/marked" ]; then echo 'SLOT _b: is not marked successful'; exit 1; fi ;;
    esac
    echo 'SLOT _b: is marked successful' ;;
  'qbootctl -m b')
    echo 'SLOT _b: Marked boot successful'
    [ "$SCENE" != mark-fail ] || exit 1
    [ "$SCENE" = no-change ] || touch "$FAKE_DIR/marked" ;;
  *) exit 94 ;;
esac
EOF
cat >"$tmp/adb" <<'EOF'
#!/bin/sh
case "$*" in
  "-s $SER get-state") echo device ;;
  "-s $SER reboot bootloader") touch "$FAKE_DIR/bl" ;;
  *) exit 95 ;;
esac
EOF
chmod +x "$tmp/"{fastboot,ssh,adb}
export PATH=$tmp:$PATH
check() { # scene rc sets reboots marks reads [slot]
	local rc=0 counts expected="$3 $4 $5 $6" target=${7:-b}
	export SCENE=$1
	: >"$tmp/calls"
	rm -f "$tmp/marked"
	if [ "$target" = a ]; then echo b; else echo a; fi >"$tmp/slot"
	timeout 5 bash "$here/slot-switch.sh" "$target" --reboot >"$tmp/out" 2>&1 || rc=$?
	counts=$(awk '/^fb --set-active=/{s++} /^fb reboot$/{b++} /^ssh qbootctl -m /{m++} /^ssh qbootctl -n /{n++} END{print s+0,b+0,m+0,n+0}' "$tmp/calls")
	if [ "$rc" != "$2" ] || [ "$counts" != "$expected" ] ||
	   { [ "$rc:$target" = 0:b ] && ! grep -Fq 'boot_b succ=1' "$tmp/out"; }; then
		printf 'FAIL %s: rc=%s (want %s), calls=%s (want %s)\n' "$1" "$rc" "$2" "$counts" "$expected" >&2
		cat "$tmp/out" "$tmp/calls" >&2
		exit 1
	fi
	echo "PASS $1"
}
check from-adb     0 1 1 0 1
check already      0 1 1 0 1
check mark         0 1 1 1 2
check no-change    1 1 1 1 2
check mark-fail    1 1 1 1 1
check other-active 1 1 1 0 0
for scene in suffix wrong-slot ambiguous disconnect; do check "$scene" 1 1 1 0 1; done
for scene in unbootable missing bad-key bad-rc bad-retry; do check "$scene" 1 0 0 0 0; done
check stale        1 1 0 0 0
check set-fail     1 1 0 0 0
check reboot-fail  1 1 1 0 0
check android      0 1 1 0 0 a
