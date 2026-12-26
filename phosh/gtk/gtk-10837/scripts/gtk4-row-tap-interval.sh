#!/bin/bash
# gtk4-row-tap-interval.sh — 机器判据：在 gnome-control-center 侧栏上以固定间隔连点两行 A→B，
# 判定第二下点击是否被**丢弃**（"点太快只高亮、界面不切换"，TASKS/next/T76.md ③）。
#
# 判据（三态，逐次给）
#   page=ok_b     后帧 == 【单独点 B 一次】的后帧   ⇒ 第二下点击被接受，页面切到 B
#   page=ok_a     后帧 == 【单独点 A 一次】的后帧   ⇒ 第二下点击被丢弃，页面停在 A
#   page=neither  两个参照帧都不匹配               ⇒ 落点/状态异常，本帧不可判别
#   MAE = 内容区（CROP，默认 grim px 1550,120,3000,1850）归一化平均绝对差；阈值 MAE_THRESHOLD=0.003。
#   参照帧口径：ref_a = 点 A 后把指针移到 B **不点**（= ok_a 时应有的画面：A 选中、B hover）；
#              ref_b = 再点 B（指针停在 B，B 选中+hover）；ref_w = 预热行 W 的页（判每次试验的起始状态）。
#
# 用法
#   phosh/gtk/gtk-10837/scripts/gtk4-row-tap-interval.sh --row-a 显示器 --row-b 声音 --interval-ms 100 --repeat 5
#   （A/B 必须是当前侧栏**可见**的行；不在可见范围 ⇒ rc=3，不盲点）
#   phosh/gtk/gtk-10837/scripts/gtk4-row-tap-interval.sh … --control-drag   # 阳性对照：第二下改成"按下→移动 >8 px→抬起"
#                                                       # （按 GTK 拖动阈值应被丢弃）；多打一行 control_page=
#
# 输出（stdout = KEY=VALUE）
#   interval_ms= page= mae_a= mae_b= runs= ok_b= ok_a= neither= shots=  ← 聚合；repeat=1 时 mae_*= 就是该次的值
#   t<i>_page= t<i>_mae_a= t<i>_mae_b= t<i>_actual_ms= t<i>_pre_mae_w=   ← 逐次
#   退出码 0 = 每次都在 B，1 = 有任一次不在 B（停 A / neither / 混合，逐次见 t<i>_page），
#          2 = 用法错，3 = 前置条件不满足或参照帧不可判别（不盲点）。
#
# 为什么用自建 uinput **绝对**指针（不用 ydotool）
#   * `ydotool click 0x00` 在本机不发任何 POINTER_BUTTON（静默空操作，rc 仍 0）；
#   * `ydotool mousemove --absolute` 实为**相对**移动（虚拟设备 EV=7 无 EV_ABS），且相对位移的
#     放大倍数在 0.49~0.64 之间漂移 ⇒ 无法给出确定的落点，也就无法把两下点击的间隔做准。
#   自建 uinput 设备（仿 usb-tablet：EV_ABS ABS_X/ABS_Y + BTN_LEFT）在本机是**确定性绝对定位**
#   （同一 abs 值重复落同一行带），所以：落点可复现、两下点击的间隔 = 程序里的 usleep。
#   连点时序（设备侧 C）：移 A → 按下/抬起 A → **先抬起再移动** → 移 B → 等到 interval → 按下/抬起 B。
#   先抬后移是关键：若抬起时指针已经移走，GTK 看到的是"拖动"（>8 px）而不是点击。
#   证据与机制（press 只记 active_row、release 才 select+activate、8 px 拖动阈值）见
#   device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md 与 device/archive/20261219-reports-old/gtk4-row-tap-interval-20261130.md。
#
# 前置（脚本自检，不满足即 rc=3）：设备解锁、cc（gnome-control-center）有 toplevel、屏幕未 dim。
#   若 cc 不在，脚本按报告 §2.2 配方自己起一个，并在**收尾只杀自己起的那个**。
#
# 安全：只点 cc 侧栏行（固定 x = 侧栏列），不碰开关/按钮/下拉；不改 gsettings / 服务 / 包；
#   收尾清掉设备 /tmp 里本脚本的文件与它起的 cc。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
cd "$ROOT" || exit 2
# shellcheck source=/dev/null
. "$ROOT/device/scripts/lib-ssh.sh"

