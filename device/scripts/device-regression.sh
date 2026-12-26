#!/bin/bash
# device-regression.sh — 把已落地的机器判据接成**一条命令**的设备回归入口
#
# 目的：日常设备验证不再逐条手敲。每项判据都走 device/scripts/device-ctl（统一设备锁 + timeout -k + cmd.log），
#       本脚本**不裸 ssh**、不改设备状态（只读 + 截图 + grab 内建的唤醒鼠标移动）。
#
# 用法：
#   device/scripts/device-regression.sh                 # --quick（第 1–9 项），默认
#   device/scripts/device-regression.sh --ui            # 加第 10 项（gtk4 行激活探针；会开 cc、约 1–2 分钟）
#   device/scripts/device-regression.sh --json          # 机器可读（stdout 只有 JSON）
#   device/scripts/device-regression.sh --dry-run       # 只打印将执行的命令，不连设备、不建日志目录
#   device/scripts/device-regression.sh --selftest      # 离线自检（桩替掉 device-ctl 与行探针）
#
# 退出码：0 = 全 PASS（允许 SKIP）；1 = 任一 FAIL；2 = 用法错；3 = 设备不可达（第 1 项 FAIL ⇒ 直接停）
#
# 检查项（名字 / 判据 / 命令 / 预期）：
#   1  ssh          device-ctl wait-ssh 20 的 rc                                  rc=0
#   2  session      远端 `ps -eo comm` 里 phoc/phosh/phosh-osk-stevia 各 ≥1       每一项 grep -cx ≥1
#                  （1 次往返取全表，宿主侧计数；不用 pgrep -f，避免自匹配）
#   3  failed-units `systemctl --failed --no-legend | wc -l`                       == 0
#   4  windows      `device-ctl windows`（wlrctl toplevel list）                  rc=0 且非空；
#                  **空输出判 SKIP 不判 FAIL**：空 = 当前 0 个 toplevel（app grid / greeter / 无窗桌面），
#                  「没有窗口」既不能证明「窗口在」，也不能证明「桌面坏了」
#   5  screenshot   `device-ctl grab` 成功且 PNG > 20000 B                        rc=0 且字节门
#                  ★只证「合成器能出帧」，不证「桌面正常」；黑底转圈实测也有 ~33 KB
#   6  topbar-color `device-ctl assert-color 2400 20 <R G B> 16`                  逐通道 |Δ| ≤ 16
#                  标定点**按帧方向取**（2026-12-03 加，帧方向取自 grab.png 的 IHDR）：
#                  横屏 3040x1902 ⇒ (2400,20)；竖屏 1904x3042 ⇒ (W/2,20)。
#                  坐标口径 = grab 落盘 PNG 的物理像素，不是 logical 坐标。
#                  该像素随 UI 态变 ⇒ 每方向接受两种已知态；两态都不符才 FAIL（= 帧与两个标定态都不同）：
#                    横屏：无窗/壁纸态 (6,73,93)、窗口铺满态 (0,0,0)（2026-11-30 现测）
#                    竖屏：无窗/overview 态 (10,112,112)、窗口铺满态 (0,0,0)（2026-12-03 现测，两帧各一次）
#                  修掉的事故：旧版写死横屏坐标 ⇒ 设备竖屏时该点越界（1904<2400）⇒ 假 FAIL
#                  （实测 2026-12-03T09:00Z：`坐标 (2400,20) 越界，本次帧 1904x3042`）
#   7  a11y         `device-ctl a11y-dump --actions-only` 里 `|phosh|` 动作节点数    ≥ 5
#   8  audio        设备侧 wpctl status 的 Sinks 段有名含 Speaker 的条目            有 = PASS；无/连不上 =
#                  SKIP（音频不在本脚本职责，缺 Speaker 不等于设备坏）
#   9  lock-state   `device-ctl lock-state` 的 state=                             yes/no = PASS；
#                  unknown = SKIP（本机 greeter 态 LockedHint 不可信，
#                  见 device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md §2.1.1）
#  10  ui-row       `phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --row 蓝牙`（仅 --ui）              rc=0；不跑时 SKIP
#
# 输出：每项一行 `[PASS]/[FAIL]/[SKIP] name  detail`，末尾 `== N PASS / M FAIL / K SKIP ==`；
#       每项原始输出落 device/out/device-regression/<ts>/<name>.log，截图落同目录 grab.png。
#
# 环境覆盖（验收用接缝，正常使用无需设）：
#   DEVICE_CTL=<path>           被调用的 device-ctl（自检桩用）
#   GTK4_ROW_PROBE=<path>       第 10 项的行探针（自检桩用）
#   DEVICE_REGRESSION_OUT=<dir> 日志根（默认 device/out/device-regression）
#   TOPBAR_PIXEL / TOPBAR_PIXEL_ALT="X Y R G B" / TOPBAR_TOL=<n>   第 6 项两个标定态与容差（阴性对照用）
#   UI_ROW=<行名> / SSH_WAIT=<s> / SHOT_MIN_BYTES=<n> / A11Y_MIN_ACTIONS=<n>
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
ROW_PROBE=${GTK4_ROW_PROBE:-$ROOT/phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh}
SELFTEST=${DEVICE_REGRESSION_SELFTEST:-$ROOT/device/scripts/device-regression-selftest.sh}
RUNROOT=${DEVICE_REGRESSION_OUT:-$ROOT/device/out/device-regression}

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
# 与 device-ctl 的 AS_USER 同口径：wpctl 需要合成器会话的 XDG_RUNTIME_DIR（root 裸跑连不上 PipeWire）
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=wayland-0"

