#!/bin/bash
# RETIRED 2026-11-27：v3 首启验证 S1–S5 执行包，只服务 2026-11-19 那轮 bring-up，配方在 archive/20261219-reports-old/android-slim-v3-20261119.md；可复核：archive/20261219-reports-old/android-a-slot-mech-rejudge-20261121.md
# android-v3-bringup-walkthrough.sh — 安卓精简 v3「首启验证」上机执行包（S1–S5，默认 dry-run）
#
# 背景（2026-11-19，`archive/20261219-reports-old/android-slim-v3-20261119.md` §7/§8 + `INDEX.md` §0）：
#   v3 已写入 super 且 EDL 读回逐字节一致，但 3 发上机都没进桌面，其中 2 发被 **BCB 污染**
#   （`misc` = boot-recovery / bootonce-bootloader ⇒ 那两发很可能启的是 recovery，不是 Android）。
#   因此下一轮纪律 = 每一步「清 BCB → 读回校验全 0 → 才 reset」；顺序 S1→S5：
#     S1 清 BCB + 槽位置 a + v1 super 在机的首启观察（复现/排除 confound）
#     S2 回写原厂 metadata（29 MB，8 分片拼装）
#     S3 刷原厂 super 对照（14.54 GiB，8 分片拼装）
#     S4 二分：v2b（删池/AI/bgmusic、保留 18 个 leaf 包）
#     S5 日志通道：console=ttyGS0 的 boot 件（2026-11-20 解锁：原厂 boot.img = header v4，
#        scripts/boot-img-cmdline.py 已支持 v3/v4（等长原地替换 cmdline 窗口），件由 S5 自己造/核；
#        细节与「fastboot 是否认」的需上机项见 archive/20261219-reports-old/bootimg-v4-cmdline-20261120.md）
#
# 权威文档：`archive/20261219-reports-old/android-v3-bringup-packet-20261120.md`（本脚本 = 其机械化形态）
#
# 用法：
#   scripts/android-v3-bringup-walkthrough.sh                 # 默认 --dry-run：只打印命令 + 前置校验 + 判据
#   scripts/android-v3-bringup-walkthrough.sh --verify        # 只做主机侧件校验（不碰设备、不打印写命令）
#   scripts/android-v3-bringup-walkthrough.sh --step S2       # 只走某一步（可重复 / 逗号分隔）
#   scripts/android-v3-bringup-walkthrough.sh --apply         # 真执行（**设备写操作**：需人确认）
#   scripts/android-v3-bringup-walkthrough.sh --apply --step S1
#
# 选项：
#   --dry-run            只打印（默认）
#   --apply              真执行；写操作全部走本仓既有封装（qdl / fastboot / ssh / android-super.py）
#   --verify             只做主机侧件校验（等价于 preflight，不打印设备写命令）
#   --step S1,S3         选择步骤（默认 S1 S2 S3 S4 S5）
#   --serial SN          目标设备序列号（默认 HA2EXB0E）
#   --readback full      写后全量读回（默认 head+tail 各 16 MiB + 设备端 sha256，见 PITFALLS #669）
#   --observe-timeout N  每步首启观察上限秒（默认 600）
#   --no-sha             跳过主机侧 sha256 复核（默认核；15 GB 级件约 30 s）
#   --allow-foreign-edl  允许「进来时就已经在 9008」继续（默认拒绝：qdl 不认 serial，会刷到别人那台）
#   -h|--help
#
# 硬约束（脚本内已机械化）：
#   * 每条外部命令都过 `timeout -k`；qdl 每条都带 `-R`（= --skip-reset），reset 单独一发（PITFALLS #674/#675）。
#   * **只读引用** `backup/`（官方原件）、`out/android-slim-v3-20261119/new/`、`bootslot-b/`；
#     本脚本的产物一律落 `out/android-v3-bringup-20261120/` 与 `logs/android-v3-<step>-<ts>/`。
#   * 写前门：现场读一次 live GPT（LUN0 LBA0..5）→ `scripts/android-linux-coexist-check.py` + 分区起始核对；
#     表变了就拒绝写（PITFALLS #675 同类事故）。
#   * 写后门：设备端 `qdl sha256` + 读回 head/tail 逐字节比对，三条任一不符 ⇒ rc=1 并归档。
#   * reset 前最后一步 = 清 BCB（4 KiB 零）+ 读回全 0；否则「起不来」无法区分真失败与 BCB 污染。
#   * 首启判据三条（缺一不算成功）：`sys.boot_completed=1`、launcher 拿到焦点、无 recovery 循环。
#
# 退出码：0 全部步骤达判据 / 1 某步失败（日志指路） / 2 用法错 / 3 需要人项（物理上电、插线、按键）
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SER=${SER:-${SERIAL:-HA2EXB0E}}
TAB=${TAB:-root@192.168.7.1}
QDL=${QDL:-$HOME/edl/qdl/build/qdl}
LOADER=${LOADER:-$HOME/下载/tb322fc/xbl_s_devprg_ns.melf}
ROM=${ROM:-$ROOT/backup/official-rom-15.10.259}
ART=${ART:-$ROOT/out/android-v3-bringup-20261120}
STAMP=$(date +%Y%m%d-%H%M%S)
APPLY=0; VERIFY_ONLY=0; STEPS=""; READBACK=headtail; OBS_TO=600; DO_SHA=1; ALLOW_FOREIGN_EDL=0

# ---- 主机侧固定件（2026-11-20 实测 sha256；见 reports/artifacts/android-v3-bringup-20261120/pieces-inventory.txt）
# 列：逻辑名|路径|字节|sha256|crit
#   crit=1 ⇒ 与登记 sha 不符即**拒绝继续**（上机路径上的件）；crit=0 ⇒ 只 WARN（仅取证用/非关键）
#   sha 一律**读两次**：两次不一致 ⇒ 判「主机读路径不稳（AGENTS 硬规则 12）」，不当作件坏了
#   （2026-11-20 实测：`super_dbg.img` mtime 不变、连读三次得 3 个不同 sha ⇒ 见
#     reports/artifacts/android-v3-bringup-20261120/superdbg-sha-drift.txt）
PIECES="
v1_super|out/android-min-20261118/pkg/super_min.img|8893497344|e3d0d26fb3a6f97ec10e4533ea2d675a9693acb42bb10ddb9dd4cb897517e13c|1
v3_super|out/android-slim-v3-20261119/new/super_min_v3.img|7454326784|51eae1075fe159b02946a4e4e5548fa83bb5e861fb441244ac8dddc423bc6440|1
v3_dbg_super|out/android-slim-v3-20261119/new/super_dbg.img|7454326784|8b42f20dd8cc2205489c26c6f75ee9ec8ef5659aa3fdb41662cdf3b5ebf11085|0
v2b_super|out/android-slim-v2b-20261119/new/super_min_v3.img|9165602816|98a88ea0aa82283822034d823751a3f3ef30aa44fba723516f6d26abb95adbfc|1
metadata_stock|out/android-v3-bringup-20261120/metadata_stock.img|29372416|a735fbc74abf0d9695a1fc598128acc78184abc710224719825bbe16fca4722e|1
boot_a_stock|backup/official-rom-15.10.259/boot.img|100663296|b428a31dadc5db3f91620c1f4114f5ee7702e34e0789ed9bf84a878a49898f20|0
linux_boot_b|out/boot-elden-vk192.img|85815296|bdf47f5f3f8a49e8e1fd77557c10640dec8e00c76e46bd731503e162bbdb841b|0
"

# ---- 几何常量（全部来自 backup/official-rom-15.10.259/rawprogram_save_persist_unsparse0.xml，4096 B 扇区）
LBA_SUPER=90504            # super 分区起点（22 GiB：90504..5857671）
LBA_METADATA=5857704       # metadata 分区起点（= 原厂件起点；5857672 是 vbmeta_system_a，勿混）
MISC_LBA=89992             # misc 分区起点（BCB 头在此）
METADATA_SECT=7171         # 件长（8 分片拼装后 29372416 B = 7171 扇区；分区本体 16384 扇区 = 64 MiB）
SECT=4096

say()  { printf '\n\033[1m%s\033[0m\n' "$*"; }
info() { printf '   %s\n' "$*"; }
warn() { printf '\033[33m   WARN %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[31m   FAIL %s\033[0m\n' "$*" >&2; exit "${2:-1}"; }

while [ $# -gt 0 ]; do
	case "$1" in
		--apply) APPLY=1; shift ;;
		--dry-run) APPLY=0; shift ;;
		--verify) VERIFY_ONLY=1; shift ;;
		--step) STEPS="${STEPS:+$STEPS,}$2"; shift 2 ;;
		--serial) SER=$2; shift 2 ;;
		--readback) READBACK=$2; shift 2 ;;
		--observe-timeout) OBS_TO=$2; shift 2 ;;
		--no-sha) DO_SHA=0; shift ;;
		--allow-foreign-edl) ALLOW_FOREIGN_EDL=1; shift ;;
		-h|--help) sed -n '2,50p' "$0"; exit 0 ;;
		*) echo "未知参数 $1（--help 看用法）" >&2; exit 2 ;;
	esac
