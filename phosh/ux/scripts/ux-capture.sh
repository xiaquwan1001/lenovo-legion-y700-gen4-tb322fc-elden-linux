#!/bin/bash
# ux-capture.sh — 「录屏式」UX 采样：把「输入动作 → 程序响应 → 页面变化」按帧存成可对比的 PNG 序列。
#
# 为什么不是录视频（2026-12-11 用户交办 r77）：
#   录视频只能人眼回放，判据不可机读、不可 diff、不可写进台账；UX 缺陷（拖拽手势半成品态、
#   列表行点不动、OSK 收起/候选词、熄屏后残留）真正需要的是「第 N 帧 = 动作 A 之后的状态」，
#   能被 `diff` 量出「哪块区域变了 / 变了多少」。所以这里只存**帧**（动作帧 + 等待后的截图帧），
#   每帧一个 PNG + 一行 MANIFEST，帧间关系由 PIXEL DIFF 给出。
#
# 用法：
#   phosh/ux/scripts/ux-capture.sh run <scene> [--tag N] [--allow-input] [--dry-run]
#   phosh/ux/scripts/ux-capture.sh list                    # 列 device/out/ux-capture-* 各次采样概览
#   phosh/ux/scripts/ux-capture.sh list <dir>              # 列某次采样的帧表（读 MANIFEST.tsv）
#   phosh/ux/scripts/ux-capture.sh diff A.png B.png  [--threshold R] [--tol N]   # 两帧
#   phosh/ux/scripts/ux-capture.sh diff DIR1 DIR2    [--threshold R] [--tol N]   # 两集（按帧序配对）
#   phosh/ux/scripts/ux-capture.sh --selftest              # 纯本地夹具自证（坏输入必红；不碰设备）
#
# 场景 DSL（文件或 `-` 读 stdin；`#` 注释、空行忽略）：
#   sleep SECS                      秒（可小数）
#   frame NAME                      截一帧；NAME 进文件名与 MANIFEST
#   mouse abs X Y                   wlrctl pointer move X Y（X,Y = **逻辑坐标**，本机 0..1013 / 0..634）
#   mouse rel DX DY                 wlrctl pointer move DX DY（相对位移；可负）
#   mouse down / mouse up           wlrctl pointer click left（按下/抬起各一次 click；r78 起无独立 hold）
#   touch tap X Y                   device-ctl tap（**逻辑坐标**，口径见下）
#   touch swipe X1 Y1 X2 Y2 [ms]    device-ctl swipe（逻辑坐标；ms→steps=ms/20，默认 240 ms）
#
# 三个坐标口径（**别混用**）：
#   逻辑坐标  = `touch` 动词用，本机 Transform 270 / Scale 3 ⇒ 1013×635；换算唯一实现 =
#               device/scripts/device-ctl 的 touch_native()（PITFALLS #849），本脚本**不重复实现**，
#               直接调 `device-ctl tap|swipe`，将来口径修好这里自然跟着好。
#   逻辑坐标（同 touch 口径）= `mouse abs` 也用（r78 起 wlrctl pointer 取代 ydotool：
#               T127 D4；报告 input-sim-feasibility-r77 §2.2/§3.2）。
#               ⚠ fallback 条件（注释留档，代码路径不保留）：仅当设备端 wlrctl 缺失或
#               zwlr_virtual_pointer_manager_v1 不在时才考虑回退 ydotool，且必须重过 E6 阴性对照
#               （同坐标 move 不 click ⇒ ratio≈0）。目前机上 wlrctl 已装、协议 v2 在。
#   帧 PNG 像素 = grim 取回的图（本机 3040×1902，RGBA）；`diff` 的 bbox 就是这个空间。
#
# 产物（每次 run 一个目录）：device/out/ux-capture-<tag>-<ts>/
#   0001-<name>.png …        帧（序号 + 动作名）
#   MANIFEST.tsv             帧号/名称/阶段/动作/时间/耗时/sha256/字节/宽/高/文件
#   SUMMARY.md               人读（含逐帧 vs 前一帧的像素差）
#   scene.txt                本次跑的场景原文（sha256 记在 SUMMARY；重跑用）
#   cmd.log                  实际下发的每条 ssh/grim/ydotool 命令
#
# 判据（三档，越靠前越稳，沿用 device/archive/20261219-reports-old/device-automation-inventory-20261130.md §3.2）：
#   1) 语义：wlrctl toplevel list / AT-SPI（本工具不做，用 device-ctl windows、a11y-dump）
#   2) 区域像素：diff 的 bbox + ratio（本工具给的就是这一档）
#   3) 整屏差：ratio 阈值（--threshold；过阈 rc=5）
#   ⚠「两帧 sha 相同」只说明**画面没变**，不证明「输入没送到」（PITFALLS #895 第二预防条）。
#     要判投递面看 `libinput debug-events`（内核）与 `WAYLAND_DEBUG=1`（客户端）。
#
# 纪律：
#   * 注入默认**不跑**，必须 `--allow-input`（否则 rc=3，且在任何设备访问之前就拒）。
#   * 设备访问一律经 device/scripts/lib-device-lock.sh（fd 9 持锁到进程退出）+ `timeout -k` 包住 ssh。
#   * 帧间等待遵守 uinput 约束：uinput-touch 每次 UI_DEV_CREATE 后等 400 ms、DESTROY 前 120 ms
#     （phosh/scripts/tools/uinput-touch.c:66,148-149）⇒ 两次注入动作之间至少 --min-gap（默认 1.0 s）；
#     inventory §3.2 的结论也是「连拍间隔别小于 1 s」。截帧不受此限（grim 不动输入设备）。
#   * 全程静止（所有帧 sha 相同）会打一条响亮的告警：那可能是注入空转（PITFALLS #893），
#     不许当成「产品没复现」的结论。
#
# 退出码：0 成功；1 设备/执行失败；2 用法或 DSL 错误（含场景 0 帧 = 空集）；
#         3 需要 --allow-input；4 坏 PNG / 尺寸不一致 / 空集（diff）；5 阈值判红。
#
# 自检接缝（仅 --selftest 用，别在生产里设）：
#   UXCAP_DEVICE_STUB=1  全程不连设备；几何取 UXCAP_GEOM（"mw mh transform scale"）
#   UXCAP_GRAB_STUB=<可执行件>  代替远端 grim（参数 = 本地目标 PNG 路径）
#   UXCAP_OUTROOT=<dir>  改写产物根（默认 <repo>/out）
set -u

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)

