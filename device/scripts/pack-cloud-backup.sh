#!/usr/bin/env bash
# ★ STALE 头注（2026-11-23，D5 批 4 / device/archive/20261219-reports-old/scripts-hardening-4-20261123.md §2）：**保留 + 本头注，不归档**。
#   不归档的理由：device/docs/RESOURCES/README.md:259 把它当作「不可重下大二进制 → 云盘」的**唯一打包器**指针（§3 git 边界口径）。
#   ✅ 设备等价（2026-11-24 修，原审计 §5 批 2 第 9 条）：T1 的单元件不再写死 `device/backup/HA2EXB0E-16+512/`，
#     改为**运行时发现**所有 `device/backup/<SN>-<容量档>/` 目录并逐单元展开（含缺失项照样列出，(缺失) 可见）；
#     新增单元只需把件放进去，无需改脚本。
#
# pack-cloud-backup.sh — 把「本机独有、不可重下」的二进制整理成一个可直接上传云盘的目录
#
# 做法：用【硬链接】把源文件挂进上传目录（同文件系统 ⇒ 几乎不额外占盘）。
# 源都是只读 dump/归档，不会被就地改写 ⇒ 硬链接安全；跨文件系统时自动退化为真实拷贝。
#
# 分层：
#   T1-irreplaceable/            不可再生（设备/单元独有，或本机唯一副本）—— 建议无条件上云
#   T2-optional-redownloadable/  可重下但代价高 / 上游源可能失效 —— 建议一并上云（省重下）
#   明确可重下者（上游 clone / 云包已覆盖的整机镜像 / 可重建产物）不入包，见包内 README。
#
# 用法：
#   device/scripts/pack-cloud-backup.sh [DEST]         # 默认 ~/cloud-backup-y700-elden-<YYYYMMDD>
#   device/scripts/pack-cloud-backup.sh --list [DEST]  # 只列清单，不建目录
set -euo pipefail

ROOT=$(git rev-parse --show-toplevel)
LIST_ONLY=0
if [ "${1:-}" = "--list" ]; then LIST_ONLY=1; shift; fi
DEST=${1:-"$HOME/cloud-backup-y700-elden-$(date +%Y%m%d)"}
DL=${EDL_PACKAGE_DIR:-"$ROOT/device/backup/fw/tb322fc-edl"}
SAMSUNG_MOUNT=${SAMSUNG_MOUNT:-/mnt/Samsung}
L2=${L2_DIR:-"$SAMSUNG_MOUNT/l2"}
MESA_DEFAULT="${MESA_DIR:-$SAMSUNG_MOUNT/mesa-out}"
[ -d "$MESA_DEFAULT" ] || MESA_DEFAULT="$ROOT/device/external/mesa-out"   # 2026-11-02 起归项目内
MESA=${MESA_OUT_DIR:-"$MESA_DEFAULT"}
WBD=${WAYDROID_BUILD_DIR:-"$SAMSUNG_MOUNT/waydroid-build"}

