#!/bin/bash
# deploy-v4l2loopback.sh — 为**当前在机内核**（读设备 uname -r）构建并部署 v4l2loopback
#
# 为什么需要脚本（PITFALLS #440）：容器相机要 `/dev/video100`，而
#   ① 模块必须**按目标 UTS 逐字匹配 vermagic**（否则设备拒载，且报错只说 invalid module format）；
#   ② 默认 `max_buffers=2`、且写端 gst 只申请 3 个 ⇒ Android external HAL 要 4 个会失败，
#      所以 `kernel/camera/patches/extmod/0001-v4l2loopback-min-4-buffers.patch` 必须打上。
#
# 用法：
#   bash kernel/camera/scripts/deploy-v4l2loopback.sh                 # 默认 TARGET=root@192.168.7.1
#   KSRC=kernel/cache/build/daily bash kernel/camera/scripts/deploy-v4l2loopback.sh # 指定内核源码树
#   SKIP_BUILD=1 bash kernel/camera/scripts/deploy-v4l2loopback.sh    # 只重装 device/out/ 里已有产物
#
# 回退：设备上删 `/lib/modules/<UTS>/extra/v4l2loopback.ko` + `depmod -a`，或 `modprobe -r v4l2loopback`。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
TARGET=${TARGET:-root@192.168.7.1}
SSH_OPTS=${SSH_OPTS:--o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null}
KSRC=${KSRC:-$ROOT/kernel/cache/build/daily}
SRC=$ROOT/kernel/cache/build/extmod/v4l2loopback
PATCH=$ROOT/kernel/camera/patches/extmod/0001-v4l2loopback-min-4-buffers.patch
PATCH2=$ROOT/kernel/camera/patches/extmod/0002-v4l2loopback-mjpeg-sizeimage-2bytes.patch
SKIP_BUILD=${SKIP_BUILD:-0}
# 交叉工具链/ARCH 口径统一由 device/scripts/env-build.sh 提供（ccache aarch64-linux-gnu-）；
# 本脚本预留的 CROSS 覆盖位因此撤掉（env-build 会无条件重设 CROSS_COMPILE）。

say() { printf '[v4l2loopback] %s\n' "$*"; }
# shellcheck disable=SC2086
rsh() { ssh $SSH_OPTS "$TARGET" "$@"; }

UTS=$(rsh 'uname -r' | tr -d '\r')
[ -n "$UTS" ] || { say "取不到设备 UTS"; exit 1; }
say "设备 UTS = $UTS"

OUT=$ROOT/device/out/extmod-$(printf '%s' "$UTS" | sed 's/.*-debug-//; s/[-+].*//')
mkdir -p "$OUT"

