#!/bin/bash
# env-build.sh — shared host build environment for the elden kernel tree.
#
# Source it (do not execute):
#     . "$(dirname "$0")/../../device/scripts/env-build.sh"    # or: . device/scripts/env-build.sh
#
# Why: every build script used to set CROSS_COMPILE by hand, so ccache (installed
# but unused, 0 GiB cache) never ran.  Sourcing this file routes all aarch64
# compiles through ccache, giving a warm cache across config churn and clean
# builds.  Override any variable by exporting it before sourcing.

export PATH="$HOME/bin:$PATH"

# 仓库根（不依赖调用方传入的 ROOT：各主题脚本的 ROOT 可能指向各自主题）
_ENV_BUILD_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
_ENV_REPO=$(cd "$_ENV_BUILD_DIR/../.." && pwd)
: "${ROOT:=$_ENV_REPO}"
: "${ARCH:=arm64}"
: "${CCACHE_DIR:=$HOME/.cache/ccache-elden}"
: "${CCACHE_MAXSIZE:=60G}"   # 2026-11-26 实测：20 G 上限被吃满（99.94%）、累计 431 次 cleanup、
#                     命中率仅 23.7% ⇒ 容量不足在自我驱逐。60 G 的依据 = 现占用 19 G + 一次全量
#                     7.3/7.4 树对象约 15–20 G（本机 / 203 G 空闲）。调小请先看 `ccache -s` 的 Cleanups。

# Reproducibility metadata baked into `uname -v`.
: "${KBUILD_BUILD_USER:=elden}"
: "${KBUILD_BUILD_HOST:=y700}"

if command -v ccache >/dev/null 2>&1; then
	export CCACHE_DIR
	mkdir -p "$CCACHE_DIR" 2>/dev/null || true
	ccache -M "$CCACHE_MAXSIZE" >/dev/null 2>&1 || true
	export CROSS_COMPILE="ccache aarch64-linux-gnu-"
	export CC="ccache aarch64-linux-gnu-gcc"
	export HOSTCC="ccache gcc"
else
	echo "[env] WARNING: ccache not found — building without cache" >&2
	export CROSS_COMPILE="aarch64-linux-gnu-"
fi
export ARCH KBUILD_BUILD_USER KBUILD_BUILD_HOST

