#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# dwc3-v20-hwtest-collector.sh — Device-side autonomous collector for dwc3 v20 WP3.
#
# Runs strictly on the v20 test kernel (UTS-guarded) via systemd on boot so the
# user can plug/unplug both Type-C ports on their own schedule without keeping
# USB-NCM or SSH attached. All logs persist on ext4 under /var/tmp/dwc3-v20-hwtest/.
#
# Read-only with respect to USB/Type-C hardware: NEVER writes typec data_role,
# NEVER flashes partitions, NEVER triggers reboot.
set -u

OUT_BASE=${OUT_BASE:-/var/tmp/dwc3-v20-hwtest}
EXPECTED_UTS_FILE=${EXPECTED_UTS_FILE:-/usr/local/lib/dwc3-v20-hwtest/expected-uts}
EXPECTED_UTS=${EXPECTED_UTS:-}
ALLOW_ANY_UTS=${ALLOW_ANY_UTS:-0}
POLL_INTERVAL=${POLL_INTERVAL:-0.5}
MAX_ITERS=${MAX_ITERS:-0}
STOP_FILE=${STOP_FILE:-/tmp/stop-dwc3-v20-hwtest}
DRY_INHIBIT=${DRY_INHIBIT:-0}
NO_DMESG=${NO_DMESG:-0}

# Test seams for offline sandbox simulation
SYSFS_ROOT=${SYSFS_ROOT:-/sys}
PROC_ROOT=${PROC_ROOT:-/proc}
DEBUGFS_ROOT=${DEBUGFS_ROOT:-/sys/kernel/debug}
TRACEFS_ROOT=${TRACEFS_ROOT:-}

ACTUAL_UTS=$(uname -r 2>/dev/null || printf 'unknown')
if [ -z "$EXPECTED_UTS" ] && [ -r "$EXPECTED_UTS_FILE" ]; then
	EXPECTED_UTS=$(head -n 1 "$EXPECTED_UTS_FILE" 2>/dev/null | tr -d '\r\n')
fi

# Hard safety gate: never interfere with production kernels.
if [ "$ALLOW_ANY_UTS" != "1" ] && [ -n "$EXPECTED_UTS" ] && [ "$ACTUAL_UTS" != "$EXPECTED_UTS" ]; then
	printf '[dwc3-v20-collector] skip: uname -r (%s) != expected (%s)\n' "$ACTUAL_UTS" "$EXPECTED_UTS" >&2
	exit 0
fi

BOOT_ID=$(head -n 1 "$PROC_ROOT/sys/kernel/random/boot_id" 2>/dev/null | tr -d '\r\n')
[ -n "$BOOT_ID" ] || BOOT_ID="unknown-$(date +%s)"

OUT="$OUT_BASE/$BOOT_ID"
mkdir -p "$OUT" || exit 1
ln -sfn "$BOOT_ID" "$OUT_BASE/latest" 2>/dev/null || true

: >> "$OUT/watch.tsv"
: >> "$OUT/events.log"
: >> "$OUT/kprobe.log"
: >> "$OUT/kprobe-setup.log"
: >> "$OUT/dmesg-filtered.log"

INHIBIT_PID=""
TRACE_PID=""
TR=""
SUSPEND_MASKED=0
VBLANK_SUPPRESSED=0
DMESG_LAST_LINE=0

# Live coverage flags (informational dashboard; authoritative grading runs in eval.py)
COV_C1_L=0
COV_C1_S=0
COV_C2_L=0
COV_C2_S=0
COV_SWAP_L2S=0
COV_SWAP_S2L=0
COV_OVERLAP=0
COV_EBUSY=0
COV_EBUSY_CNT=0
COV_PANIC_OOPS=0
LAST_ACTIVE_PORT=""
SAW_DETACH_SINCE_ACTIVE=0

ev() {
	printf '[%s] [up=%s] %s\n' "$(date -Is 2>/dev/null || date)" "$(awk '{print $1}' "$PROC_ROOT/uptime" 2>/dev/null || printf '0')" "$*" >> "$OUT/events.log"
}

read_val() {
	if [ -r "$1" ]; then
		head -n 1 "$1" 2>/dev/null | tr -s ' \t\r\n' ' ' | sed 's/^ //;s/ $//'
	else
		printf 'na'
	fi
}

