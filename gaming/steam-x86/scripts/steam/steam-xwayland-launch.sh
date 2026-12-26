#!/bin/bash
# Standalone Xwayland + native ARM64 Steam launcher (docs/STEAM-PROTON.md §2).
#
# Starts Xwayland fullscreen on the host phoc Wayland compositor, waits for the
# X display socket, then launches Steam against it with SDL_VIDEODRIVER=x11.
# Output name and resolution are probed from wlr-randr unless overridden.
#
# usage: steam-xwayland-launch.sh [--display :1] [--output CONN] [--geometry WxH]
#                                 [--steam PATH] [--xwayland PATH]
#                                 [--dry-run] [--selftest] [-- <extra steam args>]
# env overrides: STEAM_XWAYLAND_DISPLAY, STEAM_XWAYLAND_OUTPUT,
#   STEAM_XWAYLAND_GEOMETRY, STEAM_XWAYLAND_TIMEOUT, STEAM_XWAYLAND_LOG_DIR,
#   STEAM_BIN, XWAYLAND_BIN, XDG_RUNTIME_DIR, WAYLAND_DISPLAY
# --dry-run checks dependencies and prints the commands without starting anything.
# --selftest runs dry-run scenarios against fake binaries in a temp dir.
set -u

usage() {
	cat <<'EOF'
usage: steam-xwayland-launch.sh [options] [-- extra steam args]
  --display <:N>      X display number for Xwayland (default: $STEAM_XWAYLAND_DISPLAY or :1)
  --output <conn>     Wayland output connector (default: $STEAM_XWAYLAND_OUTPUT or wlr-randr probe)
  --geometry <WxH>    fullscreen geometry (default: $STEAM_XWAYLAND_GEOMETRY or wlr-randr current mode)
  --steam <path>      Steam binary (default: $STEAM_BIN or $HOME/.local/share/Steam/steamrtarm64/steam)
  --xwayland <path>   Xwayland binary (default: $XWAYLAND_BIN or Xwayland on PATH)
  --dry-run           validate dependencies and print generated commands, launch nothing
  --selftest          run offline self-test with fake binaries
  -h, --help          show this help
EOF
}

die() {
	echo "steam-xwayland-launch: ERROR: $*" >&2
	exit 1
}

info() {
	echo "steam-xwayland-launch: $*"
}

DISPLAY_NUM=${STEAM_XWAYLAND_DISPLAY:-}
OUTPUT=${STEAM_XWAYLAND_OUTPUT:-}
GEOMETRY=${STEAM_XWAYLAND_GEOMETRY:-}
STEAM_BIN=${STEAM_BIN:-$HOME/.local/share/Steam/steamrtarm64/steam}
XWAYLAND_BIN=${XWAYLAND_BIN:-Xwayland}
TIMEOUT=${STEAM_XWAYLAND_TIMEOUT:-10}
DRY_RUN=0
SELFTEST=0
EXTRA_ARGS=()

