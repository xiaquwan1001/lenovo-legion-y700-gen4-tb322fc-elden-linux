#!/bin/sh
# device-phoc-nested.sh — device-side runner for the phoc !838 multi-output
# fixture (software track: headless topology A, nested-wayland topology B).
#
# POSIX sh. Uploaded whole via `device-ctl put ... /tmp/phoc-838-mo/...` and run
# as `sh /tmp/phoc-838-mo/device-phoc-nested.sh <MODE>` (draft §6).
#
# Isolation contract (draft §2, F11/F12/F13):
#   * everything runs under $PHOC_MO_BASE (default /tmp/phoc-838-mo) with a
#     private XDG_RUNTIME_DIR / XDG_STATE_HOME (phoc writes
#     $XDG_STATE_HOME/phoc/outputs.gvdb) / XDG_CONFIG_HOME / HOME,
#     GSETTINGS_BACKEND=memory, GSETTINGS_SCHEMA_DIR=$BASE/schemas and a
#     private session bus (dbus-run-session; P0-f needs mobi.phosh.Phoc.DebugControl);
#   * the live session's /usr/bin/phoc, greetd, gschema and ~/.local/state are
#     never touched: no install, no divert/hold, no greetd restart, no live
#     WAYLAND_DISPLAY/DISPLAY (unset below);
#   * process checks use `ps -eo comm | grep -cx` (never pgrep -x), external
#     commands are wrapped in `timeout -k`.
#
# Modes: P0-a P0-b P0-c P0-d P0-f P0-g S1 S2 S3 S3b S4 S5 S6 S7
#
# Evidence (all under $BASE/run/$PHOC_MO_TAG/out/, fetched by run-sw.sh):
#   env.txt              host/target facts (bins present, hashes, probe paths)
#   markers.txt          epoch-stamped step markers
#   logsplit.txt         `block=<name> role=<r> bytes=<n>` — byte offsets into
#                        phoc-<r>.log so the host can attribute log lines to a step
#   snap-<tag>.txt       live/nested state snapshot (phoc/phosh comm counts,
#                        dmesg, coredump, journal, /usr/bin/phoc sha, divert)
#   phoc-<role>.log      nested phoc stderr (-v, G_MESSAGES_DEBUG domains)
#   wlr-randr-<step>.txt wlr-randr dumps (+ trailing rc=)
#   <step>.png           grim screenshots (+ grim-<step>.log with rc=)
#   stall-<tag>.log      phoc-layer-stall event log (CONFIGURE/ACK/CLOSED)
#   probe-*.txt          per-probe readings
#
# Exit codes: 0 scenario ran to completion (assertions are host-side);
# 2 usage / unknown mode; 3 missing binary or precondition.
set -u

MODE=${1:-}
if [ -z "$MODE" ]; then
	echo "usage: sh $0 <MODE>  (P0-a|P0-b|P0-c|P0-d|P0-f|P0-g|S1|S2|S3|S3b|S4|S5|S6|S7)" >&2
	exit 2
fi

BASE=${PHOC_MO_BASE:-/tmp/phoc-838-mo}
TAG=${PHOC_MO_TAG:-$MODE}
RUN_UID=${PHOC_MO_UID:-1001}
PHOC_BIN=${PHOC_BIN:-$BASE/phoc}
# per-nested-phoc hard timeout (timeout -k 5); S6 runs ROUNDS children under one parent
PHOC_LIFE=${PHOC_MO_LIFE:-90}
OUT_WAIT=${PHOC_MO_OUT_WAIT:-10}
SCHEMAS=${PHOC_MO_SCHEMAS:-$BASE/schemas}
PROBE_BIN=${PHOC_MO_PROBE_BIN:-$BASE/bin}
N_OUT=${PHOC_MO_OUTPUTS:-2}
ROUNDS=${PHOC_MO_ROUNDS:-5}
PARENT_MODE=${PHOC_MO_PARENT_MODE:-1904x1520}
RENDERER=${PHOC_MO_RENDERER:-}
DEBUG_DOMAINS=${PHOC_MO_DEBUG:-phoc-layout-transaction phoc-layer-surface phoc-layer-shell}
RUN=

# Private session bus + isolation from the live session environment. Re-exec
# once inside dbus-run-session so every client/phoc in the scenario shares the
# private bus (draft F12: DebugControl name lives on the session bus).
unset DISPLAY WAYLAND_DISPLAY XDG_SESSION_TYPE
if [ "${PHOC_MO_IN_DBUS:-0}" != 1 ]; then
	export PHOC_MO_IN_DBUS=1
	# The private session bus must be owned by RUN_UID: phoc and its clients
	# run as RUN_UID and cannot connect to a root-owned dbus-run-session bus
	# (P0-f: DebugControl name export needs a shared, accessible bus).
	if [ "$(id -u)" = 0 ] && [ "$RUN_UID" != 0 ]; then
		mkdir -p "$BASE/run"
		chown "$RUN_UID:$RUN_UID" "$BASE/run" 2>/dev/null || true
		export XDG_RUNTIME_DIR="$BASE/run"
	fi
	if command -v dbus-run-session >/dev/null 2>&1; then
		if [ "$(id -u)" = 0 ] && [ "$RUN_UID" != 0 ] && command -v setpriv >/dev/null 2>&1; then
			exec setpriv --reuid="$RUN_UID" --regid="$RUN_UID" --init-groups -- \
				dbus-run-session -- sh "$0" "$@"
		fi
		exec dbus-run-session -- sh "$0" "$@"
	fi
	DBUS_SESSION_BUS_ADDRESS="unix:path=$BASE/nobus"
	export DBUS_SESSION_BUS_ADDRESS
