#!/bin/bash
# n5b-vk64-death-rate.sh — N5b：在 vk64（7.2 血统）RAM 内核上重复
#   「完整相机栈 + 真实 dpms On->Off 熄屏」配方，测量致死率。
#
# ★ RETIRED（2026-11-24）：Q24 已于 2026-10-23 结项（根因 = 上游 rpmhpd skip-retention，7.3 线免疫；
#   TASKS §5 Q24 / G1-22），本脚本不再作为取样入口。只留作历史配方与 #288/#363 判据的原文出处；
#   真要复活必须先读 PITFALLS #712（软路径 = `sync; systemctl reboot bootloader`，不再需要物理键）。
#
# 背景：device/archive/20261219-reports-old/q24-n5-vk64-death-reproduced-20261015.md（第 2 发致死，n=2）
#   对照：ime/archive/20261219-reports-old/q24-n2prime-both-arms-survive-20261015.md（M1-7.3 上 12 发全存活）
#
# ★ 判据纪律（PITFALLS #288）：
#   - 死活唯一可信判据 = /proc/sys/kernel/random/boot_id 是否变化
#   - 硬复位（Q24）签名 = powerlog 里【没有】本次 boot_id + pstore 空
#   - 每次必须确认 dpms 真的发生 On->Off 跃迁（否则 SetActive 是 no-op = 假阴性）
#
# 每次死亡的恢复：RAM 内核死 -> 系统回落 boot_b（M1）-> 需重新 `fastboot boot` vk64。
#
# 用法：bash device/scripts/n5b-vk64-death-rate.sh [轮数] [图像]
#
# ★★ 安全纪律（PITFALLS #363，2026-10-20 实受）★★
#   本脚本会重启设备进 fastboot / fastboot boot，**直接折腾设备**。
#   禁止 `nohup ... &` 无人看管地跑：终端中断不会停它，它会持续把设备重启，
#   直到耗尽 boot_b 的 slot-retry-count（#150-#152）。
#   正确用法：前台跑，或 `timeout -k 10 <总秒数> bash $0 <轮数>`。
#   本轮另加：单轮 boot 前检查设备真实状态；连续 SETUP-FAIL 达上限即退出（不盲目重试）。
set -u
ROOT=${ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}
N=${1:-5}
IMG=${2:-${IMG:-}}
# --check：零副作用预检（不 boot/不刷），放在参数位置解释，避免被当成轮数
if [ "$N" = "--check" ]; then CHECK_ONLY=1; N=0; IMG=${2:-${IMG:-}}; fi
[ -n "$IMG" ] || { echo "❌ 需显式给镜像路径（device/out/boot-elden-vk64.img 已归档；重建见 device/scripts/rebuild-vk64-image.sh）：bash $0 <轮数|--check> <image>" >&2; exit 2; }
DEV=${DEV:-${TAB:-root@192.168.7.1}}
LOG=${LOG:-$ROOT/device/logs/n5b-vk64-$(date +%Y%m%d-%H%M%S).log}
SLOG=$LOG.serial
mkdir -p "$(dirname "$LOG")"
exec > >(tee -a "$LOG") 2>&1

# 串口采集统一走 lib（relay 常驻日志 优先；#359）。死亡瞬间 dmesg 是 T5 唯一的完整记录。
. "$(dirname "$0")/lib-serial-source.sh"