# 第 6 项标定点（2026-11-30 grab+PIL 现测，两帧逐像素相同）：
#   无窗态（app grid / 桌面视口透出壁纸）= (6,73,93)；窗口铺满时 phosh 顶栏不透明黑 = (0,0,0)
TOPBAR_PIXEL=${TOPBAR_PIXEL:-"2400 20 6 73 93"}
TOPBAR_PIXEL_ALT=${TOPBAR_PIXEL_ALT:-"2400 20 0 0 0"}
# 竖屏标定（2026-12-03 现测）：x 在运行时按帧宽算（W/2），y=20 与横屏同口径
TOPBAR_PIXEL_PORTRAIT=${TOPBAR_PIXEL_PORTRAIT:-"0 20 10 112 112"}
TOPBAR_PIXEL_PORTRAIT_ALT=${TOPBAR_PIXEL_PORTRAIT_ALT:-"0 20 0 0 0"}
TOPBAR_ORIENT=${TOPBAR_ORIENT:-auto}
TOPBAR_TOL=${TOPBAR_TOL:-16}
UI_ROW=${UI_ROW:-蓝牙}
SSH_WAIT=${SSH_WAIT:-20}
SHOT_MIN_BYTES=${SHOT_MIN_BYTES:-20000}
A11Y_MIN_ACTIONS=${A11Y_MIN_ACTIONS:-5}

QUICK_LIST="ssh session failed-units windows screenshot topbar-color a11y audio lock-state"
UI_LIST="ui-row"

JSON=0
DRY=0
WITH_UI=0
SELFTEST_MODE=0

usage() {
	sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
}

die_usage() {
	echo "device-regression: $*" >&2
	echo "用法：device/scripts/device-regression.sh [--quick] [--ui] [--json] [--dry-run] [--selftest]" >&2
	exit 2
}

# --------------------------------------------------------------------------- 输出与记录

TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$RUNROOT/$TS
CUR=""
LOG=/dev/null
CURST=""
CURDET=""

diag() { printf '%s\n' "$*" >>"$LOG"; }

# 去掉 device-ctl 自己的 stderr 噪音（锁/提示），留最后一行有效输出做 detail
one_line() {
	printf '%s\n' "$1" | grep -v '^\[lock\]' | grep -v '^[[:space:]]*$' | tail -1
}

NAMES=()
STS=()
DETS=()
NPASS=0
NFAIL=0
NSKIP=0

record() { # record <name> <status> <detail>
	NAMES+=("$1")
	STS+=("$2")
	DETS+=("$3")
	case "$2" in
	PASS) NPASS=$((NPASS + 1)) ;;
	FAIL) NFAIL=$((NFAIL + 1)) ;;
	SKIP) NSKIP=$((NSKIP + 1)) ;;
	esac
	if [ "$JSON" = 0 ]; then
		printf '[%s] %-14s %s\n' "$2" "$1" "$3"
	fi
}

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\000-\037'; }

