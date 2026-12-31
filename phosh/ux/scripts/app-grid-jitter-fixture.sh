#!/bin/bash
# app-grid-jitter-fixture.sh — App 网格首滑抖动夹具的 host driver（草案 §8.2 / P0-3）。
#
# 用法：
#   phosh/ux/scripts/app-grid-jitter-fixture.sh run --arm <stock|2007only|607only|bothfixes> \
#        --case <C1|C2|N0|N1|N2|N3|N4> --rounds N --allow-input [--out DIR] [--geom "mw mh t s"]
#   phosh/ux/scripts/app-grid-jitter-fixture.sh --dry-run --arm bothfixes --case C2 --rounds 3
#   phosh/ux/scripts/app-grid-jitter-fixture.sh --selftest      # 离线桩自检（绝不碰设备）
#
# 一轮做什么（草案 §2.3「顺序约定」+ §2.2）：
#   重建干净会话（loginctl terminate-user + restart greetd，等 phoc=phosh=1 连续 3 s）
#   → 上滑解锁 → 等 3 s → Super(125) 进 overview → 等 2.5 s → grab before.png → 静置 1 s
#   → 设备侧跑 app-grid-jitter-round.sh（trace + 采集 + 注入，见该文件）
#   → 等 1 s → grab after.png → 取回证据 → 跑 app-grid-jitter-analyze.py
# 「首滑」语义靠**每轮重建会话**保证（N4 二次滑除外：同会话再滑一次）。
#
# 纪律：
#   * **注入类用例必须 `--allow-input`**（照 ux-capture.sh；N0 静置不注入）。
#   * 设备访问一律经 `device-ctl` + `device-lock.sh`；进程判断一律 `ps -eo comm | grep -cx`
#     （设备侧脚本里做；driver 只转发）。
#   * 路径全部由 `$(dirname "$0")`/仓根派生，**不硬编码家目录/用户名/序列号**；
#     设备桌面用户名从 `getent passwd $DEV_UID` 现查（DEV_UID 可覆盖，默认 1001）。
#   * `--dry-run` / `--selftest` 不碰设备（dry-run 只打印将执行的每条命令）。
#   * 坐标换算**唯一实现** = `device-ctl` 的 `touch_native()`：这里用它的离线接缝
#     `DEVICE_CTL_GEOM` 把几何灌进去再取它算出的面板原生坐标（口径与 device/scripts/touch-calib.sh 同），
#     自己**不**再写一遍 Transform 270 公式。
#
# 退出码：0 全轮跑完（逐轮 VERDICT 见 summary.txt）；1 前置/执行失败；2 用法错误；
#         3 缺 --allow-input（注入类用例）；4 有轮次 VERDICT=SKIP 或 FAIL（仍是「跑完了」，看 summary）。
set -u

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)

DEVICE_CTL=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
LOCK_SH=${LOCK_SH:-$ROOT/device/scripts/device-lock.sh}
ANALYZE=${ANALYZE_PY:-$ROOT/phosh/ux/scripts/app-grid-jitter-analyze.py}
ROUND_SH=${ROUND_SH:-$ROOT/phosh/ux/scripts/app-grid-jitter-round.sh}
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
CAPTURE_LOCAL=${CAPTURE_LOCAL:-$ROOT/phosh/scripts/tools/jitter-capture}
OUTROOT=${FIXTURE_OUTROOT:-$ROOT/phosh/reports/artifacts}
DEV_UID=${DEV_UID:-1001}
REMOTE_ROUND=/tmp/app-grid-jitter-round.sh
REMOTE_OUT=/tmp/app-grid-jitter-out
REMOTE_CAPTURE=/usr/local/bin/jitter-capture
# 默认几何 = 草案 §1 实读（mode_w mode_h transform scale）；实跑时由 wlr-randr 现读覆盖
DEFAULT_GEOM="1904 3040 270 3.199219"

MODE=""
DRY=0
ALLOW_INPUT=0
ARM=""
CASE_ARG=""
ROUNDS=1
OUT=""
GEOM=${FIXTURE_GEOM:-}
SWIPE_LOGICAL=""
NO_REBUILD=0
USE_CAPTURE=1
CMDLOG=""
ROUND_STATUS=""

nap() { [ "${FIXTURE_NAP:-1}" = 0 ] && return 0; sleep "$1" 2>/dev/null || true; }
die() { echo "app-grid-jitter-fixture: $*" >&2; exit 2; }
fail() { echo "app-grid-jitter-fixture: $*" >&2; exit 1; }

usage() { sed -n '2,32p' "$0" | sed 's/^# \{0,1\}//'; }

# --------------------------------------------------------------------- 参数
while [ $# -gt 0 ]; do
	case "$1" in
	run) MODE=run ;;
	--selftest) MODE=selftest ;;
	-h|--help) MODE=help ;;
	--dry-run) DRY=1 ;;
	--allow-input) ALLOW_INPUT=1 ;;
	--no-capture) USE_CAPTURE=0 ;;
	--no-session-rebuild) NO_REBUILD=1 ;;
	--arm) ARM=${2:-}; shift ;;
	--case) CASE_ARG=${2:-}; shift ;;
	--rounds) ROUNDS=${2:-}; shift ;;
	--out) OUT=${2:-}; shift ;;
	--geom) GEOM=${2:-}; shift ;;
	--swipe-logical) SWIPE_LOGICAL=${2:-}; shift ;;
	*) die "未知参数 '$1'（--help 看用法）" ;;
	esac
	shift
done

if [ "$MODE" = help ]; then usage; exit 0; fi
# 草案 §8.3 的验收命令就是 `--dry-run --arm … --case … --rounds N`（不写 `run`）
if [ -z "$MODE" ] && [ "$DRY" = 1 ]; then MODE=run; fi
if [ "$MODE" = selftest ]; then
	# 自检在文件末尾定义（要用到下面的 helper）
	MODE=selftest
fi

# ------------------------------------------------------------------ 命令出口
# dctl：唯一设备出口。dry-run 只打印；否则记录到 cmd.log 并执行（timeout -k 包住）。
dctl() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s %s\n' "$DEVICE_CTL" "$*"
		return 0
	fi
	[ -n "$CMDLOG" ] && printf '%s %s\n' "$DEVICE_CTL" "$*" >>"$CMDLOG"
	timeout -k 10 300 "$DEVICE_CTL" "$@"
}