done
[ -n "$STEPS" ] || STEPS="S1,S2,S3,S4,S5"
STEPS=$(printf '%s' "$STEPS" | tr 'a-z' 'A-Z')
want_step() { printf '%s' "$STEPS" | tr ',' '\n' | grep -qx "$1"; }

MODE=DRY-RUN; [ "$APPLY" = 1 ] && MODE=APPLY

# 每步一个归档目录；所有命令、读回件、判据都写进它
STEPLOG=""
step_begin() {
	local s=$1
	STEPLOG=$ROOT/logs/android-v3-$s-$STAMP
	mkdir -p "$STEPLOG"
	: > "$STEPLOG/commands.log"
	say "$s  （归档 $STEPLOG）"
}
logc() { [ -n "$STEPLOG" ] && printf '%s\n' "$*" >> "$STEPLOG/commands.log"; return 0; }

# _q <args...>：把 argv 渲染成**可直接照抄**的 shell 形式（带单引号/转义）。
# 为什么要：旧实现 `printf … "$*"` 丢掉远端命令的引号，`ssh host 'a; b'` 会打成
#   `ssh host a; b`（手抄就在**主机**上跑 `b`）——见 archive/20261219-reports-old/android-v3-bringup-packet-20261120.md §10.3 F1。
_q() { local a; for a in "$@"; do printf '%q ' "$a"; done; }

# run <超时秒> <命令...>：dry-run 只打印；apply 真跑并把输出 tee 进步骤目录
run() {
	local secs=$1; shift
	logc "timeout -k 5 $secs $(_q "$@")"
	if [ "$APPLY" != 1 ]; then
		printf '   [dry] timeout -k 5 %s %s\n' "$secs" "$(_q "$@")"
		return 0
	fi
	printf '   [run] timeout -k 5 %s %s\n' "$secs" "$(_q "$@")"
	timeout -k 5 "$secs" "$@"
}

# hass <字>：stdin 里有整行匹配
hass() { grep -qx -- "$1"; }

# sha_direct <文件>：**绕过页缓存**算 sha256（O_DIRECT），失败才退回普通读。
# 为什么要它（2026-11-20 实测，`reports/artifacts/android-v3-bringup-20261120/superdbg-sha-drift.txt`）：
#   v1 件 buffered 连读 5 次一致 = 637a9965…，而 O_DIRECT 读 = e3d0d26f…（= 登记值）
#   ⇒ 页缓存被污染时「连读两次一致」**抓不到**（两次都命中同一份坏缓存）。
#   旧口径「双 sha256 硬门」（build 脚本 §7）在本机不可靠，必须用 O_DIRECT 或先 pcache-wash。
#   （入口 ~/hw-stability/AGENTS.md；AGENTS 硬规则 12：硬件稳定性不在项目里深挖）
# 2026-11-20 P0-5：sha_direct 改走 scripts/odirect-sha.py（O_DIRECT 硬门，见该文件头注释
# 与 archive/20261219-reports-old/odirect-sha-gate-20261120.md）。O_DIRECT 直读绕过页缓存，单次即可判定；
# 工具内部 O_DIRECT 不可用时退回 buffered 并打 stderr WARN，shell 侧此时补 buffered 兜底。
sha_direct() {
	local f=$1 out v
	out=$(timeout -k 10 1800 python3 "$ROOT/scripts/odirect-sha.py" --tsv "$f" 2>&1)
	v=$(printf '%s\n' "$out" | awk -F'\t' 'NR==1{print $3}')
	if [ -z "$v" ] || [ "${#v}" != 64 ]; then
		v=$(sha256sum "$f" | cut -d' ' -f1)
		warn "sha_direct: $f 未能走 O_DIRECT（$out），退回 buffered（结果可能被页缓存污染）"
	fi
	printf '%s\n' "$v"
}

dev_state() {
	# EDL 优先：9008 出现时 adb/fastboot 必然都空
	if timeout -k 5 5 lsusb -d 05c6:9008 >/dev/null 2>&1; then echo edl; return; fi
	if timeout -k 5 8 fastboot devices 2>/dev/null | awk '{print $1}' | grep -qx "$SER"; then echo fastboot; return; fi
	local st
	st=$(timeout -k 5 10 adb devices 2>/dev/null | awk -v s="$SER" '$1==s{print $2}')
	case "$st" in
		device) echo android; return ;;
		recovery|sideload) echo recovery; return ;;
	esac
	if timeout -k 5 10 ssh -o BatchMode=yes -o ConnectTimeout=6 -o StrictHostKeyChecking=no "$TAB" true >/dev/null 2>&1; then
		echo linux; return
	fi
	echo offline
}

assert_no_foreign_device() {
	# PITFALLS #371：总线上唯一的 adb 设备可能是另一台手机（实测 MDX5T20730009849）
	local n
	n=$(timeout -k 5 10 adb devices 2>/dev/null | awk 'NR>1 && $2!=""{print $1}' | wc -l)
	if [ "$n" -gt 0 ] && ! timeout -k 5 10 adb devices 2>/dev/null | awk '{print $1}' | grep -qx "$SER"; then
		warn "adb 上有 $n 台设备但没有 $SER ⇒ 任何写操作都不会发出去（只认显式序列号）"
	fi
	return 0
}

# ---------------------------------------------------------------- preflight
preflight() {
	say "0) 前置校验（主机侧件 + 工具 + 设备现态；全部只读）"
	local bad=0 name path bytes sha crit p b s1 s2
	while IFS='|' read -r name path bytes sha crit; do
		[ -n "${name:-}" ] || continue
		p=$ROOT/$path
		if [ ! -e "$p" ]; then printf '   MISS  %-15s %s（缺件）\n' "$name" "$path"; bad=1; continue; fi
		b=$(stat -c%s "$p")
		if [ "$b" != "$bytes" ]; then printf '   SIZE  %-15s %s 字节（期望 %s）\n' "$name" "$b" "$bytes"; bad=1; continue; fi
		if [ "$DO_SHA" = 1 ] && [ -n "$sha" ]; then
			s1=$(sha_direct "$p")
			s2=$(sha_direct "$p")
			if [ "$s1" != "$s2" ]; then
				printf '   DRIFT %-15s 两次读 sha 不同（%s… / %s…）⇒ 主机读路径不稳（硬规则 12），件本身未必坏\n' \
					"$name" "${s1:0:12}" "${s2:0:12}"
				[ "$crit" = 1 ] && bad=1
				continue
			fi
			if [ "$s1" != "$sha" ]; then
				printf '   SHA   %-15s %s != 登记 %s（稳定两次）\n' "$name" "${s1:0:16}…" "${sha:0:16}…"
				if [ "$crit" = 1 ]; then bad=1; else printf '         （crit=0：只 WARN，该件不在这轮上机主路径上）\n'; fi
				continue
			fi
			printf '   OK    %-15s %12s B  sha=%s…\n' "$name" "$b" "${s1:0:16}"
		else
			printf '   OK    %-15s %12s B  （--no-sha）\n' "$name" "$b"
		fi
	done <<< "$PIECES"

	# 原厂分片齐备（S2/S3 要用；R6 口径 = super 1..N 连续且在盘）
	local i miss=0
	for i in 1 2 3 4 5 6 7 8; do
		[ -e "$ROM/super_$i.img" ]    || { printf '   MISS  原厂 super_%s.img\n' "$i"; miss=1; }
		[ -e "$ROM/metadata_$i.img" ] || { printf '   MISS  原厂 metadata_%s.img\n' "$i"; miss=1; }
	done
	[ "$miss" = 0 ] && info "原厂分片齐备：super_1..8 + metadata_1..8（rawprogram_save_persist_unsparse0.xml）"
	[ "$miss" = 0 ] || bad=1

	# 工具
	local t
	for t in "$QDL" "$LOADER" "$ROOT/scripts/android-super.py" "$ROOT/scripts/android-linux-coexist-check.py" \
	         "$ROOT/scripts/rawprogram-preflight.py" "$ROOT/scripts/ncm-host-up.sh"; do
		[ -e "$t" ] || { printf '   MISS  工具 %s\n' "$t"; bad=1; }
	done
	command -v python3 >/dev/null || { printf '   MISS  python3\n'; bad=1; }
	# fastboot 本机不在 PATH（在 ~/.local/opt/platform-tools）⇒ 必须先解析，否则设备窗口里
	# 会把自己挡在门外（2026-11-21 实测：S5 dry-run 因这条 MISS 直接退出）。
	. "$ROOT/scripts/lib-hosttools.sh"
	ensure_hosttools --quiet
	if [ -n "${FB_BIN:-}" ]; then
		printf '   OK    fastboot        %s（%s）\n' "$FB_BIN" "$("$FB_BIN" --version 2>/dev/null | head -1)"
	else
		printf '   MISS  fastboot（PATH 与 ~/.local/opt/platform-tools 都没有）\n'; bad=1
	fi
	command -v adb >/dev/null || { printf '   MISS  adb\n'; bad=1; }
	[ -x "$QDL" ] && info "qdl: $QDL" || bad=1
	info "loader: $LOADER"

	# 件可用性口径（v3 的 blockdev size 差异 = 已知待拉平项，见报告 §2）
	info "v3 super 现态 sha 已核（51eae107…）；v3 的 liblp blockdev size = 7454326784 ≠ v1 的 23622320128（已知差异，勿在本轮混入结论）"

	# 设备现态
	assert_no_foreign_device
	local st; st=$(dev_state)
	info "设备现态: $st  （EDL=05c6:9008 / fastboot / android / recovery / linux-ssh / offline）"
	case "$st" in
		offline) warn "设备离线：S1 需在 Linux 侧执行；请先插线 + 上电（人项），再 sudo scripts/ncm-host-up.sh" ;;
		edl) [ "$ALLOW_FOREIGN_EDL" = 1 ] || warn "进来时已在 9008：qdl 不认 serial（PITFALLS #669）⇒ 确属本机才加 --allow-foreign-edl" ;;
	esac
	[ "$bad" = 0 ] || die "前置校验有缺件/缺工具（见上）" 1
	if [ "$VERIFY_ONLY" = 1 ]; then
		say "verify 完成：主机侧件全部在位（设备现态 = $st）"
		exit 0
	fi
	return 0
}

