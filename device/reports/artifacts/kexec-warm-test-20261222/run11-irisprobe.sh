#!/bin/sh
# temporary probe v2: modprobe qcom_iris + explicit open of iris video node
grep -q 'kexec_target=1' /proc/cmdline || exit 0
i=0
while [ "$i" -lt 200 ]; do
	if ( : > /var/tmp/.irisprobe.wtest ) 2>/dev/null; then
		rm -f /var/tmp/.irisprobe.wtest
		break
	fi
	i=$((i + 1))
	sleep 0.1
done
BID=$(cat /proc/sys/kernel/random/boot_id)
LOG=/var/tmp/kexec-irisprobe-$BID.log
say() {
	echo "$*" >> "$LOG"
	sync
	echo "irisprobe: $*" > /dev/kmsg 2>/dev/null
}
say "start uname=$(uname -r) uptime=$(cut -d' ' -f1 /proc/uptime) bid=$BID rw_wait=$i"
KOUT=$(/usr/local/sbin/elden-kdump-load.sh 2>&1)
KRC=$?
say "kdump_load_rc=$KRC out=$(printf '%s' "$KOUT" | tr '\n' '|')"
KD=$(cat /sys/kernel/kexec_crash_loaded 2>/dev/null)
KS=$(cat /sys/kernel/kexec_crash_size 2>/dev/null)
say "kdump_loaded=$KD crash_size=$KS"
if [ "$KD" != 1 ]; then
	say "ABORT: kdump not loaded; not triggering iris"
	sync
	reboot -f
	sleep 5
	exit 0
fi
DRV=$(readlink /sys/bus/platform/devices/aa00000.video-codec/driver 2>/dev/null || echo none)
MOD=$(awk '$1=="qcom_iris"{c++} END{print c+0}' /proc/modules 2>/dev/null)
say "before iris_loaded=$MOD driver=$DRV"
sync
say "modprobe_start uptime=$(cut -d' ' -f1 /proc/uptime)"
modprobe qcom_iris > /var/tmp/kexec-irisprobe-$BID.modprobe.log 2>&1
RC=$?
MOUT=$(tr '\n' '|' < /var/tmp/kexec-irisprobe-$BID.modprobe.log)
say "modprobe_rc=$RC out=$MOUT uptime=$(cut -d' ' -f1 /proc/uptime)"
# locate iris video node (device -> aa00000.video-codec) and explicitly open it
DEV=""
for s in /sys/class/video4linux/video*; do
	[ -e "$s" ] || continue
	t=$(readlink "$s/device" 2>/dev/null || true)
	case "$t" in *aa00000.video-codec*) DEV=/dev/$(basename "$s"); break;; esac
done
say "iris_video_node=${DEV:-none}"
if [ -n "$DEV" ]; then
	sync
	say "open_start uptime=$(cut -d' ' -f1 /proc/uptime) dev=$DEV"
	( exec 3< "$DEV"; rc=$?; say "open_rc=$rc dev=$DEV uptime=$(cut -d' ' -f1 /proc/uptime)" )
	say "open_done uptime=$(cut -d' ' -f1 /proc/uptime)"
fi
sync
sleep 5
DRV2=$(readlink /sys/bus/platform/devices/aa00000.video-codec/driver 2>/dev/null || echo none)
MOD2=$(awk '$1=="qcom_iris"{c++} END{print c+0}' /proc/modules 2>/dev/null)
say "survived_5s uptime=$(cut -d' ' -f1 /proc/uptime) iris_loaded=$MOD2 driver=$DRV2"
dmesg > /var/tmp/kexec-irisprobe-$BID-dmesg.txt 2>/dev/null
sync
say "survived_5s_logged -> reboot -f to old kernel"
sync
reboot -f
sleep 5
exit 0
