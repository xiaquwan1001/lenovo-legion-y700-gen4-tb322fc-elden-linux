#!/bin/bash
# d23-kdump-run.sh — D23 崩溃取证通道：kdump 可行性实测的一条链（主机侧驱动，默认 --dry-run）
#
# 为什么有这个脚本（2026-12-01，用户裁决「现在就测，测不到就不要了」）：
#   D23 的 A 案（kdump/crashkernel）此前只有口径、没有可执行件。ramoops/pstore 路线已证否
#   （`device/archive/20261219-reports-old/evidence-channel-20261126.md`：本机 DDR 内容不跨复位存活，ECC 780/780 不可恢复），
#   kexec 跳转链本身在 2026-10-24 已证能到用户态（`device/archive/20261219-reports-old/kexec-target-boots-20261024.md`）。
#   剩下的只是「把 crashkernel= 预留 + kdump-tools 装载 + 触发 panic + 回读 vmcore」串成一条链，
#   并且**每一步都能先离线看到命令序列**（--dry-run），避免到设备窗口才发现少一步。
#
# 用法：
#   forensic/scripts/d23-kdump-run.sh                      # = --dry-run（默认，只打印，绝不碰设备）
#   forensic/scripts/d23-kdump-run.sh --dry-run            # 同上；退出码 = 0 表示命令序列完整可跑
#   forensic/scripts/d23-kdump-run.sh --preflight          # 只跑主机侧预检（镜像 sha/cmdline + 工具路径），不碰设备
#   forensic/scripts/d23-kdump-run.sh                      # = --dry-run --phase all：一次打印全部 ①–⑥ 的命令序列
#   forensic/scripts/d23-kdump-run.sh --go --phase deploy  # ①②③④⑤：投放 + 装包 + 写配置 + kdump-config load
#   forensic/scripts/d23-kdump-run.sh --go --phase trigger # ⑥：kexec_crash_loaded 复核 → 触发 panic → 等回来 → 回读 vmcore
#   forensic/scripts/d23-kdump-run.sh --go                 # deploy + trigger（一次跑完整链；触发前不再问）
#   forensic/scripts/d23-kdump-run.sh --no-bl              # 跳过「Linux → bootloader」那一步（人已经把设备交在 BL）
#   forensic/scripts/d23-kdump-run.sh --skip-install       # 设备上 kdump-tools 已装好（④⑤ 照跑）
#   SER=<SN> TAB=root@192.168.7.1 IMAGE=... BOOT_WAIT=240 ... forensic/scripts/d23-kdump-run.sh --go
#
# 六个阶段（与任务书的 ①–⑥ 一一对应）：
#   ① deploy.boot    主机 `fastboot boot` 那个只加 crashkernel=512M 的零写盘件（不刷任何槽）
#   ② deploy.crashk  轮询 SSH 回来 + 断言 /sys/kernel/kexec_crash_size = 512M（536870912 B）
#   ③ deploy.install apt-get install -y kexec-tools kdump-tools makedumpfile（设备侧，写动作）
#   ④ deploy.config  写设备 /etc/default/kdump-tools（USE_KDUMP=1 / KDUMP_KERNEL / KDUMP_COREDIR…）
#   ⑤ deploy.load    kdump-config load + 断言 kexec_crash_loaded=1 且 kexec_crash_size>0
#   ⑥ trigger        echo c > /proc/sysrq-trigger → 等复位回来 → 回读 /var/crash/<ts>/ 并判 vmcore
#
# ★ 字段名与产物名以**设备上那份 kdump-config 为准**（2026-12-01 读主机同源件 /usr/sbin/kdump-config，
#   kdump-tools 1:1.10.7 的 Debian/Ubuntu 口径，与设备上待装的 1:1.10.7 同系列）：
#     · `KDUMP_SAVEDIR` / `KDUMP_KERNELVER` / `KDUMP_IMMEDIATE_REBOOT` **不是本版本的字段**
#       （本仓任务书沿用的是 crashkernel 生态另一支的命名）。本版本真字段 =
#       `KDUMP_COREDIR`（默认 /var/crash，等价 KDUMP_SAVEDIR）、`KDUMP_FAIL_CMD="reboot -f"`
#       （默认即 reboot -f，等价 KDUMP_IMMEDIATE_REBOOT=1），内核版本无独立字段
#       —— 由 KDUMP_KERNEL/KDUMP_INITRD 直接指到 $(uname -r) 对应的 /boot 件。
#     · 产物名默认**不是** `vmcore`：makedumpfile 在位时 = `<KDUMP_COREDIR>/<ts>/dump.<ts>.dumpfile`
#       （+ `dmesg.<ts>`），makedumpfile 失败/缺位回落 `cp` 时 = `vmcore-incomplete` 改名成的
#       `vmcore.<ts>`。⇒ 判据用「该目录里 ELF64 core 文件」而不是硬编码 `vmcore`（详见报告 §1）。
#
# 纪律（全局规则 3/14 + PITFALLS #371/#584/#650/#658/#800）：
#   * 默认 --dry-run；碰设备必须显式 --go。--go 前置：SER 非空、设备锁可获取。
#   * 设备访问全程持 device/scripts/lib-device-lock.sh 的锁（fd 9）；fastboot 一律经 lib-fastboot.sh 的
#     fbx（= `timeout -k 2 $FBTO fastboot -s $SER`，输出先落文件再读、绝不进管道）；
#     ssh 一律经 lib-fastboot.sh 的 sshc（BatchMode + ConnectTimeout + ServerAlive*）。
#   * 上机前先过 fborphans + fbprobe（#658 通道独占）；走软路径进 BL 后先 reboot-bootloader 再 boot（#650）。
#   * 写设备文件只走 device/scripts/device-ctl put（scp + 两侧 sha256 + 原子 mv，#800），不用 `ssh 'cat > f'`。
#   * 一条 shell 里不同时出现 ssh 与 fastboot（#585/#584：板子进 BL 后已建立的 TCP 会重传 ~15 min）。
#
# 退出码：0 通过；2 用法错误；3 --go 缺前置（SER/镜像/工具）；4 预检失败（镜像 sha/cmdline 不对）；
#   5 fastboot boot 未 OKAY；6 ② crashkernel 预留失败（**否证条件 1**）；7 ③ 装包失败；
#   8 ④⑤ kdump-config load 失败或 kexec_crash_loaded≠1（**否证条件 2**）；
#   9 ⑥ 触发后证据不回（**否证条件 3/4** 的候选，判读见报告）。
set -uo pipefail

