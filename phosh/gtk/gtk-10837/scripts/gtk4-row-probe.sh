#!/bin/bash
# gtk4-row-probe.sh — 机器判据：用「真指针点击」或「键盘导航 + Enter」激活 gnome-control-center
# 侧栏 GtkListBox 行，并按像素判定右侧页面是否真的切换了。
#
# 背景（PITFALLS #799）：`uinput-touch`（触摸）能点按钮却激活不了列表行；本机再实测两条：
#   * `ydotool click 0x00` **不发任何按键事件**（libinput debug-events 无 POINTER_BUTTON，rc 仍 0）；
#   * `ydotool mousemove --absolute -x/-y` 等价于**相对移动**（虚拟 uinput 设备 EV=7，无 EV_ABS）。
# ⇒ 只有 ①自建 uinput 指针的 BTN_LEFT 点击、②`wtype` 键盘 + Enter 两条路能真正激活行
# （各 5/5 实测）。证据与命令见 device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md。
#
# 用法
#   phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --row 声音                   # 指针路线（默认）
#   phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --row 声音 --route keyboard   # 键盘路线：↓ 到该行 + Enter
#   phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --row-y 771                   # 直接给 grim 像素行（指针路线兜底）
#   phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --list-rows                   # 只打印行名顺序（离线，不连设备）
#   phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh --build-only --out DIR        # 仅主机交叉编译，不获取设备锁
#
# 输出：stdout = `KEY=VALUE` 行（page_switch=ok|fail / page_mae=… / bands=… / shots=…）；
#       退出码 0 = 切页成功，1 = 失败，2 = 用法错，3 = 前置条件不满足或无法判定。
#
# 前置条件（脚本自检，不满足即 rc=3，不盲点）：
#   * 设备上有 gnome-control-center 的 toplevel（`wlrctl toplevel list` 含 org.gnome.Settings）；
#   * 合成器能出帧且**屏幕未 dim**（侧栏行底色 46,46,50 / 选中 67,67,71；dim 时 40/62，
#     §wake 先注入输入叫醒再复核）。
#
# 副作用：会真的切 cc 的设置页（不改任何设置值）。宿主用 aarch64-linux-musl 交叉编译指针工具，
# 经 device-ctl put 校验并放到设备 /tmp 独立目录，用后清理；不动 gsettings / 服务 / 包。
#
# 行序口径：cc 48.4 + zh_CN 主视图侧栏从上到下的 ROWS（不含分隔线）。指针路线要求侧栏已在顶部。
# 从左上角按 +40 相对位移扫描，按 hover 栅格记录每个可见行及其步号，不假设相对位移增益恒定。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. "$ROOT/device/scripts/lib-ssh.sh"

DEV_TIMEOUT=${DEV_TIMEOUT:-400}
LOCK_WAIT=${LOCK_WAIT:-900}
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/gtk4-row-probe}
DEV_UID=${DEV_UID:-1001}
MAE_THRESHOLD=${MAE_THRESHOLD:-0.003}

ROUTE=pointer
ROW_NAME=""
ROW_Y=""
REPEAT=1
LIST_ROWS=0
BUILD_ONLY=0
OUTDIR=""

# 行名顺序 = cc 48.4 + zh_CN 侧栏从上到下（键盘路线按这个顺序数 ↓ 次数）
ROWS="Wi-Fi 网络 蓝牙 显示器 声音 电源 多任务 外观 应用 通知 搜索 在线账号 共享 健康 鼠标和触摸板 键盘 色彩管理 打印机 无障碍 隐私与安全 系统"

usage() { sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
	case "$1" in
	--row) ROW_NAME=${2:?--row needs a value}; shift ;;
	--row-y) ROW_Y=${2:?--row-y needs a value}; shift ;;
	--route) ROUTE=${2:?--route needs a value}; shift ;;
	--repeat) REPEAT=${2:?--repeat needs a value}; shift ;;
	--list-rows) LIST_ROWS=1 ;;
	--build-only) BUILD_ONLY=1 ;;
	--out) OUTDIR=${2:?--out needs a value}; shift ;;
	-h | --help) usage; exit 0 ;;
	*) echo "gtk4-row-probe: 未知参数 $1" >&2; exit 2 ;;
	esac
	shift
