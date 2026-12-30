#!/bin/bash
# qemu.sh — QEMU 夹具适配器骨架（QMP send-key/screendump 待 P1-5；纯 host）
#
# 用法：
#   qemu.sh [--dry-run] probe
#   qemu.sh [--dry-run] act send-key <up|down|ret>
#   qemu.sh [--dry-run] read serial <serial.log> | screendump <out.png>
#   qemu.sh [--dry-run] teardown
#
# 现状：qemu-full-chain-smoke.sh 只开 HMP -monitor 未交互、无 QMP socket；QMP 客户端与
#       证据目录改落属 P1-5，本骨架 probe 只做 host 依赖自检，act/read 真实执行返回 4 BLOCKED。
#       纯 host、不占设备锁（默认仍随 runner 串行）。
# 退出码：0 成功（probe/dry-run）；2 用法；4 BLOCKED（P1-5 未实现/缺 host 依赖）。
set -u
. "$(dirname "$0")/_common.sh"

usage() { adapter_usage "$0" 2 14; }
if [ "${1:-}" = "--dry-run" ]; then FIXTURE_DRY=1; shift; fi
SUB=${1:-}
[ -n "$SUB" ] || { usage >&2; exit 2; }
shift || true

QEMU=${QEMU:-qemu-system-aarch64}
BIOS=${BIOS:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}

case "$SUB" in
-h|--help|help) usage; exit 0 ;;
probe)
	if adapter_dry; then
		echo "[dry-run] qemu probe: command -v $QEMU; test -f $BIOS; command -v mkfs.vfat; python3 -c 'import pyfatfs'"
		exit 0
	fi
	missing=0
	command -v "$QEMU" >/dev/null 2>&1 && q=ok || { q=missing; missing=1; }
	[ -f "$BIOS" ] && b=ok || { b=missing; missing=1; }
	command -v mkfs.vfat >/dev/null 2>&1 && m=ok || { m=missing; missing=1; }
	python3 -c 'import pyfatfs' 2>/dev/null && p=ok || { p=missing; missing=1; }
	printf 'qemu=%s\nbios=%s\nmkfs_vfat=%s\npyfatfs=%s\n' "$q" "$b" "$m" "$p"
	[ "$missing" = 0 ] || { echo "qemu: 缺 host 依赖（apt install qemu-system-arm qemu-efi-aarch64 dosfstools; pip pyfatfs）" >&2; exit 4; }
	echo "probe=ok note=qmp client pending P1-5"
	exit 0 ;;
act)
	sub=${1:-}
	if adapter_dry; then
		case "$sub" in
		send-key) echo "[dry-run] QMP human-monitor: send-key ${2:-ret}（需 -qmp unix:<out>/qmp.sock,server=on,wait=off；P1-5）" ;;
		*) echo "qemu: act 支持 send-key" >&2; exit 2 ;;
		esac
		exit 0
	fi
	echo "qemu: QMP 交互（send-key）待 P1-5（qemu-full-chain-smoke.sh 目前只有未用 HMP monitor）" >&2
	exit 4 ;;
read)
	sub=${1:-}
	if adapter_dry; then
		case "$sub" in
		serial) echo "[dry-run] 读 QEMU serial：$2（复制到 effects/serial.log；P1-5 改落 FIXTURE_OUT）" ;;
		screendump) echo "[dry-run] QMP screendump -> effects/${2:-screen}.png（P1-5）" ;;
		*) echo "qemu: read 支持 serial|screendump" >&2; exit 2 ;;
		esac
		exit 0
	fi
	echo "qemu: read $sub 待 P1-5（QMP client/serial 落盘改道未实现）" >&2
	exit 4 ;;
teardown)
	if adapter_dry; then echo "[dry-run] qemu teardown: stop qemu; remove only this run's qfc-* workspace（除非 --keep）"; exit 0; fi
	echo "teardown=ok adapter=qemu note=no qemu started by P0 skeleton"
	exit 0 ;;
*)
	echo "qemu: 未知子命令 '$SUB'" >&2; usage >&2; exit 2 ;;
esac