print_json() { # print_json <rc>
	local i sep=""
	printf '{"device":"TB322FC/elden","rc":%s,"ok":%s,"logdir":"%s","summary":{"pass":%d,"fail":%d,"skip":%d},"checks":[' \
		"$1" "$([ "$1" = 0 ] && echo true || echo false)" "$(json_escape "$LOGDIR")" \
		"$NPASS" "$NFAIL" "$NSKIP"
	for i in "${!NAMES[@]}"; do
		printf '%s{"name":"%s","status":"%s","detail":"%s"}' "$sep" \
			"$(json_escape "${NAMES[$i]}")" "${STS[$i]}" "$(json_escape "${DETS[$i]}")"
		sep=","
	done
	printf ']}\n'
}

# --------------------------------------------------------------------------- 检查项

c_ssh() {
	local out rc=0
	out=$("$DC" wait-ssh "$SSH_WAIT" 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" = 0 ]; then
		CURST=PASS
		CURDET="$(one_line "$out")"
	else
		CURST=FAIL
		CURDET="wait-ssh $SSH_WAIT rc=$rc（设备不可达或设备锁等不到）"
	fi
}

c_session() {
	local out rc=0 n pat c got="" missing=""
	out=$("$DC" ssh 'ps -eo comm' 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" != 0 ]; then
		CURST=FAIL
		CURDET="ps -eo comm rc=$rc"
		return
	fi
	for n in phoc phosh phosh-osk-stevia; do
		# comm 被内核截成 15 字符（TASK_COMM_LEN=16）⇒ `ps -eo comm` 上 phosh-osk-stevia
		# 只会显示成 phosh-osk-stevi（实测）；按截断名精确匹配，仍然 grep -x 语义
		pat=$n
		[ "$n" = phosh-osk-stevia ] && pat=phosh-osk-stevi
		c=$(printf '%s\n' "$out" | grep -cx -- "$pat" || true)
		got+="$n=$c "
		[ "$c" -ge 1 ] || missing+="$n "
	done
	got=${got% }
	if [ -z "$missing" ]; then
		CURST=PASS
		CURDET="$got"
	else
		CURST=FAIL
		CURDET="缺 ${missing% }（$got）"
	fi
}

c_failed_units() {
	local out rc=0 n
	out=$("$DC" ssh 'systemctl --failed --no-legend | wc -l' 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" != 0 ]; then
		CURST=FAIL
		CURDET="systemctl rc=$rc"
		return
	fi
	n=$(one_line "$out" | tr -dc '0-9')
	if [ "${n:-x}" = 0 ]; then
		CURST=PASS
		CURDET="systemctl --failed = 0"
	else
		CURST=FAIL
		CURDET="systemctl --failed = ${n:-?} 个单元失败"
	fi
}

c_windows() {
	local out rc=0 body cnt
	out=$("$DC" windows 2>&1) || rc=$?
	diag "$out"
	body=$(printf '%s\n' "$out" | grep -v '^\[lock\]' | grep -v '^[[:space:]]*$')
	if [ "$rc" != 0 ]; then
		CURST=FAIL
		CURDET="windows rc=$rc（$(one_line "$out")）"
		return
	fi
	if [ -z "$body" ]; then
		CURST=SKIP
		CURDET="0 个 toplevel ⇒ SKIP 不判 FAIL：空输出既不能证明「窗口在」，也不能证明「桌面坏了」"
		return
	fi
	cnt=$(printf '%s\n' "$body" | wc -l)
	CURST=PASS
	CURDET="$cnt 个 toplevel: $(printf '%s\n' "$body" | head -3 | tr '\n' ';' | sed 's/;$//')"
}

# frame_dims <png> — 从 PNG 的 IHDR 取 "W H"（不依懒 PIL）。
# 读不到 / 不是 PNG（头八字节不是 89 50 4E 47 0D 0A 1A 0A）/ 不是 IHDR
# ⇒ 输出空（调用方退回横屏旧口径，绝不猜方向）。
frame_dims() {
	local f=$1 sig w h
	[ -f "$f" ] || return 0
	sig=$(od -An -tx1 -j0 -N8 "$f" 2>/dev/null | tr -d ' \n')
	[ "$sig" = "89504e470d0a1a0a" ] || return 0
	w=$(od -An -tu4 --endian=big -j16 -N4 "$f" 2>/dev/null | tr -d ' ')
	h=$(od -An -tu4 --endian=big -j20 -N4 "$f" 2>/dev/null | tr -d ' ')
	[ -n "${w:-}" ] && [ -n "${h:-}" ] && printf '%s %s\n' "$w" "$h"
	return 0
}

c_screenshot() {
	local shot=$LOGDIR/grab.png out rc=0 bytes
	out=$("$DC" grab "$shot" 2>&1) || rc=$?
	diag "$out"
	# grab 失败时目标文件可能根本不存在：`wc -c <"$shot"` 会把 shell 的重定向错误
	# 打到 stderr 上（"没有那个文件或目录"），看起来像脚本挂了 ⇒ 先判存在再量。
	if [ -f "$shot" ]; then bytes=$(wc -c <"$shot"); else bytes=0; fi
	if [ "$rc" = 0 ] && [ "$bytes" -gt "$SHOT_MIN_BYTES" ]; then
		CURST=PASS
		CURDET="grab.png ${bytes} B > $SHOT_MIN_BYTES（只证出帧，不证「桌面正常」）"
	else
		CURST=FAIL
		CURDET="grab rc=$rc bytes=${bytes}（阈值 $SHOT_MIN_BYTES；只证出帧，不证「桌面正常」）"
	fi
}

c_topbar_color() {
	local x y r g b out rc=0 line
	local ax ay ar ag ab aout arc=0 aline
	local w h orient="横屏"
	# 帧方向取自本次 grab.png 的 IHDR（读不到/非 PNG ⇒ 退回横屏旧口径，不猜）
	read -r w h <<<"$(frame_dims "$LOGDIR/grab.png")"
	if [ "$TOPBAR_ORIENT" = auto ] && [ -n "${w:-}" ] && [ -n "${h:-}" ] && [ "$h" -gt "$w" ]; then
		x=$((w / 2))
		ax=$x
		orient="竖屏 ${w}x${h}"
		# TOPBAR_PIXEL_PORTRAIT 的 X 段只作占位，真坐标按帧宽算
		read -r _ _y r g b <<<"$TOPBAR_PIXEL_PORTRAIT"
		y=$_y
		read -r _ _ay ar ag ab <<<"$TOPBAR_PIXEL_PORTRAIT_ALT"
		ay=$_ay
	else
		# TOPBAR_PIXEL / TOPBAR_PIXEL_ALT 都是 "X Y R G B" 五段
		read -r x y r g b <<<"$TOPBAR_PIXEL"
		read -r ax ay ar ag ab <<<"$TOPBAR_PIXEL_ALT"
		[ -n "${w:-}" ] && orient="横屏 ${w}x${h}"
	fi
	out=$("$DC" assert-color "$x" "$y" "$r" "$g" "$b" "$TOPBAR_TOL" 2>&1) || rc=$?
	diag "$out"
	line=$(printf '%s\n' "$out" | grep '^pixel ' | head -1)
	if [ "$rc" = 0 ]; then
		CURST=PASS
		CURDET="($x,$y) 标定 ($r,$g,$b) tol=$TOPBAR_TOL（$orient · 无窗/壁纸态）· ${line:-ok}"
		return
	fi
	# 顶栏背景随 UI 态变：overview/app grid 态透出壁纸，窗口铺满时 phosh 顶栏不透明黑（实测两态）
	aout=$("$DC" assert-color "$ax" "$ay" "$ar" "$ag" "$ab" "$TOPBAR_TOL" 2>&1) || arc=$?
	diag "$aout"
	aline=$(printf '%s\n' "$aout" | grep '^pixel ' | head -1)
	if [ "$arc" = 0 ]; then
		CURST=PASS
		CURDET="($ax,$ay) 标定 ($ar,$ag,$ab) tol=$TOPBAR_TOL（$orient · 有窗口态）· ${aline:-ok}"
		return
	fi
	CURST=FAIL
	CURDET="($x,$y) 既非无窗态 ($r,$g,$b) 也非有窗态 ($ar,$ag,$ab)（tol=$TOPBAR_TOL · $orient）· ${line:-$(one_line "$out")}"
}

c_a11y() {
	local out rc=0 n
	out=$("$DC" a11y-dump --actions-only 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" != 0 ]; then
		CURST=FAIL
		CURDET="a11y-dump rc=$rc（4=无匹配 5=bus 不通 6=无动作）"
		return
	fi
	n=$(printf '%s\n' "$out" | grep -c '^[0-9]\+|phosh|' || true)
	if [ "$n" -ge "$A11Y_MIN_ACTIONS" ]; then
		CURST=PASS
		CURDET="phosh 动作节点 $n 个 ≥ $A11Y_MIN_ACTIONS"
	else
		CURST=FAIL
		CURDET="phosh 动作节点 $n 个 < $A11Y_MIN_ACTIONS（树读到了，但外壳按钮没暴露动作）"
	fi
}

c_audio() {
	local out rc=0 sinks name
	out=$("$DC" ssh "$AS_USER wpctl status 2>&1" 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" != 0 ]; then
		CURST=SKIP
		CURDET="wpctl status rc=$rc（音频不在本脚本职责 ⇒ SKIP）"
		return
	fi
	if printf '%s\n' "$out" | grep -q 'Could not connect to PipeWire'; then
		CURST=SKIP
		CURDET="wpctl 连不上 PipeWire（会话/pipewire 不在？音频不在本脚本职责 ⇒ SKIP）"
		return
	fi
	sinks=$(printf '%s\n' "$out" | awk '/Sinks:/{f=1;next} /Sources:/{f=0} f' | grep -c 'Speaker' || true)
	if [ "$sinks" -ge 1 ]; then
		name=$(printf '%s\n' "$out" | awk '/Sinks:/{f=1;next} /Sources:/{f=0} f' | grep 'Speaker' |
			head -1 | sed 's/^[│ *├└─[:space:]]*//;s/[[:space:]]*$//')
		CURST=PASS
		CURDET="Sink 含 Speaker: $name"
	else
		CURST=SKIP
		CURDET="Sinks 段无名字含 Speaker 的条目（音频不在本脚本职责 ⇒ SKIP，不判 FAIL）"
	fi
}

c_lock_state() {
	local out rc=0 state
	out=$("$DC" lock-state 2>&1) || rc=$?
	diag "$out"
	if [ "$rc" != 0 ]; then
		CURST=FAIL
		CURDET="lock-state rc=$rc"
		return
	fi
	state=$(printf '%s\n' "$out" | sed -n 's/^state=//p' | head -1)
	case "$state" in
	yes | no)
		CURST=PASS
		CURDET="state=$state（原始证据见 $CUR.log）"
		;;
	unknown)
		CURST=SKIP
		CURDET="state=unknown（本机 greeter 态 LockedHint 不可信，见 device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md §2.1.1 ⇒ SKIP）"
		;;
	*)
		CURST=FAIL
		CURDET="state='${state:-<空>}' 不是 yes/no/unknown"
		;;
	esac
}

c_ui_row() {
	local out rc=0 key
	out=$(bash "$ROW_PROBE" --row "$UI_ROW" 2>&1) || rc=$?
	diag "$out"
	key=$(printf '%s\n' "$out" | grep '^page_switch=' | head -1)
	if [ "$rc" = 0 ]; then
		CURST=PASS
		CURDET="--row $UI_ROW ${key:-rc=0}（会开 cc、约 1–2 分钟）"
	else
		CURST=FAIL
		CURDET="--row $UI_ROW rc=$rc ${key:-}"
	fi
}

# --------------------------------------------------------------------------- 计划（--dry-run 与报告共用一份口径）

plan_cmd() { # name -> 将执行的命令（一行）
	case "$1" in
	ssh) echo "$DC wait-ssh $SSH_WAIT" ;;
	session) echo "$DC ssh 'ps -eo comm'" ;;
	failed-units) echo "$DC ssh 'systemctl --failed --no-legend | wc -l'" ;;
	windows) echo "$DC windows" ;;
	screenshot) echo "$DC grab $LOGDIR/grab.png" ;;
	topbar-color) echo "$DC assert-color $TOPBAR_PIXEL $TOPBAR_TOL（失败再试 $TOPBAR_PIXEL_ALT）" ;;
	a11y) echo "$DC a11y-dump --actions-only" ;;
	audio) echo "$DC ssh '<AS_USER> wpctl status'" ;;
	lock-state) echo "$DC lock-state" ;;
	ui-row) echo "$(basename "$ROW_PROBE") --row $UI_ROW" ;;
	esac
}