done

if [ "$LIST_ROWS" = 1 ]; then
	i=0
	for n in $ROWS; do
		printf '%s\tindex=%s\n' "$n" "$i"
		i=$((i + 1))
	done
	exit 0
fi

case "$ROUTE" in pointer | keyboard) ;; *) echo "gtk4-row-probe: --route 只支持 pointer|keyboard" >&2; exit 2 ;; esac
case "$REPEAT" in '' | 0* | *[!0-9]*) echo "gtk4-row-probe: --repeat 必须是正整数" >&2; exit 2 ;; esac

ROW_INDEX=""
if [ -n "$ROW_NAME" ]; then
	i=0
	for n in $ROWS; do
		if [ "$n" = "$ROW_NAME" ]; then
			ROW_INDEX=$i
			break
		fi
		i=$((i + 1))
	done
	if [ -z "$ROW_INDEX" ]; then
		echo "gtk4-row-probe: 行名 '$ROW_NAME' 不在表里（现表：$ROWS）" >&2
		exit 2
	fi
fi
if [ -z "$ROW_INDEX" ] && [ "$ROUTE" = keyboard ]; then
	echo "gtk4-row-probe: 键盘路线必须给 --row NAME（要知道 ↓ 几次）" >&2
	exit 2
fi
if [ "$BUILD_ONLY" = 0 ] && [ -z "$ROW_INDEX" ] && [ -z "$ROW_Y" ]; then
	echo "gtk4-row-probe: 需要 --row NAME 或 --row-y PX" >&2
	exit 2
fi
if [ -n "$ROW_Y" ]; then
	case "$ROW_Y" in *[!0-9]*) echo "gtk4-row-probe: --row-y 必须是整数像素" >&2; exit 2 ;; esac
fi
ROW_INDEX=${ROW_INDEX:-0}
# 2026-11-30 父代理复核修正①：判据区域原来只有标题带 x=1000..3000,y=200..400（grim px），
# 实测该带**不含页面标题**（标题在 y≈152..197），导致「真的切页了」被判 FAIL（假阴性：
# 显示器→蓝牙、→声音 两次真切换都报 fail）。改为整个内容区，可用 CROP 覆盖。
CROP=${CROP:-1550,120,3000,1850}
# 修正②：若目标页**本来就是当前页**，切页前后像素相同 ⇒ 假 FAIL。所以先点一个与目标不同的行
# 做「预热」，保证 t*-focus 与目标页不同；PRIME_INDEX 置空即关闭预热（调试用）。
if [ -z "${PRIME_INDEX+x}" ]; then
	case "$ROW_INDEX" in
		''|*[!0-9]*) PRIME_INDEX="" ;;
		0) PRIME_INDEX=1 ;;
		*) PRIME_INDEX=0 ;;
	esac
fi
ROW_Y=${ROW_Y:--}
[[ $DEV_UID =~ ^[1-9][0-9]*$ && $PRIME_INDEX =~ ^[0-9]*$ ]] || exit 2

OUTDIR=${OUTDIR:-$OUT_ROOT/$(date +%Y%m%d-%H%M%S)}
mkdir -p "$OUTDIR" || exit 2

# Build on the host before acquiring any lock. Never reuse a stale executable.
MUSL_CC="$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc"
cat >"$OUTDIR/uiclick.c" <<'EOC' || exit 6
/* gtk4-row-uiclick: 最小 uinput 指针，只发一次 BTN_LEFT press/release。
 * 为什么不用 ydotool click：本机 ydotool 1.0.4 的 click 不发任何 POINTER_BUTTON 事件
 * （libinput debug-events 实测），rc 仍是 0 ⇒ 静默假阴性。 */
