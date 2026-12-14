#!/bin/sh
# pstore-catch.sh — 把「上次死挂」的 pstore 证据固化到盘上，并负责 attach 后端
#
# 2026-12-14（T134 ②）：后端从 ramoops 换成 **pstore/blk @ `pstoreblk` 分区**。
#   依据 reports/ramoops-panic-20261214.md：ramoops 的 4 MiB 物理区跨复位被改坏
#   （131 072 B 里 44 723 B 错、dump 头 `====`→`=%9=`，deflate 解不开），
#   而 `pstoreblk`（UFS）同一测试跨冷启动逐字节稳定。
#   为什么 attach 放在这个 oneshot 里：pstore/blk 是 =m，要等 UFS/SCSI 扫完、
#   /dev/disk/by-partlabel/pstoreblk 出现；本服务在 multi-user（fs-local 之后）跑，
#   正好是「旧记录导出 → 立刻归档」的最短链路，且不引入第二个单元。
#   模块参数在 /etc/modprobe.d/pstore_blk.conf（best_effort=Y + blkdev）。
PSTORE=${PSTORE:-/sys/fs/pstore}
KEEP=${KEEP:-/var/log/pstore}

# 1) 等分区节点出现（2026-12-14 实测：multi-user 那一刻 by-partlabel 符号链接
#    还不存在，直接 modprobe 会吃 `pstore_blk: failed to open '…': -2`）——
#    modprobe 只试一次，失败再加一次 /dev/sda18 兜底（devtmpfs 节点，不依赖 udev）。
DEV=${PSTORE_BLKDEV:-/dev/disk/by-partlabel/pstoreblk}
i=0
while [ ! -e "$DEV" ] && [ "$i" -lt 120 ]; do
	i=$((i + 1))
	sleep 1
done
if [ ! -e "$DEV" ]; then
	echo "backend dev $DEV missing after 120s (udev late?)" >&2
	if [ -e /dev/sda18 ]; then
		DEV=/dev/sda18
		echo "falling back to $DEV" >&2
	fi
fi
# attach 后端（幂等：已加载时 modprobe 是空操作）
if ! modprobe pstore_blk "blkdev=$DEV" 2>/dev/null; then
	echo "pstore_blk modprobe failed (dev=$DEV)" >&2
fi
blkdev=$(cat /sys/module/pstore_blk/parameters/blkdev 2>/dev/null)
if [ -n "$blkdev" ]; then
	echo "backend blkdev=$blkdev"
else
	echo "pstore_blk not loaded (no backend)" >&2
fi

# 2) 归档（pstore_zone 在注册时同步导出旧记录，这里不再等待）
mkdir -p "$PSTORE" "$KEEP"
if ! mountpoint -q "$PSTORE"; then
	mount -t pstore pstore "$PSTORE" || { echo "pstore mount failed" >&2; exit 1; }
fi
n=0
for f in "$PSTORE"/*; do
	[ -e "$f" ] || continue
	b=$(basename "$f")
	if install -m 0644 "$f" "$KEEP/$(date +%Y%m%d-%H%M%S)-$b"; then
		echo "archived $b"
		n=$((n + 1))
		# 归档后清掉记录（unlink ⇒ pstore 后端 erase）：
		# 不清的话每次开机都会把同一条旧记录再导出一次、再归档一份（实测 14:22/14:24 两份一模一样）
		rm -f "$f" 2>/dev/null || true
	fi
done
[ "$n" = 0 ] && echo "pstore empty (no previous crash)"
# 只留最近 10 份，别把 /var 撑爆
ls -1t "$KEEP" 2>/dev/null | tail -n +11 | while read -r x; do rm -f "$KEEP/$x"; done
exit 0
