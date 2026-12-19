#!/bin/bash
# forensic-channel.sh — 取证通道「先起记录再操作」的唯一入口（串口 / ramoops / pstore-blk / kdump）
#
# 为什么有这个脚本（2026-12-19 事故复盘）：
#   事故（启动 elden-sensorspd 后整机复位）当时**已经有**证据，但没人按固定流程去「起窗口 + 切窗口」，
#   结论一度写成「当前无有效崩溃日志」。事实是两条通道都在役且都采到了：
#     * 宿主常驻串口 logger：/var/log/elden-serial/ttyACM0.log（elden-serial-logger.service）
#     * 设备 pstore/blk 跨复位 console 归档：/var/log/pstore/<ts>-console-pstore_blk-0
#   本脚本把「起窗口 → 做那件事 → 切窗口取证」变成三条可复现命令，并自带端口不抢占纪律。
#
# 三条子命令（默认 --check）：
#   --check            只读门：串口 / pstore / kdump / ramoops 现态，判据全绿 rc=0；有红 rc=1
#   --arm <label>      起窗口（**做风险操作前**必跑）：经 device-lock 往设备 /dev/kmsg 写一行标记，
#                      等它出现在宿主串口日志里（端到端实证），把「日志 offset + 时刻」记到
#                      out/forensics/<label>.arm
#   --collect <label>  切窗口（事后）：按 arm 的 offset 切出串口切片 + 拉设备侧
#                      pstore 归档清单 / 最新一份 console 归档 / /var/crash（kdump）清单，
#                      全部落到 out/forensics/<label>/
#
# 纪律：
#   * **绝不开 /dev/ttyACM0 端口** —— 常驻 fanout 独占持有它；本脚本只读它写的普通日志文件
#     （分食同一端口会让日志出现空洞，见 scripts/serial-probe.sh / lib-serial-source.sh 头注）。
#   * 设备侧任何访问都经 scripts/device-lock.sh（全局单资源）；本脚本不发 reboot/flash/EDL。
#   * 只读或「写一行 /dev/kmsg」；不改分区、不改服务状态（不会 enable/start hexagonrpcd* / elden-sensorspd）。
#
# 环境变量：TAB(root@192.168.7.1) SERIAL_LOG(/var/log/elden-serial/ttyACM0.log)
#           FRESH_S(600) OUT_ROOT(out/forensics) LOCK_WAIT(300) SSH_TO(60)
#
# 判据（怎么算「通道已通」）= reports/forensic-channel-serial-ramoops-20261219.md §3。
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TAB=${TAB:-root@192.168.7.1}
SERIAL_LOG=${SERIAL_LOG:-/var/log/elden-serial/ttyACM0.log}
FRESH_S=${FRESH_S:-600}
OUT_ROOT=${OUT_ROOT:-$ROOT/out/forensics}
LOCK_WAIT=${LOCK_WAIT:-300}
SSH_TO=${SSH_TO:-60}
SSH_OPTS="-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 -o LogLevel=ERROR"

# 经 device-lock 的 ssh（stdout 透传）
rssh() { # 锁横幅 stdout 去掉（device-lock.sh 会打 `[lock] acquired (...)`），rc 仍透传
	local rc
	"$ROOT/scripts/device-lock.sh" -w "$LOCK_WAIT" \
		timeout -k 5 "$SSH_TO" ssh $SSH_OPTS "$TAB" "$@" 2>&1 \
		| sed '/^\[lock\] acquired/d'
	rc=${PIPESTATUS[0]}
	return "$rc"
}

die() { echo "[forensic] $*" >&2; exit 2; }