ROOT=${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd)}
SER=${SER:-${ELDEN_SERIAL:-$(timeout -k 2 5 fastboot devices 2>/dev/null | awk '$2=="fastboot"{print $1; exit}')}}
TAB=${TAB:-root@192.168.7.1}
export SER TAB
# 默认镜像 = 任务书命名件（device/out/ 一级）。★ 上机窗口若要跑**全量** check-doctor，先按报告 §6 把它临时移出 device/out/ 一级
# 或用本变量指到目录侧副本：§5d 只扫 device/out/ 一级的 boot-elden-vk*.img，会把这个「非新构建」的派生件当新构建判红。
IMAGE=${IMAGE:-$ROOT/device/out/d23-kdump-20261201/boot-elden-vk199-crashkernel.img}
IMAGE_SHA=${IMAGE_SHA:-e326fd0b6aa14d1ab9e0ee541f0f982a1fe00a3fb0c097f3e8150183ea7c86ce}
BASE_SHA=${BASE_SHA:-90bbd750f771d70e02a1659a1eb6618e67644665f17a6c1dd5bc3ea3bc99f97f}
BASE_IMAGE=${BASE_IMAGE:-$ROOT/device/out/boot-elden-vk199.img}   # 原件（sha 必须不变；本任务只读它）
CRASHK_BYTES=${CRASHK_BYTES:-536870912}          # 512 MiB（cmdline 写的是 crashkernel=512M）
BL_WAIT=${BL_WAIT:-150}       # Linux → fastboot 预算（PITFALLS #712 实测 ~21 s）
BOOT_WAIT=${BOOT_WAIT:-300}   # fastboot boot → SSH 回来预算（autotest 实测 ~21 s，留足 initramfs 余量）
APTS_WAIT=${APTS_WAIT:-100}   # ssh 存活但 apt 未就绪的额外等待预算
DUMP_WAIT=${DUMP_WAIT:-900}   # panic → 转储 → 复位回来预算（14 GiB RAM 走慢盘转储可能要几分钟）
PKG=${PKG:-"kexec-tools kdump-tools makedumpfile"}
DEVC="$ROOT/device/scripts/device-ctl"
DEVKDEF=/etc/default/kdump-tools
LOCAL_KDEF=""
LOGD=${LOGD:-}
GO=0; PHASE=all; NOBL=0; SKIP_INSTALL=0; PREFLIGHT_ONLY=0
DRY=1

die() { printf '%s\n' "$*" >&2; exit "${2:-2}"; }
say() { printf '[d23] %s\n' "$*" >&2; }
ts() { date -u +%Y%m%dT%H%M%SZ; }

# ---------------------------------------------------------------- 参数
while [ $# -gt 0 ]; do
	case "$1" in
		--go) GO=1; DRY=0 ;;
		--dry-run) GO=0; DRY=1 ;;
		--preflight) PREFLIGHT_ONLY=1 ;;
		--phase) PHASE=${2:?--phase 需要 deploy|trigger|all}; shift ;;
		--no-bl) NOBL=1 ;;
		--skip-install) SKIP_INSTALL=1 ;;
		--image) IMAGE=${2:?--image 需要路径}; shift ;;
		--pkg) PKG=${2:?--pkg 需要包名串}; shift ;;
		-h|--help) sed -n '2,60p' "$0"; exit 0 ;;
		*) die "未知参数 $1（--help）" 2 ;;
	esac
	shift