find_tracefs() {
	if [ -n "$TRACEFS_ROOT" ]; then
		[ -w "$TRACEFS_ROOT/kprobe_events" ] && { TR="$TRACEFS_ROOT"; return 0; }
		return 1
	fi
	for _t in /sys/kernel/tracing /sys/kernel/debug/tracing; do
		if [ -w "$_t/kprobe_events" ]; then
			TR="$_t"
			return 0
		fi
	done
	return 1
}

snapshot_dmesg_full() {
	[ "$NO_DMESG" = "1" ] && return 0
	if command -v dmesg >/dev/null 2>&1; then
		if dmesg > "$OUT/dmesg-full.txt.tmp" 2>/dev/null; then
			mv -f "$OUT/dmesg-full.txt.tmp" "$OUT/dmesg-full.txt"
		else
			rm -f "$OUT/dmesg-full.txt.tmp"
		fi
	fi
}

poll_dmesg_delta() {
	[ "$NO_DMESG" = "1" ] && return 0
	command -v dmesg >/dev/null 2>&1 || return 0
	_dm_tmp="$OUT/.dmesg-cur.tmp"
	if ! dmesg > "$_dm_tmp" 2>/dev/null; then
		rm -f "$_dm_tmp"
		return 0
	fi
	_total=$(wc -l < "$_dm_tmp" 2>/dev/null || printf '0')
	if [ "$_total" -lt "$DMESG_LAST_LINE" ]; then
		DMESG_LAST_LINE=0
	fi
	if [ "$_total" -gt "$DMESG_LAST_LINE" ]; then
		_start=$((DMESG_LAST_LINE + 1))
		_vb=$(tail -n "+$_start" "$_dm_tmp" | grep -cE 'drm_crtc_wait_one_vblank|drm_vblank\.c' || true)
		VBLANK_SUPPRESSED=$((VBLANK_SUPPRESSED + _vb))
		tail -n "+$_start" "$_dm_tmp" \
			| grep -vE 'drm_crtc_wait_one_vblank|drm_vblank\.c' \
			| grep -E 'usb|dwc3|ucsi|typec|mux|xhci|gadget|ncm|fsa4480|gpio|pmic_glink|panic|Oops|BUG:|WARNING:|Call trace:|Unable to handle|Internal error:|KASAN|lockdep|request .* was not queued' \
			>> "$OUT/dmesg-filtered.log" 2>/dev/null || true
		if tail -n "+$_start" "$_dm_tmp" | grep -qE 'Kernel panic|Oops:|BUG:|Unable to handle|Internal error:'; then
			COV_PANIC_OOPS=1
		fi
		DMESG_LAST_LINE="$_total"
		printf 'vblank_suppressed=%s\ntotal_lines=%s\n' "$VBLANK_SUPPRESSED" "$DMESG_LAST_LINE" > "$OUT/dmesg-stats.txt.tmp"
		mv -f "$OUT/dmesg-stats.txt.tmp" "$OUT/dmesg-stats.txt"
	fi
	rm -f "$_dm_tmp"
}