. "$ROOT/device/scripts/lib-ssh.sh"
. "$ROOT/device/scripts/lib-device-lock.sh"

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
DEVICE_CTL=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=$WAYLAND_DISP YDOTOOL_SOCKET=$RUN_DIR/.ydotool_socket"
OUTROOT=${UXCAP_OUTROOT:-$ROOT/device/out}
GRAB_STUB=${UXCAP_GRAB_STUB:-}
DEVICE_STUB=${UXCAP_DEVICE_STUB:-0}

DRY=0
ALLOW_INPUT=0
TAG=""
MIN_GAP=1.0            # 两次注入动作之间的最小间隔（秒）
THR="-1"               # diff 阈值；-1 = 只报不判
TOL=0                  # diff 每通道容差

die() { echo "ux-capture: $*" >&2; exit 2; }
usage_die() { echo "ux-capture: $*" >&2; usage >&2; exit 2; }

usage() {
	sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
}

shq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }
ms_now() { date +%s%N | cut -c1-13; }
is_uint() { case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac; return 0; }
is_int() { case "${1:-}" in ''|-|*[!0-9-]*) return 1 ;; --*) return 1 ;; esac
	case "$1" in -*) case "${1#-}" in ''|*[!0-9]*) return 1 ;; esac ;; esac; return 0; }
is_num() { local v
	case "${1:-}" in ''|.|-) return 1 ;; esac
	v=${1#-}
	case "$v" in ''|*[!0-9.]*) return 1 ;; esac
	case "$v" in *.*.*) return 1 ;; esac; return 0; }
is_secs() { case "${1:-}" in ''|*[!0-9.]*|.*) return 1 ;; esac
	case "$1" in *.*.*) return 1 ;; esac; return 0; }

# ------------------------------------------------------------------ 设备访问
LOG=""
need_device() {
	[ "$DEVICE_STUB" = 1 ] && return 0
	mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
	device_lock_acquire || { echo "ux-capture: 设备锁获取失败（另一 agent 持有？）" >&2; exit 1; }
}

rrun() { # rrun <远端命令> [超时]
	local cmd=$1 tmo=${2:-30}
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] ssh -n %s %s\n' "$TAB" "$(shq "$cmd")"
		return 0
	fi
	if [ "$DEVICE_STUB" = 1 ]; then
		printf '[stub] ssh -n %s %s\n' "$TAB" "$(shq "$cmd")"
		return 0
	fi
	printf '[%s] ssh -n %s :: %s\n' "$(date '+%F %T')" "$TAB" "$cmd" >>"$LOG"
	timeout -k 5 "$tmo" ssh -n $SSH_OPTS "$TAB" "$cmd"
}

# display_geom → "mode_w mode_h transform scale"（mode = 面板原生，本机 1904x3040）
display_geom() {
	if [ -n "${UXCAP_GEOM:-}" ]; then printf '%s\n' "$UXCAP_GEOM"; return 0; fi
	if [ "$DEVICE_STUB" = 1 ]; then printf '1904 3040 270 3.000000\n'; return 0; fi
	local out
	out=$(rrun "$AS_USER wlr-randr" 20) || return 1
	printf '%s\n' "$out" | awk '
		/px,/ {
			m=$1; sub(/x/, " ", m)
			if ($0 ~ /current/) cur=m; else if (first=="") first=m
			next
		}
		/Transform:/ { t=$2 }
		/Scale:/     { s=$2 }
		END {
			pick = (cur != "") ? cur : first
			if (pick == "" || t == "" || s == "") exit 1
			split(pick, a, " ")
			printf "%d %d %d %s\n", a[1], a[2], t, s
		}'
}

# grab_frame <本地 png> —— 远端 grim 取一帧再 scp 回（失败不猜：报错并给唤醒提示）
grab_frame() {
	local dest=$1 rtmp="/tmp/ux-capture-grab-$$.png"
	if [ -n "$GRAB_STUB" ]; then
		"$GRAB_STUB" "$dest" || { echo "ux-capture: 取帧桩失败（$GRAB_STUB）" >&2; return 1; }
		return 0
	fi
	if ! rrun "$AS_USER grim $rtmp" 30; then
		echo "ux-capture: 远端 grim 失败（屏已熄/合成器不出帧：#464；先 kernel/power/scripts/wake-screen.sh）" >&2
		rrun "rm -f $rtmp" 10 >/dev/null 2>&1 || true
		return 1
	fi
	if ! timeout 60 scp -q $SSH_OPTS "$TAB:$rtmp" "$dest"; then
		echo "ux-capture: scp 失败（$TAB:$rtmp → $dest）" >&2
		rrun "rm -f $rtmp" 10 >/dev/null 2>&1 || true
		return 1
	fi
	rrun "rm -f $rtmp" 10 >/dev/null 2>&1 || true
	[ -s "$dest" ] || { echo "ux-capture: 取回的帧是空文件：$dest" >&2; return 1; }
	return 0
}

img_dims() { # → WxH（坏 PNG 时 rc=4）
	python3 -c '
import sys
from PIL import Image
try:
	im = Image.open(sys.argv[1]); im.load()
except Exception:
	sys.exit(4)
print("%dx%d" % im.size)' "$1"
}

