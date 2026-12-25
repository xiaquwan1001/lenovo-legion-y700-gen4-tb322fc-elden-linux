#!/bin/bash
# build.sh — 生成 elden-firmware_<ver>_all.deb（本机专属固件包，供 Debian/Mobian 根使用）
#
# 为什么要有这个包（不是"顺手打个 tar"）：
#   1. Debian 的 firmware-qcom-soc **没有 sm8750 目录** ⇒ 换发行版后 ADSP/CDSP/GPU/WiFi/BT/触屏/
#      触觉/功放/tplg 全部没固件，表现为"驱动 probe 失败"而不是"缺文件"（最难归因的一类）。
#   2. 固件的**路径**是 DT `firmware-name` 的契约；名字错一个字符，驱动只报 -ENOENT。
#      所以本脚本把「DTS 声明的固件名」当**门禁**：缺一个就 FAIL，不出包。
#   3. 音频 tplg（`qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin`，自编 16 860 B）只能靠本包分发。
#
# 用法：
#   bash build.sh --check                 # 只做 DTS↔源树 一致性检查（默认源 = 设备 /lib/firmware）
#   bash build.sh --check-fw-only         # 只跑 A2 固件门禁（required-firmware.tsv ∪ MODULE_FIRMWARE）
#   bash build.sh --stage                 # 从源树取文件到 out/debian/firmware-root/
#   bash build.sh --deb                   # 打 deb（隐含 --stage）
#   bash build.sh --all                   # check + stage + deb + 包内复核
#   SRC=/path/to/firmware bash build.sh --check          # 用本地目录当源（离线）
#   DEV=root@192.168.7.1 bash build.sh --all             # 换设备
#   bash build.sh --check --dts-only                     # 只检查 DT 列表（不查文件）
#   KDIR=/path/to/kernel-tree bash build.sh --check-fw-only
#     A2 的内核树解析顺序：显式 KDIR= → build/daily → 仓库内最新 build/*/.config 树（按 mtime）
#     → 都没有则打 SKIP A2（未找到内核树），MODULE_FIRMWARE 一段跳过、清单一段照查。
#
# 判据（--all 全过才 rc=0）：
#   A 每条 DT firmware-name 在包里都有（.mdt 需带 .bNN 分段；允许 .zst 压缩变体）
#   B 包里没有 *.bak / *.tmp
#   C dpkg-deb -c 的条目数 = 暂存文件数；`dpkg-deb -I` 的 Package/Architecture 正确
#   D 解包到临时目录后再跑一遍 A（防止"文件在暂存树里但没进包"）
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../../.." && pwd)
ROOT=$REPO/device
OUT=${OUT:-$ROOT/out/debian}
STAGE=${STAGE:-$OUT/firmware-root}
DEV=${DEV:-root@192.168.7.1}
SRC=${SRC:-}                       # 留空 = 用设备
VERSION=${VERSION:-1.0~$(date -u +%Y%m%d)}
PKG=elden-firmware
DTS="$REPO/build/vk151/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts"
DTSI="$REPO/build/vk151/arch/arm64/boot/dts/qcom/sm8750.dtsi"
DTS_ONLY=0
REQUIRED_FW_TSV="$HERE/required-firmware.tsv"   # 本机固件能力集合 SSOT（清单格式见文件头注释）
A2_STATUS=ok                                     # ok | skip（skip 不计为通过，也不 FAIL）
KDIR_RESOLVED=""

say() { printf '%s\n' "$*"; }
die() { printf 'FAIL  %s\n' "$*" >&2; exit 1; }

for a in "$@"; do case "$a" in
	--check) MODE=check ;;
	--dts-only) DTS_ONLY=1 ;;
	--stage) MODE=stage ;;
	--deb) MODE=deb ;;
	--all) MODE=all ;;
	--check-fw-only) MODE=fwonly ;;
	-h|--help) sed -n '2,36p' "$0"; exit 0 ;;
	*) die "未知参数 $a" ;;
esac; done
MODE=${MODE:-check}

