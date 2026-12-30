#!/bin/sh
# window-watch.sh — v19 hwtest 物理换线窗口的设备侧自动 watcher（POSIX sh）
#
# 部署（整文件 scp 到设备 /tmp 再 sh，禁 ssh heredoc 写）：
#   scp window-watch.sh root@192.168.7.1:/tmp/window-watch.sh
#   ssh root@192.168.7.1 'nohup setsid sh /tmp/window-watch.sh >/dev/null 2>&1 &'
# 停止：touch /tmp/stop-v19watch   或等 DUR 秒（默认 700）自然结束。
#
# 产出（全部落在 disk：/var/tmp/v19-hwtest-window/）：
#   watch.tsv        每 0.5 s 一行（tab 分隔，列见 header）
#   events.log       状态变化摘要行 + 关键事件（kprobe/inhibit/mask/stop）
#   kprobe.log       trace_pipe 全量落盘
#   dmesg-filter.log 关键 dmesg 行增量落盘
# 只读采样：不写 typec data_role、不重启、不碰电源键。
OUT=${OUT:-/var/tmp/v19-hwtest-window}
DUR=${DUR:-700}
STOP=${STOP:-/tmp/stop-v19watch}
PIDFILE=${PIDFILE:-/tmp/v19watch.pid}
TR=""
for t in /sys/kernel/debug/tracing /sys/kernel/tracing; do
	[ -w "$t/kprobe_events" ] && { TR=$t; break; }
done

mkdir -p "$OUT" || exit 1
: >> "$OUT/watch.tsv"
: >> "$OUT/events.log"
: >> "$OUT/kprobe.log"
: >> "$OUT/dmesg-filter.log"
printf '%s\n' "$$" > "$PIDFILE"
ev() { printf '[%s] %s\n' "$(date -Is)" "$*" >> "$OUT/events.log"; }
ev "watcher start pid=$$ DUR=$DUR OUT=$OUT tracefs=$TR"

# ---- 防挂起（v18 incident：短按电源键触发 suspend 导致全盲）----
if command -v systemd-inhibit >/dev/null 2>&1; then
	systemd-inhibit --what=handle-power-key:sleep:idle --mode=block \
		--who=v19-hwtest --why=swap sleep "$DUR" >/dev/null 2>&1 &
	ev "systemd-inhibit started pid=$!"
fi
if command -v systemctl >/dev/null 2>&1; then
	m=$(systemctl mask --runtime suspend.target 2>&1 | tr '\n' ' ')
	ev "systemctl mask --runtime suspend.target -> $m"
	ev "suspend.target state: $(systemctl is-enabled suspend.target 2>&1 | tr '\n' ' ')"
fi

# ---- kprobes（13 个，口径 = device-kprobe-nonphysical.txt）----
KP="usb_hs_mux_set_role usb_role_switch_set_role dwc3_set_role __dwc3_set_mode dwc3_gadget_exit dwc3_gadget_init dwc3_host_exit dwc3_host_init dwc3_set_prtcap dwc3_core_soft_reset dwc3_qcom_set_role_notifier mux_control_deselect mux_control_select_delay"
if [ -n "$TR" ]; then
	for fn in $KP; do
		if grep -q "^p:kprobes/$fn " "$TR/kprobe_events" 2>/dev/null; then
			ev "kprobe $fn: already registered"
			continue
		fi
		if printf 'p:kprobes/%s %s\n' "$fn" "$fn" >> "$TR/kprobe_events" 2>/dev/null; then
			ev "kprobe $fn: add OK"
		else
			ev "kprobe $fn: add FAILED"
		fi
	done
	ev "kprobe_events lines=$(grep -c . "$TR/kprobe_events" 2>/dev/null)"
	printf '1\n' > "$TR/tracing_on" 2>/dev/null
	printf '1\n' >> "$TR/events/kprobes/enable" 2>/dev/null
	ev "tracing_on=$(cat "$TR/tracing_on" 2>&1) kprobes_enable=$(cat "$TR/events/kprobes/enable" 2>&1)"
	cat "$TR/trace_pipe" >> "$OUT/kprobe.log" 2>/dev/null &
	ev "trace_pipe reader pid=$!"
else
	ev "WARN: no writable tracefs kprobe_events; kprobe skipped"
fi