# ------------------------------------------------------------------ 像素 diff（唯一实现）
# _diff_py file|dir A B  → KEY=VALUE 行（STDOUT）；rc 0/4/5
_diff_py() {
	UXCAP_THR=$THR UXCAP_TOL=$TOL python3 - "$1" "$2" "$3" <<'EOPY'
import glob, os, sys
from PIL import Image, ImageChops

MODE, A, B = sys.argv[1], sys.argv[2], sys.argv[3]
TOL = int(os.environ.get("UXCAP_TOL", "0"))
THR = float(os.environ.get("UXCAP_THR", "-1"))


def err(code, what, detail):
	sys.stdout.write("ERROR\t%s\t%s\n" % (what, detail))
	sys.exit(code)


def load(path):
	try:
		im = Image.open(path)
		im.load()
	except Exception as exc:
		err(4, "bad_png", "%s (%s)" % (path, exc))
	return im.convert("RGB")


def metrics(a, b):
	ia, ib = load(a), load(b)
	if ia.size != ib.size:
		err(4, "size_mismatch", "%s=%dx%d %s=%dx%d"
		    % (a, ia.size[0], ia.size[1], b, ib.size[0], ib.size[1]))
	dm = ImageChops.difference(ia, ib)
	bands = [bd.point(lambda v: 255 if v > TOL else 0) for bd in dm.split()]
	mask = ImageChops.lighter(ImageChops.lighter(bands[0], bands[1]), bands[2])
	total = ia.size[0] * ia.size[1]
	changed = total - mask.histogram()[0]
	box = mask.getbbox()
	raw = dm.split()
	maxd = max(max(bd.getextrema()) for bd in raw)
	acc = 0
	for bd in raw:
		acc += sum(v * n for v, n in enumerate(bd.histogram()))
	return dict(changed=changed, total=total, ratio=changed / float(total),
	            box=box, max_delta=maxd, mean_abs_delta=acc / float(total * 3))


def emit(prefix, m):
	box = m["box"]
	bb = "%d,%d,%d,%d" % (box[0], box[1], box[2] - 1, box[3] - 1) if box else "none"
	print("%schanged_px=%d" % (prefix, m["changed"]))
	print("%stotal_px=%d" % (prefix, m["total"]))
	print("%sratio=%.6f" % (prefix, m["ratio"]))
	print("%sbbox=%s" % (prefix, bb))
	if box:
		print("%sbbox_w=%d" % (prefix, box[2] - box[0]))
		print("%sbbox_h=%d" % (prefix, box[3] - box[1]))
	print("%smax_delta=%d" % (prefix, m["max_delta"]))
	print("%smean_abs_delta=%.4f" % (prefix, m["mean_abs_delta"]))
	print("%sverdict=%s" % (prefix, "SAME" if m["changed"] == 0 else "CHANGED"))


if MODE == "dir":
	fa = sorted(glob.glob(os.path.join(A, "*.png")))
	fb = sorted(glob.glob(os.path.join(B, "*.png")))
	if not fa or not fb:
		err(4, "empty_set", "A=%s 帧 %d / B=%s 帧 %d" % (A, len(fa), B, len(fb)))
	if len(fa) != len(fb):
		err(4, "set_count_mismatch", "A=%d 帧 / B=%d 帧（按帧序配对，数量必须相同）"
		    % (len(fa), len(fb)))
	print("mode=set")
	print("set_frames=%d" % len(fa))
	maxr = 0.0
	changed_frames = 0
	for i, (x, y) in enumerate(zip(fa, fb), 1):
		m = metrics(x, y)
		print("frame\t%d\t%s\t%s\t%.6f\t%s" % (i, os.path.basename(x), os.path.basename(y),
		                                        m["ratio"], "SAME" if m["changed"] == 0 else "CHANGED"))
		maxr = max(maxr, m["ratio"])
		if m["changed"]:
			changed_frames += 1
	print("set_max_ratio=%.6f" % maxr)
	print("set_changed_frames=%d" % changed_frames)
	rc = 5 if (THR >= 0 and maxr > THR) else 0
	if THR >= 0:
		print("threshold=%.6f\tverdict=%s" % (THR, "OVER" if rc == 5 else "WITHIN"))
	sys.exit(rc)

print("mode=file")
m = metrics(A, B)
emit("", m)
rc = 5 if (THR >= 0 and m["ratio"] > THR) else 0
if THR >= 0:
	print("threshold=%.6f\tverdict=%s" % (THR, "OVER" if rc == 5 else "WITHIN"))
sys.exit(rc)
EOPY
}

# ------------------------------------------------------------------ 场景解析（先全量校验，再执行）
# 解析结果放这些数组里，执行阶段只消费数组（dry-run 也走同一套校验 ⇒ 坏 DSL 在 dry-run 就要红）
declare -a VA=() VT=()
SCENE_ACTIONS=0
SCENE_FRAMES=0
SCENE_SLEEPS=0

