#!/bin/sh
# dev-restore.sh — 设备侧「恢复读回」采集（POSIX sh；**只读**：只采集不改状态）
# 部署：device-ctl put <this> /tmp/eld-fx/dev-restore.sh --mode 755
# 执行：S_TIMEOUT=300 device-ctl ssh 'sh /tmp/eld-fx/dev-restore.sh'
# 输出：KEY=VALUE 一行一个。键名与 thresholds.env 的 FX_RESTORE_REQUIRED_KEYS / ZERO / ONE 对齐；
#       宿主侧 audio-fixture.sh 的 fx_restore_gate 拿它做「起跑快照 vs 收尾读回」逐键比对（缺一即红）。
#
# 只读约束：本脚本不写 mixer、不改 tplg、不 reload 服务；它只回答「现在的现状是不是回到了起跑值」。
# 口径：进程一律 `ps -eo comm | grep -cx <comm>`（PITFALLS：设备侧 pgrep -x 语义相反）。
set -u

CARD=${FX_CARD:-0}
DEV_UID=${FX_DEV_UID:-1001}
RUN_DIR=/run/user/$DEV_UID
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus"
TPL=/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin

echo "ts=$(date -u +%FT%TZ)"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo -)"
echo "tplg_sha=$(sha256sum "$TPL" 2>/dev/null | awk '{print $1}')"
echo "tplg_size=$(stat -c %s "$TPL" 2>/dev/null || echo -1)"
echo "card_present=$([ -r /proc/asound/card$CARD/id ] && echo 1 || echo 0)"
echo "card_id=$(cat /proc/asound/card$CARD/id 2>/dev/null || echo -)"
echo "pcm_count=$(grep -c . /proc/asound/pcm 2>/dev/null || true)"
echo "controls_count=$(amixer -c "$CARD" controls 2>/dev/null | grep -c . || true)"
echo "mixer_controls_sha=$(amixer -c "$CARD" controls 2>/dev/null | sha256sum | awk '{print $1}')"
echo "pipewire_count=$(ps -eo comm | grep -cx pipewire || true)"
echo "wireplumber_count=$(ps -eo comm | grep -cx wireplumber || true)"
echo "pipewire_pulse_count=$(ps -eo comm | grep -cx pipewire-pulse || true)"
echo "aplay_count=$(ps -eo comm | grep -cx aplay || true)"
echo "pw_play_count=$(ps -eo comm | grep -cx pw-play || true)"
echo "pw_record_count=$(ps -eo comm | grep -cx pw-record || true)"
echo "arecord_count=$(ps -eo comm | grep -cx arecord || true)"
echo "systemctl_failed=$(systemctl --failed --no-legend 2>/dev/null | grep -c . || true)"
echo "user_failed=$($AS_USER systemctl --user --failed --no-legend 2>/dev/null | grep -c . || true)"
# sink 音量/静音位（软件状态；`wpctl get-volume` 形如 `Volume: 0.18` 或 `Volume: 0.18 [MUTED]`）
SV=$($AS_USER wpctl get-volume @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')
echo "sink_volume=${SV:-unknown}"
echo "sink_mute=$($AS_USER wpctl get-volume @DEFAULT_SINK@ 2>/dev/null | grep -c MUTED || true)"
# 残留：/tmp 与 /dev/shm 上的夹具暂存件（scripts 目录 /tmp/eld-fx 不算残留）
echo "tmp_residue=$(ls /tmp 2>/dev/null | grep -cE '^(elden-apv|fx-)' || true)"
echo "shm_residue=$(ls /dev/shm 2>/dev/null | grep -cE '^(elden-apv|apv-|fx-|eld-fx)' || true)"
echo "RESTORE_READBACK_END"
