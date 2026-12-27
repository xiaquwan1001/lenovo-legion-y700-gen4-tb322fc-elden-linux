#!/bin/bash
# t134-reset-repro.sh — T134 ⑤ 单变量复位复现：`cell` 启停 ×N（每循环记 boot_id）+ 静置对照
#
# 判据（TASKS/next/T134.md 第 13 行）：某单变量复位率 ≥2/10 而静置对照 0。
# 本件只做可脚本项中的一个单变量：`cell`（droidloomctl stop/start）；其余（充电插拔 / USB-C 角色切换 /
# 触控手势）要么归人（物理动作），要么不在本轮。
#
# 为什么每循环都取 boot_id 而不是看 dmesg：E1/E2/E3 的共同形态是「用户态日志写到死前 4–10 s 然后
# 零痕迹熄火」，dmesg 里没有 panic/oops（PITFALLS #926）。**boot_id 换新 + uptime 回退**是唯一不依赖
# 内核留下遗言的正判据；阴性对照 = 同一窗口内 boot_id 不变。
#
# 四种模式（都写 TSV + 事件日志到 --outdir）：
#   cell    [--cycles 10]   逐循环 stop→start，每循环头尾各取一次 boot_id；**自锁 device-lock**
#   touch   [--cycles 10]   逐循环在 **cell 内**打一串触摸手势（`adb shell input`），头尾各取 boot_id；
#                           非空性 = 每轮一次定向点按必须把 focus 从 Settings 主页换到下一级（否则记 NOEFFECT，
#                           不进分母）。**自锁 device-lock**。为什么不用宿主虚拟触屏/atouch：见 PITFALLS #760/#933
#   fstrim  [--cycles 10]   逐循环 `timeout 300 fstrim -v /`（模拟 fstrim.service 的 discard 流量），随后在
#                           T134_FSTRIM_WINDOW（默认 60 s）内每 5 s 取 boot_id；非空性 = fstrim rc=0 且输出含
#                           `bytes trimmed`（exit 32 = 不支持 discard ⇒ 记 VACUOUS 不进分母）。**自锁 device-lock**
#   idle    --hours 2       静置对照：每 --poll 秒取一次 boot_id/uptime，换新即记一次复位并抓现场
#   report                  读 outdir 的 TSV 出计数与判据结论（不碰设备）
#
# 现场抓取（检测到复位时，写在 <outdir>/resets/<ts>/）：上一 boot 的 journal 尾巴、pstore/blk console
#   归档尾巴（vk209 起每次开机有 ~218 KiB，`pstore-catch.service` 落 /var/log/pstore/）、ABL dump 最新
#   .meta/镜像路径、以及 elden-probe 心跳最后一行（10 s 一行 ⇒ 可把「死前最后一刻」定位到 10 s）。
#
# 用法（宿主）：
#   droidloom/scripts/t134-reset-repro.sh cell  --cycles 10 --outdir device/out/t134-reset-repro-20261214
#   droidloom/scripts/t134-reset-repro.sh touch --cycles 10 --outdir device/out/t134-reset-repro-20261214-touch
#   droidloom/scripts/t134-reset-repro.sh fstrim --cycles 10 --outdir device/out/t134-reset-repro-20261216-fstrim
#   droidloom/scripts/t134-reset-repro.sh idle  --hours 2   --outdir device/out/t134-reset-repro-20261214
#   droidloom/scripts/t134-reset-repro.sh report            --outdir device/out/t134-reset-repro-20261214
#   droidloom/scripts/t134-reset-repro.sh --selftest        # 离线自检（假 ssh 夹具，三情形 + 判据正反例）
#
# 环境覆盖（也用于 --selftest 与故障注入）：
#   TAB            ssh 目标（默认 root@192.168.7.1）
#   T134_SSH       整条 ssh 命令（含目标）替代默认；--selftest 用它塞夹具
#   T134_NOLOCK=1  cell/idle 不自锁 device-lock（selftest 与「已持锁的父进程」用）
#   T134_POLL       idle 采样间隔秒（默认 60）
#   T134_FAST=1     waits 缩短（selftest 用；不用于真机结论）
# 退出码：0 = 通过/无复位；1 = 检测到复位 或 判据红；2 = 用法错 或 环境不可用。
set -uo pipefail

REPO=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
TAB=${TAB:-root@192.168.7.1}
SSH_OPTS=${SSH_OPTS:--o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 -o LogLevel=ERROR}
if [ -n "${T134_SSH:-}" ]; then read -r -a SSH_CMD <<<"$T134_SSH"; else read -r -a SSH_CMD <<<"ssh $SSH_OPTS $TAB"; fi

MODE=${1:-}
case "$MODE" in
	cell|touch|fstrim|idle|report|--selftest) shift || true ;;
	""|-h|--help) sed -n '2,50p' "$0"; exit 2 ;;
	*) echo "usage: $0 cell|touch|fstrim|idle|report|--selftest [...]" >&2; exit 2 ;;
esac

CYCLES=10 HOURS=2 OUTDIR= POLL=${T134_POLL:-60}
# 循环间隔（贴近人操作节奏，不是判据的一部分）；自检里 T134_FAST 时不等
SETTLE=${T134_SETTLE:-$([ -n "${T134_FAST:-}" ] && echo 0 || echo 15)}
while [ $# -gt 0 ]; do
	case "$1" in
		--cycles) CYCLES=$2; shift 2 ;;
		--hours)  HOURS=$2; shift 2 ;;
		--outdir) OUTDIR=$2; shift 2 ;;
		--poll)   POLL=$2; shift 2 ;;
		*) echo "unknown arg: $1" >&2; exit 2 ;;
	esac
done

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" >&2; }
nap() { # nap <秒>：自检时统一 0.2 s（T134_FAST 非空），否则真等
	if [ -n "${T134_FAST:-}" ]; then sleep 0.2; else sleep "${1:-1}"; fi
}
die() { log "FATAL: $*"; exit 2; }