# 设备权重：dry-run 不打印内部轮询（噪音），只打印一次
note() { printf '%s\n' "$*"; }

# ------------------------------------------------------- 用例表（草案 §5）
case_injects() {
	case "$1" in
	N0) return 1 ;;
	*) return 0 ;;
	esac
}

case_swipe_logical() { # → "x1 y1 x2 y2 ms"（逻辑坐标；空 = 不注入）
	case "$1" in
	C1|C2|N4) echo "500 500 500 250 300" ;;
	N1) echo "500 250 500 500 300" ;;
	N3) echo "500 500 500 250 600" ;;
	N0) echo "" ;;
	N2) echo "${SWIPE_LOGICAL:-}" ;;
	esac
}

# 几何（"mode_w mode_h transform scale"）。dry-run 用草案 §1 的实读值；实跑读 wlr-randr。
# 解析口径同 device-ctl display_geom()（只取 mode/Transform/Scale 四个字段，喂给 DEVICE_CTL_GEOM，
# 坐标换算本身仍由 device-ctl touch_native 做）。
resolve_geom() {
	if [ -n "$GEOM" ]; then printf '%s\n' "$GEOM"; return 0; fi
	if [ "$DRY" = 1 ]; then printf '%s\n' "$DEFAULT_GEOM"; return 0; fi
	local out
	out=$(dctl ssh "setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=/run/user/$DEV_UID XDG_RUNTIME_DIR=/run/user/$DEV_UID WAYLAND_DISPLAY=wayland-0 wlr-randr" 2>/dev/null) || return 1
	printf '%s\n' "$out" | awk '
		/px,/ { m=$1; sub(/x/, " ", m); if ($0 ~ /current/) cur=m; else if (first=="") first=m; next }
		/Transform:/ { t=$2 }
		/Scale:/ { s=$2 }
		END {
			pick = (cur != "") ? cur : first
			if (pick == "" || t == "" || s == "") exit 1
			if (t == "normal") t = 0
			split(pick, a, " ")
			printf "%d %d %s %s\n", a[1], a[2], t, s
		}'
}

# 逻辑 → 面板原生（唯一实现 = device-ctl touch_native，经 DEVICE_CTL_GEOM 离线接缝调用）
# 输出 "x1 y1 x2 y2 steps mw mh"；失败 rc!=0。
swipe_native_of() { # swipe_native_of <geom> <logical "x1 y1 x2 y2 ms">
	local geom=$1 lg=$2 out line
	# 坐标换算是纯离线接缝（DEVICE_CTL_GEOM + --dry-run），即使 DEVICE_CTL 被桩替换也仍走真件
	local ctl=${TOUCH_NATIVE_CTL:-$DEVICE_CTL}
	# shellcheck disable=SC2086
	set -- $lg
	[ $# -ge 4 ] && [ $# -le 5 ] || { echo "swipe_native_of: 逻辑轨迹要 4 个坐标（可带第 5 个 ms）" >&2; return 2; }
	line=$(DEVICE_CTL_GEOM="$geom" bash "$ctl" --dry-run swipe "$1" "$2" "$3" "$4" "${5:-240}" 2>/dev/null) || return 1
	# 打印形如：... VS_W=1904 VS_H=3040 uinput-touch swipe 304 1600 1104 1600 15 ...
	out=$(printf '%s\n' "$line" | grep -o 'VS_W=[0-9]* VS_H=[0-9]* uinput-touch swipe [0-9]* [0-9]* [0-9]* [0-9]* [0-9]*' | head -1)
	[ -n "$out" ] || { echo "swipe_native_of: device-ctl 未给出原生坐标（几何 '$geom' 不受支持？）" >&2; return 1; }
	printf '%s\n' "$out" | awk '{
		vw = substr($1, 6); vh = substr($2, 6);
		printf "%s %s %s %s %s %s %s\n", $5, $6, $7, $8, $9, vw, vh
	}'
}

remote_count() { dctl ssh "ps -eo comm | grep -cx '$1'" 2>/dev/null | tr -d '[:space:]'; }

# 屏态可能被上一夹具/收尾置为 DPMS Off ⇒ wlr-randr 无 current/Transform，坐标几何读不到。
# 开工先经会话总线 ScreenSaver.SetActive(false) 唤醒（可逆、只影响本桌面会话）。
wake_screen() {
	if [ "$DRY" = 1 ]; then
		note "[dry-run] 唤醒屏态：会话总线 org.gnome.ScreenSaver.SetActive(false)"
		return 0
	fi
	dctl ssh "setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=/run/user/$DEV_UID XDG_RUNTIME_DIR=/run/user/$DEV_UID DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$DEV_UID/bus sh -c 'if command -v gdbus >/dev/null 2>&1; then gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive false; else dbus-send --session --print-reply --dest=org.gnome.ScreenSaver /org/gnome/ScreenSaver org.gnome.ScreenSaver.SetActive boolean:false; fi' >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
	nap 1
}

# 会话总线 ScreenSaver.GetActive 现态（true=锁屏/屏保激活；空=总线还没起）
session_active() {
	dctl ssh "setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=/run/user/$DEV_UID XDG_RUNTIME_DIR=/run/user/$DEV_UID WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$DEV_UID/bus gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive" 2>/dev/null | tr -d '\r'
}

# 用宿主 PIL 粗分屏态（只看 64x48 采样）：grid=app 网格（亮图标占比高）/ lockscreen=黑底大钟 / home=其余
classify_png() {
	python3 - "$1" <<'PYCLS' 2>/dev/null || echo unknown
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB").resize((64, 48))
px = list(im.getdata())
n = len(px)
bright = sum(1 for p in px if max(p) > 120) / n
dark = sum(1 for p in px if max(p) < 25) / n
luma = sum((0.299*p[0]+0.587*p[1]+0.114*p[2]) for p in px) / n
if bright >= 0.10:
    print("grid")
elif dark >= 0.80 and luma < 8.0:
    print("lockscreen")
else:
    print("home")
PYCLS
}