# ---------------------------------------------------------------- 设备动作封装
ensure_edl() {
	local st; st=$(dev_state)
	if [ "$st" = edl ]; then
		[ "$ALLOW_FOREIGN_EDL" = 1 ] && info "已在 9008（--allow-foreign-edl）" || \
			die "进来时已在 9008：qdl 不选 serial，拒绝猜测归属（确属本机加 --allow-foreign-edl）" 3
		return 0
	fi
	case "$st" in
		fastboot)
			run 60 fastboot -s "$SER" oem edl
			;;
		android)
			run 60 adb -s "$SER" reboot edl
			;;
		linux)
			# Linux → fastboot 走 PSCI vendor reset（PITFALLS #150–#152：不用 reboot bootloader）
			# systemd 257 起 reboot 位置参数被移除 ⇒ --reboot-argument；老 root 回退位置参数
			run 120 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
				'sync; systemctl reboot --reboot-argument=bootloader 2>/dev/null || sync; systemctl reboot bootloader'
			[ "$APPLY" = 1 ] || { info "[dry] 之后等 fastboot → fastboot -s $SER oem edl"; return 0; }
			local i
			for i in $(seq 1 60); do
				timeout -k 5 8 fastboot devices 2>/dev/null | awk '{print $1}' | grep -qx "$SER" && break
				sleep 2
			done
			run 60 fastboot -s "$SER" oem edl
			;;
		*)
			[ "$APPLY" = 1 ] && die "无法进入 EDL：设备现态 = $st（需人项：插线/上电/按键）" 3
			warn "dry-run：设备现态 = $st；--apply 时会按上面列出的路径进 EDL"
			return 0 ;;
	esac
	[ "$APPLY" = 1 ] || { info "[dry] 之后等 lsusb 出现 05c6:9008"; return 0; }
	local i
	for i in $(seq 1 60); do
		timeout -k 5 5 lsusb -d 05c6:9008 >/dev/null 2>&1 && { info "EDL 已枚举（05c6:9008）"; return 0; }
		sleep 2
	done
	die "120 s 未枚举 05c6:9008 ⇒ 没进 EDL（人项：按键/插线）" 3
}

ensure_linux() {
	local st; st=$(dev_state)
	[ "$st" = linux ] && { info "Linux 侧 ssh 可用（$TAB）"; return 0; }
	if [ "$APPLY" = 1 ]; then
		[ "$st" = offline ] && die "设备离线：Linux 侧步骤需要 ssh（先 sudo scripts/ncm-host-up.sh + 人项上电）" 3
		die "设备现态 = $st，不是 Linux（S1/S5 的只读/清 BCB 路径需要 Linux 侧）" 3
	fi
	warn "dry-run：设备现态 = $st（Linux 侧命令只在 --apply 且 ssh 可达时才发）"
	return 0
}

# ensure_active_a：Android 首启的前提（ABL 只启 active 槽；b 槽 = Linux）
#   ⚠ 常见误解：`qbootctl -a` 是**只读查询**（get active slot），设置 active 是 `qbootctl -s SLOT`
#     或 fastboot `--set-active=SLOT`（本仓走后者，PITFALLS「set-active 走 BSG」口径）。
ensure_active_a() {
	local st; st=$(dev_state)
	case "$st" in
		linux)
			run 30 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'qbootctl -a 2>&1; qbootctl 2>&1 | head -20'
			# 2026-11-21 修：原实现在 Linux 侧**只打印判据、从不切槽** ⇒ S1 直接 reboot 回 b 槽，
			# 却被判成「起 ZUXOS 不完成/回落 b」——整轮样本作废（本轮实测踩到，active 仍是 _b）。
			# 而且 Linux 侧**没有**可用的切槽原语：`qbootctl -s/-u` 实测都报
			#   gpt_disk_commit: Invalid args / update_slot_attribute: Failed to commit disk（PITFALLS #701）
			# 因为 ABL 的 UPDATE_SLOT 还要改 UFS 启动 LUN（bLun），Linux 侧改不了。
			# ⇒ 正确做法 = 先软路径进 fastboot（`sync; systemctl reboot bootloader`，PITFALLS #712）后 `fastboot -s $SER --set-active=a`（ABL 实现，会同时清
			#   UNBOOTABLE + 补 retry=7，PITFALLS #677/#697）。这里 fail-closed，绝不静默继续。
			local cur=""
			if [ "$APPLY" = 1 ]; then
				cur=$(timeout -k 5 20 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'qbootctl -a 2>&1' 2>/dev/null | sed -n 's/^Active slot: _\{0,1\}//p' | tr -d '\r')
				if [ "$cur" = a ]; then info "OK   active 槽已是 a（无需切换）"; return 0; fi
				warn "active 槽当前 = ${cur:-未知}，但 Linux 侧无法切槽（#701）⇒ 本步不能继续"
				info "人项：先软路径进 fastboot（scripts/lib-soft-bootloader.sh，PITFALLS #712），再跑："
				info "      timeout 30 fastboot -s $SER --set-active=a && timeout 30 fastboot -s $SER getvar current-slot"
				info "      然后重跑本步（fastboot 侧会自动切槽并观察首启）"
				return 1
			fi
			info "[dry] Linux 侧切槽不可用（#701）⇒ 届时需先进 fastboot（#712 软路径）再 --set-active=a"
			;;
		fastboot)
			run 20 fastboot -s "$SER" getvar current-slot
			if [ "$APPLY" = 1 ]; then
				local cur
				cur=$(timeout -k 5 20 fastboot -s "$SER" getvar current-slot 2>&1 | awk -F': ' '/^current-slot/{print $2}')
				if [ "$cur" != a ]; then
					info "current-slot=$cur ⇒ 切 a（写 GPT 属性；回退 = fastboot --set-active=b）"
					run 20 fastboot -s "$SER" --set-active=a
					run 20 fastboot -s "$SER" getvar current-slot
				fi
			else
				info "[dry] 若 current-slot != a ⇒ fastboot -s $SER --set-active=a（写 GPT 属性，super 零改动）"
			fi
			;;
		*) info "现态 $st：active 槽用 linux 侧 qbootctl -a 或 fastboot getvar current-slot 读" ;;
	esac
}

# require_active_a：S2/S3/S4 的**观测有效性**前提（2026-11-21 新增，fail-closed）
#   实证 1：2026-11-20 20:26 `--step S2` 时 getvar-before = `current-slot:a`；写入后 ABL 启 a 失败，
#           getvar-after-S2 = `slot-unbootable:a:yes` / `retry a:0` ⇒ 那发观测其实有效（结论=失败）。
#   实证 2：若 active=b，S2/S3/S4 reset 后只会启 b 槽 Linux，observe 返回 4（FELL_BACK_LINUX），
#           而旧实现**丢掉 observe 的 rc**⇒ 扫一眼 GL 就当成「原厂件也失败」。⇒ 写盘前必须把 active 置 a，
#           且不能靠「Linux 侧 qbootctl -s」（PITFALLS #701：还要改 UFS 启动 LUN，Linux 侧必败）。
require_active_a() {
	local st; st=$(dev_state)
	local cur=""
	case "$st" in
		fastboot)
			cur=$(timeout -k 5 20 fastboot -s "$SER" getvar current-slot 2>&1 \
				| awk -F': ' '/^current-slot/{print $2}' | tr -d '\r')
			if [ "$cur" = a ]; then info "OK   active 槽已是 a（fastboot getvar）"; return 0; fi
			if [ "$APPLY" = 1 ]; then
				info "current-slot=${cur:-未知} ⇒ --set-active=a（写 GPT 属性 + UFS 启动 LUN；回退 = --set-active=b）"
				run 20 fastboot -s "$SER" --set-active=a
				cur=$(timeout -k 5 20 fastboot -s "$SER" getvar current-slot 2>&1 \
					| awk -F': ' '/^current-slot/{print $2}' | tr -d '\r')
				[ "$cur" = a ] && { info "OK   active=a 已生效"; return 0; }
				warn "--set-active=a 后 current-slot=${cur:-未知} ⇒ 不写盘（fail-closed）"; return 1
			fi
			info "[dry] 若 current-slot != a ⇒ fastboot -s $SER --set-active=a"
			return 0 ;;
		linux)
			[ "$APPLY" = 1 ] || { info "[dry] 读 qbootctl -a；!= a 时需先进 fastboot（#712 软路径）才能切槽（#701 指切槽原语）"; return 0; }
			cur=$(timeout -k 5 20 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'qbootctl -a 2>&1' 2>/dev/null \
				| sed -n 's/^Active slot: _\{0,1\}//p' | tr -d '\r')
			if [ "$cur" = a ]; then info "OK   active 槽已是 a（qbootctl -a）"; return 0; fi
			warn "active 槽 = ${cur:-未知}，Linux 侧无法切槽（PITFALLS #701）⇒ **不要在本步写盘/重启**"
			info "人项：软路径进 fastboot（#712：sync; systemctl reboot bootloader）→ fastboot -s $SER --set-active=a"
			info "      然后停在 fastboot 里重跑本步（S2/S3/S4 会从 fastboot 进 EDL）"
			return 1 ;;
		edl)
			warn "设备已在 EDL：切 active 槽只能走 fastboot ⇒ 当前无法确认 active=a"
			[ "$APPLY" = 1 ] && return 1
			info "[dry] 正规顺序 = 软路径进 fastboot（#712）→ --set-active=a → fastboot oem edl"
			return 0 ;;
		*)
			warn "无法确认 active=a（设备现态 $st）⇒ fail-closed"
			[ "$APPLY" = 1 ] && return 1
			return 0 ;;
	esac
}

