#!/bin/bash
# acceptance-automation.sh — 触屏 / 音频 / 输入法 三条设备验收链的自动化入口（2026-12-06 第二十八轮 lane g）
#
# 目的：把「触屏点得中、音频出得声、输入法自动弹出」这三件只能人肉看的验收，
#       变成一条可重复、有阳性/阴性对照、且诚实 SKIP 的命令。所有设备访问只走
#       scripts/device-ctl（统一设备锁 + timeout + 日志），脚本本身不裸 ssh。
#
# 用法：
#   scripts/acceptance-automation.sh touch      # 触屏：靶子开 + 空白不开，各两次
#   scripts/acceptance-automation.sh audio      # 音频：专用 null-sink，有声档 RMS 超阈 / 静音档低于阈
#   scripts/acceptance-automation.sh ime        # 输入法：GTK4 靶子 → client enable + OSK Visible=true
#   scripts/acceptance-automation.sh --all      # 三条全跑，并重写 run.tsv
#   scripts/acceptance-automation.sh --self-test# 纯离线：判据函数 + NEG 变异（不碰设备）
#
# 退出码（三态）：0 = PASS；1 = FAIL；2 = SKIP（设备不可达/锁屏/缺件）或用法错。
#
# 判据（每条都必须能红）：
#   touch  正：点靶子输入框，靶子 CLICKS 严格递增（两次）；负：点窗口外空白，CLICKS 不变（两次）。
#          tap 坐标走 scripts/device-ctl tap 的**逻辑坐标**换算（PITFALLS #849）。
#   audio  专用 null-sink `acc-audio-r28` 的 monitor 用 parec 采原始 s16：
#          有声档（1 kHz 正弦进 sink）RMS ≥ TONE_MIN；静音档（不放声）RMS < SILENT_MAX。
#          阴性对照 = 静音档必须低于阈（若静音档也超阈则 FAIL）。不碰默认 sink/音量、不吵用户。
#   ime    GTK4 靶子（WAYLAND_DEBUG=1）点输入框后必须同时满足：
#          ① 客户端日志有 `zwp_text_input_v3#N.enable()`（自动弹出链第一段）；
#          ② `sm.puri.OSK0` 的 Visible = true（IM/合成器侧真的把键盘画出来）。
#          任一缺失 ⇒ FAIL 并打印断点（哪一段没有）。
#
# 产物：$ACCEPT_OUT（默认 out/acceptance-r28-20261206）/run.tsv（case<TAB>verdict<TAB>reading<TAB>evidence）
#       + 每条 case 的原始读数 <case>.log + 截图/原始 raw。
#
# 环境覆盖：DEVICE_CTL（默认 scripts/device-ctl）、ACCEPT_OUT、ACC_SINK（默认 acc-audio-r28）、
#           TONE_MIN（默认 200）、SILENT_MAX（默认 32）、ACC_APP_PREFIX（靶子 app-id 前缀）。
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || exit 2

DC=${DEVICE_CTL:-$ROOT/scripts/device-ctl}
OUT=${ACCEPT_OUT:-$ROOT/out/acceptance-r28-20261206}
SINK=${ACC_SINK:-acc-audio-r28}
TONE_MIN=${TONE_MIN:-200}
SILENT_MAX=${SILENT_MAX:-32}
APP_PREFIX=${ACC_APP_PREFIX:-acc28}
DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
# 与 device-ctl / audio-path-verdict 同口径：会话身份需要 WAYLAND 与 user bus 两个地址
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus WAYLAND_DISPLAY=$WAYLAND_DISP"
TARGET_DEV=${TARGET_DEV:-/usr/local/bin/elden-osk-flow-target}

mkdir -p "$OUT" 2>/dev/null || true
RUNTSV=$OUT/run.tsv

dc() { "$DC" "$@"; }
dsh() { "$DC" ssh "$1"; }
say() { printf '%s\n' "$*"; }
die_usage() { echo "acceptance-automation: $*" >&2; sed -n '3,30p' "$SELF" | sed 's/^# \{0,1\}//'; exit 2; }

record() { # record <case> <verdict> <reading> <evidence>
	printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >>"$RUNTSV"
}