# ---------------------------------------------------------------- --check
check_serial() {
	local rc=0 now mt age
	if systemctl is-active --quiet elden-serial-logger.service 2>/dev/null; then
		echo "  [ok]   serial: elden-serial-logger.service active"
	else
		echo "  [FAIL] serial: elden-serial-logger.service 未 active（sudo bash scripts/install-serial-logger.sh）"; rc=1
	fi
	if [ -r "$SERIAL_LOG" ]; then
		now=$(date +%s); mt=$(stat -c %Y "$SERIAL_LOG" 2>/dev/null || echo 0); age=$((now - mt))
		if [ "$age" -le "$FRESH_S" ]; then
			echo "  [ok]   serial: 日志新鲜 $SERIAL_LOG ($(stat -c %s "$SERIAL_LOG") B, ${age}s 前)"
		else
			# 设备空闲时没有 printk 也会不新鲜 —— 不直接判红（doctor §49 的三态口径）；--arm 可做端到端实证
			echo "  [warn] serial: 日志 ${age}s 未变（>${FRESH_S}s）。设备空闲属正常；用 --arm <label> 实证"
		fi
	else
		echo "  [FAIL] serial: $SERIAL_LOG 不可读"; rc=1
	fi
	if ps -eo args= 2>/dev/null | awk '$0 ~ /[s]erial-fanout[.]sh/ {n++} END{exit(n?0:1)}'; then
		echo "  [ok]   serial: serial-fanout.sh 进程在"
	else
		echo "  [FAIL] serial: serial-fanout.sh 进程不在（unit active 但读不到也算断）"; rc=1
	fi
	if awk '/^===== serial open / {seen=1;found=0;next} (/^\[[ ]*0\.000000\]/ || /Booting Linux/ || /Linux version [0-9]/) {if(seen||NR<=200) found=1} END{exit(found?0:1)}' "$SERIAL_LOG" 2>/dev/null; then
		echo "  [ok]   serial: 最近一次开流之后采到过内核启动头（跨过一次启动）"
	else
		echo "  [warn] serial: 开流后尚未采到启动头（本轮没重启过 ⇒ 无从判断；重启后再看）"
	fi
	return $rc
}

DEV_STATE_CMD='
set -u
echo "pstore_mounted=$(grep -cw pstore /proc/self/mounts 2>/dev/null | head -1)"
echo "blkdev=$(cat /sys/module/pstore_blk/parameters/blkdev 2>/dev/null || echo none)"
echo "attached=$(dmesg 2>/dev/null | grep -c "pstore_blk: attached")"
echo "archive_n=$(ls -1 /var/log/pstore 2>/dev/null | wc -l)"
echo "archive_last=$(ls -1t /var/log/pstore 2>/dev/null | head -1)"
echo "kexec_loaded=$(cat /sys/kernel/kexec_crash_loaded 2>/dev/null || echo NA)"
echo "crash_size=$(cat /sys/kernel/kexec_crash_size 2>/dev/null || echo NA)"
echo "kdump_units=$(ls -1 /var/lib/kdump 2>/dev/null | wc -l)"
echo "crash_dumps=$(ls -1 /var/crash 2>/dev/null | wc -l)"
echo "ramoops_status=$(for d in /proc/device-tree/reserved-memory/*ramoops*; do [ -d "$d" ] && tr -d "\0" < "$d/status" 2>/dev/null; done)"
echo "uptime=$(cut -d. -f1 /proc/uptime 2>/dev/null)"
'

