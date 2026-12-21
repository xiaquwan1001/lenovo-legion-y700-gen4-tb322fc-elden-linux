#!/bin/bash
# iio-b34.sh — B34（iio-sensor-proxy 疑似忙等 + SEGV）一手取证宿主入口：check / arm / status / capture / collect / disarm
#
# 用法：
#   scripts/iio-b34.sh check           只读体检（设备态/工具/空间/coredump/既有日志线索）→ device/out/iio-b34/check-<ts>.log
#   scripts/iio-b34.sh arm --yes       上机布设（systemd-coredump+gdb+strace、采样 timer、正/负对照、受控重启代理）
#     --dry-run                        只打印将做的动作，不写设备
#     --pkg-dir <dir>                  设备离线时用本地预下载的 arm64 .deb 目录（dpkg -i）
#   scripts/iio-b34.sh status          只读看当前 proxy CPU、采样 timer、事件与 coredump
#   scripts/iio-b34.sh capture         手工触发一次现场快照（设备侧 /usr/local/sbin/iio-b34-snapshot manual）
#   scripts/iio-b34.sh collect         拉回 /var/lib/iio-b34 + 二进制/库 + iio coredump 到 device/out/iio-b34/collect-<ts>/
#   scripts/iio-b34.sh disarm [--yes]  停用采样 timer（保留 /var/lib/iio-b34 证据；不改 core_pattern）
#   scripts/iio-b34.sh --selftest      离线自检（fixture 假 /proc + 桩，绝不碰设备）
#
# 纪律：只经 scripts/device-ctl（它内部持 device-lock 并套 timeout）；设备写文件只走 device-ctl put；
#       采样阶段不修改 iio-sensor-proxy.service 的状态机语义（不加 Restart=，不自动重启）。
# 退出码：0 成功/全绿；1 判据失败/设备不可达；2 用法错。
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
OUTROOT=${IIO_B34_OUT:-$ROOT/device/out/iio-b34}
SCRIPTS_SRC=$ROOT/kernel/sensors/scripts
MONITOR_SRC=$SCRIPTS_SRC/iio-b34-monitor.sh
SNAPSHOT_SRC=$SCRIPTS_SRC/iio-b34-snapshot.sh
UNIT_SRC=$SCRIPTS_SRC/iio-b34-monitor.service
TIMER_SRC=$SCRIPTS_SRC/iio-b34-monitor.timer
TS=$(date +%Y%m%d-%H%M%S)
DRY=0
PKG_DIR=""

usage() { sed -n '2,18p' "$SELF" | sed 's/^# \{0,1\}//'; }
die() { echo "iio-b34: $*" >&2; exit 2; }

dctl() { S_TIMEOUT="${BOX:-60}" timeout -k 5 "${BOX:-60}" "$DC" "$@"; }
dssh() { S_TIMEOUT="${BOX:-60}" timeout -k 5 "${BOX:-60}" "$DC" ssh "$1"; }

# ------------------------------------------------------------------ selftest
selftest() {
	local td fails=0 checks=0
	td=$(mktemp -d "${TMPDIR:-/tmp}/iio-b34-selftest.XXXXXX") || exit 1
	# shellcheck disable=SC2064
	trap "rm -rf '$td'" EXIT INT TERM
	ck() { # ck <name> <0|1>
		checks=$((checks + 1))
		if [ "$2" = 0 ]; then echo "  [PASS] $1"; else echo "  [FAIL] $1"; fails=$((fails + 1)); fi
	}

	# 1. 语法
	sh -n "$MONITOR_SRC" 2>/dev/null && sh -n "$SNAPSHOT_SRC" 2>/dev/null && bash -n "$SELF" 2>/dev/null
	ck "syntax: monitor/snapshot POSIX sh + host bash" $?

	# 2. monitor fixture（假 /proc + 假 systemctl + 假 snapshot）
	mkdir -p "$td/bin" "$td/proc/123" "$td/state"
	cat >"$td/bin/systemctl" <<'EOF'
#!/bin/sh
case "$1" in
  show) cat "$FAKE_PID" ;;
  is-active) cat "$FAKE_STATE"; [ "$(cat "$FAKE_STATE")" = active ] && exit 0 || exit 3 ;;
  *) exit 0 ;;
esac
EOF
	cat >"$td/snap" <<'EOF'
