#!/bin/bash
# osk-retrigger-probe.sh — 「T114 / phoc issue #436：拖拽滚动时 OSK 反复弹起」诚实复现探针
#
# 背景（2026-12-10，r73）：上游维护者 guidog 质疑我们 issue #436 的描述是 AI 滑坡
# （「随便一个带可滚动文本元素的 GTK4 应用，收起键盘后再滚动它依然保持隐藏」）。
# 决定性事实：上游 v0.59.0/main 的 src/cursor.c 没有 im_activate 调用；
# 「按下即 activate」是本地补丁 T98（patches-userland/phoc-t98-20261203/）加的。
# ⇒ 预期：发行版原件（面 A）不复现；发行版 + T98 件（面 B）复现；
#   发行版 + T114 件（面 C）不复现（T114 是修 T98 副作用，不是修上游 bug）。
#
# 注入方式：设备侧 uinput 虚拟**单点触摸屏**（协议 B：ABS_MT_SLOT / ABS_MT_POSITION_X/Y /
#   ABS_MT_TRACKING_ID + BTN_TOUCH），无任何真实外设参与。键盘动作（收起 OSK 的 Escape、
#   防锁屏保活 Shift_L）用 wtype（zwp_virtual_keyboard，T115 起在役）。禁真外设成立：设备无外接键鼠。
# 会话策略（总管 2026-12-10 批）：每换一面（A/B/C）`systemctl restart greetd` 重拉会话一次，
#   重启前/后各有一道闸（见 reports/osk-repro-stock-r73-20261210.md §1 与 session-restarts.log）。
#
# 判据：OSK 状态唯一真值 = `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0
#   sm.puri.OSK0 Visible`；拖拽期间由设备侧 poller 以 ~0.15 s 间隔稠密采样，任何人眼/截图只作旁证。
# 截图 = grim（任务书要求）；每张先 rm（PITFALLS #892 是 D-Bus Screenshot 的坑，grim 无此坑，
#   但保留 rm 以防 fallback 到 D-Bus）。
#
# 用法:
#   scripts/osk-retrigger-probe.sh --face A|B|C            # 跑全部场景（须在 device-lock 内）
#   scripts/osk-retrigger-probe.sh --face A --scenario s1  # 只跑一个场景
#   scripts/osk-retrigger-probe.sh --check <readings.log>  # 对读数判「拖拽期间 OSK 是否弹起」
#   scripts/osk-retrigger-probe.sh --selftest              # 离线自证：造红 + 造绿（不动设备）
#   scripts/osk-retrigger-probe.sh --help
# 退出码: 0 = 通过/判定完成; 1 = 有 FAIL 或判「复现（红）」; 2 = 用法/环境错
# 依赖: scripts/lib-ssh.sh；设备侧 cc / grim(或 gdbus+ImageMagick) / wtype / busctl / wlr-randr
# 产物: out/osk-repro-r73/<run>/  （readings.log、vis-*.log、截图、journal 片段、env 读数）
set -u
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$ROOT/scripts/lib-ssh.sh" 2>/dev/null || { echo "缺 scripts/lib-ssh.sh" >&2; exit 2; }
UID_=${DEV_UID:-1001}
UNAME_=${DEV_USER:-xuqianhui1001}
STAMP=$(date +%Y%m%d-%H%M%S)
OUT=$ROOT/out/osk-repro-r73/${OSK_RUN:-run-$STAMP}
FACE="?"
SCENARIO="all"
PASS=0; FAIL=0; SKIP=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
skip() { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }
rc()   { [ "$FAIL" -eq 0 ]; }

# 以登录用户身份在设备上跑。命令体 host 侧 base64 后送达：中间层（ssh→su 登录 shell）
# 不会预先展开 $ 变量（直接嵌文本会被远层 shell 吃掉 $OSK_* —— 2026-12-10 实测踩过，与 t115 同解）
U() {
	local b64; b64=$(printf '%s' "$1" | base64 -w0)
	S "su - $UNAME_ -c \"XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus WAYLAND_DISPLAY=wayland-0 sh -c \\\"echo $b64 | base64 -d | sh\\\"\""
}