parse_scene() { # $1 = 文件路径或 -
	local src=$1 text lineno=0 line verb
	SCENE_TEXT=""
	if [ "$src" = "-" ]; then
		SCENE_TEXT=$(cat)
	else
		[ -f "$src" ] || die "场景文件不存在：$src"
		SCENE_TEXT=$(cat "$src")
	fi
	[ -n "$SCENE_TEXT" ] || usage_die "场景为空（$src）"
	while IFS= read -r line || [ -n "$line" ]; do
		lineno=$((lineno + 1))
		line=${line%$'\r'}
		line="${line#"${line%%[![:space:]]*}"}"
		line="${line%"${line##*[![:space:]]}"}"
		case "$line" in ''|\#*) continue ;; esac
		read -r -a f <<<"$line"
		verb=${f[0]}
		case "$verb" in
		sleep)
			[ ${#f[@]} -eq 2 ] || usage_die "第 $lineno 行：sleep 需要 1 个参数（$line）"
			is_secs "${f[1]}" || usage_die "第 $lineno 行：sleep 参数必须是非负数字（$line）"
			SCENE_SLEEPS=$((SCENE_SLEEPS + 1)) ;;
		frame)
			[ ${#f[@]} -le 2 ] || usage_die "第 $lineno 行：frame [NAME] 最多 1 个参数（$line）"
			SCENE_FRAMES=$((SCENE_FRAMES + 1)) ;;
		mouse)
			[ ${#f[@]} -ge 2 ] || usage_die "第 $lineno 行：mouse abs|rel|down|up …（$line）"
			case "${f[1]}" in
			abs) [ ${#f[@]} -eq 4 ] || usage_die "第 $lineno 行：mouse abs X Y（$line）"
				is_uint "${f[2]}" && is_uint "${f[3]}" || usage_die "第 $lineno 行：mouse abs 坐标必须是 0..65535 整数（$line）"
				[ "${f[2]}" -le 65535 ] && [ "${f[3]}" -le 65535 ] || usage_die "第 $lineno 行：mouse abs 坐标越界（$line）" ;;
			rel) [ ${#f[@]} -eq 4 ] || usage_die "第 $lineno 行：mouse rel DX DY（$line）"
				is_int "${f[2]}" && is_int "${f[3]}" || usage_die "第 $lineno 行：mouse rel 位移必须是整数（$line）" ;;
			down|up) [ ${#f[@]} -eq 2 ] || usage_die "第 $lineno 行：mouse ${f[1]} 不带参数（$line）" ;;
			*) usage_die "第 $lineno 行：未知 mouse 子命令 '${f[1]}'（只有 abs/rel/down/up）" ;;
			esac
			SCENE_ACTIONS=$((SCENE_ACTIONS + 1)) ;;
		touch)
			[ ${#f[@]} -ge 4 ] || usage_die "第 $lineno 行：touch tap|swipe …（$line）"
			case "${f[1]}" in
			tap) [ ${#f[@]} -eq 4 ] || usage_die "第 $lineno 行：touch tap X Y（$line）"
				is_uint "${f[2]}" && is_uint "${f[3]}" || usage_die "第 $lineno 行：touch tap 坐标必须是整数（$line）" ;;
			swipe) [ ${#f[@]} -ge 6 ] && [ ${#f[@]} -le 7 ] || usage_die "第 $lineno 行：touch swipe X1 Y1 X2 Y2 [ms]（$line）"
				local i
				for i in 2 3 4 5; do is_uint "${f[$i]}" || usage_die "第 $lineno 行：touch swipe 坐标必须是整数（$line）"; done
				if [ ${#f[@]} -eq 7 ]; then
					is_uint "${f[6]}" && [ "${f[6]}" -gt 0 ] || usage_die "第 $lineno 行：touch swipe ms 必须是正整数（$line）"
				fi ;;
			*) usage_die "第 $lineno 行：未知 touch 子命令 '${f[1]}'（只有 tap/swipe）" ;;
			esac
			SCENE_ACTIONS=$((SCENE_ACTIONS + 1)) ;;
		*) usage_die "第 $lineno 行：未知动作 '$verb'（见 --help 的 DSL）" ;;
		esac
		VA+=("$verb")
		VT+=("$line")
	done <<<"$SCENE_TEXT"
	[ "$SCENE_FRAMES" -ge 1 ] || usage_die "场景没有任何 frame 行 ⇒ 空集不可判定（至少要一帧）"
}

# ------------------------------------------------------------------ 动作执行
LAST_ACTION_MS=0
PENDING_PHASE=baseline
CUR_ACTION="-"
ACTION_FAIL=0

# 动作行 → 实际下发的命令（dry-run 与真跑共用同一个映射，避免两处漂移）
action_cmd() { # $1 = dry|real, $2 = DSL 原文
	local mode=$1 line=$2 dc
	set -- $line
	case "$1" in
	mouse)
		case "$2" in
		# T127 D4（r78）：ydotool → wlrctl pointer（zwlr_virtual_pointer 直接进 wlr_cursor，
		# 不产 evdev、不污染「物理设备」判定、不引假键盘；口径 = 逻辑坐标，见文件头注释）。
		abs) printf '%s wlrctl pointer move %s %s\n' "$AS_USER" "$3" "$4" ;;
		rel) printf '%s wlrctl pointer move %s %s\n' "$AS_USER" "$3" "$4" ;;
		down) printf '%s wlrctl pointer click left\n' "$AS_USER" ;;
		up) printf '%s wlrctl pointer click left\n' "$AS_USER" ;;
		esac ;;
	touch)
		# 坐标换算的唯一实现 = device-ctl（PITFALLS #849）；这里只拼命令行，不复制映射
		dc=$DEVICE_CTL
		[ "$mode" = dry ] && dc="$DEVICE_CTL --dry-run"
		if [ "$2" = tap ]; then
			printf '%s tap %s %s\n' "$dc" "$3" "$4"
		else
			printf '%s swipe %s %s %s %s %s\n' "$dc" "$3" "$4" "$5" "$6" "${7:-240}"
		fi ;;
	esac
}

# 两次注入动作之间至少 MIN_GAP 秒（uinput 建/毁 400+120 ms，§3.2 要求 ≥1 s）
gap_wait() {
	local now delta wait
	[ "$LAST_ACTION_MS" -eq 0 ] && return 0
	now=$(ms_now); delta=$((now - LAST_ACTION_MS))
	wait=$(awk -v d="$delta" -v g="$MIN_GAP" 'BEGIN { w = g - d / 1000.0; if (w > 0) printf "%.3f", w; else print "0" }')
	[ "$wait" = "0" ] || sleep "$wait"
}

# lrun —— 本地执行（touch 走 device/scripts/device-ctl，它自己 ssh 到设备；不能塞进 rrun 的 ssh 里）
lrun() { # lrun <命令> [超时]
	local cmd=$1 tmo=${2:-60}
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s\n' "$cmd"
		return 0
	fi
	printf '[%s] local :: %s\n' "$(date '+%F %T')" "$cmd" >>"$LOG"
	timeout -k 5 "$tmo" bash -c "$cmd"
}

do_action() { # $1 = DSL 原文, $2 = 实际下发的命令, $3 = remote|local（缺省 remote）
	local text=$1 cmd=$2 where=${3:-remote} rc=0
	gap_wait
	if [ "$where" = local ]; then lrun "$cmd" 60 || rc=$?; else rrun "$cmd" 40 || rc=$?; fi
	if [ "$rc" -ne 0 ]; then
		echo "ux-capture: 动作执行失败：$text" >&2
		ACTION_FAIL=$((ACTION_FAIL + 1))
		LAST_ACTION_MS=$(ms_now)
		return 1
	fi
	LAST_ACTION_MS=$(ms_now)
	CUR_ACTION=$text
	PENDING_PHASE=action
	return 0
}

# ------------------------------------------------------------------ run
MANIFEST=""
OUT=""
RUN_T0=0

do_frame() { # $1 = 名字
	local name=$1 idx file dims sha bytes ms PF=$PENDING_PHASE
	idx=$((FRAMES + 1))
	name=$(printf '%s' "${name:-frame}" | tr -c 'A-Za-z0-9._-' '_')
	[ -n "$name" ] || name=frame
	file=$(printf '%s/%04d-%s.png' "$OUT" "$idx" "$name")
	if ! grab_frame "$file"; then
		echo "ux-capture: 第 $idx 帧取帧失败（$name）⇒ 采样中止，已落盘的帧仍有效" >&2
		return 1
	fi
	dims=$(img_dims "$file") || { echo "ux-capture: 帧不是合法 PNG（$file）" >&2; return 1; }
	sha=$(sha256sum "$file" | cut -d' ' -f1)
	bytes=$(wc -c <"$file")
	ms=$(( $(ms_now) - RUN_T0 ))
	FRAMES=$idx
	printf '%d\t%s\t%s\t%s\t%s\t%d\t%s\t%d\t%s\t%s\t%s\n' \
		"$idx" "$name" "$PF" "$CUR_ACTION" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
		"$ms" "$sha" "$bytes" "${dims%x*}" "${dims#*x}" "$(basename "$file")" >>"$MANIFEST"
	printf '  frame %04d %-28s phase=%-8s %s %7sB  %s\n' "$idx" "$name" "$PF" "$dims" "$bytes" "$CUR_ACTION"
	PENDING_PHASE=settled      # 同一动作后的后续帧不再算「动作帧」
	return 0
}

cmd_run() {
	local scene=$1
	parse_scene "$scene"

	if [ "$SCENE_ACTIONS" -gt 0 ] && [ "$ALLOW_INPUT" != 1 ] && [ "$DRY" != 1 ]; then
		cat >&2 <<EOF
ux-capture: 场景含 $SCENE_ACTIONS 个注入动作，需要 --allow-input 才执行。
  会真的往这台平板的会话里注入输入（触摸/指针），可能改变界面与你正在看的屏幕。
  确认后重跑：$SELF run $scene --tag ${TAG:-run} --allow-input
  （只想看会下发什么：加 --dry-run）
EOF
		return 3
	fi

	[ -n "$TAG" ] || TAG=$(basename -- "${scene}" 2>/dev/null | sed 's/\.[^.]*$//')
	[ -n "$TAG" ] && [ "$TAG" != "-" ] || TAG=run
	TAG=$(printf '%s' "$TAG" | tr -c 'A-Za-z0-9._-' '-')

	if [ "$DRY" = 1 ]; then
		echo "[dry-run] 场景 $scene：帧 $SCENE_FRAMES / 动作 $SCENE_ACTIONS / 等待 $SCENE_SLEEPS"
		echo "[dry-run] 产物将落 $OUTROOT/ux-capture-$TAG-<ts>/（本次不建目录）"
		echo "[dry-run] ssh -n $TAB $(shq "$AS_USER wlr-randr")   # 取 mode/transform/scale"
		local i
		for i in "${!VA[@]}"; do
			case "${VA[$i]}" in
			frame) echo "[dry-run] 截帧：$AS_USER grim /tmp/ux-capture-grab-<pid>.png → scp 回 → <序号>-<名>.png   # ${VT[$i]}" ;;
			sleep) echo "[dry-run] sleep ${VT[$i]#sleep }" ;;
			touch) echo "[dry-run] $(action_cmd dry "${VT[$i]}")   # 逻辑坐标，换算在 device-ctl 内" ;;
			mouse) echo "[dry-run] ssh -n $TAB $(shq "$(action_cmd dry "${VT[$i]}")")" ;;
			esac
		done
		[ "$SCENE_ACTIONS" -gt 0 ] && echo "[dry-run] ⚠ mouse abs 在本机等价相对移动（虚拟设备只有 REL）；touch 的落点须先标定"
		return 0
	fi

	local ts; ts=$(date +%Y%m%d-%H%M%S)
	OUT=$OUTROOT/ux-capture-$TAG-$ts
	mkdir -p "$OUT" || { echo "ux-capture: 建不了产物目录 $OUT" >&2; return 1; }
	MANIFEST=$OUT/MANIFEST.tsv
	LOG=$OUT/cmd.log
	printf '# ux-capture manifest v1\ttag=%s\tts=%s\n' "$TAG" "$ts" >"$MANIFEST"
	printf '# idx\tname\tphase\taction\tat_utc\telapsed_ms\tsha256\tbytes\twidth\theight\tpng\n' >>"$MANIFEST"
	printf '%s\n' "$SCENE_TEXT" >"$OUT/scene.txt"

	need_device
	local geom mw mh tf sc uname_s
	geom=$(display_geom) || { echo "ux-capture: 取不到显示几何（wlr-randr 无 mode/transform/scale；屏没起？）" >&2; return 1; }
	read -r mw mh tf sc <<<"$geom"
	if [ "$DEVICE_STUB" = 1 ]; then uname_s=stub; else uname_s=$(rrun 'uname -r' 10); fi
	printf '# device uname=%s\n# display %sx%s transform=%s scale=%s\n' "$uname_s" "$mw" "$mh" "$tf" "$sc" >>"$MANIFEST"

	RUN_T0=$(ms_now)
	FRAMES=0
	local i verb line
	for i in "${!VA[@]}"; do
		verb=${VA[$i]}; line=${VT[$i]}
		set -- $line
		case "$verb" in
		sleep) sleep "$2"; PENDING_PHASE=settled ;;
		frame) do_frame "${2:-}" || return 1 ;;
		mouse) do_action "$line" "$(action_cmd real "$line")" remote ;;
		touch) do_action "$line" "$(action_cmd real "$line")" local ;;
		esac
	done

	write_summary "$uname_s" "$mw" "$mh" "$tf" "$sc" "$geom"
	report_out "$geom"
	return 0
}

