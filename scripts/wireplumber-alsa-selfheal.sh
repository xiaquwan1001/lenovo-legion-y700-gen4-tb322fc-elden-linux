#!/bin/sh
# wireplumber-alsa-selfheal.sh — 用户会话内的音频自愈：WirePlumber 起完若「没有真 sink」就重启它。
#
# 为什么需要（2026-12-04 事故）：ADSP 音频图比声卡晚就绪时，WirePlumber 的 ACP 探测失败 ⇒
# 整卡无 profile ⇒ PipeWire 只剩「虚拟输出」，扬声器/麦克风“消失”。**手工 `systemctl --user
# restart wireplumber` 一定恢复**（已实测两次）。本脚本把这一步自动化，最多尝试 MAX 次。
#
# 判据（故意用「有没有名字不是『虚拟输出』的 Sink」而不是 internal 状态）：
#   wpctl status 的 Sinks 段里出现任一非「虚拟输出」的节点 = 音频栈已就绪。
# 说明：Headless/无卡机器上永远只有虚拟节点 ⇒ 脚本会白跑 MAX 次后退出（无副作用）。
#
# 用法（用户会话内）：XDG_RUNTIME_DIR=/run/user/<uid> wireplumber-alsa-selfheal.sh
# 参数：无。环境：SELFHEAL_MAX（默认 3）、SELFHEAL_WAIT（默认 8 秒）。
set -u

MAX=${SELFHEAL_MAX:-3}
WAIT=${SELFHEAL_WAIT:-8}
log() { printf '[alsa-selfheal] %s\n' "$*" >&2; }

has_real_sink() {
	# Sinks 段到下一个空行/段头为止；排除「虚拟输出」（PipeWire dummy 节点名）
	wpctl status 2>/dev/null | sed -n '/Sinks:/,/^ *[├└│]* *$/p' \
		| grep -E '^\s*[│├└*]*\s*[0-9]+\.' | grep -v '虚拟输出' | grep -q .
}

i=0
while [ "$i" -lt "$MAX" ]; do
	i=$((i + 1))
	if has_real_sink; then
		log "真 sink 在（第 ${i} 次检查）⇒ 无需动作"
		exit 0
	fi
	log "第 ${i} 次：只有虚拟输出 ⇒ 重启 wireplumber"
	systemctl --user restart wireplumber.service 2>/dev/null || log "restart 失败（继续）"
	sleep "$WAIT"
done

if has_real_sink; then
	log "自愈成功"
	exit 0
fi
log "已达上限 ${MAX} 次仍未出现真 sink ⇒ 交给人工（本次启动音频可能不可用）"
exit 0
