#!/bin/sh
# lisgd-test-swipe.sh — **设备侧**：起一只「测试用 lisgd」绑在本次注入建出来的 evdev 节点上，
# 投一次「视觉左缘向内滑」，回调用**部署中同一份** ELDEN_BACK_CMD_L/R（真的发 KEY_BACK）。
#
# 为什么需要它（route ①，phosh/archive/20261219-reports-old/t36-lisgd-automation-eval-20261201.md §2）：
# 部署中的 lisgd-edge-swipe 按**名字**绑物理触摸屏节点（启动时解析一次），而 uinput-touch
# 每次新建一个 evdev 节点 ⇒ 注入到不了它（2026-12-01/12-02 两次实测：靶子窗口在、手势 rc=0、
# lisgd 日志零触发）。所以另起一只 lisgd，用 ELDEN_TOUCH_NODE 绑到本次注入建立的虚拟节点上；
# 它用的仍是部署中那份 lisgd-edge-swipe（同一张方向/边表），回调仍是部署中那份
# `elden-swipe-back-left/right`（= 触觉 + KEY_BACK）⇒ 断言「窗口真的被手势关掉」这一层。
#
# 与 phosh/ux/scripts/lisgd-swipe-config-probe.sh 的分工（别混）：
#   probe   = **配置/映射层**：回调换成计数探针，按变换矩阵断言「哪条边/方向该触发哪侧」，可熄屏跑；
#   本脚本  = **端到端层**：回调用真实返回链，判据（窗口在不在）在宿主机侧。
#
# 用法（由 phosh/ux/scripts/gesture-apk-flows.sh 用 device-ctl put 上机后调用）：
#   sh lisgd-test-swipe.sh <transform 0|90|180|270> <WxH> <attach_ms> <steps> <x1>:<y1>:<x2>:<y2>
#   transform  透传给 lisgd-edge-swipe 的 ELDEN_TRANSFORM（必须 = 设备当前 transform）
#   几何        起手点/落点，面板 native 坐标（宿主按 transform 算好，见 edge_geom）
#
# 输出契约（宿主机按行解析；正常路径恰好两行）：
#   TEST-LISGD tr=<t> node=<path|none> lisgd=<ok|fail|skip> cleanup=<ok|failed> bak=<L>,<R> geom=<x1,y1,x2,y2>
#   TEST-TABLE tr=<t> <lisgd-edge-swipe 打出的手势表行>      （证据，不参与判定）
#   lisgd=skip ⇒ 注入节点没出现（没滑成）；cleanup=failed ⇒ 测试 lisgd 进程组没收干净（设备有孤儿）。
#
# 纪律：
#   * 只起/只杀**自己起的**进程（pid 记在 $TDIR，按进程组收；绝不 pkill -f 模式串）；
#   * 只写 $TDIR（默认 /tmp/elden-gaf-test-lisgd，每次先清自己那份）；
#   * **不碰部署中的实例**：不 stop/disable 系统服务、不写 /etc、不改任何配置；
#   * 收尾无条件：正常路径 kill + 复核，异常路径（信号/超时）靠 trap；再兜一层 PHASE_TTL 硬超时；
#   * 不需要图形会话（lisgd 直接读 evdev）⇒ 熄屏/锁屏也能跑。
set -u

PROG=lisgd-test-swipe
if [ "$#" -lt 5 ]; then
	echo "usage: $0 <transform 0|90|180|270> <WxH> <attach_ms> <steps> <x1>:<y1>:<x2>:<y2>" >&2
	exit 2