# ------------------------------------------------------------- 前置 / 部署
precheck() {
	if [ "${DEVICE_LOCK_HELD:-0}" = 1 ]; then
		note "[lock] 已由父进程持锁（DEVICE_LOCK_HELD=1）"
	else
		local st
		st=$(bash "$LOCK_SH" --status 2>/dev/null || true)
		case "$st" in
		free*) note "[lock] $st" ;;
		*) fail "设备锁不是 free（$st）；另一个 agent 正持有，先等它释放" ;;
		esac
	fi
	local who
	if [ "$DRY" = 1 ]; then
		dctl who                     # dry-run 只打印命令
		return 0
	fi
	who=$(dctl who 2>&1) || fail "device-ctl who 失败（设备不可达？）"
	case "$who" in
	*"在线（Linux）"*) note "[precheck] 设备在线（Linux）" ;;
	*) fail "device-ctl who 不是「在线（Linux）」现态（拿到的输出见下）：
$who" ;;
	esac
}

deploy() {
	dctl put "$ROUND_SH" "$REMOTE_ROUND" --mode 755 || fail "put round 脚本失败"
	if [ "$USE_CAPTURE" = 1 ]; then
		if [ -x "$CAPTURE_LOCAL" ] || [ -f "$CAPTURE_LOCAL" ]; then
			dctl put "$CAPTURE_LOCAL" "$REMOTE_CAPTURE" --mode 755 || fail "put jitter-capture 失败"
		else
			note "[deploy] 本地无 jitter-capture 构建产物（$CAPTURE_LOCAL）⇒ 本次不采集帧（rows_source 只能靠 ROI/无）"
			USE_CAPTURE=0
		fi
	fi
}

# ------------------------------------------------------------------ 会话重建
rebuild_session() {
	local u out streak=0 i phoc phosh
	if [ "$DRY" = 1 ]; then
		u="<device-user-of-uid-$DEV_UID>"
		note "[dry-run] $DEVICE_CTL ssh getent passwd $DEV_UID | cut -d: -f1   # 取设备桌面用户名"
	else
		out=$(dctl ssh "getent passwd $DEV_UID 2>/dev/null | cut -d: -f1" 2>/dev/null || true)
		u=$(printf '%s' "$out" | tr -d '[:space:]')
		[ -n "$u" ] || fail "取不到 uid $DEV_UID 的设备用户名（getent passwd）"
	fi
	dctl ssh "loginctl terminate-user '$u' >/dev/null 2>&1; systemctl restart greetd" || fail "会话重建失败"
	if [ "$DRY" = 1 ]; then
		note "[dry-run] 轮询 ps -eo comm | grep -cx phoc / phosh 直到连续 3 s 都 = 1（最多 30 s）"
		note "[dry-run] 轮询会话总线 ScreenSaver.GetActive 可应答（phosh 就绪）"
		note "[dry-run] 唤醒屏态（ScreenSaver.SetActive false，等 dpms=On）"
		dctl swipe 475 520 475 150 300
		note "[dry-run] sleep 2 并复查 GetActive=false（否则重试上滑）"
		dctl key 125
		note "[dry-run] sleep 2.5（进 overview 等稳定）"
		return 0
	fi
	for i in $(seq 1 30); do
		nap 1
		phoc=$(remote_count phoc); phosh=$(remote_count phosh)
		if [ "${phoc:-0}" = 1 ] && [ "${phosh:-0}" = 1 ]; then
			streak=$((streak + 1))
			[ "$streak" -ge 3 ] && break
		else
			streak=0
		fi
	done
	[ "$streak" -ge 3 ] || fail "会话重建后 phoc=1 && phosh=1 未连续 3 s 成立（卡在会话起不来）"
	# 等会话总线 ScreenSaver 可应答（phosh 真正把锁屏/会话拉起来；只等 phoc/phosh 进程会太早）
	local st=""
	for i in $(seq 1 40); do
		st=$(session_active)
		case "$st" in *true*|*false*) break ;; esac
		nap 0.5
	done
	case "$st" in *true*|*false*) ;; *) fail "会话重建后 ScreenSaver.GetActive 一直无应答（phosh 未就绪）" ;; esac
	# 等 ydotool 用户服务就绪（key 125 走 ydotool；会话刚起时 socket 可能还没出）
	for i in $(seq 1 20); do
		if dctl ssh "test -S /run/user/$DEV_UID/.ydotool_socket && echo yes" 2>/dev/null | grep -q yes; then break; fi
		nap 0.5
	done
	# 屏态可能 Off：先唤醒再上滑（Off 时触摸只唤醒屏、不投递手势）
	wake_screen
	# 到达 app 网格（屏态实测：上滑解锁可能直接落在 overview；再按 Super 会把它关掉→home spinner）
	local probe="$OUT/.probe.png" cls=""
	local attempt
	for attempt in 1 2 3 4; do
		if [ "$attempt" = 1 ] || [ "$cls" = "lockscreen" ]; then
			dctl swipe 475 520 475 150 300 || fail "上滑解锁失败"
			nap 2
		elif [ "$cls" = "home" ]; then
			dctl key 125 || fail "Super 进 overview 失败"
			nap 2.5
		fi
		dctl grab "$probe" >/dev/null 2>&1 || true
		cls=$(classify_png "$probe")
		[ "$cls" = "grid" ] && break
		[ "$cls" = "lockscreen" ] && wake_screen
	done
	rm -f "$probe" 2>/dev/null || true
	[ "$cls" = "grid" ] || fail "会话重建后未能到达 app 网格（probe 判为 $cls；连续 4 次尝试）"
	# 网格可见 ≠ 图标加载/转场动画结束（10 MB 调试件更慢）；留稳定窗后再交给 round 注入
	nap 5
	return 0
}

# --------------------------------------------------------------- 单轮
fetch_round() { # fetch_round <remote_out> <local_round_dir>
	local remote=$1 local_dir=$2 f fn frames
	for f in frames.tsv frames-roi.bin capture-meta.tsv inject.log vblank-trace.txt; do
		[ "$DRY" = 1 ] && { dctl get "$remote/$f" "$local_dir/$f"; continue; }
		dctl get "$remote/$f" "$local_dir/$f" 2>/dev/null || note "[round] 设备侧无 $f（可接受：未启采集/无该文件）"
	done
	frames=$(dctl ssh "ls '$remote/frames' 2>/dev/null" 2>/dev/null || true)
	for fn in $frames; do
		case "$fn" in
		*.pam|*.png) dctl get "$remote/frames/$fn" "$local_dir/frames/$fn" || note "[round] 取 $fn 失败" ;;
		esac
	done
}