fi
umask 077

say() { printf '%s\n' "$*"; }
die() { echo "device-phoc-nested: $*" >&2; exit 3; }
have() { command -v "$1" >/dev/null 2>&1; }
fsleep() { sleep "$1" 2>/dev/null || sleep 2; }
lazy_sleep() { sleep 0.1 2>/dev/null || sleep 1; }
note() { printf '%s %s\n' "$(date -u +%s)" "$*" >> "$RUN/out/markers.txt"; }

as_user() {
	if [ "$RUN_UID" = 0 ] || [ "$(id -u)" != 0 ]; then
		"$@"
	else
		setpriv --reuid="$RUN_UID" --regid="$RUN_UID" --init-groups -- "$@"
	fi
}

# exec variant: used inside a subshell so $! stays the managed process pid
as_user_exec() {
	if [ "$RUN_UID" = 0 ] || [ "$(id -u)" != 0 ]; then
		exec "$@"
	else
		exec setpriv --reuid="$RUN_UID" --regid="$RUN_UID" --init-groups -- "$@"
	fi
}

need_phoc() {
	[ -x "$PHOC_BIN" ] || die "missing phoc binary: $PHOC_BIN"
	[ -f "$SCHEMAS/gschemas.compiled" ] ||
		die "missing $SCHEMAS/gschemas.compiled (host runner uploads the compiled rework gschema)"
	have wlr-randr || die "missing wlr-randr on device"
}

need_probe() { # name
	[ -x "$PROBE_BIN/$1" ] ||
		die "missing probe $PROBE_BIN/$1 (build with probes/build-probes.sh, then put)"
}

write_env() {
	{
		echo "mode=$MODE"
		echo "tag=$TAG"
		echo "base=$BASE"
		echo "run=$RUN"
		echo "uid=$RUN_UID"
		echo "phoc_bin=$PHOC_BIN"
		echo "phoc_bin_sha=$(sha256sum "$PHOC_BIN" 2>/dev/null | cut -d' ' -f1)"
		echo "phoc_lib_present=$([ -e "$(dirname "$PHOC_BIN")/libwlroots-0.20.so" ] && echo yes || echo no)"
		echo "wlr_randr=$(command -v wlr-randr 2>/dev/null || echo missing)"
		echo "grim=$(command -v grim 2>/dev/null || echo missing)"
		echo "wlrctl=$(command -v wlrctl 2>/dev/null || echo missing)"
		echo "gdbus=$(command -v gdbus 2>/dev/null || echo missing)"
		echo "python3=$(command -v python3 2>/dev/null || echo missing)"
		echo "phoc_layer_stall=$([ -x "$PROBE_BIN/phoc-layer-stall" ] && echo "$PROBE_BIN/phoc-layer-stall" || echo missing)"
		echo "wlr_ftl_close=$([ -x "$PROBE_BIN/wlr-ftl-close" ] && echo "$PROBE_BIN/wlr-ftl-close" || echo missing)"
		echo "outputs=$N_OUT"
		echo "parent_mode=$PARENT_MODE"
		echo "renderer=$RENDERER"
		echo "debug_domains=$DEBUG_DOMAINS"
	} > "$RUN/out/env.txt"
}

setup_run() {
	RUN=$BASE/run/$TAG
	rm -rf "$RUN"
	mkdir -p "$RUN/xdg" "$RUN/state" "$RUN/home/.config" "$RUN/out"
	chmod 700 "$RUN/xdg"
	export XDG_RUNTIME_DIR="$RUN/xdg"
	export XDG_STATE_HOME="$RUN/state"
	export XDG_CONFIG_HOME="$RUN/home/.config"
	export HOME="$RUN/home"
	export GSETTINGS_BACKEND=memory
	export GSETTINGS_SCHEMA_DIR="$SCHEMAS"
	export G_MESSAGES_DEBUG="$DEBUG_DOMAINS"
	if [ -n "$RENDERER" ]; then
		export WLR_RENDERER="$RENDERER"
	fi
	printf '# generated by device-phoc-nested.sh (%s); no [output:*] mode/scale keys on purpose\n' \
		"$MODE" > "$RUN/phoc.ini"
	: > "$RUN/out/markers.txt"
	: > "$RUN/out/logsplit.txt"
	write_env
	if [ "$(id -u)" = 0 ] && [ "$RUN_UID" != 0 ]; then
		chown -R "$RUN_UID:$RUN_UID" "$RUN"
	fi
	note "setup mode=$MODE tag=$TAG run=$RUN uid=$RUN_UID"
}

