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
#   重启前/后各有一道闸（见 phosh/reports/osk-repro-stock-r73-20261210.md §1 与 session-restarts.log）。
#
# 判据：OSK 状态唯一真值 = `busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0
#   sm.puri.OSK0 Visible`；拖拽期间由设备侧 poller 以 ~0.15 s 间隔稠密采样，任何人眼/截图只作旁证。
# 截图 = grim（任务书要求）；每张先 rm（PITFALLS #892 是 D-Bus Screenshot 的坑，grim 无此坑，
#   但保留 rm 以防 fallback 到 D-Bus）。
#
# 用法:
#   phosh/stevia/scripts/osk-retrigger-probe.sh --face A|B|C            # 跑全部场景（须在 device-lock 内）
#   phosh/stevia/scripts/osk-retrigger-probe.sh --face A --scenario s1  # 只跑一个场景
#   phosh/stevia/scripts/osk-retrigger-probe.sh --check <readings.log>  # 对读数判「拖拽期间 OSK 是否弹起」
#   phosh/stevia/scripts/osk-retrigger-probe.sh --selftest              # 离线自证：造红 + 造绿（不动设备）
#   phosh/stevia/scripts/osk-retrigger-probe.sh --help
# 退出码: 0 = 通过/判定完成; 1 = 有 FAIL 或判「复现（红）」; 2 = 用法/环境错
# 依赖: device/scripts/lib-ssh.sh；设备侧 cc / grim(或 gdbus+ImageMagick) / wtype / busctl / wlr-randr
# 产物: device/out/osk-repro-r73/<run>/  （readings.log、vis-*.log、截图、journal 片段、env 读数）
set -u
ROOT=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh" 2>/dev/null || { echo "缺 device/scripts/lib-ssh.sh" >&2; exit 2; }
UID_=${DEV_UID:-1001}
UNAME_=${DEV_USER:-xuqianhui1001}
STAMP=$(date +%Y%m%d-%H%M%S)
OUT=$ROOT/device/out/osk-repro-r73/${OSK_RUN:-run-$STAMP}
FACE="?"
SCENARIO="all"
PASS=0; FAIL=0; SKIP=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
skip() { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }
rc()   { [ "$FAIL" -eq 0 ]; }

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
teardown_screen() {
	local tout rc=0
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		echo "  FAIL  screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
		FAIL=$((FAIL+1))
		return 4
	fi
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || rc=$?
	mkdir -p "$OUT" 2>/dev/null || true
	printf '%s\n' "$tout" > "$OUT/screen-teardown.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | sed 's/^/  /'
	if [ "$rc" = 0 ]; then ok "screen_teardown=PASS (drm_dpms=Off)"; else bad "screen_teardown=FAIL rc=$rc"; fi
	return "$rc"
}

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
	map_selftest || rc_all=1
	return $rc_all
}