# --------------------------------------------------------------- 纯判据（离线可自证）
# touch_verdict <pos0> <pos1> <pos2> <neg0> <neg1> <neg2> → 0=PASS 1=FAIL
touch_verdict() {
	local p0=$1 p1=$2 p2=$3 n0=$4 n1=$5 n2=$6
	case "$p0$p1$p2$n0$n1$n2" in *[!0-9]*) return 1 ;; esac
	[ "$p1" -gt "$p0" ] && [ "$p2" -gt "$p1" ] || return 1
	[ "$n1" = "$n0" ] && [ "$n2" = "$n1" ] || return 1
	return 0
}
# audio_verdict <tone_rms> <silent_rms> → 0=PASS 1=FAIL
audio_verdict() {
	awk -v t="${1:-}" -v s="${2:-}" -v tmin="$TONE_MIN" -v smax="$SILENT_MAX" 'BEGIN {
		if (t !~ /^[0-9]+(\.[0-9]+)?$/ || s !~ /^[0-9]+(\.[0-9]+)?$/) exit 1
		exit (t + 0 >= tmin + 0 && s + 0 < smax + 0) ? 0 : 1 }'
}
# ime_verdict <client_enable_1|0> <visible_true|false> → 0=PASS 1=FAIL
ime_verdict() {
	[ "${1:-0}" = 1 ] && [ "${2:-false}" = true ] && return 0
	return 1
}

# --------------------------------------------------------------- 设备前置
device_ready() {
	dc wait-ssh 10 >/dev/null 2>&1 || { SKIP_WHY="设备不可达（device-ctl wait-ssh 失败）"; return 1; }
	local phoc
	phoc=$(dsh 'ps -eo comm | grep -cx phoc' 2>/dev/null | tr -dc '0-9')
	[ "${phoc:-0}" -ge 1 ] || { SKIP_WHY="无 phoc 会话（锁屏/greeter 或桌面没起）"; return 1; }
	# DPMS Off 时 grim/wlr-randr 都拿不到有效帧；注入一个 Space 唤醒（不动锁屏/配置）
	if [ "$(dsh 'cat /sys/class/drm/card0-DSI-1/dpms 2>/dev/null')" = Off ]; then
		dc key space >/dev/null 2>&1; sleep 2
	fi
	return 0
}

