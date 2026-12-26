#!/bin/bash
# Toggle the phosh on-screen keyboard (stevia) over D-Bus.
# X11 apps under standalone Xwayland do not trigger the OSK on focus, so it is
# shown/hidden manually with sm.puri.OSK0.SetVisible (docs/STEAM-PROTON.md §2).
#
# usage: osk-toggle.sh on|off|toggle [--dry-run] [--selftest]
#   on|show|true|1    SetVisible b true
#   off|hide|false|0  SetVisible b false
#   toggle            read current Visible property and flip it
# env overrides: BUSCTL (default: busctl), XDG_RUNTIME_DIR
set -u

BUS_NAME=sm.puri.OSK0
OBJ_PATH=/sm/puri/OSK0
IFACE=sm.puri.OSK0
BUSCTL=${BUSCTL:-busctl}

usage() {
	cat <<'EOF'
usage: osk-toggle.sh <on|off|toggle> [--dry-run] [--selftest]
  on|show|true|1    show the OSK (SetVisible b true)
  off|hide|false|0  hide the OSK (SetVisible b false)
  toggle            query Visible and invert it
  --dry-run         validate dependencies and print the busctl command, call nothing
  --selftest        run offline self-test with a fake busctl
EOF
}

die() {
	echo "osk-toggle: ERROR: $*" >&2
	exit 1
}

info() {
	echo "osk-toggle: $*"
}

MODE=
DRY_RUN=0
SELFTEST=0

parse_args() {
	while [ $# -gt 0 ]; do
		case "$1" in
		on|show|true|1)
			MODE=on; shift ;;
		off|hide|false|0)
			MODE=off; shift ;;
		toggle)
			MODE=toggle; shift ;;
		--dry-run)
			DRY_RUN=1; shift ;;
		--selftest)
			SELFTEST=1; shift ;;
		-h|--help)
			usage; exit 0 ;;
		*)
			die "unknown argument: $1 (see --help)" ;;
		esac
	done
}

run_selftest() {
	local self=${BASH_SOURCE[0]}
	local tmp checks=0
	tmp=$(mktemp -d) || die "mktemp failed"
	trap 'rm -rf "$tmp"' EXIT
	mkdir -p "$tmp/bin" "$tmp/run"
	python3 - "$tmp/run/bus" <<'PY' || die "selftest: cannot create bus socket"
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.bind(sys.argv[1])
s.close()
PY
	cat > "$tmp/bin/busctl" <<'SH'
#!/bin/sh
if [ "$2" = "get-property" ]; then
	echo "b false"
	exit 0
fi
echo "ok"
exit 0
SH
	chmod +x "$tmp/bin/busctl"

	local out rc
	# 1) on -> SetVisible b true.
	out=$(XDG_RUNTIME_DIR="$tmp/run" PATH="$tmp/bin:$PATH" bash "$self" on --dry-run 2>&1); rc=$?
	[ $rc -eq 0 ] || die "selftest 1: rc=$rc: $out"
	grep -q -- 'call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true' <<<"$out" ||
		die "selftest 1: wrong command: $out"
	checks=$((checks + 1))

	# 2) off -> SetVisible b false.
	out=$(XDG_RUNTIME_DIR="$tmp/run" PATH="$tmp/bin:$PATH" bash "$self" off --dry-run 2>&1); rc=$?
	[ $rc -eq 0 ] || die "selftest 2: rc=$rc: $out"
	grep -q -- 'SetVisible b false' <<<"$out" || die "selftest 2: wrong command: $out"
	checks=$((checks + 1))

	# 3) toggle reads Visible=false and flips to true.
	out=$(XDG_RUNTIME_DIR="$tmp/run" PATH="$tmp/bin:$PATH" bash "$self" toggle --dry-run 2>&1); rc=$?
	[ $rc -eq 0 ] || die "selftest 3: rc=$rc: $out"
	grep -q -- 'SetVisible b true' <<<"$out" || die "selftest 3: toggle should target true: $out"
	checks=$((checks + 1))

	# 4) missing mode is rejected.
	out=$(XDG_RUNTIME_DIR="$tmp/run" PATH="$tmp/bin:$PATH" bash "$self" --dry-run 2>&1); rc=$?
	[ $rc -ne 0 ] || die "selftest 4: empty mode accepted: $out"
	checks=$((checks + 1))

	# 5) missing busctl is reported.
	out=$(XDG_RUNTIME_DIR="$tmp/run" PATH="$tmp/bin:$PATH" BUSCTL="$tmp/bin/nope" bash "$self" on --dry-run 2>&1); rc=$?
	[ $rc -ne 0 ] || die "selftest 5: missing busctl accepted: $out"
	grep -qi 'busctl' <<<"$out" || die "selftest 5: error does not name busctl: $out"
	checks=$((checks + 1))

	info "selftest OK ($checks checks)"
	exit 0
}

parse_args "$@"
[ "$SELFTEST" -eq 1 ] && run_selftest
[ -n "$MODE" ] || { usage >&2; die "missing mode (on|off|toggle)"; }

XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export XDG_RUNTIME_DIR

BUSCTL_PATH=$(command -v "$BUSCTL" 2>/dev/null || true)
if [ -z "$BUSCTL_PATH" ] && [[ "$BUSCTL" == */* && -x "$BUSCTL" ]]; then
	BUSCTL_PATH=$BUSCTL
fi
if [ -z "$BUSCTL_PATH" ]; then
	echo "osk-toggle: missing dependency: busctl: $BUSCTL (install systemd/run busctl or set BUSCTL)" >&2
	exit 1
fi

if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
	[ -e "$XDG_RUNTIME_DIR/bus" ] ||
		die "D-Bus session socket $XDG_RUNTIME_DIR/bus not found (is the user session bus running?)"
	DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
	export DBUS_SESSION_BUS_ADDRESS
fi

visible_from_bus() {
	local out
	out=$("$BUSCTL_PATH" --user get-property "$BUS_NAME" "$OBJ_PATH" "$IFACE" Visible 2>/dev/null) || return 1
	case "$out" in
	*true*) echo true ;;
	*false*) echo false ;;
	*) return 1 ;;
	esac
}

case "$MODE" in
on) TARGET=true ;;
off) TARGET=false ;;
toggle)
	CURRENT=$(visible_from_bus || true)
	[ -n "$CURRENT" ] || die "toggle: cannot read current Visible property; use 'on' or 'off'"
	if [ "$CURRENT" = true ]; then TARGET=false; else TARGET=true; fi
	;;
esac

CMD=("$BUSCTL_PATH" --user call "$BUS_NAME" "$OBJ_PATH" "$IFACE" SetVisible b "$TARGET")

if [ "$DRY_RUN" -eq 1 ]; then
	info "dry-run: mode=$MODE target=$TARGET"
	info "dry-run: command=${CMD[*]}"
	exit 0
fi

"${CMD[@]}" || die "SetVisible b $TARGET failed (is phosh/stevia running?)"
info "OSK visible=$TARGET"