# 逐帧 sha / 与前一帧的像素差
frame_table() {
	local dir=$1 n i f prev ratio bbox phase name act
	n=$(grep -c -v '^#' "$dir/MANIFEST.tsv" 2>/dev/null || echo 0)
	printf '| # | 帧 | 阶段 | 触发动作 | 尺寸 | 字节 | sha8 | vs 前一帧 |\n|---|---|---|---|---|---|---|---|\n'
	prev=""
	while IFS=$'\t' read -r idx name phase act _at ms sha bytes w h png; do
		case "$idx" in '#'*|'') continue ;; esac
		if [ -n "$prev" ] && [ -f "$dir/$prev" ] && [ -f "$dir/$png" ]; then
			local m; m=$(_diff_py file "$dir/$prev" "$dir/$png" 2>/dev/null)
			ratio=$(printf '%s\n' "$m" | sed -n 's/^ratio=//p')
			bbox=$(printf '%s\n' "$m" | sed -n 's/^bbox=//p')
			[ -n "$ratio" ] || { ratio="ERR"; bbox="-"; }
		else
			ratio="-"; bbox="-"
		fi
		printf '| %s | %s | %s | %s | %sx%s | %s | %s | %s |\n' \
			"$idx" "$name" "$phase" "$act" "$w" "$h" "$bytes" "${sha:0:8}" \
			"$( [ "$ratio" = "-" ] && echo "—" || echo "$ratio @ $bbox" )"
		prev=$png
	done <"$dir/MANIFEST.tsv"
}