# --- nested phoc lifecycle ----------------------------------------------------

start_phoc() { # role socket [env assignments...]
	role=$1
	sock=$2
	shift 2
	log=$RUN/out/phoc-$role.log
	(
		cd "$RUN" || exit 1
		as_user_exec env -u DISPLAY -u WAYLAND_DISPLAY "$@" \
			timeout -k 5 "$PHOC_LIFE" "$PHOC_BIN" -v --socket "$sock" -C "$RUN/phoc.ini" \
			> "$log" 2>&1
	) &
	echo $! > "$RUN/out/phoc-$role.pid"
	note "start_phoc role=$role socket=$sock pid=$!"
}

wait_socket() { # socket [maxsecs]
	ws_sock=$1
	ws_max=${2:-$OUT_WAIT}
	ws_i=0
	ws_lim=$((ws_max * 10))
	while [ "$ws_i" -lt "$ws_lim" ]; do
		if [ -S "$XDG_RUNTIME_DIR/$ws_sock" ]; then
			note "socket_ready $ws_sock"
			return 0
		fi
		lazy_sleep
		ws_i=$((ws_i + 1))
	done
	note "socket_timeout $ws_sock"
	return 1
}

# client helper: run a wayland client as $RUN_UID on a given socket
wclient() { # display timeout_secs cmd...
	wc_disp=$1
	wc_tmo=$2
	shift 2
	as_user env WAYLAND_DISPLAY="$wc_disp" timeout -k 2 "$wc_tmo" "$@"
}

wait_out_count() { # display count [maxsecs]
	woc_disp=$1
	woc_want=$2
	woc_max=${3:-$OUT_WAIT}
	woc_i=0
	woc_lim=$((woc_max * 5))
	while [ "$woc_i" -lt "$woc_lim" ]; do
		woc_n=$(wclient "$woc_disp" 5 wlr-randr 2>/dev/null | grep -cE '^[^[:space:]]')
		[ "$woc_n" -ge "$woc_want" ] && return 0
		fsleep 0.2
		woc_i=$((woc_i + 1))
	done
	return 1
}

randr_dump() { # display step
	rd_disp=$1
	rd_step=$2
	{
		echo "# WAYLAND_DISPLAY=$rd_disp"
		wclient "$rd_disp" 10 wlr-randr 2>&1
		echo "rc=$?"
	} > "$RUN/out/wlr-randr-$rd_step.txt"
	note "randr step=$rd_step display=$rd_disp"
}

grim_shot() { # display step output|--
	gs_disp=$1
	gs_step=$2
	gs_out=$3
	if ! have grim; then
		echo "grim_missing=1" > "$RUN/out/grim-$gs_step.log"
		note "grim_skip step=$gs_step grim_missing"
		return 0
	fi
	if [ "$gs_out" = "--" ]; then
		wclient "$gs_disp" 15 grim "$RUN/out/$gs_step.png" > "$RUN/out/grim-$gs_step.log" 2>&1
	else
		wclient "$gs_disp" 15 grim -o "$gs_out" "$RUN/out/$gs_step.png" > "$RUN/out/grim-$gs_step.log" 2>&1
	fi
	echo "rc=$?" >> "$RUN/out/grim-$gs_step.log"
	note "grim step=$gs_step output=$gs_out"
}

start_stall() { # tag display output delay color
	ss_tag=$1
	ss_disp=$2
	ss_out=$3
	ss_delay=$4
	ss_color=$5
	ss_log=$RUN/out/stall-$ss_tag.log
	(
		as_user_exec env WAYLAND_DISPLAY="$ss_disp" \
			timeout -k 2 "$PHOC_LIFE" "$PROBE_BIN/phoc-layer-stall" \
			--output "$ss_out" --ack-delay "$ss_delay" --color "$ss_color" \
			--namespace "$ss_tag" --width 0 --height 0 \
			> "$ss_log" 2>&1
	) &
	echo $! > "$RUN/out/stall-$ss_tag.pid"
	note "start_stall tag=$ss_tag display=$ss_disp output=$ss_out delay=$ss_delay color=$ss_color"
}

stop_pidfile() { # pidfile
	sp_file=$1
	[ -f "$sp_file" ] || return 0
	sp_pid=$(cat "$sp_file" 2>/dev/null)
	[ -n "$sp_pid" ] || { rm -f "$sp_file"; return 0; }
	kill -TERM "$sp_pid" 2>/dev/null
	sp_i=0
	while [ "$sp_i" -lt 30 ] && kill -0 "$sp_pid" 2>/dev/null; do
		lazy_sleep
		sp_i=$((sp_i + 1))
	done
	kill -KILL "$sp_pid" 2>/dev/null
	rm -f "$sp_file"
}