# ── 远程探测：一次 ssh 取 (boot_id, uptime, uname, cell_pid, sv 数, system_server etimes) ────────
# cell_pid / sv / ss 都是用来**证非空**的：
#   • `droidloomctl stop` 在 root/ssh 下实测是假成功（1 s 回 "stopped"、cell 没动）——同族 PITFALLS #920；
#   • `systemctl stop/start droidloomd.service` 只能停/起守护进程，不会把 Android 带回来（2026-12-14 实测：
#     第 5 轮后 cell 卡在 "cell is stopped"）——真启停只能走 user unit #920 口径；
#   • 所以「循环真的做了」的判据不是命令 rc，而是 **system_server 重启了**（etimes 变小）。
PROBE_CMD=$(cat <<'EOS'
b=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null); u=$(cut -d' ' -f1 /proc/uptime 2>/dev/null); k=$(uname -r 2>/dev/null)
p=$(droidloomctl status --json 2>/dev/null | sed -n 's/.*"host_pid": *\([0-9]*\).*/\1/p')
s=$(ps -eo comm 2>/dev/null | grep -c '^droidloom-super')
t=$(ps -eo etimes,comm 2>/dev/null | awk '$2=="system_server"{print $1; exit}')
printf '%s\t%s\t%s\t%s\t%s\t%s\n' "${b:-?}" "${u:-0}" "${k:-?}" "${p:-0}" "${s:-0}" "${t:-0}"
EOS
)
STATUS_CMD='droidloomctl status --json 2>/dev/null'
# cell 启停入口 = user unit（PITFALLS #920：单元 `Type=notify`，ExecStartPost=`droidloomctl start --cell`、
#   ExecStopPost=`stop --cell`；必须以桌面属主 + 自己的 XDG_RUNTIME_DIR 跑，root/`su -c` 直接调 ctl 是假成功）
rsh() { # rsh <timeout_s> <remote cmd>
	local t=$1; shift
	timeout -k 5 "$t" "${SSH_CMD[@]}" "$*" 2>/dev/null
}
DL_USER=${T134_DL_USER:-}
if [ -z "$DL_USER" ]; then
	if [ "$MODE" = "--selftest" ]; then DL_USER=user; else DL_USER=$(rsh 20 "getent passwd 1001 2>/dev/null | cut -d: -f1"); fi
fi
[ -n "$DL_USER" ] || { echo "t134-reset-repro: 需 T134_DL_USER/DL_USER=<设备桌面用户>" >&2; exit 2; }
DL_UID_HOME=${T134_DL_HOME:-/run/user/1001}
CELL_STOP_CMD=${T134_CELL_STOP_CMD:-"su $DL_USER -c 'XDG_RUNTIME_DIR=$DL_UID_HOME systemctl --user stop droidloom.service'"}
CELL_START_CMD=${T134_CELL_START_CMD:-"su $DL_USER -c 'XDG_RUNTIME_DIR=$DL_UID_HOME systemctl --user start droidloom.service'"}

# ── cell 内 adb（touch 模式用；cell 的 adbd 只在本机可达，所以必须经 ssh 到平板再 adb）────────────
CELL_SERIAL=${T134_CELL_SERIAL:-10.177.0.2:5555}
CELL_ADB=${T134_CELL_ADB:-"adb -s $CELL_SERIAL"}
cell_sh() { rsh 60 "$CELL_ADB shell '$*'"; }
# Android 前台焦点（非空性判据用；失败返回空）
cell_focus() {
	cell_sh 'dumpsys window 2>/dev/null' | sed -n 's/.*mCurrentFocus=\(.*\)/\1/p' | head -1
}