# 坐标映射自证（离线）：锚点 = 2026-12-10 实测三点（页内 client + wl_touch surface-local）；
# 阴性对照 = 旧映射（漏镜像）在屏幕下半部会偏出 1000+ px，必须被认出来。
map_selftest() {
	local rc_all=0 got N=1904
	NAT_W=1904; NAT_H=3040; SCALE=3; TRANSFORM=270
	map_eq() { # map_eq <fn> <a> <b> <expect_x> <expect_y> <tol> <说明>
		local out x y
		out=$("$1" "$2" "$3"); x=${out% *}; y=${out#* }
		if [ $(( x > $4 ? x-$4 : $4-x )) -le "$6" ] && [ $(( y > $5 ? y-$5 : $5-y )) -le "$6" ]; then
			ok "$7: $1($2,$3) = ($x,$y)"
		else bad "$7: $1($2,$3) = ($x,$y) 期望 ($4,$5)±$6"; return 1; fi
	}
	map_eq ph2lg 960 1500 500 315 2 "锚点1" || rc_all=1
	map_eq ph2lg 1544 2400 800 120 2 "锚点2" || rc_all=1
	map_eq ph2lg 1067 330 110 279 2 "锚点3" || rc_all=1
	map_eq lg2ph 500 315 959 1500 3 "逆映射1" || rc_all=1
	# 往返（整屏网格，容差 2 px）
	local i j rt bad_rt=0
	for i in 50 300 600 900; do for j in 50 200 400 600; do
		got=$(lg2ph $i $j); rt=$(ph2lg ${got% *} ${got#* })
		[ "$(( ${rt% *} > i ? ${rt% *}-i : i-${rt% *} ))" -le 2 ] && \
		[ "$(( ${rt#* } > j ? ${rt#* }-j : j-${rt#* } ))" -le 2 ] || { bad_rt=1; echo "    往返失败 ($i,$j)→$got→$rt"; }
	done; done
	[ $bad_rt -eq 0 ] && ok "往返 lg2ph/ph2lg（16 点，容差 2 px）" || { bad "往返映射不一致"; rc_all=1; }
	# 阴性对照：漏镜像的旧映射把屏幕底部（ly=600）映射到 nat_x=1800，正确值应是 104
	local newx oldx
	newx=$(lg2ph 500 600 | cut -d' ' -f1); oldx=$(( 600*3 ))
	if [ "$newx" -le 120 ] && [ $(( oldx - newx )) -gt 1000 ]; then
		ok "阴性对照: 屏幕底部 ly=600 新映射 nat_x=$newx，旧（漏镜像）映射=$oldx ⇒ 判别力成立"
	else bad "阴性对照失败: new=$newx old=$oldx"; rc_all=1; fi
	TRANSFORM=0
	map_eq lg2ph 500 600 1500 1800 1 "transform=0 直映射（未旋转屏）" || rc_all=1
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

start_helper() { # 幂等：已有健康 helper 就不动（重启 helper 会让在跑 phoc 抱死 inode，必须跟着 restart greetd —— 总管 17:19Z 实测）。
  # fifo 必须 666：S(root) mkfifo = 0644 ⇒ 会话用户 printf > fifo = EACCES，tap/drag 全空操作（17:11 前整场 thus 空转）。
	S --stdin 30 <<EOS
if pgrep -x oskr73-virt >/dev/null 2>&1 && [ -p /tmp/oskr73-fifo ]; then
	chmod 666 /tmp/oskr73-fifo
	echo HELPER=KEEP
else
	pkill -x oskr73-virt 2>/dev/null
	pkill -f "exec 3>/tmp/oskr73-fifo" 2>/dev/null
	sleep 0.5
	rm -f /tmp/oskr73-fifo
	mkfifo /tmp/oskr73-fifo
	chmod 666 /tmp/oskr73-fifo
	setsid sh -c "exec 3>/tmp/oskr73-fifo; sleep infinity" >/dev/null 2>&1 &
	setsid /tmp/oskr73-virt $1 $2 </tmp/oskr73-fifo >/tmp/oskr73-virt.log 2>&1 &
	sleep 1.5
	printf "u\n" > /tmp/oskr73-fifo 2>/dev/null
	echo HELPER=FRESH
fi
echo "DEVICES=\$(grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | wc -l)"
echo "PHOCFD=\$(readlink /proc/\$(pgrep -x phoc)/fd/* 2>/dev/null | grep -o 'input[0-9]*' | sort -u | tr '\n' ' ')"
echo "CURN=\$(grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | sed 's|.*/\(input[0-9]*\)/name|\1|')"
EOS
}

# ---------- 屏幕几何（native/缓冲/逻辑 + Transform 旋转的触摸映射） ----------
probe_geometry() {
	local out=${1:-$OUT/env-randr.txt}
	echo "  wlr-randr: $(head -3 "$out" 2>/dev/null | tr '\n' ' ' | cut -c1-120)"
	read -r NAT_W NAT_H <<< "$(grep -oE '[0-9]+x[0-9]+ px' "$out" | head -1 | sed 's/ px//' | tr x ' ')"
	SCALE=$(sed -n 's/^ *Scale: \([0-9.]*\)$/\1/p' "$out" | head -1)
	[ -n "${NAT_W:-}" ] || { NAT_W=1904; NAT_H=3040; echo "  WARN: wlr-randr 解析失败，回退 1904x3040"; }
	[ -n "${SCALE:-}" ] || SCALE=3
	# 实际渲染缓冲（已含 Transform 旋转）——grim 的宽高才是可见面
	read -r BUF_W BUF_H <<< "$(U "rm -f /tmp/oskr73-buf.png; grim /tmp/oskr73-buf.png" >/dev/null 2>&1; S "identify -format '%w %h' /tmp/oskr73-buf.png" 2>/dev/null)"
	[ -n "${BUF_W:-}" ] || { BUF_W=$NAT_W; BUF_H=$NAT_H; echo "  WARN: grim 缓冲探测失败，回退 native"; }
	LOG_W=$(awk -v w="$BUF_W" -v s="$SCALE" 'BEGIN{printf "%d", (w/s)+0.5}')
	LOG_H=$(awk -v h="$BUF_H" -v s="$SCALE" 'BEGIN{printf "%d", (h/s)+0.5}')
	[ "$BUF_H" -gt "$BUF_W" ] && ROTATED=0 || ROTATED=1
	TRANSFORM=$(sed -n 's/^ *Transform: \([0-9]*\)$/\1/p' "$out" 2>/dev/null | head -1)
	[ -n "${TRANSFORM:-}" ] || TRANSFORM=0
	echo "  native=${NAT_W}x${NAT_H} 缓冲=${BUF_W}x${BUF_H} scale=$SCALE 逻辑=${LOG_W}x${LOG_H} rotated=$ROTATED transform=$TRANSFORM"
}
# 触摸坐标映射（2026-12-10 第七十四轮标定，PITFALLS #895）：**Transform 270 下 x 轴带镜像**，
# nat_x = NAT_W - ly·scale（不是 ly·scale）。旧写法漏了这个镜像 ⇒ 点屏幕顶部实际落到接近底部
# ⇒ 「Firefox 不响应触摸」是本脚本的假象（报告 device/reports/firefox-touch-injection-r74-20261210.md）。
# 标定数据（页内 client 坐标 + WAYLAND_DEBUG 的 wl_touch 坐标，见报告 §2）：
#   注入 nat(960,1500)  ⇒ 屏幕逻辑 (500,315)
#   注入 nat(1544,2400) ⇒ 屏幕逻辑 (800,120)
#   注入 nat(1067,330)  ⇒ 屏幕逻辑 (110,279)
# 90/180 两档是按同一套轴互换推出来的，**本机未标定**（只跑过 270 与 0），别当已验证用。
lg2ph() { # 逻辑屏幕坐标 → uinput native 坐标
	awk -v lx="$1" -v ly="$2" -v s="$SCALE" -v tf="${TRANSFORM:-0}" -v nw="${NAT_W:-1904}" -v nh="${NAT_H:-3040}" \
		'BEGIN{ if (tf==270) printf "%d %d", nw-(ly*s)+0.5, (lx*s)+0.5;
		        else if (tf==180) printf "%d %d", nw-(lx*s)+0.5, nh-(ly*s)+0.5;
		        else if (tf==90)  printf "%d %d", (ly*s)+0.5, nh-(lx*s)+0.5;
		        else              printf "%d %d", (lx*s)+0.5, (ly*s)+0.5 }'
}
ph2lg() { # uinput native 坐标 → 逻辑屏幕坐标（lg2ph 的逆）
	awk -v px="$1" -v py="$2" -v s="$SCALE" -v tf="${TRANSFORM:-0}" -v nw="${NAT_W:-1904}" -v nh="${NAT_H:-3040}" \
		'BEGIN{ if (tf==270) printf "%d %d", (py/s)+0.5, ((nw-px)/s)+0.5;
		        else if (tf==180) printf "%d %d", ((nw-px)/s)+0.5, ((nh-py)/s)+0.5;
		        else if (tf==90)  printf "%d %d", ((nh-py)/s)+0.5, (px/s)+0.5;
		        else              printf "%d %d", (px/s)+0.5, (py/s)+0.5 }'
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

gate_session() { # 会话就绪闸（★不用亮度阈值 —— 0.2281 是默认青绿壁纸不是锁屏；总管 17:16Z 实测 LockedHint=no）
	local sid hint vis m
	local rows
	rows=$(S "loginctl list-sessions --no-legend 2>/dev/null")
	sid=$(printf '%s\n' "$rows" | awk -v u="$UNAME_" '$3==u{print $1; exit}')
	hint=$(S "loginctl show-session ${sid:-0} -p LockedHint 2>/dev/null")
	vis=$(U "busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible" 2>/dev/null)
	m=$(shot_mean gate "gate")
	echo "  session gate: sid=${sid:-无} ${hint:-LockedHint=?} Visible=${vis:-ERR} 截图均值=${m:-无}（仅记录不作闸）"
	[ -n "$sid" ] && echo "$hint" | grep -q LockedHint && [ -n "$vis" ]
}

start_keepalive() { U "nohup sh -c 'while :; do wtype -k Shift_L 2>/dev/null; sleep 4; done' >/dev/null 2>&1 &" >/dev/null 2>&1; }
stop_keepalive()  { S --stdin 15 <<'EOS'
pkill -f "while :; do wtype" 2>/dev/null
true
EOS
}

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
	U "wtype -k Escape" >/dev/null 2>&1; sleep 1  # 关掉可能开着的快捷面板/弹层
	# 1) 聚焦文本区（点编辑器中部；★此 tap 同时是触摸映射与客户端的正向对照：OSK 必须弹起）
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.45}')"
	read px py <<< "$(lg2ph "$tx" "$ty")"
	U ". $DRVDST; osk_tap $px $py"; sleep 2
	log_step "$scen" focus
	# 正向对照未弹时换点重试一次（可能落在标题栏/弹层上）
	if ! U ". $DRVDST; osk_vis" 2>/dev/null | grep -q true; then
		read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.35, h*0.55}')"
		read px py <<< "$(lg2ph "$tx" "$ty")"
		U ". $DRVDST; osk_tap $px $py"; sleep 2
		log_step "$scen" focus-retry
	fi
	# ★正向对照硬闸（2026-12-10 第七十三轮教训：对照不过时后面的 false 是「输入未达」，不是行为阴性）
	if ! U ". $DRVDST; osk_vis" 2>/dev/null | grep -q true; then
		bad "s1 正向对照未过（tap 未使 OSK 弹起）⇒ 本面读数无效，按 SKIP 记，不许当阴性引用"
		return 1
	fi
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
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.45}')"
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
	read tx ty <<< "$(awk -v w="$LOG_W" -v h="$LOG_H" 'BEGIN{printf "%d %d", w*0.5, h*0.45}')"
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
	local hlp; hlp=$(start_helper "$((NAT_W-1))" "$((NAT_H-1))")
	echo "  $hlp" | tr '\n' ' '; echo
	echo "$hlp" >> "$OUT/env-udev.txt"
	if echo "$hlp" | grep -q "HELPER=FRESH"; then
		bad "helper 是新起的 ⇒ 运行中 phoc 必然抱死 inode，本面读数无效（须先起 helper 再 restart greetd）"
		return 2
	fi
	local evdev; evdev=$(S "grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null | head -1")
	if [ -n "$evdev" ]; then
		ok "uinput 触摸屏在位: $(basename "$evdev")（phoc fd 与当前 inputN 同 inode 才有输入通路，见上行 PHOCFD/CURN）"
	else
		bad "uinput 设备未枚举"; return 2
	fi
	U "udevadm info \"\$(grep -l oskr73-touch /sys/class/input/input*/name | head -1 | sed 's|/name||;s|.*input|/sys/class/input/input|')\" 2>/dev/null | grep -E 'ID_INPUT' " | sed 's/^/  /' | tee "$OUT/env-udev.txt"
	S "rm -rf /tmp/oskr73-$STAMP" >/dev/null
	gate_session || { echo "会话就绪闸未过（sid/LockedHint/Visible）"; return 2; }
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
	# 收尾统一屏态终态：熄屏 + 读回 drm_dpms=Off（防亮屏过夜）
	teardown_screen || crc=1
	echo "读数: $OUT/readings.log"
	return $crc
}