# ★ O_DIRECT 硬门（PITFALLS #513；2026-11-23 D5 批 4 / device/archive/20261219-reports-old/scripts-hardening-4-20261123.md §3）
# 镜像 sha（--check 打印 + 认件）是**上机身份**⇒ buffered 读可能给「稳定但错」的页缓存副本
# ⇒ 拿不到 O_DIRECT 就拒绝（rc=90）；降级取证：ODIRECT_SHA_ALLOW_BUFFERED=1（告警）。
ODIRECT_SHA=${ODIRECT_SHA:-$ROOT/device/scripts/odirect-sha.py}
sha_direct() {   # sha_direct <文件> → 64 位 sha256；文件不存在 → 空；拿不到真值 → rc=90
	local f=$1 v
	[ -n "$f" ] && [ -e "$f" ] || return 0
	v=$(timeout -k 10 1800 python3 "$ODIRECT_SHA" --tsv --require-odirect "$f" 2>/dev/null \
		| awk -F'\t' 'NR==1{print $3}')
	if [ -z "$v" ] || [ "${#v}" -ne 64 ]; then
		if [ "${ODIRECT_SHA_ALLOW_BUFFERED:-0}" = 1 ]; then
			v=$(sha256sum "$f" | cut -d' ' -f1)
			echo "WARN sha_direct: $f 未走 O_DIRECT ⇒ buffered 值 $v（ODIRECT_SHA_ALLOW_BUFFERED=1；判据不可信，#513）" >&2
		else
			echo "REFUSE sha_direct: $f 拿不到 O_DIRECT 结果 ⇒ 不作判据（#513）" >&2
			echo "        降级取证：ODIRECT_SHA_ALLOW_BUFFERED=1 重跑（值只能当线索）" >&2
			return 90
		fi
	fi
	printf '%s\n' "$v"
}
# 测试接缝：ODIRECT_SHA_LIB_ONLY=1 ⇒ 只定义函数、不进主流程（反例用例不碰设备）
[ "${ODIRECT_SHA_LIB_ONLY:-0}" = 1 ] && { return 0 2>/dev/null || exit 0; }

# 串口常驻记录：Q24 是 SoC 级硬复位 + pstore 空（#197），死亡瞬间的 dmesg 事后拿不到，
# 只能在死亡发生时由串口抓（console=ttyGS0 -> 宿主 /dev/ttyACM0）。T5 要交的「完整 dmesg」全靠这条。
start_serial() {
	# 串口是 T5「完整 dmesg」的唯一来源（硬复位时 pstore 常空，#197）。
	# 旧实现把「无权限」吞成空日志 ⇒ 假阴性，现已由 lib 硬失败（#359）。
	if ! serial_start "$SLOG"; then
		if [ "${ALLOW_NOSERIAL:-0}" = 1 ]; then
			echo "  ⚠️ ALLOW_NOSERIAL=1 ⇒ 继续，但本轮数据不含死亡瞬间 dmesg（T5 不可用）"
			return 0
		fi
		echo "  ❌ 拒绝无串口采样（空日志会被误读成「没有 panic」）"
		echo "  确实要无串口采样：ALLOW_NOSERIAL=1 bash $0 $*"
		exit 3
	fi
	serial_probe "$SLOG" || echo "  ⚠️ 串口探针未通：死亡瞬间内容可能缺失（结论里标注）"
}
stop_serial() { serial_stop; }
trap stop_serial EXIT

SSH() { timeout 25 ssh -o StrictHostKeyChecking=no -o ConnectTimeout=8 -o BatchMode=yes "$DEV" "$@" 2>/dev/null; }
FB()  { timeout 20 fastboot devices > /tmp/n5b-fbdev.txt 2>/dev/null; grep -q "${SER:-HA2EXB0E}" /tmp/n5b-fbdev.txt; }

# ★ 审计批 1（2026-11-22，device/archive/20261219-reports-old/scripts-audit-20261122.md §3）：`reboot2 bootloader` 已停用，
#   软路径统一口径 = device/scripts/lib-soft-bootloader.sh（`sync; systemctl reboot bootloader`）。
REBOOT_FB() { . "$(dirname "$0")/lib-soft-bootloader.sh"; TAB=$DEV SER=${SER:-HA2EXB0E} soft_to_bootloader "${1:-180}"; }
# ★ 2026-11-24 更正（PITFALLS #712 + device/archive/20261219-reports-old/linux-to-bl-vendor-reset-20261123.md §0）：
#   2026-11-21 的「#701：Linux→BL 三条软路径全灭」实测已作废（`reboot bootloader` 一直可用；
#   旧错因 = 静态判据 + fail-closed 从未真发命令）。现在**先真发一次软路径**，真失败才停手要物理键。
BL_NEED_PHYS='软路径本次未进 fastboot，需物理键（PITFALLS #712 仍是首选路径）'
bl_gate() { # $1 = 场景描述（调用点已在之前真发过 REBOOT_FB，此处只报文案，不重试）
	echo "  ❌ $1"
	echo "  ⇒ $BL_NEED_PHYS：音量下+电源，再用 fastboot boot 重进 vk64。"
}