# probe → 全局 P_BOOT P_UP P_KERN P_PID P_SV P_SS；rc!=0 = 不可达
probe() {
	local out
	out=$(rsh 25 "$PROBE_CMD") || return 1
	[ -n "$out" ] || return 1
	P_BOOT=${out%%$'\t'*}; out=${out#*$'\t'}
	P_UP=${out%%$'\t'*};   out=${out#*$'\t'}
	P_KERN=${out%%$'\t'*}; out=${out#*$'\t'}
	P_PID=${out%%$'\t'*};  out=${out#*$'\t'}
	P_SV=${out%%$'\t'*};   P_SS=${out#*$'\t'}
	P_KERN=${P_KERN%$'\r'}; P_SV=${P_SV%$'\r'}; P_SS=${P_SS%$'\r'}
	return 0
}

# 等设备可达，返回新 boot_id（rc=1 = 超时）
wait_reachable() { # wait_reachable <超时秒>
	local tmo=${1:-600} t0=$SECONDS
	while :; do
		if probe; then printf '%s' "$P_BOOT"; return 0; fi
		[ $((SECONDS - t0)) -ge "$tmo" ] && return 1
		nap 10
	done
}

wait_state() { # wait_state <期望 state> <超时秒> → 0 = 到达
	local want=$1 tmo=$2 t0=$SECONDS st
	[ -n "${T134_FAST:-}" ] && tmo=6   # 自检夹具不真等 180 s
	while :; do
		st=$(rsh 40 "$STATUS_CMD" | tr -d ' \n' | sed -n 's/.*"state":"\([a-z]*\)".*/\1/p')
		[ "$st" = "$want" ] && return 0
		[ $((SECONDS - t0)) -ge "$tmo" ] && { log "wait_state($want) 超时，最后 state=${st:-<空>}"; return 1; }
		nap 3
	done
}

# cell 停完毕确认（droidloomctl 的 "stopped" 在 root 下不可信；这里认 status message 里的 stopped 且 system_server 不在）
wait_cell_stopped() { # wait_cell_stopped <超时秒>
	local tmo=$1 t0=$SECONDS j
	[ -n "${T134_FAST:-}" ] && tmo=6
	while :; do
		j=$(rsh 40 "$STATUS_CMD" | tr -d ' \n')
		case "$j" in
			*stopped*) if probe && [ "$P_SS" -eq 0 ]; then return 0; fi ;;
		esac
		[ $((SECONDS - t0)) -ge "$tmo" ] && { log "wait_cell_stopped 超时（status=${j:-<空>}）"; return 1; }
		nap 3
	done
}

# Android 真起来（status message 含 "Android is ready"），耗时报在 READY_S
wait_ready() { # wait_ready <超时秒>
	local tmo=${1:-900} t0=$SECONDS j st
	[ -n "${T134_FAST:-}" ] && tmo=6
	READY_S=-1
	while :; do
		j=$(rsh 40 "$STATUS_CMD")
		if printf '%s' "$j" | grep -q 'Android is ready'; then READY_S=$((SECONDS - t0)); return 0; fi
		st=$(printf '%s' "$j" | tr -d ' \n' | sed -n 's/.*"state":"\([a-z]*\)".*/\1/p')
		[ $((SECONDS - t0)) -ge "$tmo" ] && { log "wait_ready 超时（state=${st:-?}）"; return 1; }
		nap 5
	done
}

# 复位现场抓取（上一 boot 的证物都在盘上）
fetch_evidence() { # fetch_evidence <dir> <事件说明>
	local d=$1 why=$2
	mkdir -p "$d"
	printf 'why: %s\ndetected: %s\n' "$why" "$(date -Iseconds)" > "$d/head.txt"
	{
		echo "=== journalctl -b -1 (tail 400) ==="
		rsh 60 'journalctl -b -1 --no-pager 2>/dev/null | tail -400'
	} > "$d/journal-prev.txt" 2>&1
	{
		echo "=== /var/log/pstore (上一 boot console 归档) ==="
		rsh 60 'ls -la /var/log/pstore/ 2>/dev/null | tail -20; f=$(ls -1t /var/log/pstore/console-pstore_blk-* 2>/dev/null | head -1); echo "--- $f"; [ -n "$f" ] && tail -c 400000 "$f"'
	} > "$d/console-prev.txt" 2>&1
	{
		echo "=== elden-probe 心跳最后一行（10 s 粒度） ==="
		rsh 60 'tail -c 4000 /var/log/elden-probe/probe.log 2>/dev/null | tail -3'
		echo "=== ABL dump 目录 ==="
		rsh 60 'ls -1t /var/log/elden-abl/ 2>/dev/null | head -6; f=$(ls -1t /var/log/elden-abl/*.meta 2>/dev/null | head -1); [ -n "$f" ] && { echo "--- $f"; cat "$f"; }'
	} > "$d/last-moments.txt" 2>&1
	log "证据已落 $d（journal/console/last-moments）"
}

now() { date '+%F %T'; }
# ── cell 模式 ────────────────────────────────────────────────────────────────────
run_cell() {
	[ -n "$OUTDIR" ] || die "cell 需要 --outdir"
	mkdir -p "$OUTDIR"
	local tsv=$OUTDIR/cycles.tsv
	[ -f "$tsv" ] || printf 'cycle\tstart\tend\tdur_s\tboot_pre\tboot_post\tstop_rc\tstart_rc\tready\tverdict\tpid_pre\tpid_post\tsv_pre\tsv_post\tready_s\tss_pre\tss_post\n' > "$tsv"
	local i verdict boot_pre boot_post pipo=0 svpo=0 ss_pre=0 ss_post=0 st_rc stt_rc ready t0 t1 dur
	if ! probe; then die "设备不可达（先 sudo kernel/usb/scripts/ncm-host-up.sh / 看 device/scripts/device-ctl who）"; fi
	log "基线：boot_id=$P_BOOT uptime=${P_UP}s kernel=$P_KERN cell_pid=$P_PID sv=$P_SV system_server_etimes=$P_SS"
	for i in $(seq 1 "$CYCLES"); do
		t0=$(date +%s)
		probe && boot_pre=$P_BOOT || boot_pre=?
		local pid_pre=$P_PID sv_pre=$P_SV; ss_pre=$P_SS
		log "── 循环 $i/$CYCLES 起（boot=$boot_pre cell_pid=$pid_pre sv=$sv_pre ss=${ss_pre}s）"
		st_rc=x; stt_rc=x; ready=?
		if ! probe; then
			if boot_post=$(wait_reachable 900); then verdict=RESET_RECOVERED; else verdict=UNREACHABLE; fi
		else
			rsh 420 "$CELL_STOP_CMD" >"$OUTDIR/cell-$i-stop.log" 2>&1; st_rc=$?
			# 先判一次整机复位：stop 本身就可能把设备带走（那之后 status 永远不会变 stopped）
			if probe && [ "$P_BOOT" != "$boot_pre" ]; then
				boot_post=$P_BOOT; ready=-; verdict=RESET_AFTER_STOP
			else
				wait_cell_stopped 240; ready=stopped:$?
				if probe && [ "$P_BOOT" != "$boot_pre" ]; then
					boot_post=$P_BOOT; verdict=RESET_AFTER_STOP
				else
					rsh 900 "$CELL_START_CMD" >"$OUTDIR/cell-$i-start.log" 2>&1; stt_rc=$?
					wait_ready 900; ready=ready:$?
					if probe; then
						boot_post=$P_BOOT; pipo=$P_PID; svpo=$P_SV; ss_post=$P_SS
						if [ "$boot_post" != "$boot_pre" ]; then
							verdict=RESET
						elif [ "$ss_post" -gt 0 ] && [ "$ss_post" -lt "$ss_pre" ]; then
							verdict=unchanged   # Android 真的重开了（system_server etimes 变小）
						else
							# 启停根本没发生（假成功/半死）⇒ 这轮不计数、必须红着报出来
							verdict=VACUOUS
						fi
					else
						if boot_post=$(wait_reachable 900); then verdict=RESET_RECOVERED; else verdict=UNREACHABLE; fi
					fi
				fi
			fi
		fi
		t1=$(date +%s); dur=$((t1 - t0))
		printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
			"$i" "$(date -d @"$t0" '+%F %T')" "$(date -d @"$t1" '+%F %T')" "$dur" \
			"$boot_pre" "$boot_post" "$st_rc" "$stt_rc" "$ready" "$verdict" \
			"${pid_pre:-0}" "${pipo:-0}" "${sv_pre:-0}" "${svpo:-0}" "${READY_S:--1}" "${ss_pre:-0}" "${ss_post:-0}" >> "$tsv"
		log "── 循环 $i 完：$verdict（${dur}s，boot $boot_pre → $boot_post，cell_pid ${pid_pre:-?} → ${pipo:-?}，ss ${ss_pre}s → ${ss_post}s）"
		case "$verdict" in
			RESET*) fetch_evidence "$OUTDIR/resets/$(date -d @"$t0" +%Y%m%d-%H%M%S)" "cell 循环 $i: $verdict" ;;
		esac
		# 循环间隔：让 cell 跨过启动后最陡的那十几秒再停（不是判据的一部分，只为贴近人操作节奏）
		[ "$i" -lt "$CYCLES" ] && [ "$SETTLE" -gt 0 ] && sleep "$SETTLE"
		pipo=0; svpo=0
	done
	report_one "$OUTDIR" cell
	teardown_screen || log "screen_teardown FAIL（屏态终态未达 Off）"
}

# ── touch 模式 ───────────────────────────────────────────────────────────────────
# 变量 = 「触摸手势」这一路输入流量。注入点选 cell 内 `input`（InputManager/InputDispatcher 注入）：
#   * 宿主虚拟触屏（uinput）在这台机器上**到不了 Android**：5 s 按住期间 cell 侧 `dumpsys input` 仍是
#     `TouchStatesByDisplay: <no displays touched>`，点按也换不动 `mCurrentFocus` ⇒ 拿它当变量 = 空转
#     （宿主合成器自己的 UI 照旧有反应，所以只看宿主截图会假绿）——PITFALLS #933，与 #760 同族。
#   * atouch（uinput 虚拟触屏）在 cell 内不可用：cell 既无 /dev/uinput 也无 /dev/input，`mknod` = EPERM。
# 非空性判据（每轮）：先 `am start` 回 Settings 主页，再**定向点按 Storage 行**；focus 必须变成下一级
#   （`SubSettings`）——这一步证明触摸真的进了 Android 输入派发；变不动 ⇒ 该轮记 NOEFFECT、不进分母。
# 手势本身 = 上下滑动 / 快滑（短时滑） / 横滑 / 长按 / 点按 各一小段，末尾 BACK 复位。
TOUCH_TAP_X=${T134_TOUCH_TAP_X:-456}
TOUCH_TAP_Y=${T134_TOUCH_TAP_Y:-1444}
run_touch() {
	[ -n "$OUTDIR" ] || die "touch 需要 --outdir"
	mkdir -p "$OUTDIR"
	local tsv=$OUTDIR/touch.tsv
	[ -f "$tsv" ] || printf 'cycle\tstart\tend\tdur_s\tboot_pre\tboot_post\tfocus_main\tfocus_after_tap\ttap_ok\tverdict\n' > "$tsv"
	local i verdict boot_pre boot_post f0 f1 tap_ok t0 t1 dur
	probe || die "设备不可达（先 sudo kernel/usb/scripts/ncm-host-up.sh / 看 device/scripts/device-ctl who）"
	local k0=$P_KERN
	log "基线：boot_id=$P_BOOT uptime=${P_UP}s kernel=$k0 cell_focus=$(cell_focus)"
	case "$(cell_focus)" in
		"") log "⚠ cell focus 读不到（adbd/cell 没起？）——touch 模式要求 Android 就绪" ;;
	esac
	for i in $(seq 1 "$CYCLES"); do
		t0=$(date +%s)
		probe && boot_pre=$P_BOOT || boot_pre=?
		log "── 循环 $i/$CYCLES 起（boot=$boot_pre）"
		# ① 回到确定起点（幂等；Settings 主页，列表顶部）
		cell_sh 'am start -n com.android.settings/.Settings' >"$OUTDIR/touch-$i-amstart.log" 2>&1
		nap 2
		f0=$(cell_focus)
		# ② 非空性：定向点按必须换 focus（证明触摸进了 Android 派发）
		cell_sh "input tap $TOUCH_TAP_X $TOUCH_TAP_Y" >/dev/null 2>&1
		nap 1.5
		f1=$(cell_focus)
		tap_ok=0
		[ -n "$f1" ] && [ "$f1" != "$f0" ] && tap_ok=1
		# ③ 手势本体（滑动 / 快滑 / 横滑 / 长按 / 点按）
		{
			cell_sh 'input swipe 952 2400 952 1100 250'
			cell_sh 'input swipe 952 1100 952 2400 250'
			cell_sh 'input swipe 800 2600 800 600 60'      # 快滑（出手速度高）
			cell_sh 'input swipe 300 1500 1600 1500 200'   # 横滑
			cell_sh 'input swipe 952 1500 952 1500 900'    # 长按（同点 900 ms）
			cell_sh 'input tap 700 1500'
		} >"$OUTDIR/touch-$i-gestures.log" 2>&1
		cell_sh 'input keyevent 4' >/dev/null 2>&1   # BACK 回主页
		nap 1
		t1=$(date +%s); dur=$((t1 - t0))
		if probe; then
			boot_post=$P_BOOT
			if [ "$boot_post" != "$boot_pre" ]; then verdict=RESET
			elif [ "$tap_ok" = 0 ]; then verdict=NOEFFECT
			else verdict=unchanged; fi
		else
			if boot_post=$(wait_reachable 900); then verdict=RESET_RECOVERED; else verdict=UNREACHABLE; fi
		fi
		printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
			"$i" "$(date -d @"$t0" '+%F %T')" "$(date -d @"$t1" '+%F %T')" "$dur" \
			"$boot_pre" "$boot_post" "${f0:-?}" "${f1:-?}" "$tap_ok" "$verdict" >> "$tsv"
		log "── 循环 $i 完：$verdict（${dur}s，boot $boot_pre → $boot_post，tap_ok=$tap_ok，focus ${f0:-?} → ${f1:-?}）"
		case "$verdict" in
			RESET*) fetch_evidence "$OUTDIR/resets/$(date -d @"$t0" +%Y%m%d-%H%M%S)" "touch 循环 $i: $verdict" ;;
		esac
		[ "$i" -lt "$CYCLES" ] && [ "$SETTLE" -gt 0 ] && sleep "$SETTLE"
	done
	report_one "$OUTDIR" touch
	teardown_screen || log "screen_teardown FAIL（屏态终态未达 Off）"
}

# ── fstrim 模式 ──────────────────────────────────────────────────────────────────
# 变量 = 「fstrim/discard 流量」这一路块层动作。来源 = device/reports/reboot-r108-correlation-20261215.md §H10/
# §4：E3 前 22 s 唯一的定时任务 = fstrim.timer（weekly；fs = /dev/sda17 ext4 rw,noatime，无 discard）。
# 回归臂每轮 = timeout 300 fstrim -v /（模拟 systemd 这次触发；默认 --cycles 10、轮间 T134_SETTLE=30 s）；
# 非空性 = fstrim rc=0 且输出含 "bytes trimmed"（不支持 discard 的 fs 会 rc=32 ⇒ 记 VACUOUS、不进分母）；
# 判据 = 有效轮里 boot_id 换新 ≥2/10 才算阳性。对照臂用 idle 模式跑与回归臂**相同墙钟时长**。
FSTRIM_WINDOW=${T134_FSTRIM_WINDOW:-60}
run_fstrim() {
	[ -n "$OUTDIR" ] || die "fstrim 需要 --outdir"
	mkdir -p "$OUTDIR"
	local tsv=$OUTDIR/fstrim.tsv
	[ -f "$tsv" ] || printf 'cycle\tstart\tend\tdur_s\tboot_pre\tboot_post\tfstrim_rc\tfstrim_ms\ttrimmed_s\tverdict\n' > "$tsv"
	local i verdict boot_pre boot_post rc out t0 t1 dur t0ms t1ms ms trimmed
	probe || die "设备不可达（先 sudo kernel/usb/scripts/ncm-host-up.sh / 看 device/scripts/device-ctl who）"
	log "基线：boot_id=$P_BOOT uptime=${P_UP}s kernel=$P_KERN（fstrim ×$CYCLES，观察窗 ${FSTRIM_WINDOW}s，轮间 ${SETTLE}s）"
	for i in $(seq 1 "$CYCLES"); do
		t0=$(date +%s); t0ms=$(date +%s%3N)
		probe && boot_pre=$P_BOOT || boot_pre=?
		log "── 循环 $i/$CYCLES 起（boot=$boot_pre）"
		out=$(rsh 320 "timeout 300 fstrim -v /" 2>&1); rc=$?
		t1ms=$(date +%s%3N); ms=$((t1ms - t0ms))
		command -v fstrim >/dev/null 2>&1 || true
		printf '%s\n' "$out" > "$OUTDIR/fstrim-$i.log"
		trimmed=$(printf '%s\n' "$out" | sed -n 's/.*(\([0-9][0-9]*\) bytes) trimmed.*/\1/p' | head -1)
		[ -n "$trimmed" ] || trimmed=$(printf '%s\n' "$out" | sed -n 's/.*: *\([0-9][0-9]*\) *bytes trimmed.*/\1/p' | head -1)
		[ -n "$trimmed" ] || trimmed=0
		# 观察窗：每 5 s probe 一次，检测复位（E3 是 fstrim 触发后 22 s 才死）
		verdict=unchanged; boot_post=$boot_pre
		local wleft=$FSTRIM_WINDOW tnow
		while [ "$wleft" -gt 0 ]; do
			nap 5; wleft=$((wleft - 5))
			if ! probe; then
				if boot_post=$(wait_reachable 900); then verdict=RESET_RECOVERED; else verdict=UNREACHABLE; fi
				break
			fi
			if [ "$P_BOOT" != "$boot_pre" ]; then boot_post=$P_BOOT; verdict=RESET; break; fi
		done
		# 非空性：命令没真跑（rc!=0 或不支持 discard）⇒ VACUOUS，不进分母（复位仍照记）
		case "$verdict" in
			unchanged|RESET|RESET_RECOVERED)
				if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -Eq 'bytes\)? trimmed'; then
					verdict=VACUOUS
				fi ;;
		esac
		t1=$(date +%s); dur=$((t1 - t0))
		printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
			"$i" "$(date -d @"$t0" '+%F %T')" "$(date -d @"$t1" '+%F %T')" "$dur" \
			"$boot_pre" "$boot_post" "$rc" "$ms" "$trimmed" "$verdict" >> "$tsv"
		log "── 循环 $i 完：$verdict（${dur}s，fstrim rc=$rc ${ms}ms trimmed=${trimmed}B，boot $boot_pre → $boot_post）"
		case "$verdict" in
			RESET*) fetch_evidence "$OUTDIR/resets/$(date -d @"$t0" +%Y%m%d-%H%M%S)" "fstrim 循环 $i: $verdict" ;;
		esac
		[ "$i" -lt "$CYCLES" ] && [ "$SETTLE" -gt 0 ] && sleep "$SETTLE"
	done
	report_one "$OUTDIR" fstrim
	teardown_screen || log "screen_teardown FAIL（屏态终态未达 Off）"
}