write_baseline() {
	{
		printf 'uts=%s\n' "$ACTUAL_UTS"
		printf 'expected_uts=%s\n' "$EXPECTED_UTS"
		printf 'boot_id=%s\n' "$BOOT_ID"
		printf 'started_iso=%s\n' "$(date -Is 2>/dev/null || date)"
		printf 'uptime=%s\n' "$(read_val "$PROC_ROOT/uptime")"
		printf 'cmdline=%s\n' "$(read_val "$PROC_ROOT/cmdline")"
		if command -v qbootctl >/dev/null 2>&1; then
			qbootctl -a 2>/dev/null || true
		fi
		if [ -d "$SYSFS_ROOT/fs/pstore" ]; then
			printf 'pstore_count=%s\n' "$(find "$SYSFS_ROOT/fs/pstore" -mindepth 1 2>/dev/null | wc -l)"
		else
			printf 'pstore_count=na\n'
		fi
		printf 'battery=%s\n' "$(read_val "$SYSFS_ROOT/class/power_supply/qcom-battmgr-bat/capacity")"
		for _n in 0 1; do
			_p="$SYSFS_ROOT/class/typec/port$_n"
			if [ -e "$_p-partner" ]; then _pt=1; else _pt=0; fi
			printf 'port%s partner=%s data=%s power=%s orient=%s\n' \
				"$_n" "$_pt" "$(read_val "$_p/data_role")" "$(read_val "$_p/power_role")" "$(read_val "$_p/orientation")"
		done
		for _sw in "$SYSFS_ROOT/class/usb_role"/*; do
			[ -e "$_sw" ] || continue
			printf 'switch=%s waiting_for_supplier=%s role=%s\n' \
				"${_sw##*/}" "$(read_val "$_sw/waiting_for_supplier")" "$(read_val "$_sw/role")"
		done
		for _chip in "$SYSFS_ROOT/class/mux"/*; do
			[ -e "$_chip" ] || continue
			printf 'mux_chip=%s\n' "${_chip##*/}"
		done
		for _d in "$SYSFS_ROOT/class/udc"/*; do
			[ -e "$_d" ] || continue
			printf 'udc=%s state=%s speed=%s function=%s\n' \
				"${_d##*/}" "$(read_val "$_d/state")" "$(read_val "$_d/current_speed")" "$(read_val "$_d/function")"
		done
		printf 'g1_udc=%s\n' "$(read_val "$SYSFS_ROOT/kernel/config/usb_gadget/g1/UDC")"
		if [ -r "$DEBUGFS_ROOT/gpio" ]; then
			grep -E 'gpio29[[:space:]]*:|gpio-29[[:space:]]' "$DEBUGFS_ROOT/gpio" 2>/dev/null || true
		fi
		if [ -r "$PROC_ROOT/kallsyms" ]; then
			awk '$3 ~ /^(usb_hs_mux_probe|usb_hs_mux_set_role|usb_role_switch_register_group|usb_role_switch_at_endpoint|fsa4480_probe|mux_gpio_probe|mux_control_select_delay|mux_control_deselect)$/ {print "symbol=" $3}' "$PROC_ROOT/kallsyms" 2>/dev/null || true
		fi
		if [ -r "$PROC_ROOT/modules" ]; then
			printf 'loaded_modules=%s\n' "$(wc -l < "$PROC_ROOT/modules")"
		fi
	} > "$OUT/baseline.txt"
}

add_probe() {
	_ptype=$1
	_pname=$2
	_psym=$3
	_pargs=$4
	_pfallback=$5

	if grep -q "^${_ptype}:kprobes/${_pname} " "$TR/kprobe_events" 2>/dev/null; then
		printf 'OK (existing): %s:kprobes/%s %s\n' "$_ptype" "$_pname" "$_psym" >> "$OUT/kprobe-setup.log"
		return 0
	fi
	if [ -n "$_pargs" ]; then
		if printf '%s:kprobes/%s %s %s\n' "$_ptype" "$_pname" "$_psym" "$_pargs" >> "$TR/kprobe_events" 2>/dev/null; then
			printf 'OK: %s:kprobes/%s %s %s\n' "$_ptype" "$_pname" "$_psym" "$_pargs" >> "$OUT/kprobe-setup.log"
			return 0
		fi
	fi
	if [ -n "$_pfallback" ]; then
		if printf '%s:kprobes/%s %s %s\n' "$_ptype" "$_pname" "$_psym" "$_pfallback" >> "$TR/kprobe_events" 2>/dev/null; then
			printf 'OK (fallback): %s:kprobes/%s %s %s\n' "$_ptype" "$_pname" "$_psym" "$_pfallback" >> "$OUT/kprobe-setup.log"
			return 0
		fi
	else
		if printf '%s:kprobes/%s %s\n' "$_ptype" "$_pname" "$_psym" >> "$TR/kprobe_events" 2>/dev/null; then
			printf 'OK (bare): %s:kprobes/%s %s\n' "$_ptype" "$_pname" "$_psym" >> "$OUT/kprobe-setup.log"
			return 0
		fi
	fi
	printf 'FAIL: %s:kprobes/%s %s\n' "$_ptype" "$_pname" "$_psym" >> "$OUT/kprobe-setup.log"
	return 1
}

