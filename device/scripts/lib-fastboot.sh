#!/bin/bash
# lib-fastboot.sh — fastboot / ssh 设备调用的安全封装（2026-11-09 工具挂死调查产物）
#
# 报告：device/archive/20261219-reports-old/tooling-hang-investigation-20261109.md
# 三个根因，对应三条纪律：
#   ① 一条 shell 命令里**不同时**出现 ssh 与 fastboot —— 两次挂死实例的挂点都是
#      命令链开头的裸 ssh（板子 reboot 进 bootloader 后网络消失，已建立的 TCP
#      连接按 tcp_retries2=15 重传 ~15 分钟，timeout 包的是后面的 fastboot，
#      根本没执行到）。先 ssh 拿到结果，再单发 fastboot。
#   ② 所有 fastboot 必须包 `timeout -k 2 N`（-k 保证 SIGTERM 被忽略/D 状态时补
#      SIGKILL），且输出**永不进管道**（SIGPIPE 打断 bulk 通道，PITFALLS #584）。
#   ③ ssh 必须带 BatchMode + ConnectTimeout + ServerAlive*（见 sshc），
#      否则板子中途断网 = 挂 15 分钟。
#
# 用法：
#   . "$(dirname "$0")/lib-fastboot.sh"
#   SER=<SN>
#   fbx getvar product                 # → 落 $_FB_OUT，rc 可靠
#   fbdevices && echo "目标在线"       # 是否有目标 SN（SER 可空 = 任意设备）
#   sshc 'uptime'                      # 带全套超时的 ssh
#
# 环境变量：SER（目标序列号，fbx 必填）、FBTO（默认 30s）、TAB（ssh 目标，默认
#   root@192.168.7.1）。多设备总线必须显式 SER（PITFALLS #371）。

: "${TAB:=${TABLET:-root@192.168.7.1}}"
: "${FBTO:=30}"

# 2026-11-21：本机 PATH 里没有 fastboot（在 ~/.local/opt/platform-tools，见 lib-hosttools.sh 头注），
# 不解析就会让所有 fbx/fbdevices 在设备窗口里报「command not found」而看起来像设备问题。
. "$(dirname "${BASH_SOURCE[0]}")/lib-hosttools.sh"
ensure_hosttools --quiet
FB=${FB_BIN:-${FB:-fastboot}}
_FB_TMPDIR=${FBTMPDIR:-${TMPDIR:-/tmp}}
_FB_OUT=""   # 最近一次 fbx 的 stdout（先落文件再读，绝不进管道）

# fbx <fastboot 子命令...>
#   等价 `timeout -k 2 $FBTO fastboot -s "$SER" "$@"`；stdout 存 $_FB_OUT。
#   rc: 0 成功；124/137 超时被杀；其余为 fastboot 自身错误码。
fbx() {
	[ -n "${SER:-}" ] || { echo "[fbx] SER 为空 — 拒绝裸 fastboot（#371）" >&2; return 64; }
	local f; f=$(mktemp "$_FB_TMPDIR/fbx.XXXXXX") || return 70
	timeout -k 2 "$FBTO" "$FB" -s "$SER" "$@" >"$f" 2>&1
	local rc=$?
	_FB_OUT=$(cat "$f")
	[ -n "${FBX_KEEP:-}" ] || rm -f "$f"
	return $rc
}

# fbdevices [SN]
#   `timeout -k 2 10 fastboot devices`，返回 0 当且仅当列表里出现目标 SN
#   （省略 SN 时用 $SER；两者都空 = 只要有任何 fastboot 设备就算在线）。
#   结果在 $_FB_OUT（一行一设备："SN\t..."）。
fbdevices() {
	local sn=${1:-${SER:-}}
	local f; f=$(mktemp "$_FB_TMPDIR/fbd.XXXXXX") || return 70
	timeout -k 2 10 "$FB" devices >"$f" 2>/dev/null
	local rc=$?
	_FB_OUT=$(cat "$f")
	rm -f "$f"
	[ $rc -eq 0 ] || return $rc
	if [ -n "$sn" ]; then
		case "$_FB_OUT" in *"$sn"*) return 0 ;; *) return 1 ;; esac
	fi
	[ -n "$_FB_OUT" ]
}

