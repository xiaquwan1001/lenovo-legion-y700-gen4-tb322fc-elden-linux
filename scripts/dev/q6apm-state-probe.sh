#!/bin/sh
# q6apm 上机取证 v2（只观测，不改任何返回值）—— 2026-12-11 第八十轮 §3 项 1
#
# 为什么改成这组 probe：
#   v1 挂的是 q6apm_send_cmd_sync / q6apm_get_apm_state，播放时 0 命中 —— 因为
#   ① 播放路径调用的是 audioreach_send_cmd_sync（q6apm_send_cmd_sync 已被 inline 展开，
#      反汇编里 get_apm_state 的 `bl` 目标是 audioreach_send_cmd_sync）；
#   ② q6apm_get_apm_state 的唯一调用点 = q6prm.c:230 的 prm_probe（gpr probe 时机），
#      不在播放热路径上。
#   ⇒ 本脚本挂 audioreach_send_cmd_sync 做**正对照**（播放必走）+ 同表读 q6prm 时钟设备状态，
#      并把「停/起 ADSP 触发 prm_probe 的 is_adsp_ready=false 分支」列为需许可实验（会打断正在跑的
#      pw-cat 流与 ADSP 上的 SSC 传感器），不在此脚本里做。
set -u
T=/sys/kernel/tracing
[ -d "$T" ] || T=/sys/kernel/debug/tracing
cd "$T" || { echo "no tracefs"; exit 1; }

echo "== 0) 前置闸门（阴性对照）"
python3 - <<'EOF'
import wave, struct, math
w = wave.open('/tmp/elden-tone.wav', 'w')
w.setnchannels(1); w.setsampwidth(2); w.setframerate(48000)
n = 48000 // 4
w.writeframes(b''.join(struct.pack('<h', int(8000 * math.sin(2 * math.pi * 440 * i / 48000))) for i in range(n)))
w.close()
EOF
timeout -k 5 20 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 pw-play /tmp/elden-tone.wav; echo "  对照 pw-play rc=$?"
echo 0 > tracing_on 2>/dev/null
: > trace

echo "== 1) 注册 kretprobe（正对照 = 播放必走的 GPR 同步命令）"
echo > kprobe_events 2>/dev/null
echo 'r:ar_cmd audioreach_send_cmd_sync rc=$retval' >> kprobe_events || { echo "  注册失败"; exit 1; }
cat kprobe_events
echo 1 > events/kprobes/enable || exit 1
echo 1 > tracing_on

echo "== 2) 触发播放"
timeout -k 5 20 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 pw-play /tmp/elden-tone.wav; echo "  pw-play rc=$?"
sleep 1
echo 0 > tracing_on
echo 0 > events/kprobes/enable

echo "== 3) 读数"
printf '  ar_cmd 命中 = %s\n' "$(grep -c 'ar_cmd' trace)"
grep 'ar_cmd' trace | sed -n 's/.*rc=\(-\?[0-9]*\).*/  rc=\1/p' | sort | uniq -c

echo "== 4) q6prm/q6apm 的 probe 结果旁证（sysfs）"
for d in /sys/bus/platform/drivers/q6apm-dai /sys/bus/platform/drivers/q6apm-lpass-dais \
         /sys/bus/platform/drivers/q6prm-lpass-clock /sys/bus/platform/drivers/q6afe-dai; do
	printf '  %-52s %s\n' "$(basename "$d")" "$(ls "$d" 2>/dev/null | grep -v -E 'bind|unbind|uevent|module|drivers' | tr '\n' ' ')"
done

echo "== 5) 恢复 + 退出断言"
echo > kprobe_events
echo 0 > tracing_on
: > trace
printf '  剩余 probe 行数: %s\n' "$(grep -c . kprobe_events 2>/dev/null || echo 0)"
timeout -k 5 20 runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 pw-play /tmp/elden-tone.wav; echo "  复测 pw-play rc=$?"
rm -f /tmp/elden-tone.wav