plan_expect() { # name -> 预期
	case "$1" in
	ssh) echo 'rc=0' ;;
	session) echo 'phoc/phosh/phosh-osk-stevia 各 grep -cx ≥1' ;;
	failed-units) echo '== 0' ;;
	windows) echo 'rc=0 且输出非空；空 ⇒ SKIP' ;;
	screenshot) echo "rc=0 且 PNG > $SHOT_MIN_BYTES B（只证出帧）" ;;
	topbar-color) echo '逐通道 |Δ| ≤ tol' ;;
	a11y) echo "|phosh| 动作节点 ≥ $A11Y_MIN_ACTIONS" ;;
	audio) echo 'Sinks 段含 Speaker；否/连不上 ⇒ SKIP' ;;
	lock-state) echo 'state=yes/no ⇒ PASS；unknown ⇒ SKIP' ;;
	ui-row) echo 'rc=0（会开 cc、约 1–2 分钟）' ;;
	esac
}

run_dry() {
	echo "# device-regression --dry-run：只打印将执行的命令，不连设备、不建日志目录"
	echo "# 日志目录（真跑时）：$LOGDIR"
	local name
	for name in "$@"; do
		printf '[dry-run] %-14s %-58s # 预期 %s\n' "$name" "$(plan_cmd "$name")" "$(plan_expect "$name")"
	done
	echo "== dry-run：$# 项将执行；退码 0=全 PASS（允许 SKIP）/1=任一 FAIL/3=设备不可达 =="
	return 0
}