#include <linux/uinput.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#include <stdio.h>
#include <sys/ioctl.h>
static void emit(int fd, int type, int code, int val) {
	struct input_event ev; memset(&ev, 0, sizeof ev);
	ev.type = type; ev.code = code; ev.value = val;
	if (write(fd, &ev, sizeof ev) < 0) perror("write");
}
int main(void) {
	int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0) { perror("open /dev/uinput"); return 1; }
	ioctl(fd, UI_SET_EVBIT, EV_KEY); ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
	ioctl(fd, UI_SET_EVBIT, EV_REL); ioctl(fd, UI_SET_RELBIT, REL_X); ioctl(fd, UI_SET_RELBIT, REL_Y);
	struct uinput_setup us; memset(&us, 0, sizeof us);
	us.id.bustype = BUS_USB; us.id.vendor = 0x1234; us.id.product = 0x5678;
	snprintf(us.name, sizeof us.name, "elden-virtual-pointer");
	ioctl(fd, UI_DEV_SETUP, &us);
	if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); return 1; }
	usleep(600000);                 /* 给 libinput/phoc 认设备的时间（同 uinput-touch 做法） */
	emit(fd, EV_KEY, BTN_LEFT, 1); emit(fd, EV_SYN, SYN_REPORT, 0);
	usleep(80000);
	emit(fd, EV_KEY, BTN_LEFT, 0); emit(fd, EV_SYN, SYN_REPORT, 0);
	usleep(200000);
	ioctl(fd, UI_DEV_DESTROY); close(fd);
	return 0;
}
EOC
"$MUSL_CC" -O2 -static -no-pie -Wall -Wextra -Werror -o "$OUTDIR/uiclick" "$OUTDIR/uiclick.c" || exit 6
LC_ALL=C readelf -hW "$OUTDIR/uiclick" | grep -E 'Machine: +AArch64$' >/dev/null || exit 6
headers=$(LC_ALL=C readelf -lW "$OUTDIR/uiclick") || exit 6
[[ $headers != *INTERP* && $headers != *DYNAMIC* ]] || exit 6
sha256sum "$OUTDIR/uiclick" >"$OUTDIR/uiclick.sha256" || exit 6

# The script and executable are root-owned; only the per-run shots directory
# is writable by the graphical session.
cat >"$OUTDIR/dev.sh" <<'EOS' || exit 6
#!/bin/sh
# 设备侧：gtk4-row-probe-dev.sh ROUTE ROW_INDEX ROW_Y TAG PREFIX
# 打印 KEY=VALUE；0=执行完（切页与否由宿主按像素判）1=定位失败 3=前置条件不满足
set -u
ROUTE=$1; IDX=$2; TY=$3; TAG=$4; PRE=$5
AU="setpriv --reuid=@UID@ --regid=@UID@ --init-groups env HOME=/run/user/@UID@ \
XDG_RUNTIME_DIR=/run/user/@UID@ WAYLAND_DISPLAY=wayland-0 \
DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/@UID@/bus \
YDOTOOL_SOCKET=/run/user/@UID@/.ydotool_socket"
BIN="${0%/*}/uiclick"
SHOTS="${0%/*}/shots"
move_ptr() {
	$AU ydotool mousemove -- "$1" "$2" || { echo "pointer=fail:move tag=$TAG dx=$1 dy=$2"; exit 1; }
}
shot() {
	_t=0
	while [ $_t -lt 10 ]; do
		if $AU grim "$1" 2>/dev/null && [ -s "$1" ]; then return 0; fi
		echo "frame_retry=$_t tag=$TAG dx=6 dy=6"
		move_ptr 6 6; _t=$((_t+1)); sleep 1
	done
	return 1
}
# AU contains only fixed options and validated numeric UIDs; split it into arguments.
# shellcheck disable=SC2086
keyonce() { timeout 6 $AU wtype -k "$1" 2>/dev/null; }
col() { convert "$1" -format "%[pixel:p{600,$2}]" info: ; }
# idle dim 的来源：ydotool 的相对移动不重置 phosh idle，而 wtype/uinput 点击会。
# 长扫描期间每帧前发一次 shift 按放（无 UI 副作用）保屏不 dim。
# shellcheck disable=SC2086
keep_awake() { timeout 6 $AU wtype -M shift -m shift 2>/dev/null; }
# 未 dim 时侧栏行底色：普通 46,46,50；选中 67,67,71；hover 61,61,64；选中+hover 73,73,77
ishover() { case "$1" in *"(61,61,64"*|*"(73,73,77"*) return 0 ;; esac; return 1; }
isbright() { case "$1" in *"(46,46,50"*|*"(67,67,71"*|*"(61,61,64"*|*"(73,73,77"*) return 0 ;; esac; return 1; }