# ---------- 源树访问抽象：设备 or 本地目录 ----------
src_find() { # 全部文件清单（相对 /lib/firmware 根）。只跑一次，后续在本地过滤。
	# 注意两件事：
	#   1. 不要把 find 的 -path 表达式拼进 ssh 命令 —— 远端 shell 会先展开通配符，
	#      出现 "paths must precede expression"。清单很小（本机 120 个），本地过滤更安全。
	#   2. **必须 ssh -n**：本函数会在 `while read … < paths.txt` 循环里被调用，
	#      不带 -n 的 ssh 会吞掉循环的 stdin ⇒ 只处理 paths.txt 的第一行（2026-10-26 实测：
	#      包里只剩 qcom/sm8750，ath12k/awinic/qca 静默缺失）。
	{
		if [ -n "$SRC" ]; then
			( cd "$SRC" && find . -mindepth 1 -type f ) | sed 's|^\./||'
		else
			ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 -n "$DEV" \
				"cd /lib/firmware && find . -mindepth 1 -type f" | sed 's|^\./||'
		fi
		# 源树里没有、但驱动会 request 的文件（见 local-extras.tsv）
		if [ -f "$HERE/local-extras.tsv" ]; then
			awk -F'\t' '$1 !~ /^#/ && $1 != "" {print $1}' "$HERE/local-extras.tsv"
		fi
	}
}
SRC_LIST_CACHE=""
src_list() { # 缓存版 src_find
	if [ -z "$SRC_LIST_CACHE" ]; then
		SRC_LIST_CACHE=$(mktemp); src_find > "$SRC_LIST_CACHE"
		trap 'rm -f "$SRC_LIST_CACHE"' EXIT
	fi
	cat "$SRC_LIST_CACHE"
}
src_fetch() { # $1 = 文件清单（相对路径，每行一个）；$2 = 目标目录；$3 = 源根前缀（默认 /lib/firmware）
	# 用 rsync --files-from 而不是 `tar -T -`：设备是 Alpine，busybox tar 对
	# `--files-from=-` 支持不完整（2026-10-26 实测：远端传输静默漏掉 ath12k/awinic/qca）。
	local list=$1 dst=$2 sub=${3:-/lib/firmware}
	mkdir -p "$dst"
	# local-extras 的行不能进 rsync 的 --files-from（源树里没有它们），先剔出来。
	local list2; list2=$(mktemp)
	if [ -f "$HERE/local-extras.tsv" ]; then
		local extras; extras=$(awk -F'\t' '$1 !~ /^#/ && $1 != "" {print $1}' "$HERE/local-extras.tsv")
		: > "$list2"
		while IFS= read -r f; do
			[ -n "$f" ] || continue
			printf '%s\n' "$extras" | grep -qxF "$f" || printf '%s\n' "$f" >> "$list2"
		done < "$list"
		if [ -s "$list2" ]; then
			if [ -n "$SRC" ]; then
				rsync -a --files-from="$list2" "$SRC/" "$dst/" || die "rsync(本地) 失败"
			else
				rsync -a --files-from="$list2" -e 'ssh -o StrictHostKeyChecking=no' \
					"$DEV:$sub/" "$dst/" || die "rsync(设备) 失败"
			fi
		fi
		# 再放仓库内副本
		while IFS=$'\t' read -r fw repo _why; do
			case "${fw:-}" in ''|\#*) continue ;; esac
			[ -f "$ROOT/$repo" ] || die "local-extras 缺源文件: $repo（$fw）"
			mkdir -p "$dst/$(dirname "$fw")"
			cp -f "$ROOT/$repo" "$dst/$fw" || die "复制 $repo → $fw 失败"
		done < "$HERE/local-extras.tsv"
		rm -f "$list2"
		return 0
	fi
	rm -f "$list2"
	if [ -n "$SRC" ]; then
		rsync -a --files-from="$list" "$SRC/" "$dst/" || die "rsync(本地) 失败"
	else
		rsync -a --files-from="$list" -e 'ssh -o StrictHostKeyChecking=no' \
			"$DEV:$sub/" "$dst/" || die "rsync(设备) 失败"
	fi
}