# ---------- --check：给一段读数序列，判「拖拽期间 OSK 是否弹起」 ----------
# 读数格式（readings.log 每行）: <ISO时刻> <face> <scenario> <phase> <visible>
# 判据：scenario 内 phase 以 drag 开头的所有行，visible 出现 true ⇒ 红（复现）。
# 注意这只看 summary 级读数；稠密采样在 vis-<scenario>.log（--check 附带扫描它，若在旁边）。
check_readings() {
	local file=$1 red=0 seen=0
	[ -f "$file" ] || { echo "check: 读数文件不在: $file" >&2; return 2; }
	declare -A seen_scen
	while read -r _ts _face scen phase vis; do
		case "$phase" in
			drag*)
				seen=1; seen_scen[$scen]=1
				[ "$vis" = true ] && { echo "RED   $scen/$phase visible=$vis（拖拽期间 OSK 弹起）"; red=1; }
				;;
		esac
	done < "$file"
	if [ "$seen" -eq 0 ]; then echo "NOT-JUDGABLE  读数里没有任何 drag 阶段行"; return 2; fi
	if [ "$red" -eq 1 ]; then
		echo "VERDICT: REPRODUCED（拖拽期间 OSK 弹起）"
		return 1
	fi
	echo "VERDICT: NOT-REPRODUCED（拖拽期间 OSK 保持隐藏）"
	# 附带稠密采样复核
	local d f
	for d in "$file".d "$(dirname "$file")"; do
		for f in "$d"/vis-*.log; do
			[ -f "$f" ] || continue
			if grep -q true "$f" 2>/dev/null; then
				echo "RED(vis-dense) $(basename "$f") 里出现 Visible=true"
				red=1
			fi
		done
	done
	[ "$red" -eq 1 ] && { echo "VERDICT(rev): REPRODUCED（稠密采样翻红）"; return 1; }
	echo "VERDICT(rev): NOT-REPRODUCED（稠密采样亦无 true）"
	return 0
}

# ---------- --selftest：离线造红/造绿（不动设备） ----------
selftest() {
	local tmp; tmp=$(mktemp -d)
	# 造红：拖拽阶段 true
	printf '%s\n' \
		"2026-12-10T10:00:00+08:00 A s1 focus true" \
		"2026-12-10T10:00:05+08:00 A s1 collapse false" \
		"2026-12-10T10:00:10+08:00 A s1 drag1 true" \
		"2026-12-10T10:00:20+08:00 A s1 drag-end true" > "$tmp/red.log"
	# 造绿：拖拽阶段恒 false
	printf '%s\n' \
		"2026-12-10T10:00:00+08:00 A s1 focus true" \
		"2026-12-10T10:00:05+08:00 A s1 collapse false" \
		"2026-12-10T10:00:10+08:00 A s1 drag1 false" \
		"2026-12-10T10:00:20+08:00 A s1 drag-end false" > "$tmp/green.log"
	# 造红 2：summary 恒 false 但稠密采样翻红（能被造红的第二通道）
	printf '%s\n' \
		"2026-12-10T10:00:10+08:00 B s1 drag1 false" > "$tmp/red2.log"
	mkdir -p "$tmp/red2.log.d"
	printf '%s\n' "t0 false" "t1 false" "t2 true" > "$tmp/red2.log.d/vis-s1.log"
	local rc_all=0 out
	out=$(check_readings "$tmp/red.log");   echo "$out" | grep -q "VERDICT: REPRODUCED"    && ok "造红1: drag 阶段 true → 判红" || { bad "造红1 失败"; echo "$out"; rc_all=1; }
	out=$(check_readings "$tmp/green.log"); echo "$out" | grep -q "VERDICT: NOT-REPRODUCED" && ok "造绿1: drag 阶段恒 false → 判不复发" || { bad "造绿1 失败"; echo "$out"; rc_all=1; }
	out=$(check_readings "$tmp/red2.log");  echo "$out" | grep -q "REPRODUCED"              && ok "造红2: 稠密采样 true → 判红" || { bad "造红2 失败"; echo "$out"; rc_all=1; }
	rm -rf "$tmp"
	return $rc_all
}