$AU wlrctl toplevel list 2>/dev/null | grep -q "org.gnome.Settings" || { echo "preflight=fail:no_cc_window"; exit 3; }

# --- wake：先叫醒屏幕（wtype shift 会重置 phosh idle，ydotool 相对移动不会），
# 若仍是锁屏（画面无亮色侧栏），注入 Space 解锁（本机会话无密码）后再复核两处行底色
w=0; awake=0
while [ $w -lt 6 ]; do
	keep_awake || { echo "preflight=fail:wtype"; exit 3; }
	sleep 0.8
	shot "$SHOTS/wake.png" || { echo "preflight=fail:no_frame"; exit 3; }
	c1=$(col "$SHOTS/wake.png" 630); c2=$(col "$SHOTS/wake.png" 1503)
	echo "wake=$TAG try=$w c630=$c1 c1503=$c2"
	if isbright "$c1" && isbright "$c2"; then awake=1; break; fi
	# 只在锁屏（白字黑底，实测灰度均值≈0.007）时按 Space；已解锁但暗屏的侧栏还有 40/62 基色，
	# 避免在已解锁画面把 Space 注进设置搜索框。
	m=$(convert "$SHOTS/wake.png" -colorspace Gray -format "%[fx:mean]" info: 2>/dev/null)
	echo "wake=$TAG try=$w mean=${m:-unknown}"
	if [ -n "$m" ] && awk -v m="$m" 'BEGIN{exit !(m < 0.03)}'; then
		$AU ydotool key 57:1 57:0 2>/dev/null || { echo "preflight=fail:space"; exit 3; }
		sleep 1.2
		shot "$SHOTS/wake.png" || { echo "preflight=fail:no_frame"; exit 3; }
		c1=$(col "$SHOTS/wake.png" 630); c2=$(col "$SHOTS/wake.png" 1503)
		echo "wake=$TAG try=$w after_space=1 c630=$c1 c1503=$c2"
		if isbright "$c1" && isbright "$c2"; then awake=1; break; fi
	fi
	w=$((w+1))
done
[ $awake = 1 ] || { echo "preflight=fail:locked_or_dim"; exit 3; }

home_ptr() {
	move_ptr -8000 -8000; sleep 0.45
	move_ptr 20 0; sleep 0.25
}

# 侧栏行检测：不假设指针位置，改在**固定竖直采样栅格**上找 hover。
# 理由（实测）：ydotool 相对移动的放大倍数不是常数（单次 510 px 与 26×20 px 落点不同），
# 所以「扫到某 y 就采样该 y」会漏；采栅格只关心「哪一行被 hover 到」。
GRID="120 250 380 510 640 770 900 1030 1160 1290 1420 1550 1680 1810"
grid_hover_y() { # $1=frame -> 打印被 hover 的栅格点 y（可能空）
	for y in $GRID; do
		color=$(col "$1" "$y") || return 1
		ishover "$color" && { echo "$y"; return 0; }
	done
	return 0  # 空栅格不是取色失败
}