stop_role() { stop_pidfile "$RUN/out/phoc-$1.pid"; note "stop_role role=$1"; }
stop_stall() { stop_pidfile "$RUN/out/stall-$1.pid"; note "stop_stall tag=$1"; }

cleanup() {
	[ -n "$RUN" ] || return 0
	for cf in "$RUN"/out/stall-*.pid "$RUN"/out/phoc-*.pid; do
		[ -f "$cf" ] || continue
		cp_pid=$(cat "$cf" 2>/dev/null)
		[ -n "$cp_pid" ] && kill -TERM "$cp_pid" 2>/dev/null
	done
	lazy_sleep
	for cf in "$RUN"/out/stall-*.pid "$RUN"/out/phoc-*.pid; do
		[ -f "$cf" ] || continue
		cp_pid=$(cat "$cf" 2>/dev/null)
		[ -n "$cp_pid" ] && kill -KILL "$cp_pid" 2>/dev/null
	done
}
trap cleanup EXIT

mark_log() { # boundary-name role
	ml_role=$2
	ml_file=$RUN/out/phoc-$ml_role.log
	ml_bytes=0
	[ -f "$ml_file" ] && ml_bytes=$(wc -c < "$ml_file" | tr -d ' ')
	printf 'block=%s role=%s bytes=%s\n' "$1" "$ml_role" "$ml_bytes" >> "$RUN/out/logsplit.txt"
	note "logsplit block=$1 role=$ml_role bytes=$ml_bytes"
}

nested_alive() {
	na_n=0
	for na_f in "$RUN"/out/phoc-*.pid "$RUN"/out/stall-*.pid; do
		[ -f "$na_f" ] || continue
		na_p=$(cat "$na_f" 2>/dev/null)
		[ -n "$na_p" ] || continue
		if kill -0 "$na_p" 2>/dev/null; then
			na_n=$((na_n + 1))
		fi
	done
	echo "$na_n"
}

alive_of() { # pidfile
	if [ -f "$1" ] && kill -0 "$(cat "$1" 2>/dev/null)" 2>/dev/null; then
		echo yes
	else
		echo no
	fi
}

snap_state() { # tag
	sn_tag=$1
	{
		echo "tag=$sn_tag"
		echo "epoch=$(date -u +%s)"
		echo "phoc_comm=$(ps -eo comm | grep -cx phoc)"
		echo "phosh_comm=$(ps -eo comm | grep -cx phosh)"
		echo "nested_alive=$(nested_alive)"
		echo "dmesg_gpu=$(dmesg 2>/dev/null | grep -cE 'hangcheck|recover_worker|GPU reset')"
		echo "core_files=$(ls /var/lib/coredump/core.phoc.* 2>/dev/null | wc -l | tr -d ' ')"
		echo "journal_phoc_boot=$(journalctl -b _COMM=phoc --no-pager 2>/dev/null | grep -cE 'critical|CRITICAL|assertion|g_return_if_fail|Timeout \(|UAF|use-after-free|corrupted')"
		echo "usr_bin_phoc_sha=$(sha256sum /usr/bin/phoc 2>/dev/null | cut -d' ' -f1)"
		echo "opt_elden_phoc_059=$([ -e /opt/elden-phoc-059 ] && echo present || echo absent)"
		echo "divert_count=$(dpkg-divert --list 2>/dev/null | grep -c phoc)"
	} > "$RUN/out/snap-$sn_tag.txt"
	note "snap tag=$sn_tag"
}

# --- topology helpers ---------------------------------------------------------

start_headless() { # role socket outputs
	start_phoc "$1" "$2" WLR_BACKENDS=headless "WLR_HEADLESS_OUTPUTS=$3"
}

topology_a_ready() { # socket outputs
	wait_socket "$1" || die "socket $1 did not appear (see $RUN/out/phoc-a.log)"
	wait_out_count "$1" "$2" || note "outputs_present_lt_$2"
}

# topology B: parent phoc (headless, optionally enlarged) + child phoc (wayland)
start_topology_b() { # child_socket
	tb_sock=$1
	start_phoc p mo-parent WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1
	wait_socket mo-parent || die "parent socket mo-parent did not appear"
	wait_out_count mo-parent 1 || note "parent_outputs_lt_1"
	if [ -n "$PARENT_MODE" ]; then
		wclient mo-parent 10 wlr-randr --output HEADLESS-1 --custom-mode "$PARENT_MODE" \
			> "$RUN/out/parent-custom-mode.txt" 2>&1
		echo "rc=$?" >> "$RUN/out/parent-custom-mode.txt"
		fsleep 1
	fi
	randr_dump mo-parent initial
	start_phoc c "$tb_sock" WAYLAND_DISPLAY=mo-parent WLR_BACKENDS=wayland WLR_WL_OUTPUTS=2
	wait_socket "$tb_sock" || die "child socket $tb_sock did not appear (see $RUN/out/phoc-c.log)"
	wait_out_count "$tb_sock" 2 || note "child_outputs_lt_2"
	fsleep 1
	topology_b_child_snapshot "$tb_sock" initial
}