# ---------- 设备侧驱动（部署一次，之后每条 U 调用 source 它） ----------
DRVDST=/tmp/oskr73-drv.sh
write_driver() {
	cat > "$OUT/oskr73-drv.sh" <<'DRV'
# oskr73 设备侧驱动（host 生成，source 后用）
OSK_STAMP=__STAMP__
OSK_DIR=/tmp/oskr73-$OSK_STAMP
mkdir -p "$OSK_DIR"
osk_shot() { # osk_shot <name> → $OSK_DIR/shot-<name>.png（★亮度判据在主机侧 PIL 算，设备无 identify/python3）
	local name=$1
	local f="$OSK_DIR/shot-$name.png"
	rm -f "$f"
	if command -v grim >/dev/null 2>&1; then
		grim "$f" 2>/dev/null || { echo SHOT-FAIL; return 1; }
	else
		gdbus call -e -d org.gnome.Shell.Screenshot -o /org/gnome/Shell/Screenshot \
			-m org.gnome.Shell.Screenshot.Screenshot false false "$f" >/dev/null 2>&1 || { echo SHOT-FAIL; return 1; }
	fi
	[ -s "$f" ] && echo OK || { echo SHOT-FAIL; return 1; }
}
osk_vis() { # stdout = true|false|ERR
	local v
	v=$(busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible 2>/dev/null)
	case "$v" in *true*) echo true;; *false*) echo false;; *) v=$(gdbus call -e -d sm.puri.OSK0 -o /sm/puri/OSK0 \
		-m org.freedesktop.DBus.Properties.Get sm.puri.OSK0 Visible 2>/dev/null); case "$v" in *true*) echo true;; *false*) echo false;; *) echo ERR;; esac;; esac
}
osk_log() { # osk_log <face> <scenario> <phase> → 设备侧暂存（host 收尾一次拉回 readings.log；截图名带时间戳）
	local sn="$(date +%H%M%S%N | cut -c1-11)-$2-$3"
	osk_shot "$sn" >/dev/null 2>&1
	printf '%s %s %s %s %s %s\n' "$(date +%Y-%m-%dT%H:%M:%S%z)" "$1" "$2" "$3" "$(osk_vis)" "shot-$sn.png" >> "$OSK_DIR/readings.log"
}
osk_journal() { # osk_journal <tag> → journal 片段落盘
	journalctl -b -t phoc -t phosh --no-pager --since "-90 seconds" > "$OSK_DIR/journal-$1.log" 2>/dev/null
}
fifo_send() { printf '%s\n' "$*" > /tmp/oskr73-fifo 2>/dev/null; }
osk_tap()  { # osk_tap <物理x> <物理y> [ms=60]
	fifo_send "d $1 $2"; fifo_send "s ${3:-60}"; fifo_send "u"
}
osk_drag() { # osk_drag <x1> <y1> <x2> <y2> <steps> [步间ms=16]
	local i x y
	fifo_send "d $1 $2"; fifo_send "s 80"
	for i in $(seq 1 "$5"); do
		x=$(( $1 + ($3 - $1) * i / $5 )); y=$(( $2 + ($4 - $2) * i / $5 ))
		fifo_send "m $x $y"; fifo_send "s ${6:-16}"
	done
	fifo_send "u"; fifo_send "s 250"
}
osk_poll_start() { # 稠密采样 Visible（拖拽期间），~0.15s 一拍
	nohup sh -c "while :; do busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible; date +%H:%M:%S.%N; sleep 0.15; done" \
		> "$OSK_DIR/vis-$1.log" 2>/dev/null &
	echo $! > "$OSK_DIR/vis-$1.pid"
}
osk_poll_stop() {
	[ -f "$OSK_DIR/vis-$1.pid" ] && kill "$(cat "$OSK_DIR/vis-$1.pid")" 2>/dev/null
	rm -f "$OSK_DIR/vis-$1.pid"
}
DRV
	sed -i "s/__STAMP__/$STAMP/" "$OUT/oskr73-drv.sh"
	scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$OUT/oskr73-drv.sh" "$TAB:$DRVDST" >/dev/null 2>&1 || return 1
}