check_device() {
	local out rc=0 mounted blkdev attached archive_n kexec_loaded crash_size ramoops_status
	if ! out=$(rssh "$DEV_STATE_CMD" 2>/dev/null); then
		echo "  [FAIL] device: ssh 不可达（设备不在机/未起）"; return 1
	fi
	kv() { printf '%s\n' "$out" | sed -n "s/^$1=//p" | head -1; }
	mounted=$(kv pstore_mounted); blkdev=$(kv blkdev); attached=$(kv attached)
	archive_n=$(kv archive_n); kexec_loaded=$(kv kexec_loaded); crash_size=$(kv crash_size)
	ramoops_status=$(kv ramoops_status)
	if [ "${mounted:-0}" -ge 1 ] && [ "${blkdev:-none}" != none ] && [ "${attached:-0}" -ge 1 ]; then
		echo "  [ok]   pstore: 挂载 ok / backend=$blkdev / attached 命中 ${attached} 次 / 归档 ${archive_n} 份（最新 $(kv archive_last)）"
	else
		echo "  [FAIL] pstore: mounted=${mounted:-?} blkdev=${blkdev:-?} attached=${attached:-?}（pstore-catch.service 没跑成？）"; rc=1
	fi
	if [ "${kexec_loaded:-NA}" = 1 ] && [ "${crash_size:-0}" -gt 0 ] 2>/dev/null; then
		echo "  [ok]   kdump: kexec_crash_loaded=1 / crash_size=${crash_size} B（panic 落盘通道已装载；真落盘=重启级操作）"
	else
		echo "  [FAIL] kdump: kexec_crash_loaded=${kexec_loaded:-?} crash_size=${crash_size:-?}（unit kdump-load / boot.img crashkernel=）"; rc=1
	fi
	case "${ramoops_status:-}" in
		disabled) echo "  [ok]   ramoops: DT status=disabled（按设计禁用；物理区跨复位 34% 字节被改坏，见 reports/ramoops-panic-20261214.md）" ;;
		"")       echo "  [info] ramoops: 找不到 reserved-memory/*ramoops* 节点" ;;
		ok)       echo "  [warn] ramoops: DT status=ok —— 与设计不符（ramoops 已退出，pstore/blk 接替）" ;;
		*)        echo "  [info] ramoops: status=${ramoops_status}" ;;
	esac
	return $rc
}

cmd_check() {
	echo "== forensic channel check（只读；设备访问经 device-lock） =="
	local a=0 b=0
	check_serial || a=1
	check_device || b=1
	if [ "$a" = 0 ] && [ "$b" = 0 ]; then
		echo "VERDICT: PASS（三通道就绪；ramoops 按设计禁用）"; return 0
	fi
	echo "VERDICT: FAIL（红项见上）"; return 1
}

# ---------------------------------------------------------------- --arm
cmd_arm() {
	local label=${1:-} f token off i hit
	[ -n "$label" ] || die "--arm 需要 label（例：--arm sensorspd-r1）"
	systemctl is-active --quiet elden-serial-logger.service 2>/dev/null \
		|| die "串口常驻 logger 未 active —— 先 sudo bash scripts/install-serial-logger.sh"
	mkdir -p "$OUT_ROOT"
	f="$OUT_ROOT/$label.arm"
	token="elden-forensic-arm-${label}-$(date +%s)"
	off=0; [ -r "$SERIAL_LOG" ] && off=$(stat -c %s "$SERIAL_LOG")
	# 写一行内核日志（端到端实证：必须能从宿主串口日志里读到它）
	rssh "echo '$token' > /dev/kmsg" || die "写 /dev/kmsg 失败（设备不通？）"
	i=0; hit=0
	while [ "$i" -lt 20 ]; do
		if tail -c +$((off + 1)) "$SERIAL_LOG" 2>/dev/null | grep -q "$token"; then hit=1; break; fi
		sleep 0.5; i=$((i + 1))
	done
	[ "$hit" = 1 ] || die "端到端探针未出现在宿主串口日志（先看 systemctl status elden-serial-logger）"
	{
		printf 'label=%s\n'   "$label"
		printf 'armed_at=%s\n' "$(date -Is)"
		printf 'serial_log=%s\n' "$SERIAL_LOG"
		printf 'offset=%s\n'  "$off"
		printf 'token=%s\n'   "$token"
	} > "$f"
	echo "[arm] label=$label token=$token"
	echo "[arm] serial offset=$off → $f"
	echo "[arm] 现在去做那件风险操作；事后跑： scripts/forensic-channel.sh --collect $label"
}