done
case "$PHASE" in deploy|trigger|all) : ;; *) die "--phase 只接受 deploy|trigger|all（收到 $PHASE）" 2 ;; esac
[ $GO -eq 1 ] && DRY=0

# ---------------------------------------------------------------- 输出落点
# dry-run 不落盘（可反复跑、可接 doctor 子门）；--go 时每条命令与回显都进 device/out/d23-kdump/<ts>/（事后判读用）。
if [ $DRY -eq 0 ] && [ -z "$LOGD" ]; then
	LOGD=$ROOT/device/out/d23-kdump/$(ts)
	mkdir -p "$LOGD" || die "建不了日志目录 $LOGD" 3
fi
CMDLOG=${LOGD:+$LOGD/cmd.log}
logline() { [ -n "$CMDLOG" ] || return 0; printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$CMDLOG"; }

# ---------------------------------------------------------------- 换代判据与回读命令
# 复位/换启动判据（lib-wait.sh wait_boot_capture 同源）：boot_id 每启动唯一 + uptime 变小。
# 比裸比较 /proc/cmdline 多一层分辨力：同 cmdline 的 **kexec 热跳转**（kdump 目标内核就是这种）
# 靠 boot_id 变 + uptime 归零才能和「根本没重启」区分开。
# 单一来源：下面两个命令串在 dry-run 里逐字打印，--go 时逐字执行（两套口径 = 未来的假成功）。
BOOTID_CMD='cat /proc/sys/kernel/random/boot_id'
UPTIME_CMD='cut -d. -f1 /proc/uptime'
READBACK_CMD='set -u
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "UPTIME_S=$(cut -d. -f1 /proc/uptime)"
echo "CMDLINE=$(cat /proc/cmdline)"
echo "KEXEC_CRASH_SIZE=$(cat /sys/kernel/kexec_crash_size)"
echo "KEXEC_CRASH_LOADED=$(cat /sys/kernel/kexec_crash_loaded)"
echo "--- /var/crash ---"
ls -lR /var/crash 2>&1 | head -40
echo "--- 产物识别（判据 = ELF64 core）---"
find /var/crash -mindepth 2 -maxdepth 2 -type f 2>/dev/null | sort | while read -r f; do
	printf "FILE\t%s\t%s\t%s\n" "$f" "$(wc -c <"$f")" "$(file -b "$f" 2>/dev/null | cut -c1-70)"
done
echo "--- 最新 dump 件前 64 字节（ELF 头 = 7f 45 4c 46）---"
LATEST=$(find /var/crash -mindepth 2 -maxdepth 2 -type f \( -name "dump.*" -o -name "vmcore*" \) 2>/dev/null | sort | tail -1)
echo "LATEST=$LATEST"
if [ -n "$LATEST" ]; then od -An -tx1 -N64 "$LATEST" | sed "s/^/HEX: /"; fi
echo "--- 本次启动（复位后内核）的 kdump/kexec 相关 dmesg ---"
dmesg | grep -iE "kdump|kexec|crash|vmcore" | tail -20 | sed "s/^/DMESG: /"
echo "--- 上次启动（= panic + 转储那一次）的服务日志 ---"
journalctl -b -1 -u kdump-tools -u kdump-tools-dump --no-pager 2>&1 | tail -30 | sed "s/^/JOURNAL-1: /"
'

# ---------------------------------------------------------------- 库（timeout/锁/BatchMode 全部复用）
. "$ROOT/device/scripts/lib-fastboot.sh"   # 内部先 source lib-hosttools.sh：FB_BIN 解析 + fbx/sshc/fbdevices/fbprobe/wait_ssh_up
[ -n "${FB_BIN:-}" ] || say "⚠ 主机没解析到 fastboot（PATH 与 ~/.local/opt/platform-tools 都没有）；--dry-run 不阻塞，--go 会拦"

# ---------------------------------------------------------------- 三个执行原语
# dev <超时> <远端命令>   —— 唯一碰设备的 ssh 入口（dry-run 只打印；timeout -k 包住；落 cmd.log）
dev() {
	local t=$1 cmd=$2 rc
	if [ $DRY -eq 1 ]; then
		printf '[dry-run] #ssh %s\n' "$TAB"
		printf '%s\n' "$cmd" | sed 's/^/[dry-run] | /'
		return 0
	fi
	logline "ssh -n $TAB :: $cmd"
	# 远端输出**先整块落文件**再打印（口径同 lib-fastboot.sh 的 fbx：#584 不让 sed/head 提前退出
	# 把 SIGPIPE 打断采集；device-ctl 的 rrun 也是 timeout+ssh 直连同口径）。
	local out; out=$(timeout -k 5 "$t" ssh -n $SSH_OPTS "$TAB" "$cmd" 2>&1); rc=$?
	printf '%s\n' "$out" | sed 's/^/[dev] /'
	[ -n "$CMDLOG" ] && printf '%s\n' "$out" >>"$CMDLOG" && printf '[%s] rc=%s\n' "$(date '+%F %T')" "$rc" >>"$CMDLOG"
	return $rc
}
# host <说明> <命令...>   —— 主机侧命令（dry-run 只打印）
host() {
	local note=$1; shift
	if [ $DRY -eq 1 ]; then
		printf '[dry-run] #host %s\n[dry-run] $ %s\n' "$note" "$*"
		return 0
	fi
	logline "host :: $*"
	printf '[host] $ %s\n' "$*"
	"$@" 2>&1 | sed 's/^/[host] /'
	return "${PIPESTATUS[0]}"
}
# fbx2 <说明> <fastboot 子命令...>  —— fastboot 只经 fbx（输出落文件再读，#584）
fbx2() {
	local note=$1; shift
	if [ $DRY -eq 1 ]; then
		printf '[dry-run] #host %s\n[dry-run] $ timeout -k 2 %s %s -s %s %s   # 输出先落文件再读，绝不进管道（#584）\n' \
			"$note" "${FBTO:-30}" "${FB:-fastboot}" "$SER" "$*"
		return 0
	fi
	logline "fastboot -s $SER :: $*"
	local rc=0
	fbx "$@" || rc=$?
	printf '%s\n' "$_FB_OUT" | sed 's/^/[fb] /'
	return $rc
}
# put <本地> <设备绝对路径> <mode>  —— 写设备文件只走 device-ctl put（#800）
put() {
	local src=$1 dst=$2 mode=$3
	if [ $DRY -eq 1 ]; then
		printf '[dry-run] #host device-ctl put（scp + 两侧 sha256 + 原子 mv，#800）\n[dry-run] $ %s put %s %s --mode %s\n' \
			"$DEVC" "$src" "$dst" "$mode"
		return 0
	fi
	logline "device-ctl put $src $dst --mode $mode"
	timeout -k 10 120 "$DEVC" put "$src" "$dst" --mode "$mode" 2>&1 | sed 's/^/[put] /'
	return "${PIPESTATUS[0]}"
}

# ---------------------------------------------------------------- ④ 配置文件（真源 = 本函数，唯一一处）
gen_kdump_defaults() {
	cat <<'KEOF'
# /etc/default/kdump-tools — D23 kdump 可行性实测（forensic/scripts/d23-kdump-run.sh 生成，2026-12-01）
# 字段名以本版本 kdump-config（Debian/Ubuntu kdump-tools 1.10.7 系列）为准：
#   KDUMP_SAVEDIR / KDUMP_KERNELVER / KDUMP_IMMEDIATE_REBOOT 在本版本**不存在**，
#   等价物 = KDUMP_COREDIR / KDUMP_KERNEL|KDUMP_INITRD 直指 $(uname -r) 的 /boot 件 / KDUMP_FAIL_CMD。
USE_KDUMP=1

# crash 内核 = 当前在跑的那套（boot.img 里的 Image.gz 会被解到 /boot/Image，initramfs 见 ②③ 的自检输出）
KDUMP_KERNEL=/boot/Image
KDUMP_INITRD=/boot/initrd.img

# vmcore 落盘目录（= 任务书里的 KDUMP_SAVEDIR=/var/crash）
KDUMP_COREDIR=/var/crash

# 转储失败也要复位（等价任务书的 KDUMP_IMMEDIATE_REBOOT=1；本版本默认即 reboot -f，这里写明）
KDUMP_FAIL_CMD="reboot -f"

# 转储本身失败/成功之后由 kdump-tools-dump.service 走正常关机→复位；
# 主机侧的复位判据见 forensic/scripts/d23-kdump-run.sh 头注（15 s 内复位且 /var/crash 空 = 否证条件 3）
KDUMP_DUMP_DMESG=1
MAKEDUMP_ARGS="-c -d 31"
KEOF
}

# ---------------------------------------------------------------- 预检（主机侧，不碰设备）
preflight() {
	say "—— 预检（主机侧，不碰设备）——"
	local rc=0
	[ -f "$IMAGE" ] || { say "❌ 镜像不存在：$IMAGE"; return 4; }
	local got
	got=$(timeout -k 5 180 sha256sum "$IMAGE" | cut -d' ' -f1) || { say "❌ 算不了 sha256"; return 4; }
	say "image      : $IMAGE"
	say "img_sha256 : $got"
	[ "$got" = "$IMAGE_SHA" ] || { say "❌ 新件 sha 与登记值不符（$IMAGE_SHA）⇒ 重出该件（报告 §2 的重建命令）"; rc=4; }
	if [ -f "$BASE_IMAGE" ]; then
		local basegot
		basegot=$(timeout -k 5 180 sha256sum "$BASE_IMAGE" | cut -d' ' -f1)
		say "base_sha256: $basegot  （$BASE_IMAGE；登记值 $BASE_SHA）"
		[ "$basegot" = "$BASE_SHA" ] || { say "❌ 原件 sha 变了（不该发生：本任务是零写盘派生）"; rc=4; }
	fi
	# cmdline 回读：必须含 crashkernel=512M，且不含任何 kdump-config 会带给 crash 内核的坏 token
	local cmdl
	cmdl=$(timeout -k 5 90 python3 "$ROOT/device/scripts/boot-img-cmdline.py" "$IMAGE" 2>/dev/null \
		| awk -F': ' '/^cmdline/{print $2}')
	say "cmdline    : $cmdl"
	case " $cmdl " in *" crashkernel=512M "*) : ;; *) say "❌ cmdline 里没有 crashkernel=512M"; rc=4 ;; esac
	case " $cmdl " in *" elden_root=LABEL=linux "*) : ;; *) say "⚠ cmdline 无 elden_root=LABEL=linux ⇒ 可能挂不上现盘根（autotest 同判据）";; esac
	[ $rc -eq 0 ] || return $rc
	say "工具：device-ctl=$([ -x "$DEVC" ] && echo ok || echo MISSING)  fastboot=${FB_BIN:-MISSING}  lock=$($ROOT/device/scripts/device-lock.sh --status 2>&1)"
	return 0
}