write_summary() {
	local uname_s=$1 mw=$2 mh=$3 tf=$4 sc=$5 geom=$6
	local nshas nframes changed
	nframes=$FRAMES
	nshas=$(grep -v '^#' "$MANIFEST" | cut -f7 | sort -u | wc -l)
	changed=$((nshas - 1)); [ "$changed" -ge 0 ] || changed=0
	local scene_sha; scene_sha=$(sha256sum "$OUT/scene.txt" | cut -d' ' -f1)
	{
		echo "# ux-capture $TAG — $TS_DISPLAY"
		echo
		echo "- 场景：\`scene.txt\`（sha256 ${scene_sha:0:16}…，帧 $SCENE_FRAMES / 动作 $SCENE_ACTIONS / 等待 $SCENE_SLEEPS）"
		echo "- 设备：uname=\`$uname_s\`；DSI-1 ${mw}x${mh} Transform $tf Scale $sc"
		echo "- 帧空间：PNG 像素（grim 原样落盘；本机 3040x1902 RGBA）"
		echo "- 动作间隔下限：${MIN_GAP}s（uinput 建 400 ms + 收尾 120 ms，inventory §3.2 ≥1 s）"
		echo
		echo "## 帧表"
		echo
		frame_table "$OUT"
		echo
		echo "## 判定"
		echo
		echo "- 帧数 $nframes；不同 sha 的帧 $nshas（有视觉变化的相邻帧 $changed 处）"
		if [ "$nshas" -le 1 ]; then
			echo "- **⚠ 全程静止（所有帧 sha 相同）**：这**不**等于「产品没复现」——注入可能空转"
			echo "  （PITFALLS #893：fifo 权限 / phoc 抱死 inode / 落点不在可交互区，全都表现成「零像素变化」）。"
			echo "  下一步：\`libinput debug-events --device <eventN>\` 看事件到没到内核，"
			echo "  \`WAYLAND_DEBUG=1\` 看客户端收没收到（#895 第二预防条）。"
		else
			echo "- 画面有变化 ⇒ 输入至少改变了呈现；具体「对不对」还要配语义判据"
			echo "  （\`device-ctl windows\` / \`device-ctl a11y-dump\`）。"
		fi
		if [ "$ACTION_FAIL" -gt 0 ]; then echo "- **$ACTION_FAIL 个注入动作执行失败**（见 cmd.log）"; fi
		echo
		echo "## 怎么拿它抓某个 bug 的动作序列"
		echo
		echo "1. 复现序列写成场景文件：每步一个动作行，动作后紧跟一个 \`frame\`（动作帧），"
		echo "   要观察稳定态再补 \`sleep 1\` + \`frame\`（截图帧）。"
		echo "2. 先跑一次 \`--dry-run\` 核命令行，再 \`--allow-input\` 真跑。"
		echo "3. \`diff\` 同一场景两次采样（修前/修后，或两台单元）⇒ ratio/bbox 就是回归判据。"
		echo "4. 判红/判绿写进台账时，引用帧文件的 sha8 + diff 的 ratio/bbox，别写「看起来好了」。"
		echo
		echo "## 复现"
		echo
		echo '```sh'
		echo "$SELF run $OUT/scene.txt --tag ${TAG}-rerun --allow-input${ALLOW_INPUT:+}"
		echo "$SELF diff $OUT $OUTROOT/ux-capture-${TAG}-<另一时刻>"
		echo '```'
	} >"$OUT/SUMMARY.md"
}

report_out() {
	local geom=$1 nshas
	nshas=$(grep -v '^#' "$MANIFEST" | cut -f7 | sort -u | wc -l)
	echo
	echo "== ux-capture $TAG =="
	echo "  目录   $OUT"
	echo "  帧数   $FRAMES（不同 sha 的帧 $nshas）"
	echo "  几何   $geom（mode mw mh / transform / scale）"
	[ "$ACTION_FAIL" -gt 0 ] && echo "  ⚠ 注入失败 $ACTION_FAIL 次（见 $LOG）"
	if [ "$nshas" -le 1 ]; then
		echo "  ⚠ 全程静止：所有帧 sha 相同 ⇒ 可能是注入空转（PITFALLS #893），别当「没复现」"
	fi
	echo "  MANIFEST $MANIFEST"
	echo "  SUMMARY  $OUT/SUMMARY.md"
}

# ------------------------------------------------------------------ list
cmd_list() {
	local dir=${1:-}
	if [ -z "$dir" ]; then
		local found=0 d n first last
		for d in "$OUTROOT"/ux-capture-*; do
			[ -d "$d" ] || continue
			found=1
			if [ -f "$d/MANIFEST.tsv" ]; then
				n=$(grep -c -v '^#' "$d/MANIFEST.tsv")
				first=$(grep -v '^#' "$d/MANIFEST.tsv" | head -1 | cut -f7 | cut -c1-8)
				last=$(grep -v '^#' "$d/MANIFEST.tsv" | tail -1 | cut -f7 | cut -c1-8)
			else
				# 没有 MANIFEST 就不是本工具的采样（可能是容器目录/别家产物）——不许报 frames=0 冒充「空采样」
				n="?"; first="-"; last="-"
			fi
			printf '%s\tframes=%s\tfirst=%s\tlast=%s\t%s\n' "$(basename "$d")" "$n" "$first" "$last" \
				"$( [ "$n" = "?" ] && echo "NO-MANIFEST(非本工具采样)" \
					|| { [ "$first" = "$last" ] && [ "$first" != "-" ] && echo "STATIC(全同)"; } )"
		done
		[ "$found" = 1 ] || echo "ux-capture: $OUTROOT 下还没有 ux-capture-* 采样目录" >&2
		return 0
	fi
	[ -d "$dir" ] || usage_die "list：$dir 不是目录"
	[ -f "$dir/MANIFEST.tsv" ] || usage_die "list：$dir 里没有 MANIFEST.tsv（不是 ux-capture 目录？）"
	local n; n=$(grep -c -v '^#' "$dir/MANIFEST.tsv")
	printf 'idx\tname\tphase\taction\tsha8\tbytes\tdims\tpng\n'
	grep -v '^#' "$dir/MANIFEST.tsv" | while IFS=$'\t' read -r idx name phase act _at ms sha bytes w h png; do
		printf '%s\t%s\t%s\t%s\t%s\t%s\t%sx%s\t%s\n' "$idx" "$name" "$phase" "$act" \
			"${sha:0:8}" "$bytes" "$w" "$h" "$png"
	done
	echo "frames=$n"
}

# ------------------------------------------------------------------ diff
cmd_diff() {
	local a=${1:-} b=${2:-} mode=file
	[ -n "$a" ] && [ -n "$b" ] || usage_die "diff 需要两个 PNG 或两个采样目录"
	if [ -d "$a" ] || [ -d "$b" ]; then
		[ -d "$a" ] && [ -d "$b" ] || usage_die "diff：一边是目录一边是文件，口径不一致（$a / $b）"
		mode=dir
	else
		[ -f "$a" ] && [ -f "$b" ] || usage_die "diff：文件不存在（$a / $b）"
	fi
	_diff_py "$mode" "$a" "$b"
	local rc=$?
	return $rc
}