run_round() { # run_round <n>
	local n=$1 round_dir lg nat x1 y1 x2 y2 steps vw vh inject cap_arg arc rc step_part
	round_dir="$OUT/rounds/$ARM-r$n"
	[ "$DRY" = 1 ] || mkdir -p "$round_dir/frames"

	lg=$(case_swipe_logical "$CASE_ARG")
	if [ "$CASE_ARG" = "N2" ] && [ -z "$lg" ]; then
		fail "N2（空白区域滑）必须给 --swipe-logical \"x1 y1 x2 y2 ms\"：空区坐标由 before 帧现定，草案 §9 第 4 条禁止猜"
	fi
	nat=""; steps=0; vw=""; vh=""
	if [ -n "$lg" ]; then
		nat=$(swipe_native_of "$GEOM_RESOLVED" "$lg") || fail "逻辑→原生换算失败（几何 $GEOM_RESOLVED）"
		# shellcheck disable=SC2086
		set -- $nat
		x1=$1; y1=$2; x2=$3; y2=$4; steps=$5; vw=$6; vh=$7
		[ "$CASE_ARG" = "N3" ] && steps=30
	fi
	if case_injects "$CASE_ARG"; then inject=on; else inject=off; fi
	cap_arg=""
	[ "$USE_CAPTURE" = 1 ] && cap_arg="--capture $REMOTE_CAPTURE"
	[ "$USE_CAPTURE" = 1 ] || cap_arg="--capture ''"

	if [ "$NO_REBUILD" = 0 ] && [ "$CASE_ARG" != "N4" ]; then
		rebuild_session || fail "r$n 会话重建失败"
	elif [ "$DRY" = 1 ]; then
		note "[dry-run] 跳过会话重建（--no-session-rebuild / 复用会话）"
	fi

	# N1（反向滑）先把网格正向滚离顶部，否则反向 swipe 在顶部无可滚动距离（会误判为注入空转）
	if [ "$CASE_ARG" = "N1" ]; then
		if [ "$DRY" = 1 ]; then
			note "[dry-run] N1 预备：dctl swipe 500 500 500 250 300 ×2（先把网格滚离顶部）"
		else
			# 会话刚起时第一次滑动可能被转场吞掉；连滑两次确保网格真的离开顶部
			dctl swipe 500 500 500 250 300 || fail "N1 预备正向滑失败"
			nap 1.5
			dctl swipe 500 500 500 250 300 || fail "N1 预备正向滑第二次失败"
			nap 1.5
		fi
	fi
	dctl grab "$round_dir/before.png" || fail "r$n grab before.png 失败"
	nap 1

	local step_part=""
	[ -n "$nat" ] && step_part=" --steps $steps"
	arc="sh $REMOTE_ROUND --out $REMOTE_OUT --case $CASE_ARG$step_part --window 1.6 --trace on --inject $inject"
	[ -n "$nat" ] && arc="$arc --swipe '$x1 $y1 $x2 $y2' --logical '$lg' --vs '$vw $vh'"
	arc="$arc --uid $DEV_UID"
	[ -n "${FIXTURE_CAPTURE_DUMP:-}" ] && arc="$arc --capture-dump $FIXTURE_CAPTURE_DUMP"
	[ -n "$cap_arg" ] && arc="$arc $cap_arg"
	[ "$DRY" = 1 ] || dctl ssh "rm -rf '$REMOTE_OUT'"
	dctl ssh "$arc" || fail "r$n 设备侧单轮脚本失败"
	nap 1

	dctl grab "$round_dir/after.png" || fail "r$n grab after.png 失败"
	fetch_round "$REMOTE_OUT" "$round_dir"
	if [ "$DRY" = 0 ]; then
		dctl ssh "rm -rf '$REMOTE_OUT'" || note "[round] 删设备侧临时目录失败（§6 残留检查会抓到）"
		python3 "$ANALYZE" "$round_dir" --case "$CASE_ARG" --arm "$ARM" >"$round_dir/analyze.out" 2>&1
		rc=$?
		note "[round] $ARM-r$n analyze rc=$rc $(grep -m1 '^VERDICT=' "$round_dir/analyze.out" || echo 'VERDICT=?')"
		printf '%s\n' "$rc" >"$round_dir/analyze.rc"
	else
		note "[dry-run] python3 $ANALYZE $round_dir --case $CASE_ARG --arm $ARM"
	fi
}