# ---------------------------------------------------------------- 主链
say "mode=$([ $DRY -eq 1 ] && echo 'dry-run（只打印）' || echo 'GO（真碰设备）')  phase=$PHASE  SER=$SER TAB=$TAB"
[ -n "$LOGD" ] && say "日志目录：$LOGD"

preflight || die "预检失败 ⇒ 不动设备" 4
if [ $PREFLIGHT_ONLY -eq 1 ]; then
	say "✅ 预检通过（--preflight：到此为止，未碰设备）"
	exit 0
fi
if [ $DRY -eq 0 ]; then
	[ -n "$SER" ] || die "--go 需要 SER=<SN>（#371：禁止裸 fastboot）" 3
	[ -n "${FB_BIN:-}" ] || die "--go 需要主机 fastboot（lib-hosttools.sh 没解析到）" 3
	# 设备锁：--go 全程持有（fd 9，子进程继承）。dry-run 不自锁，避免 doctor/CI 被拖住。
	. "$ROOT/device/scripts/lib-device-lock.sh"
	device_lock_acquire || die "设备锁未获取（另一 agent 持有？）" 3
	printf 'holder pid=%s cmd=d23-kdump-run phase=%s\n' "$$" "$PHASE" > "${DEVICE_LOCK:-/tmp/elden-device-root_192_168_7_1.lock}" 2>/dev/null || true
	say "设备锁已持有（$DEVICE_LOCK）"