# ------------------------------------------------------------------ selftest
SELFTEST_DIR=""
selftest() {
	local fails=0 ST
	ST=$(mktemp -d /tmp/uxcap-selftest.XXXXXX) || { echo "selftest: mktemp 失败" >&2; return 2; }
	SELFTEST_DIR=$ST    # 全局：EXIT trap 里要读（local 变量在 trap 里是未绑定的，set -u 会炸）
	trap 'rm -rf "$SELFTEST_DIR"' EXIT
	mkpng() { python3 - "$@" <<'EOPY'
import sys
from PIL import Image
path, w, h, r, g, b = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
im = Image.new("RGB", (w, h), (r, g, b))
if len(sys.argv) > 8:
	im.putpixel((int(sys.argv[7]), int(sys.argv[8])), (255, 255, 255))
im.save(path)
EOPY
	}
	chk() { # chk <case> <期望 rc> <实际 rc> [说明]
		if [ "$2" = "$3" ]; then printf 'PASS  %-34s rc=%s %s\n' "$1" "$3" "${4:-}"
		else printf 'FAIL  %-34s 期望 rc=%s 实际 rc=%s %s\n' "$1" "$2" "$3" "${4:-}"; fails=$((fails + 1)); fi
	}
	say() { printf '      %s\n' "$*"; }

	echo "== ux-capture --selftest（纯本地夹具，不碰设备）=="
	mkdir -p "$ST/good" "$ST/empty"
	mkpng "$ST/good/a.png" 10 10 20 20 20
	mkpng "$ST/good/b.png" 10 10 20 20 20 2 3      # 只差 1 像素（10x10 ⇒ ratio 0.010000）
	mkpng "$ST/good/c.png" 10 10 20 20 20            # 与 a 完全相同
	mkpng "$ST/big.png" 16 16 20 20 20
	head -c 64 /dev/urandom >"$ST/bad.png"
	mkdir -p "$ST/setA" "$ST/setB" "$ST/setC"
	cp "$ST/good/a.png" "$ST/setA/0001-a.png"; cp "$ST/good/b.png" "$ST/setA/0002-b.png"
	cp "$ST/good/a.png" "$ST/setB/0001-a.png"; cp "$ST/good/b.png" "$ST/setB/0002-b.png"
	cp "$ST/good/a.png" "$ST/setC/0001-a.png"

	# --- 坏输入三类：必须红 ---
	echo
	echo "-- 坏夹具 1/3：坏 PNG（64 字节随机数，扩展名 .png）"
	out=$(_diff_py file "$ST/bad.png" "$ST/good/a.png"); rc=$?
	say "$(printf '%s\n' "$out" | head -2 | tr '\n' ' ')"
	chk "bad_png" 4 "$rc" "rc 必须 4（不许当 0 差异）"

	echo "-- 坏夹具 2/3：尺寸不一致（10x10 vs 16x16）"
	out=$(_diff_py file "$ST/good/a.png" "$ST/big.png"); rc=$?
	say "$(printf '%s\n' "$out" | head -2 | tr '\n' ' ')"
	chk "size_mismatch" 4 "$rc"

	echo "-- 坏夹具 3/3：空集（两个目录，各 0/2 帧）"
	out=$(_diff_py dir "$ST/empty" "$ST/setA"); rc=$?
	say "$(printf '%s\n' "$out" | head -2 | tr '\n' ' ')"
	chk "empty_set" 4 "$rc"
	out=$(_diff_py dir "$ST/empty" "$ST/empty"); rc=$?
	chk "empty_set(两侧皆空)" 4 "$rc" "$(printf '%s\n' "$out" | head -1)"
	out=$(_diff_py dir "$ST/setA" "$ST/setC"); rc=$?
	chk "set_count_mismatch" 4 "$rc" "2 帧 vs 1 帧"

	# --- 好输入：必须绿且数值可核 ---
	echo
	out=$(_diff_py file "$ST/good/a.png" "$ST/good/b.png"); rc=$?
	chk "good_pair(1 像素差)" 0 "$rc"
	say "$(printf '%s\n' "$out" | tr '\n' ' ')"
	local ratio bbox
	ratio=$(printf '%s\n' "$out" | sed -n 's/^ratio=//p')
	bbox=$(printf '%s\n' "$out" | sed -n 's/^bbox=//p')
	[ "$ratio" = "0.010000" ] && { echo "PASS  ratio 数值可核 (0.010000)"; } || { echo "FAIL  ratio=$ratio（期望 0.010000）"; fails=$((fails + 1)); }
	[ "$bbox" = "2,3,2,3" ] && { echo "PASS  bbox 定位可核 (2,3,2,3)"; } || { echo "FAIL  bbox=$bbox（期望 2,3,2,3）"; fails=$((fails + 1)); }
	out=$(_diff_py file "$ST/good/a.png" "$ST/good/c.png"); rc=$?
	chk "identical_pair" 0 "$rc" "$(printf '%s\n' "$out" | sed -n 's/^bbox=//p')"
	out=$(_diff_py dir "$ST/setA" "$ST/setB"); rc=$?
	chk "good_set(2v2)" 0 "$rc" "$(printf '%s\n' "$out" | sed -n 's/^set_changed_frames=//p')"
	THR=0.005
	out=$(_diff_py file "$ST/good/a.png" "$ST/good/b.png"); rc=$?
	chk "threshold 0.005 vs ratio 0.01" 5 "$rc" "过阈必须 5"
	THR=-1

	# --- DSL 校验 / 注入闸 / dry-run ---
	echo
	printf 'frame a\nbogus x\n' >"$ST/s-badverb.txt"
	UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-badverb.txt" --dry-run >/dev/null 2>&1; chk "DSL 未知动作" 2 $?
	printf 'mouse abs 10\nframe a\n' >"$ST/s-badarg.txt"
	UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-badarg.txt" --dry-run >/dev/null 2>&1; chk "DSL 参数不足" 2 $?
	printf 'sleep 1\n' >"$ST/s-noframe.txt"
	UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-noframe.txt" --dry-run >/dev/null 2>&1; chk "DSL 0 帧（空集）" 2 $?
	printf '' >"$ST/s-empty.txt"
	UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-empty.txt" --dry-run >/dev/null 2>&1; chk "DSL 空文件" 2 $?
	printf 'mouse rel 10 10\nframe a\n' >"$ST/s-act.txt"
	UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-act.txt" >/dev/null 2>&1; chk "无 --allow-input（闸）" 3 $?
	[ -d "$ST/out" ] && { echo "FAIL  注入闸之前不该建产物目录"; fails=$((fails + 1)); } || echo "PASS  注入闸之前未建产物目录"
	out=$(UXCAP_OUTROOT=$ST/out "$SELF" run "$ST/s-act.txt" --allow-input --dry-run 2>&1); rc=$?
	chk "dry-run 带动作" 0 "$rc"
	printf '%s\n' "$out" | grep -q 'wlrctl pointer move' && echo "PASS  dry-run 打印了将下发的 wlrctl pointer 行" \
		|| { echo "FAIL  dry-run 没打印 wlrctl pointer 行"; fails=$((fails + 1)); }
	[ -d "$ST/out" ] && { echo "FAIL  dry-run 不该建产物目录"; fails=$((fails + 1)); } || echo "PASS  dry-run 未落盘"

	# --- 全链路（取帧桩）：MANIFEST / SUMMARY / 命名 ---
	echo
	mkdir -p "$ST/fix"
	mkpng "$ST/fix/frame-1.png" 12 12 10 10 10
	mkpng "$ST/fix/frame-2.png" 12 12 10 10 10 5 5
	cat >"$ST/grabstub.sh" <<'EOS'
#!/bin/sh
n=$(cat "$UXCAP_STUB_DIR/counter" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" >"$UXCAP_STUB_DIR/counter"
src="$UXCAP_STUB_DIR/frame-$n.png"; [ -f "$src" ] || src="$UXCAP_STUB_DIR/frame-1.png"
cp "$src" "$1"
EOS
	chmod +x "$ST/grabstub.sh"
	printf 'frame pre\nsleep 0.01\nframe during\nsleep 0.01\nframe after\n' >"$ST/s-full.txt"
	out=$(UXCAP_DEVICE_STUB=1 UXCAP_STUB_DIR=$ST/fix UXCAP_GRAB_STUB=$ST/grabstub.sh UXCAP_OUTROOT=$ST/out \
		"$SELF" run "$ST/s-full.txt" --tag st 2>&1); rc=$?
	chk "全链路 run（取帧桩）" 0 "$rc"
	d=$(ls -d "$ST"/out/ux-capture-st-* 2>/dev/null | head -1)
	[ -n "$d" ] && echo "PASS  产物目录命名 device/out/ux-capture-<tag>-<ts>/" || { echo "FAIL  产物目录缺失"; fails=$((fails + 1)); }
	rows=$(grep -c -v '^#' "$d/MANIFEST.tsv" 2>/dev/null)
	chk_eq() { if [ "$2" = "$3" ]; then printf 'PASS  %-34s %s\n' "$1" "$3"; else printf 'FAIL  %-34s 期望 %s 实际 %s\n' "$1" "$2" "$3"; fails=$((fails + 1)); fi; }
	chk_eq "MANIFEST 3 行" 3 "$rows"
	chk_eq "帧文件名 0001-pre.png" "0001-pre.png" "$(basename "$(set -- "$d"/0001-*; printf '%s' "$1")")"
	chk_eq "首帧 phase" baseline "$(grep -v '^#' "$d/MANIFEST.tsv" | head -1 | cut -f3)"
	chk_eq "第二帧 phase" settled "$(grep -v '^#' "$d/MANIFEST.tsv" | sed -n 2p | cut -f3)"
	chk_eq "MANIFEST 列数" 11 "$(grep -v '^#' "$d/MANIFEST.tsv" | head -1 | awk -F'\t' '{print NF}')"
	[ -s "$d/SUMMARY.md" ] && echo "PASS  SUMMARY.md 已生成" || { echo "FAIL  SUMMARY.md 缺失"; fails=$((fails + 1)); }
	[ -s "$d/scene.txt" ] && echo "PASS  scene.txt 已留存（可重跑）" || { echo "FAIL  scene.txt 缺失"; fails=$((fails + 1)); }
	out=$("$SELF" list "$d" 2>&1); rc=$?
	chk "list <dir>" 0 "$rc" "$(printf '%s\n' "$out" | tail -1)"
	# 全同帧 ⇒ 必须打静止告警（不是静默通过）
	mkdir -p "$ST/static"
	mkpng "$ST/static/frame-1.png" 12 12 10 10 10
	printf 'frame x\nsleep 0.01\nframe y\n' >"$ST/s-static.txt"
	out=$(UXCAP_DEVICE_STUB=1 UXCAP_STUB_DIR=$ST/static UXCAP_GRAB_STUB=$ST/grabstub.sh UXCAP_OUTROOT=$ST/out \
		"$SELF" run "$ST/s-static.txt" --tag static 2>&1)
	printf '%s\n' "$out" | grep -q '全程静止' && echo "PASS  全同帧 ⇒ 打「全程静止」告警" \
		|| { echo "FAIL  全同帧没有告警（会把空转当没复现）"; fails=$((fails + 1)); }

	echo
	if [ "$fails" -eq 0 ]; then echo "self-test PASS"; return 0; fi
	echo "self-test FAIL（$fails 条）"; return 1
}

# ------------------------------------------------------------------ 主流程
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
	case "$1" in
	run|list|diff) CMD=$1; shift; ARGS=("$@"); break ;;
	--selftest) CMD=selftest; shift ;;
	-h|--help) usage; exit 0 ;;
	*) echo "ux-capture: 未知子命令 '$1'" >&2; usage >&2; exit 2 ;;
	esac
