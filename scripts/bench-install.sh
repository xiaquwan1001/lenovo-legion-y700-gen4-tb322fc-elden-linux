#!/bin/sh
# bench-install.sh — 设备侧：安装可选基准工具（需要网络）
#
# ✅ 2026-12-15 r104（lane D 落实 lane C 2026-11-29 审计）：Alpine `apk` 期已改为 Debian apt
#   （现役 Debian 13 trixie 根，`apt-get` 自守卫；vkmark/glmark2 自编或换源，不上默认安装面）。
#
# 安装 Debian 源里有的：sysbench stress-ng fio p7zip-full iperf3
# 注意：glmark2 / vkcube / tinymembench 见 rootfs 自带 es2gears_wayland / vulkan-tools。
#
# 用法（设备上 root）： sh bench-install.sh
set -eu
command -v apt-get >/dev/null 2>&1 || { echo "not Debian (no apt-get)" >&2; exit 1; }
apt-get update
apt-get install -y sysbench stress-ng fio p7zip-full iperf3
echo "[bench-install] done; now run: sh bench-run.sh"
