#!/bin/bash
# denial-x86-install.sh — 把 G3 物料（Steam ARM64 feed + steamrt + Hangover 11.16）推到
# Denial Mobile（Debian trixie aarch64，root@192.168.7.1）并 bootstrap 原生 ARM64 Steam 树。
#
# 由 device/scripts/device-lock.sh 包住调用（本脚本不自行取锁，避免双层锁）：
#   device/scripts/device-lock.sh -w 600 bash gaming/steam-x86/scripts/denial-x86-install.sh [选项]
#
# 选项：
#   --dl DIR       主机侧下载目录（默认 /tmp/denial-x86-dl）
#   --user NAME    设备桌面用户（默认 xuqianhui1001）
#   --skip-push    不重推物料（设备侧已有）
#   --no-bootstrap 只推料，不跑 bootstrap
#   --dry-run      只打印命令
#
# 设备侧落点：
#   /home/<user>/g3-steam/work/feed/            Steam linuxarm64 feed（63 包，1613494496 B）
#   /home/<user>/g3-steam/steam-runtime-steamrt-arm64.tar.xz
#   /home/<user>/.local/share/Steam              bootstrap 产物（steamrtarm64/steam）
#   /root/g3-x86-dl/hangover_11.16_debian13_trixie_arm64.tar
# 回退：rm -rf /home/<user>/.local/share/Steam /home/<user>/.steam /home/<user>/g3-steam \
#              /root/g3-x86-dl ；apt-get remove box64 unzip aria2 xdotool x11-utils pulseaudio-utils
set -u
TAB=${TAB:-root@192.168.7.1}
DL=${DL:-/tmp/denial-x86-dl}
USR=${USR:-xuqianhui1001}
PUSH=1
BOOTSTRAP=1
DRY=0
while [ $# -gt 0 ]; do
	case "$1" in
	--dl) DL=$2; shift 2 ;;
	--user) USR=$2; shift 2 ;;
	--skip-push) PUSH=0; shift ;;
	--no-bootstrap) BOOTSTRAP=0; shift ;;
	--dry-run) DRY=1; shift ;;
	-h|--help) sed -n '2,25p' "$0"; exit 0 ;;
	*) echo "unknown arg: $1" >&2; exit 2 ;;
	esac
done

SSH="ssh -o BatchMode=yes -o ConnectTimeout=10 $TAB"
RT_XZ=steam-runtime-steamrt-arm64.tar.xz
HANG=hangover_11.16_debian13_trixie_arm64.tar
BOOT_SRC=${BOOT_SRC:-$DL/bootstrap-user.sh}

run() { if [ "$DRY" = 1 ]; then echo "[dry] $*"; else "$@"; fi; }

# 主机侧物料在位性
for f in "$DL/$RT_XZ" "$DL/$HANG" "$DL/work/feed/steam_client_steamdeck_stable_linuxarm64"; do
	[ -e "$f" ] || { echo "MISSING on host: $f" >&2; exit 2; }
done
[ -f "$BOOT_SRC" ] || { echo "MISSING on host: $BOOT_SRC" >&2; exit 2; }

if [ "$PUSH" = 1 ]; then
	run timeout -k 10 60 $SSH "mkdir -p /home/$USR/g3-steam/work /root/g3-x86-dl && chown -R $USR:$USR /home/$USR/g3-steam"
	# feed（1.6 GB，tar 流一次过；不走 ssh cat >）
	if [ "$DRY" = 1 ]; then
		echo "[dry] tar -C $DL/work -cf - feed version | $SSH 'tar -C /home/$USR/g3-steam/work -xf -'"
	else
		timeout -k 10 900 tar -C "$DL/work" -cf - feed version \
			| $SSH "tar -C /home/$USR/g3-steam/work -xf -" || { echo "feed push FAILED" >&2; exit 3; }
	fi
	run timeout -k 10 600 scp -q -o BatchMode=yes "$DL/$RT_XZ" "$TAB:/home/$USR/g3-steam/$RT_XZ"
	run timeout -k 10 600 scp -q -o BatchMode=yes "$DL/$HANG" "$TAB:/root/g3-x86-dl/$HANG"
	run timeout -k 5 60 scp -q -o BatchMode=yes "$BOOT_SRC" "$TAB:/home/$USR/g3-steam/bootstrap-user.sh"
	run timeout -k 5 120 $SSH "chown -R $USR:$USR /home/$USR/g3-steam"
fi

if [ "$BOOTSTRAP" = 1 ]; then
	cmd="cd /home/$USR/g3-steam && HOME=/home/$USR bash bootstrap-user.sh /home/$USR/g3-steam/work /home/$USR/g3-steam/$RT_XZ"
	run timeout -k 10 900 $SSH "runuser -u $USR -- bash -c '$cmd'"
	run timeout -k 5 60 $SSH "ls -la /home/$USR/.local/share/Steam/steamrtarm64/steam && du -sh /home/$USR/.local/share/Steam"
fi
echo "[done] denial-x86-install"
# 收尾统一屏态终态：安装/引导阶段结束后熄屏读回 dpms=Off（防长时间设备操作后亮屏过夜）
if [ "$DRY" = 1 ]; then
	echo "screen_teardown=N/A (dry-run: 未碰设备)"
else
	ROOT_ST=${ROOT_ST:-$(cd "$(dirname "$0")/../../.." && pwd)}
	SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT_ST/device/scripts/fixture-screen-teardown.sh}
	if [ -x "$SCREEN_TEARDOWN_SH" ]; then
		tdrc=0; tdout=$(bash "$SCREEN_TEARDOWN_SH" --out "${OUT:-$ROOT_ST/device/out/denial-x86-install-teardown}" 2>&1) || tdrc=$?
		printf '%s\n' "$tdout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' || true
		[ "$tdrc" = 0 ] || echo "screen_teardown=FAIL rc=$tdrc"
	else
		echo "screen_teardown=FAIL reason=missing-helper"
	fi
fi