fi
TR=$1
GEOM=$2
ATTACH=$3
STEPS=$4
G=$5
W=${GEOM%x*}
H=${GEOM#*x}
case "$TR" in 0 | 90 | 180 | 270) ;; *) echo "$PROG: transform 必须是 0/90/180/270（现值 $TR）" >&2; exit 2 ;; esac
case "$W$H" in '' | *[!0-9]*) echo "$PROG: 几何必须是 WxH 数字（现值 $GEOM）" >&2; exit 2 ;; esac
case "$ATTACH$STEPS" in '' | *[!0-9]*) echo "$PROG: attach_ms/steps 必须是整数（现值 ${ATTACH}/${STEPS}）" >&2; exit 2 ;; esac
x1=${G%%:*}
rest=${G#*:}
y1=${rest%%:*}
rest=${rest#*:}
x2=${rest%%:*}
y2=${rest##*:}
case "$x1$y1$x2$y2" in '' | *[!0-9]*) echo "$PROG: 几何 '$G' 不是 x1:y1:x2:y2" >&2; exit 2 ;; esac

TDIR=${TEST_DIR:-/tmp/elden-gaf-test-lisgd}
# 硬 TTL：本脚本被外层 SIGKILL / SSH 断链时 EXIT trap 不跑，光靠 trap 会把测试 lisgd 留成孤儿
# （2026-12-01 的教训：外层 10 s 超时掐断，留下 3 个孤儿实例占着已消失的 event9）。
TTL=${TEST_TTL:-0}
case "$TTL" in '' | *[!0-9]*) TTL=0 ;; esac
[ "$TTL" -gt 0 ] || TTL=$((ATTACH / 1000 + 25))
UIT=${UINPUT_TOUCH:-/usr/local/bin/uinput-touch}
EDGE=${LISGD_EDGE_SWIPE:-/usr/local/bin/lisgd-edge-swipe}

for f in "$UIT" "$EDGE"; do
	[ -x "$f" ] || {
		echo "$PROG: 缺可执行件 $f" >&2
		exit 3
	}
done
if ! command -v lisgd >/dev/null 2>&1; then
	echo "$PROG: 设备上没有 lisgd（apt-get install -y lisgd）" >&2
	exit 3
fi

# 回调口径 = 部署中那一份：lisgd-edge-swipe 默认 /usr/local/bin/elden-swipe-back-left|right，
# 部署若在 /etc/conf.d/lisgd-edge-swipe 里改过，就必须照样带上（否则测的不是部署的手势链）。
# 只取这两个键（不 source 整份 conf：里面的 ELDEN_TRANSFORM 等会盖掉本次测试参数）。
CONF=${ELDEN_SWIPE_CONF:-/etc/conf.d/lisgd-edge-swipe}
conf_val() {
	[ -r "$CONF" ] || return 1
	sed -n "s/^[[:space:]]*$1=//p" "$CONF" 2>/dev/null | tail -1 | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//"
}
BAK_L=$(conf_val ELDEN_BACK_CMD_L || true)
BAK_R=$(conf_val ELDEN_BACK_CMD_R || true)
BAK_L=${BAK_L:-/usr/local/bin/elden-swipe-back-left}
BAK_R=${BAK_R:-/usr/local/bin/elden-swipe-back-right}
for f in "$BAK_L" "$BAK_R"; do
	[ -x "$f" ] || {
		echo "$PROG: 回调不可执行 $f（部署里 elden-swipe-back-* 不在位？）" >&2
		exit 3
	}
done

rm -rf "$TDIR"
mkdir -p "$TDIR" || exit 3

# 注入设备名（uinput-touch 固定用这个）；节点从 /proc/bus/input/devices 现读，不写死 eventN
VNAME=elden-virtual-touch
node_find() {
	awk -v n="$VNAME" '
		index($0, "N: Name=\"" n "\"") > 0 { hit = 1; next }
		hit && /^H: Handlers=/ { for (i = 1; i <= NF; i++) if ($i ~ /^event/) { print "/dev/input/" $i; exit } }
	' /proc/bus/input/devices
}

group_alive() { [ -n "${1:-}" ] && kill -0 -- "-$1" 2>/dev/null; }

kill_lisgd() {
	_p=$(cat "$TDIR/lisgd.pid" 2>/dev/null || true)
	[ -n "$_p" ] || return 0
	kill -TERM -- "-$_p" 2>/dev/null || kill -TERM "$_p" 2>/dev/null || true
	_i=0
	while group_alive "$_p" && [ "$_i" -lt 30 ]; do
		sleep 0.1
		_i=$((_i + 1))
	done
	if group_alive "$_p"; then
		echo "$PROG: 警告 测试 lisgd 进程组(leader=$_p) 未在 3s 内退出 ⇒ KILL 整组" >&2
		kill -KILL -- "-$_p" 2>/dev/null || true
		sleep 0.2
	fi
	if group_alive "$_p"; then
		echo "$PROG: 错误 收尾失败，进程组 leader=$_p 仍在（pid 文件保留 $TDIR/lisgd.pid）" >&2
		return 1
	fi
	rm -f "$TDIR/lisgd.pid"
	return 0
}

trap 'kill_lisgd || true' EXIT INT TERM

# ① 起注入进程（hold-swipe：先建设备、在 attach 窗口里等 daemon 绑上来，再滑）
env VS_W="$W" VS_H="$H" "$UIT" hold-swipe "$x1" "$y1" "$x2" "$y2" "$ATTACH" "$STEPS" \
	>"$TDIR/uit.log" 2>&1 &
upid=$!

# ② 等虚拟节点出现（上限 = attach − 1.5 s，留出起 lisgd 的时间）
node=""
limit=$((ATTACH - 1500))
[ "$limit" -lt 1000 ] && limit=1000
waited=0
while [ "$waited" -lt "$limit" ]; do
	node=$(node_find)
	[ -n "$node" ] && break
	sleep 0.1
	waited=$((waited + 100))
done
if [ -z "$node" ]; then
	wait "$upid" 2>/dev/null || true
	echo "TEST-LISGD tr=$TR node=none lisgd=skip cleanup=ok bak=$BAK_L,$BAK_R geom=$x1,$y1,$x2,$y2"
	echo "$PROG: 等 ${limit}ms 没等到 $VNAME 的 evdev 节点（注入日志 $TDIR/uit.log）" >&2
	exit 0
fi

# ③ 在 attach 窗口内起测试 lisgd（绑本次虚拟节点 + 部署的回调 + 指定 transform）
# setsid：自成进程组（收尾按组杀）；timeout：硬 TTL（外层被 SIGKILL 时这一层仍会收掉它）。
setsid timeout -k 2 "$TTL" env \
	ELDEN_TOUCH_NODE="$node" ELDEN_SCREEN_GEOM="$GEOM" ELDEN_TRANSFORM="$TR" \
	ELDEN_BACK_CMD_L="$BAK_L" \
	ELDEN_BACK_CMD_R="$BAK_R" \
	"$EDGE" >"$TDIR/lisgd.log" 2>&1 &
lpid=$!
echo "$lpid" >"$TDIR/lisgd.pid"
sleep 1

lisgd_ok=fail
if grep -q '手势表 transform=' "$TDIR/lisgd.log" 2>/dev/null; then
	lisgd_ok=ok
fi

# ④ 等这次注入跑完（hold-swipe 自己会退出：滑完就 exit），再给回调一点时间
wait "$upid" 2>/dev/null || true
sleep 1

cleanup=ok
kill_lisgd || cleanup=failed
echo "TEST-LISGD tr=$TR node=$node lisgd=$lisgd_ok cleanup=$cleanup bak=$BAK_L,$BAK_R geom=$x1,$y1,$x2,$y2"
grep -m1 '手势表 transform=' "$TDIR/lisgd.log" 2>/dev/null |
	sed -e "s/^/TEST-TABLE tr=$TR /" || true
if [ "$lisgd_ok" != ok ]; then
	echo "$PROG: 警告 测试 lisgd 没起来（日志 $TDIR/lisgd.log）" >&2
fi

exit 0
