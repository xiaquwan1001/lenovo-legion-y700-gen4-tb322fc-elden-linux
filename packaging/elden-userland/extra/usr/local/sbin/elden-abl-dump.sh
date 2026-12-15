#!/bin/sh
# elden-abl-dump.sh — 每次启动把 ABL/PBL 日志分区（`logfs`，FAT12，内含 UEFILOG1.TXT）整块落盘。
#
# 为什么（T134 ④ / PITFALLS #926 / reports/reboot-investigation-20261214.md）：
#   Qualcomm ABL 把**本次启动**的日志写进 `logfs`，**每次新启动重写、无持久化**。
#   整机硬复位后，复位原因的第一直接证据就在这份日志里（`PM: Reset by …` / `Reset Type: …`）。
#   2026-12-13 夜连挂三次，只因第三次之后宿主 60 s 内没人去读，前两次的 ABL 块就全丢了。
#   ⇒ 在**设备自己**启动早期整块 dump 一份（8 MiB），不做解析（解析在宿主 `scripts/abl-log.sh`）。
#
# 判据：`/var/log/elden-abl/<btime>-<boot_id8>.img` 存在且 ≥ 1 MiB，且宿主
#   `scripts/abl-log.sh -i <img> -g 'PM: Reset by|Reset Type'` 能出结果。
# 上限：保留最近 KEEP 份（默认 20），按 btime 倒序裁剪。
#
# 用法：
#   elden-abl-dump.sh                 # 默认落 /var/log/elden-abl
#   OUTDIR=/tmp/x KEEP=3 elden-abl-dump.sh
#   PART=/dev/sde68 elden-abl-dump.sh # 显式指定（默认按 PARTLABEL=logfs 解析）
#
# 退出码：0 = 已落盘或已有；1 = 没有块设备 / 读失败；2 = 用法错。
# 边界：只读块设备（`dd if=` 不写设备）；不解析、不改分区表；不联网。
set -u

OUTDIR=${OUTDIR:-/var/log/elden-abl}
KEEP=${KEEP:-20}
PART=${PART:-}

case "${1:-}" in
	-h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
	"") : ;;
	*) echo "usage: $0 [-h]" >&2; exit 2 ;;
esac

if [ -z "$PART" ]; then
	PART=$(readlink -f /dev/disk/by-partlabel/logfs 2>/dev/null || true)
fi
[ -n "$PART" ] || PART=/dev/sde68
# 启动早期 udev 可能还没建 by-partlabel 链接 / 设备节点（2026-12-14 11:27 实测：multi-user 到时链接仍不存在
# ⇒ 服务当场 failed、那一份日志就没存）。先 `udevadm settle` 催一次，再等最多 WAIT 秒，而不是直接失败。
WAIT=${WAIT:-60}
if [ ! -b "$PART" ] && command -v udevadm >/dev/null 2>&1; then
	udevadm settle --timeout=30 >/dev/null 2>&1 || true
	PART2=$(readlink -f /dev/disk/by-partlabel/logfs 2>/dev/null || true)
	[ -n "$PART2" ] && PART=$PART2
fi
_w=0
while [ ! -b "$PART" ] && [ "$_w" -lt "$WAIT" ]; do
	[ "$_w" = 0 ] && echo "elden-abl-dump: 等 $PART 出现（最多 ${WAIT}s）"
	sleep 1
	_w=$((_w + 1))
	if [ ! -b "$PART" ]; then
		PART2=$(readlink -f /dev/disk/by-partlabel/logfs 2>/dev/null || true)
		[ -n "$PART2" ] && PART=$PART2
	fi
done
if [ ! -b "$PART" ]; then
	echo "elden-abl-dump: 等了 ${WAIT}s 仍没有块设备（PARTLABEL=logfs 未解析到，且 $PART 不存在）" >&2
	exit 1
fi

mkdir -p "$OUTDIR" || exit 1

BT=$(awk '/^btime[[:space:]]/{print $2; exit}' /proc/stat)
[ -n "${BT:-}" ] || BT=0
BID=$(cut -c1-8 /proc/sys/kernel/random/boot_id 2>/dev/null)
[ -n "${BID:-}" ] || BID=unknown
DST="$OUTDIR/${BT}-${BID}.img"
META="$OUTDIR/${BT}-${BID}.meta"

if [ -s "$DST" ]; then
	echo "elden-abl-dump: 已有 $DST（$(wc -c <"$DST") B），不动"
	exit 0
fi

TMP="$DST.part"
trap 'rm -f "$TMP"' EXIT INT TERM
if ! dd if="$PART" of="$TMP" bs=1M count=8 conv=fsync 2>/dev/null; then
	echo "elden-abl-dump: 读 $PART 失败" >&2
	exit 1
fi
SZ=$(wc -c <"$TMP" 2>/dev/null || echo 0)
if [ "${SZ:-0}" -lt 1048576 ]; then
	echo "elden-abl-dump: 只读到 ${SZ:-0} B（< 1 MiB），当失败" >&2
	exit 1
fi
mv -f "$TMP" "$DST" || exit 1

# 侧车：把「这次是什么启动」一起钉住（btime/boot_id/kernel/cmdline/pstore 快照）
{
	printf 'btime=%s\n' "$BT"
	printf 'boot_id=%s\n' "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
	printf 'uname=%s\n' "$(uname -r 2>/dev/null)"
	printf 'cmdline=%s\n' "$(cat /proc/cmdline 2>/dev/null)"
	printf 'part=%s\n' "$PART"
	printf 'pstore=%s\n' "$(ls -A /sys/fs/pstore 2>/dev/null | tr '\n' ' ')"
} > "$META" 2>/dev/null || true

# 裁剪：按 btime（文件名首段）倒序保留最近 KEEP 份
# 注意：必须只把**文件名**喂给 sort —— 2026-12-15 实测 `-t-` 会被绝对路径里的 `elden-abl` 的 `-` 切开，
# 第一键恒等于 `/var/log/elden`，排序退化成常量键 ⇒ 留下最旧的 20 份、把每次新写的那份删掉
# （PITFALLS #935）。
if [ "${KEEP:-0}" -gt 0 ] 2>/dev/null; then
	( cd "$OUTDIR" && ls -1 *.img 2>/dev/null ) | sort -rn | tail -n +$((KEEP + 1)) | while read -r old; do
		rm -f "$OUTDIR/$old" "$OUTDIR/${old%.img}.meta"
	done
fi

echo "elden-abl-dump: wrote $DST ($SZ B) meta=$META"
exit 0
