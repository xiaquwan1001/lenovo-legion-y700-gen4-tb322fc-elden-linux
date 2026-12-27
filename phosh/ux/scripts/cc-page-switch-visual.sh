#!/bin/bash
# cc-page-switch-visual.sh — 机器判据：gnome-control-center「切页面」的**视觉**耗时（T76② 第二步）
#
# 为什么需要这一条（接 cc-panel-open-time.sh）：
#   上一轮量到 cc 自己的面板重建只要 **8–141 ms（中位 15–25 ms）**——量级上不足以解释用户说的
#   「点条目切页有明显延迟」。那个数只覆盖 `cc_panel_loader` 的 `g_object_new`，**不含**「按下之后
#   到眼睛看到新页」这一段（D-Bus/激活通道 + AdwNavigationSplitView 换页 + 合成器出帧）。
#   所以本脚本换判据：**连续抓帧 + 帧哈希序列**，量「请求 → 画面第一次变」与「请求 → 画面落到目标页」。
#
# 判据（四段，缺一段都不许判 PASS）
#   ① 标定：先起 cc 停 P1 全屏抓一帧、切到 P2 再抓一帧，两帧必须**有差异**且能定出「变化最密的窗口」
#      （= 采样区）。差异为空 ⇒ 面板对无效（cc 收到**未知面板 id 会静默 no-op、rc=0**，实测
#      `gnome-control-center appearance` 就是这种），直接 FAIL —— 不许在不存在的面板上量。
#   ② 正控：N 次交替切页（P2→P1→P2…），每次都必须 **①** 抓到「与出发页参考帧不同」的帧，
#      **②** 抓到「与目标页参考帧相同且其后全相同」的帧（→ 落定）。少一个标记 = 本项 FAIL。
#   ③ 阴性对照：对**当前页**再激活一次（no-op）⇒ 采样窗内**必须一帧都不变**。
#      没有这一条，判据可能把「区域里本来就在动的像素」当成切页。
#   ④ 收尾：只杀本脚本起的 cc；`gnome-control-center` 进程数回到起跑值。
#
# 量出来的两个数（每个 trial 各一份，取中位/最大）
#   first_ms  = 第一个「变了」的帧的**抓取开始**时刻 − 请求时刻（上界）
#   first_lo  = 上一个「还没变」的帧的**抓取开始**时刻 − 请求时刻（下界）⇒ 真值落在 (first_lo, first_ms]
#               （用上一帧的 **start** 而不是 end：grim 的 screencopy 在抓取开始后就取帧，帧内容≈start 时刻；
#                 用 end 会把区间压成一个假值）
#   settle_ms = 第一个「已等于目标页且有后续帧仍等于」的帧的抓取开始时刻 − 请求时刻
#   采样分辨率 = 单帧抓取耗时（`sample_ms`，同一区域现测）；`settle_ms` 的不确定度 ≈ `sample_ms`。
#
# 触发通道 = `gnome-control-center <面板>`（GApplication D-Bus 激活到已有实例，实测 73–181 ms），
#   与点侧栏行**同一条代码路径**（`cc_shell_set_active_panel_from_id` → `adw_navigation_split_view_set_visible_page`）。
#   通道自身的开销（子进程把请求送达后退出）会体现在 `first_ms` 里，脚本单列 `channel_ms`（no-op 激活现测中位）
#   供扣减；**扣减后的数只作参考，判据一律用未扣减的 first_ms/settle_ms**。
#
# 用法
#   phosh/ux/scripts/cc-page-switch-visual.sh                 # 默认 --dry-run：只打印将执行的调用
#   phosh/ux/scripts/cc-page-switch-visual.sh --go            # 真跑（起/关一个 cc 窗口，不改任何设置值）
#   phosh/ux/scripts/cc-page-switch-visual.sh --go --p1 display --p2 region --n 8 --bound 800
#   phosh/ux/scripts/cc-page-switch-visual.sh --selftest      # 纯离线（解析/判定 + 变异测试）
#
# 输出：stdout = `KEY=VALUE`（trials / first_ms_median / first_lo_ms_median / settle_ms_median /
#       settle_ms_max / sample_ms_median / channel_ms / neg_changes / cleanup / region）；
#       退出码 0 = PASS，1 = FAIL，2 = 用法错，3 = 前置不满足（设备不可达 / 用户正在用 cc / 唤醒解锁失败）。
#
# 前置（不满足一律 rc=3，不盲跑）：设备可达；**没有 `gnome-control-center` 进程**（有 ⇒ 可能用户正在用）；
#   屏幕已唤醒 + 已解锁（锁屏态下 cc 窗口在锁屏背面：首轮实测两帧逐字节相同，会静默量出「0 变化」）。
#
# 设备访问：一律 `device/scripts/device-ctl`（唯一入口、带设备锁与超时）。设备侧脚本只写 POSIX sh、`put` 到 /tmp。
# 已知边界：`grim` 抓帧有固定开销（本机 ~40 ms 起，区域内像素 ~0.2 µs/px），所以分辨率下限 ~40 ms；
#   要更细得上 wf-recorder/kmsgrab（本机 wf-recorder 未装、kmsgrab 在该 GPU 上取不到帧，2026-12-01 实测）。
set -uo pipefail
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
cd "$ROOT" || exit 2

DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN_DIR/bus WAYLAND_DISPLAY=$WAYLAND_DISP XDG_CURRENT_DESKTOP=GNOME"
BIN=${CC_BIN:-gnome-control-center}
P1=${VIS_P1:-display}
P2=${VIS_P2:-region}
NTRIAL=${VIS_N:-8}
BOUND_MS=${VIS_BOUND_MS:-800}
SETTLE=${VIS_SETTLE:-2}
FRAMES=${VIS_FRAMES:-16}
WAIT_WINDOW=${CC_WAIT_WINDOW:-15}
REG_CAP_W=${VIS_REG_W:-320}
REG_CAP_H=${VIS_REG_H:-260}
OUT_ROOT=${OUT_ROOT:-$ROOT/device/out/cc-page-switch-visual}
WINDOW_PAT=${CC_WINDOW_PAT:-'org\.gnome\.\(Settings\|ControlCenter\)'}
S_TIMEOUT=${S_TIMEOUT:-60}
export S_TIMEOUT

DRY=1
SELFTEST=0
while [ "$#" -gt 0 ]; do
	a=$1
	shift
	case "$a" in
	--go) DRY=0 ;;
	--dry-run) DRY=1 ;;
	--selftest) SELFTEST=1 ;;
	--p1 | --p2 | --n | --bound)
		[ "$#" -ge 1 ] || {
			echo "cc-page-switch-visual: $a 需要一个值" >&2
			exit 2
		}
		case "$a" in
		--p1) P1=$1 ;;
		--p2) P2=$1 ;;
		--n) NTRIAL=$1 ;;
		--bound) BOUND_MS=$1 ;;
		esac
		shift
		;;
	-h | --help)
		sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
		exit 0
		;;
	*)
		echo "cc-page-switch-visual: 未知参数 '$a'（--help）" >&2
		exit 2
		;;
	esac
done
case "$NTRIAL$BOUND_MS$FRAMES" in *[!0-9]*) echo "cc-page-switch-visual: --n/--bound 必须是正整数" >&2; exit 2 ;; esac
[ "$NTRIAL" -ge 2 ] || { echo "cc-page-switch-visual: --n 至少 2（要有两个方向的切换）" >&2; exit 2; }
[ "$P1" != "$P2" ] || { echo "cc-page-switch-visual: --p1 与 --p2 不能相同" >&2; exit 2; }

# --------------------------------------------------------------------------- 纯函数（离线可测）
# 设备侧一帧一行：`frame <序号> <抓取开始ns> <抓取结束ns> <hash16|MISS>`；另有 `t0 <ns|->`。
# vsw_first <ref> <帧行…> → 第一个 hash != ref 的**帧序号**（没有 ⇒ rc=1）
vsw_first() {
	local ref=$1
	shift
	printf '%s\n' "$@" | awk -v r="$ref" '$1 == "frame" && NF >= 5 && $5 != r && $5 != "MISS" { print $2; found = 1; exit } END { exit(found ? 0 : 1) }'
}
# vsw_settle <ref> <帧行…> → 第一个「hash == ref 且其后所有帧都 == ref」的**帧序号**（没有 ⇒ rc=1）
# 要求：① 至少有一帧与 ref 不同（否则「一开头就是目标页」不是「落定」事件）；
#       ② 第一帧之后不再变。
vsw_settle() {
	local ref=$1
	shift
	printf '%s\n' "$@" | awk -v r="$ref" '
		$1 == "frame" && NF >= 5 { n = $2; if ($5 != r) lastbad = $2 }
		END { if (n == 0 || lastbad + 0 == 0 || lastbad + 0 >= n + 0) exit 1; print lastbad + 1 }'
}
# vsw_field <帧序号> <列名 start|end> <帧行…> → 该帧的时间戳（ns）
vsw_field() {
	local want=$1 col=$2
	shift 2
	printf '%s\n' "$@" | awk -v w="$want" -v c="$col" '
		$1 == "frame" && $2 == w { print (c == "end") ? $4 : $3; found = 1; exit }
		END { exit(found ? 0 : 1) }'
}
# vsw_t0 <帧行…> → t0 的 ns（没有/为 - ⇒ rc=1）
vsw_t0() {
	printf '%s\n' "$@" | awk '$1 == "t0" && $2 ~ /^[0-9]+$/ { print $2; f = 1; exit } END { exit(f ? 0 : 1) }'
}
# vsw_dur <start_ns> <end_ns> → 毫秒（整数，四舍五入）
vsw_dur() {
	awk -v a="${1:-}" -v b="${2:-}" 'BEGIN { if (a !~ /^[0-9]+$/ || b !~ /^[0-9]+$/ || b < a) exit 1; printf "%d\n", (b - a) / 1000000 + 0.5 }'
}
# vsw_median <数…> → 中位数（无输入 ⇒ rc=1；偶数取两中值均值的四舍五入）
vsw_median() {
	printf '%s\n' "$@" | awk '
		$1 ~ /^[0-9]+$/ { v[n++] = $1 + 0 }
		END {
			if (n == 0) exit 1
			for (i = 0; i < n; i++) for (j = i + 1; j < n; j++) if (v[j] < v[i]) { t = v[i]; v[i] = v[j]; v[j] = t }
			printf "%d\n", (n % 2) ? v[(n - 1) / 2] : (v[n / 2 - 1] + v[n / 2]) / 2 + 0.5
		}'
}
# vsw_verdict <有标记的 trial 数> <期望 trial 数> <settle 中位 ms> <上限 ms> <阴性变化帧数> → 0 = PASS
vsw_verdict() {
	local ok=${1:-} want=${2:-} med=${3:-} bound=${4:-} neg=${5:-} v
	for v in "$ok" "$want" "$bound" "$neg"; do
		case "$v" in '' | *[!0-9]*) return 1 ;; esac
	done
	case "$med" in '' | *[!0-9]*) return 1 ;; esac
	[ "$ok" -eq "$want" ] || return 1
	[ "$neg" -eq 0 ] || return 1
	[ "$med" -le "$bound" ] || return 1
	return 0
}
# vsw_cleanup_verdict <起跑前进程数> <收尾后进程数> <自己起的 pid 还在 0|1> → 0 = 干净
vsw_cleanup_verdict() {
	local pre=${1:-} post=${2:-} mine=${3:-} v
	for v in "$pre" "$post" "$mine"; do
		case "$v" in '' | *[!0-9]*) return 1 ;; esac
	done
	[ "$mine" -eq 0 ] || return 1
	[ "$post" -eq "$pre" ] || return 1
	return 0
}