# ---------- 第二内容树：/usr/share/qcom（传感器 DSP 文件，hexagonrpcd -R 的根）----------
# 为什么单列：它不在 /lib/firmware，且路径契约是 hexagonrpcd 的 -R（不是 DT firmware-name）。
# 缺失后果：iio-sensor-proxy 在 Debian 上拿不到任何传感器（本机 /sys/bus/iio 恒空）。
QCOM_SUB=/usr/share/qcom
qcom_stage() { # $1 = 暂存树根
	local stage=$1 list; list=$(mktemp)
	while read -r p; do
		case "$p" in ''|\#*) continue ;; esac
		case "$p" in
			*/) ( cd "$QCOM_SUB" 2>/dev/null && find "${p%/}" -type f 2>/dev/null ) \
				|| ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 -n "$DEV" \
					"cd $QCOM_SUB && find ${p%/} -type f" 2>/dev/null ;;
			*)  : ;;
		esac
	done < "$HERE/paths-qcom.txt" | sed 's|^\./||' | grep -vE '\.(bak|tmp)$' | sort -u > "$list"
	[ -s "$list" ] || die "paths-qcom.txt 在源树上匹配到 0 个文件（传感器 DSP 文件缺失？）"
	say "  [qcom] 匹配 $(wc -l < "$list") 个文件"
	src_fetch "$list" "$stage$QCOM_SUB" "$QCOM_SUB"
	# 门禁 A'：传感器链的三个必备项（sensors/sns_reg.conf / sensors/config/ / sensors/registry/）
	# 注意层级：`-R` 根 = `.../TB322FC`，DSP 请求带 `sensors/` 前缀 ⇒ 文件在 `.../TB322FC/sensors/` 下
	# （设备实测：ls /usr/share/qcom/sm8750/LENOVO/TB322FC/sensors → sns_reg.conf + config/ + registry/）
	local miss=0 sens=sm8750/LENOVO/TB322FC/sensors
	for must in $sens/sns_reg.conf; do
		[ -f "$stage$QCOM_SUB/$must" ] || { say "  MISS(qcom) $must"; miss=$((miss+1)); }
	done
	for must in config registry; do
		if [ "$must" = registry ]; then
			# 设备侧 registry/ 是**空目录**（实测 2026-10-26：find → 1 = 只有目录本身），
			# 而 rsync --files-from 不会带空目录 ⇒ 显式落下目录本身，保持与设备布局一致
			# （DSP/sensorspd 可能往里写；`-R` 根下的相对路径不能凭空少一层）。
			mkdir -p "$stage$QCOM_SUB/$sens/registry"
		else
			compgen -G "$stage$QCOM_SUB/$sens/$must/*" >/dev/null \
				|| { say "  MISS(qcom) $sens/$must/ 为空"; miss=$((miss+1)); }
		fi
	done
	[ "$miss" = 0 ] || die "传感器 DSP 文件树不完整（缺 $miss 项）"
	rm -f "$list"
}

# ---------- A: DT firmware-name → 文件是否存在 ----------
dts_required() {
	python3 - "$DTS" "$DTSI" <<'PY'
import re, sys
names = []
for path in sys.argv[1:]:
    try:
        txt = open(path).read()
    except OSError:
        continue
    for m in re.finditer(r'firmware-name\s*=\s*"([^"]+)"', txt):
        names.append(m.group(1))
seen = []
for n in names:
    if n not in seen:
        seen.append(n)
print("\n".join(seen))
PY
}