# sshc <远端命令...> [timeout]
#   带全套超时的 ssh：BatchMode（不挂密码提示）、ConnectTimeout=8（连不上 8 s 放弃）、
#   ServerAliveInterval=5 + CountMax=2（**已建立连接**对端消失后 ~10 s 判死，而不是
#   tcp_retries2 的 ~15 分钟 —— 这正是两次挂死的直接原因）。
sshc() {
	local tmo=${SSHC_TO:-20}
	# 最后一个纯数字参数当 timeout（可选）
	local last=""
	if [ $# -gt 1 ]; then last="${@: -1}"; fi
	# SC2199：`[[ "${@: -1}" =~ ... ]]` 是数组隐式拼接（最后一个参数是 '5 6' 之类会误判），先取值再比
	if [ $# -gt 1 ] && [[ "$last" =~ ^[0-9]+$ ]]; then
		tmo=${@: -1}; set -- "${@:1:$(($#-1))}"
	fi
	timeout -k 2 "$tmo" ssh -o BatchMode=yes -o ConnectTimeout=8 \
		-o ServerAliveInterval=5 -o ServerAliveCountMax=2 \
		-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		-o LogLevel=ERROR "$TAB" "$@"
}

# fborphans
#   本机「孤儿 fastboot 进程」计数（PITFALLS #658：隔壁项目的孤儿 fastboot 会抢走
#   同一条 USB 调试通道，表现为我们的命令发出后设备黑屏崩溃）。
#   模式写字符组 [f]astboot，避免 pgrep 匹配到自己所在的 shell（技能 pkill-self-match）。
#   ★2026-12-06（第三十六轮，PITFALLS #862）：字符组只挡得住 pgrep 自身；**调用链里的脚本名/命令行**
#   含 fastboot（`device/scripts/to-fastboot.sh --boot`、`d23-kdump-run.sh`、`trial.sh` 都会）就会被自匹配，
#   表现为「本机有 4 个 fastboot 进程」把合法的上机窗口挡掉。修法两步：
#     ① 模式收敛成「路径末段就是 fastboot 且后面跟空白/行尾」⇒ `to-fastboot.sh` 不再命中；
#     ② 再把**自己的祖先进程链**整条排除（拿 /proc/<pid>/stat 的 ppid 往上走）。
fborphans() {
	local out=0 pid p cmd
	for pid in $(pgrep -f '(^|/)fastboot([[:space:]]|$)' 2>/dev/null || true); do
		# ① 自己 + 祖先进程链排除
		p=$pid
		local mine=0
		while [ "${p:-0}" -gt 1 ]; do
			[ "$p" = "$$" ] && { mine=1; break; }
			p=$(awk '{print $4}' "/proc/$p/stat" 2>/dev/null) || break
		done
		[ "$mine" = 1 ] && continue
		# ② 空 cmdline（内核线程/已退出/僵尸）不算孤儿
		cmd=$( { tr '\0' ' ' < "/proc/$pid/cmdline"; } 2>/dev/null ) || continue
		[ -n "$cmd" ] || continue
		out=$((out + 1))
	done
	printf '%s' "$out"
}

# fbprobe
#   通道可用门（PITFALLS #658）：`fastboot devices` 只证明 USB 枚举正常，不证明命令通道。
#   判据 = 5 s 内 `getvar product` 有回显；挂住即通道被抢/固件未就绪，必须停下处理。
#   要求 SER 已设（fbx 自会拒绝裸 fastboot）。rc: 0 可用，1 不可用。
fbprobe() {
	FBTO=5 fbx getvar product >/dev/null 2>&1 || return 1
	case "$_FB_OUT" in *product:*) return 0 ;; *) return 1 ;; esac
}

# fb_active_slot
#   读 fastboot 侧 current-slot，打印 a 或 b（失败打印空、rc≠0）。
fb_active_slot() {
	fbx getvar current-slot >/dev/null 2>&1 || return 1
	printf '%s' "$_FB_OUT" | sed -n 's/^current-slot: *//p' | head -1 | tr -d '\r'
}