# --------------------------------------------------------------------------- 自检（纯离线 + 变异）
selftest() {
	local ok_n=0 fail=0
	chk() {
		if [ "$2" = "$3" ]; then
			ok_n=$((ok_n + 1))
			printf '[selftest] %s PASS\n' "$1"
		else
			fail=$((fail + 1))
			printf '[selftest] %s FAIL（rc=%s want=%s）\n' "$1" "$3" "$2"
		fi
	}
	# 夹具：P2→P1 一次真实形状（前 3 帧=出发页，之后 2 帧过渡，最后 3 帧=目标页）
	TR='t0 1000000000
frame 1 1000000000 1045000000 aaaa
frame 2 1046000000 1090000000 aaaa
frame 3 1091000000 1138000000 aaaa
frame 4 1139000000 1186000000 bbbb
frame 5 1187000000 1234000000 cccc
frame 6 1235000000 1282000000 dddd
frame 7 1283000000 1330000000 dddd
frame 8 1331000000 1378000000 dddd'
	# 阴性夹具：全程同一帧
	NEG='t0 2000000000
frame 1 2000000000 2045000000 aaaa
frame 2 2046000000 2090000000 aaaa
frame 3 2091000000 2138000000 aaaa'
	# 漏帧夹具：目标页只出现一帧然后又变了（不许判落定）
	BLIP='t0 3000000000
frame 1 3000000000 3045000000 aaaa
frame 2 3046000000 3090000000 dddd
frame 3 3091000000 3138000000 eeee'

	local f s
	f=$(vsw_first aaaa "$TR")
	chk "首变帧 = 4（跳过 3 帧出发页）" 0 "$([ "$f" = 4 ] && echo 0 || echo 1)"
	s=$(vsw_settle dddd "$TR")
	chk "落定帧 = 6（其后全同；不许取 5）" 0 "$([ "$s" = 6 ] && echo 0 || echo 1)"
	vsw_first aaaa "$NEG" >/dev/null
	chk "阴性夹具没有首变帧" 1 "$?"
	vsw_settle aaaa "$NEG" >/dev/null
	chk "阴性夹具没有落定帧（一开头就是目标页 ⇒ 由调用方判 FAIL）" 1 "$?"
	vsw_settle dddd "$BLIP" >/dev/null
	chk "目标页只闪一帧 ⇒ 不算落定" 1 "$?"
	chk "落定帧的开始时间 = 1235000000" 0 "$([ "$(vsw_field 6 start "$TR")" = 1235000000 ] && echo 0 || echo 1)"
	chk "第 3 帧的开始时间 = 1091000000（first_lo 用）" 0 "$([ "$(vsw_field 3 start "$TR")" = 1091000000 ] && echo 0 || echo 1)"
	chk "t0 解析 = 1000000000" 0 "$([ "$(vsw_t0 "$TR")" = 1000000000 ] && echo 0 || echo 1)"
	vsw_t0 't0 -' >/dev/null
	chk "t0 为 - ⇒ 无值" 1 "$?"
	chk "dur 1000000000→1139000000 = 139 ms" 0 "$([ "$(vsw_dur 1000000000 1139000000)" = 139 ] && echo 0 || echo 1)"
	vsw_dur 1139000000 1000000000 >/dev/null
	chk "结束早于开始 ⇒ 无值" 1 "$?"
	chk "median(8,15,141,17) = 16" 0 "$([ "$(vsw_median 8 15 141 17)" = 16 ] && echo 0 || echo 1)"
	chk "median(15) = 15" 0 "$([ "$(vsw_median 15)" = 15 ] && echo 0 || echo 1)"
	vsw_median '' >/dev/null
	chk "空输入没有中位数" 1 "$?"

	vsw_verdict 6 6 300 800 0
	chk "全标记 + 阴性 0 + 中位 300 ≤ 800 ⇒ PASS" 0 "$?"
	vsw_verdict 5 6 300 800 0
	chk "少一个 trial 的标记 ⇒ FAIL" 1 "$?"
	vsw_verdict 6 6 900 800 0
	chk "中位超上限（明显延迟）⇒ FAIL" 1 "$?"
	vsw_verdict 6 6 300 800 1
	chk "阴性对照有变化 ⇒ FAIL" 1 "$?"
	vsw_verdict 6 6 '' 800 0
	chk "没有 settle 数据 ⇒ FAIL" 1 "$?"
	vsw_verdict '' 6 300 800 0
	chk "空参数 ⇒ FAIL" 1 "$?"
	vsw_cleanup_verdict 0 0 0
	chk "收尾干净 ⇒ PASS" 0 "$?"
	vsw_cleanup_verdict 0 1 0
	chk "收尾多了进程 ⇒ FAIL" 1 "$?"
	vsw_cleanup_verdict 0 0 1
	chk "自己起的还在 ⇒ FAIL" 1 "$?"

	# 变异测试：把三道门各改坏一次（只改**内存里那份**），同一份「该红的夹具」必须变红。
	local mut tf
	tf=$(mktemp /tmp/cc-vis-fns.XXXXXX) || {
		echo "selftest: mktemp 失败" >&2
		return 1
	}
	extract_fn() { awk -v fn="$1" 'index($0, fn "() {") == 1 { inn = 1 } inn { print } inn && /^}$/ { exit }' "$SELF"; }
	for mut in \
		's/^\t\[ "\$neg" -eq 0 \] || return 1$/\t:/' \
		's/^\t\[ "\$med" -le "\$bound" \] || return 1$/\t:/' \
		's/^\t\[ "\$ok" -eq "\$want" \] || return 1$/\t:/'; do
		extract_fn vsw_verdict >"$tf"
		if ! sed -i -e "$mut" "$tf" || diff -q <(extract_fn vsw_verdict) "$tf" >/dev/null; then
			fail=$((fail + 1))
			printf '[selftest] 变异（%s）没改到东西 FAIL（锚点失配）\n' "$mut"
			continue
		fi
		if (
			# shellcheck source=/dev/null
			. "$tf" && vsw_verdict 6 6 1200 800 2
		) then
			fail=$((fail + 1))
			printf '[selftest] 变异（%s）⇒ 仍判绿 FAIL\n' "$mut"
		else
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（%s）⇒ 夹具变红 PASS\n' "$mut"
		fi
	done
	# 第 4 处变异：把「落定必须其后全同」改成「只要出现过目标页」⇒ 闪一帧的夹具必须变红
	extract_fn vsw_settle >"$tf"
	if sed -i 's/lastbad + 0 == 0 || lastbad + 0 >= n + 0/0 > 1/' "$tf" &&
		! diff -q <(extract_fn vsw_settle) "$tf" >/dev/null; then
		# 这道门是「把闪一帧当落定」的防线：去掉门后夹具**必须变绿**（说明门真的在拦东西）；
		# 去掉门后仍红 = 夹具对这道门不敏感 ⇒ 判 FAIL。
		if (
			# shellcheck source=/dev/null
			. "$tf" && vsw_settle dddd "$BLIP" >/dev/null
		); then
			ok_n=$((ok_n + 1))
			printf '[selftest] 变异（settle 去掉「其后全同」）⇒ 闪一帧被误判落定（门有效）PASS\n'
		else
			fail=$((fail + 1))
			printf '[selftest] 变异（settle 去掉「其后全同」）⇒ 仍判红（夹具对这道门不敏感）FAIL\n'
		fi
	else
		fail=$((fail + 1))
		printf '[selftest] 变异（settle 去掉「其后全同」）没改到东西 FAIL（锚点失配）\n'
	fi
	rm -f "$tf"
	unset -f extract_fn

	echo "== cc-page-switch-visual selftest $ok_n/$((ok_n + fail)) PASS =="
	[ "$fail" = 0 ] || return 1
	return 0
}