TAB=${TAB:-root@192.168.7.1}
DEV_TIMEOUT=${DEV_TIMEOUT:-900}
LOCK_WAIT=${LOCK_WAIT:-1800}
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/gtk4-row-tap-interval}
DEV_UID=${DEV_UID:-1001}
MAE_THRESHOLD=${MAE_THRESHOLD:-0.003}
CROP=${CROP:-1550,120,3000,1850}
# 后帧等待：cc 每次激活都同步重建面板（shell/cc-panel-loader.c 无实例缓存），要等它画完。
SETTLE_AFTER=${SETTLE_AFTER:-2.5}
# 侧栏列（grim px）——只在这里落点/点击，避免碰到内容区的开关。
SIDEBAR_X=${SIDEBAR_X:-600}
ABS_X=${ABS_X:-6467}          # 上面这一列的绝对指针坐标（0..32767 / 屏宽，实测 6467 落在该列）

# 行序口径 = cc 48.4 + zh_CN 主视图侧栏从上到下（与 gtk4-row-probe.sh 同一张表，仅用于把行名
# 映射到"从上数第几个可见行"，不用于任何静态 y 坐标——侧栏会增删行）。
ROWS="Wi-Fi 网络 蓝牙 显示器 声音 电源 多任务 外观 应用 通知 搜索 在线账号 共享 健康 鼠标和触摸板 键盘 色彩管理 打印机 无障碍 隐私与安全 系统"

ROW_A=""
ROW_B=""
INTERVAL_MS=""
REPEAT=1
CONTROL_DRAG=0
OUTDIR=""

usage() { sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
	case "$1" in
	--row-a) ROW_A=${2:?--row-a needs a value}; shift ;;
	--row-b) ROW_B=${2:?--row-b needs a value}; shift ;;
	--interval-ms) INTERVAL_MS=${2:?--interval-ms needs a value}; shift ;;
	--repeat) REPEAT=${2:?--repeat needs a value}; shift ;;
	--control-drag) CONTROL_DRAG=1 ;;
	--out) OUTDIR=${2:?--out needs a value}; shift ;;
	-h | --help) usage; exit 0 ;;
	*) echo "gtk4-row-tap-interval: 未知参数 $1" >&2; exit 2 ;;
	esac
	shift
done

if [ -z "$ROW_A" ] || [ -z "$ROW_B" ] || [ -z "$INTERVAL_MS" ]; then
	echo "gtk4-row-tap-interval: 需要 --row-a NAME --row-b NAME --interval-ms N" >&2
	exit 2
fi
idxa=""
idxb=""
i=0
for n in $ROWS; do
	[ "$n" = "$ROW_A" ] && idxa=$i
	[ "$n" = "$ROW_B" ] && idxb=$i
	i=$((i + 1))
done
[ -n "$idxa" ] || { echo "gtk4-row-tap-interval: 行名 '$ROW_A' 不在表里（现表：$ROWS）" >&2; exit 2; }
[ -n "$idxb" ] || { echo "gtk4-row-tap-interval: 行名 '$ROW_B' 不在表里（现表：$ROWS）" >&2; exit 2; }
[ "$idxa" != "$idxb" ] || { echo "gtk4-row-tap-interval: A 与 B 必须是不同的行" >&2; exit 2; }
case "$INTERVAL_MS" in '' | *[!0-9]*) echo "gtk4-row-tap-interval: --interval-ms 必须是非负整数（毫秒）" >&2; exit 2 ;; esac
[ "$INTERVAL_MS" -le 5000 ] || { echo "gtk4-row-tap-interval: --interval-ms ≤ 5000（上限只是防呆）" >&2; exit 2; }
case "$REPEAT" in '' | *[!0-9]* | 0) echo "gtk4-row-tap-interval: --repeat 必须是正整数" >&2; exit 2 ;; esac

OUTDIR=${OUTDIR:-$OUT_ROOT/$(date +%Y%m%d-%H%M%S)-i${INTERVAL_MS}}
mkdir -p "$OUTDIR" || exit 2

# --------------------------------------------------------------------------- device payloads
DEV_SH=/tmp/gtk4-row-tap-dev.sh
DEV_C=/tmp/gtk4-row-tap-ptr.c
DEV_BIN=/tmp/gtk4-row-tap-ptr