#!/bin/sh
printf '%s %s\n' "$1" "$2" >>"$MARKER"
echo "$MARKER"
EOF
	chmod 755 "$td/bin/systemctl" "$td/snap"
	# /proc/<pid>/stat：去 "pid (comm) " 后 field12=utime field13=stime field20=starttime
	mkstat() { printf '123 (iio-sensor-prox) S 1 1 1 0 -1 4194304 0 0 0 0 %s %s 0 0 20 0 1 0 %s 0\n' "$1" "$2" "$3" >"$td/proc/123/stat"; }
	echo "1000 0" >"$td/proc/uptime"
	echo 123 >"$td/fpid"; echo active >"$td/fstate"
	mkstat 0 0 97000   # elapsed=(1000-970)=30s? starttime/HZ=970 ⇒ elapsed=30s，ticks=0
	rm -f "$td/marker"
	run_mon() { # run_mon <NOW>
		PATH="$td/bin:$PATH" FAKE_PID="$td/fpid" FAKE_STATE="$td/fstate" \
		IIO_B34_PROC="$td/proc" IIO_B34_STATE_DIR="$td/state" IIO_B34_SNAPSHOT="$td/snap" \
		IIO_B34_HIGH_PCT=70 IIO_B34_HIGH_STREAK=2 IIO_B34_NOW="$1" \
		sh "$MONITOR_SRC" --once >/dev/null 2>&1
	}
	MARKER="$td/marker" run_mon 1000
	ck "monitor 阴性对照：idle(0%) 不触发" "$([ ! -e "$td/marker" ] && echo 0 || echo 1)"
	mkstat 500 400 97000   # ticks 900 / 10s / HZ100 = 90%
	MARKER="$td/marker" run_mon 1010
	ck "monitor streak=1 未达阈值(2) 不触发" "$([ ! -e "$td/marker" ] && echo 0 || echo 1)"
	mkstat 1000 800 97000  # ticks 1800；delta 900 ⇒ 90%
	MARKER="$td/marker" run_mon 1020
	ck "monitor 阳性：90%×2 触发 snapshot spin 123" "$(grep -qx 'spin 123' "$td/marker" 2>/dev/null && echo 0 || echo 1)"
	# 冷却期内不重复触发
	mkstat 1500 1300 97000
	MARKER="$td/marker" run_mon 1030
	ck "monitor 冷却期(600s)内不重复抓" "$([ "$(wc -l <"$td/marker")" = 1 ] && echo 0 || echo 1)"
	# 崩：active→failed 触发 crash 快照一次（prev_pid=123）
	echo failed >"$td/fstate"; echo 0 >"$td/fpid"
	MARKER="$td/marker" run_mon 1700
	MARKER="$td/marker" run_mon 1710
	ck "monitor 崩检测：active→failed 触发且只触发一次" \
		"$([ "$(grep -c '^crash ' "$td/marker")" = 1 ] && echo 0 || echo 1)"
	# 缺 pid/非 active 不误抓
	MARKER="$td/marker" run_mon 1720
	ck "monitor 阴性对照：failed/pid=0 不误触发 spin" "$([ "$(grep -c '^spin ' "$td/marker")" = 1 ] && echo 0 || echo 1)"

	# 3. snapshot fixture（假 /proc + 桩工具）
	mkdir -p "$td/snapbin" "$td/sproc/123/task/123" "$td/sstate"
	printf '123 (iio-sensor-prox) S 1 1 1 0 -1 4194304 0 0 0 0 1 2 0 0 20 0 1 0 97000 0\n' >"$td/sproc/123/stat"
	for f in status limits maps smaps_rollup stack wchan io cgroup cmdline; do echo "fixture-$f" >"$td/sproc/123/$f"; done
	for f in stat status wchan stack comm; do echo "fixture-$f" >"$td/sproc/123/task/123/$f"; done
	for t in systemctl busctl journalctl dmesg ps ssccli; do
		printf '#!/bin/sh\necho "stub-%s $*"\n' "$t" >"$td/snapbin/$t"
	done
	printf '#!/bin/sh\necho "stub-strace $*"; exit 0\n' >"$td/snapbin/strace"
	printf '#!/bin/sh\necho "stub-gdb $*"; exit 0\n' >"$td/snapbin/gdb"
	printf '#!/bin/sh\nexit 1\n' >"$td/snapbin/perf"
	printf '#!/bin/sh\necho "Avail"; echo "99999999"\n' >"$td/snapbin/df"
	chmod 755 "$td"/snapbin/*
	out=$(PATH="$td/snapbin:$PATH" IIO_B34_STATE_DIR="$td/sstate" IIO_B34_PROC="$td/sproc" IIO_B34_GCORE=0 \
		sh "$SNAPSHOT_SRC" manual 123 2>&1)
	sd=$(printf '%s\n' "$out" | tail -1)
	ok=0
	[ -d "$sd" ] || ok=1
	[ -f "$sd/DONE" ] || ok=1
	[ -s "$sd/meta.txt" ] || ok=1
	[ -f "$sd/proc-stat" ] || ok=1
	[ -s "$sd/threads/123.txt" ] || ok=1
	ck "snapshot：产物 meta/proc/threads/DONE 齐全" "$ok"
	out2=$(PATH="$td/snapbin:$PATH" IIO_B34_STATE_DIR="$td/sstate" IIO_B34_PROC="$td/sproc" IIO_B34_GCORE=0 \
		sh "$SNAPSHOT_SRC" crash 999 2>&1)
	sd2=$(printf '%s\n' "$out2" | tail -1)
	ok=0
	[ -f "$sd2/DONE" ] || ok=1
	grep -q 'proc_dump=no' "$sd2/meta.txt" 2>/dev/null || ok=1
	ck "snapshot 阴性：死/不存在 pid 仍落盘且标 proc_dump=no" "$ok"

	echo "== iio-b34 selftest: $((checks - fails))/$checks PASS =="
	[ "$fails" = 0 ]
}

# ------------------------------------------------------------------ check（只读）
cmd_check() {
	mkdir -p "$OUTROOT"
	local log="$OUTROOT/check-$TS.log" rc=0
	{
		echo "# iio-b34 check $TS target=$(hostname)"
		timeout -k 5 30 "$DC" who 2>&1 || rc=1
		echo "=== device inventory (read-only) ==="
		dssh '
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
echo "uname=$(uname -r 2>/dev/null)"
echo "uptime=$(cut -d" " -f1 /proc/uptime 2>/dev/null)"
echo "date=$(date -Is 2>/dev/null)"
echo "--- iio unit ---"
systemctl show iio-sensor-proxy.service -p Id -p ActiveState -p SubState -p Result -p MainPID -p ExecMainCode -p ExecMainStatus -p ActiveEnterTimestamp -p ExecMainStartTimestamp -p NRestarts -p LimitCORE -p Type 2>&1
echo "--- failed units ---"
systemctl --failed --no-legend 2>&1 | wc -l
echo "--- props ---"
for p in HasAccelerometer HasAmbientLight HasProximity AccelerometerTilt; do
  printf "%s=" "$p"
  timeout -k 3 8 busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p" 2>&1
done
echo "--- sensorspd ---"
systemctl is-active elden-sensorspd 2>&1
timeout -k 3 8 ssccli --sensor accelerometer 2>&1 | sed -n "1,4p"
echo "--- tools ---"
for t in systemd-coredump coredumpctl gdb strace perf ssccli zstd tar; do
  printf "%s=" "$t"
  p=$(command -v "$t" 2>/dev/null || true); echo "${p:-absent}"
done
echo "--- sysctl/kernel ---"
for k in kernel.core_pattern kernel.core_uses_pid fs.suid_dumpable kernel.yama.ptrace_scope kernel.perf_event_paranoid; do
  printf "%s=" "$k"; cat "/proc/sys/$(echo "$k" | tr . /)" 2>&1
done
echo "--- systemd-coredump service ---"
systemctl is-active systemd-coredump systemd-coredump.socket 2>&1 | tr "\n" " "; echo
echo "--- coredump dir ---"
ls -la /var/lib/systemd/coredump 2>&1 | head -8
echo "--- disk ---"
df -Pk /var/lib /var/log /tmp 2>&1
echo "--- journal persistence ---"
ls -ld /var/log/journal 2>&1; journalctl --disk-usage 2>&1
echo "--- packages ---"
dpkg -s iio-sensor-proxy 2>/dev/null | grep -E "^(Package|Version|Architecture):"
dpkg -s libssc2 2>/dev/null | grep -E "^(Package|Version|Architecture):"
echo "--- monitor (if armed) ---"
systemctl is-active elden-iio-b34-monitor.timer 2>&1
ls -la /var/lib/iio-b34 2>&1 | head -10
tail -5 /var/lib/iio-b34/monitor.log 2>&1
echo "--- props clients / processes ---"
ps -eo pid,etimes,pcpu,time,comm | grep -E "iio-sensor|sensorspd|hexagon|monitor-sensor" | grep -v grep
echo "--- 12-20 crash context (last boot only; may be current boot) ---"
journalctl -b -u iio-sensor-proxy.service --no-pager -n 10 2>&1
echo "=== end ==="
' 2>&1 || rc=1
	} >"$log"
	# 关键字段非空门（防空/假绿，rc=1）
	local k missing=0
	for k in boot_id= uname= uptime= '--- iio unit ---' HasAccelerometer= '--- tools ---' 'kernel.core_pattern='; do
		grep -q -- "$k" "$log" || { echo "  [FAIL] check 缺关键字段：$k"; missing=$((missing + 1)); }
	done
	[ "$missing" = 0 ] || rc=1
	echo "iio-b34 check: log=$log rc=$rc"
	[ "$rc" = 0 ] && echo "下一步（需设备窗 + 用户放行）：scripts/iio-b34.sh arm --yes"
	return "$rc"
}

# ------------------------------------------------------------------ arm（写设备）
cmd_arm() {
	local yes=0 a
	while [ $# -gt 0 ]; do
		case "$1" in
		--yes | -y) yes=1 ;;
		--dry-run) DRY=1 ;;
		--pkg-dir) shift; PKG_DIR=${1:-} ;;
		*) die "arm 未知参数 $1" ;;
		esac
		shift
	done
	[ "$DRY" = 1 ] || [ "$yes" = 1 ] || die "arm 会写设备（装包/写 unit/重启代理）；加 --yes 或先 --dry-run"
	mkdir -p "$OUTROOT"
	local log="$OUTROOT/arm-$TS.log"
	local pids
	{
		echo "# iio-b34 arm $TS dry=$DRY pkg_dir=${PKG_DIR:-none}"
		if [ "$DRY" = 1 ]; then
			echo "[dry-run] 将通过 device-ctl put 部署："
			echo "  $MONITOR_SRC -> /usr/local/sbin/iio-b34-monitor (755)"
			echo "  $SNAPSHOT_SRC -> /usr/local/sbin/iio-b34-snapshot (755)"
			echo "  $UNIT_SRC -> /etc/systemd/system/elden-iio-b34-monitor.service"
			echo "  $TIMER_SRC -> /etc/systemd/system/elden-iio-b34-monitor.timer"
			echo "[dry-run] 将 apt-get install -y --no-install-recommends systemd-coredump gdb strace（或 --pkg-dir dpkg -i）"
			echo "[dry-run] 将确保 kernel.core_pattern 指向 systemd-coredump、iio LimitCore=infinity、做正/负对照 dummy SEGV"
			echo "[dry-run] 将 systemctl enable --now elden-iio-b34-monitor.timer 并做真 /proc 阳性对照（busy probe）"
			echo "[dry-run] 将受控重启 iio-sensor-proxy 一次并在 15s 后核 active + 三属性"
			echo "[dry-run] 回滚：scripts/iio-b34.sh disarm --yes；/var/lib/iio-b34/ARMED.txt 记原 core_pattern/LimitCore"
			exit 0
		fi
		echo "=== [1/8] 前置只读检查 ==="
		dssh 'echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"; echo "sensorspd=$(systemctl is-active elden-sensorspd)"; echo "iio=$(systemctl is-active iio-sensor-proxy)"; echo "core_pattern=$(cat /proc/sys/kernel/core_pattern)"; echo "limitcore=$(systemctl show iio-sensor-proxy -p LimitCORE --value)"; echo "ptrace_scope=$(cat /proc/sys/kernel/yama/ptrace_scope 2>/dev/null || echo n/a)"; echo "perf_paranoid=$(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo n/a)"' || exit 1

		echo "=== [2/8] 安装取证工具（systemd-coredump/gdb/strace）==="
		if [ -n "$PKG_DIR" ]; then
			mkdir -p "$PKG_DIR" 2>/dev/null || true
			dssh 'mkdir -p /tmp/iio-b34-pkgs' || exit 1
			local f
			for f in "$PKG_DIR"/*.deb; do
				[ -f "$f" ] || continue
				echo "put $f -> /tmp/iio-b34-pkgs/$(basename "$f")"
				timeout -k 5 120 "$DC" put "$f" "/tmp/iio-b34-pkgs/$(basename "$f")" || exit 1
			done
			BOX=300 dssh 'dpkg -i /tmp/iio-b34-pkgs/*.deb' || exit 1
		else
			needs=$(dssh 'for t in /lib/systemd/systemd-coredump gdb strace; do [ -e "$t" ] || echo "$t"; done' || true)
			if [ -n "$needs" ]; then
				BOX=600 dssh 'DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends systemd-coredump gdb strace' || {
					echo "apt 安装失败；设备离线时改用 --pkg-dir <本机 arm64 deb 目录>（含 systemd-coredump/gdb/strace 及依赖）" >&2
					return 1
				}
			else
				echo "工具已齐（systemd-coredump/gdb/strace）"
			fi
		fi

		echo "=== [3/8] 确保 coredump 捕获链路生效（正/负对照）==="
		local orig_core orig_limit
		orig_core=$(dssh 'cat /proc/sys/kernel/core_pattern') || exit 1
		orig_limit=$(dssh 'systemctl show iio-sensor-proxy -p LimitCORE --value' 2>/dev/null || echo unknown)
		BOX=60 dssh 'systemctl enable --now systemd-coredump.socket 2>/dev/null || true; if ! grep -q systemd-coredump /proc/sys/kernel/core_pattern; then sysctl -w "kernel.core_pattern=|/lib/systemd/systemd-coredump %P %u %g %s %t %c %h"; fi; echo "core_pattern_now=$(cat /proc/sys/kernel/core_pattern)"' || exit 1
		# LimitCore：若不是 infinity，加 drop-in（不改 Restart/语义）
		local need_dropin=0
		case "$orig_limit" in infinity | unlimited) need_dropin=0 ;; *) need_dropin=1 ;; esac
		if [ "$need_dropin" = 1 ]; then
			printf '[Service]\nLimitCORE=infinity\n' >"$OUTROOT/10-b34-core.conf"
			BOX=30 dssh 'mkdir -p /etc/systemd/system/iio-sensor-proxy.service.d' || exit 1
			timeout -k 5 60 "$DC" put "$OUTROOT/10-b34-core.conf" /etc/systemd/system/iio-sensor-proxy.service.d/10-b34-core.conf || exit 1
			BOX=60 dssh 'systemctl daemon-reload' || exit 1
		fi
		# 正对照（LimitCORE=infinity 的 dummy SEGV 应在 /var/lib/systemd/coredump 落 1 个 core 文件）；负对照（LimitCORE=0 不落 core 文件；systemd-coredump 仍会记 "none" 记录，故按文件数判）
		printf '#!/bin/sh\nkill -SEGV $$\n' >"$OUTROOT/b34-segv.sh"
		BOX=30 "$DC" put "$OUTROOT/b34-segv.sh" /tmp/b34-segv.sh --mode 755 || exit 1
		local n0 n1 n2
		n0=$(dssh 'ls -1 /var/lib/systemd/coredump 2>/dev/null | wc -l') || n0=0
		BOX=60 dssh 'systemd-run --unit=b34-core-probe-pos --collect --wait -p LimitCORE=infinity /tmp/b34-segv.sh >/dev/null 2>&1 || true; sleep 2; echo pos_done' || exit 1
		n1=$(dssh 'ls -1 /var/lib/systemd/coredump 2>/dev/null | wc -l') || n1=0
		BOX=60 dssh 'systemd-run --unit=b34-core-probe-neg --collect --wait -p LimitCORE=0 /tmp/b34-segv.sh >/dev/null 2>&1 || true; sleep 2; echo neg_done' || exit 1
		n2=$(dssh 'ls -1 /var/lib/systemd/coredump 2>/dev/null | wc -l') || n2=0
		echo "coredump core-file counts: before=$n0 after_pos=$n1 after_neg=$n2"
		if [ "$n1" -le "$n0" ]; then echo "  [FAIL] 正对照未产出 coredump（core_pattern/LimitCORE/systemd-coredump 不通）" >&2; exit 1; fi
		if [ "$n2" -ne "$n1" ]; then echo "  [FAIL] 负对照（LimitCORE=0）仍产出 coredump ⇒ 判据不可信" >&2; exit 1; fi
		echo "  [PASS] coredump 正对照 +1 / 负对照 0"

		echo "=== [4/8] 部署设备侧采样脚本与 timer（只读观察）==="
		timeout -k 5 60 "$DC" put "$MONITOR_SRC" /usr/local/sbin/iio-b34-monitor --mode 755 || exit 1
		timeout -k 5 60 "$DC" put "$SNAPSHOT_SRC" /usr/local/sbin/iio-b34-snapshot --mode 755 || exit 1
		timeout -k 5 60 "$DC" put "$UNIT_SRC" /etc/systemd/system/elden-iio-b34-monitor.service || exit 1
		timeout -k 5 60 "$DC" put "$TIMER_SRC" /etc/systemd/system/elden-iio-b34-monitor.timer || exit 1
		BOX=60 dssh 'mkdir -p /var/lib/iio-b34/events; systemctl daemon-reload; systemctl enable elden-iio-b34-monitor.timer; systemctl start elden-iio-b34-monitor.service; sleep 1; systemctl start elden-iio-b34-monitor.timer; systemctl is-active elden-iio-b34-monitor.timer; tail -3 /var/lib/iio-b34/monitor.log 2>&1' || exit 1

		echo "=== [5/8] 采样器真 /proc 正/负对照 ==="
		local st5
		st5=$(BOX=120 dssh '
systemd-run --unit=b34-busy-probe --collect /bin/sh -c "while :; do :; done" >/dev/null 2>&1 || true
systemd-run --unit=b34-idle-probe --collect sleep 120 >/dev/null 2>&1 || true
sleep 35
rm -rf /var/lib/iio-b34/self-test /var/lib/iio-b34/self-test2
IIO_B34_UNIT=b34-busy-probe.service IIO_B34_STATE_DIR=/var/lib/iio-b34/self-test IIO_B34_SNAPSHOT=/bin/true IIO_B34_HIGH_STREAK=1 /usr/local/sbin/iio-b34-monitor --once
IIO_B34_UNIT=b34-idle-probe.service IIO_B34_STATE_DIR=/var/lib/iio-b34/self-test2 IIO_B34_SNAPSHOT=/bin/true IIO_B34_HIGH_STREAK=1 /usr/local/sbin/iio-b34-monitor --once
sleep 2
IIO_B34_UNIT=b34-idle-probe.service IIO_B34_STATE_DIR=/var/lib/iio-b34/self-test2 IIO_B34_SNAPSHOT=/bin/true IIO_B34_HIGH_STREAK=1 /usr/local/sbin/iio-b34-monitor --once
echo "pos_triggers=$(grep -c trigger-spin /var/lib/iio-b34/self-test/monitor.log 2>/dev/null || true)"
echo "neg_triggers=$(grep -c trigger-spin /var/lib/iio-b34/self-test2/monitor.log 2>/dev/null || true)"
systemctl stop b34-busy-probe.service b34-idle-probe.service 2>/dev/null || true
rm -rf /var/lib/iio-b34/self-test /var/lib/iio-b34/self-test2
') || exit 1
		echo "$st5"
		local pos neg
		pos=$(printf '%s\n' "$st5" | awk -F= '/^pos_triggers=/{gsub(/[^0-9]/,"",$2); print $2}' | tail -1)
		neg=$(printf '%s\n' "$st5" | awk -F= '/^neg_triggers=/{gsub(/[^0-9]/,"",$2); print $2}' | tail -1)
		pos=${pos:-0}; neg=${neg:-0}
		if [ "$pos" -lt 1 ]; then echo "  [FAIL] 采样器真 /proc 阳性对照未触发（pos_triggers=$pos）" >&2; exit 1; fi
		if [ "$neg" -ne 0 ]; then echo "  [FAIL] 采样器真 /proc 阴性对照误触发（neg_triggers=$neg）" >&2; exit 1; fi
		echo "  [PASS] 采样器正对照 pos_triggers=$pos / 负对照 neg_triggers=0"

		echo "=== [6/8] 写 ARMED 清单（含回滚）==="
		{
			echo "# iio-b34 armed $TS"
			echo "host=$(hostname)"
			echo "orig_core_pattern=$orig_core"
			echo "orig_limit_core=$orig_limit"
			echo "dropin_limitcore=$need_dropin"
			echo "pkg_dir=${PKG_DIR:-apt}"
			echo "rollback_disarm=scripts/iio-b34.sh disarm --yes"
			echo "rollback_dropin=rm -f /etc/systemd/system/iio-sensor-proxy.service.d/10-b34-core.conf && systemctl daemon-reload"
			echo "rollback_core_pattern=sysctl -w 'kernel.core_pattern=$orig_core'"
			echo "state_dir=/var/lib/iio-b34 (evidence; do not delete before collect)"
		} >"$OUTROOT/ARMED-$TS.txt"
		timeout -k 5 60 "$DC" put "$OUTROOT/ARMED-$TS.txt" /var/lib/iio-b34/ARMED.txt || exit 1

		echo "=== [7/8] 受控重启 iio-sensor-proxy（启动即忙等复现探针）==="
		if [ "$(dssh 'systemctl is-active elden-sensorspd')" = active ]; then
			BOX=180 dssh 'systemctl reset-failed iio-sensor-proxy.service 2>/dev/null || true; systemctl restart iio-sensor-proxy.service; sleep 15; echo "active=$(systemctl is-active iio-sensor-proxy) pid=$(systemctl show iio-sensor-proxy -p MainPID --value) result=$(systemctl show iio-sensor-proxy -p Result --value)"; for p in HasAccelerometer HasAmbientLight HasProximity; do printf "%s=" "$p"; timeout -k 3 8 busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p"; done; tail -5 /var/lib/iio-b34/monitor.log' || exit 1
		else
			echo "  [warn] elden-sensorspd 非 active ⇒ 跳过重启代理（保持现状）"
		fi

		echo "=== [8/8] 收尾状态 ==="
		dssh 'echo "failed=$(systemctl --failed --no-legend | wc -l)"; echo "timer=$(systemctl is-active elden-iio-b34-monitor.timer)"; echo "events=$(ls -1 /var/lib/iio-b34/events 2>/dev/null | wc -l)"; ls -la /var/lib/iio-b34' || exit 1
		echo "ARMED。保持设备在线运行让 timer 采样；复现后：scripts/iio-b34.sh status / collect"
	} 2>&1 | tee -a "$log"
	local rc=${PIPESTATUS[0]}
	echo "iio-b34 arm: log=$log rc=$rc"
	return "$rc"
}

# ------------------------------------------------------------------ status（只读）
cmd_status() {
	mkdir -p "$OUTROOT"
	local log="$OUTROOT/status-$TS.log"
	{
		echo "# iio-b34 status $TS"
		dssh '
echo "date=$(date -Is 2>/dev/null) uptime=$(cut -d" " -f1 /proc/uptime)"
echo "--- iio unit ---"
systemctl show iio-sensor-proxy.service -p ActiveState -p SubState -p Result -p MainPID -p ExecMainStartTimestamp -p NRestarts -p LimitCORE
PID=$(systemctl show iio-sensor-proxy.service -p MainPID --value)
if [ "${PID:-0}" -gt 0 ] && [ -r "/proc/$PID/stat" ]; then
  sed "s/^.*) //" "/proc/$PID/stat" | awk -v hz=$(getconf CLK_TCK) -v up=$(cut -d" " -f1 /proc/uptime) -v pid="$PID" "{t=\$12+\$13; el=up-\$20/hz; printf \"pid=%s elapsed=%.0fs ticks=%s lifetime_cpu=%.1f%%\n\", pid, el, t, (el>0?t*100/(el*hz):0)}"
fi
echo "--- props ---"
for p in HasAccelerometer HasAmbientLight HasProximity AccelerometerTilt; do printf "%s=" "$p"; timeout -k 3 8 busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy "$p" 2>&1; done
echo "--- timer/monitor ---"
systemctl is-active elden-iio-b34-monitor.timer 2>&1
tail -15 /var/lib/iio-b34/monitor.log 2>&1
echo "--- events ---"
ls -la /var/lib/iio-b34/events 2>&1 | tail -10
echo "--- coredump ---"
command -v coredumpctl >/dev/null 2>&1 && timeout -k 3 10 coredumpctl list --no-pager --no-legend 2>&1 | tail -5 || echo "coredumpctl=absent"
echo "--- failed units count ---"
systemctl --failed --no-legend 2>&1 | wc -l
' 2>&1
	} | tee "$log"
	echo "log=$log"
}

# ------------------------------------------------------------------ capture（写设备：只落快照目录）
cmd_capture() {
	local out
	out=$(dssh '
PID=$(systemctl show iio-sensor-proxy.service -p MainPID --value)
[ -x /usr/local/sbin/iio-b34-snapshot ] || { echo "snapshot script absent; run arm first" >&2; exit 1; }
timeout -k 5 60 /usr/local/sbin/iio-b34-snapshot manual "${PID:-0}"' 2>&1)
	local rc=$?
	printf '%s\n' "$out"
	return "$rc"
}

# ------------------------------------------------------------------ collect（拉回证据）
cmd_collect() {
	mkdir -p "$OUTROOT/collect-$TS"
	local dir="$OUTROOT/collect-$TS" arc="iio-b34-export-$TS.tar.zst"
	echo "[1/3] device-side pack"
	BOX=180 dssh "set -e
STAGE=\"/tmp/iio-b34-stage-$TS\"
ARC=\"/tmp/$arc\"
rm -rf \"\$STAGE\"; mkdir -p \"\$STAGE/bin\"
cp -a /var/lib/iio-b34 \"\$STAGE/var-lib-iio-b34\"
cp /usr/libexec/iio-sensor-proxy \"\$STAGE/bin/\" 2>/dev/null || true
for lib in \$(ldd /usr/libexec/iio-sensor-proxy 2>/dev/null | awk '/=> \\// {print \$3} /^\\// {print \$1}'); do
  [ -e \"\$lib\" ] && cp --parents \"\$lib\" \"\$STAGE/\" 2>/dev/null || true
done
for c in /var/lib/systemd/coredump/*iio*; do [ -e \"\$c\" ] && cp -a \"\$c\" \"\$STAGE/\" 2>/dev/null || true; done
command -v coredumpctl >/dev/null 2>&1 && { coredumpctl info --no-pager iio-sensor-proxy >\"\$STAGE/coredump-info.txt\" 2>&1 || true; coredumpctl list --no-pager --no-legend >\"\$STAGE/coredump-list.txt\" 2>&1 || true; }
sha256sum /usr/libexec/iio-sensor-proxy /usr/lib/aarch64-linux-gnu/libssc.so.2 >\"\$STAGE/sha256-device.txt\" 2>&1 || true
tar -C \"\$STAGE\" -cf - . | zstd -T1 -3 -q -o \"\$ARC\" -
rm -rf \"\$STAGE\"
stat -c 'archive=%s' \"\$ARC\""
	[ $? -eq 0 ] || { echo "collect: 设备侧打包失败" >&2; return 1; }
	echo "[2/3] fetch"
	timeout -k 5 180 "$DC" get "/tmp/$arc" "$dir/export.tar.zst" || return 1
	echo "[3/3] unpack + manifest"
	if command -v tar >/dev/null 2>&1 && command -v zstd >/dev/null 2>&1; then
		mkdir -p "$dir/bundle"
		zstd -dc "$dir/export.tar.zst" | tar -C "$dir/bundle" -xf - || { echo "解包失败（归档保留在 $dir/export.tar.zst）"; return 1; }
	fi
	(cd "$dir" && sha256sum export.tar.zst >SHA256SUMS) 2>/dev/null || true
	BOX=30 dssh "rm -f /tmp/$arc" >/dev/null 2>&1 || true
	echo "collected: $dir"
	ls -la "$dir" | head -8
}

# ------------------------------------------------------------------ disarm
cmd_disarm() {
	local yes=0 a
	while [ $# -gt 0 ]; do
		case "$1" in
		--yes | -y) yes=1 ;;
		--dry-run) DRY=1 ;;
		*) die "disarm 未知参数 $1" ;;
		esac
		shift
	done
	[ "$DRY" = 1 ] || [ "$yes" = 1 ] || die "disarm 要动设备 unit；加 --yes 或 --dry-run"
	local cmd='systemctl disable --now elden-iio-b34-monitor.timer 2>/dev/null || true; systemctl stop elden-iio-b34-monitor.service 2>/dev/null || true; rm -f /etc/systemd/system/elden-iio-b34-monitor.service /etc/systemd/system/elden-iio-b34-monitor.timer; systemctl daemon-reload; echo "timer=$(systemctl is-active elden-iio-b34-monitor.timer 2>&1)"; echo "evidence_kept=/var/lib/iio-b34"'
	if [ "$DRY" = 1 ]; then echo "[dry-run] $cmd"; exit 0; fi
	dssh "$cmd" || return 1
	echo "已停采样 timer（/var/lib/iio-b34 证据未删；core_pattern/drop-in 回滚见 /var/lib/iio-b34/ARMED.txt）"
}

case "${1:-}" in
--selftest) selftest ;;
check) shift; cmd_check "$@" ;;
arm) shift; cmd_arm "$@" ;;
status) shift; cmd_status "$@" ;;
capture) shift; cmd_capture "$@" ;;
collect) shift; cmd_collect "$@" ;;
disarm) shift; cmd_disarm "$@" ;;
-h | --help | "") usage ;;
*) die "未知子命令 ${1}（--help 看用法）" ;;
esac
