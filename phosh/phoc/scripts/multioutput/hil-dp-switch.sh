#!/bin/bash
# hil-dp-switch.sh — H2 programmable hot-plug driver for the phoc !838
# multi-output fixture (draft §4 H2, §6 P2). HIL / hardware not selected yet:
# the default action is --dry-run, which only prints the plan.
#
#   hil-dp-switch.sh [--dry-run] [--rounds N] [--settle SEC] [--switch-cmd CMD]
#   hil-dp-switch.sh --selftest
#   hil-dp-switch.sh --run  --switch-cmd CMD --evidence-dir DIR   # needs HIL_CONFIRM=1
#
# --switch-cmd is a shell snippet with %s substituted by `on` / `off` (e.g.
#   'uhubctl -a %s -p 3' or a relay/USB-C-switch helper). Without a command
#   that actually toggles HPD the fixture is invalid (draft §4 H2: switching
#   only the panel power does not count) — --run refuses to start.
#
# Samples are read-only and go through device-ctl ssh (live session readback:
# wlr-randr / grim / journalctl -b _COMM=phoc / dmesg / ps / coredump), so a
# hardware window is required even for a dry-run-less session.
#
# Env: HIL_UID (default 1001), HIL_RUNTIME_DIR (/run/user/<uid>),
#      HIL_DISPLAY (wayland-0), HIL_ROUNDS (3), HIL_SETTLE (5 s),
#      HIL_SWITCH_CMD, HIL_CONFIRM=1 (required by --run), DEVICE_CTL,
#      HIL_ARTIFACTS, HIL_BASE.
set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$SELF_DIR/../../../.." && pwd)
DC=${DEVICE_CTL:-$REPO/device/scripts/device-ctl}
LOCK_LIB=${DEVICE_LOCK_LIB:-$REPO/device/scripts/lib-device-lock.sh}

HIL_UID=${HIL_UID:-1001}
HIL_RUNTIME_DIR=${HIL_RUNTIME_DIR:-/run/user/$HIL_UID}
HIL_DISPLAY=${HIL_DISPLAY:-wayland-0}
ROUNDS=${HIL_ROUNDS:-3}
SETTLE=${HIL_SETTLE:-5}
SWITCH_CMD=${HIL_SWITCH_CMD:-}
ART_ROOT=${HIL_ARTIFACTS:-$REPO/phosh/phoc/reports/artifacts}
EVID_BASE=${HIL_EVIDENCE_DIR:-$ART_ROOT/phoc-838-multioutput-hil-$(date -u +%Y%m%dT%H%M%SZ)}
SAMPLE_TIMEOUT=${HIL_SAMPLE_TIMEOUT:-30}

ACTION=dry
usage() { sed -n '2,21p' "$SELF_DIR/$(basename "$0")"; }

# read-only live-session sample (one remote command, sectioned by echoes)
sample_remote_cmd() { # round phase
	printf "%s" "echo '== phase=$2 round=$1'; date -u +%%s; \
echo '== live wlr-randr'; runuser -u $HIL_UID -- env XDG_RUNTIME_DIR=$HIL_RUNTIME_DIR WAYLAND_DISPLAY=$HIL_DISPLAY wlr-randr 2>&1; \
echo '== journal phoc'; journalctl -b _COMM=phoc --no-pager 2>/dev/null | tail -n 300; \
echo '== dmesg gpu'; dmesg 2>/dev/null | grep -cE 'hangcheck|recover_worker|GPU reset'; \
echo '== ps phoc/phosh'; ps -eo comm | grep -cx phoc; ps -eo comm | grep -cx phosh; \
echo '== coredump'; ls /var/lib/coredump/core.phoc.* 2>/dev/null | wc -l"
}