# ensure_boot_a_attrs：**上机前必须复位 boot_a 的 GPT 属性**（PITFALLS #695，2026-11-20 实测）
#   ABL 启 a 失败后会把 boot_a 写成 retry=0 / unbootable=1（byte6=0x82）⇒ 下一次「起不来」可能
#   只是 ABL 直接跳过 a 槽，跟镜像无关。正常值 = 0x7a（retry=7/succ=1）或 0x7b（OEM 的 bit0 也在）。
#   ⚠ `qbootctl` 只报 Bootable 0/1，读不出 retry / unbootable ⇒ 必须用 slot-attr.py 读 GPT 属性字节。
ensure_boot_a_attrs() {
	local st; st=$(dev_state)
	if [ "$st" != linux ]; then
		if [ "$APPLY" = 1 ]; then
			warn "boot_a 属性复位需要 Linux 侧（当前 $st）—— 在 fastboot 侧改用 slot-attr.py --image 或 --set-active=a"
		else
			printf '   [dry] boot_a 属性复位：需 Linux 侧（当前 %s）\n' "$st"
		fi
		return 0
	fi
	local show_cmd="python3 /tmp/slot-attr.py --allow-wrong-lun --device /dev/sde show 2>/dev/null | sed -n 's/^  boot_a .*byte6=\(0x[0-9a-f][0-9a-f]\).*/\1/p'"
	if [ "$APPLY" = 1 ]; then
		run 60 scp -q -o BatchMode=yes -o StrictHostKeyChecking=no \
			"$ROOT/scripts/slot-attr.py" "$ROOT/scripts/partlun.py" "$TAB:/tmp/"
	fi
	local cur=""; cur=$(timeout -k 5 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" "$show_cmd" 2>/dev/null | tr -d '\r')
	logc "boot_a byte6 现值=${cur:-unknown}"
	if [ "$APPLY" != 1 ]; then
		printf '   [dry] 若 != 0x7a/0x7b ⇒ ssh %s \"python3 /tmp/slot-attr.py --allow-wrong-lun --device /dev/sde set a --retry 7 --no-unbootable --successful\"\n' "$TAB"
		return 0
	fi
	case "$cur" in
		0x7a|0x7b) info "OK   boot_a 属性正常（$cur = retry7/bootable）"; return 0 ;;
		"") warn "读不到 boot_a 属性（scp/解析失败）⇒ 继续，但结果可能被「ABL 跳过 a 槽」污染" ;;
		*)
			# 2026-11-21 修：只有 bit7(UNBOOTABLE)=1 或 retry(bits3..5)=0 才是真异常。
			# 0x32 这类值 = retry=6/bootable（ABL 每发抽一次），把它叫「异常」会误导后续判读。
			if python3 - "$cur" <<'PYCHK'
import sys
v = int(sys.argv[1], 16)
retry = (v >> 3) & 0x7
unbootable = (v >> 7) & 0x1
sys.exit(0 if (unbootable or retry == 0) else 1)
PYCHK
			then info "boot_a byte6=$cur（UNBOOTABLE 或 retry=0）⇒ 复位"
			else info "boot_a byte6=$cur（retry=$(( (0x${cur#0x} >> 3) & 7 ))/bootable，非异常）⇒ 仅补满 retry 到 7"; fi
		   run 90 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
			'python3 /tmp/slot-attr.py --allow-wrong-lun --device /dev/sde set a --retry 7 --no-unbootable --successful' ;;
	esac
	local after=""; after=$(timeout -k 5 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" "$show_cmd" 2>/dev/null | tr -d '\r')
	case "$after" in
		0x7a|0x7b) info "OK   boot_a 属性已复位（$cur → $after）" ;;
		*) warn "boot_a 属性复位后仍为 ${after:-unknown} ⇒ **不要 reset**（先查 PITFALLS #695）"; return 1 ;;
	esac
	return 0
}

# bcb_read <输出件>：把 misc 的 BCB 头（16 KiB）抓到主机
bcb_read() {
	local out=$1 st; st=$(dev_state)
	case "$st" in
		linux)
			# 抓字节不能走 run()：run 的 printf 也会进 stdout（历史 bug：$out 里混进一行命令文本，
			# 让 bcb_judge 把「命令字符串长度 153」当 nonzero=153，见 2026-11-20 11:2x 实测）
			logc "ssh $TAB \"dd if=/dev/disk/by-partlabel/misc bs=4096 count=4\" > $out  (只读)"
			timeout -k 5 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
				"dd if=/dev/disk/by-partlabel/misc bs=4096 count=4 2>/dev/null" > "$out" 2>/dev/null
			;;
		edl)
			run 120 "$QDL" -s ufs -R "$LOADER" read "0/$MISC_LBA+4" "$out"
			;;
		*)
			if [ "$APPLY" != 1 ]; then
				printf '   [dry] BCB 取法① Linux: ssh %s "dd if=/dev/disk/by-partlabel/misc bs=4096 count=4" > %s\n' "$TAB" "$out"
				printf '   [dry] BCB 取法② EDL:  %s -s ufs -R %s read 0/%s+4 %s\n' "$QDL" "$LOADER" "$MISC_LBA" "$out"
			fi
			: > "$out"; return 1 ;;
	esac
	return 0
}

# bcb_judge <件>：打印 BCB 命令 + 判读（zero / bootonce-bootloader / boot-recovery / 其它）
bcb_judge() {
	local f=$1
	[ -s "$f" ] || { info "BCB: 未取到（设备不在 linux/EDL）"; return 1; }
	python3 - "$f" <<'PY'
import sys
d = open(sys.argv[1], 'rb').read()
nz = [i for i, b in enumerate(d) if b]
cmd = d[:64].split(b'\0')[0].decode('ascii', 'replace')
print(f"   BCB: size={len(d)} nonzero={len(nz)} command={cmd!r}")
if not nz:
    print("   判读: 全 0 ⇒ 干净（ABL 按 active 槽正常启动）")
elif cmd.startswith('boot-recovery'):
    print("   判读: ★BCB 污染 = boot-recovery ⇒ 这次 reset 会进 recovery，**不是 Android 失败样本**，先清 0 再来")
elif cmd.startswith('bootonce-'):
    print("   判读: ★BCB 污染 = bootonce-* ⇒ 下一次启动被强制到别的模式；清 0 后再 reset")
else:
    print("   判读: 非空且非已知值 ⇒ 先备份后清 0，再判断")
PY
}