fi

# ① Linux → BL → fastboot boot 零写盘投放（复用 lib-soft-bootloader + fbx，口径同 to-fastboot.sh）
phase_deploy_boot() {
	say "① 投放（零写盘 fastboot boot，不碰任何槽）"
	# 先判后动（口径同 autotest-cycle.sh 的 state()）：设备已在 fastboot 时**不能**再发
	# `systemctl reboot bootloader`（BL 里没有 systemd，那条 ssh 只会白等一个 SSH 超时）。
	if [ $NOBL -eq 0 ] && [ $DRY -eq 0 ] && fbdevices "$SER"; then
		say "① 设备已在 fastboot($SER) ⇒ 跳过「Linux → BL」（等价 --no-bl）"
		NOBL=1
	fi
	if [ $NOBL -eq 0 ]; then
		host "Linux → bootloader（PITFALLS #712：reboot bootloader 软路径，实测 ~21 s）" \
			timeout -k 10 $((BL_WAIT + 90)) "$ROOT/device/scripts/to-bootloader.sh"
		if [ $DRY -eq 0 ]; then
			wait_fastboot "$BL_WAIT" "$SER" || die "$BL_WAIT s 内没等到 fastboot($SER) ⇒ 查线/供电，或改用 --no-bl（人已交在 BL）" 5
			host "ABL 重初始化（#650：软复位后直接 boot 出过黑屏+崩坏）" true
			fbx2 "reboot-bootloader" reboot-bootloader || die "reboot-bootloader 失败 rc=$?（#650）" 5
			wait_fastboot "$BL_WAIT" "$SER" || die "reboot-bootloader 后 fastboot($SER) 未回" 5
		fi
	fi
	if [ $DRY -eq 0 ]; then
		local orph; orph=$(fborphans)
		[ "$orph" = 0 ] || die "本机有 $orph 个 fastboot 进程 ⇒ 先清孤儿再上机（#658）" 5
		fbprobe || die "通道不可用（5 s 内 getvar product 无回显，#658）" 5
	fi
	fbx2 "零写盘投放测试件" boot "$IMAGE" || die "fastboot boot 未 OKAY rc=$?（AVB 失配会被拒；本件只走这条路，不刷写）" 5
	say "已投放；下一步等 SSH 回来（不在此处再发 fastboot，#585）"
}