switch_run() { # on|off
	local arg=$1
	local cmd=${SWITCH_CMD//%s/$arg}
	bash -c "$cmd"
}

dry_run() {
	local r
	echo "[dry-run] H2 programmable hot-plug — hardware selection UNDECIDED (draft §4 H2); nothing is touched"
	echo "[dry-run] switch cmd: ${SWITCH_CMD:-<unset: --run requires --switch-cmd>}"
	echo "[dry-run] rounds=$ROUNDS settle=${SETTLE}s evidence=$EVID_BASE"
	echo "[dry-run] sample (read-only, device): device-ctl ssh (S_TIMEOUT=$SAMPLE_TIMEOUT) '<wlr-randr/journal/dmesg/ps/core>'"
	local off on
	off=${SWITCH_CMD:+${SWITCH_CMD//%s/off}}
	on=${SWITCH_CMD:+${SWITCH_CMD//%s/on}}
	r=1
	while [ "$r" -le "$ROUNDS" ]; do
		printf '[dry-run] round %d: switch off -> %s\n' "$r" "${off:-<unset: --run needs --switch-cmd>}"
		printf '[dry-run] round %d: sleep %s\n' "$r" "$SETTLE"
		printf '[dry-run] round %d: sample -> %s/round%d-off.txt\n' "$r" "$EVID_BASE" "$r"
		printf '[dry-run] round %d: switch on  -> %s\n' "$r" "${on:-<unset: --run needs --switch-cmd>}"
		printf '[dry-run] round %d: sleep %s\n' "$r" "$SETTLE"
		printf '[dry-run] round %d: sample -> %s/round%d-on.txt\n' "$r" "$EVID_BASE" "$r"
		printf '[dry-run] round %d (command that would run): device-ctl ssh (S_TIMEOUT=%s) %s\n' \
			"$r" "$SAMPLE_TIMEOUT" "$(sample_remote_cmd "$r" on)"
		r=$((r + 1))
	done
	echo "[dry-run] done (no hardware, no device, no files written)"
	return 0
}

run_hil() {
	[ -n "$SWITCH_CMD" ] || { echo "hil-dp-switch: --run needs --switch-cmd (hardware undecided; draft §4 H2)" >&2; return 3; }
	[ "${HIL_CONFIRM:-0}" = 1 ] || { echo "hil-dp-switch: --run needs HIL_CONFIRM=1 (touches real hardware + live session)" >&2; return 3; }
	[ -f "$DC" ] || { echo "hil-dp-switch: device-ctl not found: $DC" >&2; return 3; }
	# shellcheck source=/dev/null
	. "$LOCK_LIB"
	device_lock_acquire || return 1

	mkdir -p "$EVID_BASE"
	{
		echo "kind=H2-programmable-hotplug"
		echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		echo "switch_cmd=$SWITCH_CMD"
		echo "rounds=$ROUNDS"
		echo "settle_s=$SETTLE"
		echo "uid=$HIL_UID"
		echo "runtime_dir=$HIL_RUNTIME_DIR"
		echo "wayland_display=$HIL_DISPLAY"
		echo "hardware=undecided"
	} > "$EVID_BASE/hardware.txt"

	local r rc=0
	r=1
	while [ "$r" -le "$ROUNDS" ]; do
		echo "== round $r: off"
		switch_run off || rc=1
		sleep "$SETTLE"
		S_TIMEOUT=$SAMPLE_TIMEOUT "$DC" ssh "$(sample_remote_cmd "$r" off)" \
			> "$EVID_BASE/round$r-off.txt" 2>&1 || rc=1
		echo "== round $r: on"
		switch_run on || rc=1
		sleep "$SETTLE"
		S_TIMEOUT=$SAMPLE_TIMEOUT "$DC" ssh "$(sample_remote_cmd "$r" on)" \
			> "$EVID_BASE/round$r-on.txt" 2>&1 || rc=1
		r=$((r + 1))
	done
	echo "hil-dp-switch: done rc=$rc evidence=$EVID_BASE"
	# 收尾统一屏态终态：最后一轮以 ON 结束 ⇒ 必须熄屏并读回 drm_dpms=Off（防亮屏过夜）
	local td_out td_rc=0
	if [ -x "$REPO/device/scripts/fixture-screen-teardown.sh" ]; then
		td_out=$(bash "$REPO/device/scripts/fixture-screen-teardown.sh" --out "$EVID_BASE" 2>&1) || td_rc=$?
		printf '%s\n' "$td_out" > "$EVID_BASE/screen-teardown.log" 2>/dev/null || true
		printf '%s\n' "$td_out" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)='
	else
		echo "screen_teardown=FAIL reason=missing-helper"
		td_rc=4
	fi
	[ "$td_rc" = 0 ] || rc=1
	return $rc
}

selftest() {
	local out rc=0
	out=$(bash "$SELF_DIR/$(basename "$0")" --dry-run --rounds 2 --switch-cmd 'true %s' 2>&1) || rc=1
	if printf '%s' "$out" | grep -q '\[dry-run\] round 2: switch on'; then
		echo "ok   hil dry-run plan"
	else
		echo "FAIL hil dry-run plan"; rc=1
	fi
	if printf '%s' "$out" | grep -q 'device-ctl ssh'; then
		echo "ok   hil dry-run prints sample command"
	else
		echo "FAIL hil dry-run sample command"; rc=1
	fi
	if DEVICE_CTL=/nonexistent/device-ctl bash "$SELF_DIR/$(basename "$0")" --run >/dev/null 2>&1; then
		echo "FAIL hil --run without switch cmd must fail"; rc=1
	else
		echo "ok   hil --run refuses without --switch-cmd"
	fi
	if [ "$rc" = 0 ]; then
		echo "hil-dp-switch.sh --selftest: OK"
	else
		echo "hil-dp-switch.sh --selftest: FAIL"
	fi
	echo "screen_teardown=N/A (host-only selftest: 无 Linux 面板)"
	return $rc
}

while [ $# -gt 0 ]; do
	case $1 in
	--dry-run) ACTION=dry ;;
	--run) ACTION=run ;;
	--selftest) ACTION=selftest ;;
	--rounds) ROUNDS=${2:-}; shift ;;
	--settle) SETTLE=${2:-}; shift ;;
	--switch-cmd) SWITCH_CMD=${2:-}; shift ;;
	--evidence-dir) EVID_BASE=${2:-}; shift ;;
	-h|--help) usage; exit 0 ;;
	*) echo "hil-dp-switch.sh: unknown argument $1" >&2; usage >&2; exit 2 ;;
	esac
	shift
done

case $ACTION in
dry) dry_run ;;
run) run_hil ;;
selftest) selftest ;;
esac