check_files() { # $1 = local|remote ；$2 = 本地源树根（mode=local 时用）
	local mode=$1; local srcroot=${2:-}; local fail=0
	local avail
	avail=$(mktemp); trap 'rm -f "${avail:-}"' RETURN
	if [ "$mode" = local ]; then
		[ -n "$srcroot" ] || die "check_files local 需要源树根"
		( cd "$srcroot" && find . -mindepth 1 -type f ) | sed 's|^\./||' | sort > "$avail"
	else
		src_list | sort > "$avail"
	fi
	say "源树文件数: $(wc -l < "$avail")"
	while read -r fw; do
		[ -n "$fw" ] || continue
		# DT 名 → 驱动实际请求的路径（少数驱动在代码里加前缀/改写名字）。见 name-map.tsv。
		if [ -f "$HERE/name-map.tsv" ]; then
			mapped=$(awk -F'\t' -v k="$fw" '$1==k && $2!="" {print $2; exit}' "$HERE/name-map.tsv")
			[ -n "$mapped" ] && fw=$mapped
		fi
		case "$fw" in *.json|*/*.jsn) continue ;; esac
		# .mdt 需要分段；.mbn 可能以 .zst 分发
		local base=${fw%.zst}
		local ok=0
		if grep -qxF "$fw" "$avail" || grep -qxF "$base" "$avail" || grep -qxF "$base.zst" "$avail"; then
			ok=1
		fi
		case "$base" in
			*.mdt)
				local stem=${base%.mdt}
				grep -qE "^${stem}\.b[0-9]{2}$" "$avail" || ok=0
				;;
		esac
		if [ "$ok" = 1 ]; then
			say "  ok   $fw"
		else
			say "  MISS $fw"; fail=$((fail+1))
		fi
	done < <(dts_required)
	return $fail
}

# ---------- A2: 驱动 `MODULE_FIRMWARE()` 声明的固件也必须进包 ----------
# 为什么单列：DT 的 `firmware-name` 只覆盖「设备树点名的固件」，而驱动还会**在代码里**
# 请求一批名字。2026-10-27 实测的坑正落在这条缝里：
#   `hci_qca` 的 MODULE_FIRMWARE("qca/tmel_peach_20.elf") 在 WCN7861 外设阶段是必需的，
#   但 /lib/firmware/qca/ 只有另外 4 个文件 ⇒ `Direct firmware load … failed with error -2`
#   ⇒ `Peripheral setup failed: -2` ⇒ 蓝牙控制器根本起不来（hci0 DOWN、BD 地址全 0、
#   bluetoothd active 却 `No default controller available`）。症状像"服务崩了"，实为缺文件。
#
# 口径：只查**本机厂商前缀**（qca/ qcom/ ath12k/ awinic/ novatek），避免把全内核
# 上千条通用固件（iwlwifi/rtl/…）拉进来。判据 = 前缀命中且不在包清单/暂存树里就 FAIL。
VENDOR_FW_PREFIXES='qca/|qcom/|ath12k/|awinic/|novatek'
resolve_kdir() { # A2 内核树解析：显式 KDIR= → build/daily → 最新 build/*/.config（按 mtime）
	# ⚠ 树存在性判据用 -e：git worktree 的 `.git` 是**文件**不是目录，用 -d 会静默误判
	# （2026-10-28 实测，PITFALLS #452 同类）。解析失败时置 A2_STATUS=skip 并打 SKIP 文案，
	# 由调用方按 SKIP 计数 —— 不许再像 2026-11-27 前那样 WARN + return 0 混进"通过"。
	local d best="" bt=0 t
	if [ -n "${KDIR:-}" ]; then
		KDIR_RESOLVED=$KDIR
	elif [ -e "$REPO/build/daily/.git" ]; then
		KDIR_RESOLVED="$REPO/build/daily"
	else
		for d in "$REPO"/build/*/; do
			[ -e "$d.config" ] || continue
			t=$(stat -c %Y "$d.config" 2>/dev/null) || t=0
			if [ "$t" -gt "$bt" ]; then bt=$t; best=$d; fi
		done
		KDIR_RESOLVED=${best%/}
	fi
	# SKIP 文案走 stderr：driver_required 的 stdout 被 check_driver_fw 重定向进临时清单，
	# 走 stdout 会把 SKIP 行当固件路径混进门禁（2026-11-27 自测 c 抓到）
	if [ -z "$KDIR_RESOLVED" ] || [ ! -d "$KDIR_RESOLVED" ]; then
		A2_STATUS=skip
		say "  SKIP A2（未找到内核树；用 KDIR= 指定）" >&2
		return 1
	fi
	if [ ! -e "$KDIR_RESOLVED/.git" ]; then
		A2_STATUS=skip
		say "  SKIP A2（内核树 $KDIR_RESOLVED 不是 git 仓库，无法 git grep；用 KDIR= 指定）" >&2
		return 1
	fi
	return 0
}

driver_required() { # 输出内核树里 MODULE_FIRMWARE() 的厂商固件名（解析失败 = 空 + A2_STATUS=skip）
	resolve_kdir || return 1
	( cd "$KDIR_RESOLVED" && git grep -h -o 'MODULE_FIRMWARE("[^"]*")' -- drivers/ 2>/dev/null ) \
		| sed 's/MODULE_FIRMWARE("//;s/")$//' \
		| grep -E "^($VENDOR_FW_PREFIXES)" | sort -u
}

check_driver_fw() { # $1 = 待检树的 /lib/firmware 根（暂存树或源树）
	# 覆盖面 = MODULE_FIRMWARE()（树存在时）∪ required-firmware.tsv（SSOT，格式见该文件头）。
	# 三态：ok / MISS（本机该有但没进包，计 FAIL）/ MISS(vendor)（local=no，本机本来就没有，单列不 FAIL）。
	local root=$1 fail=0 m=0 k=0 vendor=0 path class local_flag meta hit
	local mlist klist uni; mlist=$(mktemp); klist=$(mktemp); uni=$(mktemp)
	# RETURN trap 里 local 已出栈，必须现场展开（2026-11-27 实测：单引号版报 unbound）
	trap "rm -f $mlist $klist $uni" RETURN
	A2_STATUS=ok
	if driver_required > "$mlist"; then
		m=$(grep -c . "$mlist") || m=0
	fi
	# 内核树 SKIP 时只跳过 MODULE_FIRMWARE 一段；清单一段不依赖内核树，照查。
	if [ -f "$REQUIRED_FW_TSV" ]; then
		awk -F'\t' '$1 !~ /^(#|$)/ && $1 != "path" {print $1}' "$REQUIRED_FW_TSV" > "$klist"
		k=$(grep -c . "$klist") || k=0
	else
		say "  WARN 缺 $REQUIRED_FW_TSV，清单覆盖面降级为仅 MODULE_FIRMWARE"
	fi
	cat "$mlist" "$klist" | grep -v '^$' | sort -u > "$uni"
	say "  清单覆盖 $(grep -c . "$uni") 条（MODULE_FIRMWARE $m + 清单 $k）"
	while IFS= read -r path; do
		[ -n "$path" ] || continue
		class=""; local_flag=""
		if [ -f "$REQUIRED_FW_TSV" ]; then
			meta=$(awk -F'\t' -v p="$path" '$1==p {print $2"/"$4; exit}' "$REQUIRED_FW_TSV")
			class=${meta%%/*}; local_flag=${meta#*/}
		fi
		# USERSPACE 类（tplg 等）确实在 /lib/firmware，照查；REGDB 属 wireless-regdb/Debian 包
		# （本机是 /etc/alternatives 符号链，本包永不 ship），只登记不作为门禁判据
		case "$class" in
			REGDB) say "  skip $path（REGDB 类：Debian wireless-regdb 管，非本包域）"; continue ;;
			USERSPACE) case "$path" in /*) say "  skip $path（USERSPACE 类，非 /lib/firmware 域）"; continue ;; esac ;;
		esac
		hit=0
		case "$path" in
			# 通配行（路径含 [ ] * ?）：至少命中 1 个文件；.zst 变体不适用（分段从不压缩）
			*\[*|*\]*|*\**|*\?*) compgen -G "$root/$path" >/dev/null 2>&1 && hit=1 ;;
			*) { [ -f "$root/$path" ] || [ -f "$root/$path.zst" ]; } && hit=1 ;;
		esac
		if [ "$hit" = 1 ]; then
			say "  ok   $path"
		elif [ "$local_flag" = no ]; then
			say "  MISS(vendor) $path（厂商件，本机也缺）"; vendor=$((vendor+1))
		else
			say "  MISS $path"; fail=$((fail+1))
		fi
	done < "$uni"
	say "  A2 合计 $(grep -c . "$uni") 条：FAIL=$fail MISS(vendor)=$vendor"
	[ "$A2_STATUS" = skip ] && say "  （MODULE_FIRMWARE 段已 SKIP，覆盖面不含内核树声明）"
	return $fail
}

check_fw_only() { # --check-fw-only：只跑 A2 门禁。SRC=本地目录；否则拉设备源树到临时目录（只读）
	local root=${SRC:-}
	if [ -z "$root" ]; then
		root=$(mktemp -d); FWONLY_ROOT=$root
		local list; list=$(mktemp); src_list > "$list"
		# 先跑 src_list（它会设自己的 EXIT trap）再覆盖，否则临时根会被泄露
		trap 'rm -rf "${FWONLY_ROOT:-}"' EXIT
		src_fetch "$list" "$root"
		rm -f "$list"
	fi
	check_driver_fw "$root"
}

stage() {
	say "== stage → ${STAGE#$ROOT/}"
	rm -rf "$STAGE"
	mkdir -p "$STAGE/lib/firmware" "$STAGE/DEBIAN"
	# 展开 paths.txt：目录递归 / 文件通配，排除 *.bak *.tmp
	local list; list=$(mktemp)
	while read -r p; do
		case "$p" in ''|\#*) continue ;; esac
		case "$p" in
			*/) src_list | grep -F "${p%/}/" ;;
			*)  src_list | grep -E "^${p//\*/.*}$" ;;
		esac
	done < "$HERE/paths.txt" | grep -vE '\.(bak|tmp)$' | sort -u > "$list"
	[ -s "$list" ] || die "paths.txt 在源树上匹配到 0 个文件"
	say "  匹配 $(wc -l < "$list") 个文件"
	src_fetch "$list" "$STAGE/lib/firmware"
	# 逐条校验：清单里每个文件都真的落到了暂存树
	local missing=0
	while read -r f; do
		[ -f "$STAGE/lib/firmware/$f" ] || { say "  MISS(stage) $f"; missing=$((missing+1)); }
	done < "$list"
	[ "$missing" = 0 ] || die "staging 缺 $missing 个文件"
	rm -f "$list"
	# 第二内容树：/usr/share/qcom（传感器 DSP）
	qcom_stage "$STAGE"
	# 校验清单（sha256，作为可复现证据；换机/换源可对账）
	( cd "$STAGE" && find . -type f ! -path './DEBIAN/*' -print0 | sort -z | xargs -0 sha256sum ) \
		> "$STAGE/usr-share-doc.sha256" 2>/dev/null
	mkdir -p "$STAGE/usr/share/doc/$PKG"
	mv "$STAGE/usr-share-doc.sha256" "$STAGE/usr/share/doc/$PKG/MANIFEST.sha256"
	cat > "$STAGE/usr/share/doc/$PKG/README" <<-EOF
	elden-firmware ${VERSION} — TB322FC / SM8750 专属固件（mainline Linux）
	内容清单见 MANIFEST.sha256；来源路径与来源设备见包内 DEBIAN/control 的 Description。
	不要用发行版的 firmware-qcom-soc 顶替：它没有 sm8750 目录。
	EOF
	local bytes; bytes=$(du -sb "$STAGE/lib/firmware" | cut -f1)
	local qbytes; qbytes=$(du -sb "$STAGE$QCOM_SUB" 2>/dev/null | cut -f1); qbytes=${qbytes:-0}
	cat > "$STAGE/DEBIAN/control" <<-EOF
	Package: $PKG
	Version: $VERSION
	Architecture: all
	Maintainer: elden project <elden@localhost>
	Installed-Size: $(( (bytes + qbytes) / 1024 ))
	Section: non-free-firmware
	Priority: optional
	Description: Lenovo Y700 Gen4 (TB322FC / SM8750) firmware for mainline Linux
	 ADSP/CDSP split images, Adreno 830 zap/sqe/gmu/aqe, ath12k PEACH (amss/board/m3),
	 QCA Bluetooth (brhbtfw/brhbtnv), Novatek NT36536 touch, Awinic haptic/speaker ACF,
	 and the self-built AudioReach topology (qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin).
	 .
	 Also ships the sensor DSP file tree ($QCOM_SUB/sm8750/LENOVO/TB322FC, -R root for
	 hexagonrpcd; payload under sensors/: sns_reg.conf + config/ + registry/), which is
	 NOT under /lib/firmware. Without it iio-sensor-proxy sees no sensors at all
	 (/sys/bus/iio is empty on this board; the 7 sensors live on the SSC).
	 .
	 Generated by rootfs/debian/elden-firmware/build.sh from ${SRC:-$DEV}.
	EOF
	say "  暂存大小 $(du -sh "$STAGE/lib/firmware" | cut -f1)"
	# A2：MODULE_FIRMWARE ∪ required-firmware.tsv 都必须落在暂存树（见函数注释）
	check_driver_fw "$STAGE/lib/firmware" || die "固件门禁 A2 失败（见上面 MISS 行；SKIP 不阻塞）"
}