# ---- header + 主循环 ----
printf '#ts\tiso\tgpio29\tp0_data_role\tp0_partner\tp1_data_role\tp1_partner\tudc_state\tudc_fn\tudc_speed\tusb_devices\tusb_role_switches\tboot_id\n' >> "$OUT/watch.tsv"
BOOTID=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null | tr -d '\n')
ev "boot_id=$BOOTID uname_r=$(uname -r)"
END=$(( $(date +%s) + DUR ))
i=0
PREV=""
DML=0
while :; do
	[ -e "$STOP" ] && { ev "stop file $STOP seen"; break; }
	now=$(date +%s)
	[ "$now" -ge "$END" ] && { ev "duration $DUR s reached"; break; }
	i=$((i + 1))

	# gpio29（debugfs；mux state 代理：state 0 = 长边）
	gp=$(grep -E 'gpio-?29' /sys/kernel/debug/gpio 2>/dev/null | head -1 | tr -s ' \t' ' ' | sed 's/^ //;s/ $//')
	gp=$(printf '%s' "$gp" | grep -oE '(out|in) (low|high)' | head -1)
	[ -n "$gp" ] || gp="na"

	# typec port0/port1
	p0r=$(tr -s ' \n' ' ' < /sys/class/typec/port0/data_role 2>/dev/null)
	p1r=$(tr -s ' \n' ' ' < /sys/class/typec/port1/data_role 2>/dev/null)
	[ -n "$p0r" ] || p0r="na"
	[ -n "$p1r" ] || p1r="na"
	[ -d /sys/class/typec/port0-partner ] && p0p=1 || p0p=0
	[ -d /sys/class/typec/port1-partner ] && p1p=1 || p1p=0

	# UDC
	U=/sys/class/udc/a600000.usb
	us=$(cat $U/state 2>/dev/null); [ -n "$us" ] || us="na"
	uf=$(cat $U/function 2>/dev/null); [ -n "$uf" ] || uf="na"
	uc=$(cat $U/current_speed 2>/dev/null); [ -n "$uc" ] || uc="na"

	# /sys/bus/usb/devices 列表（只取有 idVendor 的真实设备 + 计数）
	ul=$(ls /sys/bus/usb/devices 2>/dev/null | tr '\n' ',' | sed 's/,$//')
	[ -n "$ul" ] || ul="na"

	# usb_role switches（名字随内核版本不同：v19 = usb-hs-mux-port{0,1}-role-switch）
	rs=""
	for r in /sys/class/usb_role/*; do
		[ -e "$r" ] || continue
		n=${r##*/}
		w=$(cat "$r/waiting_for_supplier" 2>/dev/null); [ -n "$w" ] || w=x
		rl=$(cat "$r/role" 2>/dev/null); [ -n "$rl" ] || rl=none
		rs="$rs$n:w$w/r$rl;"
	done
	[ -n "$rs" ] || rs="na"

	iso=$(date -Is)
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
		"$now" "$iso" "$gp" "$p0r" "$p0p" "$p1r" "$p1p" \
		"$us" "$uf" "$uc" "$ul" "$rs" "$BOOTID" >> "$OUT/watch.tsv"

	STATE="gpio29=$gp p0=[$p0r]/partner=$p0p p1=[$p1r]/partner=$p1p udc=$us/$uf/$uc usb=$ul roles=$rs boot=$BOOTID"
	if [ "$STATE" != "$PREV" ]; then
		ev "STATE-CHANGE $STATE"
		PREV=$STATE
	fi

	# dmesg 增量（每 4 次 ≈ 2 s）
	if [ $((i % 4)) = 1 ]; then
		d=$(dmesg 2>/dev/null | grep -E "new (SuperSpeed|high-speed|full-speed).*USB device|new .*USB device|xhci-hcd|usb-hs-mux|panic|Oops|BUG")
		if [ -n "$d" ]; then
			n=$(printf '%s\n' "$d" | grep -c .)
		else
			n=0
		fi
		if [ "$n" -gt "$DML" ]; then
			printf '%s\n' "$d" | tail -n +$((DML + 1)) >> "$OUT/dmesg-filter.log"
			ev "dmesg matched lines $DML -> $n"
			DML=$n
		fi
	fi

	sleep 0.5
done

ev "watcher exit after $i iterations"