# ── idle 模式 ────────────────────────────────────────────────────────────────────
run_idle() {
	[ -n "$OUTDIR" ] || die "idle 需要 --outdir"
	mkdir -p "$OUTDIR"
	local tsv=$OUTDIR/idle.tsv
	[ -f "$tsv" ] || printf 'ts\tboot_id\tuptime\tverdict\n' > "$tsv"
	local secs; secs=$(awk -v h="$HOURS" 'BEGIN{printf "%d", h*3600}')
	[ "$secs" -gt 0 ] || die "--hours 必须 > 0"
	probe || die "设备不可达"
	local last_boot=$P_BOOT deadline=$(( $(date +%s) + secs )) t0 ts
	log "静置对照起：$HOURS h（$secs s）、采样 ${POLL}s、基线 boot=$last_boot kernel=$P_KERN"
	while [ "$(date +%s)" -lt "$deadline" ]; do
		ts=$(now)
		if probe; then
			if [ "$P_BOOT" = "$last_boot" ]; then
				printf '%s\t%s\t%s\t%s\n' "$ts" "$P_BOOT" "$P_UP" unchanged >> "$tsv"
			else
				printf '%s\t%s\t%s\t%s\n' "$ts" "$P_BOOT" "$P_UP" RESET >> "$tsv"
				log "!! 静置期间检测到复位：$last_boot → $P_BOOT"
				fetch_evidence "$OUTDIR/resets/idle-$(date +%Y%m%d-%H%M%S)" "idle 复位 $last_boot → $P_BOOT"
				last_boot=$P_BOOT
			fi
		else
			log "!! ssh 不可达（$ts），等回线…"
			t0=$SECONDS
			if probe; then
				local v=RECOVERED; [ "$P_BOOT" != "$last_boot" ] && v=RESET
				printf '%s\t%s\t%s\t%s\n' "$ts" "$P_BOOT" "$P_UP" "$v" >> "$tsv"
				if [ "$v" = RESET ]; then
					log "!! 不可达后 boot_id 换新 ⇒ 复位（离线 $((SECONDS - t0))s）"
					fetch_evidence "$OUTDIR/resets/idle-$(date +%Y%m%d-%H%M%S)" "idle 掉线复位 $last_boot → $P_BOOT"
				fi
				last_boot=$P_BOOT
			else
				printf '%s\t-\t-\tUNREACHABLE\n' "$ts" >> "$tsv"
			fi
		fi
		nap "$POLL"
	done
	report_one "$OUTDIR" idle
	teardown_screen || log "screen_teardown FAIL（屏态终态未达 Off）"
}

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$REPO/device/scripts/fixture-screen-teardown.sh}
teardown_screen() {
	# 自定义 ssh（含 --selftest 假 ssh 夹具）不碰真实设备 → 显式记 N/A + 原因
	if [ -n "${T134_SSH:-}" ]; then
		[ -n "${OUTDIR:-}" ] && printf 'screen_teardown=N/A\nscreen_teardown_reason=T134_SSH 自定义 ssh/离线桩（无真实 Linux 面板）\n' > "$OUTDIR/screen-teardown.txt" 2>/dev/null
		echo "screen_teardown=N/A (T134_SSH 自定义 ssh/离线桩)"
		return 0
	fi
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		echo "screen_teardown=FAIL reason=missing-helper"
		return 4
	fi
	local tout tdrc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "${OUTDIR:-.}" 2>&1) || tdrc=$?
	[ -n "${OUTDIR:-}" ] && printf '%s\n' "$tout" > "$OUTDIR/screen-teardown.log" 2>/dev/null
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
	return "$tdrc"
}