# ------------------------------------------------------------------ 恢复读回（§6）
restore_readback() {
	local out="$OUT/restore-readback.txt"
	local cmd
	cmd=$(cat <<'EOS'
printf '== sha256 phosh ==\n'; sha256sum /usr/libexec/phosh 2>&1
printf '== sha256 phoc ==\n'; sha256sum /usr/bin/phoc 2>&1
printf '== dpkg phosh/phoc ==\n'; dpkg-query -W phosh phoc 2>&1
printf '== dpkg-divert phosh count ==\n'; dpkg-divert --list 2>/dev/null | grep -c phosh || true
printf '== apt-mark showhold ==\n'; apt-mark showhold 2>&1
printf '== strings preloaded-icon count ==\n'; if command -v strings >/dev/null 2>&1; then strings /usr/libexec/phosh 2>/dev/null | grep -c phosh-btn-preloaded-icon || true; else echo 'strings-missing'; fi
printf '== comm counts phosh/phoc/jitter-capture/uinput-touch ==\n'; for c in phosh phoc jitter-capture uinput-touch; do printf '%s=' "$c"; ps -eo comm | grep -cx "$c" || true; done
printf '== greetd ==\n'; systemctl is-active greetd 2>&1
printf '== wlr-randr ==\n'; setpriv --reuid=__UID__ --regid=__UID__ --init-groups env HOME=/run/user/__UID__ XDG_RUNTIME_DIR=/run/user/__UID__ WAYLAND_DISPLAY=wayland-0 wlr-randr 2>&1 | grep -E 'px,|Transform|Scale' || true
printf '== gsettings snapshot ==\n'; for k in "org.gnome.settings-daemon.peripherals.touchscreen orientation-lock" "org.gnome.desktop.session idle-delay" "org.gnome.desktop.interface cursor-size" "org.gnome.desktop.interface cursor-theme"; do printf '%s=' "$k"; setpriv --reuid=__UID__ --regid=__UID__ --init-groups env HOME=/run/user/__UID__ XDG_RUNTIME_DIR=/run/user/__UID__ gsettings get $k 2>&1; done
printf '== phoc TouchPoints ==\n'; setpriv --reuid=__UID__ --regid=__UID__ --init-groups env HOME=/run/user/__UID__ XDG_RUNTIME_DIR=/run/user/__UID__ busctl --user get-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints 2>&1 || true
printf '== tmp residue ==\n'; ls -1 /tmp 2>/dev/null | grep -E '^(app-grid-jitter|uinput-touch)' || echo none
printf '== tracefs state ==\n'; for f in /sys/kernel/tracing/tracing_on /sys/kernel/tracing/events/drm/drm_vblank_event/enable; do [ -r "$f" ] && printf '%s=' "$f" && cat "$f"; done
EOS
)
	cmd=${cmd//__UID__/$DEV_UID}
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s ssh %s\n' "$DEVICE_CTL" "$(printf '%s' "$cmd" | tr '\n' ' ' | cut -c1-200)…"
		return 0
	fi
	dctl ssh "$cmd" >"$out" 2>&1 || note "[restore] ssh 读回有非零项（看 $out）"
	note "[restore] 读回落 $out（§6 逐项人工核；有异常须停手）"
}

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
teardown_screen() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s --out %s\n' "$SCREEN_TEARDOWN_SH" "$OUT"
		return 0
	fi
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		note "[teardown] screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH"
		return 4
	fi
	local tout rc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$OUT" 2>&1) || rc=$?
	printf '%s\n' "$tout" > "$OUT/screen-teardown.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' | tee -a "$OUT/screen-teardown.log" >/dev/null 2>&1 || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_teardown)=' || true
	return "$rc"
}

# ------------------------------------------------------------------ env.txt
write_env() {
	local f="$OUT/env.txt"
	{
		printf 'utc=%s\n' "$(date -u '+%F %T')"
		printf 'arm=%s case=%s rounds=%s\n' "$ARM" "$CASE_ARG" "$ROUNDS"
		printf 'geom=%s\n' "$GEOM_RESOLVED"
		printf 'host_sha256_round_sh=%s\n' "$(sha256sum "$ROUND_SH" 2>/dev/null | cut -c1-64)"
		printf 'host_sha256_analyze=%s\n' "$(sha256sum "$ANALYZE" 2>/dev/null | cut -c1-64)"
		printf 'host_sha256_capture=%s\n' "$(sha256sum "$CAPTURE_LOCAL" 2>/dev/null | cut -c1-64 || echo '-')"
		printf 'device_lock_status=%s\n' "$(bash "$LOCK_SH" --status 2>/dev/null | head -1)"
		printf '== device-ctl who ==\n'
		dctl who 2>&1 || true
	} >"$f"
}

write_summary() {
	local f="$OUT/summary.txt" r verdict
	{
		printf 'app-grid-jitter-fixture summary\n'
		printf 'arm=%s case=%s rounds=%s\n' "$ARM" "$CASE_ARG" "$ROUNDS"
		printf 'utc=%s\n' "$(date -u '+%F %T')"
		printf '\n[逐轮]\n'
		for r in $(seq 1 "$ROUNDS"); do
			verdict=$(grep -m1 '^VERDICT=' "$OUT/rounds/$ARM-r$r/analyze.out" 2>/dev/null | cut -d= -f2)
			printf '  %s-r%s %s\n' "$ARM" "$r" "${verdict:-NO-ANALYZE}"
		done
		printf '\n[注]\n'
		printf '  thresholds_calibrated=false（草案 §4/§8.1 标定门：判据阈值需 P1 首轮上机标定）\n'
		printf '  L4 观感（人眼/外部录屏）不进机判门；无人工时只能写「机判指标收敛，观感未证实」\n'
		printf '\n[manual]\n'
		printf '  (L4 未做；如需填：明显/轻微/无 + 时机)\n'
	} >"$f"
}

# -------------------------------------------------------------------- run
cmd_run() {
	[ -n "$ARM" ] || die "--arm 必填（stock|2007only|607only|bothfixes）"
	case "$ARM" in stock|2007only|607only|bothfixes) ;; *) die "未知 --arm '$ARM'" ;; esac
	[ -n "$CASE_ARG" ] || die "--case 必填（C1|C2|N0|N1|N2|N3|N4）"
	case "$CASE_ARG" in C1|C2|N0|N1|N2|N3|N4) ;; *) die "未知 --case '$CASE_ARG'" ;; esac
	case "$ROUNDS" in ''|*[!0-9]*) die "--rounds 必须是正整数" ;; esac
	[ "$ROUNDS" -ge 1 ] || die "--rounds 必须 ≥ 1"

	if [ "$DRY" != 1 ] && case_injects "$CASE_ARG" && [ "$ALLOW_INPUT" != 1 ]; then
		echo "app-grid-jitter-fixture: 注入类用例（$CASE_ARG）会向设备注入触摸，必须显式 --allow-input" >&2
		exit 3
	fi

	[ "$DRY" = 1 ] || wake_screen
	GEOM_RESOLVED=$(resolve_geom) || fail "取显示几何失败（wlr-randr 无 mode/Transform/Scale；屏没起？）"
	[ -n "$GEOM_RESOLVED" ] || fail "显示几何为空"
	if [ "$DRY" = 1 ] && [ -z "$GEOM" ]; then
		note "[dry-run] 几何用草案 §1 实读默认值 '$GEOM_RESOLVED'（实跑由 wlr-randr 现读）"
	fi

	if [ -z "$OUT" ]; then
		OUT="$OUTROOT/app-grid-jitter-fixture-$(date -u +%Y%m%d-%H%M%S)"
	fi
	if [ "$DRY" = 1 ]; then
		note "[dry-run] 证据目录将是 $OUT（本次不创建、不写盘、不碰设备）"
	else
		mkdir -p "$OUT/rounds" || fail "建不了证据目录 $OUT"
		CMDLOG="$OUT/cmd.log"
		: >"$CMDLOG"
	fi

	precheck
	[ "$DRY" = 1 ] || write_env
	deploy

	local r
	for r in $(seq 1 "$ROUNDS"); do
		note "== round $ARM-r$r（case=$CASE_ARG）=="
		run_round "$r"
	done

	restore_readback
	local trc=0
	teardown_screen || trc=$?
	[ "$DRY" = 1 ] || write_summary

	if [ "$DRY" = 1 ]; then
		note "[dry-run] 完（未碰设备）"
		return 0
	fi
	# 有 SKIP/FAIL 轮次 ⇒ rc=4（跑完了，但结论不是全绿）；exit code 不替代 summary.txt 的逐轮判
	ROUND_STATUS=$(for r in $(seq 1 "$ROUNDS"); do
		grep -m1 '^VERDICT=' "$OUT/rounds/$ARM-r$r/analyze.out" 2>/dev/null | cut -d= -f2 || echo "NO-ANALYZE"
	done | sort -u | tr '\n' ' ')
	if [ "$trc" != 0 ]; then
		note "[teardown] screen_teardown FAIL rc=$trc（屏态终态未达 dpms=Off）"
		return 1
	fi
	case "$ROUND_STATUS" in
	"PASS ") return 0 ;;
	*) note "[summary] 逐轮 VERDICT: $ROUND_STATUS（详见 $OUT/summary.txt）"; return 4 ;;
	esac
}

