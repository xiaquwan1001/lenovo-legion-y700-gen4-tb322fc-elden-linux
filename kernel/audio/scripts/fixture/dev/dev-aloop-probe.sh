#!/bin/sh
# dev-aloop-probe.sh — snd-aloop 可用性只读探测 + 可逆 modprobe/rmmod（POSIX sh）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-aloop-probe.sh --mode 755
# 行为：记录 modinfo/ko 路径；若 modprobe 成功则记录新 card/PCM 数，随后 rmmod 并读回原 card/PCM 数。
set -u
mkdir -p /tmp/eld-fx /dev/shm/eld-fx 2>/dev/null || true

echo "kernel=$(uname -r)"
echo "modules_before=$(grep -c . /proc/modules 2>/dev/null || true)"
echo "cards_before=$(grep -cE '^ *[0-9]+ \[' /proc/asound/cards 2>/dev/null || true)"
echo "pcm_before_count=$(grep -c . /proc/asound/pcm 2>/dev/null || true)"
echo "=== cards_before ==="
cat /proc/asound/cards 2>&1
echo "=== modinfo ==="
modinfo snd-aloop 2>&1 || echo "modinfo_rc=$?"
ko=$(find "/lib/modules/$(uname -r)" -name 'snd-aloop.ko*' 2>/dev/null | head -1)
echo "ko_path=${ko:-ABSENT}"
echo "=== modprobe ==="
if modprobe snd-aloop 2>/tmp/eld-fx/aloop-err; then
	echo "modprobe_rc=0"
	sleep 1
	echo "loaded=$(grep -ic aloop /proc/modules || true)"
	echo "cards_after=$(grep -cE '^ *[0-9]+ \[' /proc/asound/cards 2>/dev/null || true)"
	echo "pcm_after_count=$(grep -c . /proc/asound/pcm 2>/dev/null || true)"
	echo "=== cards_after ==="
	cat /proc/asound/cards 2>&1
	# wireplumber 会自动 open /dev/snd/controlC1（新 card）并把 snd_aloop refcnt 抬到 1；
	# 先停 wireplumber，rmmod 后立即恢复，否则 rmmod 报 in use。
	DEV_UID=${FX_DEV_UID:-1001}
	RUN_DIR=/run/user/$DEV_UID
	AS="setpriv --init-groups --reuid=$DEV_UID --regid=$DEV_UID env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"
	echo "=== stop wireplumber for rmmod ==="
	$AS systemctl --user stop wireplumber.service 2>&1 || true
	sleep 1
	echo "=== rmmod ==="
	rmmod snd-aloop 2>&1
	echo "rmmod_rc=$?"
	sleep 1
	echo "=== start wireplumber ==="
	$AS systemctl --user start wireplumber.service 2>&1 || true
	sleep 2
	echo "wireplumber_after=$($AS systemctl --user is-active wireplumber.service 2>&1 | head -1)"
	echo "cards_restored=$(grep -cE '^ *[0-9]+ \[' /proc/asound/cards 2>/dev/null || true)"
	echo "pcm_restored_count=$(grep -c . /proc/asound/pcm 2>/dev/null || true)"
	echo "aloop_after_rm=$(grep -ic aloop /proc/modules || true)"
	echo "=== cards_restored ==="
	cat /proc/asound/cards 2>&1
else
	echo "modprobe_rc=$?"
	cat /tmp/eld-fx/aloop-err 2>/dev/null || true
fi
echo "ALOOP_PROBE_END"