# 按 y、k 排序后取每行第一次命中的步号。不能只排序 y，否则回放会走错步数。
scan_rows() {
	home_ptr
	hits=""; k=0
	while [ $k -lt 34 ]; do
		keep_awake
		shot "$SHOTS/sv.png" || return 1
		hy=$(grid_hover_y "$SHOTS/sv.png") || return 1
		echo "scan=$TAG k=$k hovered_y=${hy:-none}"
		[ -z "$hy" ] || hits="$hits $hy:$k"
		move_ptr 0 40; sleep 0.18
		k=$((k+1))
	done
	ROW_PAIRS=""; ROW_CENTERS=""; last=-100
	for pair in $(printf '%s\n' "$hits" | tr ' ' '\n' | sort -t: -k1,1n -k2,2n); do
		y=${pair%:*}
		[ $((y - last)) -ge 80 ] || continue
		ROW_PAIRS="$ROW_PAIRS $pair"
		ROW_CENTERS="$ROW_CENTERS $y"
		last=$y
	done
	echo "row_centers=$ROW_CENTERS"
}

nth_row() { # $1=从 0 起的可见行序号
	i=0
	for pair in $ROW_PAIRS; do
		if [ "$i" = "$1" ]; then
			TY_ROW=${pair%:*}
			TK_ROW=${pair#*:}
			return 0
		fi
		i=$((i+1))
	done
	return 1
}

# 从左上角重放 K 档，实际落点由随后采样确认。
goto_row() {
	home_ptr
	j=0
	while [ $j -lt "$1" ]; do
		move_ptr 0 40; sleep 0.18; j=$((j+1))
	done
}

# --- 目标动作。注意：**点击之后再挪指针在本机不可靠**（点击工具销毁 uinput 设备后实测指针不动），
#     所以指针路线必须「先扫行、再定位、最后才点」；键盘路线把唯一的点击放在最前只为拿列表焦点。
case "$ROUTE" in
keyboard)
	scan_rows || { echo "focus=fail:scan"; exit 3; }
	nth_row 0 || { echo "focus=fail:no_row"; exit 3; }
	goto_row "$TK_ROW"
	keep_awake
	shot "$SHOTS/sv.png" || exit 3
	hy=$(grid_hover_y "$SHOTS/sv.png") || { echo "focus=fail:sample"; exit 3; }
	[ "$hy" = "$TY_ROW" ] || { echo "focus=fail:want=$TY_ROW got=${hy:-none}"; exit 3; }
	echo "focus_row_y=$TY_ROW focus_k=$TK_ROW"
	$AU "$BIN" >/dev/null 2>&1 || exit 1
	sleep 1.2
	i=0; while [ $i -lt 30 ]; do keyonce Up; i=$((i+1)); done
	sleep 0.8
	i=0; while [ $i -lt "$IDX" ]; do keyonce Down; i=$((i+1)); done
	sleep 0.6
	keep_awake
	shot "$PRE-focus.png" || exit 1
	echo "keyboard_index=$IDX servo_steps=0"
	keyonce Return || exit 1
	;;
pointer)
	if [ "$TY" != "-" ]; then
		TY_ROW=$TY
	else
		scan_rows || { echo "target=fail:scan"; exit 1; }
		nth_row "$IDX" || { echo "target=fail:row_index_out_of_range:idx=$IDX rows=[$ROW_CENTERS]"; exit 1; }
		goto_row "$TK_ROW"
	fi
	# 行间空白沿上次纠偏方向走。若一律向下，向上跨空白会在下方行和空白间往返。
	# 最多移动 40 次，每次移动后都要重新取样，含最后一步。
	corr=0; dy=40
	while :; do
		keep_awake
		shot "$SHOTS/sv.png" || exit 1
		hy=$(grid_hover_y "$SHOTS/sv.png") || { echo "target=fail:sample"; exit 1; }
		if [ -n "$hy" ]; then
			err=$((TY_ROW - hy))
			if [ "$err" -gt 80 ]; then dy=40
			elif [ "$err" -lt -80 ]; then dy=-40
			else dy=0
			fi
		fi
		[ "$corr" -lt 40 ] || dy=0
		echo "servo=$TAG step=$corr target_y=$TY_ROW hovered_y=${hy:-none} move_y=$dy"
		[ "$dy" != 0 ] || break
		move_ptr 0 "$dy"
		sleep 0.2; corr=$((corr+1))
	done
	echo "servo_steps=${TK_ROW:-manual} target_y=$TY_ROW hovered_y=${hy:-none} corrections=$corr"
	[ -n "$hy" ] || { echo "target=fail:no_hover"; exit 1; }
	err=$((TY_ROW - hy)); [ "$err" -lt 0 ] && err=$((-err))
	[ "$err" -le 80 ] || { echo "target=fail:wrong_row:want=$TY_ROW got=$hy"; exit 1; }
	cp -f "$SHOTS/sv.png" "$PRE-focus.png" || exit 1
	$AU "$BIN" >/dev/null 2>&1 || exit 1
	;;