# 显示几何：echo "mode_w mode_h transform scale"（同 device-ctl display_geom 口径）
get_geom() {
	local i g
	for i in 1 2 3; do
		g=$(dsh "$AS_USER wlr-randr" 2>/dev/null | awk '
			/px,/ { m=$1; sub(/x/," ",m); if ($0 ~ /current/) cur=m; else if (first=="") first=m; next }
			/Transform:/ { t=$2 }
			/Scale:/ { s=$2 }
			END { pick=(cur!="")?cur:first; if (pick==""||t==""||s=="") exit 1; split(pick,a," "); print a[1], a[2], t+0, s+0 }')
		[ -n "$g" ] && { printf '%s\n' "$g"; return 0; }
		dc key space >/dev/null 2>&1; sleep 1
	done
	return 1
}

# dump_target <app> <key> → 值
dump_target() {
	dsh "$AS_USER $TARGET_DEV --dump --app-id $1" 2>/dev/null | awk -F= -v k="$2" '$1==k{sub(/^[^=]*=/,""); print; exit}'
}

# 靶子输入框中心（grim 像素）→ echo "gx gy"；靠洋红底色找包围盒，不猜窗口位置
entry_center_px() { # <png>
	python3 - "$1" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
px = im.load()
minx = miny = 10**9; maxx = maxy = -1; n = 0
for y in range(0, h, 2):
    for x in range(0, w, 2):
        r, g, b = px[x, y]
        if r > 200 and g < 80 and b > 200:
            n += 1
            minx = min(minx, x); maxx = max(maxx, x)
            miny = min(miny, y); maxy = max(maxy, y)
if n < 50:
    sys.exit(1)
print((minx + maxx) // 2, (miny + maxy) // 2)
PY
}

launch_target() { # <app> <debug:0|1>
	local app=$1 dbg=$2 pre="" pat
	[ "$dbg" = 1 ] && pre="WAYLAND_DEBUG=1"
	# pkill -f 会匹配到本命令自己的命令行（PITFALLS 设备侧自匹配）；用字符组打断字面量，
	# 且把 pkill 与「含字面 app-id 的启动命令」拆成两条 ssh（否则启动参数里的 app-id 会让 pkill 自杀）
	pat="[${app:0:1}]${app:1}"
	dsh "pkill -f -- '--app-id $pat' 2>/dev/null; true" >/dev/null 2>&1
	dsh "rm -f /tmp/$app.log /tmp/elden-osk-flow-$app.state; timeout 120 $AS_USER $pre setsid $TARGET_DEV --entry --app-id $app --text abcde --purpose normal --completion never --settle 2 >/tmp/$app.log 2>&1 </dev/null & echo launched" >/dev/null 2>&1
}
wait_mapped() { # <app> <secs>
	local i
	for i in $(seq 1 "$2"); do
		[ "$(dump_target "$1" WINDOW_MAPPED)" = yes ] && return 0
		sleep 1
	done
	return 1
}
kill_target() { local pat="[${1:0:1}]${1:1}"; dsh "pkill -f -- '--app-id $pat' 2>/dev/null; rm -f /tmp/elden-osk-flow-$1.state; true" >/dev/null 2>&1; }

# --------------------------------------------------------------- touch
case_touch() {
	local log=$OUT/touch.log; : >"$log"
	if ! device_ready; then
		record touch SKIP "$SKIP_WHY" touch.log; say "touch: SKIP $SKIP_WHY"; return 2
	fi
	local geom mw mh tf sc
	geom=$(get_geom) || { record touch SKIP "取不到 wlr-randr 几何" touch.log; say "touch: SKIP 取不到显示几何"; return 2; }
	read -r mw mh tf sc <<<"$geom"
	# 逻辑尺寸（transform 90/270 时 mode 轴对调）
	local lw lh
	if [ "$tf" = 90 ] || [ "$tf" = 270 ]; then lw=$(awk -v a="$mh" -v s="$sc" 'BEGIN{printf "%d",a/s}'); lh=$(awk -v a="$mw" -v s="$sc" 'BEGIN{printf "%d",a/s}')
	else lw=$(awk -v a="$mw" -v s="$sc" 'BEGIN{printf "%d",a/s}'); lh=$(awk -v a="$mh" -v s="$sc" 'BEGIN{printf "%d",a/s}'); fi
	say "touch: geom=${mw}x${mh} transform=$tf scale=$sc logical=${lw}x${lh}" | tee -a "$log"

	local app=${APP_PREFIX}touch png=$OUT/touch-target.png
	# 收起上一次可能残留的 OSK，避免遮住靶子
	dsh "$AS_USER busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false" >/dev/null 2>&1
	launch_target "$app" 0
	if ! wait_mapped "$app" 12; then
		kill_target "$app"; record touch FAIL "靶子未 mapped" touch.log; say "touch: FAIL 靶子未 mapped"; return 1
	fi
	sleep 1
	dc grab "$png" >/dev/null 2>&1 || { kill_target "$app"; record touch SKIP "grab 失败" touch.log; say "touch: SKIP grab 失败"; return 2; }
	local gx gy
	gx=$(entry_center_px "$png" | awk '{print $1}') || true
	gy=$(entry_center_px "$png" | awk '{print $2}') || true
	if [ -z "${gx:-}" ] || [ -z "${gy:-}" ]; then
		kill_target "$app"; record touch FAIL "找不到洋红输入框" touch.log; say "touch: FAIL 找不到洋红输入框"; return 1
	fi
	local lx ly
	lx=$(awk -v g="$gx" -v s="$sc" 'BEGIN{printf "%d",g/s}')
	ly=$(awk -v g="$gy" -v s="$sc" 'BEGIN{printf "%d",g/s}')
	say "touch: 靶心 grim=($gx,$gy) → 逻辑=($lx,$ly)" | tee -a "$log"

	local p0 p1 p2 n0 n1 n2
	p0=$(dump_target "$app" CLICKS); p0=${p0:-0}
	dc tap "$lx" "$ly" >>"$log" 2>&1; sleep 1
	p1=$(dump_target "$app" CLICKS); p1=${p1:-0}
	dc tap "$lx" "$ly" >>"$log" 2>&1; sleep 1
	p2=$(dump_target "$app" CLICKS); p2=${p2:-0}
	# 阴性对照：窗口外空白（逻辑左下角，目标窗口居中，不覆盖此处）
	local bx=20 by=$((lh - 40))
	dc tap "$bx" "$by" >>"$log" 2>&1; sleep 1
	n0=$(dump_target "$app" CLICKS); n0=${n0:-0}
	dc tap "$bx" "$by" >>"$log" 2>&1; sleep 1
	n1=$(dump_target "$app" CLICKS); n1=${n1:-0}
	dc tap "$bx" "$by" >>"$log" 2>&1; sleep 1
	n2=$(dump_target "$app" CLICKS); n2=${n2:-0}
	say "touch: 正控 CLICKS $p0→$p1→$p2；负控(空白 $bx,$by) CLICKS $n0→$n1→$n2" | tee -a "$log"
	kill_target "$app"
	local reading="pos=$p0/$p1/$p2 neg=$n0/$n1/$n2 center=${gx},${gy}px logic=${lx},${ly}"
	if touch_verdict "$p0" "$p1" "$p2" "$n0" "$n1" "$n2"; then
		record touch PASS "$reading" touch.log; say "touch: PASS $reading"; return 0
	fi
	record touch FAIL "$reading" touch.log; say "touch: FAIL $reading"; return 1
}

# --------------------------------------------------------------- audio
rms_of() { # <raw s16 mono> → 整数 RMS
	python3 - "$1" <<'PY'
import sys, struct, math
raw = open(sys.argv[1], "rb").read()
n = len(raw) // 2
s = struct.unpack("<%dh" % n, raw[:n * 2]) if n else ()
rms = math.sqrt(sum(x * x for x in s) / n) if n else 0.0
print("%.1f" % rms)
PY
}

case_audio() {
	local log=$OUT/audio.log; : >"$log"
	if ! device_ready; then
		record audio SKIP "$SKIP_WHY" audio.log; say "audio: SKIP $SKIP_WHY"; return 2
	fi
	local tone_wav=/tmp/acc-tone.wav silent_wav=/tmp/acc-silent.wav
	python3 - "$tone_wav" "$silent_wav" <<'PY' || true
import wave, struct, math, sys
tone, silent = sys.argv[1], sys.argv[2]
fr = 48000
for path, freq in ((tone, 1000), (silent, 0)):
    w = wave.open(path, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(fr)
    d = bytearray()
    for i in range(fr):
        s = int(0.4 * 32767 * math.sin(2 * math.pi * freq * i / fr)) if freq else 0
        d += struct.pack("<h", s)
    w.writeframes(bytes(d)); w.close()
PY
	[ -s "$tone_wav" ] || { record audio SKIP "本地生成 tone.wav 失败" audio.log; say "audio: SKIP 生成夹具失败"; return 2; }
	dc put "$tone_wav" /tmp/acc-tone.wav >/dev/null 2>&1 || { record audio SKIP "put tone.wav 失败" audio.log; say "audio: SKIP put 失败"; return 2; }
	dc put "$silent_wav" /tmp/acc-silent.wav >/dev/null 2>&1 || true

	local orig_sink mod
	orig_sink=$(dsh "$AS_USER pactl get-default-sink" 2>/dev/null | tr -d '\r')
	mod=$(dsh "$AS_USER pactl load-module module-null-sink sink_name=$SINK" 2>/dev/null | tr -dc '0-9')
	if [ -z "${mod:-}" ]; then
		# 可能已存在：找现有 module
		mod=$(dsh "$AS_USER pactl list short modules" 2>/dev/null | awk -v s="$SINK" '$0 ~ s {print $1; exit}')
	fi
	[ -n "${mod:-}" ] || { record audio SKIP "无法创建 null-sink $SINK" audio.log; say "audio: SKIP null-sink 建不了"; return 2; }
	# 收尾必卸（只卸自己建的）并恢复默认 sink
	cleanup() {
		[ -n "${orig_sink:-}" ] && dsh "$AS_USER pactl set-default-sink $orig_sink" >/dev/null 2>&1 || true
		dsh "$AS_USER pactl unload-module $mod" >/dev/null 2>&1 || true
		dsh "rm -f /tmp/acc-tone.wav /tmp/acc-silent.wav /tmp/acc-tone.raw /tmp/acc-silent.raw" >/dev/null 2>&1 || true
	}

	say "audio: null-sink=$SINK module=$mod（临时默认 sink，收尾恢复 $orig_sink）" | tee -a "$log"
	# 把默认 sink 指到 null-sink：paplay/pw-play 都不会去碰真扬声器（不吵用户），monitor 才有数据
	dsh "$AS_USER pactl set-default-sink $SINK" >/dev/null 2>&1
	sleep 1
	# parec 必须带 --latency-msec/--process-time-msec，否则在 PipeWire 上会缓冲不落地（本机实测 0 字节）
	local pflags="--raw --format=s16le --rate=48000 --channels=1 --latency-msec=100 --process-time-msec=20"
	# 静音档：放全零 wav 保持节点活跃，采 2 s
	dsh "$AS_USER sh -c 'pw-play /tmp/acc-silent.wav >/dev/null 2>&1 & P=\$!; sleep 0.4; timeout -s INT 2 parec -d $SINK.monitor $pflags >/tmp/acc-silent.raw 2>/dev/null; wait \$P 2>/dev/null'" >/dev/null 2>&1
	# 有声档：1 kHz 正弦进 null-sink，同时采 monitor
	dsh "$AS_USER sh -c 'pw-play /tmp/acc-tone.wav >/dev/null 2>&1 & P=\$!; sleep 0.4; timeout -s INT 2 parec -d $SINK.monitor $pflags >/tmp/acc-tone.raw 2>/dev/null; wait \$P 2>/dev/null'" >/dev/null 2>&1
	dc get /tmp/acc-silent.raw "$OUT/audio-silent.raw" >>"$log" 2>&1 || true
	dc get /tmp/acc-tone.raw "$OUT/audio-tone.raw" >>"$log" 2>&1 || true
	local tr sr
	tr=$(rms_of "$OUT/audio-tone.raw" 2>/dev/null || echo 0)
	sr=$(rms_of "$OUT/audio-silent.raw" 2>/dev/null || echo 0)
	say "audio: tone_rms=$tr silent_rms=$sr（阈值 tone≥$TONE_MIN silent<$SILENT_MAX）" | tee -a "$log"
	local reading="tone_rms=$tr silent_rms=$sr sink=$SINK"
	if audio_verdict "$tr" "$sr"; then
		cleanup
		record audio PASS "$reading" audio.log; say "audio: PASS $reading"; return 0
	fi
	cleanup
	record audio FAIL "$reading" audio.log; say "audio: FAIL $reading"; return 1
}

# --------------------------------------------------------------- ime
case_ime() {
	local log=$OUT/ime.log; : >"$log"
	if ! device_ready; then
		record ime SKIP "$SKIP_WHY" ime.log; say "ime: SKIP $SKIP_WHY"; return 2
	fi
	local geom mw mh tf sc
	geom=$(get_geom) || { record ime SKIP "取不到显示几何" ime.log; say "ime: SKIP 取不到显示几何"; return 2; }
	read -r mw mh tf sc <<<"$geom"
	local app=${APP_PREFIX}ime png=$OUT/ime-target.png devlog
	devlog=/tmp/$app.log
	# 归零可见态，才能证明「点了才弹」
	dsh "$AS_USER busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b false" >/dev/null 2>&1
	sleep 1
	launch_target "$app" 1
	if ! wait_mapped "$app" 12; then
		kill_target "$app"; record ime FAIL "靶子未 mapped" ime.log; say "ime: FAIL 靶子未 mapped"; return 1
	fi
	sleep 1
	dc grab "$png" >/dev/null 2>&1 || true
	local gx gy lx ly
	gx=$(entry_center_px "$png" | awk '{print $1}') || true
	gy=$(entry_center_px "$png" | awk '{print $2}') || true
	if [ -z "${gx:-}" ] || [ -z "${gy:-}" ]; then
		kill_target "$app"; record ime FAIL "找不到洋红输入框" ime.log; say "ime: FAIL 找不到洋红输入框"; return 1
	fi
	lx=$(awk -v g="$gx" -v s="$sc" 'BEGIN{printf "%d",g/s}')
	ly=$(awk -v g="$gy" -v s="$sc" 'BEGIN{printf "%d",g/s}')
	dc tap "$lx" "$ly" >>"$log" 2>&1

	# 轮询 Visible=true
	local vis=false i
	for i in $(seq 1 8); do
		vis=$(dsh "$AS_USER busctl --user get-property sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 Visible" 2>/dev/null | awk '{print $2}')
		[ "$vis" = true ] && break
		sleep 1
	done
	local client_enable=0 show_panel=0
	dsh "grep -q 'zwp_text_input_v3#[0-9]*\.enable()' $devlog" >/dev/null 2>&1 && client_enable=1
	dsh "grep -q 'show_input_panel' $devlog" >/dev/null 2>&1 && show_panel=1
	# 两条原始行落盘（自动弹出链的机器证据）
	{
		echo "== client: zwp_text_input_v3 enable/show_input_panel =="
		dsh "grep -E 'zwp_text_input_v3#[0-9]+\.(enable|show_input_panel|commit)\(\)' $devlog | head -6"
		echo "== IM/compositor: sm.puri.OSK0 Visible =="
		echo "Visible=$vis"
	} >>"$log" 2>&1
	say "ime: client_enable=$client_enable show_input_panel=$show_panel Visible=$vis" | tee -a "$log"
	kill_target "$app"
	local reading="client_enable=$client_enable show_input_panel=$show_panel Visible=$vis tap=${lx},${ly}"
	if ime_verdict "$client_enable" "$vis"; then
		record ime PASS "$reading" ime.log; say "ime: PASS $reading"; return 0
	fi
	record ime FAIL "$reading" ime.log; say "ime: FAIL $reading"; return 1
}

# --------------------------------------------------------------- self-test（离线，含 NEG）
selftest() {
	local pass=0 total=0
	chk() { # chk <name> <expected_rc> <actual_rc>
		total=$((total + 1))
		if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "[selftest] $1 PASS (rc=$3)"; else echo "[selftest] $1 FAIL (rc=$3 want=$2)"; fi
	}
	# 触屏：正控严格递增 + 负控不变 ⇒ PASS
	touch_verdict 0 1 2 2 2 2; chk "touch-positive" 0 $?
	# 触屏 NEG：正控没动 ⇒ FAIL
	touch_verdict 0 0 1 1 1 1; chk "touch-neg-no-increment" 1 $?
	# 触屏 NEG：空白点击也计数 ⇒ FAIL（阳性/阴性无法区分）
	touch_verdict 0 1 2 2 3 4; chk "touch-neg-blank-counted" 1 $?
	# 音频：有声档 1200 超阈、静音档 1 低于阈 ⇒ PASS
	audio_verdict 1200 1; chk "audio-positive" 0 $?
	# 音频 NEG：静音档也超阈 ⇒ FAIL（量的是环境噪声/没区分）
	audio_verdict 1200 400; chk "audio-neg-silent-loud" 1 $?
	# 音频 NEG：有声档低于阈 ⇒ FAIL
	audio_verdict 100 1; chk "audio-neg-tone-quiet" 1 $?
	# 音频 NEG：空读数必须 FAIL（不许假绿）
	audio_verdict "" ""; chk "audio-neg-empty" 1 $?
	# 输入法：client enable + Visible true ⇒ PASS
	ime_verdict 1 true; chk "ime-positive" 0 $?
	# 输入法 NEG：Visible false ⇒ FAIL
	ime_verdict 1 false; chk "ime-neg-not-visible" 1 $?
	# 输入法 NEG：客户端没 enable ⇒ FAIL
	ime_verdict 0 true; chk "ime-neg-no-enable" 1 $?
	# 用法错 = 2
	total=$((total + 1)); "$SELF" no-such  >/dev/null 2>&1; r=$?
	if [ "$r" = 2 ]; then pass=$((pass + 1)); echo "[selftest] usage-unknown PASS (rc=2)"; else echo "[selftest] usage-unknown FAIL (rc=$r want=2)"; fi

	echo "== acceptance-automation selftest $pass/$total PASS =="
	[ "$pass" = "$total" ] && return 0
	return 1
}

# --------------------------------------------------------------- main
CMD=${1:-}
[ $# -gt 0 ] && shift || true
case "$CMD" in
--self-test | selftest) selftest; exit $? ;;
touch | audio | ime) case_$CMD ;;
--all)
	: >"$RUNTSV"
	rc=0
	for c in touch audio ime; do
		case_$c
		r=$?
		[ "$r" = 1 ] && rc=1
		[ "$r" = 2 ] && [ "$rc" = 0 ] && rc=2
	done
	say "== run.tsv =="
	cat "$RUNTSV"
	exit "$rc"
	;;
-h | --help) sed -n '3,30p' "$SELF" | sed 's/^# \{0,1\}//'; exit 0 ;;
*) die_usage "未知子命令 '$CMD'（touch|audio|ime|--all|--self-test）" ;;
esac