# ---------- uinput 虚拟触摸屏 helper（协议 B 单点） ----------
deploy_helper() {
	write_driver || { echo "驱动脚本写入/scp 失败" >&2; return 1; }
	cat > "$OUT/oskr73-virt.c" <<'CEOF'
/* oskr73-virt.c — uinput 虚拟单点触摸屏（MT 协议 B）。stdin 命令: d x y / m x y / u / s ms / q */
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
/* 自带 write() 式 setup 结构（= 内核 4.5+ 的 uinput_user_setup），不依赖内核头版本 */
#ifndef UI_DEV_DESTROY
#define UI_DEV_DESTROY _IO('U', 2)
#endif
struct oskr73_user_setup {
	char name[80]; struct input_id id; unsigned int ff_effects_max;
	int absmax[ABS_CNT]; int absmin[ABS_CNT]; int absfuzz[ABS_CNT]; int absflat[ABS_CNT];
};
static int fd, upos_x_max = 1903, upos_y_max = 3039;
static void emit(int t, int c, int v) { struct input_event e; memset(&e, 0, sizeof e); e.type = t; e.code = c; e.value = v; if (write(fd, &e, sizeof e) < 0) perror("emit"); }
static void syn(void) { emit(EV_SYN, SYN_REPORT, 0); }
int main(int argc, char **argv) {
	struct oskr73_user_setup us; char line[128]; int down = 0, tracking = 0;
	if (argc >= 3) { upos_x_max = atoi(argv[1]); upos_y_max = atoi(argv[2]); }
	fd = open("/dev/uinput", O_WRONLY);
	if (fd < 0) { perror("open /dev/uinput"); return 1; }
	ioctl(fd, UI_SET_EVBIT, EV_KEY); ioctl(fd, UI_SET_KEYBIT, BTN_TOUCH);
	ioctl(fd, UI_SET_EVBIT, EV_ABS);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_SLOT);        ioctl(fd, UI_SET_ABSBIT, ABS_MT_TRACKING_ID);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_POSITION_X);  ioctl(fd, UI_SET_ABSBIT, ABS_MT_POSITION_Y);
	ioctl(fd, UI_SET_ABSBIT, ABS_MT_TOUCH_MAJOR); ioctl(fd, UI_SET_ABSBIT, ABS_MT_PRESSURE);
	memset(&us, 0, sizeof us); snprintf(us.name, UINPUT_MAX_NAME_SIZE, "oskr73-touch");
	us.id.bustype = BUS_VIRTUAL; us.id.vendor = 0x0e73; us.id.product = 0x73e1; us.id.version = 1;
	us.absmax[ABS_MT_SLOT] = 9; us.absmax[ABS_MT_TRACKING_ID] = 65534;
	us.absmax[ABS_MT_POSITION_X] = upos_x_max; us.absmax[ABS_MT_POSITION_Y] = upos_y_max;
	us.absmax[ABS_MT_TOUCH_MAJOR] = 255; us.absmax[ABS_MT_PRESSURE] = 255;
	us.absmin[ABS_MT_SLOT] = 0; us.absmin[ABS_MT_TRACKING_ID] = -1;
	us.absmin[ABS_MT_POSITION_X] = 0; us.absmin[ABS_MT_POSITION_Y] = 0;
	us.absmin[ABS_MT_TOUCH_MAJOR] = 0; us.absmin[ABS_MT_PRESSURE] = 0;
	us.absmax[ABS_X] = upos_x_max; us.absmax[ABS_Y] = upos_y_max;
	if (write(fd, &us, sizeof us) < 0) { perror("setup"); return 1; }
	ioctl(fd, UI_DEV_CREATE);
	while (fgets(line, sizeof line, stdin)) {
		char op[8]; long x = 0, y = 0, ms = 0;
		if (sscanf(line, "%7s %ld %ld %ld", op, &x, &y, &ms) < 1) continue;
		if (!strcmp(op, "d")) {
			down = 1;
			emit(EV_ABS, ABS_MT_SLOT, 0); emit(EV_ABS, ABS_MT_TRACKING_ID, ++tracking);
			emit(EV_ABS, ABS_MT_POSITION_X, (int)x); emit(EV_ABS, ABS_MT_POSITION_Y, (int)y);
			emit(EV_ABS, ABS_MT_TOUCH_MAJOR, 8); emit(EV_ABS, ABS_MT_PRESSURE, 40);
			emit(EV_KEY, BTN_TOUCH, 1); syn();
		} else if (!strcmp(op, "m") && down) {
			emit(EV_ABS, ABS_MT_SLOT, 0);
			emit(EV_ABS, ABS_MT_POSITION_X, (int)x); emit(EV_ABS, ABS_MT_POSITION_Y, (int)y);
			emit(EV_ABS, ABS_MT_PRESSURE, 40); syn();
		} else if (!strcmp(op, "u") && down) {
			down = 0;
			emit(EV_ABS, ABS_MT_SLOT, 0); emit(EV_ABS, ABS_MT_TRACKING_ID, -1);
			emit(EV_KEY, BTN_TOUCH, 0); syn();
		} else if (!strcmp(op, "s")) { usleep((useconds_t)ms * 1000); }
		else if (!strcmp(op, "q")) break;
	}
	ioctl(fd, UI_DEV_DESTROY); close(fd);
	return 0;
}
CEOF
	scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$OUT/oskr73-virt.c" "$TAB:/tmp/oskr73-virt.c" >/dev/null 2>&1 || return 1
	S 'cc -O2 -o /tmp/oskr73-virt /tmp/oskr73-virt.c 2>&1' 60 || return 1
}