# ② SSH 回来 + crashkernel 预留判据
phase_deploy_crashk() {
	say "② 等 SSH 回来 + 断言 kexec_crash_size = $CRASHK_BYTES"
	if [ $DRY -eq 1 ]; then
		printf '[dry-run] #host wait_ssh_up %s 3      # 一有响应就返回（lib-fastboot.sh）\n' "$BOOT_WAIT"
	else
		wait_ssh_up "$BOOT_WAIT" 3 || die "$BOOT_WAIT s 内 SSH 没回来：若 fastboot 里还能看到 $SER ⇒ 投放核起不来/回落 BL；都没有 ⇒ 需人工（boot_b 未被改动）" 5
	fi
	dev 30 'set -u
echo "UTS=$(uname -r)"
echo "CMDLINE=$(cat /proc/cmdline)"
echo "BOOT_ID=$(cat /proc/sys/kernel/random/boot_id)"
echo "UPTIME_S=$(cut -d. -f1 /proc/uptime)"
SZ=$(cat /sys/kernel/kexec_crash_size)
echo "KEXEC_CRASH_SIZE=$SZ"
echo "KEXEC_CRASH_LOADED=$(cat /sys/kernel/kexec_crash_loaded)"
echo "MEMORY_MIB=$(sed -n "s/^MemTotal:[[:space:]]*\([0-9]*\) kB$/\1/p" /proc/meminfo | awk "{printf \"%.1f\", \$1/1048576}")"
dmesg | grep -iE "crashkernel|Reserved|kexec" | tail -20 | sed "s/^/DMESG: /"
ls -l /boot | sed -n "1,20p" | sed "s/^/BOOT: /"
[ -f /proc/config.gz ] && zcat /proc/config.gz | grep -E "^CONFIG_(CRASH_DUMP|PROC_VMCORE|KEXEC|KEXEC_FILE|KDUMP_TRANSPARENT)" | sed "s/^/CFG: /"
ls -l /lib/modules/$(uname -r)/vmlinuz /lib/modules/$(uname -r)/Image /boot/vmlinuz-$(uname -r) /boot/Image /boot/initrd.img-$(uname -r) /boot/initrd.img 2>&1 | sed "s/^/KERNELFILE: /"
' || die "② 采集失败（ssh 通了但命令非 0）" 6
	if [ $DRY -eq 0 ]; then
		local sz
		sz=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" 'cat /sys/kernel/kexec_crash_size' 2>/dev/null | tr -dc "0-9")
		say "② 读数：kexec_crash_size=$sz（期望 $CRASHK_BYTES）"
		[ "${sz:-0}" -gt 0 ] || die "② 否证条件 1：crashkernel 预留失败（kexec_crash_size=0）⇒ D23 A 案测不到" 6
		[ "${sz:-0}" = "$CRASHK_BYTES" ] || say "⚠ kexec_crash_size=$sz ≠ $CRASHK_BYTES（内核按对齐/低地址约束取整；只要 >0 就不算否证，但要在报告里写明实际值）"
	fi
}

# ③ 装包
phase_deploy_install() {
	if [ $SKIP_INSTALL -eq 1 ]; then say "③ 跳过（--skip-install）"; return 0; fi
	say "③ 设备装包：$PKG"
	# 先验 apt 后验 ssh：sshd 比网络栈先起，「ssh 通但 apt 拿不到锁」窗口最长 100 s（报告 §5）
	dev 300 'set -u
# apt 的 rc 单独落变量再打（PITFALLS #669：`cmd | tail` 之后的 $? 是管道的 rc，不是 apt 的）
apt-get install -y '"$PKG"' > /tmp/d23-apt.log 2>&1
echo "APT_RC=$?"
tail -25 /tmp/d23-apt.log
command -v kdump-config || echo "MISSING: kdump-config"
command -v kexec        || echo "MISSING: kexec"
command -v makedumpfile || echo "MISSING: makedumpfile（→ 产物名会是 vmcore.<ts>，不是 dump.<ts>）"
kdump-config show 2>&1 | sed "s/^/KSHOW: /"
' || die "③ 装包失败（APT_RC≠0 / 命令缺失）⇒ 否证条件 2 的前件" 7
	if [ $DRY -eq 0 ]; then
		local apt_rc
		apt_rc=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" 'sed -n "s/^APT_RC=//p" /tmp/d23-apt.log 2>/dev/null | tail -1' 2>/dev/null | tr -dc '0-9')
		say "③ 读数：APT_RC=${apt_rc:-未知}"
		[ "${apt_rc:-1}" = 0 ] || die "③ 否证条件 2 前件：apt-get install 的 rc=$apt_rc ⇒ 设备上装不起 kdump-tools，D23 A 案无法验证（先修 apt/网络，别判路线）" 7
	fi
}