# ── report ───────────────────────────────────────────────────────────────────────
report_one() { # report_one <outdir> [cell|idle]
	local d=$1 which=${2:-}
	local ctsv=$d/cycles.tsv itsv=$d/idle.tsv
	[ -n "$which" ] || { [ -f "$ctsv" ] && which=cell || which=idle; }
	case "$which" in
	cell)
		[ -f "$ctsv" ] || { echo "no $ctsv"; return 2; }
		awk -F'\t' 'NR>1{n++; if ($10 ~ /^RESET/) r++; if ($10=="VACUOUS") v++} END{
			printf "cell 循环：%d 个，整机复位 %d 个（率 %.0f%%），空转(VACUOUS) %d 个\n", n, r+0, n?100*(r+0)/n:0, v+0;
			printf "判据（≥2/10 才算阳性）：%s\n", (n>0 && r*10>=2*n) ? "阳性 —— 复位率 ≥2/10" : "阴性 —— 复位率 <2/10";
			if (v+0>0) printf "⚠ 有 %d 轮启停没真正发生（cell_pid 未变）⇒ 该轮不计入分母\n", v+0;
		}' "$ctsv"
		awk -F'\t' 'NR>1 && $10 !~ /^RESET/{next} NR>1{printf "  循环 %s: %s (boot %s → %s)\n",$1,$10,$5,$6}' "$ctsv"
		;;
	fstrim)
		local ftsv=$d/fstrim.tsv
		[ -f "$ftsv" ] || { echo "no $ftsv"; return 2; }
		awk -F'\t' 'NR>1{n++; if ($10 ~ /^RESET/) r++; if ($10=="VACUOUS") v++} END{
			m=n-v; printf "fstrim 循环：%d 个（有效 %d，VACUOUS %d），整机复位 %d 个（率 %.0f%%）\n", n, m+0, v+0, r+0, m?100*(r+0)/m:0;
			printf "判据（有效轮里 ≥2/10 才算阳性）：%s\n", (m>0 && r*10>=2*m) ? "阳性 —— 复位率 ≥2/10" : "阴性 —— 复位率 <2/10";
			if (v+0>0) printf "⚠ 有 %d 轮 fstrim 没真跑（rc!=0 或不支持 discard）⇒ 该轮不计入分母\n", v+0;
		}' "$ftsv"
		awk -F'\t' 'NR>1 && $10 !~ /^RESET/{next} NR>1{printf "  循环 %s: %s (boot %s → %s)\n",$1,$10,$5,$6}' "$ftsv"
		;;
	touch)
		local ttsv=$d/touch.tsv
		[ -f "$ttsv" ] || { echo "no $ttsv"; return 2; }
		awk -F'\t' 'NR>1{n++; if ($10 ~ /^RESET/) r++; if ($10=="NOEFFECT") v++} END{
			m=n-v; printf "touch 循环：%d 个（有效 %d，NOEFFECT %d），整机复位 %d 个（率 %.0f%%）\n", n, m+0, v+0, r+0, m?100*(r+0)/m:0;
			printf "判据（有效轮里 ≥2/10 才算阳性）：%s\n", (m>0 && r*10>=2*m) ? "阳性 —— 复位率 ≥2/10" : "阴性 —— 复位率 <2/10";
			if (v+0>0) printf "⚠ 有 %d 轮触摸没进 Android 派发（focus 未变）⇒ 该轮不计入分母\n", v+0;
		}' "$ttsv"
		awk -F'\t' 'NR>1 && $10 !~ /^RESET/{next} NR>1{printf "  循环 %s: %s (boot %s → %s)\n",$1,$10,$5,$6}' "$ttsv"
		;;
	idle)
		[ -f "$itsv" ] || { echo "no $itsv"; return 2; }
		awk -F'\t' 'NR>1{n++; if ($4 ~ /RESET/) r++; if ($4=="UNREACHABLE") u++} END{
			printf "静置采样：%d 点，复位 %d 次，不可达 %d 点\n", n, r+0, u+0;
			printf "对照结论：%s\n", (r+0>0) ? "对照本身出现复位 —— 需查是否外部因素" : "对照 0 复位"
		}' "$itsv"
		;;
	esac
}

