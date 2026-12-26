#!/bin/sh
# art99 card reload — POSIX sh, device-side.
# Why: the machine driver + q6apm are builtin, so the topology is requested at
# kernel boot (t~6.4 s) from the initramfs /lib/firmware, i.e. BEFORE the disk
# root (sda17) is mounted. Replacing /lib/firmware on the disk root therefore
# does not change the boot-loaded topology. Unbinding/rebinding the ASoC card
# re-runs snd_soc_component probe -> q6apm_audio_probe -> audioreach_tplg_init
# -> request_firmware(), which now resolves against the mounted disk root.
# Reversible: a plain reboot returns to the boot-image initramfs tplg.
# Usage: sh /tmp/art99-card-reload.sh
set -u

AS_USER='setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'
DRV=/sys/bus/platform/drivers/snd-sc8280xp

echo "=== CARD RELOAD $(date -u +%FT%TZ) ==="
echo "TPL_SHA=$(sha256sum /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin)"

echo "=== STOP USER PIPEWIRE (card must be idle before unbind) ==="
$AS_USER systemctl --user stop pipewire-pulse.socket pipewire-pulse.service wireplumber.service pipewire.socket pipewire.service 2>&1 || true
sleep 1
for comm in wireplumber pipewire pipewire-pulse; do
	for pid in $(ps -eo pid,comm | awk -v c="$comm" '$2 == c {print $1}'); do
		echo "KILL_${comm}_PID=$pid"
		kill "$pid" 2>/dev/null || true
	done
done
sleep 1
echo "PW_LEFT wireplumber=$(ps -eo comm | grep -cx wireplumber) pipewire=$(ps -eo comm | grep -cx pipewire) pipewire-pulse=$(ps -eo comm | grep -cx pipewire-pulse)"

echo "=== BEFORE ==="
cat /proc/asound/cards 2>&1 || true
cat /proc/asound/pcm 2>&1 || true

echo "=== UNBIND ==="
echo sound > "$DRV/unbind"
echo "UNBIND_RC=$?"
sleep 1
cat /proc/asound/cards 2>&1 || echo "(no /proc/asound/cards)"
echo "pcm_after_unbind: $(ls /proc/asound/card0/ 2>&1 | tr '\n' ' ')"

echo "=== BIND ==="
echo sound > "$DRV/bind"
echo "BIND_RC=$?"
sleep 2

echo "=== AFTER ==="
cat /proc/asound/cards 2>&1 || true
echo "pcm_list:"
cat /proc/asound/pcm 2>&1 || true
echo "controls_total=$(amixer -c 0 controls 2>/dev/null | wc -l)"
echo "MIXER_MM_ROUTES:"
amixer -c 0 controls 2>/dev/null | grep -iE 'MultiMedia|SECONDARY_MI2S|RX_CODEC_DMA|stream[0-9]' || echo "  (none)"

echo "=== DMESG (last 40 matching) ==="
dmesg | tail -60 | grep -iE 'tplg|audioreach|q6apm|qcom-apm|asoc|aw88461|card|snd' || echo "  (none)"
echo "CARD_RELOAD_DONE=1"