if [ "$SKIP_BUILD" = 0 ]; then
	[ -d "$SRC" ] || { say "缺源码树 $SRC（先 git clone v4l2loopback 到 kernel/cache/build/extmod/）"; exit 1; }
	if [ -f "$PATCH" ] && ! grep -q "req_count < 4" "$SRC/v4l2loopback.c"; then
		say "打补丁：$(basename "$PATCH")"
		patch -d "$SRC" -p1 < "$PATCH" || { say "打补丁失败"; exit 1; }
	fi
	# 0002：MJPEG/JPEG 的 depth 32 -> 16。压缩格式的 sizeimage = w*h*depth/8，
	# 32 给出 w*h*4，Android external camera HAL 用 kMaxBytesPerPixel=2 做上限
	# （ExternalCameraDeviceSession.cpp），超了直接 -EINVAL ⇒ configureStreams 失败。
	if [ -f "$PATCH2" ] && ! grep -q "depth = 16," "$SRC/v4l2loopback_formats.h"; then
		say "打补丁：$(basename "$PATCH2")"
		patch -d "$SRC" -p1 < "$PATCH2" || { say "打补丁失败"; exit 1; }
	fi
	# vermagic 逐字匹配：临时把生成文件改成目标 UTS，编完立刻恢复（见 kernel/camera/archive/20261219-reports-old/v4l2loopback-build-20261026.md）
	RELF=$KSRC/include/config/kernel.release
	UTSH=$KSRC/include/generated/utsrelease.h
	# 2026-11-18 审计 R4：① 备份名带 $$（旧版固定 /tmp/.v4l2-*.bak：并发两次或上次
	# 被中断后再跑，会把「已改成设备 UTS 的副本」当原件备份 ⇒ 构建树 UTS 永久写错）；
	# ② 加 EXIT/INT/TERM trap（旧版只在 make 返回时恢复，Ctrl-C/kill 就永久留下错的
	# utsrelease.h，之后每次内核构建都产错 vermagic，且看不出来）。
	RELBK=/tmp/.v4l2-rel.bak.$$
	UTSBK=/tmp/.v4l2-uts.bak.$$
	cp "$RELF" "$RELBK" && cp "$UTSH" "$UTSBK"
	trap 'cp -f "$RELBK" "$RELF" 2>/dev/null; cp -f "$UTSBK" "$UTSH" 2>/dev/null; rm -f "$RELBK" "$UTSBK"' EXIT INT TERM
	printf '%s\n' "$UTS" > "$RELF"
	printf '#define UTS_RELEASE "%s"\n' "$UTS" > "$UTSH"
	say "编译（KDIR=$KSRC）"
	# 走 kbuild()（不是裸 make）：这是**在机内核**的 out-of-tree 模块编译，与内核构建抢同一批
	# CPU，必须同一套槽位口径（旧版裸 `-j` 写死 26，与硬规则 17 冲突）。vermagic 由上面临时改 UTS
	# 生成文件保证，kbuild 只接管 -j（= build-slot 授予值）与 ARCH/CROSS_COMPILE/ccache 口径。
	KDIR=$KSRC
	export KDIR
	# shellcheck disable=SC1091
	. "$ROOT/device/scripts/env-build.sh"
	kbuild M="$SRC" LD=ld.lld modules \
		> /tmp/v4l2-build.log 2>&1 || { say "编译失败，见 /tmp/v4l2-build.log"; exit 1; }
	cp -f "$RELBK" "$RELF"; cp -f "$UTSBK" "$UTSH"
	cp "$SRC/v4l2loopback.ko" "$OUT/v4l2loopback.ko"
	got=$(modinfo "$OUT/v4l2loopback.ko" | awk '/^vermagic/{print $2}')
	[ "$got" = "$UTS" ] || { say "vermagic 不匹配：$got ≠ $UTS"; exit 1; }
	say "vermagic OK"
else
	say "SKIP_BUILD=1，用 $OUT/v4l2loopback.ko"
fi

say "部署 → /lib/modules/$UTS/extra/ 并加载（max_buffers=8）"
rsh "mkdir -p /lib/modules/$UTS/extra"
# shellcheck disable=SC2086
timeout -k 5 300 scp -q $SSH_OPTS "$OUT/v4l2loopback.ko" "$TARGET:/lib/modules/$UTS/extra/"
rsh 'depmod -a
	# ⚠ 若模块仍被占用（生产者 gst / 容器 camera HAL 开着设备），`modprobe -r` 会失败，
	# 而 `modprobe` 随后是 no-op ⇒ 你以为换了新模块，实际还在跑旧代码（2026-10-27 实测踩过）。
	if lsmod | grep -q "^v4l2loopback"; then
		modprobe -r v4l2loopback 2>/dev/null || {
			echo "FAIL: v4l2loopback 仍在使用（先 pkill gst-launch / 停容器相机），未换模块" >&2
			lsmod | grep -E "^v4l2loopback|camera" >&2
			exit 3
		}
	fi
	modprobe v4l2loopback exclusive_caps=1 video_nr=100 max_buffers=8 && \
	ls -l /dev/video100 && cat /sys/module/v4l2loopback/parameters/max_buffers' \
	|| { say "部署/加载失败（换模块或 modprobe 失败，见上面设备侧输出）；未回退" ; exit 3; }
say "done（相机生产者：bash kernel/camera/scripts/cam-loopback.sh start front 1280x720 30）"