# ④ 写 /etc/default/kdump-tools（device-ctl put：两侧 sha256 + 原子 mv，#800）
phase_deploy_config() {
	say "④ 写设备 $DEVKDEF（真字段名见脚本头注）"
	local src
	if [ $DRY -eq 1 ]; then
		src='<临时文件>'
		printf '[dry-run] #host 生成 %s 内容如下：\n' "$DEVKDEF"
		gen_kdump_defaults | sed 's/^/[dry-run] | /'
	else
		src=$LOGD/kdump-tools.defaults
		gen_kdump_defaults > "$src" || die "生成配置失败" 8
		say "本机件：$src（sha=$(sha256sum "$src" | cut -c1-16)…）"
	fi
	put "$src" "$DEVKDEF.new" 644 || die "④ 写 $DEVKDEF.new 失败（#800 判据 = 两侧 sha256 一致）" 8
	dev 30 'set -u
# 备份原件 → 原子换上 → 复核（POSIX sh，设备侧写法）
[ -f '"$DEVKDEF"' ] && cp -a '"$DEVKDEF"' '"$DEVKDEF"'.d23-bak || true
mv -f '"$DEVKDEF"'.new '"$DEVKDEF"' || exit 1
echo "--- /etc/default/kdump-tools (生效版) ---"
grep -vE "^[[:space:]]*#|^[[:space:]]*$" '"$DEVKDEF"'
sha256sum '"$DEVKDEF"'
' || die "④ 换上配置失败" 8
	# crash 内核/initrd 的落点必须是真实存在的文件（kdump-config 只做 -e 判断）
	dev 40 'set -u
K=$(uname -r)
for c in /boot/Image /boot/Image.gz /boot/vmlinuz-$K /boot/vmlinux-$K; do
	[ -e "$c" ] && echo "KERNEL_CAND: $c $(file -b "$c" 2>/dev/null | cut -c1-60)"
done
for c in /boot/initrd.img /boot/initrd.img-$K; do
	[ -e "$c" ] && echo "INITRD_CAND: $c $(wc -c <"$c")"
done
echo "UNAME_R=$K"' || say "⚠ ④ 内核/initrd 落点自检失败（不致命：⑤ 的 kdump-config test 会给出权威结论）"
}

# ⑤ kdump-config load + 断言
phase_deploy_load() {
	say "⑤ kdump-config test（干跑，给出真实 kexec 命令行）+ load + 断言"
	dev 60 'kdump-config test 2>&1 | sed "s/^/KTEST: /"' || say "⚠ kdump-config test 非 0（继续走 load，让 load 的错误自己说话）"
	dev 300 'set -u
kdump-config load; echo "LOAD_RC=$?"
kdump-config show 2>&1 | sed "s/^/KSHOW: /"
echo "KEXEC_CRASH_LOADED=$(cat /sys/kernel/kexec_crash_loaded)"
echo "KEXEC_CRASH_SIZE=$(cat /sys/kernel/kexec_crash_size)"
' || say "⑤ kdump-config load 链路非 0"
	if [ $DRY -eq 0 ]; then
		local loaded sz
		loaded=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" 'cat /sys/kernel/kexec_crash_loaded' 2>/dev/null | tr -dc "0-9")
		sz=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" 'cat /sys/kernel/kexec_crash_size' 2>/dev/null | tr -dc "0-9")
		say "⑤ 读数：kexec_crash_loaded=$loaded kexec_crash_size=$sz（判据 loaded=1 且 size>0）"
		{ [ "${loaded:-0}" = 1 ] && [ "${sz:-0}" -gt 0 ]; } || die "⑤ 否证条件 2：kdump-config load 失败（kexec_crash_loaded=$loaded size=$sz）⇒ D23 A 案测不到" 8
	fi
	say "✅ ①–⑤ 完成。触发（会整机复位）在 ⑥：--phase trigger --go"
}