# ------------------------------------------------------------- selftest
selftest() {
	local tmp pass=0 failn=0 chk real_ctl
	real_ctl=$DEVICE_CTL      # 桩替换前先留真件（坐标换算接缝仍走它）
	tmp=$(mktemp -d /tmp/app-grid-jitter-selftest.XXXXXX)
	# 屏态终态桩（selftest 不碰设备；真件是 device/scripts/fixture-screen-teardown.sh）
	printf '#!/bin/sh\necho drm_dpms=Off\necho screen_teardown=PASS\nexit 0\n' > "$tmp/teardown-stub.sh"
	chmod +x "$tmp/teardown-stub.sh"
	chk() { # chk <名字> <rc> [备注]
		if [ "$2" = 0 ]; then pass=$((pass + 1)); echo "  PASS  $1";
		else failn=$((failn + 1)); echo "  FAIL  $1${3:+  $3}"; fi
	}

	# --- 1) 坐标换算与 device-ctl touch_native 钉死（同 device/scripts/touch-calib.sh 的离线接缝口径）---
	local conv want rc
	conv=$(DEVICE_CTL_GEOM="$DEFAULT_GEOM" bash "$DEVICE_CTL" --dry-run swipe 500 500 500 250 300 2>/dev/null |
		grep -o 'uinput-touch swipe [0-9 ]*' | head -1)
	want='uinput-touch swipe 304 1600 1104 1600 15'
	[ "$conv" = "$want" ]; chk "S1 touch_native: (500,500→500,250,300ms) → '$want'（草案 §1 口径）" $? "'$conv'"

	conv=$(DEVICE_CTL_GEOM="$DEFAULT_GEOM" bash "$DEVICE_CTL" --dry-run swipe 500 250 500 500 300 2>/dev/null |
		grep -o 'uinput-touch swipe [0-9 ]*' | head -1)
	want='uinput-touch swipe 1104 1600 304 1600 15'
	[ "$conv" = "$want" ]; chk "S2 touch_native: N1 反向轨迹 → '$want'" $? "'$conv'"

	# --- 2) 桩 device-ctl（离线；只记录 argv）---
	local stub="$tmp/stub-device-ctl" stubdir="$tmp/stub" log="$tmp/stub.log"
	mkdir -p "$stubdir/round/frames"
	cat >"$stub" <<'STUB'
#!/bin/bash
echo "$*" >>"$STUB_LOG"
cmd=$1; shift
case "$cmd" in
who) printf '本机平板（TB322FC/elden）\n  状态     : 在线（Linux）  内核=stub host=stub\n' ;;
ps) exit 0 ;;
ssh)
	q=$1
	case "$q" in
	*getent\ passwd*) echo "${STUB_DEV_USER:-stubuser}" ;;
	*grep\ -cx*phoc*) echo "${STUB_PHOC:-1}" ;;
	*grep\ -cx*phosh*) echo "${STUB_PHOSH:-1}" ;;
	*wlr-randr*) printf 'DSI-1 "DSI-1"\n  1904x3040 px, 165.000000 Hz (preferred, current)\n  Transform: 270\n  Scale: 3.199219\n' ;;
	*"ls '"*frames"'"*) ls "$STUB_DIR/round/frames" ;;
	*test\ -S*) echo yes ;;
	*GetActive*) echo '(false,)' ;;
	*rm\ -rf*) exit 0 ;;
	*) exit 0 ;;
	esac ;;
put) exit 0 ;;
get)
	bn=$(basename "$1")
	for cand in "$STUB_DIR/round/$bn" "$STUB_DIR/round/frames/$bn"; do
		if [ -f "$cand" ]; then
			mkdir -p "$(dirname "$2")" && cp "$cand" "$2" && exit 0
		fi
	done
	exit 1 ;;
grab)
	mkdir -p "$(dirname "$1")"
	case "$(basename "$1")" in
	.probe.png) cp "$(dirname "$STUB_DIR")/grid-probe.png" "$1" ;;
	after*) cp "$STUB_DIR/round/after.png" "$1" ;;
	*)      cp "$STUB_DIR/round/before.png" "$1" ;;
	esac ;;
swipe|key) exit 0 ;;
*) exit 0 ;;
esac
STUB
	chmod +x "$stub"

	# 不在线的桩（S23 用）
	local badwho="$tmp/bad-who-device-ctl"
	cat >"$badwho" <<'STUB'