# --------------------------------------------------------------------------- 主流程

run_all() {
	mkdir -p "$LOGDIR"
	local i j name fn
	local -a list=("$@")
	for i in "${!list[@]}"; do
		name=${list[$i]}
		CUR=$name
		LOG=$LOGDIR/$name.log
		: >"$LOG"
		fn="c_${name//-/_}"
		CURST=""
		CURDET=""
		"$fn"
		diag "--> [$CURST] $CURDET"
		record "$name" "$CURST" "$CURDET"
		if [ "$name" = ssh ] && [ "$CURST" = FAIL ]; then
			# 设备不可达：后面每一项都必然败在同一原因上，跑下去只会刷噪声
			for ((j = i + 1; j < ${#list[@]}; j++)); do
				record "${list[$j]}" SKIP "未跑（设备不可达：第 1 项 ssh FAIL ⇒ 直接停）"
			done
			return 3
		fi
	done
	if [ "$NFAIL" -gt 0 ]; then return 1; fi
	return 0
}

for a in "$@"; do
	case "$a" in
	--quick) ;;
	--ui) WITH_UI=1 ;;
	--json) JSON=1 ;;
	--dry-run) DRY=1 ;;
	--selftest) SELFTEST_MODE=1 ;;
	-h | --help) usage; exit 0 ;;
	*) die_usage "未知参数 '$a'" ;;
	esac