# ── 自锁 device-lock（cell/touch/fstrim/idle 独占设备）─────────────────────────────────────────
if [ "$MODE" = cell ] || [ "$MODE" = touch ] || [ "$MODE" = fstrim ] || [ "$MODE" = idle ]; then
	if [ "${T134_NOLOCK:-0}" != 1 ] && [ "${T134_LOCK_HELD:-0}" != 1 ]; then
		export T134_LOCK_HELD=1
		exec "$REPO/device/scripts/device-lock.sh" -w "${LOCK_WAIT:-120}" "$0" "$MODE" --cycles "$CYCLES" --hours "$HOURS" --outdir "$OUTDIR" --poll "$POLL"
	fi
fi

# ── 自检：假 ssh 夹具（判据判别力 = 阴性 / 阈值边界 2-10 / 不足 1-10 / idle 正反例）──────
selftest() {
	local T RC=0; T=$(mktemp -d) || exit 2
	cat > "$T/fakessh" <<'EOS'
#!/bin/bash
# 假 ssh：只按远程命令里的关键词应答；状态全在脚本同目录
T=$(dirname "$0"); cmd=${1-}
[ -f "$T/boot" ] || echo boot-A > "$T/boot"
n_at() { grep -qx "$1" "$T/at" 2>/dev/null; }
bump() { printf 'boot-%s\n' "$(( RANDOM * 7 + 1 ))" > "$T/boot"; }
st() { cat "$T/state" 2>/dev/null || echo running; }
sv() { [ "$(st)" = stopped ] && echo 0 || echo 1; }
ss() { [ "$(st)" = stopped ] && echo 0 || echo $(( 9000 - $(cat "$T/starts" 2>/dev/null || echo 0) * 100 - $(cat "$T/stops" 2>/dev/null || echo 0) * 10 )); }
case "$cmd" in
*random/boot_id*)
	printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(cat "$T/boot")" 100 fake-kernel \
		"$(( 1000 + $(cat "$T/stops" 2>/dev/null || echo 0) * 10 + $(cat "$T/starts" 2>/dev/null || echo 0) ))" "$(sv)" "$(ss)"
	exit 0 ;;