# ⑥ 触发 panic + 回读证据
phase_trigger() {
	say "⑥ 触发：echo c > /proc/sysrq-trigger（cmdline 的 panic=15 ⇒ panic 后 15 s 复位）"
	if [ $DRY -eq 1 ]; then
		say "下面四条 + READBACK 就是 --go 真跑的串（单一来源，不是复述）"
		printf '[dry-run] #ssh %s %s   # 前置断言：kexec_crash_loaded 必须 =1，否则这次 panic 只是普通重启\n' "$TAB" 'cat /sys/kernel/kexec_crash_loaded'
		printf '[dry-run] #ssh %s %s   # 拍复位前指纹（boot_id）\n' "$TAB" "$BOOTID_CMD"
		printf '[dry-run] #ssh %s %s   # 拍复位前指纹（uptime）\n' "$TAB" "$UPTIME_CMD"
		printf '[dry-run] #ssh %s "date -u +D23_TRIGGER_<ts> > /dev/kmsg; echo 1 > /proc/sys/kernel/sysrq; sync; echo c > /proc/sysrq-trigger"   # 预期：连接被切断\n' "$TAB"
		printf '[dry-run] #host wait_ssh_up %s 5      # panic→转储→复位→网络回来的总预算（期间不得再发 fastboot/长连 ssh，#585）\n' "$DUMP_WAIT"
		printf '[dry-run] #ssh %s %s   # 换代判据①：boot_id 必须变\n' "$TAB" "$BOOTID_CMD"
		printf '[dry-run] #ssh %s %s   # 换代判据②：uptime 必须变小（同 cmdline 的 kexec 跳转也判得出）\n' "$TAB" "$UPTIME_CMD"
		printf '[dry-run] #ssh %s <READBACK_CMD 逐字执行>\n' "$TAB"
		printf '%s\n' "$READBACK_CMD" | sed 's/^/[dry-run] | /'
		printf '[dry-run] #判据：/var/crash/<ts>/ 里出现 ELF64 core（file 认出 "ELF 64-bit ... core file"）= PASS\n'
		printf '[dry-run] #      15 s 内复位且 /var/crash 空 = 否证条件 3；vmcore 全零/ECC 类错乱 = 否证条件 4\n'
		return 0
	fi
	local loaded bid up0
	loaded=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" 'cat /sys/kernel/kexec_crash_loaded' 2>/dev/null | tr -dc '0-9')
	[ "${loaded:-0}" = 1 ] || die "⑥ 拒绝触发：kexec_crash_loaded=$loaded（=1 才有意义，否则这次 panic 只是普通重启）" 8
	# 换代判据（lib-wait.sh wait_boot_capture 同源）：boot_id 变 **且** uptime 变小。
	bid=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" "$BOOTID_CMD" 2>/dev/null)
	up0=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" "$UPTIME_CMD" 2>/dev/null)
	say "⑥ 触发前 boot_id=$bid uptime=${up0}s"
	dev 30 'date -u +"D23_TRIGGER %s" > /dev/kmsg 2>/dev/null || true
echo 1 > /proc/sys/kernel/sysrq
sync
echo c > /proc/sysrq-trigger' || say "⑥ 触发命令的 ssh 被切断（预期行为：内核正在 panic）"
	# ★ 触发之后到设备回来之前不得再发 fastboot / 已建立长连的 ssh（#585：半开 TCP 重传 ~15 min）。
	wait_ssh_up "$DUMP_WAIT" 5 || die "⑥ ${DUMP_WAIT}s 内设备没回来 ⇒ 需人工（长按电源 10 s）；回来后第一件事：ls -lR /var/crash 与 journalctl -b -1 -u kdump-tools" 9
	local bid2 up1
	bid2=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" "$BOOTID_CMD" 2>/dev/null)
	up1=$(timeout -k 5 20 ssh -n $SSH_OPTS "$TAB" "$UPTIME_CMD" 2>/dev/null)
	say "⑥ 回来后 boot_id=$bid2 uptime=${up1}s（触发前 $bid / ${up0}s）"
	{ [ -n "$bid2" ] && [ "$bid" != "$bid2" ] && [ "${up1:-999999}" -lt "${up0:-0}" ]; } \
		|| die "⑥ 换代判据不成立（boot_id 变=$([ "$bid" != "$bid2" ] && echo yes || echo no)，uptime ${up0}s→${up1}s）⇒ 设备根本没重启/没换内核，panic 没生效" 9
	dev 180 "$READBACK_CMD" || die "⑥ 回读失败（设备回来了但取不到证据）" 9
	say "⑥ 回读完成。判读见 device/archive/20261219-reports-old/d23-kdump-prep-20261201.md §1 判据表"
}

case "$PHASE" in
	deploy)
		phase_deploy_boot; phase_deploy_crashk; phase_deploy_install
		phase_deploy_config; phase_deploy_load ;;
	trigger) phase_trigger ;;
	all)
		phase_deploy_boot; phase_deploy_crashk; phase_deploy_install
		phase_deploy_config; phase_deploy_load; phase_trigger ;;
esac
say "完成（mode=$([ $DRY -eq 1 ] && echo dry-run || echo GO) phase=$PHASE）"
[ -n "$LOGD" ] && say "日志：$LOGD"
exit 0