done

# 子命令选项解析（run/diff 共用 --threshold/--tol；run 另支持 --tag/--allow-input/--dry-run）
POS=()
set -- "${ARGS[@]+"${ARGS[@]}"}"
while [ $# -gt 0 ]; do
	case "$1" in
	--tag) TAG=${2:?--tag 需要值}; shift 2 ;;
	--allow-input) ALLOW_INPUT=1; shift ;;
	--dry-run) DRY=1; shift ;;
	--threshold) THR=${2:?--threshold 需要值}; shift 2 ;;
	--tol) TOL=${2:?--tol 需要值}; shift 2 ;;
	--min-gap) MIN_GAP=${2:?--min-gap 需要值}; shift 2 ;;
	--) shift; POS+=("$@"); break ;;
	-) POS+=("-"); shift ;;          # `run -` = 从 stdin 读场景
	-*) die "未知选项 '$1'" ;;
	*) POS+=("$1"); shift ;;
	esac
done
is_num "$THR" || die "--threshold 必须是数字（收到 '$THR'）"
is_uint "$TOL" || die "--tol 必须是整数"
is_num "$MIN_GAP" || die "--min-gap 必须是数字"

case "$CMD" in
selftest) selftest; exit $? ;;
run)
	[ ${#POS[@]} -eq 1 ] || usage_die "run 需要且只需要一个场景文件（或 - 读 stdin）"
	TS_DISPLAY=$(date '+%F %T %Z')
	cmd_run "${POS[0]}"; exit $? ;;
list) cmd_list "${POS[0]:-}"; exit $? ;;
diff)
	[ ${#POS[@]} -eq 2 ] || usage_die "diff A B"
	cmd_diff "${POS[0]}" "${POS[1]}"; exit $? ;;
*) echo "ux-capture: 缺少子命令（run|list|diff|--selftest）" >&2; usage >&2; exit 2 ;;
esac