if [ "$SELFTEST" = 1 ]; then
	selftest
	exit $?
fi

# --------------------------------------------------------------------------- 设备侧小工具
dsh() { "$DC" ssh "$1"; }
# ⚠ `ps -eo comm` 只留 15 字符（`gnome-control-center` → `gnome-control-c`）⇒ 一律前缀匹配
cc_count() { dsh "ps -eo comm | grep -c '^${BIN:0:15}'" | tr -dc '0-9'; }
cc_pids() { dsh "ps -eo pid=,comm= | awk '\$2 ~ /^${BIN:0:15}/ {print \$1}'" | tr '\n' ' '; }
as_run() { dsh "$AS_USER $*"; }
settle_windows() { dsh "timeout 12 $AS_USER wlrctl toplevel list 2>/dev/null" | grep -ci "$WINDOW_PAT"; }
wait_window() {
	local i=0
	while [ "$i" -lt "$WAIT_WINDOW" ]; do
		[ "$(settle_windows)" -ge 1 ] && return 0
		sleep 1
		i=$((i + 1))
	done
	return 1
}
# 设备侧抓帧脚本（POSIX sh；整文件 put 到 /tmp 再 sh，见 .pi/AGENT-OPS 设备侧规矩）
DEV_CAP=/tmp/elden-vis-cap.sh
dev_cap() { # dev_cap <region> <outdir> <prefix> <count> <panel|->  → stdout = 帧行
	dsh "timeout -k 2 60 $AS_USER sh $DEV_CAP '$1' '$2' '$3' $4 '$5'"
}

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
TD_ARMED=0
TD_DONE=0
teardown_screen() {
	[ "${TD_ARMED:-0}" = 1 ] || return 0
	[ "$TD_DONE" = 1 ] && return 0
	TD_DONE=1
	TD_ARMED=0
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		printf 'screen_teardown=FAIL reason=missing-helper %s\n' "$SCREEN_TEARDOWN_SH" >&2
		return 4
	fi
	local tout rc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$LOGDIR" 2>&1) || rc=$?
	printf '%s\n' "$tout" >> "$LOGDIR/main.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' >&2 || true
	return "$rc"
}