echo "### N5b start $(date '+%F %T')  rounds=$N  img=$IMG"
[ -f "$IMG" ] || {
	echo "missing image: $IMG"
	echo "  换机后 device/out/*.img 未随迁；先重建："
	echo "    device/scripts/rebuild-vk64-image.sh --check-only   # 前置检查（零编译）"
	echo "    device/scripts/rebuild-vk64-image.sh                # 编内核+打包+manifest"
	exit 1
}

# 前置：设备侧 vk64 模块树与 cambist 原件（#177：FIX-3 版会让任何自动加载相机的启动挂死）
preflight_device() {
	local kv_dir cambist md5
	kv_dir=$(SSH 'ls -d /lib/modules/7.2.0-debug-vk64-* 2>/dev/null | head -1' | tr -d '\r')
	[ -n "$kv_dir" ] || { echo "❌ 设备上没有 /lib/modules/7.2.0-debug-vk64-*：vk64 的 .ko 全缺，相机栈起不来"; return 1; }
	echo "  模块树: $kv_dir ($(SSH "ls $kv_dir | wc -l" | tr -d '\r') 项)"
	cambist="$kv_dir/drivers/clk/qcom/cambistmclkcc-sm8750.ko"
	md5=$(SSH "md5sum $cambist 2>/dev/null" | awk '{print $1}' | tr -d '\r')
	echo "  cambist ko md5=${md5:-<缺>}（原件应为 88a45177…, 备份 /root/q24bak/）"
	case "$md5" in
		88a45177*) : ;;
		*) echo "  ⚠️ cambist 不是原件（可能是 FIX-3 实验版）。还原命令："
		   echo "     ssh $DEV 'cp /root/q24bak/cambistmclkcc-sm8750.ko $cambist'"
		   return 1;;
	esac
	SSH 'test -x /usr/local/sbin/camera-modules-load.sh' || { echo "❌ 设备缺 camera-modules-load.sh"; return 1; }
	return 0
}

wait_ssh() { # $1=timeout secs
	local t=0
	while [ "$t" -lt "${1:-90}" ]; do SSH true && return 0; sleep 5; t=$((t+5)); done
	return 1
}

# 等待 vk64 RAM 内核起来（要等到 uname 含 vk64，避免误判成 boot_b）
wait_vk64() {
	local t=0
	while [ "$t" -lt 240 ]; do
		local u; u=$(SSH 'uname -r' | tr -d '\r')
		case "$u" in *vk64*) return 0;; esac
		# 若掉进 fastboot，踢一脚回 boot_b（否则卡死）
		FB && { echo "    (in fastboot -> reboot to boot_b)"; timeout 20 fastboot reboot >/dev/null 2>&1; }
		sleep 5; t=$((t+5))
	done
	return 1
}

boot_vk64() {
	# ★ 2026-10-20 修正：设备可能**已经**跑在 vk64 上（RAM 内核不掉电会一直待着）。
	#   旧实现在这种情况下依然执行 `fastboot boot`，而设备不在 fastboot ⇒ 必然 "FAILED"，
	#   连续 3 轮 SETUP-FAIL 白跑（实测 17:28 那次）。
	#   ⇒ 先看当前内核：已是 vk64 就直接用，省一次重启也避免打断会话。
	local cur
	cur=$(SSH 'uname -r' 2>/dev/null | tr -d '\r')
	case "$cur" in
		*vk64*)
			echo "-- 已在 vk64（uname=$cur），跳过 fastboot boot"
			return 0;;
	esac
	echo "-- fastboot boot vk64（当前 uname=${cur:-<不可达>}）"
	# 不在 fastboot 就先踢进去（RAM 内核死掉会回落 boot_b = M1 内核）
	if ! FB; then
		# ★ 2026-10-23（PITFALLS #368）：设备刚硬复位 ~11 s 时下发 reboot2 会进不了 fastboot
		#   且 USB 全不枚举（只能人工断电）。硬性要求 uptime ≥ 60 s 且会话已起。
		local up w=0
		up=$(SSH 'cut -d. -f1 /proc/uptime' | tr -d '\r')
		while { [ -z "$up" ] || [ "$up" -lt 60 ]; } && [ $w -lt 90 ]; do
			echo "  (uptime=${up:-?}s < 60s：等设备稳定再发软重启，避免 #368)"
			sleep 5; w=$((w+5)); up=$(SSH 'cut -d. -f1 /proc/uptime' | tr -d '\r')
		done
		if [ -z "$up" ]; then echo "  ❌ SSH 不可达且不在 fastboot：需要人工介入"; return 1; fi
		REBOOT_FB
		local t=0; while [ $t -lt 90 ]; do FB && break; sleep 3; t=$((t+3)); done
		FB || { bl_gate "软路径 90 s 未进 fastboot（失败即停，不重试）"; return 1; }
	fi
	timeout 120 fastboot boot "$IMG" >/dev/null 2>&1 || { echo "  fastboot boot FAILED"; return 1; }
	wait_ssh 120 || { echo "  SSH never came up"; return 1; }
	wait_vk64 || { echo "  kernel is not vk64 (fell back?)"; return 1; }
	return 0
}