start_helper() { # 物理触摸范围；★先杀干净旧实例（多实例会争抢 fifo，把 d/m/u 流拆到多个设备上 —— 2026-12-10 实测踩坑）
	S "pkill -x oskr73-virt 2>/dev/null; pkill -f 'exec 3>/tmp/oskr73-fifo' 2>/dev/null; sleep 0.5; \
	   rm -f /tmp/oskr73-fifo; mkfifo /tmp/oskr73-fifo; \
	   setsid sh -c 'exec 3>/tmp/oskr73-fifo; sleep infinity' >/dev/null 2>&1 & \
	   setsid /tmp/oskr73-virt $1 $2 </tmp/oskr73-fifo >/tmp/oskr73-virt.log 2>&1 & sleep 1.5; \
	   printf 'u\n' > /tmp/oskr73-fifo 2>/dev/null" >/dev/null
	n=$(S "grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | wc -l")
	[ "$n" = 1 ] && echo "  helper 单实例在位（设备数=$n）" || echo "  WARN: oskr73-touch 设备数=$n（应为 1）"
}

# ---------- 屏幕几何（逻辑/物理/scale） ----------
probe_geometry() {
	local rr=$1 out=${2:-$OUT/env-randr.txt}
	echo "  wlr-randr: $(head -3 "$out" 2>/dev/null | tr '\n' ' ' | cut -c1-120)"
	read -r PHYS_W PHYS_H <<< "$(grep -oE '[0-9]+x[0-9]+ px' "$out" | head -1 | sed 's/ px//' | tr x ' ')"
	SCALE=$(sed -n 's/^ *Scale: \([0-9.]*\)$/\1/p' "$out" | head -1)
	if [ -z "${PHYS_W:-}" ] || [ -z "${PHYS_H:-}" ]; then
		PHYS_W=1904; PHYS_H=3040; echo "  WARN: wlr-randr 解析失败，回退 1904x3040（写进报告）"
	fi
	[ -n "${SCALE:-}" ] || SCALE=3
	LOG_W=$(awk -v w="$PHYS_W" -v s="$SCALE" 'BEGIN{printf "%d", (w/s)+0.5}')
	LOG_H=$(awk -v h="$PHYS_H" -v s="$SCALE" 'BEGIN{printf "%d", (h/s)+0.5}')
	echo "  物理=${PHYS_W}x${PHYS_H} scale=$SCALE 逻辑=${LOG_W}x${LOG_H}"
}
lg2ph() { # 逻辑坐标 → 物理
	awk -v x="$1" -v y="$2" -v w="$LOG_W" -v h="$LOG_H" -v pw="$PHYS_W" -v ph="$PHYS_H" \
		'BEGIN{printf "%d %d", (x/w)*pw, (y/h)*ph}'
}

