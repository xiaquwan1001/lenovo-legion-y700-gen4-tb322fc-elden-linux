#!/bin/bash
# fb-boot.sh — 唯一推荐的 `fastboot boot <img>` 入口（带槽闸/孤儿/通道门）
#
# 为什么有它（2026-12-26 整理）：ABL 的 BootLinux 会把 **active 槽** 的 dtbo
# 合并进内核 DT。本机两系统共存 = a 槽 stock Android（dtbo_a 是原厂 Android
# overlay） + b 槽 Linux（dtbo_b 是 4 KiB 全 0 假件）。于是：
#   · active=b → fastboot boot 安全（dtbo_b 假件被跳过）
#   · active=a → fastboot boot 必卡 Lenovo logo 后回落 fastboot
# 任何脚本/人直接写 `fastboot boot` 都可能漏掉这一步；本脚本复用
# device/scripts/lib-fastboot.sh 的 fb_boot_safe（= SER 门 + 孤儿/通道门 +
# fb_boot_guard + boot），所有调用方都应对齐到这一条入口。
#
# 用法：
#   SER=<SN> device/scripts/fb-boot.sh <boot.img>
#   SER=<SN> device/scripts/fb-boot.sh --check      # 只跑槽闸（不 boot）
#
# 环境：
#   SER             目标序列号（必填；#371 禁止裸 fastboot 猜设备）
#   FB_ALLOW_ACTIVE_A=1  仅在确认 dtbo_a 已全 0（Android a 槽不可起）时覆盖槽闸
#
# 退出码：0 成功；1 槽闸/通道/孤儿门拒绝；64 缺 SER；66 镜像不存在；其余透传 fastboot。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/device/scripts/lib-fastboot.sh"

CHECK=0
IMG=""
while [ $# -gt 0 ]; do
	case "$1" in
		--check) CHECK=1 ;;
		-h|--help) sed -n '2,25p' "$0"; exit 0 ;;
		-*) echo "[fb-guard] 未知参数：$1" >&2; exit 2 ;;
		*) IMG=$1 ;;
	esac
	shift
done

[ -n "${SER:-}" ] || { echo "[fb-guard] ❌ 需要显式 SER=<SN>（#371）" >&2; exit 64; }

if [ "$CHECK" = 1 ]; then
	fbprobe || { echo "[fb-guard] ❌ fastboot 通道不可用（5 s getvar 无回显，#658）" >&2; exit 1; }
	slot=$(fb_active_slot) || { echo "[fb-guard] ❌ 读不到 current-slot" >&2; exit 1; }
	fb_boot_guard || exit 1
	echo "[fb-guard] OK active=${slot}（fastboot boot 安全）"
	exit 0
fi

[ -n "$IMG" ] || { echo "usage: SER=<SN> $0 <boot.img> | --check" >&2; exit 2; }
fb_boot_safe "$IMG"; rc=$?
printf '%s\n' "$_FB_OUT"
exit "$rc"