# --------------------------------------------------------------------------- dry-run
if [ "$DRY" = 1 ]; then
	echo "# cc-page-switch-visual --dry-run（默认）：只打印将执行的调用，不连设备、不建日志目录"
	printf '[dry-run] preflight: %s wait-ssh → 设备侧 elden-wake（远程） → %s unlock → ps 数 %s（非 0 ⇒ rc=3 SKIP）\n' "$DC" "$DC" "$BIN"
	printf '[dry-run] 0) 设备侧抓帧脚本 `put` 到 %s：grim -g <区域> -t png + sha256sum + 每帧记 start/end ns\n' "$DEV_CAP"
	printf '[dry-run] 1) 起 cc `%s %s %s` → 等窗口（≤%ss）→ 全屏抓帧 F1\n' "$AS_USER" "$BIN" "$P1" "$WAIT_WINDOW"
	printf '[dry-run] 2) 切 `%s` → 全屏抓帧 F2 → 宿主机 PIL 差分定采样区（≤%sx%s logical，取变化最密窗口）\n' "$P2" "$REG_CAP_W" "$REG_CAP_H"
	printf '[dry-run] 3) 参考帧：回 %s 抓参考 hash → 切 %s 抓参考 hash\n' "$P1" "$P2"
	printf '[dry-run] 4) 正控 %s 次交替切页：每次抓 %s 帧（采样区）⇒ first_ms/first_lo/settle_ms\n' "$NTRIAL" "$FRAMES"
	printf '[dry-run] 5) 阴性对照：对当前页再激活一次（no-op）⇒ 采样窗内必须 0 帧变化\n'
	printf '[dry-run] 6) 收尾：只 kill 本脚本记的 pid；进程数回到起跑值；输出 + 判定见下\n'
	printf '[dry-run] 判据: 每次 trial 两个标记都要有；settle 中位 ≤ %s ms；阴性 0；收尾干净 ⇒ PASS\n' "$BOUND_MS"
	printf '[dry-run] 输出: trials/first_ms_median/first_lo_ms_median/settle_ms_median/settle_ms_max/sample_ms_median/channel_ms/neg_changes/cleanup/region\n'
	exit 0
fi

# --------------------------------------------------------------------------- 真跑
mkdir -p "$OUT_ROOT"
TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$OUT_ROOT/$TS
mkdir -p "$LOGDIR" || exit 3
LOG=$LOGDIR/main.log
: >"$LOG"
diag() {
	printf '%s\n' "$*" >>"$LOG"
	printf '%s\n' "$*" >&2
}
# 设备已接触（后续会醒屏/起 cc 窗口）：无论正常还是提前退出都要熄屏并读回 dpms=Off
TD_ARMED=1
trap 'teardown_screen || true' EXIT INT TERM

DEVHASH_DIR=/dev/shm/elden-vis

echo "== 1) 前置"
if ! "$DC" wait-ssh 20 >>"$LOG" 2>&1; then
	echo "cc-page-switch-visual: 设备不可达" >&2
	exit 3
fi
PRE_CC=$(cc_count)
[ -n "${PRE_CC:-}" ] || {
	echo "cc-page-switch-visual: 读不到进程列表" >&2
	exit 3
}
if [ "$PRE_CC" != 0 ]; then
	echo "SKIP：设备上已有 $PRE_CC 个 $BIN 进程（pid=$(cc_pids)）（可能用户正在用）⇒ 本脚本不抢它的窗口。" >&2
	exit 3
fi
# 叫醒屏：`kernel/power/scripts/wake-screen.sh` 是**设备侧**脚本（读 /sys/class/drm、用设备上的 ydotool），
# 宿主机直接 `bash` 它只会静默失败（2026-12-01 实测：rc=3 且「出帧=否」，而设备明明亮着）⇒ 一律远程跑
# 设备上的部署件 `/usr/local/bin/elden-wake`，且必须显式给 XDG_RUNTIME_DIR（ssh 继承的是 /run/user/0，
# 会让 grim 找不到合成器）。
if ! dsh "XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=$WAYLAND_DISP sh /usr/local/bin/elden-wake --quiet" >>"$LOG" 2>&1; then
	printf '%s\n' '警告：设备侧 elden-wake 缺失/失败（继续；抓帧门会判）' >&2
fi
if ! "$DC" unlock >>"$LOG" 2>&1; then
	echo "SKIP：解锁失败/不确定（锁屏态下 cc 窗口在锁屏背面 ⇒ 会量出 0 变化，见脚本头「前置」）" >&2
	exit 3
fi
# 解锁后再确认一次：cc 进程数必须仍是 0
PRE_CC=$(cc_count)
[ "$PRE_CC" = 0 ] || {
	echo "SKIP：解锁后出现 $PRE_CC 个 $BIN 进程（可能桌面自启/用户操作）" >&2
	exit 3
}

# 设备侧抓帧脚本
cat >"$LOGDIR/dev-cap.sh" <<'DEVCAP'
#!/bin/sh
# usage: vis-cap.sh <region> <outdir> <prefix> <count> <switch_panel|->
# 输出（stdout，一帧一行）：frame <序号> <抓取开始ns> <抓取结束ns> <sha256前16|MISS>
# 若给了面板：先记 t0 再后台发切换请求，然后立刻开始抓帧（同一进程内的时钟，宿主机不参与计时）。
set -u
REG=$1
OUT=$2
PFX=$3
N=$4
SW=${5:--}
mkdir -p "$OUT" || exit 1
T0=-
if [ "$SW" != "-" ]; then
	T0=$(date +%s%N)
	(timeout 20 gnome-control-center "$SW" >/dev/null 2>&1) &
fi
I=0
while [ "$I" -lt "$N" ]; do
	I=$((I + 1))
	F=$OUT/$PFX-$(printf '%03d' "$I").png
	S=$(date +%s%N)
	grim -g "$REG" -t png "$F" 2>/dev/null
	E=$(date +%s%N)
	H=$(sha256sum "$F" 2>/dev/null | cut -c1-16)
	printf 'frame %s %s %s %s\n' "$I" "$S" "$E" "${H:-MISS}"