setup_kprobes() {
	if ! find_tracefs; then
		ev "WARN: no writable tracefs kprobe_events; kprobes skipped"
		return 0
	fi
	ev "tracefs=$TR; registering kprobes + kretprobes"

	# Entry probes (exact non-inlined symbols verified against v20 System.map)
	add_probe p usb_hs_mux_set_role        usb_hs_mux_set_role        'sw=%x0 role=%x1:u32' '' || true
	add_probe p usb_role_switch_set_role   usb_role_switch_set_role   'sw=%x0 role=%x1:u32' '' || true
	add_probe p mux_control_deselect       mux_control_deselect       'mux=%x0'             '' || true
	add_probe p mux_control_select_delay   mux_control_select_delay   'mux=%x0 state=%x1:u32' '' || true
	add_probe p mux_gpio_set               mux_gpio_set               'mux=%x0 state=%x1:s32' '' || true
	add_probe p dwc3_set_role              dwc3_set_role              'sw=%x0 role=%x1:u32' '' || true
	add_probe p __dwc3_set_mode            __dwc3_set_mode            ''                    '' || true
	add_probe p dwc3_gadget_exit           dwc3_gadget_exit           ''                    '' || true
	add_probe p dwc3_gadget_init           dwc3_gadget_init           ''                    '' || true
	add_probe p dwc3_host_exit             dwc3_host_exit             ''                    '' || true
	add_probe p dwc3_host_init             dwc3_host_init             ''                    '' || true
	add_probe p dwc3_set_prtcap            dwc3_set_prtcap            ''                    '' || true
	add_probe p dwc3_core_soft_reset       dwc3_core_soft_reset       ''                    '' || true
	add_probe p dwc3_qcom_set_role_notifier dwc3_qcom_set_role_notifier ''                  '' || true

	# Return probes (kretprobes) — captures -EBUSY (-16) on overlapping port requests!
	# shellcheck disable=SC2016
	add_probe r usb_hs_mux_set_role_ret       usb_hs_mux_set_role       'ret=$retval:s32' 'ret=$retval' || true
	# shellcheck disable=SC2016
	add_probe r usb_role_switch_set_role_ret  usb_role_switch_set_role  'ret=$retval:s32' 'ret=$retval' || true
	# shellcheck disable=SC2016
	add_probe r mux_control_select_delay_ret  mux_control_select_delay  'ret=$retval:s32' 'ret=$retval' || true

	printf '1\n' > "$TR/tracing_on" 2>/dev/null || true
	printf '1\n' > "$TR/events/kprobes/enable" 2>/dev/null || true
	ev "kprobes enabled: events=$(grep -c . "$TR/kprobe_events" 2>/dev/null || printf 0)"

	if [ -r "$TR/trace_pipe" ]; then
		cat "$TR/trace_pipe" >> "$OUT/kprobe.log" 2>/dev/null &
		TRACE_PID=$!
		ev "trace_pipe reader pid=$TRACE_PID"
	fi
}

update_ebusy_count() {
	if [ -s "$OUT/kprobe.log" ]; then
		_ec=$(grep -cE 'usb_hs_mux_set_role_ret:.*ret=(-16|0xfffffff0|0xfffffffffffffff0|4294967280)\b' "$OUT/kprobe.log" 2>/dev/null || true)
		COV_EBUSY_CNT=${_ec:-0}
		if [ "$COV_EBUSY_CNT" -gt 0 ]; then
			COV_EBUSY=1
		fi
	fi
}

mark_flag() {
	if [ "$1" = "1" ]; then printf '[x]'; else printf '[ ]'; fi
}