topology_b_child_snapshot() { # child_socket step
	randr_dump "$1" "child-$2"
	{
		if have wlrctl; then
			wclient mo-parent 10 wlrctl toplevel list 2>&1
			echo "rc=$?"
		else
			echo "wlrctl=missing"
		fi
	} > "$RUN/out/toplevels-$2.txt"
}

# --- P0 probes (draft §5) -----------------------------------------------------

mode_P0a() {
	need_phoc
	setup_run
	start_headless a probe-1 1
	ws_rc=0
	wait_socket probe-1 || ws_rc=1
	fsleep 3
	{
		echo "socket_rc=$ws_rc"
		echo "phoc_alive=$(alive_of "$RUN/out/phoc-a.pid")"
		echo "renderer_errors=$(grep -cE 'Could not create renderer|Failed to create renderer|Failed to initialize EGL|Failed to create EGL|Could not initialize EGL|eglInitialize failed' "$RUN/out/phoc-a.log" 2>/dev/null)"
		echo "log_tail_begin"
		tail -n 30 "$RUN/out/phoc-a.log" 2>/dev/null
		echo "log_tail_end"
	} > "$RUN/out/probe-p0a.txt"
	randr_dump probe-1 p0a
	snap_state p0a
}

mode_P0b() {
	need_phoc
	setup_run
	start_headless a probe-1 2
	topology_a_ready probe-1 2
	fsleep 1
	randr_dump probe-1 p0b
	snap_state p0b
}

mode_P0c() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a probe-1 2
	topology_a_ready probe-1 2
	start_stall p0c probe-1 HEADLESS-2 0 3366cc
	fsleep 1
	{
		echo "grim_help_begin"
		grim -h 2>&1 | sed -n '1,40p'
		echo "grim_help_end"
	} > "$RUN/out/probe-grim-help.txt"
	grim_shot probe-1 p0c-headless2 HEADLESS-2
	grim_shot probe-1 p0c-full --
	{
		echo "grim_o_png=$([ -s "$RUN/out/p0c-headless2.png" ] && echo yes || echo no)"
		echo "grim_full_png=$([ -s "$RUN/out/p0c-full.png" ] && echo yes || echo no)"
		echo "grim=$(command -v grim 2>/dev/null || echo missing)"
	} > "$RUN/out/probe-p0c.txt"
	snap_state p0c
}

mode_P0d() {
	need_phoc
	setup_run
	start_topology_b mo-c
	snap_state p0d
}

mode_P0f() {
	need_phoc
	setup_run
	start_headless a probe-1 1
	wait_socket probe-1 || die "socket probe-1 did not appear"
	fsleep 2
	{
		if have gdbus; then
			gdbus call --session --dest mobi.phosh.Phoc.DebugControl \
				--object-path /mobi/phosh/Phoc/DebugControl \
				--method org.freedesktop.DBus.Properties.Set \
				mobi.phosh.Phoc.DebugControl LogDomains \
				"<['phoc-layout-transaction','phoc-layer-surface']>" 2>&1
			echo "set_rc=$?"
			gdbus call --session --dest mobi.phosh.Phoc.DebugControl \
				--object-path /mobi/phosh/Phoc/DebugControl \
				--method org.freedesktop.DBus.Properties.Get \
				mobi.phosh.Phoc.DebugControl LogDomains 2>&1
			echo "get_rc=$?"
		else
			echo "gdbus=missing"
		fi
	} > "$RUN/out/probe-p0f.txt"
	snap_state p0f
}

mode_P0g() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a probe-1 2
	topology_a_ready probe-1 2
	start_stall p0g probe-1 HEADLESS-2 0 3366cc
	fsleep 2
	{
		echo "phoc_alive=$(alive_of "$RUN/out/phoc-a.pid")"
		echo "stall_alive=$(alive_of "$RUN/out/stall-p0g.pid")"
		echo "stall_log_begin"
		cat "$RUN/out/stall-p0g.log" 2>/dev/null
		echo "stall_log_end"
	} > "$RUN/out/probe-p0g.txt"
	grim_shot probe-1 p0g-headless2 HEADLESS-2
	snap_state p0g
}

# --- P1 scenarios (draft §3) ---------------------------------------------------

# NOTE: a bare nested phoc has no shell and no background layer surface, so the
# output renders black. S1/S2/S3/S3b/S4/S5 therefore map one phoc-layer-stall
# (ack-delay 0, solid colour) per output: it gives the screenshots a signal and
# makes each output's layout transaction observable ("Starting new layout
# transaction" / "Layout transaction finished after N ms").
mode_S1() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a mo-1 "$N_OUT"
	topology_a_ready mo-1 "$N_OUT"
	fsleep 1
	si=1
	while [ "$si" -le "$N_OUT" ]; do
		start_stall "s1-out$si" mo-1 "HEADLESS-$si" 0 3366cc
		si=$((si + 1))
	done
	fsleep 1
	randr_dump mo-1 s1-initial
	si=1
	while [ "$si" -le "$N_OUT" ]; do
		grim_shot mo-1 "s1-initial-headless$si" "HEADLESS-$si"
		si=$((si + 1))
	done
	grim_shot mo-1 s1-initial-full --
	mark_log s1-end a
	snap_state s1-before-kill
	si=1
	while [ "$si" -le "$N_OUT" ]; do
		stop_stall "s1-out$si"
		si=$((si + 1))
	done
	stop_role a
	fsleep 1
	randr_dump mo-1 s1-after-kill
	snap_state s1-after-kill
}

