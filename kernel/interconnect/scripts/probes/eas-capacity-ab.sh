#!/bin/sh
# eas-capacity-ab.sh — EAS `capacity-dmips-mhz` A/B 探针（设备侧 POSIX sh，autotest-cycle.sh --test 投放）
#
# 采：sched_energy_aware 字节数 / 八核 cpu_capacity / 3×60 s current_now（均值+标准差+符号）/
#     time_in_state 60 s 差分（policy0、policy6）/ cpuss-0-0 温度 / 背光前后值 / uname -r。
# 判据出处：kernel/interconnect/archive/20261219-reports-old/sm8750-eas-capacity-prep-20261202.md §1.2-1.3
#   基线（无属性）: EA 字节数 0、八核 1024、dmesg 有 "fallback to 1024"
#   期望（有属性）: EA 字节数 2（"1\n"）、cpu0-5 884、cpu6-7 1024、无 fallback 行
# 只读：不写任何 sysfs 节点，不改 governor，不加载/卸载模块，不主动加负载。
# 时长：等 battmgr 节点（≤180 s）+ 等电流可读（≤300 s）+ 3×60 s + 60 s（time_in_state）
#   ⇒ 调用方 --test-timeout ≥ 780，且 settle 要给足（systemd 起来后模块栈才补齐）。
#   等 battmgr 的原因：一轮实测（device/runs/autotest-20261202T035759Z-easab-ctl）在 systemd 仍 starting 时
#   /sys/class/power_supply/qcom-battmgr-* 还没出现，电流全 NA；这里轮询到就绪再采，别丢判据。

set -u

BATT=/sys/class/power_supply/qcom-battmgr-bat
USB=/sys/class/power_supply/qcom-battmgr-usb
BL=/sys/class/backlight/aw99706-backlight
TZ_CPUSS=/sys/class/thermal/thermal_zone13   # type=cpuss-0-0-thermal（U1 现态；探针里按 type 复核）

rd() { cat "$1" 2>/dev/null || echo NA; }
dtprop() {   # <cpu 节点路径> → 大端 u32 的十六进制串（1024 = "00000400"）
	od -An -tx1 "$1" 2>/dev/null | tr -d ' \n'
}

# cpuss-0-0-thermal 的 zone 号按 type 现查（不写死，换内核不会静默读错核）
for z in /sys/class/thermal/thermal_zone*; do
	[ "$(rd "$z/type")" = "cpuss-0-0-thermal" ] && TZ_CPUSS=$z
done

echo "UTS=$(uname -r)"
echo "TS_START=$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# battmgr 就绪等待（有界 180 s；就绪判据 = current_now 可读）
waited=0
while [ ! -r "$BATT/current_now" ] && [ "$waited" -lt 180 ]; do
	sleep 10; waited=$((waited + 10))
done
echo "WAIT_BATT_S=$waited"
echo "POWER_SUPPLIES=$(ls /sys/class/power_supply/ 2>/dev/null | tr '\n' ',' )"

# --- 静态量（boot 时决定，不随负载变） ---

echo "EA_BYTES=$(wc -c < /proc/sys/kernel/sched_energy_aware 2>/dev/null || echo NA)"
echo "EA_VALUE=$(tr -d '\n' < /proc/sys/kernel/sched_energy_aware 2>/dev/null || echo NA)"
for i in 0 1 2 3 4 5 6 7; do
	echo "CAP$i=$(rd /sys/devices/system/cpu/cpu$i/cpu_capacity)"
done
echo "DTP_CPU0_HEX=$(dtprop /sys/firmware/devicetree/base/cpus/cpu@0/capacity-dmips-mhz)"
echo "DTP_CPU6_HEX=$(dtprop /sys/firmware/devicetree/base/cpus/cpu@10000/capacity-dmips-mhz)"
echo "GOV0=$(rd /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)"
echo "GOV6=$(rd /sys/devices/system/cpu/cpufreq/policy6/scaling_governor)"
echo "FMAX0=$(rd /sys/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq)"
echo "FMAX6=$(rd /sys/devices/system/cpu/cpufreq/policy6/cpuinfo_max_freq)"
echo "BL_BEFORE=$(rd "$BL/brightness")"
echo "BL_MAX=$(rd "$BL/max_brightness")"
echo "TEMP_CPUSS_START=$(rd "$TZ_CPUSS/temp")"
echo "TZ_CPUSS=$(basename "$TZ_CPUSS")"
echo "DMESG_FALLBACK_1024=$(dmesg 2>/dev/null | grep -ci 'fallback to 1024')"
echo "DMESG_EAS=$(dmesg 2>/dev/null | grep -ci 'energy aware scheduling')"