cat >"$OUTDIR/ptr.c" <<'EOC'
/* gtk4-row-tap-ptr: 最小 uinput **绝对**指针（仿 usb-tablet），从 stdin 读命令：
 *   m <x> <y>                     -> 绝对移动（0..32767 映射整屏）
 *   c                             -> 一次 BTN_LEFT press+release
 *   t2 <x1> <y1> <x2> <y2> <ms>   -> 移 A、点击、**先抬起再移** B、等 ms、点击；打印 press 间隔
 *   q                             -> 销毁设备退出
 * 为什么不用 ydotool：本机 `ydotool click` 不发 POINTER_BUTTON（空操作），
 * `ydotool mousemove --absolute` 只有 REL 且放大倍数漂移 ⇒ 落点与间隔都不可控。 */
#include <linux/uinput.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <sys/ioctl.h>
static int fd;
static void emit(int type, int code, int val) {
	struct input_event ev; memset(&ev, 0, sizeof ev);
	ev.type = type; ev.code = code; ev.value = val;
	if (write(fd, &ev, sizeof ev) < 0) perror("write");
}
static void move_abs(int x, int y) { emit(EV_ABS, ABS_X, x); emit(EV_ABS, ABS_Y, y); emit(EV_SYN, SYN_REPORT, 0); }
static void click(void) {
	emit(EV_KEY, BTN_LEFT, 1); emit(EV_SYN, SYN_REPORT, 0); usleep(40000);
	emit(EV_KEY, BTN_LEFT, 0); emit(EV_SYN, SYN_REPORT, 0);
}
static long now_ms(void) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); return ts.tv_sec * 1000L + ts.tv_nsec / 1000000L; }
int main(void) {
	fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0) { perror("open /dev/uinput"); return 1; }
	ioctl(fd, UI_SET_EVBIT, EV_KEY); ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
	ioctl(fd, UI_SET_EVBIT, EV_ABS);
	struct uinput_abs_setup as; memset(&as, 0, sizeof as);
	as.code = ABS_X; as.absinfo.minimum = 0; as.absinfo.maximum = 32767; as.absinfo.resolution = 1;
	ioctl(fd, UI_ABS_SETUP, &as);
	as.code = ABS_Y; ioctl(fd, UI_ABS_SETUP, &as);
	struct uinput_setup us; memset(&us, 0, sizeof us);
	us.id.bustype = BUS_USB; us.id.vendor = 0x0627; us.id.product = 0x0002;
	snprintf(us.name, sizeof us.name, "elden-virtual-absptr");
	ioctl(fd, UI_DEV_SETUP, &us);
	if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); return 1; }
	usleep(600000);                 /* 给 libinput/phoc 认设备的时间 */
	setvbuf(stdout, NULL, _IOLBF, 0);
	char line[256];
	while (fgets(line, sizeof line, stdin)) {
		char cmd[8] = {0}; int x, y, a, b, m;
		if (sscanf(line, "%7s", cmd) != 1) continue;
		if (!strcmp(cmd, "m") && sscanf(line, "%*s %d %d", &x, &y) == 2) {
			move_abs(x, y); usleep(60000);
		} else if (!strcmp(cmd, "c")) {
			click(); usleep(60000);
		} else if (!strcmp(cmd, "t2") && sscanf(line, "%*s %d %d %d %d %d", &x, &y, &a, &b, &m) == 5) {
			move_abs(x, y); usleep(120000);
			long t1 = now_ms();
			click();                 /* 第一下：按下+抬起都发生在 A 行上 */
			usleep(20000);
			move_abs(a, b);          /* 抬起之后才移动（否则 GTK 当成拖动 >8 px） */
			long rem = (long)m - (now_ms() - t1);
			if (rem > 0) usleep((useconds_t)rem * 1000);
			long t2 = now_ms();
			click();                 /* 第二下：间隔 = m ms（按下到按下） */
			printf("press_gap_ms=%ld\n", t2 - t1);
		} else if (!strcmp(cmd, "td") && sscanf(line, "%*s %d %d %d %d %d", &x, &y, &a, &b, &m) == 5) {
			/* 阳性对照：正常点 A 之后，在 B 上"按下 → 移动 > 8 px → 抬起"。
			 * GTK 的点击手势在 move 超拖动阈值时就 stop（gtkgestureclick.c:253），
			 * 于是第二下不产生 row-activated ⇒ 预期页面停在 A（本脚本判据应给 ok_a）。 */
			move_abs(x, y); usleep(120000);
			click();
			usleep((useconds_t)m * 1000);
			move_abs(a, b); usleep(120000);
			emit(EV_KEY, BTN_LEFT, 1); emit(EV_SYN, SYN_REPORT, 0); usleep(30000);
			emit(EV_ABS, ABS_Y, (b + 3000 > 32767) ? 32767 : b + 3000); emit(EV_SYN, SYN_REPORT, 0);
			usleep(30000);
			emit(EV_KEY, BTN_LEFT, 0); emit(EV_SYN, SYN_REPORT, 0);
			printf("control_drag=1\n");
		} else if (!strcmp(cmd, "q")) {
			break;
		}
	}
	ioctl(fd, UI_DEV_DESTROY); close(fd); return 0;
}
EOC

