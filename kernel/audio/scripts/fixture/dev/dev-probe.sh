#!/bin/sh
# dev-probe.sh — 夹具设备侧只读探针（POSIX sh；**只读**：不写分区/不改 tplg/不改 mixer/不动服务）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-probe.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-probe.sh'
# 输出：分节文本（直接落证据目录 cases/<id>/logs/pre.txt 与 dmesg 段）。
set -u

CARD=${FX_CARD:-0}
DEV_UID=${FX_DEV_UID:-1001}
RUN_DIR=/run/user/$DEV_UID
AS_USER="setpriv --init-groups --reuid=$DEV_UID --regid=$DEV_UID env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"
TPL=/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin

echo "=== META ==="
date -u +%FT%TZ
uname -a
echo "UTS_RELEASE=$(uname -r)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo -)"

echo "=== TPLG ==="
sha256sum "$TPL" 2>&1
stat -c 'size=%s mtime=%y' "$TPL" 2>&1

echo "=== CARD ==="
cat /proc/asound/cards 2>&1
echo "card_id=$(cat /proc/asound/card$CARD/id 2>/dev/null || echo -)"
echo "pcm_count=$(grep -c . /proc/asound/pcm 2>/dev/null || true)"
cat /proc/asound/pcm 2>&1
echo "controls_count=$(amixer -c "$CARD" controls 2>/dev/null | grep -c . || true)"

# sget-by-name is unreliable for DAPM controls on this card (see audio-alsa-init.sh);
# always resolve numid from `controls` then cget numid.
numid_of() {
	amixer -c "$CARD" controls 2>/dev/null | grep -F "name='$1'" | \
		sed -n 's/^numid=\([0-9][0-9]*\),.*/\1/p' | head -1
}

echo "=== ROUTES (read-only cget) ==="
for n in 'SECONDARY_MI2S_RX Audio Mixer MultiMedia1' \
	'SECONDARY_MI2S_RX Audio Mixer MultiMedia2' \
	'RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1' \
	'MultiMedia3 Mixer TX_CODEC_DMA_TX_3' \
	'TX_AIF1_CAP Mixer DEC0'; do
	numid=$(numid_of "$n")
	if [ -n "$numid" ]; then
		v=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  : values=//p' | tr '\n' ' ')
		echo "route[$n]=values=$v"
	else
		echo "route[$n]=ABSENT"
	fi
done

echo "=== HPH / TX3 CONTROLS (value + enum domain) ==="
for n in 'HPHL Switch' 'HPHR Switch' 'HPHL Volume' 'HPHR Volume' 'HPH Type' 'RX HPH Mode' \
	'HPHL Impedance' 'HPHR Impedance' 'ADC2 MUX' 'TX SMIC MUX0' 'TX DEC0 MUX' \
	'Left Playback Volume' 'Right Playback Volume' 'Left PCM Playback Volume' 'Right PCM Playback Volume'; do
	numid=$(numid_of "$n")
	if [ -n "$numid" ]; then
		dom=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  ; //p' | head -1)
		val=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  : values=//p' | head -1)
		echo "ctrl[$n]=$val"
		echo "  domain[$n]=$dom"
	else
		echo "ctrl[$n]=ABSENT"
	fi
done

echo "=== JACK ==="
amixer -c "$CARD" contents 2>/dev/null | grep -iE 'jack' | sed 's/^/  /' || echo "  (no jack lines in amixer contents)"
for j in /proc/asound/card"$CARD"/jack*; do
	[ -e "$j" ] && echo "sysfs_jack[$j]=$(cat "$j" 2>/dev/null)"
done
grep -iE 'Headset Jack|Mic Jack' /proc/bus/input/devices 2>/dev/null | sed 's/^/  input: /' || echo "  (no jack input device line)"

echo "=== SERVICES / PID ==="
for s in pipewire pipewire.socket pipewire-pulse pipewire-pulse.socket wireplumber; do
	echo "unit_$s=$($AS_USER systemctl --user is-active "$s" 2>&1 | head -1)"
done
echo "pid_pipewire=$(ps -eo comm | grep -cx pipewire || true)"
echo "pid_wireplumber=$(ps -eo comm | grep -cx wireplumber || true)"
echo "pid_pipewire_pulse=$(ps -eo comm | grep -cx pipewire-pulse || true)"
echo "pid_aplay=$(ps -eo comm | grep -cx aplay || true)"
echo "pid_pw_play=$(ps -eo comm | grep -cx pw-play || true)"
echo "pid_pw_record=$(ps -eo comm | grep -cx pw-record || true)"
echo "pid_arecord=$(ps -eo comm | grep -cx arecord || true)"
echo "systemd_failed=$(systemctl --failed --no-legend 2>/dev/null | grep -c . || true)"
echo "user_failed=$($AS_USER systemctl --user --failed --no-legend 2>/dev/null | grep -c . || true)"

echo "=== SINK ==="
echo "sink_volume_line=$($AS_USER wpctl get-volume @DEFAULT_SINK@ 2>&1 | tr '\n' ' ')"
echo "sink_mute_line=$($AS_USER pactl get-sink-mute @DEFAULT_SINK@ 2>&1 | tr '\n' ' ')"
echo "default_sink=$($AS_USER pactl get-default-sink 2>&1 | tr '\n' ' ')"

echo "=== DMESG (audio/jack tail) ==="
dmesg 2>/dev/null | grep -iE 'Headset Jack|wcd939x|snd-soc|audioreach|q6apm|q6prm|aw88461|jack|underrun' | tail -n 40
echo "PROBE_END"
echo "screen_teardown=N/A"
echo "screen_teardown_reason=device-side read-only audio probe: 只读采集，不改屏态（收尾由 audio-fixture.sh 统一做）"