done
wait
printf 't0 %s\n' "$T0"
rm -f "$OUT"/"$PFX"-*.png
DEVCAP
"$DC" put "$LOGDIR/dev-cap.sh" "$DEV_CAP" --mode 755 >>"$LOG" 2>&1 || {
	echo "cc-page-switch-visual: 部署设备侧抓帧脚本失败" >&2
	exit 3
}
# 抓帧落盘目录 **必须归桌面用户**（root 建 755 ⇒ 用户 1001 建不了子目录，帧全写失败但脚本不报错，只会得到 hash=MISS。
# 2026-12-01 实测踩到：ref 抓帧三份全 MISS 才发现）
dsh "rm -rf $DEVHASH_DIR; $AS_USER mkdir -p $DEVHASH_DIR" >>"$LOG" 2>&1
dsh "$AS_USER test -w $DEVHASH_DIR && echo writable" | grep -q writable || {
	echo "cc-page-switch-visual: $DEVHASH_DIR 不可写（桌面用户 $DEV_UID）" >&2
	exit 3
}

# 逻辑/physical 比例（grim -g 用 logical，PNG 出 physical）
SCALE=$(dsh "$AS_USER grim -g '0,0 10x10' -t png /dev/shm/sc.png >/dev/null 2>&1; python3 -c \"
import struct
d=open('/dev/shm/sc.png','rb').read(33)
print(struct.unpack('>II', d[16:24])[0]/10)
\"" | tr -dc '0-9.')
case "${SCALE:-}" in '' | *[!0-9.]*)
	echo "cc-page-switch-visual: 读不到屏幕 scale（10x10 探针失败）" >&2
	exit 3
	;;
esac
diag "屏幕 scale = $SCALE"

echo "== 2) 起 cc（$P1）"
pid=$(dsh "rm -f /tmp/elden-vis-cc.log; $AS_USER setsid $BIN $P1 >/tmp/elden-vis-cc.log 2>&1 & echo \$!" | grep -E '^[0-9]+$' | tail -1)
[ -n "${pid:-}" ] || {
	echo "cc-page-switch-visual: 起不来 cc" >&2
	exit 3
}
diag "cc pid=$pid"
wait_window || diag "警告：${WAIT_WINDOW}s 内没等到 cc 窗口"
sleep "$SETTLE"

cleanup_cc() {
	[ -n "${pid:-}" ] || return 0
	dsh "kill -TERM $pid 2>/dev/null; sleep 1; kill -KILL $pid 2>/dev/null; true" >>"$LOG" 2>&1
}
trap 'cleanup_cc' EXIT INT TERM

echo "== 3) 标定采样区（F1 vs F2 全屏差分）"
"$DC" grab "$LOGDIR/f1.png" >>"$LOG" 2>&1 || {
	echo "cc-page-switch-visual: 全屏抓帧 F1 失败" >&2
	exit 3
}
dsh "timeout 15 $AS_USER $BIN $P2 >/dev/null 2>&1; echo switched" >>"$LOG" 2>&1
sleep "$SETTLE"
"$DC" grab "$LOGDIR/f2.png" >>"$LOG" 2>&1 || {
	echo "cc-page-switch-visual: 全屏抓帧 F2 失败" >&2
	exit 3
}
REGION=$(python3 - "$LOGDIR/f1.png" "$LOGDIR/f2.png" "$SCALE" "$REG_CAP_W" "$REG_CAP_H" <<'PY'
import sys
from PIL import Image, ImageChops
f1, f2, scale, capw, caph = sys.argv[1], sys.argv[2], float(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
a = Image.open(f1).convert('RGB')
b = Image.open(f2).convert('RGB')
d = ImageChops.difference(a, b)
bb = d.getbbox()
if bb is None:
    print('EMPTY')
    print('两帧逐像素相同 ⇒ 面板对无效（cc 收到未知面板 id 会静默 no-op），不量', file=sys.stderr)
    raise SystemExit(1)
# 变化掩码降采样到 logical 分辨率，取「变化像素最多」的 capw x caph 窗口
W, H = a.size
lw, lh = int(W / scale), int(H / scale)
m = d.convert('L').resize((lw, lh))
px = list(m.getdata())
def at(x, y):
    return 1 if px[y * lw + x] > 12 else 0
# 前缀和
S = [[0] * (lw + 1) for _ in range(lh + 1)]
for y in range(lh):
    row = 0
    for x in range(lw):
        row += at(x, y)
        S[y + 1][x + 1] = S[y][x + 1] + row
capw = min(capw, lw)
caph = min(caph, lh)
# 排除顶部 30 logical 像素（状态栏时钟会自己变，不能当作“切页”信号）
ytop = 34
best = (-1, 0, 0)
for y in range(ytop, lh - caph + 1):
    for x in range(0, lw - capw + 1, 5):
        s = S[y + caph][x + capw] - S[y][x + capw] - S[y + caph][x] + S[y][x]
        if s > best[0]:
            best = (s, x, y)
if best[0] <= 0:
    print('EMPTY')
    print('变化掩码里没有可用窗口 ⇒ 不量', file=sys.stderr)
    raise SystemExit(1)
_, rx, ry = best
# 物理 bbox 裁到采样窗口内（打印用）
print('%d,%d %dx%d' % (rx, ry, capw, caph))
print('changed_logical_px=%d bbox_phys=%s window_changed=%d' % (
    sum(1 for v in px if v > 12), bb, best[0]), file=sys.stderr)
PY
) || {
	echo "cc-page-switch-visual: 标定失败（面板对无效 / 无可用采样窗口），见 $LOGDIR/" >&2
	exit 1
}
REGION=$(printf '%s\n' "$REGION" | head -1)
[ "$REGION" != "EMPTY" ] || {
	echo "cc-page-switch-visual: 标定判 EMPTY（面板对无视觉差异）⇒ FAIL" >&2
	exit 1
}
diag "采样区（logical）= $REGION"
# 采样区尺寸核对（PNG 尺寸必须是 logical × scale）
GSIZE=$(dsh "$AS_USER grim -g '$REGION' -t png /dev/shm/rs.png >/dev/null 2>&1; python3 -c \"
import struct
d=open('/dev/shm/rs.png','rb').read(33)
w,h=struct.unpack('>II', d[16:24]); print('%dx%d'%(w,h))
\"")
diag "采样区实抓尺寸 = $GSIZE（期望 logical×$SCALE）"
echo "region=$REGION" >>"$LOGDIR/summary.txt"
echo "region_png=$GSIZE" >>"$LOGDIR/summary.txt"

# h_get <prefix> → 该前缀首帧的 hash（ref 抓帧用，count=1）
h_of() { printf '%s\n' "$1" | awk '$1 == "frame" && NF >= 5 { print $5; exit }'; }

echo "== 4) 参考帧（$P1 / $P2）"
# 当前在 P2；先抓 P2 参考，再回 P1 抓 P1 参考，最后回 P2 作为第一次 trial 的出发页
REF_P2=$(h_of "$(dev_cap "$REGION" "$DEVHASH_DIR" refp2 1 -)")
dsh "timeout 15 $AS_USER $BIN $P1 >/dev/null 2>&1; echo back-p1" >>"$LOG" 2>&1
sleep "$SETTLE"
REF_P1=$(h_of "$(dev_cap "$REGION" "$DEVHASH_DIR" refp1 1 -)")
dsh "timeout 15 $AS_USER $BIN $P2 >/dev/null 2>&1; echo back-p2" >>"$LOG" 2>&1
sleep "$SETTLE"
REF_P2B=$(h_of "$(dev_cap "$REGION" "$DEVHASH_DIR" refp2b 1 -)")
diag "参考 hash: P1=$REF_P1 P2=$REF_P2 P2(复抓)=$REF_P2B"
for v in "${REF_P1:-}" "${REF_P2:-}" "${REF_P2B:-}"; do
	case "$v" in
	'' | MISS)
		echo "cc-page-switch-visual: 参考帧抓取失败（hash=$v）" >&2
		exit 1
		;;
	esac