cat >"$OUTDIR/dev.sh" <<'EOS'
#!/bin/sh
# 设备侧：gtk4-row-tap-dev.sh IDXA IDXB INTERVAL_MS TAG
# 打印 KEY=VALUE；0=执行完（页面判定在宿主按像素做）1=定位失败 3=前置条件不满足
set -u
IDXA=$1; IDXB=$2; IVL=$3; TAG=$4; SETTLE=$5; REPEAT=$6; CONTROL=${7:-0}
AU="setpriv --reuid=@UID@ --regid=@UID@ --init-groups env HOME=/run/user/@UID@ \
XDG_RUNTIME_DIR=/run/user/@UID@ WAYLAND_DISPLAY=wayland-0 \
DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/@UID@/bus"
BIN=@BIN@
X=@ABSX@
PREFIX=/tmp/gtk4-row-tap-$TAG
FIFO=/tmp/gtk4-row-tap-ctl
shot() { _t=0; while [ $_t -lt 10 ]; do if $AU grim "$1" 2>/dev/null && [ -s "$1" ]; then return 0; fi; sleep 1; _t=$((_t+1)); done; return 1; }
# idle dim 会改行底色（普通 46,46,50 → 40,40,44）。wtype 的 shift 按放会重置 phosh idle，无 UI 副作用。
keep_awake() { timeout 6 $AU wtype -M shift -m shift 2>/dev/null; }
# 被 hover 的行底色 = 普通 (61,61,64) / 选中+hover (73,73,77)；在侧栏列 x=600 上取 1 px 宽竖条找连续段。
# （注意 hex 是 #3D3D40 / #49494DFF；这里按 RGB 三元组匹配更好读。）
band() { # $1=frame -> "y0 y1 center" 或 "none"
	convert "$1" -crop 1x1800+600+60 -depth 8 txt:- 2>/dev/null |
		awk '$0 ~ /73,73,77|61,61,64/ { split($1, a, ","); y = a[2] + 60; if (s == "") s = y; e = y }
		     END { if (s != "") print s, e, int((s + e) / 2); else print "none" }'
}
bandc() { _b=$(band "$1"); case "$_b" in none) echo none ;; *) echo "$_b" | awk '{print $3}' ;; esac; }

$AU wlrctl toplevel list 2>/dev/null | grep -q "org.gnome.Settings" || { echo "preflight=fail:no_cc_window"; exit 3; }

# --- 屏幕 dim 自检：抓帧看两处侧栏行底色是否"亮"（dim 时整体 ×0.87）。
col() { convert "$1" -format "%[pixel:p{600,$2}]" info: ; }
isbright() { case "$1" in *"(46,46,50"*|*"(67,67,71"*|*"(61,61,64"*|*"(73,73,77"*) return 0 ;; esac; return 1; }
w=0
while [ $w -lt 6 ]; do
	keep_awake; sleep 0.8
	shot "$PREFIX-wake.png" || { echo "preflight=fail:no_frame"; exit 3; }
	if isbright "$(col "$PREFIX-wake.png" 630)" && isbright "$(col "$PREFIX-wake.png" 1503)"; then break; fi
	w=$((w+1))
done
[ $w -ge 6 ] && { echo "preflight=fail:screen_dim"; exit 3; }

# --- 起常驻绝对指针（整个试验只起一次，避免反复创建 uinput 设备）
rm -f "$FIFO"; mkfifo "$FIFO" || { echo "preflight=fail:no_fifo"; exit 3; }
$AU "$BIN" <> "$FIFO" > "$PREFIX-tool.log" 2>&1 &
TOOLPID=$!
exec 3> "$FIFO"
sleep 1.0
cleanup() {
	printf 'q\n' >&3 2>/dev/null
	exec 3>&-
	wait "$TOOLPID" 2>/dev/null
	rm -f "$FIFO"
}
trap 'cleanup' EXIT HUP INT TERM
cmd() { printf '%s\n' "$*" >&3; }

