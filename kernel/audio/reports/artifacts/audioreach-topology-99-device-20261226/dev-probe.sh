#!/bin/sh
# art99 device probe — POSIX sh, READ-ONLY (no writes, no service changes).
# Deployed by: device-ctl put <this> /tmp/art99-probe.sh --mode 755
# Usage: sh /tmp/art99-probe.sh
set -u

TPL=/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
AS_USER='setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'

echo "=== META ==="
date -u +%FT%TZ
uname -a
echo "UTS_RELEASE=$(uname -r)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "UPTIME=$(cat /proc/uptime)"
echo "CMDLINE=$(cat /proc/cmdline)"

echo "=== TPLG FILE ==="
ls -la /lib/firmware/qcom/sm8750/ 2>&1
sha256sum "$TPL" 2>&1
stat -c 'size=%s mode=%a owner=%U:%G mtime=%y' "$TPL" 2>&1
echo "REALPATH=$(readlink -f "$TPL" 2>&1)"
echo "DPKG_OWNER=$(dpkg -S Lenovo-Y700-Gen4-tplg.bin 2>&1 | head -1)"

echo "=== MODULES ==="
echo "MODDIR_LIST:"
ls "/lib/modules/$(uname -r)/" 2>&1 | head -8
echo "LSMOD_AUDIO:"
lsmod 2>/dev/null | grep -Ei 'q6apm|q6prm|qcom_q6v5|snd|audioreach|aw88461|wcd939|audio|lpass' || echo "(none)"
echo "PAYLOAD_MODULES_LOAD:"
sed -n '1,80p' /usr/local/sbin/payload-modules-load.sh 2>&1

echo "=== SOUND CARD ==="
cat /proc/asound/cards 2>&1
echo "CARD0_DIR: $(ls /proc/asound/card0/ 2>&1 | tr '\n' ' ')"
cat /proc/asound/pcm 2>&1

echo "=== MIXER ==="
echo "controls_total=$(amixer -c 0 controls 2>/dev/null | wc -l)"
echo "MM_CONTROLS:"
amixer -c 0 controls 2>/dev/null | grep -E 'MultiMedia[0-9]+.*(Audio Mixer|Mixer)' | sed 's/^/  /' || echo "  (none)"
echo "ROUTE_STATE (current, read-only):"
for n in 'SECONDARY_MI2S_RX Audio Mixer MultiMedia1' 'SECONDARY_MI2S_RX Audio Mixer MultiMedia2' 'MultiMedia3 Mixer TX_CODEC_DMA_TX_3'; do
	echo "  route[$n]=$(amixer -c 0 sget name="$n" 2>&1 | tail -2 | tr '\n' ' ')"
done

echo "=== AMP BIND / I2C ==="
for d in 9-0034 9-0037; do
	echo "$d driver=$(readlink "/sys/bus/i2c/devices/$d/driver" 2>&1)"
done
ls /dev/i2c-* 2>&1 | tr '\n' ' '; echo

echo "=== SERVICES (uid 1001 user units) ==="
for s in pipewire pipewire.socket pipewire-pulse pipewire-pulse.socket wireplumber wireplumber-alsa-selfheal; do
	v=$($AS_USER systemctl --user is-active "$s" 2>&1 | head -1)
	echo "unit_$s=$v"
done
echo "NEW_PROCS: pipewire=$(ps -eo comm | grep -cx pipewire) pipewire-pulse=$(ps -eo comm | grep -cx pipewire-pulse) wireplumber=$(ps -eo comm | grep -cx wireplumber) aplay=$(ps -eo comm | grep -cx aplay) pw-play=$(ps -eo comm | grep -cx pw-play)"

echo "=== DMESG (audio/tplg) ==="
dmesg 2>/dev/null | grep -iE 'Lenovo-Y700-Gen4-tplg|Loaded FW|qcom-apm|audioreach|q6apm|q6prm|aw88461|wcd939|qcom_q6v5_pas|q6afe|q6asm|audio' | tail -40 || echo "(no match)"
echo "DMESG_TPLGLINE_COUNT=$(dmesg 2>/dev/null | grep -c 'Lenovo-Y700-Gen4-tplg')"
echo "=== DMESG error-ish (audio context) ==="
dmesg 2>/dev/null | grep -iE 'error|fail|fault|underrun|timeout' | grep -iE 'q6|apm|asoc|aw88461|wcd939|lpass|audioreach|audio|snd|adsp|glink|gpr' | tail -30 || echo "(none)"
echo "PROBE_DONE=1"
