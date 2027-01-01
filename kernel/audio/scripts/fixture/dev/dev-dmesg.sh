#!/bin/sh
# dev-dmesg.sh — 设备侧 dmesg 采集与计数（POSIX sh；只读）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-dmesg.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-dmesg.sh <since_boot|->'
# 输出：KEY=VALUE 计数 + 原始行（供 T13 jack 命中 / T14 audio 上下文 error 计数）
# 注意：白名单（既有 boot 期一条 `CMD timeout for [1001021]`）由宿主侧 thresholds.env 的
#       T14_DMESG_ALLOW_RE 过滤，本脚本只如实计数。
set -u

# Word-boundary regex: plain `fault` would match `default` (VINTF manifest spam).
PAT_ERR='(^|[^[:alnum:]_])(error|fail|fault|underrun|timeout)([^[:alnum:]_]|$)'

dmesg 2>/dev/null > /tmp/eld-fx/dmesg-now.txt || exit 1

echo "dmesg_lines=$(grep -c . /tmp/eld-fx/dmesg-now.txt || true)"
echo "dmesg_jack_hits=$(grep -icE 'Headset Jack|wcd939x.*(hph|jack)|jack.*(insert|remove)' /tmp/eld-fx/dmesg-now.txt || true)"
# boot ring may have rotated; /run/dmesg-boot.txt keeps the boot-time Headset Jack line
echo "boot_dmesg_jack_hits=$(grep -icE 'Headset Jack|wcd939x.*(hph|jack)|jack.*(insert|remove)' /run/dmesg-boot.txt /var/log/elden-boot.log 2>/dev/null | awk -F: '{s+=$NF} END{print s+0}' || true)"
echo "dmesg_audio_err_lines=$(grep -iE 'snd|audio|wcd939|aw88461|q6apm|q6prm|audioreach' /tmp/eld-fx/dmesg-now.txt | grep -icE "$PAT_ERR" || true)"

echo "=== JACK / HPH DMESG (tail 40) ==="
grep -iE 'Headset Jack|wcd939x|snd-soc|audioreach|q6apm|q6prm|aw88461|jack|underrun' /tmp/eld-fx/dmesg-now.txt | tail -n 40

echo "=== AUDIO-CONTEXT ERROR LINES (ALL) ==="
grep -iE 'snd|audio|wcd939|aw88461|q6apm|q6prm|audioreach' /tmp/eld-fx/dmesg-now.txt | grep -iE "$PAT_ERR" || echo "(none)"

rm -f /tmp/eld-fx/dmesg-now.txt
echo "DMESG_END"