resolve_bin() {
	local bin=$1
	if [[ "$bin" == */* ]]; then
		[ -x "$bin" ] && printf '%s\n' "$bin"
	else
		command -v "$bin" 2>/dev/null
	fi
}

detect_output() {
	command -v wlr-randr >/dev/null 2>&1 || return 1
	wlr-randr 2>/dev/null | awk '
		/^[^[:space:]]/ { out=$1; enabled=0; next }
		/^[[:space:]]+Enabled: yes/ && out != "" { print out; exit }'
}

detect_geometry() {
	local out=$1
	command -v wlr-randr >/dev/null 2>&1 || return 1
	wlr-randr --output "$out" 2>/dev/null | awk '
		/current/ && match($0, /[0-9]+x[0-9]+/) { print substr($0, RSTART, RLENGTH); exit }'
}

parse_args() {
	while [ $# -gt 0 ]; do
		case "$1" in
		--display)
			[ $# -ge 2 ] || die "--display needs a value"
			DISPLAY_NUM=$2; shift 2 ;;
		--output)
			[ $# -ge 2 ] || die "--output needs a value"
			OUTPUT=$2; shift 2 ;;
		--geometry)
			[ $# -ge 2 ] || die "--geometry needs a value"
			GEOMETRY=$2; shift 2 ;;
		--steam)
			[ $# -ge 2 ] || die "--steam needs a value"
			STEAM_BIN=$2; shift 2 ;;
		--xwayland)
			[ $# -ge 2 ] || die "--xwayland needs a value"
			XWAYLAND_BIN=$2; shift 2 ;;
		--dry-run)
			DRY_RUN=1; shift ;;
		--selftest)
			SELFTEST=1; shift ;;
		-h|--help)
			usage; exit 0 ;;
		--)
			shift; EXTRA_ARGS+=("$@"); break ;;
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
	mkdir -p "$tmp/bin" "$tmp/home/.local/share/Steam/steamrtarm64" "$tmp/run"
	# Wayland compositor socket fixture.
	python3 - "$tmp/run/wayland-0" <<'PY' || die "selftest: cannot create wayland socket"
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.bind(sys.argv[1])
s.close()
PY

	cat > "$tmp/bin/Xwayland" <<'SH'
#!/bin/sh
exit 0
SH
	cat > "$tmp/bin/wlr-randr" <<'SH'
#!/bin/sh
if [ $# -eq 0 ]; then
	printf '%s\n' 'DSI-1 "Fake panel"' '  Enabled: yes' 'DP-1 "Fake ext"' '  Enabled: no'
else
	printf '%s\n' 'DSI-1 "Fake panel"' '  Modes:' \
		'    1280x800 px, 60.000000 Hz (preferred, current)' '  Enabled: yes'
fi
SH
	cat > "$tmp/home/.local/share/Steam/steamrtarm64/steam" <<'SH'
#!/bin/sh
exit 0
SH
	chmod +x "$tmp/bin/Xwayland" "$tmp/bin/wlr-randr" \
		"$tmp/home/.local/share/Steam/steamrtarm64/steam"

	local out rc
	# 1) probe output + geometry from wlr-randr and default display :1.
	out=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" WAYLAND_DISPLAY=wayland-0 \
		PATH="$tmp/bin:$PATH" bash "$self" --dry-run 2>&1); rc=$?
	[ $rc -eq 0 ] || die "selftest 1: dry-run rc=$rc: $out"
	grep -q -- '-geometry 1280x800 -output DSI-1' <<<"$out" || die "selftest 1: geometry/output probe wrong: $out"
	grep -q -- 'DISPLAY=:1 SDL_VIDEODRIVER=x11' <<<"$out" || die "selftest 1: default display mismatch: $out"
	checks=$((checks + 2))

	# 2) explicit overrides win over probe.
	out=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" WAYLAND_DISPLAY=wayland-0 \
		PATH="$tmp/bin:$PATH" bash "$self" --dry-run \
		--display :2 --output HDMI-A-1 --geometry 1280x800 -- -console 2>&1); rc=$?
	[ $rc -eq 0 ] || die "selftest 2: dry-run rc=$rc: $out"
	grep -q -- 'Xwayland :2 -fullscreen -geometry 1280x800 -output HDMI-A-1 -noreset -ac' <<<"$out" ||
		die "selftest 2: explicit command wrong: $out"
	grep -q -- '-noreactlog -console' <<<"$out" || die "selftest 2: extra steam args missing: $out"
	checks=$((checks + 2))

	# 3) missing Xwayland binary is reported.
	out=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" WAYLAND_DISPLAY=wayland-0 \
		PATH="$tmp/bin:$PATH" bash "$self" --dry-run --xwayland "$tmp/bin/nope" 2>&1); rc=$?
	[ $rc -ne 0 ] || die "selftest 3: missing Xwayland should fail: $out"
	grep -qi 'Xwayland' <<<"$out" || die "selftest 3: error does not name Xwayland: $out"
	checks=$((checks + 1))

	# 4) missing Steam binary is reported.
	out=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" WAYLAND_DISPLAY=wayland-0 \
		PATH="$tmp/bin:$PATH" bash "$self" --dry-run --steam "$tmp/bin/nope" 2>&1); rc=$?
	[ $rc -ne 0 ] || die "selftest 4: missing Steam should fail: $out"
	grep -qi 'Steam' <<<"$out" || die "selftest 4: error does not name Steam: $out"
	checks=$((checks + 1))

	# 5) invalid display / geometry are rejected.
	for bad in "--display 1" "--geometry 1904*3040"; do
		# shellcheck disable=SC2086
		out=$(HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" WAYLAND_DISPLAY=wayland-0 \
			PATH="$tmp/bin:$PATH" bash "$self" --dry-run $bad 2>&1); rc=$?
		[ $rc -ne 0 ] || die "selftest 5: invalid args accepted ($bad): $out"
		checks=$((checks + 1))
	done

	info "selftest OK ($checks checks)"
	exit 0
}

parse_args "$@"
[ "$SELFTEST" -eq 1 ] && run_selftest

# --- resolve parameters -------------------------------------------------------
DISPLAY_NUM=${DISPLAY_NUM:-:1}
[[ "$DISPLAY_NUM" =~ ^:[0-9]+$ ]] || die "invalid DISPLAY '$DISPLAY_NUM' (expected :N)"

if [ -z "$OUTPUT" ]; then
	OUTPUT=$(detect_output || true)
	[ -n "$OUTPUT" ] || die "cannot detect Wayland output via wlr-randr; pass --output <connector> or set STEAM_XWAYLAND_OUTPUT"
fi
if [ -z "$GEOMETRY" ]; then
	GEOMETRY=$(detect_geometry "$OUTPUT" || true)
	[ -n "$GEOMETRY" ] || die "cannot detect current mode for output '$OUTPUT' via wlr-randr; pass --geometry <WxH> or set STEAM_XWAYLAND_GEOMETRY"
fi
[[ "$GEOMETRY" =~ ^[0-9]+x[0-9]+$ ]] || die "invalid geometry '$GEOMETRY' (expected WxH)"

XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export XDG_RUNTIME_DIR
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
	if [ -e "$XDG_RUNTIME_DIR/wayland-0" ]; then
		WAYLAND_DISPLAY=wayland-0
	else
		die "WAYLAND_DISPLAY is unset and no wayland-0 socket in $XDG_RUNTIME_DIR (standalone Xwayland needs a Wayland compositor)"
	fi
fi
[ -e "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] ||
	die "Wayland socket $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY not found (is phoc running?)"
export WAYLAND_DISPLAY

LOG_DIR=${STEAM_XWAYLAND_LOG_DIR:-$XDG_RUNTIME_DIR/steam-xwayland}
XWAYLAND_LOG="$LOG_DIR/xwayland.log"
STEAM_LOG="$LOG_DIR/steam.log"
X_SOCKET=/tmp/.X11-unix/X${DISPLAY_NUM#:}

# --- dependency probing -------------------------------------------------------
MISSING=()
XWAYLAND_PATH=$(resolve_bin "$XWAYLAND_BIN" || true)
[ -n "$XWAYLAND_PATH" ] || MISSING+=("Xwayland binary: $XWAYLAND_BIN (install Xwayland or set XWAYLAND_BIN/--xwayland)")
[ -x "$STEAM_BIN" ] || MISSING+=("Steam binary: $STEAM_BIN (run scripts/steam/bootstrap-user.sh or set STEAM_BIN/--steam)")
if [ ${#MISSING[@]} -gt 0 ]; then
	for m in "${MISSING[@]}"; do
		echo "steam-xwayland-launch: missing dependency: $m" >&2
	done
	exit 1
fi

XWAYLAND_CMD=("$XWAYLAND_PATH" "$DISPLAY_NUM" -fullscreen -geometry "$GEOMETRY" -output "$OUTPUT" -noreset -ac)
STEAM_CMD=("$STEAM_BIN" -noreactlog "${EXTRA_ARGS[@]}")

if [ "$DRY_RUN" -eq 1 ]; then
	info "dry-run: display=$DISPLAY_NUM output=$OUTPUT geometry=$GEOMETRY"
	info "dry-run: wayland=$WAYLAND_DISPLAY runtime=$XDG_RUNTIME_DIR"
	info "dry-run: xwayland=${XWAYLAND_CMD[*]}"
	info "dry-run: steam=DISPLAY=$DISPLAY_NUM SDL_VIDEODRIVER=x11 ${STEAM_CMD[*]}"
	info "dry-run: logs=$LOG_DIR"
	[ -e "$X_SOCKET" ] && info "dry-run: WARNING $X_SOCKET already exists; launch would refuse"
	exit 0
fi

# --- launch -------------------------------------------------------------------
[ -e "$X_SOCKET" ] && die "$X_SOCKET already exists (display $DISPLAY_NUM in use?); stop the old Xwayland or use --display :N"

mkdir -p "$LOG_DIR" || die "cannot create log dir $LOG_DIR"
: > "$XWAYLAND_LOG"
: > "$STEAM_LOG"

info "starting: ${XWAYLAND_CMD[*]}"
"${XWAYLAND_CMD[@]}" >>"$XWAYLAND_LOG" 2>&1 &
XW_PID=$!

cleanup() {
	if kill -0 "$XW_PID" 2>/dev/null; then
		kill "$XW_PID" 2>/dev/null || true
		wait "$XW_PID" 2>/dev/null || true
	fi
}
trap cleanup EXIT INT TERM

ready=0
max_ticks=$((TIMEOUT * 5))
tick=0
while [ "$tick" -lt "$max_ticks" ]; do
	if ! kill -0 "$XW_PID" 2>/dev/null; then
		tail -n 20 "$XWAYLAND_LOG" >&2 || true
		die "Xwayland exited before display $DISPLAY_NUM became ready (see $XWAYLAND_LOG)"
	fi
	if [ -S "$X_SOCKET" ]; then
		if ! command -v xdpyinfo >/dev/null 2>&1 || xdpyinfo -display "$DISPLAY_NUM" >/dev/null 2>&1; then
			ready=1
			break
		fi
	fi
	sleep 0.2
	tick=$((tick + 1))
done
if [ "$ready" -ne 1 ]; then
	tail -n 20 "$XWAYLAND_LOG" >&2 || true
	die "Xwayland not ready on $DISPLAY_NUM within ${TIMEOUT}s (see $XWAYLAND_LOG)"
fi
info "Xwayland ready pid=$XW_PID display=$DISPLAY_NUM output=$OUTPUT geometry=$GEOMETRY"

info "launching Steam: DISPLAY=$DISPLAY_NUM SDL_VIDEODRIVER=x11 ${STEAM_CMD[*]}"
DISPLAY="$DISPLAY_NUM" SDL_VIDEODRIVER=x11 "${STEAM_CMD[@]}" >>"$STEAM_LOG" 2>&1
rc=$?
info "Steam exited rc=$rc (logs: $LOG_DIR)"
exit "$rc"