# ---------- 场景 ----------
readings_file() { echo "$OUT/readings.log"; }
fetch_readings() { # 从设备拉回 readings + vis + journal + 截图
	local d=/tmp/oskr73-$STAMP
	S "test -d $d && echo yes" >/dev/null || return 0
	timeout 120 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:$d/readings.log" "$OUT/readings.log" >/dev/null 2>&1 || true
	timeout 120 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:$d/vis-*.log" "$OUT/" >/dev/null 2>&1 || true
	timeout 120 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:$d/journal-*.log" "$OUT/" >/dev/null 2>&1 || true
	mkdir -p "$OUT/shots"
	timeout 180 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:$d/shot-*.png" "$OUT/shots/" >/dev/null 2>&1 || true
}
log_step() { # log_step <scenario> <phase>：读 Visible + 截图（设备侧 grim）+ 落设备侧 readings
	local line
	line=$(U ". $DRVDST; osk_log $FACE $1 $2; tail -1 /tmp/oskr73-$STAMP/readings.log" 2>/dev/null)
	echo "    [$1/$2] $line"
}

shot_mean() { # shot_mean <scenario> <name> → 主机侧 PIL 均值（锁屏 ≈0.25 / 桌面 ≳0.40）；失败输出空
	local scen=$1 name=$2
	local f=/tmp/oskr73-$STAMP/shot-$name.png
	U ". $DRVDST; osk_shot $name" >/dev/null 2>&1 || return 1
	timeout 30 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:$f" "$OUT/mean-$name.png" >/dev/null 2>&1 || return 1
	python3 - "$OUT/mean-$name.png" <<'PYEOF' 2>/dev/null
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("L").resize((32, 32))
print("%.4f" % (sum(im.getdata()) / 1024 / 255))
PYEOF
}

ensure_unlocked() { # t115 同款：Escape/Return/space 轮流 wtype，最多 6 次；亮度主机侧 PIL 判（锁屏 ≈0.25 / 桌面 ≳0.40）
	local m i key img
	for i in 1 2 3 4 5 6; do
		m=$(shot_mean unlock "unlock-$i")
		echo "  attempt $i mean=${m:-无}"
		if [ -n "$m" ] && awk -v m="$m" 'BEGIN{exit !(m > 0.40)}'; then echo "  已解锁（亮度 $m）"; return 0; fi
		case $((i % 3)) in 1) key=Escape;; 2) key=Return;; 0) key=space;; esac
		U "wtype -k $key" >/dev/null 2>&1; sleep 2
	done
	echo "  6 次解锁尝试后仍 ≤0.40（最后 = ${m:-无}）；6 张图已落 $OUT/mean-unlock-*.png"
	return 1
}

start_keepalive() { U "nohup sh -c 'while :; do wtype -k Shift_L 2>/dev/null; sleep 4; done' >/dev/null 2>&1 &" >/dev/null 2>&1; }
stop_keepalive()  { S "pkill -f 'while :; do wtype' 2>/dev/null" >/dev/null 2>&1; }

pick_client() { # GTK4 带可滚动文本元素的应用；echo <client>；写进 $OUT/env-client.txt
	local c
	for c in gnome-text-editor gtk4-demo firefox; do
		if S "command -v $c >/dev/null && echo yes" 2>/dev/null | grep -q yes; then
			echo "$c" >> "$OUT/env-client.txt"
		fi
	done
	[ -f "$OUT/env-client.txt" ] || { echo "无可用客户端"; return 1; }
	head -1 "$OUT/env-client.txt"
}

launch_client() { # launch_client <client>：准备滚动内容并起窗口
	case $1 in
		gnome-text-editor)
			S "seq 1 4000 | sed 's/^/oskr73 scroll line /' > /tmp/oskr73-big.txt; wc -l /tmp/oskr73-big.txt"
			U "nohup gnome-text-editor /tmp/oskr73-big.txt >/tmp/oskr73-gte.log 2>&1 &"; sleep 4 ;;
		gtk4-demo)
			U "nohup gtk4-demo >/tmp/oskr73-gtk4demo.log 2>&1 &"; sleep 4 ;;
		firefox)
			U "nohup firefox --no-remote >/tmp/oskr73-ff.log 2>&1 &"; sleep 8 ;;
	esac
}