deb() {
	local out="$OUT/${PKG}_${VERSION}_all.deb"
	mkdir -p "$OUT"
	say "== deb → ${out#$ROOT/}"
	dpkg-deb --root-owner-group -Zxz --build "$STAGE" "$out" >/dev/null || die "dpkg-deb 失败"
	say "  $(du -h "$out" | cut -f1)  sha256=$(sha256sum "$out" | cut -c1-16)…"
	# C: 条目数一致
	local n_stage n_deb
	n_stage=$(find "$STAGE" -type f ! -path "$STAGE/DEBIAN/*" | wc -l)
	n_deb=$(dpkg-deb -c "$out" | grep -c '^-')
	[ "$n_stage" = "$n_deb" ] || die "包内条目 $n_deb ≠ 暂存 $n_stage"
	say "  条目数 $n_deb ✓"
	# D: 解包后再跑一遍 DT 检查
	local ex; ex=$(mktemp -d)
	dpkg-deb -x "$out" "$ex"
	if check_files local "$ex/lib/firmware" >/dev/null 2>&1; then
		say "  解包后 DT 固件检查 ✓"
	else
		check_files local "$ex/lib/firmware"
		rm -rf "$ex"; die "解包后 DT 固件检查失败"
	fi
	# D'：解包后传感器 DSP 树仍在（防“进了暂存树但没进包”）
	[ -f "$ex$QCOM_SUB/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf" ] \
		|| { rm -rf "$ex"; die "解包后缺 $QCOM_SUB/sm8750/LENOVO/TB322FC/sensors/sns_reg.conf"; }
	say "  解包后传感器 DSP 树检查 ✓"
	check_driver_fw "$ex/lib/firmware" >/dev/null 2>&1 || { check_driver_fw "$ex/lib/firmware"; rm -rf "$ex"; die "解包后驱动声明固件检查失败"; }
	say "  解包后驱动声明固件检查 ✓"
	rm -rf "$ex"
	say "$out"
}

case "$MODE" in
check)
	if [ "$DTS_ONLY" = 1 ]; then dts_required; exit 0; fi
	if [ -n "$SRC" ]; then
		check_files local "$SRC" && check_driver_fw "$SRC"
	else
		check_files remote && { say "  （remote 模式：A2 用 --check-fw-only 单跑，或在 stage/deb 阶段对暂存树校验）"; }
	fi
	;;
fwonly) check_fw_only ;;
stage) stage ;;
deb)   stage; deb ;;
all)   { [ -n "$SRC" ] && check_files local "$SRC" || check_files remote; } || die "DT 固件检查失败（先修 DT 名或补固件）"
       stage; deb ;;
esac