done
if [ "$REF_P2" != "$REF_P2B" ]; then
	echo "cc-page-switch-visual: 采样区在 $P2 上不可复现（两次参考 hash 不同：$REF_P2 vs $REF_P2B）⇒ 该区域/该面板有持续动画，判据不成立（换 --p1/--p2 或缩区域）。" >&2
	exit 1
fi

echo "== 5) 正控（$NTRIAL 次交替切页）"
FIRST_MS=()
FIRST_LO=()
SETTLE_MS=()
SAMPLES=()
cur=$P2
ok_trials=0
k=0
while [ "$k" -lt "$NTRIAL" ]; do
	k=$((k + 1))
	if [ "$cur" = "$P2" ]; then
		tgt=$P1
		ref_from=$REF_P2
		ref_to=$REF_P1
	else
		tgt=$P2
		ref_from=$REF_P1
		ref_to=$REF_P2
	fi
	OUT=$(dev_cap "$REGION" "$DEVHASH_DIR" "t$k" "$FRAMES" "$tgt")
	printf '%s\n' "$OUT" >"$LOGDIR/trial-$k.log"
	T0=$(vsw_t0 "$OUT" || echo '')
	FI=$(vsw_first "$ref_from" "$OUT" || echo '')
	SI=$(vsw_settle "$ref_to" "$OUT" || echo '')
	# 采样间隔：全部帧抓取耗时的中位
	mapfile -t durs < <(printf '%s\n' "$OUT" | awk '$1 == "frame" && NF >= 5 { printf "%d\n", ($4 - $3) / 1000000 + 0.5 }')
	SAMPLE=$(vsw_median "${durs[@]}" 2>/dev/null || echo '')
	case "${SAMPLE:-}" in '' | *[!0-9]*) SAMPLE='' ;; esac
	[ -n "${SAMPLE:-}" ] && SAMPLES+=("$SAMPLE")
	if [ -z "${T0:-}" ] || [ -z "${FI:-}" ] || [ -z "${SI:-}" ]; then
		diag "trial#$k $cur→$tgt：缺标记（t0=${T0:-无} first=${FI:-无} settle=${SI:-无}）⇒ 本 trial 不成立"
		cur=$tgt
		continue
	fi
	t_first=$(vsw_field "$FI" start "$OUT")
	t_prev_start=$(vsw_field $((FI - 1)) start "$OUT" 2>/dev/null || echo "$T0")
	t_settle=$(vsw_field "$SI" start "$OUT")
	f_ms=$(vsw_dur "$T0" "$t_first")
	flo_ms=$(vsw_dur "$T0" "$t_prev_start")
	s_ms=$(vsw_dur "$T0" "$t_settle")
	# 首变之前必须有「没变」的帧，否则说明采样一开始就已经在动（出发页没落定）
	if [ "${FI:-0}" -le 1 ]; then
		diag "trial#$k $cur→$tgt：第一帧就已变化（出发页没停稳）⇒ 本 trial 不成立"
		cur=$tgt
		continue
	fi
	ok_trials=$((ok_trials + 1))
	FIRST_MS+=("$f_ms")
	FIRST_LO+=("$flo_ms")
	SETTLE_MS+=("$s_ms")
	diag "trial#$k $cur→$tgt：first=$f_ms ms（下界 $flo_ms）settle=$s_ms ms sample=${SAMPLE:-?} ms（帧 $FI/$SI）"
	cur=$tgt
