#!/bin/sh
# wait-alsa-card-ready.sh — 等 ALSA 声卡注册完成（**不打开任何 PCM**）再放 WirePlumber 起。
#
# 为什么存在（2026-12-04 事故）：本机 ADSP 音频图比声卡注册晚就绪（dmesg
# `qcom-apm gprsvc:service:2:3: CMD timeout for [1001021] opcode` @6.37s），
# WirePlumber 的 ACP(alsa-card-profile) 探测采集 PCM 失败 ⇒ 整张卡被判「无可用 profile」
# ⇒ PipeWire 只剩「虚拟输出」，用户侧表现为扬声器/麦克风“消失”。
#
# ★为什么**不**在这里试开 PCM（2026-12-04 实测教训，v1 的坑）：v1 用 `aplay/arecord`
# 真开一次播放+采集当判据，结果重启后的 WirePlumber 反而稳定落到「虚拟输出」——
# 探针刚放开的 DPCM 后端还没回收，ACP 紧接着探测就失败。判据不许扰动被测量的对象。
# 本版只等「卡 + 两条 PCM 的 info 节点 + UCM 需要的 mixer 控件数」齐；真正的自愈交给
# wireplumber-alsa-selfheal.service（起完再检查有没有真 sink，没有就重启一次）。
#
# 口径：只等、不报错（最多 TIMEOUT 秒，默认 30），超时也 exit 0 ——
#       宁可让 WirePlumber 照常起（最坏本次启动没声音，自愈会兜），
#       绝不让音频服务因等待失败而不启动。
set -u

TIMEOUT=${WAIT_ALSA_CARD_READY_TIMEOUT:-30}
SLP=${WAIT_ALSA_CARD_READY_SLEEP:-1}
CARD=${WAIT_ALSA_CARD:-/sys/class/sound/card0}
MIN_CTLS=${WAIT_ALSA_MIN_CONTROLS:-100}

log() { printf '[wait-alsa] %s\n' "$*" >&2; }

i=0
while [ "$i" -lt "$TIMEOUT" ]; do
	if [ -e "$CARD" ] && [ -r /proc/asound/card0/pcm0p/info ] && [ -r /proc/asound/card0/pcm2c/info ]; then
		n=$(amixer -c0 scontrols 2>/dev/null | grep -c "^Simple mixer control" || true)
		if [ "${n:-0}" -ge "$MIN_CTLS" ]; then
			log "ready after ${i}s（mixer 控件 $n）"
			exit 0
		fi
	fi
	i=$((i + 1))
	sleep "$SLP"
done

log "timeout ${TIMEOUT}s：声卡未就绪 ⇒ 照常放行（自愈 service 会兜底）"
exit 0