# ---- T1：不可再生 ----
# 每行 = 相对 $ROOT 的路径，或以 / 开头的绝对路径
# ---- 单元目录发现（设备等价：身份 = (SN, hwboardid, 容量)，目录名 = device/backup/<SN>-<容量档>/）----
# 只认「<SN>-<容量档>」形状（必须含 '+'，如 HA2EXB0E-16+512）；其余 device/backup/ 子目录不是单元
UNIT_DIRS=()
for d in "$ROOT"/device/backup/*+*/; do
	[ -d "$d" ] || continue
	_u=${d#"$ROOT"/}; UNIT_DIRS+=("${_u%/}")
done
[ "${#UNIT_DIRS[@]}" -gt 0 ] || echo "[pack] ⚠ 没找到任何 device/backup/<SN>-<容量档>/ 目录 ⇒ 单元独有件不会进清单（换单元？先 ls device/backup/）" >&2
T1_UNIT_FILES=(
	unique        # 设备独有分区（EDL 包不含 ⇒ 刷机不恢复）
	pre-unlock    # 解锁前基线取证（Widevine L1 / by-name / getprop）
	c0-baseline   # Android 侧身份/DRM/传感器/分区基线
	current-259   # 1.5.10.259 现场态（by-name/cmdline/getprop/df）
	stock         # 降级前原厂 b 槽分区
	boot_b-before-vk72-20261009.img
	boot_b-before-vk94-20261011.img
	gpt_main0.bin gpt_backup0.bin gpt_new_main0.bin gpt_new_backup0.bin
	gpt_post-surgery_main0.bin gpt_post-surgery_backup0.bin
	sn.img sn-neko-zuxos.img   # ⚠ 含本机序列号（敏感：只上自己的云盘）
)
T1=()
for _u in "${UNIT_DIRS[@]}"; do
	for _f in "${T1_UNIT_FILES[@]}"; do T1+=("$_u/$_f"); done
done
T1+=(
	"device/backup/gpt"                           # 234 GiB 档 GPT 快照（禁跨容量档复用）
	"device/backup/misc"                          # misc / devinfo / uefivarstore
	"device/backup/sde-gpt-head.bin"
	"device/backup/sde-gpt-tail.bin"
	"device/backup/avf"                           # 从 U1 原厂镜像离线提取（U1 已非 stock ⇒ 删 l2 后不可再取）
	"device/backup/rawdump.img"                   # sda14 日志型 dump
	"device/backup/slot-probe"
	"device/backup/doctor-scripts-wt-20261015"
	"device/backup/kernel-git-repair-2026-10-08/elden-all-refs-1820.bundle"   # 内核现役线唯一备份
	"device/backup/kernel-git-repair-2026-10-10/elden-all-refs-pre-boundary.bundle"
	"Android/scripts/env-pass/backup-20261002/linux17-rootfs-20261002.tar.gz"          # 过环境栈里程碑 rootfs 归档
	"$L2/lp_tool.py"                       # LP v1.2 dump/extract/splice —— 全项目唯一副本
	"$L2/dump-super.sh"
)

# ---- T2：可重下但代价高 / 源可能失效 ----
T2=(
	"device/backup/stock-elden"                   # 原厂 kernel/dtbo/vendor_dlkm/DT/dts（从原厂镜像解出）
	"device/backup/stock-259"                     # 原厂 13 分区备份（云全量包已覆盖，但重取繁琐）
	"device/backup/fw"                            # 固件子集（EDL 包抽取）
	"device/backup/dtbo_a.img"
	"y700四代工具"                          # 厂商工具 + 解锁工具箱（第三方源可能失效；含 sn 模板 ⇒ 敏感）
	"$DL"                                  # EDL 全量包（救砖 programmer/loader，版本敏感）
	"$MESA"                                # Waydroid bionic Mesa 交付包（7 M tar.gz + lib64；外置盘挂载点将清空）
	"$WBD/out/target/product/waydroid_arm64_only/vendor.img"  # C2/C10 固化态构建产物（86 M；可重编 1–3 h）
)

# ---- T3：会话轨迹（本机独有；可单独上传）----
# 注意：.pi/sessions/ 里含**正在写入**的当前会话 jsonl ⇒ 这一层用【真实拷贝】冻结快照
# （不用硬链接，否则被追加时上传目录里的文件会跟着变、sha256 立刻失效）。
T3=(
	".pi/sessions"                         # pi 原生会话轨迹（含 subagent-artifacts）；SESSIONS/ 只有策展快照
)

rel() { case "$1" in /*) printf '%s' "$1";; *) printf '%s' "$ROOT/$1";; esac; }
staged() { case "$1" in /*) printf '%s' "${1#/}";; *) printf '%s' "$1";; esac; }

# $1=src abs  $2=dest abs  $3=hardlink|copy（默认 hardlink）
link_path() {
	[ -e "$1" ] || { echo "  跳过（不存在）: $1"; return 0; }
	mkdir -p "$(dirname "$2")"
	rm -rf "$2"
	if [ "${3:-hardlink}" = copy ]; then
		cp -a "$1" "$2"
	else
		# 跨文件系统时 cp -al 会「先建目录树、再逐个硬链接失败」⇒ 目标目录已半成品，
		# 若不清理就退化为 cp -a，会变成多套一层（<dest>/<basename>/...）。故失败后先 rm。
		cp -al "$1" "$2" 2>/dev/null || { rm -rf "$2"; cp -a "$1" "$2"; }
	fi
}

print_group() { # $1=label  $2..=paths
	local label=$1; shift
	echo "== $label =="
	local p s
	for p in "$@"; do
		s=$(rel "$p")
		if [ -e "$s" ]; then
			printf '  %-8s %s\n' "$(du -sh "$s" 2>/dev/null | cut -f1)" "$p"
		else
			printf '  %-8s %s  (缺失)\n' '-' "$p"
		fi
	done
}

if [ "$LIST_ONLY" = 1 ]; then
	print_group "T1-irreplaceable" "${T1[@]}"
	print_group "T2-optional-redownloadable" "${T2[@]}"
	print_group "T3-sessions" "${T3[@]}"
	exit 0
fi

rm -rf "$DEST"
mkdir -p "$DEST"
for p in "${T1[@]}"; do link_path "$(rel "$p")" "$DEST/T1-irreplaceable/$(staged "$p")"; done
for p in "${T2[@]}"; do link_path "$(rel "$p")" "$DEST/T2-optional-redownloadable/$(staged "$p")"; done
for p in "${T3[@]}"; do link_path "$(rel "$p")" "$DEST/T3-sessions/$(staged "$p")" copy; done

cat > "$DEST/README.md" <<'README_EOF'
# y700-elden — 云盘备份包（本机独有 / 不可重下的二进制）

上传方式：把整个目录（或它的 tar）丢到自己的云盘即可。`T1`/`T2` 两层同文件系统项是【硬链接】
（与仓库内源文件共享数据块 ⇒ 上传读内容、不额外占盘）；**跨文件系统项**（`mnt/`、`home/` 下的
外置盘与下载目录）与 `T3-sessions/` 是**真实拷贝**（冻结快照 / 跨盘无法链接）。

## 分层

| 层 | 内容 | 处置建议 |
|---|---|---|
| `T1-irreplaceable/` | 设备/单元独有（分区 dump、GPT、misc、解锁前取证），以及本机唯一副本（内核 bundle、AVF 提取物、rootfs 归档、现场 boot 镜像） | **无条件上云**：本机之外没有任何副本，坏了就没了 |
| `T2-optional-redownloadable/` | 可重下但代价高 / 源可能失效（原厂厂商资产、EDL 全量包、厂商工具） | 建议一并上云，省将来重下与找源的时间 |
| `T3-sessions/` | pi 原生会话轨迹 `.pi/sessions/`（本机独有；含 subagent 工件） | 可选但建议：这是「怎么走到今天的」全文，`SESSIONS/` 只存策展快照。**注意**：本层是**真实拷贝**（非硬链接），因会话文件在写入中 |

## 校验

`MANIFEST.sha256` 是包内每个文件的 SHA256（相对路径）。校验：

    cd <本目录> && sha256sum -c MANIFEST.sha256

## 不在包内（明确可重下 / 已另有副本）

- `geekidos-linux/` `stock-src/` `Y700-elden-linux/` `edk2-*` `mu_wide_platforms/` `uefi-firmware-backup/`
  —— 上游/自有 fork，可重下（见 `device/docs/RESOURCES/README.md` §1）。
- `/mnt/Samsung/l2/{super,system_a,system_a.pristine}.img`（47 G）
  —— 云盘**全量线刷包**已覆盖；真要删前另议。
- `/mnt/Samsung/waydroid-build/`（530 G AOSP 树）—— 可 `repo init+sync` 重下；
  其**本地提交**已在两个 USTC 仓（见 RESOURCES §3），**树外本地件**在 `waydroid/reference/waydroid-buildtree/`（已入库）。
- `/mnt/Samsung/ccache`（166 M）、`fiotest`（4.1 G）—— 缓存/临时文件，可重建可删。
- `device/out/` `kernel/cache/build/` `bootslot-b*/` `device/logs/` `pkgs*/`
  —— 可由 `patches/` + `scripts/` 重建。

## ⚠ 敏感

`T1-irreplaceable/backup/<SN>-<容量档>/sn.img`、`sn-neko-zuxos.img`（逐单元），以及
`y700四代工具/` 内含的解锁模板文件含**本机序列号**。只放自己的私有云盘，别公开分享。
README_EOF

echo "[pack] 计算 SHA256 中（$(du -sh "$DEST" 2>/dev/null | cut -f1)）..."
( cd "$DEST" && find . -type f ! -name MANIFEST.sha256 -print0 | LC_ALL=C sort -z \
    | xargs -0 sha256sum ) > "$DEST/MANIFEST.sha256"

echo "[pack] 完成: $DEST"
echo "  包内文件 $(find "$DEST" -type f ! -name MANIFEST.sha256 | wc -l) 个"
echo "  逻辑体积 $(du -sh --apparent-size "$DEST" | cut -f1) / 实占 $(du -sh "$DEST" | cut -f1)"