# bcb_clear_verify：清 BCB 4 KiB + 读回必须全 0（reset 前的最后一步）
bcb_clear_verify() {
	local st; st=$(dev_state)
	case "$st" in
		linux)
			run 30 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
				'cp -f /dev/disk/by-partlabel/misc /tmp/misc.bcb.bak 2>/dev/null; dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync 2>&1'
			[ "$APPLY" = 1 ] || { info "[dry] 之后 dd 读 16 KiB 校验全 0"; return 0; }
			timeout -k 10 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
				'dd if=/dev/disk/by-partlabel/misc bs=4096 count=4 2>/dev/null' > "$STEPLOG/bcb-after.bin" 2>/dev/null
			;;
		edl)
			head -c 4096 /dev/zero > "$STEPLOG/zero4k.bin"
			run 120 "$QDL" -s ufs -R "$LOADER" write "0/$MISC_LBA" "$STEPLOG/zero4k.bin" read "0/$MISC_LBA+1" "$STEPLOG/bcb-after.bin"
			[ "$APPLY" = 1 ] || { info "[dry] 之后校验 bcb-after.bin 全 0"; return 0; }
			;;
		fastboot)
			# 2026-11-21 新增：设备在 fastboot 时也能清 BCB —— 4 KiB 零件直接 `fastboot flash misc`。
			# 依据：① 本机 misc 头 4 KiB 本来就全零（slot 元数据不在这一段，Linux 侧多次清零未影响 qbootctl）；
			#       ② ABL 只认 misc 头部 bootloader_message ⇒ 写 4 KiB 零即「无 BCB 命令」。
			# 读回校验：fastboot 读不了分区 ⇒ 用「刷写返回 OKAY + 后续观察是否再落 recovery」当判据，
			# 并在回到 Linux 后补一次 dd 读回（S1 的 pstore_triage 之后）。
			head -c 4096 /dev/zero > "$STEPLOG/zero4k.bin"
			if [ "$APPLY" = 1 ]; then
				run 60 fastboot -s "$SER" flash misc "$STEPLOG/zero4k.bin"
				info "判据（fastboot 侧）：刷写返回 OKAY；回 Linux 后补 dd 读回全 0（本步记入归档）"
				return 0
			fi
			info "[dry] fastboot -s $SER flash misc $STEPLOG/zero4k.bin（4 KiB 零 = 无 BCB 命令）"
			return 0 ;;
		*)
			if [ "$APPLY" = 1 ]; then die "清 BCB 需要 linux / fastboot / edl 现态（当前 $st）" 3; fi
			printf '   [dry] 清法① Linux: ssh %s "cp -f /dev/disk/by-partlabel/misc /tmp/misc.bcb.bak; dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync"\n' "$TAB"
			printf '   [dry] 清法② EDL:  %s -s ufs -R %s write 0/%s zero4k.bin read 0/%s+1 bcb-after.bin\n' "$QDL" "$LOADER" "$MISC_LBA" "$MISC_LBA"
			printf '   [dry] 判据：bcb-after.bin nonzero==0（否则不要 reset）\n'
			return 0 ;;
	esac
	local nz
	nz=$(python3 -c "import sys;d=open(sys.argv[1],'rb').read();print(sum(1 for b in d if b))" "$STEPLOG/bcb-after.bin" 2>/dev/null || echo -1)
	logc "bcb-after nonzero=$nz"
	if [ "$nz" = 0 ]; then info "OK   BCB 读回全 0（$STEPLOG/bcb-after.bin）"; return 0; fi
	warn "BCB 读回 nonzero=$nz（不为 0）⇒ 不要 reset"
	return 1
}

# live_gpt_gate：现场读 LUN0 主表 + 复用 coexist 核对器 + 分区起始核对
live_gpt_gate() {
	local d=$STEPLOG
	run 120 "$QDL" -s ufs -R "$LOADER" read "0/0+6" "$d/live-gpt0-primary.bin"
	[ "$APPLY" = 1 ] || { info "[dry] 之后 python3 scripts/android-linux-coexist-check.py --gpt $d/live-gpt0-primary.bin"; return 0; }
	local extra=""; [ -n "${1:-}" ] && extra="--super-img $1"
	# shellcheck disable=SC2086
	if ! python3 "$ROOT/scripts/android-linux-coexist-check.py" --gpt "$d/live-gpt0-primary.bin" $extra; then
		die "coexist-check 拒绝（表/件不匹配）⇒ 不写" 1
	fi
	python3 - "$d/live-gpt0-primary.bin" <<'PY' || exit 1
import struct, sys
b = open(sys.argv[1], 'rb').read()
h = b[4096:4096+92]
assert h[:8] == b'EFI PART', "LBA1 不是 EFI PART ⇒ 读回件不可信"
ent_lba, = struct.unpack_from('<Q', h, 72); nent, esz = struct.unpack_from('<II', h, 80)
# 几何取自 out/android-slim-v3-20261119/edl/gpt0-primary.bin 现读（见 artifacts/gpt0-geometry.txt）：
#   super 90504..5857671 (5767168 扇区) / metadata 5857704..5874087 (16384 扇区 = 64 MiB)
#   ⚠ metadata 分区起点是 5857704 而不是 5857672（5857672 是 vbmeta_system_a）
want = {'super': (90504, 5767168), 'metadata': (5857704, 16384)}
for i in range(nent):
    e = b[ent_lba*4096+i*esz: ent_lba*4096+(i+1)*esz]
    if e[:16] == b'\0'*16: continue
    name = e[56:128].decode('utf-16-le').rstrip('\0')
    if name in want:
        start, last = struct.unpack_from('<QQ', e, 32)
        w_start, w_sect = want[name]
        ok = (start == w_start) and (last - start + 1 >= w_sect)
        print(f"   gate {name}: live {start}..{last} ({last-start+1} 扇区) 期望 {w_start}+{w_sect} ⇒ {'OK' if ok else 'MISMATCH'}")
        if not ok: sys.exit(1)
PY
}

# qdl_write_verify <img> <lba> <扇区数> <标签>
qdl_write_verify() {
	local img=$1 lba=$2 nsect=$3 label=$4
	local d=$STEPLOG want host_sha head=t16m tail=t16m
	head=$d/readback-head16m.bin; tail=$d/readback-tail16m.bin
	if [ -e "$img" ]; then
		want=$(sha256sum "$img" | cut -d' ' -f1)
		logc "期望 sha256=$want  bytes=$(stat -c%s "$img")  LBA=$lba..$((lba+nsect-1))"
	elif [ "$APPLY" != 1 ]; then
		want="(dry-run：件尚未生成)"
		logc "期望 sha256=$want（--apply 时由 assemble 生成）  LBA=$lba..$((lba+nsect-1))"
	else
		die "件不存在：$img" 1
	fi
	if [ "$READBACK" = full ]; then
		run 1800 "$QDL" -s ufs -R "$LOADER" \
			write "0/$lba" "$img" \
			read "0/$lba+$nsect" "$d/readback-full.img" \
			sha256 "0/$lba+$nsect"
	else
		run 1800 "$QDL" -s ufs -R "$LOADER" \
			write "0/$lba" "$img" \
			sha256 "0/$lba+$nsect" \
			read "0/$lba+4096" "$head" \
			read "0/$((lba+nsect-4096))+4096" "$tail"
	fi 2>&1 | tee -a "$d/qdl.log" | tail -6
	[ "$APPLY" = 1 ] || { info "[dry] 之后：设备端 sha256 + 读回 head/tail 与源件逐字节比对"; return 0; }

	host_sha=$(grep -oE '^[0-9a-f]{64}$' "$d/qdl.log" | tail -1 || true)
	if [ -n "$host_sha" ]; then
		[ "$host_sha" = "$want" ] && info "OK   设备端 sha256 = 主机（${want:0:16}…）" || { warn "设备端 sha256 不符 dev=${host_sha:0:16}… host=${want:0:16}…"; return 1; }
	else
		warn "未取到设备端 sha256（loader 无 getsha256digest）⇒ 只用读回件判据"
	fi
	if [ "$READBACK" = full ]; then
		local got; got=$(sha256sum "$d/readback-full.img" | cut -d' ' -f1)
		[ "$got" = "$want" ] || { warn "全量读回不符 got=${got:0:16}…"; return 1; }
		info "OK   全量读回逐字节一致"
	else
		# head 16 MiB 与 tail 16 MiB 逐字节
		head -c 16777216 "$img" > "$d/src-head16m.bin"
		tail -c 16777216 "$img" > "$d/src-tail16m.bin"
		cmp -s "$d/src-head16m.bin" "$head" || { warn "head 16 MiB 读回不符"; return 1; }
		cmp -s "$d/src-tail16m.bin" "$tail" || { warn "tail 16 MiB 读回不符"; return 1; }
		info "OK   head/tail 各 16 MiB 读回逐字节一致（$label）"
	fi
	return 0
}