esac
sleep 2.0
shot "$PRE-after.png" || exit 1
[ "$TY" != "-" ] && echo "row_color_after=$(col "$PRE-after.png" "$TY")"
exit 0
EOS

sed -i "s|@UID@|$DEV_UID|g" "$OUTDIR/dev.sh" || exit 6
sh -n "$OUTDIR/dev.sh" || exit 6
if [ "$BUILD_ONLY" = 1 ]; then
	printf 'host_build=ok arch=AArch64 static=yes out=%s\n' "$OUTDIR"
	exit 0
fi
export TAB OUTDIR ROUTE ROW_INDEX ROW_Y REPEAT LOCK_WAIT DEV_TIMEOUT PRIME_INDEX CROP DEV_UID

INNER=$(cat <<'EI'
set -u
{
	printf 'route=%s row_index=%s row_y=%s\n' "$ROUTE" "$ROW_INDEX" "$ROW_Y"
	ctl=device/scripts/device-ctl
	remote=$("$ctl" ssh 'mktemp -d /tmp/gtk4-row.XXXXXXXXXX') || exit 7
	[[ $remote =~ ^/tmp/gtk4-row[.][[:alnum:]]{10}$ ]] || exit 7
	cleanup() {
		local rc=$?
		"$ctl" ssh "rm -rf -- $remote" || { (( rc )) || rc=7; }
		exit "$rc"
	}
	trap 'cleanup >>"$OUTDIR/device.log" 2>>"$OUTDIR/device.err"' EXIT
	trap 'exit 143' TERM HUP INT
	DEV_SH=$remote/dev.sh
	"$ctl" put "$OUTDIR/uiclick" "$remote/uiclick" --mode 755 || exit 5
	"$ctl" put "$OUTDIR/dev.sh" "$DEV_SH" --mode 600 || exit 5
	"$ctl" ssh "chmod 711 $remote && install -d -m 700 -o $DEV_UID $remote/shots" || exit 7
	# 预热：先切到另一个行，保证基线页 ≠ 目标页（父代理修正②）
	# 保留预热输出与真实退出码，失败原因（preflight=fail:*）不再被丢弃。
	if [ -n "${PRIME_INDEX:-}" ]; then
		prime_rc=0
		S_TIMEOUT="$DEV_TIMEOUT" "$ctl" ssh \
			"sh $DEV_SH $ROUTE $PRIME_INDEX - prime $remote/shots/prime" || prime_rc=$?
		printf 'prime_index=%s prime_rc=%s\n' "$PRIME_INDEX" "$prime_rc"
		[ "$prime_rc" = 0 ] || exit "$prime_rc"
	fi
	i=1
	while [ "$i" -le "$REPEAT" ]; do
		S_TIMEOUT="$DEV_TIMEOUT" "$ctl" ssh \
			"sh $DEV_SH $ROUTE $ROW_INDEX $ROW_Y t$i $remote/shots/t$i"
		rc=$?
		printf 'run=%s dev_rc=%s\n' "$i" "$rc"
		# A positioning failure has no focus/after pair. Keep its rc, not scp's.
		[ "$rc" = 0 ] || exit "$rc"
		for f in focus after; do
			timeout -k 5 90 "$ctl" get "$remote/shots/t$i-$f.png" "$OUTDIR/t$i-$f.png" || exit 7
		done
		i=$((i + 1))
	done
	exit 0
} > "$OUTDIR/device.log" 2>>"$OUTDIR/device.err"
EI
)