prepare_only() { # 只部署/校验注入器（helper + 设备侧驱动），不跑任何场景 —— 给 osk-face-run.sh 一类外部驱动复用
	OUT=$ROOT/device/out/osk-repro-r73/prepare; mkdir -p "$OUT"
	deploy_helper || { echo "驱动脚本部署/编译失败" >&2; return 2; }
	probe_geometry "$OUT/env-randr.txt" 2>/dev/null || true
	U "wlr-randr" > "$OUT/env-randr.txt" 2>/dev/null
	probe_geometry "$OUT/env-randr.txt"
	start_helper "$((NAT_W-1))" "$((NAT_H-1))" | sed 's/^/  /'
	echo "  DRVDST=$DRVDST  NAT=${NAT_W}x${NAT_H} ROTATED=${ROTATED:-0}"
}

cleanup_device() {
	S --stdin 30 <<'EOS'
pkill -x oskr73-virt 2>/dev/null
pkill -f "exec 3>/tmp/oskr73-fifo" 2>/dev/null
rm -f /tmp/oskr73-fifo /tmp/oskr73-virt /tmp/oskr73-virt.c /tmp/oskr73-drv.sh /tmp/oskr73-last.png
rm -rf /tmp/oskr73-2026* /tmp/oskr73-big.txt
pkill -f "while :; do wtype" 2>/dev/null
true
EOS
	S "pgrep -x oskr73-virt; grep -l oskr73-touch /sys/class/input/input*/name 2>/dev/null; ps -eo args | grep -c '[e]xec 3>/tmp/oskr73-fifo'" \
		| sed 's/^/  残留检查: /'
	ok "设备临时件清理完成"
	# 收尾统一屏态终态：--cleanup 是正式收尾入口，同样要熄屏并读回 dpms=Off
	local trc=0
	teardown_screen || trc=$?
	return "$trc"
}

usage() { sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

while [ $# -gt 0 ]; do
	case "$1" in
		--face) FACE=$2; shift 2 ;;
		--scenario) SCENARIO=$2; shift 2 ;;
		--check) shift; echo "screen_teardown=N/A (host-only 读数判定，无 Linux 面板)"; check_readings "${1:?--check 需要读数文件}"; exit $? ;;
		--selftest) echo "screen_teardown=N/A (host-only selftest，无 Linux 面板)"; selftest; exit $? ;;
		--prepare) prepare_only; exit $? ;;
		--cleanup) cleanup_device; exit $? ;;
		--help|-h) usage ;;
		*) echo "未知参数: $1" >&2; usage ;;
	esac
done

if [ "$FACE" = "?" ]; then echo "run 模式必须 --face A|B|C" >&2; exit 2; fi
run_matrix
exit $?
