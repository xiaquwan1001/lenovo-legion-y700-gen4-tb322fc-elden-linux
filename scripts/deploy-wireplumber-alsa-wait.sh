#!/bin/bash
# deploy-wireplumber-alsa-wait.sh — 把「等 ALSA 就绪」前置装到设备上的 WirePlumber（用户态服务）。
#
# 背景（2026-12-04）：开机后 PipeWire 只剩「虚拟输出」、麦克风不见；真因 = ADSP 音频图
# 比声卡注册晚就绪，WirePlumber 的 ACP 探采集 PCM 失败 ⇒ 整卡无 profile。重启 wireplumber 即恢复。
# 本脚本把等待脚本 + 用户 unit drop-in 装好，使「开机即有声」不依赖人工重启。
#
# 用法：bash scripts/deploy-wireplumber-alsa-wait.sh [--verify-only]
# 判据（部署后）：drop-in 生效（systemctl --user show .../DropInPaths）+ 重启后仍出现
#   Speaker playback sink 与 Internal analog microphone source。
set -euo pipefail
cd "$(dirname "$0")/.."
TAB=${TABLET:-root@192.168.7.1}
BIN_DST=/usr/local/sbin/wait-alsa-card-ready.sh
DROPIN_DIR=/etc/systemd/user/wireplumber.service.d
DROPIN=$DROPIN_DIR/50-wait-alsa.conf

ssh_d() { timeout -k 5 "${TAB_SSH_TIMEOUT:-60}" ssh -o BatchMode=yes "$TAB" "$@"; }

if [ "${1:-}" = "--verify-only" ]; then
	echo "[verify] drop-in:"
	ssh_d "ls -l $DROPIN 2>&1; cat $DROPIN 2>&1 | tail -3"
	echo "[verify] 脚本在机："
	ssh_d "ls -l $BIN_DST 2>&1; sha256sum $BIN_DST"
	echo "[verify] 生效："
	ssh_d "su - \$(getent passwd 1001 | cut -d: -f1) -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user show wireplumber.service -p DropInPaths' 2>&1"
	exit 0
fi

echo "[1/3] 装等待脚本 -> $BIN_DST"
bash scripts/device-ctl put scripts/wait-alsa-card-ready.sh "$BIN_DST" --mode 755 --owner root:root

echo "[2/3] 装用户 unit drop-in -> $DROPIN"
ssh_d "mkdir -p $DROPIN_DIR"
bash scripts/device-ctl put scripts/systemd/wireplumber-alsa-wait.conf "$DROPIN" --mode 644 --owner root:root

echo "[3/3] 让用户 systemd 重新读盘 + 重启 wireplumber（当前会话立即生效）"
U=$(ssh_d "getent passwd 1001 | cut -d: -f1")
ssh_d "su - $U -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user daemon-reload && XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart wireplumber'"
sleep 4
ssh_d "su - $U -c 'XDG_RUNTIME_DIR=/run/user/1001 wpctl status'" | sed -n '/Audio/,/Filters/p'
echo "[done] 若上面出现 Speaker playback 与 Internal analog microphone 即生效（判据 = 两条都在）"