mode_S2() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a mo-1 2
	topology_a_ready mo-1 2
	start_stall s2-out1 mo-1 HEADLESS-1 0 3366cc
	start_stall s2-out2 mo-1 HEADLESS-2 0 ccb333
	fsleep 2
	randr_dump mo-1 s2-initial
	grim_shot mo-1 s2-initial-headless1 HEADLESS-1
	grim_shot mo-1 s2-initial-headless2 HEADLESS-2

	mark_log s2-rot1-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform 90 --pos 0,0 \
		> "$RUN/out/s2-rot1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s2-rot1.txt"
	fsleep 1
	mark_log s2-rot1-end a
	randr_dump mo-1 s2-after-rot1
	grim_shot mo-1 s2-after-rot1-headless1 HEADLESS-1

	mark_log s2-rot2-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --transform 270 --pos 720,0 \
		> "$RUN/out/s2-rot2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s2-rot2.txt"
	fsleep 1
	mark_log s2-rot2-end a
	randr_dump mo-1 s2-after-rot2
	grim_shot mo-1 s2-after-rot2-headless1 HEADLESS-1
	grim_shot mo-1 s2-after-rot2-headless2 HEADLESS-2

	mark_log s2-restore1-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform normal --pos 0,0 \
		> "$RUN/out/s2-restore1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s2-restore1.txt"
	fsleep 1
	mark_log s2-restore1-end a
	mark_log s2-restore2-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --transform normal --pos 1280,0 \
		> "$RUN/out/s2-restore2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s2-restore2.txt"
	fsleep 1
	mark_log s2-restore2-end a
	randr_dump mo-1 s2-restored
	grim_shot mo-1 s2-restored-headless1 HEADLESS-1
	snap_state s2-before-kill
	stop_stall s2-out1
	stop_stall s2-out2
	stop_role a
	fsleep 1
	snap_state s2-after-kill
}

mode_S3() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a mo-1 2
	topology_a_ready mo-1 2
	# A stalls (never acks) -> its transaction must time out at 3 s; B acks
	# immediately so its own transaction is observable and must finish <500 ms.
	start_stall s3-a mo-1 HEADLESS-1 never 3366cc
	start_stall s3-b mo-1 HEADLESS-2 0 ccb333
	fsleep 2
	randr_dump mo-1 s3-initial
	grim_shot mo-1 s3-initial-headless2 HEADLESS-2

	mark_log s3-rot-a-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform 90 > "$RUN/out/s3-rot-a.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s3-rot-a.txt"
	fsleep 0.3
	mark_log s3-rot-a-end a

	mark_log s3-rot-b-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --transform 90 > "$RUN/out/s3-rot-b.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s3-rot-b.txt"
	fsleep 0.7
	mark_log s3-rot-b-end a

	fsleep 1
	grim_shot mo-1 s3-t1-headless2 HEADLESS-2
	randr_dump mo-1 s3-t1
	fsleep 1
	grim_shot mo-1 s3-t2-headless2 HEADLESS-2
	fsleep 2.2
	grim_shot mo-1 s3-t3-headless2 HEADLESS-2
	randr_dump mo-1 s3-after
	snap_state s3-before-kill
	stop_stall s3-a
	stop_stall s3-b
	stop_role a
	fsleep 1
	snap_state s3-after-kill
}

mode_S3b() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a mo-1 2
	topology_a_ready mo-1 2
	start_stall s3b-a mo-1 HEADLESS-1 3500 3366cc
	fsleep 2
	randr_dump mo-1 s3b-initial

	mark_log s3b-rot1-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform 90 > "$RUN/out/s3b-rot1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s3b-rot1.txt"
	fsleep 4
	mark_log s3b-rot1-end a
	mark_log s3b-rot2-start a
	# A 90° -> 270° rotation keeps the same logical size (720x1280), so phoc's
	# arrange_layer() would not send a new configure; pair the transform with a
	# custom mode so the second delayed-ack configure (and 3 s timeout) happens.
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform 270 --custom-mode 600x800 \
		> "$RUN/out/s3b-rot2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s3b-rot2.txt"
	fsleep 4
	mark_log s3b-rot2-end a
	randr_dump mo-1 s3b-after
	snap_state s3b-before-kill
	stop_stall s3b-a
	stop_role a
	fsleep 1
	snap_state s3b-after-kill
}

