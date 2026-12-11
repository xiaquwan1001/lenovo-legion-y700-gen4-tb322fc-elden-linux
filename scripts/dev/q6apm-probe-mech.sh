#!/bin/sh
# 机制自证：kretprobe 在本内核上真的能命中（正对照）+ 目标符号是否可探测
set -u
T=/sys/kernel/tracing
[ -d "$T" ] || T=/sys/kernel/debug/tracing
cd "$T" || exit 1
for s in audioreach_send_cmd_sync q6apm_send_cmd_sync q6apm_get_apm_state q6apm_is_adsp_ready \
         snd_pcm_hw_params snd_pcm_lib_write gpr_send_pkt q6apm_graph_open; do
	printf '  %-28s available=%s\n' "$s" "$(grep -cx " *$s" available_filter_functions 2>/dev/null; grep -c " $s\$" available_filter_functions 2>/dev/null)"
done
echo "== 注册机制正对照"
echo 0 > tracing_on 2>/dev/null
: > trace
echo > kprobe_events 2>/dev/null
for s in snd_pcm_hw_params audioreach_send_cmd_sync q6apm_is_adsp_ready; do
	echo "r:probe_$s $s rc=\$retval" >> kprobe_events 2>/dev/null || echo "  $s 注册失败"
done
cat kprobe_events
echo 1 > events/kprobes/enable
echo 1 > tracing_on
timeout -k 5 20 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
	pw-play --target=59 /tmp/elden-tone2.wav 2>&1 | tail -2
echo "  pw-play rc=$?"
sleep 1
echo 0 > tracing_on
echo 0 > events/kprobes/enable
echo "== 命中"
for s in snd_pcm_hw_params audioreach_send_cmd_sync q6apm_is_adsp_ready; do
	printf '  %-28s %s\n' "$s" "$(grep -c "probe_$s" trace)"
done
grep -E 'probe_(audioreach_send_cmd_sync|q6apm_is_adsp_ready)' trace | tail -10
echo "== 清理"
echo > kprobe_events
echo 0 > tracing_on
: > trace
