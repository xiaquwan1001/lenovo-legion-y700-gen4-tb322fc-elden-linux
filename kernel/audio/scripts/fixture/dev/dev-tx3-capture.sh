#!/bin/sh
# dev-tx3-capture.sh — TX3 模拟麦通路（AMIC1 -> ADC2 -> DEC0 -> SWR_MIC -> TX3）直测（POSIX sh）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-tx3-capture.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-tx3-capture.sh <tag> <sec> <rate>'
#
# 行为（只写本次需要的 mixer 路由；外层 dev-mixer-restore.sh 负责按快照复原）：
#   1) 应用 capture 路由（同 audio-alsa-init.sh capture）
#   2) 临时把默认 sink 音量设 0.55（12-26 实测默认 0.18 声学段不可判），结束时还原
#   3) 录四段到 /dev/shm/eld-fx/<tag>-{floor,silence,tone,tone_off}.raw：
#        floor     : 不放音（环境/自底噪）
#        silence   : 播 silence.wav（静音注入阴性对照）
#        tone      : 播 tone1k.wav（内置麦声学耦合正控）
#        tone_off  : 断开 TX3 路由后播 tone1k.wav（错路由阴性对照）
#   4) 恢复 TX3 路由为 on、还原默认 sink 音量
# 输出：KEY=VALUE（route_apply_rc / volume_before / volume_after / route_off_rc / bytes_*）
set -u

TAG=${1:-tx3}
SEC=${2:-2}
RATE=${3:-48000}
CARD=${FX_CARD:-0}
DEV_UID=${FX_DEV_UID:-1001}
TMP=${FX_DEV_TMP:-/tmp/eld-fx}
OUTDIR=/dev/shm/eld-fx
RUN_DIR=/run/user/$DEV_UID
AS_USER="setpriv --init-groups --reuid=$DEV_UID --regid=$DEV_UID env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"

mkdir -p "$OUTDIR" || exit 1
rm -f "$OUTDIR/$TAG"-*.raw

cset() {
	amixer -c "$CARD" -q cset name="$1" "$2" >/dev/null 2>&1
}

route_on() {
	rc=0
	cset "MultiMedia3 Mixer TX_CODEC_DMA_TX_3" on || rc=1
	cset "ADC2 MUX" "CH2_AMIC1" || rc=1
	cset "ADC2 Switch" on || rc=1
	cset "ADC2_MIXER Switch" on || rc=1
	cset "ADC2 Volume" 20 || rc=1
	cset "TX DEC0 MUX" "SWR_MIC" || rc=1
	cset "TX SMIC MUX0" "SWR_MIC1" || rc=1
	cset "TX_AIF1_CAP Mixer DEC0" on || rc=1
	return $rc
}

# 现查 TX3 capture PCM（MultiMedia3 Capture）设备号；查不到回退 0,2
PCM_DEV="hw:$CARD,2"
_pcm_line=$(grep -m1 'MultiMedia3' /proc/asound/pcm 2>/dev/null | grep -i 'capture' || true)
if [ -n "$_pcm_line" ]; then
	# line format: `00-02: MultiMedia3 Capture : ...` -> hw:0,2
	_pcm_cd=$(printf '%s\n' "$_pcm_line" | awk '{print $1}' | tr -d ':')
	_c=$(printf '%s' "$_pcm_cd" | cut -d- -f1 | sed 's/^0*//'); [ -n "$_c" ] || _c=0
	_d=$(printf '%s' "$_pcm_cd" | cut -d- -f2 | sed 's/^0*//'); [ -n "$_d" ] || _d=2
	PCM_DEV="hw:$_c,$_d"
fi

VOL_BEFORE=$($AS_USER wpctl get-volume @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')
[ -n "$VOL_BEFORE" ] || VOL_BEFORE=0.55
$AS_USER wpctl set-volume @DEFAULT_SINK@ 0.55 >/dev/null 2>&1 || true

restore_vol() {
	$AS_USER wpctl set-volume @DEFAULT_SINK@ "${VOL_BEFORE:-0.55}" >/dev/null 2>&1 || true
}
trap restore_vol EXIT INT TERM

route_rc=0
route_on || route_rc=1

# 现查可用采集声道数/PCM 设备（实测 hw:0,2 不接受 -c 1 时回退 -c 2 或 plughw）
REC_CH=1
_probe_rec() {
	timeout 5 arecord -q -D "$1" -f S16_LE -r "$RATE" -c "$2" -d 1 /dev/null >/dev/null 2>&1
}
if _probe_rec "$PCM_DEV" 1; then REC_CH=1
elif _probe_rec "$PCM_DEV" 2; then REC_CH=2
elif _probe_rec "plughw:${PCM_DEV#hw:}" 1; then PCM_DEV="plughw:${PCM_DEV#hw:}"; REC_CH=1
fi

rec_cmd() { # <out>
	timeout $((SEC + 5)) arecord -q -D "$PCM_DEV" -f S16_LE -r "$RATE" -c "$REC_CH" -d "$SEC" "$1" >/dev/null 2>&1
}
rec_plain() { # <out>
	rec_cmd "$1" || { rm -f "$1"; REC_CH=2; rec_cmd "$1" || true; }
}

rec_with_play() { # <out> <wav>
	rec_cmd "$1" &
	_rec=$!
	sleep 0.2
	$AS_USER timeout $((SEC + 5)) pw-play --volume 1.0 "$2" >/dev/null 2>&1 || true
	wait "$_rec" 2>/dev/null || true
}

rec_plain "$OUTDIR/$TAG-floor.raw" || true
[ -f "$TMP/silence.wav" ] && rec_with_play "$OUTDIR/$TAG-silence.raw" "$TMP/silence.wav" || true
[ -f "$TMP/tone1k.wav" ] && rec_with_play "$OUTDIR/$TAG-tone.raw" "$TMP/tone1k.wav" || true

route_off_rc=0
cset "MultiMedia3 Mixer TX_CODEC_DMA_TX_3" off || route_off_rc=1
[ -f "$TMP/tone1k.wav" ] && rec_with_play "$OUTDIR/$TAG-tone_off.raw" "$TMP/tone1k.wav" || true
cset "MultiMedia3 Mixer TX_CODEC_DMA_TX_3" on || true

trap - EXIT INT TERM
restore_vol

echo "pcm_dev=$PCM_DEV"
echo "channels=$REC_CH"
echo "route_apply_rc=$route_rc"
echo "route_off_rc=$route_off_rc"
echo "volume_before=$VOL_BEFORE"
echo "volume_after=$($AS_USER wpctl get-volume @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')"
for _k in floor silence tone tone_off; do
	echo "bytes_$_k=$(stat -c %s "$OUTDIR/$TAG-$_k.raw" 2>/dev/null || echo 0)"
done
echo "TX3_CAPTURE_END"