write_progress() {
	_p_iso=$1
	_p_up=$2
	_p_gp=$3
	_p_p0r=$4
	_p_p0p=$5
	_p_p1r=$6
	_p_p1p=$7
	_p_us=$8
	_p_uc=$9
	shift 9
	_p_ul=$1

	update_ebusy_count

	{
		printf '=== dwc3 v20 WP3 live progress ===\n'
		printf 'uts=%s  boot_id=%s  uptime=%s  iso=%s\n' "$ACTUAL_UTS" "$BOOT_ID" "$_p_up" "$_p_iso"
		printf 'live: gpio29=%s  p0=[%s]/partner=%s  p1=[%s]/partner=%s  udc=%s/%s  usb=%s\n' \
			"$_p_gp" "$_p_p0r" "$_p_p0p" "$_p_p1r" "$_p_p1p" "$_p_us" "$_p_uc" "$_p_ul"
		printf '\n'
		printf '%s C1-L      Long-edge (port0) device role (gpio29=out low, UDC configured)\n' "$(mark_flag "$COV_C1_L")"
		printf '%s C1-S      Short-edge (port1) device role (gpio29=out high, UDC configured)\n' "$(mark_flag "$COV_C1_S")"
		printf '%s C2-L      Long-edge (port0) host role (OTG peripheral enumerated)\n' "$(mark_flag "$COV_C2_L")"
		printf '%s C2-S      Short-edge (port1) host role (OTG peripheral enumerated)\n' "$(mark_flag "$COV_C2_S")"
		printf '%s SWAP-L2S  Sequential swap Long -> detached -> Short\n' "$(mark_flag "$COV_SWAP_L2S")"
		printf '%s SWAP-S2L  Sequential swap Short -> detached -> Long\n' "$(mark_flag "$COV_SWAP_S2L")"
		printf '%s OVERLAP   Dual-partner overlap seen (both port0 & port1 attached)\n' "$(mark_flag "$COV_OVERLAP")"
		printf '%s EBUSY     usb_hs_mux_set_role returned -EBUSY (-16) (count=%s)\n' "$(mark_flag "$COV_EBUSY")" "$COV_EBUSY_CNT"
		printf '%s STABILITY Zero panic/Oops/BUG so far (vblank_suppressed=%s)\n' "$(mark_flag "$((1 - COV_PANIC_OOPS))")" "$VBLANK_SUPPRESSED"
	} > "$OUT/progress.txt.tmp"
	mv -f "$OUT/progress.txt.tmp" "$OUT/progress.txt"

	cat > "$OUT/progress.json.tmp" <<EOF
{
  "uts": "$ACTUAL_UTS",
  "boot_id": "$BOOT_ID",
  "uptime": "$_p_up",
  "iso": "$_p_iso",
  "live": {
    "gpio29": "$_p_gp",
    "p0_data_role": "$_p_p0r",
    "p0_partner": $_p_p0p,
    "p1_data_role": "$_p_p1r",
    "p1_partner": $_p_p1p,
    "udc_state": "$_p_us",
    "udc_speed": "$_p_uc",
    "usb_devices": "$_p_ul"
  },
  "coverage": {
    "c1_long": $COV_C1_L,
    "c1_short": $COV_C1_S,
    "c2_long": $COV_C2_L,
    "c2_short": $COV_C2_S,
    "swap_l2s": $COV_SWAP_L2S,
    "swap_s2l": $COV_SWAP_S2L,
    "overlap_seen": $COV_OVERLAP,
    "ebusy_seen": $COV_EBUSY,
    "ebusy_count": $COV_EBUSY_CNT,
    "panic_or_oops_seen": $COV_PANIC_OOPS,
    "vblank_suppressed": $VBLANK_SUPPRESSED
  }
}
EOF
	mv -f "$OUT/progress.json.tmp" "$OUT/progress.json"
}

cleanup() {
	ev "collector stopping (iters=$ITER)"
	if [ -n "$TRACE_PID" ]; then
		kill "$TRACE_PID" 2>/dev/null || true
		wait "$TRACE_PID" 2>/dev/null || true
	fi
	if [ -n "$TR" ] && [ -w "$TR/events/kprobes/enable" ]; then
		printf '0\n' > "$TR/events/kprobes/enable" 2>/dev/null || true
	fi
	if [ -n "$INHIBIT_PID" ]; then
		kill "$INHIBIT_PID" 2>/dev/null || true
		wait "$INHIBIT_PID" 2>/dev/null || true
	fi
	if [ "$SUSPEND_MASKED" = "1" ] && command -v systemctl >/dev/null 2>&1; then
		systemctl unmask --runtime suspend.target sleep.target >/dev/null 2>&1 || true
	fi
	poll_dmesg_delta
	snapshot_dmesg_full
	sync 2>/dev/null || true
}
trap cleanup EXIT INT TERM

ev "collector start pid=$$ uts=$ACTUAL_UTS boot_id=$BOOT_ID out=$OUT"