# fb_boot_guard — `fastboot boot` 前必须过的槽闸（PITFALLS #194/#600；2026-12-26 再确认）
#   机理：ABL 的 BootLinux 会把 **active 槽** 的 dtbo 合并进我们的内核 DT。
#     · active=b：dtbo_b 是 4 KiB 全 0 假件 → ABL 跳过 overlay → 安全；
#     · active=a：现在是 stock Android，dtbo_a 是原厂 Android overlay（23 MB,
#       magic D7B7AB1E）→ 合进 Linux DTB → 卡 Lenovo logo 后回落 fastboot。
#   所以“两个系统（a=Android, b=Linux）”共存态下，fastboot boot 必须 active=b。
#   覆盖：仅当已确认 dtbo_a 全 0（如 uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh，代价 =
#   Android a 槽不再可起）时设 FB_ALLOW_ACTIVE_A=1 放行。
#   rc: 0 可继续；1 拒绝（原因打到 stderr，含修法）。
fb_boot_guard() {
	local slot
	slot=$(fb_active_slot) || {
		echo "[fb-guard] ❌ 读不到 current-slot（fastboot 通道不可用？先 fbprobe 查 #658）" >&2
		return 1
	}
	case "$slot" in
		b) return 0 ;;
		a)
			if [ "${FB_ALLOW_ACTIVE_A:-0}" = 1 ]; then
				echo "[fb-guard] ⚠ active=a，FB_ALLOW_ACTIVE_A=1 覆盖（仅当已确认 dtbo_a 全 0）" >&2
				return 0
			fi
			cat >&2 <<EOF
[fb-guard] ❌ 拒绝 fastboot boot：active 槽 = a（stock Android）
  ABL 会把 active 槽的 dtbo 合并进内核 DT；dtbo_a 是原厂 Android overlay
  ⇒ Linux 起不来，会卡在 Lenovo logo 后回到 fastboot。
  修法（任选）：
    · 切到 b 槽（推荐，保住 a 槽 Android）：
        SER=${SER:-<SN>} device/scripts/slot-switch.sh b
    · 或先给 dtbo_a 清零（32 MiB 全 0；代价 = Android a 槽不再可起）：
        SER=<SN> uefi/slot-gpt-bcb/scripts/uefi-a-slot-prepare.sh
      然后 FB_ALLOW_ACTIVE_A=1 重跑。
  说明：device/scripts/fb-boot.sh 与各脚本的 fastboot boot 都走本闸；
        详见 device/docs/DEVICE/README.md §槽位 / pitfall #194。
EOF
			return 1 ;;
		*)
			echo "[fb-guard] ❌ current-slot='${slot:-?}' 非 a/b，拒绝 fastboot boot" >&2
			return 1 ;;
	esac
}

# fb_boot_safe <img> — 唯一推荐的 `fastboot boot` 入口（SER 门 → 孤儿/通道门 → 槽闸 → boot）
#   输出落在 $_FB_OUT（同 fbx）；rc=0 成功。
fb_boot_safe() {
	local img=${1:?fb_boot_safe 需要镜像路径}
	[ -n "${SER:-}" ] || { echo "[fb-guard] ❌ 需要显式 SER=<SN>（#371）" >&2; return 64; }
	[ -e "$img" ] || { echo "[fb-guard] ❌ 镜像不存在：$img" >&2; return 66; }
	local orph; orph=$(fborphans)
	[ "$orph" = 0 ] || { echo "[fb-guard] ❌ 本机有 $orph 个 fastboot 进程（#658：先清孤儿）" >&2; return 1; }
	fbprobe || { echo "[fb-guard] ❌ fastboot 通道不可用（5 s getvar 无回显，#658）" >&2; return 1; }
	fb_boot_guard || return 1
	fbx boot "$img"
}

# wait_ssh_up [max_s] [interval_s]
#   **一有响应就返回**（用户 2026-11-10 要求：别按固定时长空等）。
#   每次探测都是一条独立的短 ssh（ConnectTimeout=2），因此板子重启中途不会像
#   已建立的连接那样卡到 tcp_retries2（#585）。
#   rc: 0 = 已起来（并打印耗时）；1 = 超时。
wait_ssh_up() {
	local max=${1:-180} iv=${2:-3} t0=$SECONDS
	while :; do
		if timeout 4 ssh -o BatchMode=yes -o ConnectTimeout=2 \
			-o ServerAliveInterval=2 -o ServerAliveCountMax=1 \
			-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
			-o LogLevel=ERROR "$TAB" true 2>/dev/null; then
			echo "[wait] ssh up after $((SECONDS - t0))s"
			return 0
		fi
		[ $((SECONDS - t0)) -ge "$max" ] && { echo "[wait] ssh 未在 ${max}s 内起来" >&2; return 1; }
		sleep "$iv"
	done
}