# observe_android <step>：首启观察（三条硬判据 + 失败分类）
observe_android() {
	local s=$1 d=$STEPLOG deadline i st bc focus pkgs
	if [ "$APPLY" != 1 ]; then
		info "[dry] 之后：轮询 adb -s $SER（上限 ${OBS_TO}s）→ 三条硬判据："
		info "       ① getprop sys.boot_completed = 1   ② dumpsys window 里 mCurrentFocus 含 launcher"
		info "       ③ adb 状态不是 recovery（无 recovery 循环：连续 2 次复位回 recovery 即判定）"
		return 0
	fi
	deadline=$(( $(date +%s) + OBS_TO ))
	local t0; t0=$(date +%s)
	: > "$d/observe.log"
	while [ "$(date +%s)" -lt "$deadline" ]; do
		st=$(dev_state)
		echo "[$(date +%T)] state=$st" >> "$d/observe.log"
		# 2026-11-21 新增去抖：`qdl reset` 后设备**可能瞬时重逢 9008**（Firehose 退出中），
		# 2026-11-20 20:27 的 S2 就把这个瞬态判成 `EARLY_FAIL state=edl`（假结论）。
		# 观测前 60 s 内的 edl 一律当瞬态，不写 verdict。
		if [ "$st" = edl ] && [ $(( $(date +%s) - t0 )) -lt 60 ]; then
			echo "[$(date +%T)] edl 瞬态（reset 后 60 s 内）⇒ 忽略" >> "$d/observe.log"
			sleep 5; continue
		fi
		case "$st" in
			android)
				bc=$(timeout -k 5 15 adb -s "$SER" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
				focus=$(timeout -k 5 20 adb -s "$SER" shell 'dumpsys window 2>/dev/null | grep -m2 -E "mCurrentFocus|EnableScreen"' 2>/dev/null | tr -d '\r')
				echo "[$(date +%T)] boot_completed=$bc" >> "$d/observe.log"
				echo "$focus" >> "$d/observe.log"
				if [ "$bc" = 1 ]; then
					pkgs=$(timeout -k 5 30 adb -s "$SER" shell 'pm list packages 2>/dev/null | wc -l' 2>/dev/null | tr -d '\r')
					timeout -k 5 120 adb -s "$SER" logcat -d -b all > "$d/logcat-all.log" 2>/dev/null
					timeout -k 5 60 adb -s "$SER" shell 'ls -l /data/system/preinstallapk /data/system/waitpreinstallapp 2>&1; getprop ro.build.version.release; getprop ro.boot.verifiedbootstate' > "$d/props.log" 2>/dev/null
					if printf '%s' "$focus" | grep -qiE 'launcher|zui'; then
						printf 'SUCCESS boot_completed=1 focus=launcher pkgs=%s\n' "$pkgs" > "$d/verdict.txt"
						info "★成功：boot_completed=1 + launcher 焦点（包数 $pkgs）"
						return 0
					fi
					printf 'PARTIAL boot_completed=1 但 focus 未见 launcher（%s）\n' "$focus" > "$d/verdict.txt"
					info "△ boot_completed=1 但 launcher 未拿焦点，继续观察…"
				fi
				;;
			recovery)
				# 2026-11-21 新增：落 recovery 时**当场**抓三项取证（全程只读，adb 状态只有 recovery 时才可能）：
				#   ① /proc/cmdline —— 判「ABL 给的是 force_normal_boot=0」还是 userspace 自己选 recovery；
				#   ② logfs 首 16 块 —— logfs 只保留**最近一次**启动（UEFILOG1.TXT = 64 KiB，单条 ~21 KiB），
				#      一旦重启就被覆盖（旧三份 11-20 dump 里 9 条 a 槽记录全是 6.0.250606 旧固件遗留，不是我们的实验）；
				#   ③ /tmp/recovery.log —— recovery 自己的 last_log（adb shell 可能因 SELinux 子进程失败而不可用，故用 exec-out）。
				for pair in "cmdline:/proc/cmdline" "logfs:/dev/block/by-name/logfs"; do
					local tag=${pair%%:*} path=${pair#*:}
					timeout -k 5 30 adb -s "$SER" exec-out "dd if=$path bs=4096 count=16 2>/dev/null" \
						> "$d/recovery-$tag.bin" 2>/dev/null
				done
				timeout -k 5 20 adb -s "$SER" exec-out 'cat /proc/cmdline' > "$d/recovery-cmdline.txt" 2>/dev/null
				timeout -k 5 20 adb -s "$SER" exec-out 'cat /tmp/recovery.log' > "$d/recovery-last.log" 2>/dev/null
				timeout -k 5 20 adb -s "$SER" exec-out 'getprop 2>/dev/null | grep -E "^\[ro.boot\."' > "$d/recovery-props.txt" 2>/dev/null
				timeout -k 5 20 adb -s "$SER" exec-out 'dd if=/dev/block/by-name/logfs bs=4096 count=16 2>/dev/null' \
					| strings -n 6 > "$d/recovery-logfs.txt" 2>/dev/null
				{
					echo "--- /proc/cmdline ---"; head -c 2000 "$d/recovery-cmdline.txt" 2>/dev/null; echo
					echo "--- logfs（本次启动的 ABL 记录）---"
					grep -aE 'UEFI Ver|Booting Into|Booting from slot|Loading Image (recovery|boot)_[ab]|Boot lun|Recovery:|Fastboot=|LoadImageAndAuth' \
						"$d/recovery-logfs.txt" 2>/dev/null | head -12
				} >> "$d/observe.log" 2>&1
				if grep -qa 'force_normal_boot=0' "$d/recovery-cmdline.txt" 2>/dev/null; then
					printf 'RECOVERY 且 cmdline 含 force_normal_boot=0 ⇒ **ABL 选的 recovery**（查 BCB/槽位状态，不是 Android 失败）\n' > "$d/verdict.txt"
				else
					printf 'RECOVERY（cmdline 未见 force_normal_boot=0）⇒ userspace 侧选择；看 recovery-logfs.txt / recovery-last.log\n' > "$d/verdict.txt"
				fi
				info "★落在 recovery ⇒ 已当场取 cmdline/logfs/recovery.log（$d/），先读 verdict.txt 再下结论"
				return 2
				;;
			fastboot|edl)
				printf 'EARLY_FAIL state=%s（ABL/内核段就退出，未起 Android userspace）\n' "$st" > "$d/verdict.txt"
				info "★早失败：现态 $st（看起来更像真失败；仍要读 misc 排除 BCB）"
				return 3
				;;
			linux)
				printf 'FELL_BACK_LINUX（落到 b 槽 Linux ⇒ 本次没启 Android）\n' > "$d/verdict.txt"
				info "★落回 Linux（b 槽）：本次 reset 没启 Android（active 槽或 BCB 问题）"
				return 4
				;;
		esac
		sleep 10
	done
	printf 'TIMEOUT %ss 内未见 adb（黑屏/硬挂/未枚举，需读 misc + pstoredump）\n' "$OBS_TO" > "$d/verdict.txt"
	info "★${OBS_TO}s 内 adb 未出现：下一步 = EDL 读 misc（BCB?）+ pstoredump（panic?）"
	return 5
}

# pstore_triage：从 Linux 侧读 pstoredump，grep panic/oops（真失败 vs BCB 污染的硬判据）
pstore_triage() {
	local d=$STEPLOG
	local st; st=$(dev_state)
	[ "$st" = linux ] || { info "pstoredump 三分类需要 Linux 侧（当前 $st）"; return 0; }
	# 2026-11-21 lane C 复核：本函数为「抓字节不进 run()」绕开了 APPLY 门 ⇒ 旧实现在 --dry-run 下
	# 也会真读 128 MiB 并打印 `hit=0`（= 把「没执行」显示成「查过且干净」）。属 fail-open，显式跳过。
	if [ "$APPLY" != 1 ]; then
		info "[dry] 跳过 pstoredump 抓取（128 MiB，真执行需 --apply）；判据：命中 0 ⇒ 无内核崩溃"
		return 0
	fi
	# 同 super 头：抓数据不要走 run()（run 的 printf 会混进输出文件；旧文件里首行是 `[run] timeout …`）
	logc "ssh $TAB \"dd if=/dev/disk/by-partlabel/pstoredump bs=1M count=128 | grep -acE 'panic|oops|Unable to handle'\" > $d/pstore-raw.txt"
	timeout -k 5 120 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
		'dd if=/dev/disk/by-partlabel/pstoredump bs=1M count=128 2>/dev/null | grep -acE "panic|oops|Unable to handle"' \
		> "$d/pstore-raw.txt" 2>/dev/null
	local n; n=$(tr -dc '0-9' < "$d/pstore-raw.txt" | head -c 9)
	printf 'hit=%s\n' "${n:-unknown}" > "$d/pstore-grep.txt"
	cat "$d/pstore-grep.txt"
	case "${n:-}" in
		0) info "判据：命中 0 ⇒ 无内核崩溃（卡 userspace）" ;;
		'') warn "pstoredump 未取到（ssh/解析失败）⇒ 三分类**未做**（不是「干净」）" ;;
		*) info "判据：命中 $n ⇒ 内核段真失败（贴原文再定因）" ;;
	esac
}