# ---------------------------------------------------------------- --collect
collect_device_state() { # 只读；输出到 stdout
	printf 'uptime=%s uname=%s\n' \
		"$(rssh 'cut -d. -f1 /proc/uptime' 2>/dev/null)" \
		"$(rssh 'uname -r' 2>/dev/null)"
	echo "-- /sys/fs/pstore";        rssh 'ls -la /sys/fs/pstore 2>&1'
	echo "-- /var/log/pstore";       rssh 'ls -la /var/log/pstore 2>&1 | tail -12'
	echo "-- /var/crash (kdump)";    rssh 'ls -la /var/crash 2>&1'
	echo "-- kexec";                 rssh 'cat /sys/kernel/kexec_crash_loaded /sys/kernel/kexec_crash_size 2>&1'
	echo "-- journal -b -1 grep panic/oops/adsp"
	rssh 'journalctl -b -1 --no-pager 2>/dev/null | grep -iE "panic|Oops|Unable to handle|qsh_process|crash detected|remoteproc" | tail -30'
	echo "-- dmesg grep panic/oops/adsp"
	rssh 'dmesg 2>/dev/null | grep -iE "panic|Oops|Unable to handle|qsh_process|crash detected|remoteproc" | tail -30'
}

cmd_collect() {
	local label=${1:-} f dir cur offset token
	[ -n "$label" ] || die "--collect 需要 label（与 --arm 同一个）"
	f="$OUT_ROOT/$label.arm"
	[ -f "$f" ] || die "找不到 $f —— 没 --arm 就没法按 offset 切窗口（可直接看 $SERIAL_LOG 尾部）"
	# shellcheck disable=SC1090
	. "$f"
	dir="$OUT_ROOT/$label"
	mkdir -p "$dir"

	# 1) 串口切片（从 arm 前的 offset 起；日志轮转过 ⇒ 记 caveat）
	cur=$(stat -c %s "$SERIAL_LOG" 2>/dev/null || echo 0)
	if [ "$cur" -ge "${offset:-0}" ]; then
		tail -c +$((offset + 1)) "$SERIAL_LOG" > "$dir/serial-slice.log"
	else
		{
			echo "### NOTE: $SERIAL_LOG 已轮转（当前 ${cur} B < arm offset ${offset}）——切片含当前文件全文；"
			echo "###       arm 到轮转之间的内容在 $SERIAL_LOG.1（若在）；arm token=$token"
			cat "$SERIAL_LOG"
		} > "$dir/serial-slice.log"
	fi

	# 2) 设备侧状态（只读）
	collect_device_state > "$dir/device-state.txt" 2>&1

	# 3) 最新一份 pstore console 归档（跨复位的上一 boot console；限 400 KiB 尾部）
	rssh 'f=$(ls -1t /var/log/pstore/*console-pstore_blk-* 2>/dev/null | head -1); if [ -z "$f" ]; then echo "(no console archive)"; else echo "### $f ($(stat -c %s "$f") B)"; tail -c 400000 "$f"; fi' \
		> "$dir/device-last-console-pstore.txt" 2>&1

	# 4) 判据速览
	{
		echo "serial_slice_bytes=$(stat -c %s "$dir/serial-slice.log")"
		echo "serial_arm_token_hits=$(grep -c "$token" "$dir/serial-slice.log" 2>/dev/null || true)"
		echo "serial_panic_hits=$(grep -ciE 'Kernel panic|Oops|Unable to handle' "$dir/serial-slice.log" 2>/dev/null || true)"
		echo "serial_boot_headers=$(grep -cE '^\[[ ]*0\.000000\]|Linux version [0-9]' "$dir/serial-slice.log" 2>/dev/null || true)"
		echo "pstore_archive_lines=$(wc -l < "$dir/device-last-console-pstore.txt" 2>/dev/null || echo 0)"
	} > "$dir/summary.txt"
	echo "[collect] $dir"
	cat "$dir/summary.txt"
}

case "${1:---check}" in
	--check) cmd_check ;;
	--arm) shift; cmd_arm "${1:-}" ;;
	--collect) shift; cmd_collect "${1:-}" ;;
	-h|--help) sed -n '2,40p' "$0" ;;
	*) die "未知参数 $1（--check | --arm <label> | --collect <label>）" ;;
esac
