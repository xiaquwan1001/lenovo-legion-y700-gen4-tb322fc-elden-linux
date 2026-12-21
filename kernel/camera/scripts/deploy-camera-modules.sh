#!/bin/bash
# 收口指针（script-redundancy-audit S15 + B13 §2，2026-11-17）：设备侧模块 tar 的**传输/备份/解包/depmod/读回校验**
#       = kernel/build/scripts/deploy-modules.sh --bundle（唯一实现）；本脚本只剩「ABI 门 + loader 安装 + 依赖序加载 + 取证」。

# deploy-camera-modules.sh — deploy the mainline camera stack to a RUNNING
# device WITHOUT flashing boot and WITHOUT rebooting (fallback path).
#
# Preferred path is the zero-write boot image (camera modules baked into the
# ramdisk, auto-loaded by /init at cold boot):
#     fastboot boot device/out/boot-elden-vk49.img        # persistent root + camera
#     fastboot boot device/out/boot-elden-vk49-ram.img    # pure RAM + camera
# Use this script when the device is already running an older boot image and
# you want the camera stack without re-booting it.
#
# It installs device/out/camera-modules-<KV>.tar.gz (same build as the running kernel)
# into /lib/modules/<KV>/ and calls kernel/camera/scripts/camera-modules-load.sh, which runs
# depmod and modprobes the stack in dependency order.
#
# usage:
#   bash kernel/camera/scripts/deploy-camera-modules.sh              # copy + depmod + load + evidence
#   ONLY_COPY=1 bash kernel/camera/scripts/deploy-camera-modules.sh  # copy/unpack only
#
# Device discipline: this writes to the rootfs; coordinate before running.
set -euo pipefail
export PATH="$HOME/bin:$PATH"
ROOT=${ROOT:-$HOME/y700-elden}
DEV=${DEV:-root@192.168.7.1}
# 2026-11-18 审计 R4 P1-11：无 BatchMode ⇒ 首次连接会停在 host-key/密码提示把脚本挂死；
# 无超时 ⇒ 设备没网时永久等。统一到带 BatchMode + timeout -k 的封装。
SSHOPTS=(-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
         -o ConnectTimeout=6 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o LogLevel=ERROR)
STMO=${STMO:-300}
SSH="timeout -k 5 $STMO ssh"
SCP="timeout -k 5 $STMO scp"

# KV: prefer the on-disk marker, else ask the tree.  Must equal `uname -r`.
KV=$(grep -m1 '' "$ROOT/kernel/camera/patches/camera-kver" 2>/dev/null || true)
[ -n "$KV" ] || KV=$(cd "$ROOT/kernel/linux" && make -s ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- kernelrelease 2>/dev/null)
BUNDLE="$ROOT/device/out/camera-modules-$KV.tar.gz"
[ -f "$BUNDLE" ] || { echo "missing bundle: $BUNDLE (run kernel/camera/scripts/package-camera-modules.sh)"; exit 1; }

echo "KV=$KV"
echo "bundle=$BUNDLE ($(du -h "$BUNDLE" | cut -f1))"

# Guard: the module vermagic must match the *running* kernel, not just the tree.
RUNKV=$($SSH "${SSHOPTS[@]}" "$DEV" 'uname -r' 2>/dev/null || true)
if [ -n "$RUNKV" ] && [ "$RUNKV" != "$KV" ]; then
	echo "REFUSING: device runs $RUNKV but bundle is for $KV (rebuild the bundle for the running kernel)" >&2
	exit 1
fi

# Guard (ABI): vermagic 只比 UTS 字符串，拦不住 struct 布局漂移（PITFALLS #367：
# CONFIG_SUSPEND 差异 → struct device.of_node 偏移 624 vs 680 → fastrpc 读成 NULL →
# rpmsg 死循环 + `/dev/fastrpc-*` 全缺 + SSC 传感器全废）。这里比对模块构建树的
# .config 与现役 SSOT 参考 config 的 27 项 ABI 敏感项，不一致就拒绝部署。
CAMD_TREE=${CAMD_TREE:-$ROOT/$(sed -n 's/^\(build\/[^ #]*\).*/\1/p' "$ROOT/kernel/general/patches/current-tree" 2>/dev/null | head -1)}
# fail-closed：找不到构建树的 .config 时**不能**静默跳过 ABI 门（PITFALLS #367 就是这么漏的）
if [ ! -f "$CAMD_TREE/.config" ]; then
	if [ "${SKIP_ABI_ASSERT:-0}" = 1 ]; then
		echo "WARN ABI gate 跳过（SKIP_ABI_ASSERT=1）：找不到 $CAMD_TREE/.config" >&2
	else
		echo "REFUSING: 找不到模块构建树 config（$CAMD_TREE/.config）；" >&2
		echo "  设 CAMD_TREE=<tree> 指到含 .config 的树，或显式 SKIP_ABI_ASSERT=1 跳过（PITFALLS #367）" >&2
		exit 1
	fi
fi
if [ -f "$CAMD_TREE/.config" ]; then
	echo "== 0) ABI gate (tree=$CAMD_TREE) =="
	bash "$ROOT/kernel/build/scripts/check-abi-config.sh" "$CAMD_TREE/.config" || {
		echo "REFUSING: 模块构建树与 SSOT 参考 config 的 ABI 敏感项不一致（见上）；修好或显式 SKIP_ABI_ASSERT=1 绕过" >&2
		exit 1
	}
else
	echo "WARN: 找不到 $CAMD_TREE/.config，跳过 ABI 门禁（用 CAMD_TREE=<树目录> 指定）" >&2
fi

echo "== 1) transfer（thin wrapper：实现全在 kernel/build/scripts/deploy-modules.sh --bundle）=="
bash "$ROOT/kernel/build/scripts/deploy-modules.sh" --bundle "$BUNDLE" --uts "$KV" --target "$DEV"

echo "== 2) install loader =="
$SCP "${SSHOPTS[@]}" "$ROOT/kernel/camera/scripts/camera-modules-load.sh" "$DEV:/usr/local/sbin/camera-modules-load.sh"
$SSH "${SSHOPTS[@]}" "$DEV" "chmod 755 /usr/local/sbin/camera-modules-load.sh"

[ "${ONLY_COPY:-0}" = "1" ] && { echo "ONLY_COPY=1 → not loading"; exit 0; }

echo "== 3) load (depmod + modprobe dependency order) =="
$SSH "${SSHOPTS[@]}" "$DEV" "/usr/local/sbin/camera-modules-load.sh"

echo "== 4) evidence =="
$SSH "${SSHOPTS[@]}" "$DEV" 'echo "### i2c devices"; ls /sys/bus/i2c/devices/ | sort;
echo "### v4l/media"; ls -l /dev/video* /dev/media* /dev/v4l-subdev* 2>/dev/null;
echo "### media-ctl"; media-ctl -p 2>&1 | head -80;
echo "### v4l2-ctl"; v4l2-ctl --list-devices 2>&1 | head -30;
echo "### dmesg cam"; dmesg | grep -iE "camss|csiphy|cci|s5k|gc08|gt9764|wl2868|titan|dependency cycle" | tail -50'