#!/bin/bash
echo "$*" >>"$STUB_LOG"
case "$1" in
who) printf '  状态     : **SSH 不通**\n'; exit 1 ;;
*) exit 0 ;;
esac
STUB
	chmod +x "$badwho"

	# --- 3) 造合成证据（复用 analyzer 的合成夹具 ⇒ 两侧口径同一份）---
	# mode=jitter：200 ms 大间隙 + 回弹反转（C1/C2 阳性/阴性都覆盖）
	# mode=reversal：只有回弹反转（无大间隙）⇒ C2 只因 row_reversals 判红（变异探针用）
	cat >"$tmp/gen_fixture.py" <<'PYGEN'
import importlib.util, os, sys, shutil
out, mode = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("az", os.environ["ANALYZE_PY"])
az = importlib.util.module_from_spec(spec)
spec.loader.exec_module(az)
gen = os.path.join(out, "_gen")
os.makedirs(gen, exist_ok=True)
kw = dict(jitter_gap_at=30, jitter_gap_ms=200.0) if mode == "jitter" else \
     dict(reversal_at=45, reversal_px=-30.0)
d = az._synth_round(gen, "fx", **kw)
for name in os.listdir(d):
    s_ = os.path.join(d, name)
    t_ = os.path.join(out, name)
    if os.path.isdir(s_):
        os.makedirs(t_, exist_ok=True)
        for f in os.listdir(s_):
            shutil.copy(os.path.join(s_, f), os.path.join(t_, f))
    else:
        shutil.copy(s_, t_)
shutil.rmtree(gen, ignore_errors=True)
PYGEN
	python3 - "$tmp/grid-probe.png" <<'PYGRID'