*"droidloomctl status --json"*) printf '{"ok": true, "state": "%s", "message": "%s"}\n' "$(st)" "$([ "$(st)" = running ] && echo 'Android is ready' || echo stopped)"; exit 0 ;;
*"systemctl is-active droidloomd.service"*) [ "$(st)" = stopped ] && echo inactive || echo active; exit 0 ;;
*"systemctl show"*) echo "ActiveEnterTimestamp=now"; exit 0 ;;
*"systemctl --user stop droidloom.service"*|*"systemctl stop droidloomd.service"*|*"droidloomctl stop"*)
	n=$(( $(cat "$T/stops" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$T/stops"
	echo stopped > "$T/state"
	if [ "$(cat "$T/mode")" = reset_at_stop ] && n_at "$n"; then bump; echo running > "$T/state"; fi
	exit 0 ;;
*"systemctl --user start droidloom.service"*|*"systemctl start droidloomd.service"*|*"droidloomctl start"*)
	n=$(( $(cat "$T/starts" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$T/starts"
	if [ "$(cat "$T/mode")" = reset_at_start ] && n_at "$n"; then bump; fi
	echo running > "$T/state"; exit 0 ;;
*"am start -n com.android.settings/.Settings"*) echo "com.android.settings/com.android.settings.Settings" > "$T/focus"; echo "Starting: Intent"; exit 0 ;;
*"dumpsys window"*) f=$(cat "$T/focus" 2>/dev/null); [ -n "$f" ] && echo "  mCurrentFocus=Window{1 u0 $f}"; exit 0 ;;
*"input tap"*)
	n=$(( $(cat "$T/taps" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$T/taps"
	[ "$(cat "$T/nmode" 2>/dev/null)" = touch_bite ] || echo "com.android.settings/com.android.settings.SubSettings" > "$T/focus"
	if [ "$(cat "$T/mode")" = reset_at_touch ] && n_at "$n"; then bump; fi
	exit 0 ;;
*"input swipe"*|*"input keyevent"*) exit 0 ;;
*"fstrim -v /"*)
	n=$(( $(cat "$T/fstrims" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$T/fstrims"
	if [ -f "$T/vacuous" ]; then echo "fstrim: /: FITRIM ioctl failed: Operation not supported" >&2; exit 32; fi
	echo "/: 33 GiB (35406577664 bytes) trimmed"
	if [ "$(cat "$T/mode")" = reset_at_fstrim ] && n_at "$n"; then bump; fi
	exit 0 ;;
*) echo "fake-ok"; exit 0 ;;
esac
EOS
	chmod +x "$T/fakessh"

	cat > "$T/fakessh-flap" <<EOS
#!/bin/bash
T="$T"
if printf '%s' "\${1-}" | grep -q 'random/boot_id'; then
	k=\$(( \$(cat "\$T/probes" 2>/dev/null || echo 0) + 1 )); echo \$k > "\$T/probes"
	[ \$k -eq ${T134_FLAP_AT:-3} ] && printf 'boot-flap-%s\n' "\$k" > "\$T/boot"
fi
exec "$T/fakessh" "\${1-}"
EOS
	chmod +x "$T/fakessh-flap"

	reset_state() { rm -f "$T/state" "$T/stops" "$T/starts" "$T/probes" "$T/focus" "$T/taps" "$T/nmode" "$T/fstrims" "$T/vacuous"; echo boot-A > "$T/boot"; }
	expect() { if [ "$2" = "$3" ]; then echo "  ok:   $1 = $2"; else echo "  FAIL: $1 = $2（期望 $3）"; RC=1; fi; }
	cell_case() { # <标号> <mode> <at 列表> <期望复位> <期望判据词>
		local tag=$1 m=$2 at=$3 want=$4 word=$5 d="$T/out/$1"
		reset_state; echo "$m" > "$T/mode"; printf '%s\n' $at > "$T/at"; mkdir -p "$d"
		T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 \
			timeout -k 5 180 "$REPO/droidloom/scripts/t134-reset-repro.sh" cell --cycles 10 --outdir "$d" \
			>"$d/stdout.txt" 2>"$d/stderr.txt"
		expect "cell/$tag 复位计数" "$(awk -F'\t' 'NR>1 && $10 ~ /^RESET/{n++} END{print n+0}' "$d/cycles.tsv")" "$want"
		if grep -q "$word" "$d/stdout.txt" 2>/dev/null; then echo "  ok:   cell/$tag 判据「$word」"; else echo "  FAIL: cell/$tag 判据「$word」未出现"; RC=1; fi
	}

	echo "[selftest] cell：无注入 / 10 次里 2 次（阈值边界）/ 10 次里 1 次"
	cell_case none     none          0       0 阴性
	cell_case two      reset_at_stop "2 7"  2 阳性
	cell_case one      reset_at_stop 2       1 阴性
	cell_case starttwo reset_at_start "1 5" 2 阳性

	echo "[selftest] 非空性：夹具启停不生效时必须判 VACUOUS（不许静默算 unchanged）"
	local dv="$T/out/vacuous"; mkdir -p "$dv"
	reset_state; echo none > "$T/mode"; echo 0 > "$T/at"
	T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 T134_CELL_STOP_CMD=noop-stop T134_CELL_START_CMD=noop-start \
		timeout -k 5 180 "$REPO/droidloom/scripts/t134-reset-repro.sh" cell --cycles 2 --outdir "$dv" \
		>"$dv/stdout.txt" 2>"$dv/stderr.txt"
	expect "cell/空转判 VACUOUS" "$(awk -F'\t' 'NR>1 && $10=="VACUOUS"{n++} END{print n+0}' "$dv/cycles.tsv")" 2

	echo "[selftest] idle：无复位 / 第 3 次探测后复位"
	local di="$T/out/idle-none" dj="$T/out/idle-flap"
	mkdir -p "$di" "$dj"
	reset_state; echo none > "$T/mode"
	T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 \
		timeout -k 5 120 "$REPO/droidloom/scripts/t134-reset-repro.sh" idle --hours 0.002 --poll 1 --outdir "$di" \
		>"$di/stdout.txt" 2>"$di/stderr.txt"
	expect "idle/无复位" "$(awk -F'\t' 'NR>1 && $4 ~ /RESET/{n++} END{print n+0}' "$di/idle.tsv")" 0
	reset_state
	T134_SSH=$T/fakessh-flap T134_NOLOCK=1 T134_FAST=1 \
		timeout -k 5 120 "$REPO/droidloom/scripts/t134-reset-repro.sh" idle --hours 0.0035 --poll 1 --outdir "$dj" \
		>"$dj/stdout.txt" 2>"$dj/stderr.txt"
	expect "idle/中途复位检出次数" "$(awk -F'\t' 'NR>1 && $4 ~ /RESET/{n++} END{print n+0}' "$dj/idle.tsv")" 1

	echo "[selftest] 阴性控制：夹具不放行时不得出现复位（判别力自证）"
	local dneg="$T/out/negnum"; mkdir -p "$dneg"
	reset_state; echo reset_at_stop > "$T/mode"; echo 999 > "$T/at"
	T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 \
		timeout -k 5 180 "$REPO/droidloom/scripts/t134-reset-repro.sh" cell --cycles 2 --outdir "$dneg" \
		>"$dneg/stdout.txt" 2>"$dneg/stderr.txt"
	expect "cell/无注入负例" "$(awk -F'\t' 'NR>1 && $10 ~ /^RESET/{n++} END{print n+0}' "$dneg/cycles.tsv")" 0

	echo "[selftest] touch：无复位 / 第 2、10 轮复位（阈值边界）/ 触摸没进派发时必须判 NOEFFECT"
	touch_case() { # <标号> <mode> <at> <nmode> <期望复位> <期望NOEFFECT> <期望判据词>
		local tag=$1 m=$2 at=$3 nm=$4 wres=$5 wne=$6 word=$7 d="$T/out/$1"
		reset_state; echo "$m" > "$T/mode"; printf '%s\n' $at > "$T/at"; [ -n "$nm" ] && echo "$nm" > "$T/nmode"; mkdir -p "$d"
		T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 T134_SETTLE=0 \
			timeout -k 5 240 "$REPO/droidloom/scripts/t134-reset-repro.sh" touch --cycles 10 --outdir "$d" \
			>"$d/stdout.txt" 2>"$d/stderr.txt"
		expect "touch/$tag 复位计数" "$(awk -F'\t' 'NR>1 && $10 ~ /^RESET/{n++} END{print n+0}' "$d/touch.tsv")" "$wres"
		expect "touch/$tag NOEFFECT 计数" "$(awk -F'\t' 'NR>1 && $10=="NOEFFECT"{n++} END{print n+0}' "$d/touch.tsv")" "$wne"
		if grep -q "$word" "$d/stdout.txt" 2>/dev/null; then echo "  ok:   touch/$tag 判据「$word」"; else echo "  FAIL: touch/$tag 判据「$word」未出现"; RC=1; fi
	}
	touch_case none   none          0     ""           0 0 阴性
	touch_case two    reset_at_touch "2 10" ""          2 0 阳性
	touch_case bite   none          0     touch_bite   0 10 阴性

	echo "[selftest] fstrim：无复位 / 2、10 轮复位（阈值边界）/ 1 轮复位（阴性）/ 不支持 discard 判 VACUOUS"
	fstrim_case() { # <标号> <mode> <at> <vacuous|""> <期望复位> <期望VACUOUS> <期望判据词>
		local tag=$1 m=$2 at=$3 vac=$4 wres=$5 wvac=$6 word=$7 d="$T/out/$1"
		reset_state; echo "$m" > "$T/mode"; printf '%s\n' $at > "$T/at"; [ -n "$vac" ] && : > "$T/vacuous"; mkdir -p "$d"
		T134_SSH=$T/fakessh T134_NOLOCK=1 T134_FAST=1 T134_SETTLE=0 T134_FSTRIM_WINDOW=1 \
			timeout -k 5 240 "$REPO/droidloom/scripts/t134-reset-repro.sh" fstrim --cycles 10 --outdir "$d" \
			>"$d/stdout.txt" 2>"$d/stderr.txt"
		expect "fstrim/$tag 复位计数" "$(awk -F'\t' 'NR>1 && $10 ~ /^RESET/{n++} END{print n+0}' "$d/fstrim.tsv")" "$wres"
		expect "fstrim/$tag VACUOUS 计数" "$(awk -F'\t' 'NR>1 && $10=="VACUOUS"{n++} END{print n+0}' "$d/fstrim.tsv")" "$wvac"
		if [ -z "$vac" ]; then expect "fstrim/$tag trimmed 解析" "$(awk -F'\t' 'NR==2{print $9}' "$d/fstrim.tsv")" "35406577664"; fi
		if grep -q "$word" "$d/stdout.txt" 2>/dev/null; then echo "  ok:   fstrim/$tag 判据「$word」"; else echo "  FAIL: fstrim/$tag 判据「$word」未出现"; RC=1; fi
	}
	fstrim_case none  none           0  "" 0 0 阴性
	fstrim_case two   reset_at_fstrim "2 10" "" 2 0 阳性
	fstrim_case one   reset_at_fstrim 1  "" 1 0 阴性
	fstrim_case vacu  none           0  vacuous 0 10 阴性

	echo "[selftest] rc=$RC（夹具目录 $T）"
	[ "$RC" = 0 ] && rm -rf "$T"
	return $RC
}

if [ "$MODE" = --selftest ]; then selftest; exit $?; fi

case "$MODE" in
	cell) run_cell ;;
	touch) run_touch ;;
	fstrim) run_fstrim ;;
	idle) run_idle ;;
	report)
		[ -n "$OUTDIR" ] || die "report 需要 --outdir"
		echo "screen_teardown=N/A (report: host-only 读 TSV 出结论，不碰设备)"
		report_one "$OUTDIR" cell; echo; report_one "$OUTDIR" touch; echo; report_one "$OUTDIR" fstrim; echo; report_one "$OUTDIR" idle
		;;
esac