mode_S4() {
	need_phoc
	need_probe phoc-layer-stall
	setup_run
	start_headless a mo-1 2
	topology_a_ready mo-1 2
	start_stall s4-out1 mo-1 HEADLESS-1 0 3366cc
	start_stall s4-out2 mo-1 HEADLESS-2 0 ccb333
	fsleep 2
	randr_dump mo-1 s4-initial
	grim_shot mo-1 s4-initial-headless1 HEADLESS-1

	mark_log s4-off-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --off > "$RUN/out/s4-off.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s4-off.txt"
	fsleep 1
	mark_log s4-off-end a
	randr_dump mo-1 s4-after-off
	grim_shot mo-1 s4-after-off-headless1 HEADLESS-1

	mark_log s4-rot1-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform 90 > "$RUN/out/s4-rot1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s4-rot1.txt"
	fsleep 1
	mark_log s4-rot1-end a
	randr_dump mo-1 s4-after-off-rot
	grim_shot mo-1 s4-after-off-rot-headless1 HEADLESS-1

	mark_log s4-on-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --on > "$RUN/out/s4-on.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s4-on.txt"
	fsleep 1
	mark_log s4-on-end a
	randr_dump mo-1 s4-after-on
	grim_shot mo-1 s4-after-on-headless2 HEADLESS-2

	mark_log s4-rot2-start a
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --transform 270 > "$RUN/out/s4-rot2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s4-rot2.txt"
	fsleep 1
	mark_log s4-rot2-end a
	randr_dump mo-1 s4-after-on-rot
	grim_shot mo-1 s4-after-on-rot-headless2 HEADLESS-2

	wclient mo-1 10 wlr-randr --output HEADLESS-1 --transform normal > /dev/null 2>&1
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --transform normal > /dev/null 2>&1
	fsleep 1
	randr_dump mo-1 s4-restored
	snap_state s4-before-kill
	stop_stall s4-out1
	stop_stall s4-out2
	stop_role a
	fsleep 1
	snap_state s4-after-kill
}

mode_S5() {
	need_phoc
	need_probe phoc-layer-stall
	need_probe wlr-ftl-close
	setup_run
	start_topology_b mo-c
	start_stall s5-wl1 mo-c WL-1 0 33cc66
	start_stall s5-wl2 mo-c WL-2 0 ff00ff
	fsleep 1

	mark_log s5-close-wl2-start c
	wclient mo-parent 10 "$PROBE_BIN/wlr-ftl-close" --app-id wlroots \
		--title "wlroots - WL-2" --timeout 5 > "$RUN/out/probe-s5-close-wl2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/probe-s5-close-wl2.txt"
	fsleep 1.5
	mark_log s5-close-wl2-end c
	randr_dump mo-c child-after-close-wl2
	{
		if have wlrctl; then
			wclient mo-parent 10 wlrctl toplevel list 2>&1
			echo "rc=$?"
		else
			echo "wlrctl=missing"
		fi
	} > "$RUN/out/toplevels-after-close-wl2.txt"
	grim_shot mo-c s5-after-close-wl2-wl1 WL-1

	mark_log s5-rot-wl1-start c
	wclient mo-c 10 wlr-randr --output WL-1 --transform 90 > "$RUN/out/s5-rot-wl1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s5-rot-wl1.txt"
	fsleep 1
	mark_log s5-rot-wl1-end c
	randr_dump mo-c child-after-rot-wl1
	grim_shot mo-c s5-after-rot-wl1-wl1 WL-1
	{
		echo "child_alive=$(alive_of "$RUN/out/phoc-c.pid")"
		echo "parent_alive=$(alive_of "$RUN/out/phoc-p.pid")"
		echo "stall_wl2_alive=$(alive_of "$RUN/out/stall-s5-wl2.pid")"
	} > "$RUN/out/probe-s5-alive-wl2gone.txt"
	snap_state s5-mid

	mark_log s5-close-wl1-start c
	wclient mo-parent 10 "$PROBE_BIN/wlr-ftl-close" --app-id wlroots \
		--title "wlroots - WL-1" --timeout 5 > "$RUN/out/probe-s5-close-wl1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/probe-s5-close-wl1.txt"
	fsleep 1.5
	mark_log s5-close-wl1-end c
	randr_dump mo-c child-after-close-wl1
	{
		echo "child_alive=$(alive_of "$RUN/out/phoc-c.pid")"
		echo "parent_alive=$(alive_of "$RUN/out/phoc-p.pid")"
	} > "$RUN/out/probe-s5-alive-0out.txt"
	snap_state s5-after-last-close

	stop_stall s5-wl1
	stop_stall s5-wl2
	stop_role c
	stop_role p
	fsleep 1
	snap_state s5-after-kill
}