import sys
from PIL import Image
Image.new("RGB", (64, 48), (210, 230, 240)).save(sys.argv[1])
PYGRID
	ANALYZE_PY="$ANALYZE" python3 "$tmp/gen_fixture.py" "$stubdir/round" jitter
	[ -f "$stubdir/round/frames.tsv" ]; chk "S3 合成证据 frames.tsv 就绪（复用 analyzer 夹具）" $? "$(ls "$stubdir/round" 2>/dev/null | tr '\n' ' ')"

	# 第二份夹具（reversal-only）+ 自己的桩目录（S24 变异探针）
	local revdir="$tmp/stub_rev"
	mkdir -p "$revdir/round/frames"
	ANALYZE_PY="$ANALYZE" python3 "$tmp/gen_fixture.py" "$revdir/round" reversal
	[ -f "$revdir/round/frames.tsv" ]; chk "S3b reversal-only 合成夹具就绪" $?

	local fakecap="$tmp/fake-jitter-capture"
	: >"$fakecap"; chmod +x "$fakecap"
	: >"$log"

	local out
	# --- 4) dry-run：打印全命令、不调桩、不写盘 ---
	out=$(env DEVICE_CTL="$stub" TOUCH_NATIVE_CTL="$real_ctl" STUB_LOG="$log" STUB_DIR="$stubdir" \
		ANALYZE_PY="$ANALYZE" FIXTURE_NAP=0 FIXTURE_OUTROOT="$tmp/out" CAPTURE_LOCAL="$fakecap" \
		DEVICE_LOCK_HELD=1 bash "$SELF" --dry-run --arm bothfixes --case C2 --rounds 3 2>&1); rc=$?
	[ "$rc" = 0 ]; chk "S4 --dry-run rc=0" $? "rc=$rc"
	printf '%s' "$out" | grep -q -- "--steps 15 .*--inject on --swipe '304 1600 1104 1600' --logical '500 500 500 250 300'"
	chk "S5 --dry-run 打印真实原生注入参数（--swipe '304 1600 1104 1600' --steps 15）" $?
	printf '%s' "$out" | grep -q "app-grid-jitter-round.sh --out /tmp/app-grid-jitter-out --case C2"
	chk "S6 --dry-run 打印设备侧单轮脚本调用" $?
	printf '%s' "$out" | grep -q 'jitter-capture /usr/local/bin/jitter-capture --mode 755'
	chk "S7 --dry-run 打印采集器部署" $?
	printf '%s' "$out" | grep -q 'python3 .*app-grid-jitter-analyze.py'
	chk "S7b --dry-run 打印 analyzer 调用" $?
	[ ! -s "$log" ]; chk "S8 --dry-run 一次都没调设备（桩日志为空）" $? "log=$(wc -l <"$log" 2>/dev/null)"
	[ -z "$(ls -1A "$tmp/out" 2>/dev/null)" ]; chk "S9 --dry-run 不写证据目录" $? "$(ls -1A "$tmp/out" 2>/dev/null | tr '\n' ' ')"

	ENVBASE=(env DEVICE_CTL="$stub" TOUCH_NATIVE_CTL="$real_ctl" STUB_LOG="$log" STUB_DIR="$stubdir" \
		ANALYZE_PY="$ANALYZE" FIXTURE_NAP=0 FIXTURE_OUTROOT="$tmp/out" CAPTURE_LOCAL="$fakecap" \
		SCREEN_TEARDOWN_SH="$tmp/teardown-stub.sh" DEVICE_LOCK_HELD=1)

	# --- 5) 注入类用例缺 --allow-input ⇒ rc=3，且不碰设备 ---
	: >"$log"
	out=$("${ENVBASE[@]}" bash "$SELF" run --arm stock --case C1 --rounds 1 2>&1); rc=$?
	[ "$rc" = 3 ]; chk "S10 注入类用例缺 --allow-input ⇒ rc=3" $? "rc=$rc"
	[ ! -s "$log" ]; chk "S11 rc=3 时未触碰设备（桩日志为空）" $?

	# --- 6) N0 静置对照：不注入（--inject off），且不被 --allow-input 挡 ---
	: >"$log"
	out=$("${ENVBASE[@]}" bash "$SELF" --dry-run --arm bothfixes --case N0 --rounds 1 2>&1); rc=$?
	[ "$rc" = 0 ] && printf '%s' "$out" | grep -q -- '--inject off'
	chk "S12 N0 用 --inject off（静置对照不注入）" $?

	# --- 7) 全流程（桩）：C1 单轮 → 证据落盘 + analyzer PASS ---
	: >"$log"
	out=$("${ENVBASE[@]}" bash "$SELF" run --arm stock --case C1 --rounds 1 --allow-input \
		--out "$tmp/run1" 2>&1); rc=$?
	[ "$rc" = 0 ]; chk "S13 全流程（桩）rc=0（C1 合成抖动轮判 PASS）" $? "rc=$rc: $(printf '%s' "$out" | tail -3 | tr '\n' ' ')"
	local missing="" f
	for f in env.txt summary.txt cmd.log restore-readback.txt \
		rounds/stock-r1/metrics.json rounds/stock-r1/analyze.out rounds/stock-r1/inject.log \
		rounds/stock-r1/frames.tsv rounds/stock-r1/rows.tsv rounds/stock-r1/before.png \
		rounds/stock-r1/after.png; do
		[ -e "$tmp/run1/$f" ] || missing="$missing $f"
	done
	[ -z "$missing" ]; chk "S14 证据目录结构齐全（env/summary/cmd.log/restore/rounds/*）" $? "缺:$missing"
	grep -q 'VERDICT=PASS' "$tmp/run1/rounds/stock-r1/analyze.out" 2>/dev/null
	chk "S15 analyzer 对合成抖动轮判 VERDICT=PASS（C1 阳性判据）" $? \
		"$(grep -m1 VERDICT= "$tmp/run1/rounds/stock-r1/analyze.out" 2>/dev/null)"

	local L; L=$(cat "$log")
	printf '%s\n' "$L" | grep -q 'put .*app-grid-jitter-round.sh /tmp/app-grid-jitter-round.sh --mode 755'
	chk "S16 编排含 put round 脚本到 /tmp（整文件 put 风格）" $?
	printf '%s\n' "$L" | grep -q 'put .*jitter-capture /usr/local/bin/jitter-capture --mode 755'
	chk "S17 编排含 put jitter-capture 到 /usr/local/bin" $?
	printf '%s\n' "$L" | grep -q 'loginctl terminate-user .*; systemctl restart greetd'
	chk "S18 编排含每轮会话重建（loginctl terminate-user + restart greetd）" $?
	printf '%s\n' "$L" | grep -q 'swipe 475 520 475 150 300'
	chk "S19 编排含上滑解锁 swipe 475 520 475 150 300" $?
	out_dry=$("${ENVBASE[@]}" bash "$SELF" --dry-run --arm bothfixes --case C2 --rounds 1 2>&1)
	printf '%s\n' "$out_dry" | grep -q 'key 125'
	chk "S20 编排含 key 125（home 态 Super 进 overview；dry-run 打印）" $?
	printf '%s\n' "$L" | grep -q "app-grid-jitter-round.sh --out /tmp/app-grid-jitter-out --case C1 --steps 15 --window 1.6 --trace on --inject on --swipe '304 1600 1104 1600' --logical '500 500 500 250 300' --vs '1904 3040'"
	chk "S21 单轮脚本收到正确原生/逻辑坐标、steps=15、vs=1904 3040" $?
	printf '%s\n' "$L" | grep -q "get /tmp/app-grid-jitter-out/frames.tsv"
	chk "S22 编排含取回设备侧证据（get frames.tsv）" $?
	printf '%s\n' "$L" | grep -q "rm -rf '/tmp/app-grid-jitter-out'"
	chk "S22b 取完证据删设备侧 /tmp 临时目录（§6 残留）" $?

	# --- 8) 前置失败：设备不在线 ⇒ rc=1 ---
	: >"$log"
	out=$(env DEVICE_CTL="$badwho" TOUCH_NATIVE_CTL="$real_ctl" STUB_LOG="$log" STUB_DIR="$stubdir" \
		ANALYZE_PY="$ANALYZE" FIXTURE_NAP=0 FIXTURE_OUTROOT="$tmp/out" CAPTURE_LOCAL="$fakecap" \
		DEVICE_LOCK_HELD=1 bash "$SELF" run --arm stock --case N0 --rounds 1 \
		--out "$tmp/run3" 2>&1); rc=$?
	[ "$rc" = 1 ]; chk "S23 设备不在线（who 失败）⇒ rc=1 且不继续" $? "rc=$rc"

	# --- 9) 变异：把 analyzer 的 row_reversals 判据改坏 ⇒ 同一轮的 C2 结论翻转 ---
	local mut="$tmp/mut-analyze.py"
	sed 's/m\["row_reversals"\] = rev/m["row_reversals"] = 0/' "$ANALYZE" >"$mut"
	if cmp -s "$ANALYZE" "$mut"; then
		chk "S24 变异锚点存在（row_reversals 赋值可改坏）" 1 "锚点漂移"
	else
		local ENVREV=(env DEVICE_CTL="$stub" TOUCH_NATIVE_CTL="$real_ctl" STUB_LOG="$log" \
			STUB_DIR="$revdir" ANALYZE_PY="$ANALYZE" FIXTURE_NAP=0 FIXTURE_OUTROOT="$tmp/out" \
			CAPTURE_LOCAL="$fakecap" SCREEN_TEARDOWN_SH="$tmp/teardown-stub.sh" DEVICE_LOCK_HELD=1)
		: >"$log"
		out=$("${ENVREV[@]}" bash "$SELF" run --arm stock --case C2 --rounds 1 --allow-input \
			--out "$tmp/run_orig" 2>&1); rc=$?
		local rc_orig=$rc
		: >"$log"
		out=$("${ENVREV[@]}" ANALYZE_PY="$mut" bash "$SELF" run --arm stock --case C2 --rounds 1 \
			--allow-input --out "$tmp/run_mut" 2>&1); rc=$?
		local rc_mut=$rc
		[ "$rc_orig" = 4 ] && [ "$rc_mut" = 0 ]
		chk "S24 变异（row_reversals 恒置 0）翻转结论：原判 rc=$rc_orig(FAIL) → 变异 rc=$rc_mut(PASS)" $?
	fi

	echo "selftest: $([ "$failn" = 0 ] && echo PASS || echo FAIL) ($pass passed, $failn failed)"
	[ "${KEEP_TMP:-0}" = 1 ] || rm -rf "$tmp"
	[ "$failn" = 0 ]
}

case "$MODE" in
selftest) selftest ;;
run) cmd_run ;;
help) usage ;;
*) usage >&2; exit 2 ;;
esac