# ---- Power-key / suspend protection (prevents v18 black-screen suspend pitfall) ----
if [ "$DRY_INHIBIT" != "1" ]; then
	if command -v systemd-inhibit >/dev/null 2>&1; then
		systemd-inhibit --what=handle-power-key:sleep:idle --mode=block \
			--who=dwc3-v20-hwtest --why="dwc3 v20 autonomous hwtest" \
			sleep 86400 >/dev/null 2>&1 &
		INHIBIT_PID=$!
		ev "systemd-inhibit started pid=$INHIBIT_PID"
	fi
	if command -v systemctl >/dev/null 2>&1; then
		_m=$(systemctl mask --runtime suspend.target sleep.target 2>&1 | tr '\n' ' ')
		SUSPEND_MASKED=1
		ev "systemctl mask --runtime suspend.target sleep.target -> $_m"
	fi
fi

write_baseline
setup_kprobes
snapshot_dmesg_full

if [ ! -s "$OUT/watch.tsv" ]; then
	printf '#ts\tuptime\tiso\tgpio29\tp0_data_role\tp0_power_role\tp0_orient\tp0_partner\tp1_data_role\tp1_power_role\tp1_orient\tp1_partner\tudc_state\tudc_fn\tudc_speed\tctrl_role\tusb_devices\tusb_role_switches\tboot_id\n' >> "$OUT/watch.tsv"
fi

