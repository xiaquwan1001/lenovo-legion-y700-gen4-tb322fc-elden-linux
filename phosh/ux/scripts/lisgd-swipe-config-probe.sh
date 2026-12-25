#!/bin/sh
# lisgd-swipe-config-probe.sh — **设备侧**：起一只「测试用 lisgd」，注入指定几何的滑动，
# 回报每条手势回调被调用了几次。用来把 T36 的「配置/映射层」变成机器判据
# （判据口径 = phosh/archive/20261219-reports-old/t36-lisgd-automation-eval-20261201.md §2 路线 B）。
#
# 为什么需要它：部署中的 lisgd-edge-swipe 按**名字**绑定物理触摸屏节点（启动时解析一次），
# 而 uinput-touch 每次新建一个 evdev 节点 ⇒ 注入到不了它（2026-12-01 实测：靶子窗口在、
# 手势 rc=0、lisgd 日志零触发）。所以只能另起一只 lisgd，用 ELDEN_TOUCH_NODE 绑到
# 本次注入建立的虚拟节点上；它用的仍是**部署中那份手势表生成逻辑**（lisgd-edge-swipe），
# 因此验的正是「transform → 物理边/方向档 → 回调」这一层。
#
# 用法（由 phosh/ux/scripts/gesture-apk-flows.sh 的 back-swipe-config 用 device-ctl put 上机后调用）：
#   sh lisgd-swipe-config-probe.sh <transform> <WxH> <attach_ms> <steps> <x1>:<y1>:<x2>:<y2> [更多几何…]
#   transform  0|90|180|270（透传给 lisgd-edge-swipe 的 ELDEN_TRANSFORM）
#   每个「几何」= 一个 phase：它占一个独立的注入设备 + 一只独立的测试 lisgd（计数每 phase 归零）
#
# 输出契约（宿主机按行解析；每 phase 恰好一行 PROBE）：
#   PROBE tr=<t> phase=<n> node=<path|none> lisgd=<ok|fail> L=<n> R=<n> cleanup=<ok|failed> geom=<x1,y1,x2,y2>
#   PROBE-TABLE tr=<t> phase=<n> <lisgd-edge-swipe 打出的手势表行>   （证据，不参与判定）
#
# 纪律：
#   * 只起/只杀**自己起的**进程（pid 记在 $TDIR，绝不 pkill -f 模式串）；
#   * 只写 $TDIR（默认 /tmp/elden-gaf-probe，每次运行先清空自己那份）；
#   * 不需要图形会话（lisgd 直接读 evdev，不碰 Wayland）⇒ 熄屏/锁屏也能跑；
#   * 必须能在 60 s 内跑完 7 个 phase 量级（attach 窗口决定总时长）。
set -u

PROG=lisgd-swipe-config-probe
if [ "$#" -lt 5 ]; then
	echo "usage: $0 <transform 0|90|180|270> <WxH> <attach_ms> <steps> <x1>:<y1>:<x2>:<y2> [...]" >&2
	exit 2
fi
TR=$1
GEOM=$2
ATTACH=$3
STEPS=$4
shift 4
W=${GEOM%x*}
H=${GEOM#*x}
case "$TR" in 0 | 90 | 180 | 270) ;; *) echo "$PROG: transform 必须是 0/90/180/270（现值 $TR）" >&2; exit 2 ;; esac
case "$W$H" in '' | *[!0-9]*) echo "$PROG: 几何必须是 WxH 数字（现值 $GEOM）" >&2; exit 2 ;; esac
case "$ATTACH" in '' | *[!0-9]*) echo "$PROG: attach_ms 必须是整数（现值 $ATTACH）" >&2; exit 2 ;; esac
case "$STEPS" in '' | *[!0-9]*) echo "$PROG: steps 必须是整数（现值 $STEPS）" >&2; exit 2 ;; esac

TDIR=${PROBE_DIR:-/tmp/elden-gaf-probe}
# 每个 phase 的测试 lisgd 都套一层**硬 TTL**（超时自己 TERM 掉 supervisor ⇒ 它也带走 lisgd）。
# 为什么必须有：本脚本被 SIGKILL / SSH 断链时 EXIT trap 不跑，光靠 trap 会把测试 lisgd 留成孤儿
# （2026-12-01 实测：头几次试验被外层 10 s 超时杀掉，留下 3 个孤儿实例，还占着已消失的 event9）。
PHASE_TTL=${PHASE_TTL:-0}
case "$PHASE_TTL" in '' | *[!0-9]*) PHASE_TTL=0 ;; esac
[ "$PHASE_TTL" -gt 0 ] || PHASE_TTL=$((ATTACH / 1000 + 25))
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

rm -rf "$TDIR"
mkdir -p "$TDIR" || exit 3

# 探针回调：lisgd 用 fork+exec（不经 shell）执行命令 ⇒ 必须是可执行脚本，且左右各一个
# （回调不带参数，只能靠「哪个文件」区分左右）。
for side in L R; do
	cat >"$TDIR/probe-$side.sh" <<EOF
#!/bin/sh
printf '%s\n' "\$(date +%s%N)" >> "$TDIR/probe-$side.log"
EOF
	chmod 755 "$TDIR/probe-$side.sh"
done