# Kernel tree to build.  Resolution order:
#   1. KDIR=... (explicit override, e.g. KDIR=kernel/cache/build/daily or an experiment worktree)
#   2. $ROOT/kernel/general/patches/current-tree  (一行指针 = 日常线树；2026-10-27 起）
#   3. $ROOT/kernel/linux                 （历史：GEEKiDoS v7.2-elden 血统符号链接）
# 为什么要有第 2 条：日常线载荷是 7.3-rc7（历史树 kernel/cache/build/daily；现役见 current-tree），而 `linux` 符号链接停在
# 7.2 血统且无 .config —— 裸跑 iterate/mod-loop/build-kernel 会静默编错树。
if [ -z "${KDIR:-}" ]; then
	if [ -r "$_ENV_REPO/kernel/general/patches/current-tree" ]; then
		_t=$(sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$_ENV_REPO/kernel/general/patches/current-tree" | grep -v '^$' | head -1)
		[ -n "$_t" ] && KDIR="$_ENV_REPO/$_t"
	fi
	: "${KDIR:=$_ENV_REPO/kernel/linux}"
fi
# 相对路径按仓库根解析（文档里的写法是 KDIR=kernel/cache/build/daily），随后统一成绝对路径，
# 否则调用方一旦 cd 到别处 $KDIR 就失效。
case "$KDIR" in /*) ;; *) KDIR="$_ENV_REPO/$KDIR" ;; esac
export KDIR
[ -d "$KDIR" ] || echo "[env] WARNING: KDIR 不存在: $KDIR（用 KDIR=<tree> 覆盖）" >&2
[ -f "$KDIR/.config" ] || echo "[env] WARNING: $KDIR/.config 不存在（先 make defconfig，或用 KDIR=<tree>）" >&2

# Per-build uname label (e.g. LOCALVERSION=-vk50).  Export it and every ring —
# kernel/dtb builds, kexec fingerprint, and mod-loop's vermagic check — stays
# consistent, because they all go through kbuild().  Without this, a
# LOCALVERSION-tagged kernel makes mod-loop refuse its own modules.
: "${LOCALVERSION:=}"

# ---------------------------------------------------------------------------
# CPU 资源槽（全局硬规则 17）：不管 `-j26`，一律先问 build-slot。
#
# 为什么放在这里：本仓所有内核编译都走 kbuild()（build-kernel / iterate / mod-loop /
# 打包脚本），所以这是**唯一**改一处就覆盖全部内核构建的落点。此前只有 2 个脚本接入
# build-slot、其余裸 `make -j$(nproc)` ⇒ 「多 agent 同时编，合计 52 线程踩满」靠 L0 现场记账。
#
# 口径：
#   * 默认取槽（`--jobs ${JOBS:-nproc}`、`--pid $$` 让槽位随进程死亡自动回收）；
#     拿到的并行度**可能小于申请值**，此时用拿到的值编（这正是协调的意义）。
#   * `ELDEN_NO_SLOT=1` 跳过（A/B 测量、或明确要复现旧行为时用；不属于日常路径）。
#   * `BUILD_SLOT_OWNER=<项目:任务>` 覆盖公示名；默认 `y700-elden:kbuild-<脚本名>`。
#   * 拿不到槽（脚本缺失/预算为 0）时**不静默提速**：打印一行警告后按原 `-j` 编，
#     因为「编不了」比「编了但踩满全机」更糟；要严格模式用 ELDEN_SLOT_STRICT=1。
kbuild() {
	local jobs=${JOBS:-$(nproc)} granted rc=0
	local owner=${BUILD_SLOT_OWNER:-y700-elden:kbuild-$(basename "${0%.sh}")}
	local receipt slot_id='' took=0
	if [ "${ELDEN_NO_SLOT:-0}" != 1 ]; then
		# host-budget 的 --quiet 不输出授予值。取完整回执，只解析固定前缀；
		# 兼容只返回数字的旧入口。拿到 ID 后只释放本次租约。
		if command -v build-slot >/dev/null 2>&1 &&
			receipt=$(build-slot take "$owner" --jobs "$jobs" --pid $$ 2>/dev/null); then
			if [[ $receipt =~ ^TAKE[[:space:]]id=([a-zA-Z0-9._-]+)[[:space:]]-j([1-9][0-9]*)[[:space:]]owner= ]]; then
				slot_id=${BASH_REMATCH[1]}
				granted=${BASH_REMATCH[2]}
			elif [[ $receipt =~ ^[1-9][0-9]*$ ]]; then
				granted=$receipt
			else
				echo "[env] ERROR: build-slot take 成功但授予值不可核，停止构建（owner=$owner pid=$$）" >&2
				return 1
			fi
			took=1
			[ "$granted" != "$jobs" ] && echo "[env] build-slot: 申请 -j$jobs，实得 -j$granted（他人在用，口径见硬规则 17）" >&2
			jobs=$granted
		else
			if [ "${ELDEN_SLOT_STRICT:-0}" = 1 ]; then
				echo "[env] ERROR: build-slot 未取到槽位（ELDEN_SLOT_STRICT=1 要求先释放/等待）" >&2
				return 1
			fi
			echo "[env] WARNING: build-slot 未取到槽位，按 -j$jobs 直接编（未公示；建议先 build-slot avail）" >&2
		fi
	fi
	make -C "$KDIR" -j"$jobs" ${LOCALVERSION:+LOCALVERSION=$LOCALVERSION} "$@" || rc=$?
	if [ -n "$slot_id" ]; then
		build-slot drop "$slot_id" >/dev/null 2>&1 || echo "[env] WARNING: build-slot drop $slot_id 失败" >&2
	elif [ "$took" = 1 ]; then
		build-slot drop --owner "$owner" >/dev/null 2>&1 || true
	fi
	return $rc
}