# --- 步骤 1：粗扫侧栏（在固定 abs 栅格上跳，每个点抓一帧看命中哪一行）。
# 实测 abs_y→grim_y 近似线性但**不是常数增益**（4000→251、12000→722、20000→1154、28000→1625），
# 所以不做公式换算：只用"哪个 abs 值命中哪一行带"的实测成对表，定位时直接重放该 abs 值。
scan_pairs() {
	S_AY=""; S_Y=""; _pairs=""
	for ay in 400 2300 4200 6100 8000 9900 11800 13700 15600 17500 19400 21300 23200 25100 27000 28900 30800; do
		cmd "m $X $ay"; sleep 0.12
		keep_awake
		shot "$PREFIX-sv.png" || return 1
		b=$(bandc "$PREFIX-sv.png")
		[ "$b" = none ] && continue
		dup=0
		for p in $_pairs; do
			c=${p#*:}
			d=$((c > b ? c - b : b - c))
			[ "$d" -lt 80 ] && dup=1
		done
		[ "$dup" = 1 ] && continue
		_pairs="$_pairs $ay:$b"
	done
	_pairs=$(echo $_pairs | tr ' ' '\n' | sort -t: -k2 -n | tr '\n' ' ')
	S_AY=$(echo $_pairs | tr ' ' '\n' | sed '/^$/d' | cut -d: -f1 | tr '\n' ' ')
	S_Y=$(echo $_pairs | tr ' ' '\n' | sed '/^$/d' | cut -d: -f2 | tr '\n' ' ')
	echo "row_count=$(echo $S_Y | wc -w) row_y=$S_Y"
	return 0
}

# nth N -> NTH_AY / NTH_Y（N 从 0 起）
nth() {
	i=0
	for y in $S_Y; do
		if [ "$i" = "$1" ]; then
			NTH_Y=$y
			_j=0
			for a in $S_AY; do
				[ "$_j" = "$1" ] && { NTH_AY=$a; break; }
				_j=$((_j+1))
			done
			return 0
		fi
		i=$((i+1))
	done
	return 1
}

# hover_at AY WANT_Y -> 0 表示该 abs 值确实落在 WANT_Y 这一行；否则用 ±(Δy/0.055) 纠偏 ≤4 次。
hover_at() {
	_ay=$1; _want=$2; _k=0
	while [ $_k -lt 5 ]; do
		cmd "m $X $_ay"; sleep 0.12
		keep_awake
		shot "$PREFIX-sv.png" || return 1
		_b=$(bandc "$PREFIX-sv.png")
		[ "$_b" = none ] && { _ay=$((_ay + 1200)); _k=$((_k+1)); continue; }
		_d=$((_want - _b)); [ "$_d" -lt 0 ] && _d=$((-_d))
		[ "$_d" -le 40 ] && { HOVER_AY=$_ay; HOVER_Y=$_b; return 0; }
		# 经验增益 ≈0.055 grim px / abs 单位（见文件头），只用来加快收敛，最终以栅格实测为准
		_step=$(( (_want - _b) * 18 ))
		[ "$_step" -gt 8000 ] && _step=8000
		[ "$_step" -lt -8000 ] && _step=-8000
		_ay=$((_ay + _step))
		_k=$((_k+1))
	done
	return 1
}

# --- 步骤 2：先点一行拿列表键盘焦点，Up×30 把侧栏滚到顶（行索引才等于 ROWS 表里的序号）
scan_pairs || { echo "locate=fail:scan"; exit 1; }
nth 0 || { echo "locate=fail:no_rows"; exit 1; }
FIRST_AY=$NTH_AY
cmd "c"          # 点第一个可见行（只切页，拿焦点；不改任何设置）
sleep 1.5
_i=0
while [ $_i -lt 30 ]; do timeout 6 $AU wtype -k Up 2>/dev/null; _i=$((_i+1)); done
sleep 0.8
scan_pairs || { echo "locate=fail:scan2"; exit 1; }
echo "row_y_top=$S_Y"

# --- 步骤 3：定位 A / B / 预热 W（W = 第一个既不是 A 也不是 B 的可见行）
nth "$IDXA" || { echo "locate=fail:A_not_visible:idx=$IDXA count=$(echo $S_Y | wc -w)"; exit 3; }
AY_A=$NTH_AY; Y_A=$NTH_Y
nth "$IDXB" || { echo "locate=fail:B_not_visible:idx=$IDXB count=$(echo $S_Y | wc -w)"; exit 3; }
AY_B=$NTH_AY; Y_B=$NTH_Y
WIDX=""
_n=0
while nth $_n; do
	if [ "$_n" != "$IDXA" ] && [ "$_n" != "$IDXB" ]; then WIDX=$_n; AY_W=$NTH_AY; Y_W=$NTH_Y; break; fi
	_n=$((_n+1))
done
[ -n "$WIDX" ] || { echo "locate=fail:no_third_row"; exit 3; }
hover_at "$AY_A" "$Y_A" || { echo "locate=fail:A_hover"; exit 1; }
AY_A=$HOVER_AY
hover_at "$AY_B" "$Y_B" || { echo "locate=fail:B_hover"; exit 1; }
AY_B=$HOVER_AY
hover_at "$AY_W" "$Y_W" || { echo "locate=fail:W_hover"; exit 1; }
AY_W=$HOVER_AY
echo "row_a_y=$Y_A ay_a=$AY_A row_b_y=$Y_B ay_b=$AY_B warm_idx=$WIDX warm_y=$Y_W ay_w=$AY_W"

# --- 步骤 4：三次参照单点。ref_w = 预热行页；ref_a = 点 A 后指针移到 B（不点）；
#     ref_b = 再点 B（指针停在 B）。参照只取一次，供所有 repeat 用。
cmd "m $X $AY_W"; sleep 0.2; cmd "c"; sleep "$SETTLE"
keep_awake; shot "$PREFIX-ref_w.png" || exit 1
cmd "m $X $AY_A"; sleep 0.25; cmd "c"; sleep "$SETTLE"
cmd "m $X $AY_B"; sleep 0.3
keep_awake; shot "$PREFIX-ref_a.png" || exit 1     # 页面 A + 指针在 B（= 第二下被丢弃时该有的画面）
cmd "c"; sleep "$SETTLE"
keep_awake; shot "$PREFIX-ref_b.png" || exit 1
echo "refs=ref_w,ref_a,ref_b"

# --- 步骤 5：逐次试验：预热 W → 起始帧 → 连点 A、B（间隔 IVL）→ 后帧
i=1
while [ $i -le "$REPEAT" ]; do
	cmd "m $X $AY_W"; sleep 0.2; cmd "c"; sleep 1.5
	keep_awake; shot "$PREFIX-t$i-pre.png" || exit 1
	cmd "t2 $X $AY_A $X $AY_B $IVL"
	sleep "$SETTLE"
	keep_awake; shot "$PREFIX-t$i-after.png" || exit 1
	echo "t${i}_actual_ms=$(grep -o 'press_gap_ms=[0-9]*' "$PREFIX-tool.log" | tail -1 | cut -d= -f2)"
	i=$((i+1))
done
if [ "$CONTROL" = 1 ]; then
	cmd "m $X $AY_W"; sleep 0.2; cmd "c"; sleep 1.5
	cmd "td $X $AY_A $X $AY_B $IVL"
	sleep "$SETTLE"
	keep_awake; shot "$PREFIX-control.png" || exit 1
	echo "control=1"
fi
rm -f "$PREFIX-sv.png" "$PREFIX-wake.png"
echo "done=1"
exit 0
EOS

sed -i "s|@UID@|$DEV_UID|g; s|@BIN@|$DEV_BIN|g; s|@ABSX@|$ABS_X|g" "$OUTDIR/dev.sh"

export TAB OUTDIR DEV_SH DEV_C DEV_BIN ROW_A ROW_B INTERVAL_MS REPEAT SSH_OPTS LOCK_WAIT DEV_TIMEOUT
export idxa idxb CROP MAE_THRESHOLD SIDEBAR_X ABS_X SETTLE_AFTER CONTROL_DRAG

# --------------------------------------------------------------------------- local driver
# cc 生命周期：记录"脚本启动前是否已有 cc"，只杀自己起的那个。
cc_before=$(S 'ps -eo comm | grep -cx gnome-control-c' 8)
cc_before=${cc_before:-0}

INNER=$(cat <<'EI'
set -u
{
	printf 'row_a=%s idx_a=%s row_b=%s idx_b=%s interval_ms=%s repeat=%s\n' "$ROW_A" "$idxa" "$ROW_B" "$idxb" "$INTERVAL_MS" "$REPEAT"
	# 解锁：本机按报告 §2.1 口径（device-ctl unlock 在 greeter 时会误报）；解锁后仍以"能出 cc 帧"为准
	sh device/scripts/device-ctl unlock >/dev/null 2>&1 || true
	printf 'cc_before=%s\n' "${CC_BEFORE:-0}"
	# cc 不在就按报告 §2.2 配方自己起一个（带 XDG_CURRENT_DESKTOP + DBUS_SESSION_BUS_ADDRESS）
	if [ "$(timeout 30 ssh $SSH_OPTS -n "$TAB" 'ps -eo comm | grep -cx gnome-control-c' 2>/dev/null)" = 0 ]; then
		timeout 60 ssh $SSH_OPTS -n "$TAB" 'rm -f /tmp/gtk4-row-tap-cc.log /tmp/gtk4-row-tap-cc.pid
			nohup setpriv --reuid=@UID@ --regid=@UID@ --init-groups env HOME=/run/user/@UID@ \
			XDG_RUNTIME_DIR=/run/user/@UID@ WAYLAND_DISPLAY=wayland-0 \
			DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/@UID@/bus XDG_CURRENT_DESKTOP=Phosh:GNOME \
			gnome-control-center >/tmp/gtk4-row-tap-cc.log 2>&1 &
			echo $! > /tmp/gtk4-row-tap-cc.pid' || exit 4
		sleep 5
		printf 'cc_started=1\n'
	else
		printf 'cc_started=0\n'
	fi
	timeout 30 ssh $SSH_OPTS -n "$TAB" 'ps -eo comm | grep -cx gnome-control-c' | sed 's/^/cc_count=/'
	scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
		"$OUTDIR/ptr.c" "$TAB:$DEV_C" || exit 5
	scp -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8 \
		"$OUTDIR/dev.sh" "$TAB:$DEV_SH" || exit 5
	timeout -k 5 120 ssh $SSH_OPTS -n "$TAB" "gcc -O2 -o $DEV_BIN $DEV_C" || exit 6
	timeout -k 10 "$DEV_TIMEOUT" ssh $SSH_OPTS -n "$TAB" "sh $DEV_SH $idxa $idxb $INTERVAL_MS tap $SETTLE_AFTER $REPEAT $CONTROL_DRAG"
	rc=$?
	printf 'dev_rc=%s\n' "$rc"
	for f in ref_w ref_a ref_b control $(seq 1 "$REPEAT" | sed 's/^/t/;s/$/-pre/') $(seq 1 "$REPEAT" | sed 's/^/t/;s/$/-after/'); do
		timeout -k 5 120 scp -q $SSH_OPTS "$TAB:/tmp/gtk4-row-tap-tap-$f.png" "$OUTDIR/$f.png" 2>/dev/null || true
	done
	exit "$rc"
} > "$OUTDIR/device.log" 2>>"$OUTDIR/device.err"
EI
)
INNER=${INNER//@UID@/$DEV_UID}

CC_BEFORE=$cc_before timeout -k 5 "$LOCK_WAIT" bash device/scripts/device-lock.sh bash -c "$INNER" >"$OUTDIR/lock.log" 2>&1
lock_rc=$?
dev_rc=$(grep -o 'dev_rc=[0-9]*' "$OUTDIR/device.log" 2>/dev/null | tail -1 | cut -d= -f2)
dev_rc=${dev_rc:-$lock_rc}

# --------------------------------------------------------------------------- cleanup (device)
CC_STARTED=$(grep -o 'cc_started=[0-9]*' "$OUTDIR/device.log" 2>/dev/null | tail -1 | cut -d= -f2)
if [ "${CC_STARTED:-0}" = 1 ]; then
	timeout 60 ssh $SSH_OPTS -n "$TAB" 'p=$(cat /tmp/gtk4-row-tap-cc.pid 2>/dev/null); [ -n "$p" ] && kill -TERM "$p" 2>/dev/null; sleep 1; ps -eo comm | grep -cx gnome-control-c' 2>/dev/null | sed 's/^/cc_after_kill=/' >"$OUTDIR/cleanup.log"
fi
timeout 60 ssh $SSH_OPTS -n "$TAB" 'rm -f /tmp/gtk4-row-tap-* /tmp/gtk4-row-probe-* 2>/dev/null; true' 2>/dev/null || true

# --------------------------------------------------------------------------- 判据（宿主侧像素）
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

if [ "$dev_rc" != 0 ]; then
	[ -f "$OUTDIR/device.log" ] && sed 's/^/dev: /' "$OUTDIR/device.log"
	printf 'interval_ms=%s page=precondition_failed shots=%s\n' "$INTERVAL_MS" "$OUTDIR"
	exit 3
fi

for f in ref_w ref_a ref_b; do
	[ -s "$OUTDIR/$f.png" ] || { echo "gtk4-row-tap-interval: 参照帧 $f 没取回（看 device.err）" >&2; exit 3; }
done
ref_diff=$(mae_of "$OUTDIR/ref_a.png" "$OUTDIR/ref_b.png")
# 参照帧必须彼此可区分，否则"三态"判不出来（例如 A/B 被点成同一页）
if ! awk -v m="$ref_diff" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m > t) }'; then
	sed 's/^/dev: /' "$OUTDIR/device.log"
	printf 'interval_ms=%s page=indistinguishable ref_diff=%s shots=%s\n' "$INTERVAL_MS" "$ref_diff" "$OUTDIR"
	exit 3