SCEN_S1() { # 主场景：聚焦 → OSK 弹 → Escape 收起 → 拖拽 3 屏
	local scen=s1 tx ty px py
	log_step "$scen" pre
	# 1) 聚焦文本区（点窗口上半部）
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.30}')"
	read px py <<< "$(lg2ph "$tx" "$ty")"
	U ". $DRVDST; osk_tap $px $py"; sleep 1.5
	log_step "$scen" focus
	# 2) Escape 收起 OSK（收起方式 = 键盘 Escape，经 wtype 虚拟键盘；非手势）
	U "wtype -k Escape"; sleep 1.5
	log_step "$scen" collapse
	# 3) 拖拽 3 屏（3 段链式拖拽，每段 ~0.8 屏高，拖拽方向 = 上滑滚动内容）
	local y1 y2
	y1=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.80}'); y2=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.10}')
	read px py <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y1")"
	local px2 py2; read px2 py2 <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y2")"
	U ". $DRVDST; osk_poll_start $scen"
	local seg
	for seg in 1 2 3; do
		U ". $DRVDST; osk_drag $px $py $px2 $py2 50 16"
		log_step "$scen" "drag$seg"
	done
	U ". $DRVDST; osk_poll_stop $scen"
	log_step "$scen" drag-end
	U ". $DRVDST; osk_journal $scen"
}

SCEN_S1B() { # 阴性缺口实测：聚焦 → 收起 → 再 tap 同一输入框，OSK 会不会回来
	local scen=s1b tx ty px py
	log_step "$scen" pre
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.30}')"
	read px py <<< "$(lg2ph "$tx" "$ty")"
	U ". $DRVDST; osk_tap $px $py"; sleep 1.5
	log_step "$scen" focus
	U "wtype -k Escape"; sleep 1.5
	log_step "$scen" collapse
	U ". $DRVDST; osk_tap $px $py"; sleep 2
	log_step "$scen" retap
	U ". $DRVDST; osk_journal $scen"
}

SCEN_S2() { # 对照：未聚焦输入框时同样拖拽
	local scen=s2 y1 y2 px py px2 py2
	log_step "$scen" pre
	y1=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.80}'); y2=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.10}')
	read px py <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y1")"
	read px2 py2 <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y2")"
	U ". $DRVDST; osk_poll_start $scen"
	local seg
	for seg in 1 2 3; do
		U ". $DRVDST; osk_drag $px $py $px2 $py2 50 16"
		log_step "$scen" "drag$seg"
	done
	U ". $DRVDST; osk_poll_stop $scen"
	log_step "$scen" drag-end
}

SCEN_S3() { # 对照：收起后等 60 s 再拖
	local scen=s3
	log_step "$scen" pre
	local tx ty px py
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.30}')"
	read px py <<< "$(lg2ph "$tx" "$ty")"
	U ". $DRVDST; osk_tap $px $py"; sleep 1.5
	log_step "$scen" focus
	U "wtype -k Escape"; sleep 1.5
	log_step "$scen" collapse
	echo "    等 60 s …"; sleep 60
	log_step "$scen" wait60
	local y1 y2 px2 py2 seg
	y1=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.80}'); y2=$(awk -v h="$LOG_H" 'BEGIN{printf "%d", h*0.10}')
	read px py <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y1")"
	read px2 py2 <<< "$(lg2ph "$(awk -v w="$LOG_W" 'BEGIN{printf "%d", w*0.5}')" "$y2")"
	U ". $DRVDST; osk_poll_start $scen"
	for seg in 1 2 3; do
		U ". $DRVDST; osk_drag $px $py $px2 $py2 50 16"
		log_step "$scen" "drag$seg"
	done
	U ". $DRVDST; osk_poll_stop $scen"
	log_step "$scen" drag-end
}