# A lock timeout before INNER starts must not report a previous run's device codes.
: >"$OUTDIR/device.log" || exit 7
: >"$OUTDIR/device.err" || exit 7
timeout -k 5 "$LOCK_WAIT" bash device/scripts/device-lock.sh bash -c "$INNER" >"$OUTDIR/lock.log" 2>&1
lock_rc=$?
dev_rc=$(grep -o 'dev_rc=[0-9]*' "$OUTDIR/device.log" 2>/dev/null | tail -1 | cut -d= -f2)
prime_rc=$(grep -o 'prime_rc=[0-9]*' "$OUTDIR/device.log" 2>/dev/null | tail -1 | cut -d= -f2)

# 判据：内容区（CROP，默认 grim px x=1550..3000, y=120..1850）平均绝对差 > MAE_THRESHOLD（归一化 0..1）。
#   2026-11-30 修正：原标题带 y=200..400 不含标题 ⇒ 真切换被判 fail（假阴性）；见文件头用法。
#   标定：同页 = 0.000（逐字节相同）；不同页 = 0.016（健康↔键盘）~0.113（色彩管理↔打印机）。
mae_of() {
	python3 - "$1" "$2" <<'PY'
import os
import sys
from PIL import Image, ImageChops
box = tuple(int(x) for x in os.environ.get("CROP", "1550,120,3000,1850").split(","))
a = Image.open(sys.argv[1]).convert("RGB").crop(box)
b = Image.open(sys.argv[2]).convert("RGB").crop(box)
h = ImageChops.difference(a, b).convert("L").histogram()
print("%.5f" % (sum(i * n for i, n in enumerate(h)) / sum(h) / 255.0))
PY
}

verdict=ok
if [ "$lock_rc" != 0 ] || [ "$dev_rc" != 0 ] || [ "${prime_rc:-0}" != 0 ]; then
	grep -E '^(servo_steps=|target=fail:|focus=fail:|pointer=fail:|preflight=fail:)' "$OUTDIR/device.log" 2>/dev/null | tail -3 >&2
	printf 'page_switch=fail lock_rc=%s dev_rc=%s prime_rc=%s\n' "$lock_rc" "${dev_rc:-missing}" "${prime_rc:-none}" >&2
	exit 1
fi
i=1
while [ "$i" -le "$REPEAT" ]; do
	a=$OUTDIR/t$i-focus.png
	b=$OUTDIR/t$i-after.png
	if [ -s "$a" ] && [ -s "$b" ]; then
		if m=$(mae_of "$a" "$b" 2>/dev/null) && [ -n "$m" ]; then
			printf 't%s page_mae=%s\n' "$i" "$m"
			awk -v m="$m" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m > t) }' || verdict=fail
		else
			echo "gtk4-row-probe: 宿主算不出像素差（缺 python3-pil）" >&2
			verdict=unknown
			break
		fi
	else
		printf 't%s page_mae=missing（截图没取回，看 device.err）\n' "$i"
		verdict=fail
	fi
	i=$((i + 1))
done

grep -vE '^shot_fail|^key_fail' "$OUTDIR/device.log" 2>/dev/null | sed 's/^/dev: /'
printf 'route=%s row=%s repeat=%s page_switch=%s\n' "$ROUTE" "${ROW_NAME:-y=$ROW_Y}" "$REPEAT" "$verdict"
printf 'shots=%s\n' "$OUTDIR"
echo "[gtk4-row-probe] out=$OUTDIR lock_rc=$lock_rc dev_rc=${dev_rc:-missing} prime_rc=${prime_rc:-none} verdict=$verdict" >&2
case "$verdict" in
ok) exit 0 ;;
unknown) exit 3 ;;
*) exit 1 ;;
esac