fi

ok_b=0; ok_a=0; neither=0
mae_a_max=0; mae_b_max=0
report=""
i=1
while [ "$i" -le "$REPEAT" ]; do
	a=$OUTDIR/t$i-after.png
	if [ -s "$a" ]; then
		ma=$(mae_of "$a" "$OUTDIR/ref_a.png")
		mb=$(mae_of "$a" "$OUTDIR/ref_b.png")
		if awk -v m="$mb" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m < t) }'; then
			pg=ok_b; ok_b=$((ok_b+1))
		elif awk -v m="$ma" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m < t) }'; then
			pg=ok_a; ok_a=$((ok_a+1))
		else
			pg=neither; neither=$((neither+1))
		fi
		pre_w=""
		[ -s "$OUTDIR/t$i-pre.png" ] && pre_w=$(mae_of "$OUTDIR/t$i-pre.png" "$OUTDIR/ref_w.png")
		act=$(grep -o "t${i}_actual_ms=[0-9]*" "$OUTDIR/device.log" | tail -1 | cut -d= -f2)
		report="${report}$(printf 't%s_page=%s t%s_mae_a=%s t%s_mae_b=%s t%s_pre_mae_w=%s t%s_actual_ms=%s' "$i" "$pg" "$i" "$ma" "$i" "$mb" "$i" "${pre_w:-missing}" "$i" "${act:-?}")