# ---------------------------------------------------------------- 步骤
S1() {
	step_begin S1
	say "S1) 清 BCB + 槽位置 a + v1 super 在机的首启观察（预期 3–5 min）"
	info "前置：v1 super 已在机（2026-11-19 21:3x 回刷，读回 e3d0d26f…）；super 现态需现场再确认"
	# 2026-11-21：S1 从 fastboot 侧也能跑（BCB 用 fastboot flash misc 清、槽位用 --set-active 切，
	# 属性复位由 --set-active 顺带完成）；只有 Linux 侧才能读 super 头/pstoredump，那两步按现态降级。
	local st_s1; st_s1=$(dev_state)
	if [ "$st_s1" = linux ]; then :; else
		case "$st_s1" in
			fastboot) info "现态 fastboot ⇒ 走 fastboot 侧 S1（清 BCB = flash misc 4 KiB 零；切槽 = --set-active）" ;;
			*) die "S1 需要 linux 或 fastboot（当前 $st_s1）" 3 ;;
		esac
	fi
	# 1) 现态取证
	run 30 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'uname -r; findmnt -no SOURCE,LABEL /'
	run 30 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'qbootctl 2>&1 | head -24; qbootctl -a 2>&1'
	info "判据：Active slot 行；super 现态由下一步首 512 KiB 解析确认（v1 = system_a 5296 MiB）"
	if [ "$(dev_state)" = linux ] && [ "$APPLY" != 1 ]; then
		info "[dry] 之后就绪（只读）：ssh \"dd if=/dev/disk/by-partlabel/super bs=4096 count=128 iflag=direct\" > super-head512k.bin"
	elif [ "$(dev_state)" = linux ]; then
		# ⚠ 抓字节**不要**走 run()：run 会把 `[run] timeout …` 打到 stdout，被 `> 文件` 一起收进去
		# （2026-11-21 复核实测：08:57/08:59 两份 super-head512k.bin 里混进 156 B 命令文本，
		#   `android-super.py list` 因此报 `bad geometry magic 0x00000000`，判据变成假阴性）。
		logc "ssh $TAB \"dd if=/dev/disk/by-partlabel/super bs=4096 count=128 iflag=direct\" > $STEPLOG/super-head512k.bin  (只读)"
		timeout -k 5 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" \
			'dd if=/dev/disk/by-partlabel/super bs=4096 count=128 iflag=direct 2>/dev/null' \
			> "$STEPLOG/super-head512k.bin" 2>/dev/null
	else
		info "现态 $(dev_state)：跳读 super 头 512 KiB（fastboot 读不了分区）—— super 现态以主机登记 sha 为准"
	fi
	if [ "$APPLY" = 1 ] && [ -s "$STEPLOG/super-head512k.bin" ]; then
		# 判据 = 解析 + 首 512 KiB sha 对照登记表（比解析更硬：解析可能对残缺件也「成功」）
		local head_sha
		head_sha=$(sha256sum "$STEPLOG/super-head512k.bin" | cut -d' ' -f1)
		info "super head512k sha256 = ${head_sha:0:16}…（v1=67ff7604… / v3=c6278f8e… / 原厂=12c35980…）"
		logc "super-head512k sha256=$head_sha"
		if ! python3 "$ROOT/scripts/android-super.py" list "$STEPLOG/super-head512k.bin" > "$STEPLOG/super-state.txt" 2>&1; then
			warn "super 头解析失败（$STEPLOG/super-state.txt）⇒ **不要 reset**（fail-closed）"
			return 1
		fi
		head -12 "$STEPLOG/super-state.txt"
		case "$head_sha" in
			67ff7604e59f5b70343846572f492d1d0b405a914fda9e4d86a1982affc47479)
				info "OK   在机 super = v1（= out/android-min-20261118/pkg/super_min.img 首 512 KiB，逐字节）" ;;
			c6278f8e2646d7d07aaea5f309a50e558dcb42e7833615305ac703bd136ce58d)
				info "注意 在机 super = **v3**（v3 slim）⇒ S1「v1 在机」前提不成立，先回刷 v1 再谈首启" ;;
			12c35980e1e809dbb621c6be9dabb51cad777e18fc944bcc4ffec228a611c23d)
				info "注意 在机 super = **原厂**（metadata 区逐字节 = stock）⇒ 已经不是我们的件" ;;
			*) warn "super head512k 既不是 v1/v3/原厂（值见上）⇒ 先搞清在机件再 reset（fail-closed）"; return 1 ;;
		esac
	else
		info "[dry] 之后 python3 scripts/android-super.py list $STEPLOG/super-head512k.bin + head512k sha 对照登记值"
	fi
	# 2) BCB 现状 + 清 0 + 读回
	bcb_read "$STEPLOG/bcb-before.bin"; bcb_judge "$STEPLOG/bcb-before.bin"
	bcb_clear_verify || return 1
	# 2b) boot_a GPT 属性（PITFALLS #695：ABL 上次失败会把它写成 retry=0/unbootable=1）
	ensure_boot_a_attrs || return 1
	# 3) 槽位：Android 必须先 active=a（b 槽 = Linux）
	ensure_active_a || { warn "S1 中止：active 槽不是 a（切槽需 fastboot，见上）—— 不重启、不产生无效样本"; return 1; }
	# 4) 重启并观察（2026-11-21 修：fastboot 侧也能跑本步 —— 切完槽直接 `fastboot reboot` 就启 a 槽）
	case "$(dev_state)" in
		linux)
			run 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=no "$TAB" 'sync; reboot' || \
				info "[dry] 之后：从 fastboot 侧 fastboot -s $SER reboot（或 Linux 下 reboot）" ;;
		fastboot)
			info "设备在 fastboot ⇒ 切槽后直接 fastboot reboot 启 a 槽（ABL 会读 GPT active + 启动 LUN）"
			if [ "$APPLY" = 1 ]; then run 30 fastboot -s "$SER" reboot; else info "[dry] fastboot -s $SER reboot"; fi ;;
		*) info "现态 $(dev_state)：不在 linux/fastboot ⇒ 无法重启观察，先回 Linux 或进 fastboot" ;;
	esac
	observe_android S1; local rc=$?
	if [ "$(dev_state)" = linux ]; then pstore_triage; else info "现态 $(dev_state)：跳过 pstoredump 取证（需 Linux/EDL）"; fi
	case "$rc" in
		0) info "S1 结论：进桌面 ⇒ 之前 3 发失败至少有一部分是 BCB/ boot_a 属性造成的假失败（PITFALLS #695）；把本次的 BCB 与 boot_a byte6 两个读数写进报告后再决定是否还走 S2–S4" ;;
		2) info "S1 结论：又落 recovery ⇒ 先读 misc（bcb_read），若 BCB 非 0 则本次样本无效，重做 S1" ;;
		*) info "S1 结论：起 ZUXOS 动画但不完成（或未进桌面就回落 b 槽）⇒ 复现「首启失败」；2026-11-20 实测这一支在 BCB=0 + boot_a 属性已复位的前提下**仍然发生**，所以继续 S2（metadata）而不是回头再怀疑 BCB" ;;
	esac
	return 0
}

S2() {
	step_begin S2
	say "S2) 回写原厂 metadata.img（8 分片拼装 29 372 416 B；预期 5–8 min）"
	info "目的：排除 H4「metadata 被 erase + super 声明 virtual-ab」"
	info "⚠ 2026-11-21 已知：S2 已于 2026-11-20 20:26 实跑过一次（logs/android-v3-S2-20261120-202620/）："
	info "   写前 metadata-pre.bin sha = a735fbc7…（= 原厂件，逐字节）⇒ 写入是 no-op，a 槽仍失败"
	info "   ⇒ H4 实际上已被排除；本步保留作 sanity/拿新样本，不再指望它能判因"
	require_active_a || { warn "S2 中止：active 槽不是 a（观测会变成「启回了 Linux」）—— 不写盘"; return 1; }
	# 组装（复用 scripts/android-super.py assemble；产物落 ART，不碰 backup/）
	if [ ! -e "$ART/metadata_stock.img" ]; then
		run 120 python3 "$ROOT/scripts/android-super.py" assemble \
			--xml "$ROM/rawprogram_save_persist_unsparse0.xml" --label metadata -o "$ART/metadata_stock.img"
	else
		info "件在位：$ART/metadata_stock.img（29372416 B）"
	fi
	ensure_edl
	live_gpt_gate || return 1
	# 写前先把当前 metadata 段 dump 一份（回退基线）
	run 120 "$QDL" -s ufs -R "$LOADER" read "0/$LBA_METADATA+$METADATA_SECT" "$STEPLOG/metadata-pre.bin"
	qdl_write_verify "$ART/metadata_stock.img" "$LBA_METADATA" "$METADATA_SECT" "metadata" || return 1
	bcb_clear_verify || return 1
	require_active_a || { warn "S2 中止：reset 前 active 不再是 a"; return 1; }
	run 120 "$QDL" -s ufs "$LOADER" reset
	local rc; observe_android S2; rc=$?
	pstore_triage
	[ "$rc" = 0 ] || { warn "S2 观测未达成功判据（rc=$rc，见 $STEPLOG/verdict.txt）⇒ 本步不算通过"; return 1; }
	return 0
}

S3() {
	step_begin S3
	say "S3) 刷原厂 super 对照（8 分片拼装 15 607 586 816 B = 14.54 GiB；预期 14–18 min）"
	info "判据：原厂能进桌面 ⇒ 问题在我们的 super 内容；原厂也不进 ⇒ 问题在 /data/GPT/设备态"
	info "⚠ 2026-11-21 校正：11-21 在机 super = **v1**（head512k 67ff7604… = out/android-min-20261118 首 512 KiB，"
	info "   2026-11-20 20:32 设备侧实测）⇒ S3 判的是「我们精简的 super（v1）vs 原厂」，**不是** v3；"
	info "   v3（51eae107…）在 11-21 的所有 a 槽样本里都不在机，所以「v3 内容问题」至今无样本"
	require_active_a || { warn "S3 中止：active 槽不是 a（reset 后只会启 Linux，观测无效）—— 不写盘"; return 1; }
	if [ ! -e "$ART/super_stock_contig.img" ]; then
		warn "缺件：$ART/super_stock_contig.img（14.54 GiB，稀疏落盘约 12.2 GiB；工作区剩余 $(df -h /home | awk 'NR==2{print $4}')）"
		run 600 python3 "$ROOT/scripts/android-super.py" assemble \
			--xml "$ROM/rawprogram_save_persist_unsparse0.xml" --label super -o "$ART/super_stock_contig.img"
		info "期望尺寸 = 15607586816 B（= 3810446 扇区 × 4096）"
	else
		info "件在位：$ART/super_stock_contig.img"
	fi
	ensure_edl
	live_gpt_gate "$ART/super_stock_contig.img" || return 1
	# 回退基线：当前在机 super 头 512 KiB（快照；全量在机件已在 out/android-min-20261118/pkg/super_min.img）
	run 120 "$QDL" -s ufs -R "$LOADER" read "0/$LBA_SUPER+128" "$STEPLOG/super-head512k-pre.bin"
	qdl_write_verify "$ART/super_stock_contig.img" "$LBA_SUPER" 3810446 "stock-super" || return 1
	bcb_clear_verify || return 1
	require_active_a || { warn "S3 中止：reset 前 active 不再是 a"; return 1; }
	run 120 "$QDL" -s ufs "$LOADER" reset
	local rc; observe_android S3; rc=$?
	pstore_triage
	info "回退：qdl write 0/$LBA_SUPER out/android-min-20261118/pkg/super_min.img（v1，2171264 扇区）"
	# 2026-11-21 lane C 复核：dry-run 下 observe_android 直接 return 0 ⇒ 旧实现据此打印
	# 「原厂 super 能进桌面」结论（未执行被读成通过，fail-open）。结论行只在 --apply 下出现。
	if [ "$APPLY" != 1 ]; then info "[dry] 结论行省略（未真执行，不产生 verdict）"; return 0; fi
	case "$rc" in
		0) info "S3 结论：原厂 super 能进桌面 ⇒ **我们的 v1 super 内容**是变量（需逐分区二分）" ;;
		*) warn "S3 观测未达成功判据（rc=$rc，见 $STEPLOG/verdict.txt）⇒ 「原厂也不进」成立时才能排除 super 内容"
		   info "   注意 rc=4（FELL_BACK_LINUX）先查 active 槽，不能当「原厂失败」用"; return 1 ;;
	esac
	return 0
}