run_matrix() {
	mkdir -p "$OUT"
	echo "== 环境 =="
	S 'dpkg-query -W phoc phosh phosh-common phosh-osk-stevia 2>&1' \
		| sed 's/^/  /' | tee "$OUT/env-dpkg.txt"
	S 'sha256sum /usr/bin/phoc /usr/libexec/phosh /usr/bin/phosh-osk-stevia 2>/dev/null' | sed 's/^/  /' | tee -a "$OUT/env-dpkg.txt"
	local client; client=$(pick_client) || { echo "无客户端，中止"; return 2; }
	echo "  客户端 = $client（候选: $(tr '\n' ' ' < "$OUT/env-client.txt")）"
	U "wlr-randr" > "$OUT/env-randr.txt" 2>/dev/null
	probe_geometry "" "$OUT/env-randr.txt"
	echo "== helper =="
	deploy_helper || { echo "驱动脚本部署失败"; return 2; }
	start_helper "$((PHYS_W-1))" "$((PHYS_H-1))" >/dev/null
	local evdev; evdev=$(S "grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | head -1")
	[ -n "$evdev" ] && ok "uinput 触摸屏已枚举: $(basename "$evdev")" || { bad "uinput 设备未枚举"; cat /tmp/oskr73-virt.log 2>/dev/null; return 2; }
	U "udevadm info \"\$(grep -l oskr73-touch /sys/class/input/input*/name | head -1 | sed 's|/name||;s|.*input|/sys/class/input/input|')\" 2>/dev/null | grep -E 'ID_INPUT' " | sed 's/^/  /' | tee "$OUT/env-udev.txt"
	S "rm -rf /tmp/oskr73-$STAMP" >/dev/null
	ensure_unlocked || { echo "锁屏未解，中止"; return 2; }
	start_keepalive
	echo "== 场景（client=$client face=$FACE）=="
	launch_client "$client"
	local todo="${SCENARIO:-all}"
	case "$todo" in
		s1|all)  echo "-- s1 主场景 --";  SCEN_S1 ;;
		s1b|all) echo "-- s1b 阴性缺口 --"; SCEN_S1B ;;
		s2|all)  echo "-- s2 对照（未聚焦）--"; SCEN_S2 ;;
		s3|all)  echo "-- s3 对照（60s）--"; SCEN_S3 ;;
		s4) echo "-- s4 firefox（可选）--"; skip "s4 由 --scenario s4 显式跑" ;;
	esac
	stop_keepalive
	fetch_readings
	echo "== 判定（--check readings.log）=="
	check_readings "$OUT/readings.log"; local crc=$?
	# 收尾：关客户端窗口 + 清设备临时件（helper 保留给下一场景/下一面，收尾清理统一由 --cleanup 做）
	U "pkill -f oskr73-big.txt 2>/dev/null; pkill -x gnome-text-editor 2>/dev/null; pkill -x gtk4-demo 2>/dev/null" >/dev/null 2>&1
	echo "读数: $OUT/readings.log"
	return $crc
}

cleanup_device() {
	S "pkill -x oskr73-virt 2>/dev/null; pkill -f 'exec 3>/tmp/oskr73-fifo' 2>/dev/null; \
	   rm -f /tmp/oskr73-fifo /tmp/oskr73-virt /tmp/oskr73-virt.c /tmp/oskr73-drv.sh; \
	   rm -rf /tmp/oskr73-$STAMP /tmp/oskr73-big.txt; pkill -f 'while :; do wtype' 2>/dev/null" >/dev/null 2>&1
	S "pgrep -x oskr73-virt; ls /tmp/oskr73-* 2>/dev/null; grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null" \
		| sed 's/^/  残留: /'
	ok "设备临时件清理完成"
}

usage() { sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

while [ $# -gt 0 ]; do
	case "$1" in
		--face) FACE=$2; shift 2 ;;
		--scenario) SCENARIO=$2; shift 2 ;;
		--check) shift; check_readings "${1:?--check 需要读数文件}"; exit $? ;;
		--selftest) selftest; exit $? ;;
		--cleanup) cleanup_device; exit $? ;;
		--help|-h) usage ;;
		*) echo "未知参数: $1" >&2; usage ;;
	esac
done

if [ "$FACE" = "?" ]; then echo "run 模式必须 --face A|B|C" >&2; exit 2; fi
run_matrix
exit $?