"
		mae_a_max=$(awk -v a="$mae_a_max" -v b="$ma" 'BEGIN { printf "%.5f", (b > a) ? b : a }')
		mae_b_max=$(awk -v a="$mae_b_max" -v b="$mb" 'BEGIN { printf "%.5f", (b > a) ? b : a }')
	else
		report="${report}$(printf 't%s_page=missing t%s_mae_a=missing t%s_mae_b=missing' "$i" "$i" "$i")
"
		neither=$((neither+1))
	fi
	i=$((i + 1))
done

ctrl=""
if [ "$CONTROL_DRAG" = 1 ]; then
	if [ -s "$OUTDIR/control.png" ]; then
		ca=$(mae_of "$OUTDIR/control.png" "$OUTDIR/ref_a.png")
		cb=$(mae_of "$OUTDIR/control.png" "$OUTDIR/ref_b.png")
		if awk -v m="$ca" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m < t) }'; then
			cpg=ok_a
		elif awk -v m="$cb" -v t="$MAE_THRESHOLD" 'BEGIN { exit !(m < t) }'; then
			cpg=ok_b
		else
			cpg=neither
		fi
		ctrl=$(printf 'control_page=%s control_mae_a=%s control_mae_b=%s' "$cpg" "$ca" "$cb")
	else
		ctrl="control_page=missing"
	fi
fi

if [ "$ok_b" = "$REPEAT" ]; then page=ok_b
elif [ "$ok_a" = "$REPEAT" ]; then page=ok_a
elif [ "$neither" = "$REPEAT" ]; then page=neither
else page=mixed; fi

sed 's/^/dev: /' "$OUTDIR/device.log"
printf '%s' "$report"
[ -n "$ctrl" ] && printf '%s\n' "$ctrl"
printf 'interval_ms=%s page=%s mae_a=%s mae_b=%s runs=%s ok_b=%s ok_a=%s neither=%s ref_diff=%s shots=%s\n' \
	"$INTERVAL_MS" "$page" "$mae_a_max" "$mae_b_max" "$REPEAT" "$ok_b" "$ok_a" "$neither" "$ref_diff" "$OUTDIR"
echo "[gtk4-row-tap-interval] out=$OUTDIR dev_rc=$dev_rc page=$page" >&2
[ "$ok_b" = "$REPEAT" ] && exit 0
exit 1
