#!/usr/bin/env bash
# 清理 2026-12-19 r140 事故遗留的主机半成品根（需 root）。
#
# 用法：sudo bash distro/scripts/clean-mobian-rootfs-20261219.sh [--dry-run]
# 判据：目标不存在 ⇒ 无事可做（幂等，rc=0）；存在 ⇒ 只删这一个精确路径。
# 背景：device/reports/incident-20261219-mobian-rootfs-mistake.md（#950）。
# 2026-12-20 复核：该目录已不存在（`phosh/reports/mobian-phosh-rebuild-r140-20261219.md` §3 起跑前亦已确认）；
# 本脚本保留为幂等兜底，防止半成品再次出现时无入口。
set -euo pipefail

TARGET="/opt/elden/mobian-rootfs-20261219"
DRY_RUN=0
if [ "${1:-}" = "--dry-run" ]; then
  DRY_RUN=1
elif [ -n "${1:-}" ]; then
  echo "用法：sudo bash $0 [--dry-run]" >&2
  exit 2
fi

if [ "$(id -u)" -ne 0 ]; then
  echo "需要 root：sudo bash $0 ${1:-}" >&2
  exit 2
fi

# 路径守卫：只允许这个精确的 2026-12-19 半成品名
case "$TARGET" in
  /opt/elden/mobian-rootfs-20261219) ;;
  *) echo "拒绝：路径守卫失败（$TARGET）" >&2; exit 5 ;;
esac

if [ ! -e "$TARGET" ]; then
  echo "OK: $TARGET 不存在，无需清理（幂等）"
  exit 0
fi

if [ ! -d "$TARGET" ]; then
  echo "拒绝：$TARGET 存在但不是目录，请人工确认" >&2
  exit 3
fi

if findmnt -rno TARGET "$TARGET" >/dev/null 2>&1; then
  echo "拒绝：$TARGET 是挂载点，先卸载再重试" >&2
  exit 4
fi

echo "目标：$TARGET"
du -sh "$TARGET" 2>/dev/null || true

if [ "$DRY_RUN" -eq 1 ]; then
  echo "dry-run：未删除；去掉 --dry-run 实际删除。"
  exit 0
fi

rm -rf -- "$TARGET"
echo "已删除：$TARGET"