S4() {
	step_begin S4
	say "S4) 二分：v2b（删池/AI/bgmusic，保留 18 个 leaf 包 = 8 741 MiB；预期 8–10 min）"
	info "件：out/android-slim-v2b-20261119/new/super_min_v3.img（98a88ea0…，system_a 5552 MiB）"
	require_active_a || { warn "S4 中止：active 槽不是 a —— 不写盘"; return 1; }
	ensure_edl
	live_gpt_gate "$ROOT/out/android-slim-v2b-20261119/new/super_min_v3.img" || return 1
	qdl_write_verify "$ROOT/out/android-slim-v2b-20261119/new/super_min_v3.img" "$LBA_SUPER" 2237696 "v2b-super" || return 1
	bcb_clear_verify || return 1
	require_active_a || { warn "S4 中止：reset 前 active 不再是 a"; return 1; }
	run 120 "$QDL" -s ufs "$LOADER" reset
	local rc; observe_android S4; rc=$?
	pstore_triage
	info "二分读法：v2b 成功 ⇒ 18 个 leaf 包不是原因（删除池/AI 才是）；v2b 失败 ⇒ 继续「只占位不删」臂"
	[ "$rc" = 0 ] || { warn "S4 观测未达成功判据（rc=$rc，见 $STEPLOG/verdict.txt）⇒ 本步不算通过"; return 1; }
	return 0
}

S5() {
	step_begin S5
	local want=$ART/boot-ttygs0-boot.img
	local wvnd=$ART/boot-ttygs0-vendor_boot.img
	local src=$ROM/boot.img
	local srcv=$ROM/vendor_boot.img
	say "S5) 日志通道：console=ttyGS0 的 boot 件（boot v4 + vendor_boot v4 改写器都已就位）"
	info "件：$want（源 = $src，header v4 / header_size=1584 / cmdline 原为空）"
	info "件：$wvnd（源 = $srcv，VNDRBOOT v4 / header_size=2128 / cmdline 111 B，原含 console=ttynull）"
	info "造件与验收：archive/20261219-reports-old/bootimg-v4-cmdline-20261120.md（2026-11-21 增量：vendor_boot 支持 + --selftest）"

	if [ ! -e "$wvnd" ]; then
		info "vendor_boot 侧件缺（$wvnd）——若需排查「ABL 只取 vendor_boot 侧 cmdline」，主机侧一键造："
		info "  timeout -k 5 300 python3 scripts/boot-img-cmdline.py $srcv --append 'console=ttyGS0' -o $wvnd"
		info "  ⚠ vendor_boot 侧**没有零写盘通道**（fastboot boot 只带 boot.img）⇒ 用它必须刷 vendor_boot_a（写盘、需知情）"
	elif [ "$APPLY" = 1 ]; then
		run 120 python3 "$ROOT/scripts/boot-img-cmdline.py" "$wvnd" --show
		run 300 python3 "$ROOT/scripts/boot-img-cmdline.py" "$wvnd" --verify
		info "vendor_boot 侧件已核（仅取证/备刷；本轮 S5 不刷它）"
	fi

	if [ ! -e "$want" ]; then
		warn "S5 不可用（缺件）：$want 不在位"
		info "解释：S5 需要「原厂 boot.img 的 cmdline 追加 console=ttyGS0」的零写盘件。"
		info "      原厂件是 Android boot image **header v4**（96 MiB）；v4 的 cmdline 在 header 偏移 44、长 1536，"
		info "      改写 = 整文件拷贝 + 只改这 1536 B 窗口（kernel/ramdisk/boot signature/VBmeta 尾区逐字节不变、总长不变）。"
		info "造件（主机侧、不碰设备；造完 preflight/S5 都按 O_DIRECT sha 核）："
		info "  timeout -k 5 300 python3 scripts/boot-img-cmdline.py $src --append 'console=ttyGS0' -o $want"
		info "⇒ 不造件就把 S5 从本轮摘掉（不写盘、不 reset；S1–S4 照走）"
		return 0
	fi

	local sz show
	sz=$(stat -c%s "$want")
	info "件已在位：$want（$sz B）"
	info "sha256（O_DIRECT）= $(sha_direct "$want")"
	if [ "$APPLY" = 1 ]; then
		show=$(timeout -k 5 120 python3 "$ROOT/scripts/boot-img-cmdline.py" "$want" --show 2>&1) || {
			warn "S5 核件失败：--show 退出非 0"; return 1; }
		printf '%s\n' "$show" > "$STEPLOG/bootimg-show.txt"
		printf '%s\n' "$show" | grep -qF 'console=ttyGS0' || {
			warn "S5 核件失败：cmdline 里没有 console=ttyGS0（$STEPLOG/bootimg-show.txt）"; return 1; }
		# 结构往返自检（v4：窗口外必须逐字节全等）
		run 300 python3 "$ROOT/scripts/boot-img-cmdline.py" "$want" --verify
		info "上机（零写盘；需人确认）。**fastboot 是否接受 v4 + AVB hash 失配件 = 需上机项**："
		run 300 fastboot -s "$SER" boot "$want"
		logc "cat /dev/ttyACM0 > $STEPLOG/serial.log  (900 s)"
		timeout -k 5 900 cat /dev/ttyACM0 > "$STEPLOG/serial.log"
	else
		info "[dry] 核件（--apply 时才跑）：python3 scripts/boot-img-cmdline.py $want --show | grep console=ttyGS0 ; --verify"
		info "[dry] 上机（零写盘）：timeout -k 5 300 fastboot -s $SER boot $want"
		info "[dry] 抓日志：timeout -k 5 900 cat /dev/ttyACM0 > $STEPLOG/serial.log"
	fi
	info "判据（缺一不算成功）："
	info "  ① fastboot boot 返回 OKAY（不认 ⇒ 记「需上机项未通过」，不改本仓代码去臆测）"
	info "  ② 串口出现内核 log 或 Android init 输出（ttyGS0）"
	info "  ③ 否则回退 pstoredump 通道（本脚本 pstore_triage）"
	info "风险 1：cmdline 改动 ⇒ boot 的 AVB hash descriptor 失配（vbmeta 是 OEM 私钥签名，本仓不能重签；"
	info "        generic_kernel 描述符仍 MATCH）⇒ 只有解锁 + verity logging 才可能接受。"
	info "风险 2：v4 的真 cmdline 还在 vendor_boot.img（实测 'console=ttynull qcom_geni_serial.con_enabled=0'），"
	info "        若 ABL 只取 vendor_boot 侧 cmdline，则 boot.img 侧追加无效 ⇒ 同样属需上机项。"
	return 0
}

# ---------------------------------------------------------------- main
preflight
if [ "$APPLY" = 1 ]; then
	# 设备锁：串行化所有触设备的动作（scripts/lib-device-lock.sh 单一真源）
	. "$ROOT/scripts/lib-device-lock.sh"
	device_lock_acquire 2>/dev/null || warn "设备锁未取到（并发上机有风险）"
fi

say "计划：MODE=$MODE  steps=$STEPS  serial=$SER  readback=$READBACK  observe=${OBS_TO}s"
printf '   S1 清 BCB+槽位+首启观察   S2 原厂 metadata   S3 原厂 super   S4 v2b 二分   S5 日志通道(ttyGS0 件)\n'

fail=0
for s in S1 S2 S3 S4 S5; do
	want_step "$s" || continue
	"$s" || { fail=1; warn "$s 未通过判据（归档 $STEPLOG）"; break; }
done

if [ "$fail" = 0 ]; then
	say "全部所选步骤走完（MODE=$MODE）"
	[ "$APPLY" = 0 ] && info "这是 dry-run：没有写任何设备。真执行 = 加 --apply（需人确认）。"
	exit 0
fi
exit 1
