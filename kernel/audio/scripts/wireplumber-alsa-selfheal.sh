#!/bin/sh
# wireplumber-alsa-selfheal.sh — 用户会话内的音频自愈：WirePlumber 起完若「没有真 sink/source」就重启它。
#
# 为什么需要（2026-12-04 事故）：ADSP 音频图比声卡晚就绪时，WirePlumber 的 ACP 探测失败 ⇒
# 整卡无 profile ⇒ PipeWire 只剩「虚拟输出」，扬声器/麦克风“消失”。**手工 `systemctl --user
# restart wireplumber` 一定恢复**（已实测两次）。本脚本把这一步自动化，最多尝试 MAX 次。
#
# 判据（故意用「有没有名字不是『虚拟输出』的节点」而不是 internal 状态）：
#   wpctl status 的 Sinks 段与 Sources 段各出现任一非「虚拟输出」的节点 = 音频栈已就绪
#   （只判 sink 会漏「有喇叭没麦克风」那一半；2026-12-04 起两半都判）。
# 说明：Headless/无卡机器上永远只有虚拟节点 ⇒ 脚本会白跑 MAX 次后退出（无副作用）。
#
# ★三条实测坑（2026-12-04，第十一轮；v1 的自愈其实一次也没生效）：
#   ③ **unit 里不能写 `After=wireplumber.service`**：`systemctl restart wireplumber` 的停序会先杀
#      本 unit（journal 实测：脚本打印「第 1 次」后 **4 ms** 就 `status=15/TERM`，紧接着才是
#      `Stopping wireplumber.service`）。改为 `After=pipewire.service` + 脚本自己轮询就绪。
#   ④ **必须 `restart --no-block`**：不带 `--no-block` 时客户机会一直等 job 完成，实测 >40 s 不返回
#      （unit 侧 `TimeoutStartSec` 到点直接 TERM ⇒ 同样白跑）。发完令由下面的轮询判结果。
#   ⑤ **`wpctl status` 在坏态下要 ~15 s**（实测 15:46 单次 14 906 ms）：每次检查只调一次、
#      外面套 `timeout`，且轮询用壁钟截止而不是数 sleep（否则 3 次尝试能把 unit 拖到超时）。
#
# 用法（用户会话内）：XDG_RUNTIME_DIR=/run/user/<uid> wireplumber-alsa-selfheal.sh
# 参数：无。环境：SELFHEAL_MAX（默认 3）、SELFHEAL_WAIT（默认 12 秒）、SELFHEAL_READY（默认 20 秒）、
#       SELFHEAL_WPCTL_TIMEOUT（默认 8 秒）。
set -u

MAX=${SELFHEAL_MAX:-3}
WAIT=${SELFHEAL_WAIT:-12}
READY=${SELFHEAL_READY:-20}
WPCTL_T=${SELFHEAL_WPCTL_TIMEOUT:-6}
log() { printf '[alsa-selfheal] %s\n' "$*" >&2; }

SINK_N=0; SRC_N=0

# 取一次 wpctl status（带超时），再从这份文本里数 Sinks:/Sources: 段的非「虚拟输出」节点。
count_real() { # $1 = Sinks|Sources ; stdin = status 文本
	awk -v sec="$1" '
		$0 ~ "^ *[├└]─ " { insec = ($0 ~ "^ *[├└]─ " sec ":") ; next }
		insec && /^[ │├└*]*[0-9]+\. / { print }
	' | grep -v '虚拟输出' | grep -c . || true
}
check() { # 更新 SINK_N/SRC_N；两者都 >0 返回 0
	txt=
	txt=$(timeout "$WPCTL_T" wpctl status 2>/dev/null) || txt=
	[ -n "$txt" ] || { SINK_N=0; SRC_N=0; return 1; }
	SINK_N=$(printf '%s\n' "$txt" | count_real Sinks)
	SRC_N=$(printf '%s\n' "$txt" | count_real Sources)
	[ "${SINK_N:-0}" -gt 0 ] && [ "${SRC_N:-0}" -gt 0 ]
}

# 0) 等 pipewire 可用（去掉 After=wireplumber 后可能与它抢跑）
i=0
while [ "$i" -lt "$READY" ]; do
	if timeout "$WPCTL_T" wpctl status >/dev/null 2>&1; then break; fi
	i=$((i + 1)); sleep 1
done
if ! timeout "$WPCTL_T" wpctl status >/dev/null 2>&1; then
	log "pipewire 在 ${READY}s 内不可用 ⇒ 本次不自愈（交给下一次登录/人工）"
	exit 0
fi

i=0
while [ "$i" -lt "$MAX" ]; do
	i=$((i + 1))
	if check; then
		log "真 sink+source 在（第 ${i} 次检查）⇒ 无需动作"
		exit 0
	fi
	log "第 ${i} 次：只有虚拟节点（sink=$SINK_N source=$SRC_N）⇒ 重启 wireplumber"
	systemctl --user restart --no-block wireplumber.service 2>/dev/null || log "restart 下发失败（继续）"
	# 等新 wireplumber 起来并重新探测（轮询，不依赖 systemctl 的 job 等待）。
	# ★壁钟截止：每次 check 本身可能就要 ~15 s（坏态下的 wpctl），不能按"睡着的时间"算。
	deadline=$(( $(date +%s) + WAIT ))
	while [ "$(date +%s)" -lt "$deadline" ]; do
		sleep 2
		check && break
	done
done

if check; then
	log "自愈成功（sink=$SINK_N source=$SRC_N）"
	exit 0
fi
log "已达上限 ${MAX} 次仍未出现真 sink+source ⇒ 交给人工（本次启动音频可能不可用：sink=$SINK_N source=$SRC_N）"
exit 0
