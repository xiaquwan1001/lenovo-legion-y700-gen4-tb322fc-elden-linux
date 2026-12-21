#!/bin/bash
# deploy-wireplumber-alsa-wait.sh — 把「等 ALSA 就绪」+「起完自愈」两件装到设备的 WirePlumber（用户态服务）。
#
# 背景（2026-12-04）：开机后 PipeWire 只剩「虚拟输出」、麦克风不见；真因 = ADSP 音频图
# 比声卡注册晚就绪，WirePlumber 的 ACP 探采集 PCM 失败 ⇒ 整卡无 profile。重启 wireplumber 即恢复。
# 装的四件（真源都在仓内）：
#   1) /usr/local/sbin/wait-alsa-card-ready.sh        ← kernel/audio/scripts/wait-alsa-card-ready.sh（只等，不开 PCM）
#   2) /etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf ← kernel/audio/scripts/systemd/wireplumber-alsa-wait.conf
#   3) /usr/local/sbin/wireplumber-alsa-selfheal.sh   ← kernel/audio/scripts/wireplumber-alsa-selfheal.sh
#   4) /etc/systemd/user/wireplumber-alsa-selfheal.service ← kernel/audio/scripts/systemd/wireplumber-alsa-selfheal.service
#
# 用法：bash kernel/audio/scripts/deploy-wireplumber-alsa-wait.sh [--verify-only]
# 判据（部署后）：① drop-in 生效（DropInPaths）+ ② 自愈 unit `is-enabled`=enabled、
#   `is-active` 不 failed；③ 重启后无人工干预即出现 Speaker playback sink 与 Internal analog microphone source。
set -euo pipefail
cd "$(dirname "$0")/../../.."
TAB=${TABLET:-root@192.168.7.1}
BIN_DST=/usr/local/sbin/wait-alsa-card-ready.sh
HEAL_DST=/usr/local/sbin/wireplumber-alsa-selfheal.sh
DROPIN_DIR=/etc/systemd/user/wireplumber.service.d
DROPIN=$DROPIN_DIR/50-wait-alsa.conf
HEAL_UNIT=/etc/systemd/user/wireplumber-alsa-selfheal.service

ssh_d() { timeout -k 5 "${TAB_SSH_TIMEOUT:-60}" ssh -o BatchMode=yes "$TAB" "$@"; }
# ★必须 `export`：写成 `XDG_RUNTIME_DIR=… cmd1; cmd2` 时变量只作用于 cmd1，后面几条会落到 root 的 bus
#   （实测报 “Failed to connect to user scope bus … Operation not permitted”）。
as_user() { ssh_d "su -s /bin/sh \$(getent passwd 1001 | cut -d: -f1) -c 'export XDG_RUNTIME_DIR=/run/user/1001; $*'"; }

if [ "${1:-}" = "--verify-only" ]; then
	echo "[verify] 四件在机："
	ssh_d "ls -l $BIN_DST $HEAL_DST $DROPIN $HEAL_UNIT 2>&1; sha256sum $BIN_DST $HEAL_DST 2>&1"
	echo "[verify] drop-in 生效："
	as_user "systemctl --user show wireplumber.service -p DropInPaths"
	echo "[verify] 自愈 unit："
	as_user "systemctl --user is-enabled wireplumber-alsa-selfheal.service; systemctl --user is-active wireplumber-alsa-selfheal.service; systemctl --user show -p After -p ExecStart wireplumber-alsa-selfheal.service"
	echo "[verify] 当前音频节点："
	as_user "wpctl status" | sed -n '/Audio/,/Filters/p'
	exit 0
fi

echo "[1/5] 装等待脚本 -> $BIN_DST"
bash device/scripts/device-ctl put kernel/audio/scripts/wait-alsa-card-ready.sh "$BIN_DST" --mode 755 --owner root:root

echo "[2/5] 装用户 unit drop-in -> $DROPIN"
ssh_d "mkdir -p $DROPIN_DIR"
bash device/scripts/device-ctl put kernel/audio/scripts/systemd/wireplumber-alsa-wait.conf "$DROPIN" --mode 644 --owner root:root

echo "[3/5] 装自愈脚本 -> $HEAL_DST"
bash device/scripts/device-ctl put kernel/audio/scripts/wireplumber-alsa-selfheal.sh "$HEAL_DST" --mode 755 --owner root:root

echo "[4/5] 装自愈 unit -> $HEAL_UNIT（并 enable）"
bash device/scripts/device-ctl put kernel/audio/scripts/systemd/wireplumber-alsa-selfheal.service "$HEAL_UNIT" --mode 644 --owner root:root
as_user "systemctl --user daemon-reload; systemctl --user enable wireplumber-alsa-selfheal.service; systemctl --user reset-failed wireplumber-alsa-selfheal.service || true"

echo "[5/5] 重启 wireplumber（当前会话立即生效）"
as_user "systemctl --user restart --no-block wireplumber.service"
sleep 8
as_user "wpctl status" | sed -n '/Audio/,/Filters/p'
echo "[done] 判据 = Audio 段里同时出现 Speaker playback 与 Internal analog microphone"