# --- 电流：先等 battmgr 真能给出数字（≤300 s），再 3×60 s 采样（瞬时读数；符号随采样保留） ---
# 2026-12-02 两轮实测：power_supply 节点存在 ≠ 能读到值（ucsi-source-psy-* 未上时
# current_now 读空）⇒ 判据用「读出的串是非空整数」，不用「节点可读」。
cur() { v=$(cat "$BATT/current_now" 2>/dev/null); case "$v" in ''|*[!-0-9]*) printf 'NA' ;; *) printf '%s' "$v" ;; esac; }
cwait=0; C=NA; trace=""
while [ "$cwait" -lt 300 ]; do
	C=$(cur)
	trace="$trace ${cwait}s:$C/ucsi$(ls -d /sys/class/power_supply/ucsi-source-psy-* 2>/dev/null | wc -l)"
	[ "$C" != NA ] && break
	sleep 20; cwait=$((cwait + 20))
done
echo "CUR_WAIT_TRACE=$trace"
echo "CUR_READY_S=$cwait"
if [ "$C" != NA ]; then
	c1=$C; sleep 60
	c2=$(cur); sleep 60
	c3=$(cur); sleep 60
else
	c1=NA; c2=NA; c3=NA
fi
echo "CUR_RAW=$c1 $c2 $c3"
echo "CUR0=$(cur)"
printf '%s\n' "$c1" "$c2" "$c3" | awk '
	$1 ~ /^-?[0-9]+$/ {
		X[NR] = $1; s += $1; ss += $1 * $1; n++
		if (NR == 1 || $1 < mn) mn = $1
		if (NR == 1 || $1 > mx) mx = $1
	}
	END {
		if (n == 0) { print "CUR_MEAN=NA"; print "CUR_STDEV=NA"; print "CUR_MIN=NA"; print "CUR_MAX=NA"; exit }
		m = s / n
		v = (n > 1) ? (ss / n - m * m) : 0
		if (v < 0) v = 0
		printf "CUR_MEAN=%.0f\nCUR_STDEV=%.0f\nCUR_MIN=%d\nCUR_MAX=%d\n", m, sqrt(v), mn, mx
	}'
echo "VOLT=$(rd "$BATT/voltage_now")"
echo "BATT_STATUS=$(rd "$BATT/status")"
echo "BATT_CAP=$(rd "$BATT/capacity")"
echo "USB_ONLINE=$(rd "$USB/online")"

# --- time_in_state 60 s 差分（policy0 = cpu0-5，policy6 = cpu6-7） ---
TIS0=/sys/devices/system/cpu/cpufreq/policy0/stats/time_in_state
TIS6=/sys/devices/system/cpu/cpufreq/policy6/stats/time_in_state
[ -r "$TIS0" ] && cp "$TIS0" /tmp/tis0.before
[ -r "$TIS6" ] && cp "$TIS6" /tmp/tis6.before
sleep 60
[ -r "$TIS0" ] && cp "$TIS0" /tmp/tis0.after
[ -r "$TIS6" ] && cp "$TIS6" /tmp/tis6.after

for p in 0 6; do
	if [ -r "/tmp/tis$p.before" ] && [ -r "/tmp/tis$p.after" ]; then
		join /tmp/tis$p.before /tmp/tis$p.after | awk -v p="$p" '
			{ d = $3 - $2; if (d < 0) d = 0; tot += d; wsum += d * $1
			  if (d > top) { top = d; tf = $1 } }
			END {
				printf "TIS%d_TOTAL_TICKS=%d\n", p, tot
				printf "TIS%d_TOP_FREQ=%s\n", p, (tf == "" ? "NA" : tf)
				printf "TIS%d_TOP_TICKS=%d\n", p, top
				printf "TIS%d_MEAN_FREQ=%d\n", p, (tot > 0 ? wsum / tot : 0)
			}'
		echo "TIS${p}_STATES=$(wc -l < /tmp/tis$p.after)"
	else
		echo "TIS${p}_TOTAL_TICKS=NA"; echo "TIS${p}_TOP_FREQ=NA"
		echo "TIS${p}_TOP_TICKS=NA"; echo "TIS${p}_MEAN_FREQ=NA"; echo "TIS${p}_STATES=NA"
	fi
done

# --- 结束后复读（背光前后必须一致） ---
echo "TS_END=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "TEMP_CPUSS_END=$(rd "$TZ_CPUSS/temp")"
echo "BL_AFTER=$(rd "$BL/brightness")"
echo "EA_BYTES_END=$(wc -c < /proc/sys/kernel/sched_energy_aware 2>/dev/null || echo NA)"
for i in 0 5 6 7; do
	echo "CAP${i}_END=$(rd /sys/devices/system/cpu/cpu$i/cpu_capacity)"
done
echo "PROBE_DONE=1"