mode_S6() {
	need_phoc
	need_probe phoc-layer-stall
	need_probe wlr-ftl-close
	setup_run
	start_phoc p mo-parent WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1
	wait_socket mo-parent || die "parent socket mo-parent did not appear"
	wait_out_count mo-parent 1 || note "parent_outputs_lt_1"
	if [ -n "$PARENT_MODE" ]; then
		wclient mo-parent 10 wlr-randr --output HEADLESS-1 --custom-mode "$PARENT_MODE" \
			> "$RUN/out/parent-custom-mode.txt" 2>&1
		echo "rc=$?" >> "$RUN/out/parent-custom-mode.txt"
		fsleep 1
	fi
	randr_dump mo-parent initial
	sr=1
	while [ "$sr" -le "$ROUNDS" ]; do
		start_phoc "c$sr" "mo-c$sr" WAYLAND_DISPLAY=mo-parent \
			WLR_BACKENDS=wayland WLR_WL_OUTPUTS=2
		if ! wait_socket "mo-c$sr"; then
			note "s6_round${sr}_socket_missing"
			sr=$((sr + 1))
			continue
		fi
		wait_out_count "mo-c$sr" 2 || note "s6_round${sr}_outputs_lt_2"
		fsleep 1.5
		randr_dump "mo-c$sr" "s6-r$sr-initial"
		start_stall "s6-wl1-$sr" "mo-c$sr" WL-1 0 33cc66
		start_stall "s6-wl2-$sr" "mo-c$sr" WL-2 0 ff00ff
		fsleep 1
		mark_log "s6-r$sr-start" "c$sr"
		(
			wclient "mo-c$sr" 10 wlr-randr --output WL-2 --transform 90 \
				> "$RUN/out/s6-r$sr-rot.txt" 2>&1
			echo "rc=$?" >> "$RUN/out/s6-r$sr-rot.txt"
		) &
		rot_pid=$!
		wclient mo-parent 10 "$PROBE_BIN/wlr-ftl-close" --app-id wlroots \
			--title "wlroots - WL-2" --timeout 5 > "$RUN/out/s6-r$sr-close.txt" 2>&1
		echo "rc=$?" >> "$RUN/out/s6-r$sr-close.txt"
		wait "$rot_pid" 2>/dev/null
		fsleep 1.5
		mark_log "s6-r$sr-end" "c$sr"
		randr_dump "mo-c$sr" "s6-r$sr-after"
		grim_shot "mo-c$sr" "s6-r$sr-after-wl1" WL-1
		snap_state "s6-r$sr"
		stop_stall "s6-wl1-$sr"
		stop_stall "s6-wl2-$sr"
		stop_role "c$sr"
		fsleep 1
		sr=$((sr + 1))
	done
	stop_role p
	fsleep 1
	snap_state s6-after-kill
}

mode_S7() {
	need_phoc
	setup_run
	start_headless a mo-1 2
	topology_a_ready mo-1 2
	randr_dump mo-1 s7-initial
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --off > "$RUN/out/s7-off1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s7-off1.txt"
	fsleep 1
	randr_dump mo-1 s7-after-off1
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --off > "$RUN/out/s7-off2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s7-off2.txt"
	fsleep 1
	randr_dump mo-1 s7-after-off2
	{
		echo "phoc_alive=$(alive_of "$RUN/out/phoc-a.pid")"
	} > "$RUN/out/probe-s7-zero.txt"
	snap_state s7-zero-outputs
	wclient mo-1 10 wlr-randr --output HEADLESS-1 --on > "$RUN/out/s7-on1.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s7-on1.txt"
	fsleep 1
	randr_dump mo-1 s7-after-on1
	wclient mo-1 10 wlr-randr --output HEADLESS-2 --on > "$RUN/out/s7-on2.txt" 2>&1
	echo "rc=$?" >> "$RUN/out/s7-on2.txt"
	fsleep 1
	randr_dump mo-1 s7-after-on2
	{
		echo "phoc_alive=$(alive_of "$RUN/out/phoc-a.pid")"
	} > "$RUN/out/probe-s7-after-on.txt"
	snap_state s7-before-kill
	stop_role a
	fsleep 1
	snap_state s7-after-kill
}

case "$MODE" in
P0-a) mode_P0a ;;
P0-b) mode_P0b ;;
P0-c) mode_P0c ;;
P0-d) mode_P0d ;;
P0-f) mode_P0f ;;
P0-g) mode_P0g ;;
S1) mode_S1 ;;
S2) mode_S2 ;;
S3) mode_S3 ;;
S3b) mode_S3b ;;
S4) mode_S4 ;;
S5) mode_S5 ;;
S6) mode_S6 ;;
S7) mode_S7 ;;
*)
	echo "device-phoc-nested: unknown mode: $MODE" >&2
	exit 2
	;;
esac

note "done mode=$MODE"
# 屏态终态：本件在设备侧跑 nested/headless phoc 隔离场景，不驱动物理面板（无 restore 阶段）→ N/A。
note "screen_teardown=N/A"
note "screen_teardown_reason=device-side nested/headless phoc fixture（不驱动物理面板）"
say "device-phoc-nested: screen_teardown=N/A (nested/headless phoc fixture: 不驱动物理面板)"
say "device-phoc-nested: done mode=$MODE run=$RUN"