done

echo "== 6) 阴性对照（对当前页再激活一次）"
NEG_OUT=$(dev_cap "$REGION" "$DEVHASH_DIR" neg 6 "$cur")
printf '%s\n' "$NEG_OUT" >"$LOGDIR/negative.log"
if [ "$cur" = "$P2" ]; then ref_cur=$REF_P2; else ref_cur=$REF_P1; fi
NEG_CHANGES=$(printf '%s\n' "$NEG_OUT" | awk -v r="$ref_cur" '$1 == "frame" && NF >= 5 && $5 != r && $5 != "MISS" { n++ } END { print n + 0 }')
NEG_MISS=$(printf '%s\n' "$NEG_OUT" | grep -c 'MISS' || true)
diag "阴性：变化帧 $NEG_CHANGES / MISS 帧 $NEG_MISS（对 $cur 再激活）"

echo "== 7) 通道开销（no-op 激活 5 次，只作参考不计入判据）"
CH=()
for i in 1 2 3 4 5; do
	ms=$(dsh "s=\$(date +%s%N); timeout 15 $AS_USER $BIN $cur >/dev/null 2>&1; e=\$(date +%s%N); echo \$(( (e-s)/1000000 ))" | tr -dc '0-9')
	case "${ms:-}" in '' | *[!0-9]*) continue ;; esac
	CH+=("$ms")
done
CHANNEL=$(vsw_median "${CH[@]}" 2>/dev/null || echo '')

echo "== 8) 收尾 + 判定"
cleanup_cc
trap - EXIT INT TERM
dsh "rm -rf $DEVHASH_DIR /dev/shm/sc.png /dev/shm/rs.png /tmp/elden-vis-cc.log 2>/dev/null; true" >>"$LOG" 2>&1
TEARDOWN=PASS
teardown_screen || TEARDOWN=FAIL
trap - EXIT INT TERM
POST_CC=$(cc_count)
MINE=0
[ -n "${pid:-}" ] && dsh "kill -0 $pid 2>/dev/null" >/dev/null 2>&1 && MINE=1
CLEAN=ok
vsw_cleanup_verdict "${PRE_CC:-}" "${POST_CC:-}" "$MINE" || CLEAN=partial

F_MED=$(vsw_median "${FIRST_MS[@]}" 2>/dev/null || echo '')
FLO_MED=$(vsw_median "${FIRST_LO[@]}" 2>/dev/null || echo '')
S_MED=$(vsw_median "${SETTLE_MS[@]}" 2>/dev/null || echo '')
S_MAX=$(printf '%s\n' "${SETTLE_MS[@]:-}" | awk '$1 ~ /^[0-9]+$/ { if ($1 > m) m = $1 } END { if (m != "") print m }')
SMAP_MED=$(vsw_median "${SAMPLES[@]}" 2>/dev/null || echo '')

printf 'trials=%s\nfirst_ms_median=%s\nfirst_lo_ms_median=%s\nsettle_ms_median=%s\nsettle_ms_max=%s\nsample_ms_median=%s\nchannel_ms=%s\nneg_changes=%s\ncleanup=%s\nregion=%s\n' \
	"$ok_trials" "${F_MED:-}" "${FLO_MED:-}" "${S_MED:-}" "${S_MAX:-}" "${SMAP_MED:-}" "${CHANNEL:-}" "$NEG_CHANGES" "$CLEAN" "$REGION"
diag "trial 成立 $ok_trials/$NTRIAL；first 中位 ${F_MED:-?} ms；settle 中位 ${S_MED:-?} ms（最大 ${S_MAX:-?}）；采样间隔 ${SMAP_MED:-?} ms；通道 ${CHANNEL:-?} ms；阴性 $NEG_CHANGES；收尾 $CLEAN（pre=$PRE_CC post=${POST_CC:-?} mine=$MINE）"

if vsw_verdict "$ok_trials" "$NTRIAL" "${S_MED:-}" "$BOUND_MS" "$NEG_CHANGES" && [ "$CLEAN" = ok ] && [ "$TEARDOWN" = PASS ]; then
	echo "结论：PASS —— $ok_trials/$NTRIAL 次切页都测到「首变 → 落定」；settle 中位 ${S_MED} ms（最大 ${S_MAX} ms，上限 ${BOUND_MS} ms）；首变中位 ${F_MED} ms（真值在 ${FLO_MED}–${F_MED} ms）；采样间隔 ${SMAP_MED:-?} ms；阴性对照 ${NEG_CHANGES} 帧变化（应为 0）"
	rc=0
else
	echo "结论：FAIL —— trial 成立 $ok_trials/$NTRIAL、settle 中位 ${S_MED:-?}ms（上限 ${BOUND_MS}）、阴性 ${NEG_CHANGES} 帧（应 0）、收尾 $CLEAN；逐帧看 $LOGDIR/trial-*.log"
	rc=1
fi
echo "日志：$LOGDIR/（f1.png / f2.png / trial-*.log / negative.log / main.log）"
exit "$rc"