done

if [ "$SELFTEST_MODE" = 1 ]; then
	[ -f "$SELFTEST" ] || { echo "device-regression: 缺 $SELFTEST" >&2; exit 2; }
	DEVICE_REGRESSION_MAIN=$SELF exec bash "$SELFTEST"
fi

[ -x "$DC" ] || die_usage "找不到可执行的 device-ctl：$DC"

# 两个清单都是本脚本内的固定名字串，按空白拆成数组
SELSTR=$QUICK_LIST
[ "$WITH_UI" = 1 ] && SELSTR="$SELSTR $UI_LIST"
read -ra SEL <<<"$SELSTR"

if [ "$DRY" = 1 ]; then
	run_dry "${SEL[@]}"
	exit 0
fi

rc=0
run_all "${SEL[@]}" || rc=$?

# 第 10 项不开时也占一行 SKIP：让「这条命令覆盖了什么」在输出里看得见，而不是静默缺一项
if [ "$WITH_UI" = 0 ] && [ "$rc" != 3 ]; then
	CUR=ui-row
	LOG=$LOGDIR/ui-row.log
	printf '%s\n' '未跑：--ui 才跑（会开 cc、约 1–2 分钟；判据 = phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --row 蓝牙 的 rc）' >"$LOG"
	record ui-row SKIP "未跑（--ui 才跑；会开 cc、约 1–2 分钟）"
fi

if [ "$JSON" = 1 ]; then
	print_json "$rc"
else
	echo "== $NPASS PASS / $NFAIL FAIL / $NSKIP SKIP =="
	echo "日志：$LOGDIR/（每项一个文件；截图 grab.png）"
	case "$rc" in
	0) echo "结论：全 PASS（SKIP 不影响退码）" ;;
	1) echo "结论：有 FAIL —— 先看对应 .log；screenshot/topbar-color 的 FAIL 先排「屏熄/换 UI 态/换壁纸」，不等于桌面坏" ;;
	3) echo "结论：设备不可达（第 1 项 FAIL ⇒ 未跑后续）" ;;
	esac
fi
exit "$rc"