ITER=0
PREV_STATE=""
while :; do
	[ -e "$STOP_FILE" ] && { ev "stop file $STOP_FILE detected"; break; }
	ITER=$((ITER + 1))

	now=$(date +%s)
	up=$(awk '{print $1}' "$PROC_ROOT/uptime" 2>/dev/null || printf '0')
	iso=$(date -Is 2>/dev/null || date)

	# GPIO29 state from debugfs (state 0 = out low = long edge, state 1 = out high = short edge)
	gp="na"
	if [ -r "$DEBUGFS_ROOT/gpio" ]; then
		_gpline=$(grep -E 'gpio29[[:space:]]*:|gpio-29[[:space:]]' "$DEBUGFS_ROOT/gpio" 2>/dev/null | head -n 1 || true)
		_gpval=$(printf '%s' "$_gpline" | grep -oE '(out|in)[[:space:]]+(low|high)' | head -n 1 | tr -s ' \t' ' ' || true)
		[ -n "$_gpval" ] && gp="$_gpval"
	fi

	# Type-C port0 / port1
	p0r=$(read_val "$SYSFS_ROOT/class/typec/port0/data_role")
	p0pw=$(read_val "$SYSFS_ROOT/class/typec/port0/power_role")
	p0or=$(read_val "$SYSFS_ROOT/class/typec/port0/orientation")
	if [ -e "$SYSFS_ROOT/class/typec/port0-partner" ]; then p0p=1; else p0p=0; fi

	p1r=$(read_val "$SYSFS_ROOT/class/typec/port1/data_role")
	p1pw=$(read_val "$SYSFS_ROOT/class/typec/port1/power_role")
	p1or=$(read_val "$SYSFS_ROOT/class/typec/port1/orientation")
	if [ -e "$SYSFS_ROOT/class/typec/port1-partner" ]; then p1p=1; else p1p=0; fi

	# UDC
	_u="$SYSFS_ROOT/class/udc/a600000.usb"
	us=$(read_val "$_u/state")
	uf=$(read_val "$_u/function")
	uc=$(read_val "$_u/current_speed")
	cr=$(read_val "$SYSFS_ROOT/class/usb_role/a600000.usb-role-switch/role")

	# Real enumerated USB devices (excluding root hubs usb* and interfaces *:*)
	ul=""
	for _dev in "$SYSFS_ROOT/bus/usb/devices"/*; do
		[ -d "$_dev" ] || continue
		_dn=${_dev##*/}
		case "$_dn" in
			usb*|*:*) continue ;;
		esac
		[ -r "$_dev/idVendor" ] || continue
		_vid=$(head -n 1 "$_dev/idVendor" 2>/dev/null | tr -d '\r\n')
		_pid=$(head -n 1 "$_dev/idProduct" 2>/dev/null | tr -d '\r\n')
		_spd=$(head -n 1 "$_dev/speed" 2>/dev/null | tr -d '\r\n')
		ul="${ul}${ul:+,}${_dn}(${_vid}:${_pid}@${_spd})"
	done
	[ -n "$ul" ] || ul="none"

	# usb_role switches
	rs=""
	for _r in "$SYSFS_ROOT/class/usb_role"/*; do
		[ -e "$_r" ] || continue
		_rn=${_r##*/}
		_rw=$(read_val "$_r/waiting_for_supplier")
		_rr=$(read_val "$_r/role")
		rs="${rs}${_rn}:w${_rw}/r${_rr};"
	done
	[ -n "$rs" ] || rs="na"

	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$now" "$up" "$iso" "$gp" \
		"$p0r" "$p0pw" "$p0or" "$p0p" \
		"$p1r" "$p1pw" "$p1or" "$p1p" \
		"$us" "$uf" "$uc" "$cr" "$ul" "$rs" "$BOOT_ID" >> "$OUT/watch.tsv"

	# Update live coverage heuristics
	_cur_active=""
	if [ "$p0p" = "1" ] && [ "$p1p" = "1" ]; then
		COV_OVERLAP=1
	elif [ "$p0p" = "1" ] && [ "$p1p" = "0" ]; then
		case "$p0r" in
			*"[device]"*)
				if [ "$gp" = "out low" ] && [ "$us" = "configured" ]; then
					COV_C1_L=1
					_cur_active="port0"
				fi
				;;
			*"[host]"*)
				if [ "$gp" = "out low" ] && [ "$ul" != "none" ]; then
					COV_C2_L=1
					_cur_active="port0"
				fi
				;;
		esac
	elif [ "$p1p" = "1" ] && [ "$p0p" = "0" ]; then
		case "$p1r" in
			*"[device]"*)
				if [ "$gp" = "out high" ] && [ "$us" = "configured" ]; then
					COV_C1_S=1
					_cur_active="port1"
				fi
				;;
			*"[host]"*)
				if [ "$gp" = "out high" ] && [ "$ul" != "none" ]; then
					COV_C2_S=1
					_cur_active="port1"
				fi
				;;
		esac
	elif [ "$p0p" = "0" ] && [ "$p1p" = "0" ]; then
		if [ -n "$LAST_ACTIVE_PORT" ]; then
			SAW_DETACH_SINCE_ACTIVE=1
		fi
	fi

	if [ -n "$_cur_active" ]; then
		if [ "$SAW_DETACH_SINCE_ACTIVE" = "1" ]; then
			if [ "$LAST_ACTIVE_PORT" = "port0" ] && [ "$_cur_active" = "port1" ]; then
				COV_SWAP_L2S=1
			elif [ "$LAST_ACTIVE_PORT" = "port1" ] && [ "$_cur_active" = "port0" ]; then
				COV_SWAP_S2L=1
			fi
		fi
		LAST_ACTIVE_PORT="$_cur_active"
		SAW_DETACH_SINCE_ACTIVE=0
	fi

	STATE="gpio29=$gp p0=[$p0r]/p=$p0p p1=[$p1r]/p=$p1p udc=$us/$uf/$uc ctrl=$cr usb=$ul"
	_state_changed=0
	if [ "$STATE" != "$PREV_STATE" ]; then
		ev "STATE-CHANGE $STATE"
		PREV_STATE="$STATE"
		_state_changed=1
	fi

	# Poll dmesg every ~2s (4 iterations at 0.5s)
	if [ $((ITER % 4)) -eq 1 ]; then
		poll_dmesg_delta
	fi

	# Refresh live dashboard on state change or every ~5s (10 iterations)
	if [ "$_state_changed" = "1" ] || [ $((ITER % 10)) -eq 1 ]; then
		write_progress "$iso" "$up" "$gp" "$p0r" "$p0p" "$p1r" "$p1p" "$us" "$uc" "$ul"
	fi

	# Periodic full dmesg snapshot & disk sync every ~15s (30 iterations)
	if [ $((ITER % 30)) -eq 0 ]; then
		snapshot_dmesg_full
		sync 2>/dev/null || true
	fi

	if [ "$MAX_ITERS" -gt 0 ] && [ "$ITER" -ge "$MAX_ITERS" ]; then
		ev "MAX_ITERS=$MAX_ITERS reached"
		break
	fi

	sleep "$POLL_INTERVAL"
done