# 从 boot 镜像里抽 UTS（不用 strings：gzip 压过的 kernel 里 strings 看不到明文）
img_uts() {
	timeout 60 python3 - "$1" <<'EOF'
import gzip, re, struct, sys
d = open(sys.argv[1], 'rb').read()
ks, ka, rs, ra, ss, sa, ts, ta, ps = struct.unpack_from('<9I', d, 8)
k = d[ps * 2048:ps * 2048 + ks]
try:
    k = gzip.decompress(k)
except Exception:
    pass
m = re.search(rb'Linux version [^\x00\n]{0,100}', k)
print(m.group(0).decode() if m else '(not found)')
EOF
}

# 强制重开一次 vk64 RAM 内核（用于「已在 vk64 但显示栈已坏」的 boot，见下方显示健康门）
# ★ 审计批 1（2026-11-22）：原 sysrq 逃生梯（echo b > /proc/sysrq-trigger）已删——
#   软路径统一走 lib-soft-bootloader.sh（#712 实测可用）；失败就返回 1 停手，不盲梯。
wait_fb() { local t=0; while [ $t -lt "${1:-90}" ]; do FB && return 0; sleep 3; t=$((t+3)); done; return 1; }
force_reboot_vk64() {
	local up w=0 t=0
	up=$(SSH 'cut -d. -f1 /proc/uptime' | tr -d '\r')
	while { [ -z "$up" ] || [ "$up" -lt 60 ]; } && [ $w -lt 90 ]; do sleep 5; w=$((w+5)); up=$(SSH 'cut -d. -f1 /proc/uptime' | tr -d '\r'); done
	if [ -n "$up" ]; then
		REBOOT_FB
		if ! wait_fb 30; then
			bl_gate "软路径 30 s 未进 fastboot（停手，不重试）"
			return 1
		fi
	else
		wait_fb 30 || return 1
	fi
	timeout 120 fastboot boot "$IMG" >/dev/null 2>&1 || return 1
	wait_ssh 120 || return 1
	wait_vk64 || return 1
}

start_serial
ssh_alive_probe() { SSH true; }

# 零副作用预检（--check）：不 boot、不刷、不改设备状态。
# 重点是把「每次死亡后的恢复通道」先验清楚——本脚本靠 `fastboot boot` 重进 vk64，
# 而 2026-10-18 实测过它在本机可能报 OKAY 却不真正生效（#293），死得快时会卡住。
if [ "${CHECK_ONLY:-0}" = 1 ]; then
	echo "== 预检（不写盘）=="
	printf '  串口采集    : '; if serial_source_probe; then :; else echo "❌ 不可用 ⇒ 死亡瞬间 dmesg 拿不到（T5 数据不完整）"; fi
	printf '  设备可达    : '; if ssh_alive_probe; then echo "SSH ok ($(SSH 'uname -r' | tr -d '\r'))"; else echo "不可达（需先进 Linux）"; fi
	printf '  fastboot    : '; if FB; then echo "ok"; else echo '不在 fastboot（fastboot boot 需要它）'; fi
	printf '  镜像        : '; if [ -f "$IMG" ]; then IMG_SHA16=$(sha_direct "$IMG" | cut -c1-16) || exit 90; echo "$IMG ($(stat -c %s "$IMG") B, sha256(O_DIRECT) $IMG_SHA16…)"; else echo "❌ 缺 $IMG"; fi
	printf '  镜像 UTS    : '; img_uts "$IMG"; echo
	preflight_device || true
	echo "== 结束。真跑：bash $0 [轮数] [图像] =="
	serial_stop
	exit 0
fi