# 注入设备名（uinput-touch 固定用这个）；节点从 /proc/bus/input/devices 现读，不写死 eventN
VNAME=elden-virtual-touch
node_find() {
	awk -v n="$VNAME" '
		index($0, "N: Name=\"" n "\"") > 0 { hit = 1; next }
		hit && /^H: Handlers=/ { for (i = 1; i <= NF; i++) if ($i ~ /^event/) { print "/dev/input/" $i; exit } }
	' /proc/bus/input/devices
}
cnt() { # cnt L|R
	[ -f "$TDIR/probe-$1.log" ] || {
		echo 0
		return
	}
	_n=$(grep -c . "$TDIR/probe-$1.log" 2>/dev/null || true)
	echo "${_n:-0}"
}

# 组在不在（$1 = 组长 pid = setsid 起来的那个 pid；负数 = 整个进程组）
group_alive() { [ -n "${1:-}" ] && kill -0 -- "-$1" 2>/dev/null; }

kill_lisgd() { # kill_lisgd <phase> —— 按**进程组**收尾（supervisor + lisgd 一起），并核实组真的没了
	_p=$(cat "$TDIR/lisgd-$1.pid" 2>/dev/null || true)
	[ -n "$_p" ] || return 0
	kill -TERM -- "-$_p" 2>/dev/null || kill -TERM "$_p" 2>/dev/null || true
	_i=0
	while group_alive "$_p" && [ "$_i" -lt 30 ]; do
		sleep 0.1
		_i=$((_i + 1))
	done
	if group_alive "$_p"; then
		echo "$PROG: 警告 phase=$1 的进程组(leader=$_p) 未在 3s 内退出 ⇒ KILL 整组" >&2
		kill -KILL -- "-$_p" 2>/dev/null || true
		sleep 0.2
	fi
	if group_alive "$_p"; then
		echo "$PROG: 错误 phase=$1 收尾失败，进程组 leader=$_p 仍在（pid 文件保留）" >&2
		return 1
	fi
	rm -f "$TDIR/lisgd-$1.pid"
	return 0
}

# 收尾只按自己的 pid 文件杀（绝不 pkill -f）
trap 'for _f in "$TDIR"/lisgd-*.pid; do [ -e "$_f" ] || continue; kill_lisgd "$(basename "$_f" .pid | sed -e "s/^lisgd-//")"; done' EXIT INT TERM

phase=0
for g in "$@"; do
	phase=$((phase + 1))
	# 每 phase 计数归零（L/R 都清），保证「本 phase 的回调次数」不是累计值
	rm -f "$TDIR/probe-L.log" "$TDIR/probe-R.log"
	x1=${g%%:*}
	rest=${g#*:}
	y1=${rest%%:*}
	rest=${rest#*:}
	x2=${rest%%:*}
	y2=${rest##*:}
	case "$x1$y1$x2$y2" in '' | *[!0-9]*) echo "$PROG: 几何 '$g' 不是 x1:y1:x2:y2" >&2; exit 2 ;; esac

	# ① 起注入进程（hold-swipe：先建设备、在 attach 窗口里等 daemon 绑上来，再滑）
	env VS_W="$W" VS_H="$H" "$UIT" hold-swipe "$x1" "$y1" "$x2" "$y2" "$ATTACH" "$STEPS" \
		>"$TDIR/uit-$phase.log" 2>&1 &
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
		echo "PROBE tr=$TR phase=$phase node=none lisgd=skip L=0 R=0 geom=$x1,$y1,$x2,$y2"
		echo "$PROG: phase=$phase 等 ${limit}ms 没等到 $VNAME 的 evdev 节点（注入进程日志 $TDIR/uit-$phase.log）" >&2
		wait "$upid" 2>/dev/null || true
		continue
	fi

	# ③ 在 attach 窗口内起测试 lisgd（绑本次的虚拟节点 + 探针回调 + 指定 transform）
	# setsid：让这一只测试 lisgd 自成进程组（kill 时按组杀，supervisor + lisgd 一起走）；
	# timeout：硬 TTL（本脚本被外面 SIGKILL 时，这一层仍会把 supervisor 收掉 ⇒ 不留孤儿）。
	setsid timeout -k 2 "$PHASE_TTL" env \
		ELDEN_TOUCH_NODE="$node" ELDEN_SCREEN_GEOM="$GEOM" ELDEN_TRANSFORM="$TR" \
		ELDEN_BACK_CMD="$TDIR/probe-L.sh" \
		ELDEN_BACK_CMD_L="$TDIR/probe-L.sh" \
		ELDEN_BACK_CMD_R="$TDIR/probe-R.sh" \
		"$EDGE" >"$TDIR/lisgd-$phase.log" 2>&1 &
	lpid=$!
	echo "$lpid" >"$TDIR/lisgd-$phase.pid"
	sleep 1

	lisgd_ok=fail
	if grep -q '手势表 transform=' "$TDIR/lisgd-$phase.log" 2>/dev/null; then
		lisgd_ok=ok
	fi

	# ④ 等这次注入跑完（hold-swipe 自己会退出），再给 lisgd 一点收尾时间
	wait "$upid" 2>/dev/null || true
	sleep 1

	L=$(cnt L)
	R=$(cnt R)
	cleanup=ok
	kill_lisgd "$phase" || cleanup=failed
	echo "PROBE tr=$TR phase=$phase node=$node lisgd=$lisgd_ok L=$L R=$R cleanup=$cleanup geom=$x1,$y1,$x2,$y2"
	grep -m1 '手势表 transform=' "$TDIR/lisgd-$phase.log" 2>/dev/null |
		sed -e "s/^/PROBE-TABLE tr=$TR phase=$phase /" || true
	if [ "$lisgd_ok" != ok ]; then
		echo "$PROG: 警告 phase=$phase 测试 lisgd 没起来（日志 $TDIR/lisgd-$phase.log）" >&2
	fi
done

exit 0
