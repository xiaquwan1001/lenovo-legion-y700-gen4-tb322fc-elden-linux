#!/bin/sh
# dev-mixer-snapshot.sh — 设备侧 mixer 控件只读快照（POSIX sh；只读 cget，不 cset）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-mixer-snapshot.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-mixer-snapshot.sh'
# 输出：
#   controls_total=<n>
#   随后每行：<name>\t<numid|->\t<values|ABSENT>
# 用法：起跑一份 mixer-before、收尾一份 mixer-after，逐行 diff（C4 mute 前后 numid 逐值不变；
#       C6 TX3 路由复原；C8 恢复读回）。numid 一律**按 name 现查**，不硬编码数字（tplg 变了 numid 会挪）。
set -u

CARD=${FX_CARD:-0}
CTL_LIST=${FX_MIXER_CONTROLS:-"HPHL Switch|HPHR Switch|HPHL Volume|HPHR Volume|HPH Type|RX HPH Mode|HPHL Impedance|HPHR Impedance|ADC2 MUX|TX SMIC MUX0|TX DEC0 MUX|TX_AIF1_CAP Mixer DEC0|MultiMedia3 Mixer TX_CODEC_DMA_TX_3|SECONDARY_MI2S_RX Audio Mixer MultiMedia1|SECONDARY_MI2S_RX Audio Mixer MultiMedia2|RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1|Left Playback Volume|Right Playback Volume|Left PCM Playback Volume|Right PCM Playback Volume|stream0.vol_ctrl0 MultiMedia1 Playback Volu"}

echo "controls_total=$(amixer -c "$CARD" controls 2>/dev/null | grep -c . || true)"

printf '%s\n' "$CTL_LIST" | tr '|' '\n' | while IFS= read -r name; do
	[ -z "$name" ] && continue
	numid=$(amixer -c "$CARD" controls 2>/dev/null | grep -F "name='$name'" | sed -n 's/^numid=\([0-9][0-9]*\),.*/\1/p' | head -1)
	if [ -z "$numid" ]; then
		printf '%s\t-\tABSENT\n' "$name"
		continue
	fi
	val=$(amixer -c "$CARD" cget numid="$numid" 2>/dev/null | sed -n 's/^  : values=//p' | tr '\n' ',' | sed 's/,$//')
	[ -z "$val" ] && val="UNREADABLE"
	printf '%s\t%s\t%s\n' "$name" "$numid" "$val"
done
echo "SNAPSHOT_END"