# ★ 开跑前门：本脚本的每一轮都以「不在 fastboot 就软重启进去」为前提（boot_vk64），
#   #712 后软路径可用；但设备既不在 fastboot 又 SSH 不可达时任何恢复通道都断，
#   硬跑只会消耗 boot_b 的 slot-retry-count（#363）并产出无效样本 ⇒ 此处仍 fail-closed。
#   放在 --check 之后：--check 是零副作用诊断，设备不可达时也该把现场打出来。
if ! FB && ! ssh_alive_probe; then
	echo "  ❌ 开跑前探活失败：设备既不在 fastboot，SSH（$DEV）也不可达"
	echo "  ⇒ $BL_NEED_PHYS：音量下+电源，再用 fastboot boot 重进 vk64。"
	exit 5
fi

if ssh_alive_probe; then
	preflight_device || { echo "### 前置未通过：修好再跑（本次不采样，避免污染 n）"; exit 1; }
else
	echo "  （设备当前不可达，跳过设备侧前置检查；每轮 boot 后仍会校验模块数）"
fi

SETUP_FAIL_MAX=${SETUP_FAIL_MAX:-2}   # 连续 SETUP-FAIL 达此数即退出（#363）
consec_fail=0
for i in $(seq 1 "$N"); do	echo
	echo "================ ROUND $i ================"
	printf "\n===== N5b ROUND %s %s =====\n" "$i" "$(date '+%F %T')" >> "$SLOG" 2>/dev/null || true
	# ★ FRESH=1：每发都强制重开一次 RAM 内核（同一 boot 连采会被质疑独立性）
	if [ "${FRESH:-0}" = 1 ]; then
		if [ "$(SSH 'uname -r' | tr -d '\r')" != "" ]; then
			force_reboot_vk64 || { echo "ROUND$i SETUP-FAIL-BOOT"; continue; }
		else
			boot_vk64 || { echo "ROUND$i SETUP-FAIL-BOOT"; continue; }
		fi
	elif ! boot_vk64; then
		echo "ROUND$i SETUP-FAIL"
		consec_fail=$((consec_fail + 1))
		if [ "$consec_fail" -ge "$SETUP_FAIL_MAX" ]; then
			echo
			echo "### 连续 ${consec_fail} 轮 SETUP-FAIL ⇒ 停止（不盲目重试，PITFALLS #363）"
			echo "### 设备当前状态：$(SSH 'uname -r' 2>/dev/null | tr -d '\r' || echo 不可达)"
			echo "### 需要人工确认设备后再跑。"
			break
		fi
		continue
	fi
	consec_fail=0

	# ★ 轮内复核：确认真的在 vk64（fastboot boot 可能报 OKAY 却回落 boot_b，实测 ROUND4）
	U_NOW=$(SSH 'uname -r' | tr -d '\r')
	case "$U_NOW" in
		*vk64*) : ;;
		*) echo "ROUND$i WRONG-KERNEL(${U_NOW:-不可达}) ⇒ 不计入 n"; continue;;
	esac

	# 等会话起来（phoc 在 = 桌面活）
	t=0; while [ $t -lt 180 ]; do SSH 'pidof phoc' | grep -q . && break; sleep 5; t=$((t+5)); done
	SSH 'pidof phoc' | grep -q . || { echo "ROUND$i NO-SESSION"; continue; }

	# ★ 2026-10-23：显示健康门。实测有一类 boot「phoc 在但 DBus 全超时、dmesg 507 条
	#   dpu vblank timeout / reset failure、sysfs dpms 写 EACCES(非 master)」⇒ 熄屏根本发不出去，
	#   旧实现会把它记成 INVALID-NO-BLANK（浪费 3 发）。这类 boot 属 Q28 坏发，重开即可。
	DPUERR=$(SSH 'dmesg | grep -cE "vblank timeout|reset failure"' | tr -d '\r')
	AC=$(SSH "su - xuqianhui1001 -c 'DBUS_SESSION_BUS_ADDRESS=\$(for p in \$(pidof phoc); do tr \"\\0\" \"\\n\" < /proc/\$p/environ 2>/dev/null | sed -n \"s/^DBUS_SESSION_BUS_ADDRESS=//p\"; done | head -1) XDG_RUNTIME_DIR=/run/user/1000 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive'" | tr -d '\r')
	case "$AC" in
		*true*|*false*) : ;;
		*)
			echo "ROUND$i SETUP-FAIL-BUS（会话 DBus 无响应；dpu_err=${DPUERR:-?}，按 Q28 坏发处理）"
			force_reboot_vk64 && echo "  (已强制重开 vk64；本发作废，下一发重采)" 
			continue;;
	esac
	if [ "${DPUERR:-0}" -gt 50 ]; then
		echo "ROUND$i SETUP-FAIL-DISPLAY（dpu_err=$DPUERR ⇒ 显示栈已坏，熄屏发不出去）"
		force_reboot_vk64 && echo "  (已强制重开 vk64；本发作废，下一发重采)"
		continue
	fi
	echo "  display health: dpu_err=$DPUERR"

	BID=$(SSH 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r')
	Q28=$(SSH 'dmesg | grep -cE "command DMA timeout|Failed to initialize panel"' | tr -d '\r')
	echo "  boot_id=$BID  Q28sig=$Q28"

	# 载入完整相机栈
	SSH 'CAM_FORCE=1 /usr/local/sbin/camera-modules-load.sh >/dev/null 2>&1'
	MODS=$(SSH 'lsmod | grep -cE "camss|cci|camcc|cambist|s5kjns|gc08a8|gt9764|wl2868c|leds_qcom_flash"' | tr -d '\r')
	echo "  camera modules=$MODS"
	[ "${MODS:-0}" -ge 15 ] || { echo "ROUND$i STACK-INCOMPLETE($MODS)"; continue; }

	# 取会话总线 + 禁自动熄屏（确保熄屏是我们主动触发）
	SBU=$(SSH 'for p in $(pidof phoc); do tr "\0" "\n" < /proc/$p/environ 2>/dev/null | sed -n "s/^DBUS_SESSION_BUS_ADDRESS=//p"; done | head -1' | tr -d '\r')
	[ -n "$SBU" ] || { echo "ROUND$i NO-BUS"; continue; }
	SSH "su - xuqianhui1001 -c 'DBUS_SESSION_BUS_ADDRESS=$SBU XDG_RUNTIME_DIR=/run/user/1000 gsettings set org.gnome.desktop.session idle-delay \"uint32 0\"'" >/dev/null

	# WAKE -> 确认 On；BLANK -> 确认 Off
	# ★ 2026-10-23 修正（三处假阴性）：① 冷启动早期 `SetActive(true)` 可能 no-op；
	#   ② **空/异常读数往往是设备已经硬复位**，旧实现当「没熄屏」丢弃 —— 实测 14:09 那轮
	#      4 个 round 全是「熄屏后 ~4 s 就复位」，却被记成 INVALID-NO-BLANK；
	#   ③ 重试循环里必须在**每次读之后**核 boot_id，而不是只在读空时核。
	SETACT() { SSH "su - xuqianhui1001 -c 'DBUS_SESSION_BUS_ADDRESS=$SBU XDG_RUNTIME_DIR=/run/user/1000 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive $1'"; }
	DPMS_RD() { SSH 'cat /sys/class/drm/card0/card0-DSI-1/dpms' | tr -d '\r'; }
	BIDCHK() { # 0=同一 boot；1=已复位/已换 boot（C0 = 新 boot_id，可能为空=不可达）
		C0=$(SSH 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r')
		if [ -n "$C0" ] && [ "$C0" != "$BID" ]; then return 1; fi
		return 0
	}
	EARLY_DEAD=0; A=; B=; C0=
	for attempt in 1 2 3; do
		SETACT false >/dev/null; sleep 4
		A=$(DPMS_RD)
		if ! BIDCHK; then EARLY_DEAD=1; echo "  ⇒ 唤醒阶段已复位（boot_id $BID -> ${C0:-不可达}）"; break; fi
		if [ -z "$A" ]; then echo "  (attempt $attempt: 唤醒后 dpms 读数空，重试)"; sleep 5; continue; fi
		SETACT true >/dev/null; sleep 6
		B=$(DPMS_RD)
		if ! BIDCHK; then EARLY_DEAD=1; B="reset"; echo "  ⇒ 熄屏后 ~6 s 内已复位（dpms='${B}'，boot_id $BID -> ${C0:-不可达}）"; break; fi
		[ -z "$B" ] && B=unknown
		[ "$B" = "Off" ] && break
		echo "  (attempt $attempt: dpms $A -> $B，写 sysfs DPMS 兜底)"
		SSH 'echo off > /sys/class/drm/card0/card0-DSI-1/dpms' >/dev/null 2>&1
		sleep 5
		B=$(DPMS_RD)
		if ! BIDCHK; then EARLY_DEAD=1; B="reset"; echo "  ⇒ sysfs 兜底后已复位（boot_id $BID -> ${C0:-不可达}）"; break; fi
		[ "$B" = "Off" ] && break
		sleep 5
	done
	echo "  dpms $A -> $B  (early_dead=$EARLY_DEAD)"
	if [ "$EARLY_DEAD" = 1 ]; then
		echo "ROUND$i DEAD (熄屏/唤醒路径，boot_id $BID -> ${C0:-不可达})"
	elif [ "$B" != "Off" ]; then echo "ROUND$i INVALID-NO-BLANK($A->$B)"; continue; fi

	# 保持 30 s（熄屏相位），再显式唤醒（唤醒相位）——Q24 历史上两个相位都存在，
	#   旧实现只判熄屏 30 s，会把「唤醒致死」留到下一轮开头才暴露（相位归因错位）。
	PHASE=blank
	[ "$EARLY_DEAD" = 1 ] || sleep 30
	C=$(SSH 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r')
	if [ "$EARLY_DEAD" = 1 ]; then
		echo "  phase=blank(早死,<6 s)"
	elif [ -z "$C" ] || [ "$C" != "$BID" ]; then
		echo "  phase=blank（熄屏 30 s 内复位）"
	else
		echo "  熄屏 30 s 存活 ⇒ 唤醒（Q24 历史致死点）"
		SETACT false >/dev/null
		sleep 8
		C=$(SSH 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r')
		if [ -n "$C" ] && [ "$C" = "$BID" ]; then
			echo "ROUND$i ALIVE (blank 30 s + wake 8 s 均存活, Q28sig=$Q28)"
			V=ALIVE; PHASE=-
		else
			echo "  phase=wake（唤醒 8 s 内复位）"
			V=DEAD
		fi
	fi
	if [ "${V:-}" != "ALIVE" ]; then
		# 死了：等回落 + 取硬复位签名
		V=DEAD
		echo "ROUND$i DEAD-$PHASE (boot_id $BID -> ${C:-<unreachable>})"
		wait_ssh 120 || true
		PLOG=$(SSH 'grep -c "$(cat /proc/sys/kernel/random/boot_id)" /root/powerlog.txt' | tr -d '\r')
		PSTORE=$(SSH 'ls /sys/fs/pstore/ 2>/dev/null | wc -l' | tr -d '\r')
		UNAME=$(SSH 'uname -r' | tr -d '\r')
		echo "  signature: powerlog_hits=${PLOG:-?} pstore_entries=${PSTORE:-?} uname=${UNAME:-?}"
		[ "${PLOG:-1}" = "0" ] && echo "  => HARD RESET (Q24 signature: userland powerlog has no record)"
		# 死后立即固化死亡瞬间的证据（串口切片 + pstore），供 T5 与 N6 二分使用
		if [ -s "$SLOG" ]; then
			awk -v n="$i" 'index($0,"N5b ROUND " n " "){buf=""} {buf=buf $0 "\n"} END{printf "%s", buf}' "$SLOG" > "$LOG.round$i.serial"
			echo "  death-window serial -> $LOG.round$i.serial ($(wc -l < "$LOG.round$i.serial") 行)"
		fi
		PST=$(SSH 'mount -t pstore pstore /sys/fs/pstore 2>/dev/null; ls /sys/fs/pstore 2>/dev/null' | tr -d '\r')
		if [ -n "$PST" ]; then
			for f in $PST; do SSH "cat /sys/fs/pstore/$f" > "$LOG.round$i.$f" 2>/dev/null; done
			echo "  ramoops 已留档：$LOG.round$i.dmesg-ramoops*"
		else
			echo "  pstore 空（Q24 常规：无痕硬复位 #197）"
		fi
	fi
	bash "$ROOT/device/scripts/trial.sh" record --label "n5b-vk64-round$i" --image "device:vk64" \
		--reset cold --verdict "$V" --logdir "$LOG" \
		--note "N5b vk64 7.2-lineage full-stack+blank round$i phase=$PHASE Q28sig=$Q28 mods=$MODS" >/dev/null 2>&1 || true
done
echo
echo "### N5b done $(date '+%F %T')  log=$LOG"
