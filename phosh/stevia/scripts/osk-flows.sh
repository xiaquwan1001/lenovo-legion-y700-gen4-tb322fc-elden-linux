#!/bin/bash
# osk-flows.sh — 把 phosh/Stevia 侧四件「真人手指」验收改成**机器判据**（T55 / T49 / T58 / T28）
# 自检：phosh/stevia/scripts/osk-flows-selftest.sh（`--selftest` 会 exec 到它）；判据细节：phosh/archive/20261219-reports-old/osk-flows-20261201.md
#
# 为什么要这个脚本：`TASKS/NEXT.md` 里 T55/T49/T58/T28 的余项都写着「需真手指 / 需人」。
# 但 `reports/` 里已经有两条实测改变了这件事：
#   ① 注入触摸**点不动宿主 OSK（layer-shell）上的键**（#755 / device/archive/20261219-reports-old/device-automation-inventory-20261130.md §G3），
#      所以「拿坐标盲点 OSK 键」永远只能靠人；
#   ② 但 **AT-SPI 的 DoAction 能按名字点 Stevia 的键**（phosh/archive/20261219-reports-old/atspi-probe-20261130.md §4：
#      锁屏数字键 = `button|点击`，就是这么点的；DoAction 实测返回 true）。
# ⇒ 语义动作（AT-SPI）+ 控件文本读数（靶子件 `--dump`）能把这四件改成可判红的 check。
# 本脚本因此**不**用坐标盲点当判据（AGENT-OPS §3），一切设备访问经 device/scripts/device-ctl。
#
# 用法（宿主侧运行）：
#   phosh/stevia/scripts/osk-flows.sh --help                        # 完整说明
#   phosh/stevia/scripts/osk-flows.sh all                           # 默认 = --dry-run：只打印将执行的 device-ctl 调用
#   phosh/stevia/scripts/osk-flows.sh --go backspace                # 真跑 T55（会起一个自己的临时输入框，跑完关掉）
#   phosh/stevia/scripts/osk-flows.sh --go all --json
#   phosh/stevia/scripts/osk-flows.sh --selftest                    # 纯离线自检（device-ctl / a11y 全换桩，绝不连设备）
#
# 四项判据（逐项细节、判红理由、假绿风险、需人清单 = phosh/archive/20261219-reports-old/osk-flows-20261201.md）：
#   [stock]    backspace T55   一次「删除动作」恰好删 1 个字符：靶子里 'abcde' → 'abcd'，第二次删除再 −1，
#                   且正文里不得出现字面 'KEY_BACKSPACE'（stevia#127 那一面）。
#                   ⚠ 判的是**删除语义**（OSK ⌫ 经 layout/0006 走的就是同一条 delete_surrounding_text）；
#                   「手指落在 ⌫ 图标上」那一维仍需人（见报告 §T55 边界）。
#   [overlay]  keypad    T49   数字面板 → 布局菜单 → 出现精确名 `Keypad` → DoAction 点它 → 又回到数字面板（依赖本地 layout 0003/0004）。
#                   判据 = Stevia 数字键 a11y 节点数 pre(≤基线) → mid(≥1，菜单开着) → post(≥1 且 == mid)。
#                   注入触摸到不了 OSK ⇒ STEVIA_A11Y≠enabled 时 SKIP（不假装能判）。
#   [stock]    completion T58  completion 模式的输入框被**真实点击**（真指针 BTN_LEFT，非 `ydotool click`——
#                   本机实测它是静默空操作）之后，文本能提交上屏：CLICKS 增加 且 提交文本非空。
#                   ⚠ **不含真人口述**：那一段仍需人（或 --use-bridge 灌 fixture wav）。
#   [obsolete] popup     T28   本机**判不了** ⇒ 固定 SKIP 并点名仍需人（旧 phoc popup 路，stock 0.59 无消费方）：可视层要在真会话里独占 IM 座位，
#                   而 phoc 恒把 IM 中继给 Stevia，停 OSK 会让 gnome-session 判必需组件失败
#                   （ime/archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md §2.3）。
#
# 退出码：0 = 跑完且无 FAIL（允许 SKIP）；1 = 任一 FAIL；2 = 用法错；
#         3 = 前置缺失（device-ctl / AT-SPI 实现件不在位，或 --go 后设备不可达）。
# 日志：device/out/osk-flows/<ts>/{main.log,<flow>.log,plan.txt,uiclick.c,keypad-{pre,menu,post}.json}
#
# 纪律：
#   * 一切设备访问经 $DEVICE_CTL 的**现成**子命令：wait-ssh / ssh / grab / windows / assert-window /
#     ps / unlock / a11y-dump / assert-a11y / put / get。**本脚本无一处裸 ssh**，也不改 device-ctl；
#     需要「一次往返跑一串设备命令」时用 `device-ctl ssh '<POSIX sh>'`（锁与 timeout -k 都在 device-ctl 里）。
#   * 写设备文件只用 `device-ctl put`（PITFALLS #800：`ssh 'cat > f'` 会静默写 0 字节）。
#   * 收尾只关**自己起的**靶子（按 app-id 精确匹配自己的命令行），绝不扫别人的进程/窗口
#     —— 用户那扇 mpv 窗不归本脚本管（app-id 白名单式匹配，见 kill_target）。
#
# 环境覆盖（验收用的接缝；正常跑不需要设）：
#   DEVICE_CTL=<path>             被调用的 device-ctl（默认 device/scripts/device-ctl；自检时指桩）
#   ATSPI_PROBE=<path>            语义点选实现（默认 phosh/ux/scripts/atspi-probe.sh；--apply 才真发 DoAction）
#   STEVIA_A11Y=auto|enabled      设备上 phosh-osk-stevia 是否注册了 AT-SPI（现值需现读，见报告 §2）；
#                                 非 enabled ⇒ keypad 判不了 ⇒ SKIP
#   OSK_FLOWS_TARGET=<设备路径>    靶子件在设备上的路径（默认 /usr/local/bin/elden-osk-flow-target）
#   OSK_FLOWS_TARGET_SRC=<本地路径> 靶子源件（默认 distro/packaging/elden-userland/files/usr/local/bin/…）
#   OSK_FLOWS_AUTO_INSTALL=1      靶子缺失时用 device-ctl put 自动装（默认 0 ⇒ SKIP 并打印装它的命令）
#   OSK_FLOWS_OUT=<dir>           日志根（默认 device/out/osk-flows）
#   OSK_FLOWS_SELFTEST=<path>     自检脚本（默认 phosh/stevia/scripts/osk-flows-selftest.sh）
#   POPUP_PROBE=<path>            T28 探针件（只用于 --print-popup-plan 打印人工命令）
#   OSK_FLOWS_CLICK_ABS_X/Y       真指针点击的标定值（先跑 --print-click-calib；未设 ⇒ completion SKIP）
#   OSK_FLOWS_CLICK_HOLD_MS / OSK_FLOWS_CLICK_PRE_CMD   点击节奏 / 点击前的一条设备命令（保屏不 dim 等）
#   OSK_FLOWS_CLICK_ABS_X / OSK_FLOWS_CLICK_ABS_Y       completion 的落点标定 = **portrait 物理坐标**
#                                                       （`uinput-touch tap` 口径；先跑 --print-click-calib 取 ENTRY_TOUCH_X/Y）
#   BACKSPACE_INITIAL / BACKSPACE_EXPECTED_AFTER / BACKSPACE_LITERAL   T55 判据常数
#   KEYPAD_DIGIT_MIN / KEYPAD_BASELINE_MAX / KEYPAD_MENU_KEY_NAME / KEYPAD_MENU_ITEM_NAME   T49 判据常数
#   SETTLE_LAUNCH / SETTLE_TAP / SETTLE_ACTION / SETTLE_POLL_STEP / SETTLE_ACTION_MAX        节奏
#   VOSK_BRIDGE_UNIT / OSK_FLOWS_VOICE_FIXTURE          completion 的 --use-bridge 变体
set -uo pipefail

SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)

DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
PROBE=${ATSPI_PROBE:-$ROOT/phosh/ux/scripts/atspi-probe.sh}
POPUP_PROBE=${POPUP_PROBE:-$ROOT/ime/phoc-ime/patches/phoc-ime-popup-20261129/probe/popup-probe}
TARGET_DEV=${OSK_FLOWS_TARGET:-/usr/local/bin/elden-osk-flow-target}
TARGET_SRC=${OSK_FLOWS_TARGET_SRC:-$ROOT/distro/packaging/elden-userland/files/usr/local/bin/elden-osk-flow-target}
STEVIA_A11Y=${STEVIA_A11Y:-auto}
RUNROOT=${OSK_FLOWS_OUT:-$ROOT/device/out/osk-flows}
TARGET_MIN_BYTES=${OSK_FLOWS_TARGET_MIN_BYTES:-2000}

# 节奏（设备侧注入设备每次 UI_DEV_CREATE/DESTROY 有 400 ms 建立 + 120 ms 收尾；连拍别小于 1 s）
SETTLE_LAUNCH=${SETTLE_LAUNCH:-3}
SETTLE_TAP=${SETTLE_TAP:-1.2}
SETTLE_ACTION=${SETTLE_ACTION:-1.5}
SETTLE_POLL_STEP=${SETTLE_POLL_STEP:-1}
SETTLE_ACTION_MAX=${SETTLE_ACTION_MAX:-6}

# T55 判据常数（「为什么不会恒 PASS」= phosh/archive/20261219-reports-old/osk-flows-20261201.md §T55）
BACKSPACE_INITIAL=${BACKSPACE_INITIAL:-abcde}
BACKSPACE_EXPECTED_AFTER=${BACKSPACE_EXPECTED_AFTER:-abcd}
BACKSPACE_LITERAL=${BACKSPACE_LITERAL:-KEY_BACKSPACE}

# T49 判据常数（2026-12-01 上机重定口径，见 phosh/archive/20261219-reports-old/osk-t49-keypad-roundtrip-20261201.md）：
#   * **起点就是数字面板**（靶子 purpose=digits ⇒ OSK 直接出 PosKeypad）：pre 断言 = 可见数字键 ≥ KEYPAD_PRE_MIN。
#     旧口径「进入前数字键应 0 个」实测永不成立（pre 恒 10）⇒ 换成下面这条真回程。
#   * **回程要有「真的离开过」的证据**：先点 ABC（切字母 deck），字母 deck 上可见数字键必须 = 0，
#     再从布局菜单点「小键盘/Keypad」回数字面板，post 的可见数字键必须回到 pre 的值。
#   * **可见** = extents 有真实坐标：deck 里隐藏的控件仍留在 a11y 树里（extents = INT_MIN 哨兵），
#     只数「有动作」会把隐藏 deck 的键也算进来 ⇒ 必须连 extents 一起看（本项的头号假绿源）。
#   * 布局菜单键是 **patch 0004 给 keypad 加的第 5 行整行按钮**，AT-SPI 里没有名字（icon-only）
#     ⇒ 只能按「无名 + 可点 + 整行宽」定位，再用**精确 path** DoAction（atspi-probe --path）。
KEYPAD_ABC_KEY=${KEYPAD_ABC_KEY:-ABC}
KEYPAD_MENU_ITEM_RE=${KEYPAD_MENU_ITEM_RE:-^(小键盘|Keypad)$}
KEYPAD_PRE_MIN=${KEYPAD_PRE_MIN:-10}
KEYPAD_DIGIT_MIN=${KEYPAD_DIGIT_MIN:-1}

# 真指针点击标定值（grim 帧 3040x1902 = 物理像素；换算 px=3·Y_logical、py=3·(1013−X_logical)，
# 实测自 phosh/archive/20261219-reports-old/stevia-127-trace-20261201.md §3.1）。不做静态坐标表（#769）。
CLICK_ABS_X=${OSK_FLOWS_CLICK_ABS_X:-}
CLICK_ABS_Y=${OSK_FLOWS_CLICK_ABS_Y:-}
CLICK_HOLD_MS=${OSK_FLOWS_CLICK_HOLD_MS:-80}

VOSK_BRIDGE_UNIT=${VOSK_BRIDGE_UNIT:-elden-vosk-bridge.service}
OSK_FLOWS_VOICE_FIXTURE=${OSK_FLOWS_VOICE_FIXTURE:-/var/lib/elden/voice/fixture.wav}

GO=0 # --go 才真动设备（真正驱动分支的开关是下面的 DRY：--go ⇒ DRY=0）
JSON=0
DRY=1                                 # 默认 dry-run：不建日志目录、不取锁、不连设备
SELFTEST_MODE=0
LIST_ONLY=0
PRINT_CLICK_CALIB=0
USE_BRIDGE=0
FLOW=""

FLOWS="backspace keypad completion popup"
# N4 两态标签：stock=官方 0.59 也判的协议/事件；overlay=依赖本地补丁；obsolete=旧路固定 SKIP
flow_tag() {
	case "$1" in
	backspace|completion) echo stock ;;
	keypad) echo overlay ;;
	popup) echo obsolete ;;
	*) echo stock ;;
	esac
}

usage() { sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'; }

die_usage() {
	echo "osk-flows: $*" >&2
	echo "用法：phosh/stevia/scripts/osk-flows.sh [--dry-run|--go] [--json] [--list] <backspace|keypad|completion|popup|all>" >&2
	exit 2
}

# --------------------------------------------------------------------------- 参数

for a in "$@"; do
	case "$a" in
	--go) # GO 只用于「--go + --print-click-calib」这类需要已建日志目录的诊断分支
		GO=1
		DRY=0
		;;
	--dry-run) DRY=1 ;;
	--json) JSON=1 ;;
	--list) LIST_ONLY=1 ;;
	--selftest) SELFTEST_MODE=1 ;;
	--use-bridge) USE_BRIDGE=1 ;;
	--print-click-calib) PRINT_CLICK_CALIB=1 ;;
	--print-popup-plan)
		echo "--print-popup-plan 需要先初始化日志目录；与 --go 同用（见 --help 的 popup 一节）" >&2
		die_usage "未知选项 '$a'"
		;;
	-h | --help) usage; exit 0 ;;
	backspace | keypad | completion | popup | all)
		[ -z "$FLOW" ] || die_usage "只接受一个流程名（已有 '$FLOW'，又来 '$a'）"
		FLOW=$a ;;
	-*) die_usage "未知选项 '$a'（--help）" ;;
	*) die_usage "未知参数 '$a'（--help）" ;;
	esac
done

if [ "$SELFTEST_MODE" = 1 ]; then
	exec bash "${OSK_FLOWS_SELFTEST:-$ROOT/phosh/stevia/scripts/osk-flows-selftest.sh}"
fi

if [ "$LIST_ONLY" = 1 ]; then
	# --list 不要求流程名（列的就是「有哪些流程可跑」）
	read -ra LIST_ARR <<<"$FLOWS"
	printf '%s\n' "${LIST_ARR[@]}"
	exit 0
fi

[ -n "$FLOW" ] || die_usage "缺流程名（$FLOWS / all）"
if [ "$FLOW" = all ]; then
	read -ra SEL <<<"$FLOWS"
else
	SEL=("$FLOW")
fi

# --------------------------------------------------------------------------- 输出与记录

TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$RUNROOT/$TS
LOG=/dev/null
NPASS=0
NFAIL=0
NSKIP=0
NAMES=()
STS=()
DETS=()

diag() { printf '%s\n' "$*" >>"$LOG"; }

record() { # record <name> <status> <detail>
	NAMES+=("$1")
	STS+=("$2")
	DETS+=("$3")
	case "$2" in
	PASS) NPASS=$((NPASS + 1)) ;;
	FAIL) NFAIL=$((NFAIL + 1)) ;;
	SKIP) NSKIP=$((NSKIP + 1)) ;;
	esac
	[ "$JSON" = 1 ] || printf '[%s] %-11s %s [tag=%s]\n' "$2" "$1" "$3" "$(flow_tag "$1")"
}

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\000-\037'; }

print_json() { # print_json <rc>
	local i sep=""
	printf '{"device":"TB322FC/elden","rc":%s,"ok":%s,"logdir":"%s","summary":{"pass":%d,"fail":%d,"skip":%d},"checks":[' \
		"$1" "$([ "$1" = 0 ] && echo true || echo false)" "$(json_escape "$LOGDIR")" \
		"$NPASS" "$NFAIL" "$NSKIP"
	for i in "${!NAMES[@]}"; do
		printf '%s{"name":"%s","status":"%s","detail":"%s"}' "$sep" \
			"$(json_escape "${NAMES[$i]}")" "${STS[$i]}" "$(json_escape "${DETS[$i]}")"
		sep=","
	done
	printf ']}\n'
}

# --------------------------------------------------------------------------- 设备侧统一口

DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
# 与 device-ctl 的 AS_USER 同口径（root 裸跑 grim/wtype/靶子都连不上合成器会话）
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=${WAYLAND_DISP:-wayland-0}"

dctl() { # dctl <device-ctl 子命令> [参数...] → stdout+stderr = 输出，rc = device-ctl 的 rc
	"$DC" "$@" 2>&1
}

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
DEVICE_TEARDOWN_ARMED=0
teardown_screen() {
	[ "$DRY" = 1 ] && return 0
	[ "$DEVICE_TEARDOWN_ARMED" = 1 ] || return 0
	DEVICE_TEARDOWN_ARMED=0
	local tout rc=0
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		printf 'screen_teardown=FAIL reason=missing-helper\n' >>"$LOG"
		return 4
	fi
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$LOGDIR" 2>&1) || rc=$?
	printf '%s\n' "$tout" >>"$LOG" 2>/dev/null || true
	if [ "${JSON:-0}" = 1 ]; then
		printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' >>"$LOG" 2>/dev/null || true
	else
		printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' >&2 || true
	fi
	return "$rc"
}
arm_teardown() {
	[ "$DRY" = 1 ] && return 0
	DEVICE_TEARDOWN_ARMED=1
	trap 'teardown_screen || true' EXIT
}

# dsh <POSIX sh 片段> —— 经 device-ctl ssh 在设备上跑（root 身份；要会话身份时片段自带 $AS_USER）
dsh() { dctl ssh "$1"; }

remote_probe_json() { # remote_probe_json [max_depth] → stdout = probe --list --json 的数组，rc = probe rc
	# 不在这里处理 --dry-run：调用方在 dry-run 分支里根本不会走到这里。
	"$PROBE" --list --json --max-depth "${1:-12}" 2>>"$LOG"
}

probe_count() { # probe_count <json-file> <actions-ERE> <name-ERE> [app-ERE] -> 计数
	# rc=1 表示 JSON 读不了 / 正则不合法（调用方必须当成「判不了」，不能当 0）
	python3 - "$1" "$2" "$3" "${4:-}" <<'PY'
import json
import re
import sys

path, actions_re, name_re, app_re = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
try:
    with open(path, encoding="utf-8") as fh:
        rows = json.load(fh)
except Exception as exc:
    sys.stderr.write("probe_count: 读不到 probe JSON（%s）: %s\n" % (path, exc))
    sys.exit(1)
if not isinstance(rows, list):
    sys.stderr.write("probe_count: JSON 顶层不是数组（probe --list --json 的形态变了？）\n")
    sys.exit(1)
try:
    fa, fn = re.compile(actions_re), re.compile(name_re)
    fapp = re.compile(app_re) if app_re else None
except re.error as exc:
    sys.stderr.write("probe_count: 正则不合法: %s\n" % exc)
    sys.exit(1)
n = 0
for node in rows:
    if not isinstance(node, dict):
        continue
    if fapp and not fapp.search(str(node.get("app") or "")):
        continue
    if not fa.search(" ".join(node.get("actions") or [])):
        continue
    if fn.search(str(node.get("name") or "")):
        n += 1
print(n)
PY
}

probe_named_exact() { # probe_named_exact <json-file> <精确名> [app-ERE] -> 计数（不看 actions ⇒ 菜单项也数得到）
	python3 - "$1" "$2" "${3:-}" <<'PY'
import json
import re
import sys

path, name, app_re = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    with open(path, encoding="utf-8") as fh:
        rows = json.load(fh)
except Exception as exc:
    sys.stderr.write("probe_named_exact: 读不到 probe JSON: %s\n" % exc)
    sys.exit(1)
if not isinstance(rows, list):
    sys.stderr.write("probe_named_exact: JSON 顶层不是数组\n")
    sys.exit(1)
fapp = re.compile(app_re) if app_re else None
n = 0
for node in rows:
    if not isinstance(node, dict):
        continue
    if fapp and not fapp.search(str(node.get("app") or "")):
        continue
    if str(node.get("name") or "") == name:
        n += 1
print(n)
PY
}

# 靶子的机读读数（`--dump` 的 stdout 键值行；口径见靶子源件头注）：
#   MODE / PID / WINDOW_MAPPED=<yes|no> / CLICKS=<n> / IM_PURPOSE=<gtk 名>
#   TEXT_BASE=<初值> / TEXT=<事件序号><TAB><当前正文>
#   COMMIT_COUNT=<n> / COMMITTED=<事件序号><TAB><最近一次提交的文本>
#   COMPLETION_ACTIVE=<yes|no>
read_target() { dsh "timeout 5 $AS_USER $TARGET_DEV --dump --app-id $1 2>/dev/null"; }

target_field() { # target_field <dump输出> <字段> -> 最后一次出现的值
	printf '%s\n' "$1" | sed -n "s/^$2=//p" | tail -1
}

target_text() { # target_text <dump输出> -> 当前正文（原样字节，含空格）
	printf '%s\n' "$1" | sed -n 's/^TEXT=[0-9][0-9]*\t//p' | tail -1
}

target_committed() { # target_committed <dump输出> -> 最近一次提交上屏的文本
	printf '%s\n' "$1" | sed -n 's/^COMMITTED=[0-9][0-9]*\t//p' | tail -1
}

# 长度单位 = **字节**（wc -c）：一次语音提交是 UTF-8 多字节，按「字符数」比会随 locale 漂。
# 断言只用「恰好 −1 字节」与「变长了」两种单调量，单位在结论里逐字写明。
byte_len() { printf '%s' "$1" | wc -c | tr -dc '0-9'; }

# 语义动作：AT-SPI DoAction(0)（--apply 真发）。安全闸在 phosh/ux/scripts/atspi-probe.py：
# app 不在白名单 ⇒ rc=3；无匹配 ⇒ 4；bus 不通 ⇒ 5；节点无动作 ⇒ 6（全部原样透传）。
action_fire() { # action_fire <名字> [app]
	local name=$1 app=${2:-phosh-osk-stevia} out rc=0
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s --name %s --app %s --apply\n' "$PROBE" "$name" "$app"
		return 0
	fi
	out=$("$PROBE" --name "$name" --app "$app" --apply 2>&1) || rc=$?
	diag "$out"
	return $rc
}

action_fire_path() { # action_fire_path <精确 AT-SPI path> [app] —— 无名图标按钮的唯一可点方式
	local path=$1 app=${2:-phosh-osk-stevia} out rc=0
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %s --path %s --app %s --apply\n' "$PROBE" "$path" "$app"
		return 0
	fi
	out=$("$PROBE" --path "$path" --app "$app" --apply 2>&1) || rc=$?
	diag "$out"
	return $rc
}

# keypad_probe <mode> <json> [ERE] —— T49 的读数器（纯函数，离线可测）
#   digits    可见(extents 有真坐标)且有点击动作、名字是单个数字的 OSK 节点数
#   item      名字**整名**匹配 ERE 且有点击动作的 OSK 节点数（菜单项）
#   item-name 同上但打印第一个匹配节点的名字（DoAction 要按名字点）
#   menu-key  布局菜单键的 AT-SPI path（无名 + 可点 + 宽度 ≥1.5×数字键宽 = patch 0004 的整行按钮）
# rc=1 = JSON 读不了 / 找不到（调用方必须当「判不了」，不许当 0）
keypad_probe() {
	python3 - "$@" <<'PYKEYPAD'
import json
import re
import sys

mode, path = sys.argv[1], sys.argv[2]
try:
    rows = json.load(open(path, encoding="utf-8"))
except Exception as exc:
    sys.stderr.write("keypad_probe: 读不到 probe JSON: %s\n" % exc)
    sys.exit(1)
INT_MIN = -2147483648


def ext(n):
    e = n.get("extents") or []
    return e if len(e) == 4 else None


def visible(n):
    e = ext(n)
    return bool(e) and e[0] != INT_MIN and e[2] > 1


def clickable(n):
    for a in n.get("actions") or []:
        low = (a or "").lower()
        if "点击" in low or "click" in low or "press" in low:
            return True
    return False


osk = [n for n in rows if (n.get("app") or "").startswith("phosh-osk-stevia")]
digits = [n for n in osk if clickable(n) and re.fullmatch(r"[0-9]", n.get("name") or "")]

if mode == "digits":
    print(sum(1 for n in digits if visible(n)))
elif mode in ("item", "item-name"):
    if len(sys.argv) < 4:
        sys.stderr.write("keypad_probe: item 模式要一个 ERE\n")
        sys.exit(1)
    rx = re.compile(sys.argv[3])
    hits = [n for n in osk if clickable(n) and rx.fullmatch(n.get("name") or "")]
    if mode == "item":
        print(len(hits))
    elif hits:
        print(hits[0].get("name"))
    else:
        sys.exit(1)
elif mode == "menu-key":
    cand = [n for n in osk if clickable(n) and not (n.get("name") or "").strip() and ext(n)]
    if not cand:
        sys.stderr.write("keypad_probe: 没有无名可点节点（布局菜单键不在？layout/0004 没进在机件？）\n")
        sys.exit(1)
    best = max(cand, key=lambda n: ext(n)[2])
    wid = ext(best)[2]
    dw = [ext(n)[2] for n in digits if ext(n)]
    if dw and wid < 1.5 * max(dw):
        sys.stderr.write("keypad_probe: 最宽的无名可点节点只有 %dpx（数字键 %dpx）⇒ 不像整行布局菜单键，不敢点\n"
                         % (wid, max(dw)))
        sys.exit(1)
    print(best.get("path") or "")
else:
    sys.stderr.write("keypad_probe: 未知模式 %r\n" % mode)
    sys.exit(1)
PYKEYPAD
}

# 真指针点击的源件（内嵌）：本机 `ydotool click` 是**静默空操作**（rc=0 但不发 POINTER_BUTTON，
# device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md §3.2），所以自建 uinput 指针。
# ★2026-12-01 实测更正：**绝对指针（EV_ABS）在这台机器上落点不可控** —— libinput 实测
# `ABS 506/1013` 被映射成 49.9 mm（x 量程实际约 10240、y 约 4032，与 absinfo 无关），
# 四个候选组合全部点不到靶子。改用 `gtk4-row-probe.sh` 已验证 5/5 的**相对指针（EV_REL）**：
# 先 `-8000,-8000` 撞左上角归零，再相对走 (x,y) 个逻辑像素，然后按下/抬起。
write_uiclick_c() {
	cat >"$1" <<'CEOF'
/* uiclick — one relative-pointer BTN_LEFT press/release through /dev/uinput.
 * Why not ydotool click: on this tablet it returns 0 while emitting no POINTER_BUTTON
 * event at all (device/archive/20261219-reports-old/gtk4-row-activation-automation-20261130.md §3.2).
 * Why REL and not ABS: measured 2026-12-01 — ABS values are rescaled by the stack
 * (506/1013 landed at 49.9 mm), so absolute landing spots are not reproducible.
 * Rel shape mirrors phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh (proven 5/5 on this device).
 * usage: uiclick LOGICAL_X LOGICAL_Y [hold_ms]   (logical = grim px / scale)
 */
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define EMIT(t, c, v) do { struct input_event e; memset(&e, 0, sizeof e); \
	e.type = (t); e.code = (c); e.value = (v); \
	if (write(fd, &e, sizeof e) != sizeof e) { perror("write"); return 1; } } while (0)

int main(int argc, char **argv)
{
	int tx, ty, hold_ms, fd, i;
	struct uinput_setup us;

	if (argc < 3) {
		fprintf(stderr, "usage: %s LOGICAL_X LOGICAL_Y [hold_ms]\n", argv[0]);
		return 2;
	}
	tx = atoi(argv[1]);
	ty = atoi(argv[2]);
	hold_ms = (argc > 3) ? atoi(argv[3]) : 80;

	fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
	if (fd < 0) { perror("open /dev/uinput"); return 1; }
	memset(&us, 0, sizeof us);
	snprintf(us.name, UINPUT_MAX_NAME_SIZE, "elden-virtual-pointer");
	us.id.bustype = BUS_USB;
	us.id.vendor = 0x1234;
	us.id.product = 0x9999;
	ioctl(fd, UI_SET_EVBIT, EV_SYN);
	ioctl(fd, UI_SET_EVBIT, EV_KEY);
	ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
	ioctl(fd, UI_SET_EVBIT, EV_REL);
	ioctl(fd, UI_SET_RELBIT, REL_X);
	ioctl(fd, UI_SET_RELBIT, REL_Y);
	if (ioctl(fd, UI_DEV_SETUP, &us) < 0) { perror("UI_DEV_SETUP"); return 1; }
	if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); return 1; }
	usleep(500000);			/* 等 libinput/phoc 认到设备 */

	/* 1) 归零：连续大负位移把指针推到左上角（多余量被钳住） */
	for (i = 0; i < 4; i++) {
		EMIT(EV_REL, REL_X, -2000);
		EMIT(EV_REL, REL_Y, -2000);
		EMIT(EV_SYN, SYN_REPORT, 0);
		usleep(30000);
	}
	usleep(100000);
	/* 2) 走到目标（分 20 步，避免单次大位移被加速/丢步） */
	{
		int steps = 20, sx = tx / steps, sy = ty / steps, rx = tx, ry = ty;
		for (i = 0; i < steps; i++) {
			int dx = (i == steps - 1) ? rx : sx;
			int dy = (i == steps - 1) ? ry : sy;
			EMIT(EV_REL, REL_X, dx);
			EMIT(EV_REL, REL_Y, dy);
			EMIT(EV_SYN, SYN_REPORT, 0);
			rx -= dx;
			ry -= dy;
			usleep(12000);
		}
	}
	usleep(120000);
	/* 3) 按下/抬起（不夹带位移，避免触发 GTK 的 8 px 拖动阈值） */
	EMIT(EV_KEY, BTN_LEFT, 1);
	EMIT(EV_SYN, SYN_REPORT, 0);
	usleep(hold_ms * 1000);
	EMIT(EV_KEY, BTN_LEFT, 0);
	EMIT(EV_SYN, SYN_REPORT, 0);
	usleep(150000);
	ioctl(fd, UI_DEV_DESTROY);
	close(fd);
	return 0;
}
CEOF
}

# click_pointer <LOGICAL_X> <LOGICAL_Y> —— 源件用 put 上机（**不用** ssh 'cat > f'，#800），再现编现点
click_pointer() { # <TOUCH_PX> <TOUCH_PY>（portrait 物理坐标，1904x3040）
	# 2026-12-01 实测结论：本机**指针通道不可用**（ABS 落点被栈重缩放、REL 增益非线性），
	# 触摸通道可用 —— `uinput-touch tap` 打 OSK 能输入字符、打窗口能计数（见报告 §10）。
	# 坐标口径：grim 帧 (gx,gy) → portrait (1904-gy, gx)。
	local px=$1 py=$2 out rc=0
	out=$(dsh "/usr/local/bin/uinput-touch tap $px $py 1904 3040; echo uiclick_rc=\$?") || rc=$?
	diag "touch tap($px,$py): $out（dsh rc=$rc）"
	printf '%s\n' "$out" | grep -q 'uiclick_rc=0'
}

# --------------------------------------------------------------------------- 靶子（前置件）

target_installed() { # 0 = 在位且非空壳
	local out rc=0
	out=$(dsh "test -f $TARGET_DEV && wc -c < $TARGET_DEV && sha256sum $TARGET_DEV | cut -c1-64") || rc=$?
	if [ "$rc" != 0 ]; then
		TARGET_STATE=missing
		return 1
	fi
	TARGET_STATE=$(printf '%s\n' "$out" | head -1 | tr -dc '0-9')
	diag "target: $out"
	if [ "${TARGET_STATE:-0}" -lt "$TARGET_MIN_BYTES" ]; then
		TARGET_STATE=missing
		return 1
	fi
	return 0
}

find_magenta_center() { # <png> -> "gx gy"（grim 像素；找不到 ⇒ rc=1）
	python3 - "$1" <<'PYEOF'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
px = im.load()
xs, ys = [], []
for y in range(0, h, 4):
    for x in range(0, w, 4):
        r, g, b = px[x, y]
        if r > 200 and g < 80 and b > 200:
            xs.append(x)
            ys.append(y)
if not xs:
    sys.exit(1)
print("%d %d" % ((min(xs) + max(xs)) // 2, (min(ys) + max(ys)) // 2))
PYEOF
}

# grim 像素 → uinput-touch 的 portrait 物理坐标（本机 Transform 90：px = 1904-gy, py = gx）
grim_to_touch() { # <gx> <gy> -> "px py"
	printf '%d %d\n' $((1904 - $2)) "$1"
}

calib_entry_center() { # 起靶子 → 截图 → 找洋红包围盒 → 打印 ENTRY_CENTER/ENTRY_TOUCH_*
	local app=elden-osk-flow-calib png=$LOGDIR/calib.png out c rc=0
	if ! maybe_install_target; then
		echo "（没拿到 ENTRY_CENTER：靶子件不在位）"
		return 1
	fi
	if ! launch_target "$app" entry "abcde" normal never; then
		echo "（没拿到 ENTRY_CENTER：靶子起不来，见 /tmp/$app.log）"
		return 1
	fi
	sleep "$SETTLE_LAUNCH"
	# 顺序很重要：**先截再关**（靶子关了洋红就没了）
	rm -f "$png"
	dctl grab "$png" >/dev/null 2>&1 || {
		echo "（没拿到 ENTRY_CENTER：grim 取帧失败；屏可能熄了，先 kernel/power/scripts/wake-screen.sh）"
		kill_target "$app" >/dev/null 2>&1 || true
		return 1
	}
	kill_target "$app" >/dev/null 2>&1 || true
	if ! c=$(find_magenta_center "$png"); then
		echo "（没拿到 ENTRY_CENTER：帧里找不到洋红输入框）"
		return 1
	fi
	c_old=$c
	c=$(grim_to_touch $c)
	echo "ENTRY_CENTER=$c_old  (grim 像素，帧 $png)"
	echo "ENTRY_TOUCH=$c  (uinput-touch portrait 口径，1904x3040)"
	return 0
}

target_install_hint() {
	printf '缺靶子件 %s。装它：bash %s put %s %s --mode 755（或 OSK_FLOWS_AUTO_INSTALL=1 重跑本命令）\n' \
		"$TARGET_DEV" "$DC" "$TARGET_SRC" "$TARGET_DEV"
}

maybe_install_target() { # 0 = 现在在位
	target_installed && return 0
	[ "${OSK_FLOWS_AUTO_INSTALL:-0}" = 1 ] || return 1
	[ -f "$TARGET_SRC" ] || {
		diag "本地缺 $TARGET_SRC，无法自动装"
		return 1
	}
	local out rc=0
	out=$(dctl put "$TARGET_SRC" "$TARGET_DEV" --mode 755) || rc=$?
	diag "install target: $out"
	[ "$rc" = 0 ] || return 1
	target_installed
}

# launch_target <app-id> <mode> <initial> <purpose> <completion> —— 起靶子并等它报 TEXT_BASE
launch_target() {
	local app=$1 mode=$2 initial=$3 purpose=$4 comp=$5 out rc=0 i dump
	# 清掉上一轮的残留（2026-12-01 实测踩到：旧 state 还带 TEXT_BASE ⇒ 调用方以为靶子已在位而不起新实例，
	# 于是 `--reset` 撞 ENXIO（FIFO 无读者）、正控注入落空、整项假 SKIP）。state/fifo 一律先删再起。
	dsh "pkill -f 'elden-osk-flow-target --.*--app-id $app' 2>/dev/null; rm -f /tmp/elden-osk-flow-$app.state /tmp/elden-osk-flow-$app.ctl /tmp/$app.log" >>"$LOG" 2>&1
	out=$(dsh "timeout 90 $AS_USER $TARGET_DEV --$mode --app-id $app --text $(printf '%q' "$initial")  \
		--purpose $purpose --completion $comp --settle $((SETTLE_LAUNCH + 3))  \
		>/tmp/$app.log 2>&1 </dev/null & echo launched-pid-\$!") || rc=$?
	diag "launch($app): $out"
	[ "$rc" = 0 ] || return 1
	i=0
	while [ "$i" -lt "$SETTLE_ACTION_MAX" ]; do
		dump=$(read_target "$app")
		if printf '%s\n' "$dump" | grep -q '^TEXT_BASE='; then
			# 还要核对「这个 PID 真的活着」：否则读到的是别的实例/残留
			if dsh "kill -0 $(target_field "$dump" PID) 2>/dev/null" >/dev/null 2>&1; then
				TARGET_DUMP=$dump
				return 0
			fi
		fi
		sleep "$SETTLE_POLL_STEP"
		i=$((i + 1))
	done
	diag "launch($app): ${SETTLE_ACTION_MAX}s 内靶子没报 TEXT_BASE（/tmp/$app.log 尾部如下）"
	dsh "tail -20 /tmp/$app.log" >>"$LOG" 2>&1
	return 1
}

# kill_target <app-id> —— 只关自己起的进程：模式串含本脚本专用的 `--app-id <本脚本的 id>`，
# 别人的窗口（mpv / cc / droidloom）命令行里不会有它 ⇒ 不会被误杀。不用 pkill -x 名字扫。
kill_target() {
	dsh "pkill -f -- '--app-id $1' 2>/dev/null; rm -f /tmp/$1.log; true" >>"$LOG" 2>&1
}

# --------------------------------------------------------------------------- 流程：T55 backspace

flow_backspace() {
	local app=elden-osk-flow-t55 dump initial expected text mapped o
	local before_len after_len delta rc=0
	initial=$BACKSPACE_INITIAL
	expected=$BACKSPACE_EXPECTED_AFTER
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-8s %s\n' preflight "$DC ssh 'test -f $TARGET_DEV'（缺 ⇒ SKIP + 打印 put 命令）"
		printf '[dry-run] %-8s %s\n' launch "$AS_USER $TARGET_DEV --entry --app-id $app --text '$initial' --purpose normal --completion never"
		printf '[dry-run] %-8s %s\n' 'gate(pre)' "前置断言：WINDOW_MAPPED=yes 且 TEXT == TEXT_BASE == '$initial'（不符 ⇒ FAIL，不进注入）"
		printf '[dry-run] %-8s %s\n' inject "$AS_USER wtype -k BackSpace   # 删除动作的语义等价物（与 OSK ⌫ 的 layout/0006 同一条 delete_surrounding_text）"
		printf '[dry-run] %-8s %s\n' readback "$TARGET_DEV --dump --app-id $app"
		printf '[dry-run] %-8s %s\n' verdict "两次独立删除各删 1 字节、末态 == '$expected'、且不含字面 '$BACKSPACE_LITERAL'"
		printf '[dry-run] %-8s %s\n' negative-control "BACKSPACE_INITIAL=abcd（期望值不动）⇒ 判据必须判红（--selftest 的 mutation 用例）"
		printf '[dry-run] %-8s %s\n' boundary "手指落在 ⌫ 图标上那一维仍需人；本 check 判删除语义（报告 §T55 边界）"
		return 0
	fi
	if ! maybe_install_target; then
		record backspace SKIP "$(target_install_hint)"
		return 0
	fi
	# 一律起新实例（2026-12-01 实测踩到：沿用上一轮 state 会让「TEXT='' vs TEXT_BASE='abcde'」判成 FAIL，
	# 而那一轮明明没有靶子在跑。判据要的是「这一轮的靶子」，不是残留文件）。
	if ! launch_target "$app" entry "$initial" normal never; then
		record backspace SKIP "靶子起不来（$TARGET_DEV；原始输出见 $LOG）"
		return 0
	fi
	dump=$TARGET_DUMP
	text=$(target_text "$dump")
	initial=$(target_field "$dump" TEXT_BASE)
	mapped=$(target_field "$dump" WINDOW_MAPPED)
	diag "前置读数：WINDOW_MAPPED=$mapped CLICKS=$(target_field "$dump" CLICKS) TEXT='$text' TEXT_BASE='$initial'"
	if [ "$mapped" != yes ]; then
		record backspace FAIL "WINDOW_MAPPED=$mapped（mapped_from_window_new 没到过 1 ⇒ 窗口没上屏，后面所有读数无意义）"
		return 0
	fi
	if [ "$initial" != "$BACKSPACE_INITIAL" ]; then
		record backspace FAIL "TEXT_BASE='$initial' ≠ 标定初值 '$BACKSPACE_INITIAL'（靶子是上一轮被删过的实例；先 kill_target $app）"
		return 0
	fi
	if [ "$text" != "$initial" ]; then
		record backspace FAIL "基线不符：TEXT='$text' ≠ TEXT_BASE='$initial'（屏上有别的东西在动这个框 ⇒ 判据失效）"
		return 0
	fi
	# 注入链路正控（2026-12-01 实测加：锁屏/熄屏/无焦点时 `wtype`/`ydotool` 一律 rc=0 但输入落空，
	# 表现为「删了 0 字节」这种**假红**；phosh 0.46 的 LockedHint 在熄屏态还恒报 no，靠不住）。
	# 做法 = 先用 **另一条独立通道**（uinput/ydotool）打一个字符，读数必须变；不��� ⇒ SKIP（判据没跑到），
	# 再 `--reset` 把正文还原到 TEXT_BASE，然后才用 wtype 打真正的删除。
	# 正控前先 reset：保证光标在尾部、无选中（否则注入会替换全部，读数不可预测）
	dsh "$AS_USER $TARGET_DEV --reset --app-id $app" >>"$LOG" 2>&1 || true
	sleep 1
	o=$(dsh "$AS_USER ydotool type x") || rc=$?
	diag "positive-control(ydotool type x): rc=$rc $o"
	sleep "$SETTLE_TAP"
	dump=$(read_target "$app")
	text=$(target_text "$dump")
	# 允许两种形态：追加（'abcdex'）或替换全选（'x'）—— GTK 在 entry 重获焦点时可能把文本全选，
	# 正控只判「注入到没到达」，不判插入位置。
	case "$text" in
	"${BACKSPACE_INITIAL}x" | "x") : ;;
	*)
		kill_target "$app"
		record backspace SKIP "注入链路不通（正控：uinput 打 'x' 后正文='${text}'，期望 '${BACKSPACE_INITIAL}x' 或 'x'）⇒ 锁屏/熄屏/无焦点/虚拟键盘未支持，判据没跑到"
		return 0
		;;
	esac
	o=$(dsh "$AS_USER $TARGET_DEV --reset --app-id $app") || rc=$?
	diag "reset: rc=$rc $o"
	sleep 1
	dump=$(read_target "$app")
	text=$(target_text "$dump")
	if [ "$text" != "$initial" ]; then
		record backspace FAIL "reset 后正文='$text' ≠ TEXT_BASE='$initial'（靶子 --reset 失效）"
		return 0
	fi

	# 一次删除动作
	o=$(dsh "$AS_USER wtype -k BackSpace") || rc=$?
	diag "inject#1: rc=$rc $o"
	sleep "$SETTLE_TAP"
	dump=$(read_target "$app")
	text=$(target_text "$dump")
	before_len=$(byte_len "$BACKSPACE_INITIAL")
	after_len=$(byte_len "$text")
	delta=$((before_len - after_len))
	diag "after#1: before=$before_len B after=$after_len B delta=$delta text='$text' CLICKS=$(target_field "$dump" CLICKS)"
	if [ "$delta" -ne 1 ] || [ "$text" != "$expected" ]; then
		record backspace FAIL "一次删除删了 $delta 字节（应恰好 1）：'${#BACKSPACE_INITIAL}' 字 → '$text'（期望 '$expected'）"
		return 0
	fi
	if printf '%s' "$text" | grep -qF -- "$BACKSPACE_LITERAL"; then
		record backspace FAIL "正文里出现字面 '$BACKSPACE_LITERAL'（stevia#127 的形态 ⇒ layout/0006 没生效）"
		return 0
	fi

	# 第二次独立删除：抓「一次动作删多字 / 时好时坏」
	rc=0
	o=$(dsh "$AS_USER wtype -k BackSpace") || rc=$?
	diag "inject#2: rc=$rc $o"
	sleep "$SETTLE_TAP"
	dump=$(read_target "$app")
	text=$(target_text "$dump")
	delta=$((after_len - $(byte_len "$text")))
	if [ "$delta" -ne 1 ]; then
		record backspace FAIL "第二次删除删了 $delta 字节（应恰好 1；连删/失效在这一步露）：末态 '$text'"
		return 0
	fi
	kill_target "$app"
	record backspace PASS "两次独立删除各删 1 字节（$before_len → $after_len → $(byte_len "$text") B；末态 '$text'）；无字面 '$BACKSPACE_LITERAL'；CLICKS=$(target_field "$dump" CLICKS) 未变（删除不是靠点击发生的）"
	return 0
}

# --------------------------------------------------------------------------- 流程：T49 keypad

keypad_digit_count() { # <json-file> -> Stevia 里「名字是单个数字且有可点动作」的节点数
	probe_count "$1" '^(点击|click|press)' '^[0-9]$' '^phosh-osk-stevia$'
}

flow_keypad() {
	local app=elden-osk-flow-t49
	local pre=$LOGDIR/keypad-pre.json letters=$LOGDIR/keypad-letters.json
	local menu=$LOGDIR/keypad-menu.json post=$LOGDIR/keypad-post.json
	local rc=0 npre nletters nitem npost mpath item_name
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-8s %s\n' preflight "STEVIA_A11Y=enabled 才判（注入触摸到不了 OSK layer ⇒ 只有 AT-SPI 一条路），否则 SKIP"
		printf '[dry-run] %-8s %s\n' launch "$AS_USER $TARGET_DEV --entry --app-id $app --purpose digits --completion never   # purpose=digits ⇒ Stevia 出 PosKeypad"
		printf '[dry-run] %-8s %s\n' 'gate(pre)' "$PROBE --list --json ⇒ 可见数字键（名字单数字 + 有点击动作 + extents 有真坐标）≥ $KEYPAD_PRE_MIN（起点就是数字面板）"
		printf '[dry-run] %-8s %s\n' locate-menu "同一份树里定位布局菜单键：无名 + 可点 + 宽度 ≥1.5×数字键宽（layout/0004 的第 5 行整行按钮）⇒ 拿到它的 AT-SPI path"
		printf '[dry-run] %-8s %s\n' click-abc "$PROBE --name $KEYPAD_ABC_KEY --apply   # 数字面板 → 字母 deck"
		printf '[dry-run] %-8s %s\n' 'gate(letters)' '字母 deck 上**可见**数字键必须 = 0（隐藏 deck 的键仍在树里，但 extents 是 INT_MIN ⇒ 不算可见）＝「真的离开过数字面板」的证据'
		printf '[dry-run] %-8s %s\n' open-menu "$PROBE --path <上一步的 path> --apply   # 打开布局菜单"
		printf '[dry-run] %-8s %s\n' assert-item "菜单里必须出现整名匹配 '$KEYPAD_MENU_ITEM_RE' 的可点节点（layout/0003 的 menu_add_keypad；zh_CN 下叫「小键盘」）"
		printf '[dry-run] %-8s %s\n' click-back "$PROBE --name <该项名字> --apply   # win.select-layout('keypad')"
		printf '[dry-run] %-8s %s\n' verdict "pre ≥ $KEYPAD_PRE_MIN（数字面板）→ 字母 deck 可见数字键 = 0 → 菜单有 Keypad → post == pre（回到数字面板）"
		printf '[dry-run] %-8s %s\n' boundary "真手指在小键位上按仍需人（#769：Scale 3.0 下坐标注入必错键）；本项用 AT-SPI DoAction，不碰坐标"
		return 0
	fi
	if [ "$STEVIA_A11Y" != enabled ]; then
		record keypad SKIP "STEVIA_A11Y=$STEVIA_A11Y：注入触摸到不了宿主 OSK 的 layer surface（#755），本项只有 AT-SPI 一条路。要判就先让 phosh-osk-stevia 注册 AT-SPI：给它的环境加 GTK_A11Y=1（gsettings toolkit-accessibility 已是 true，缺的是进程侧开关）并重启会话；实测方法 = bash $DC a11y-dump --app phosh-osk-stevia 输出非空。"
		return 0
	fi
	if ! maybe_install_target; then
		record keypad SKIP "$(target_install_hint)"
		return 0
	fi
	if ! launch_target "$app" entry 1234567890 digits never; then
		record keypad SKIP "靶子起不来（数字面板靠 purpose=digits 唤出，需要靶子可跑）"
		return 0
	fi
	sleep "$SETTLE_LAUNCH"
	# ① 起点 = 数字面板
	remote_probe_json 12 >"$pre" || rc=$?
	if [ "$rc" != 0 ]; then
		kill_target "$app"
		record keypad SKIP "AT-SPI 读不到树（probe rc=$rc；4=无匹配 5=bus 不通 6=无动作）⇒ 无从判断，不猜"
		return 0
	fi
	rc=0
	if ! npre=$(keypad_probe digits "$pre") || ! mpath=$(keypad_probe menu-key "$pre"); then
		kill_target "$app"
		record keypad FAIL "起点读数失败（数字键计数/布局菜单键定位；见 $pre）：数字键=$(keypad_probe digits "$pre" 2>&1 | tail -1) 菜单键=$(keypad_probe menu-key "$pre" 2>&1 | tail -1)"
		return 0
	fi
	diag "pre 可见数字键=$npre 布局菜单键 path=$mpath"
	if [ "${npre:-0}" -lt "$KEYPAD_PRE_MIN" ]; then
		kill_target "$app"
		record keypad FAIL "起点不是数字面板：可见数字键 $npre < $KEYPAD_PRE_MIN（purpose=digits 没唤出 PosKeypad，或 OSK 没在屏上）⇒ 后面「回到数字面板」无从比较，不猜"
		return 0
	fi
	# ② 数字面板 → 字母 deck（ABC）
	if ! action_fire "$KEYPAD_ABC_KEY"; then
		kill_target "$app"
		record keypad FAIL "点不动 '$KEYPAD_ABC_KEY'：DoAction rc=$?（数字面板上没有该键/白名单拒/无动作）"
		return 0
	fi
	sleep "$SETTLE_ACTION"
	rc=0
	remote_probe_json 12 >"$letters" || rc=$?
	[ "$rc" = 0 ] || {
		kill_target "$app"
		record keypad SKIP "切字母后读不到 AT-SPI 树（rc=$rc）"
		return 0
	}
	if ! nletters=$(keypad_probe digits "$letters"); then
		kill_target "$app"
		record keypad FAIL "切字母后数字键计数失败（见 $letters）"
		return 0
	fi
	diag "字母 deck 可见数字键=$nletters（隐藏 deck 的键不算：extents 是 INT_MIN 哨兵）"
	if [ "${nletters:-0}" -ne 0 ]; then
		kill_target "$app"
		record keypad FAIL "按 ABC 后仍有 $nletters 个可见数字键 ⇒ 根本没离开数字面板，post==pre 会假绿；不继续"
		return 0
	fi
	# ③ 布局菜单（按 path 点整行键；它没有名字）
	if ! action_fire_path "$mpath"; then
		kill_target "$app"
		record keypad FAIL "点不动布局菜单键（path=$mpath）：rc=$?（4=树变了/3=白名单 6=无动作）。在机件没含 layout/0004 时也会这样"
		return 0
	fi
	sleep "$SETTLE_ACTION"
	rc=0
	remote_probe_json 12 >"$menu" || rc=$?
	[ "$rc" = 0 ] || {
		kill_target "$app"
		record keypad SKIP "菜单打开后读不到 AT-SPI 树（rc=$rc）"
		return 0
	}
	if ! nitem=$(keypad_probe item "$menu" "$KEYPAD_MENU_ITEM_RE") ||
		! item_name=$(keypad_probe item-name "$menu" "$KEYPAD_MENU_ITEM_RE"); then
		kill_target "$app"
		record keypad FAIL "菜单里没有整名匹配 '$KEYPAD_MENU_ITEM_RE' 的可点项（命中 ${nitem:-?}）⇒ layout/0003 的 menu_add_keypad 没生效，或 purpose 不属于 DIGITS；见 $menu"
		return 0
	fi
	diag "菜单项：名字='$item_name' 命中=$nitem"
	# ④ 点它 ⇒ 回数字面板
	if ! action_fire "$item_name"; then
		kill_target "$app"
		record keypad FAIL "点不动菜单项 '$item_name'：DoAction rc=$?（菜单里有它却点不动 = 动作索引/白名单问题）"
		return 0
	fi
	sleep "$SETTLE_ACTION"
	rc=0
	remote_probe_json 12 >"$post" || rc=$?
	[ "$rc" = 0 ] || {
		kill_target "$app"
		record keypad SKIP "回程后读不到 AT-SPI 树（rc=$rc）"
		return 0
	}
	if ! npost=$(keypad_probe digits "$post"); then
		kill_target "$app"
		record keypad FAIL "回程态计数失败（见 $post）"
		return 0
	fi
	kill_target "$app"
	if [ "${npost:-0}" -lt "$KEYPAD_DIGIT_MIN" ] || [ "${npost:-x}" != "${npre:-y}" ]; then
		record keypad FAIL "没回到数字面板：pre=$npre → post=$npost（要求 ≥$KEYPAD_DIGIT_MIN 且与起点持平）。菜单项存在性已 PASS ⇒ 回程动作本身没换 deck（select_layout_change_state 的 'keypad' 分支）"
		return 0
	fi
	record keypad PASS "数字面板 pre=$npre(≥$KEYPAD_PRE_MIN) → 点 ABC 后可见数字键 0（真离开）→ 布局菜单含 '$item_name'($nitem 个) → 点它 post=$npost == pre ⇒ 一键回数字面板"
	return 0
}

# --------------------------------------------------------------------------- 流程：T58 completion

flow_completion() {
	local app=elden-osk-flow-t58
	local dump text0 text1 len0 len1 clicks0 clicks1 mapped comp out rc=0 submit_mode=fixture
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-8s %s\n' preflight "真指针点击要先标定：OSK_FLOWS_CLICK_ABS_X/Y（bash $SELF --go completion --print-click-calib）；未标定 ⇒ SKIP"
		printf '[dry-run] %-8s %s\n' launch "$AS_USER $TARGET_DEV --completion --app-id $app --text 'voice:' --purpose free --completion manual"
		printf '[dry-run] %-8s %s\n' 'gate(pre)' "前置三件：WINDOW_MAPPED=yes + COMPLETION_ACTIVE=yes + 记下 CLICKS 基线（缺任一 ⇒ SKIP，不盲点）"
		printf '[dry-run] %-8s %s\n' tap "uinput-touch tap（触摸通道；指针通道在本机落点不可复现，见报告 §10）portrait=($CLICK_ABS_X,$CLICK_ABS_Y)"
		printf '[dry-run] %-8s %s\n' submit "语音文本进靶子：默认 = 靶子的 completion 自检提交路径；--use-bridge = 经 $VOSK_BRIDGE_UNIT 推 $OSK_FLOWS_VOICE_FIXTURE"
		printf '[dry-run] %-8s %s\n' verdict "CLICKS 增加（真点到了）且 提交文本非空（上屏了）⇒ PASS；CLICKS 未变 ⇒ FAIL（点没到）；CLICKS 变了但提交为空 ⇒ FAIL（没上屏）"
		printf '[dry-run] %-8s %s\n' negative-control "OSK_FLOWS_CLICK_ABS_X=900 OSK_FLOWS_CLICK_ABS_Y=5（故意点到框外）⇒ 判据必须判红（--selftest 的 mutation 用例）"
		printf '[dry-run] %-8s %s\n' boundary "真人口述那一环不在本 check 内（仍需人）；本 check 判的是「真点击 + completion 提交上屏」"
		return 0
	fi
	if ! maybe_install_target; then
		record completion SKIP "$(target_install_hint)"
		return 0
	fi
	if ! launch_target "$app" completion "voice:" free manual; then
		record completion SKIP "靶子（completion 模式）起不来"
		return 0
	fi
	dump=$(read_target "$app")
	text0=$(target_text "$dump")
	clicks0=$(target_field "$dump" CLICKS)
	mapped=$(target_field "$dump" WINDOW_MAPPED)
	comp=$(target_field "$dump" COMPLETION_ACTIVE)
	diag "前置读数：WINDOW_MAPPED=$mapped COMPLETION_ACTIVE=$comp CLICKS=$clicks0 TEXT='$text0'"
	# 只看窗口上屏；**不再**用 COMPLETION_ACTIVE 当前置：2026-12-01 实测 GTK4.18+phoc 下
	# `entry.has_focus()`/`window.get_focus()` 与真实输入焦点不一致（entry 明显能收字符却报 no），
	# 拿它当门会把能判的项判成 SKIP。点击是否真到达由 CLICKS 增量自己判定（这就是本项的判据）。
	diag "completion 前置：WINDOW_MAPPED=$mapped COMPLETION_ACTIVE=$comp（后者仅诊断，不作门）"
	if [ "$mapped" != yes ]; then
		kill_target "$app"
		record completion SKIP "前置不足（WINDOW_MAPPED=$mapped）⇒ 窗口没上屏，点了也无从判断"
		return 0
	fi
	# 落点：优先用现算（同一帧、同一 OSK 状态下求洋红包围盒）；env 标定只作覆盖/离线复跑用。
	# 为什么不能只靠 env：OSK 展开/收起会改变窗口几何，标定值跨状态就失效（2026-12-01 实测踩到）。
	local tx=$CLICK_ABS_X ty=$CLICK_ABS_Y frame=$LOGDIR/completion-frame.png c
	if [ -z "$tx" ] || [ -z "$ty" ]; then
		dctl grab "$frame" >/dev/null 2>&1 || {
			kill_target "$app"
			record completion SKIP "取帧失败（屏可能熄了）⇒ 无法定位输入框"
			return 0
		}
		if ! c=$(find_magenta_center "$frame"); then
			kill_target "$app"
			record completion SKIP "帧里找不到洋红输入框（靶子没在最前）⇒ 不盲点"
			return 0
		fi
		set -- $(grim_to_touch $c)
		tx=$1
		ty=$2
		diag "落点（现算）：grim=$c → touch=($tx,$ty)"
	fi
	out=$(click_pointer "$tx" "$ty") || rc=$?
	diag "click: rc=$rc $out"
	sleep "$SETTLE_TAP"
	dump=$(read_target "$app")
	clicks1=$(target_field "$dump" CLICKS)
	if [ "${clicks1:-0}" -le "${clicks0:-0}" ]; then
		kill_target "$app"
		record completion FAIL "真实点击没到达靶子（CLICKS $clicks0 → $clicks1，touch=($tx,$ty)）⇒ 落点偏 / 靶子不在最前"
		return 0
	fi
	# 提交上屏：默认走靶子的 completion 提交自检；--use-bridge 走 vosk 桥（更接近真语音入口）
	if [ "$USE_BRIDGE" = 1 ]; then
		submit_mode=bridge
		out=$(dsh "systemctl --user is-active $VOSK_BRIDGE_UNIT") || rc=$?
		if [ "${out:-}" != active ]; then
			kill_target "$app"
			record completion SKIP "--use-bridge 但 $VOSK_BRIDGE_UNIT 非 active（读数：${out:-空}）⇒ 桥路未起，不判"
			return 0
		fi
		out=$(dsh "timeout 60 $AS_USER $TARGET_DEV --submit-via-bridge --fixture $OSK_FLOWS_VOICE_FIXTURE --app-id $app") || rc=$?
	else
		out=$(dsh "timeout 20 $AS_USER $TARGET_DEV --submit-fixture --app-id $app") || rc=$?
	fi
	diag "submit($submit_mode): rc=$rc $out"
	sleep "$SETTLE_ACTION"
	dump=$(read_target "$app")
	text1=$(target_committed "$dump")
	len0=$(byte_len "$text0")
	len1=$(byte_len "$text1")
	diag "读数：CLICKS $clicks0 → $clicks1；提交前正文 $len0 B；提交文本 '$text1'($len1 B)；COMMIT_COUNT=$(target_field "$dump" COMMIT_COUNT)"
	if [ "$len1" -le 0 ]; then
		kill_target "$app"
		record completion FAIL "点到了（CLICKS $clicks0 → $clicks1）但没有非空提交上屏（COMMITTED 为空、COMMIT_COUNT=$(target_field "$dump" COMMIT_COUNT)）⇒ completion 提交链没走通（$submit_mode 路）"
		return 0
	fi
	kill_target "$app"
	record completion PASS "真实点击到达（CLICKS $clicks0→$clicks1）+ completion 提交上屏（提交文本 '${text1:0:40}' $len1 B；提交前正文 $len0 B；$submit_mode 路）；真人口述仍需人"
	return 0
}

# --------------------------------------------------------------------------- 流程：T28 popup

popup_skip_reason() {
	cat <<'EOF'
T28 的「可视层（屏上真的出现 popup）」与 T3「text_input_rectangle」在本机判不了，三条硬事实（均为引用，非本脚本实测）：
  1) IM 座位同一时刻只允许一个 input_method，phoc 恒把它中继给 phosh-osk-stevia；
     跑 popup 探针要让探针独占座位，而停 OSK 会让 gnome-session 判必需组件失败
     （sm.puri.OSK0.desktop respawning too quickly → Unrecoverable failure in required component）
     = ime/archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md §2.3 + 其 crash-journal.log；
  2) 可视层的像素阳性对照目前只有**嵌套 phoc 会话**有（n-popup3.png 洋红 58816 px vs n-popup3 之前 0 px）；
     真桌面会话两次 grim md5 相同 = 屏上无 popup —— 那正是 T28 未闭合的那一半，不能反过来当 PASS 判据；
  3) T3 的 text_input_rectangle 与 popup 的 x/y 同源（focused surface 是 layer-shell ⇒ update_position 早退，
     ime/archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md §1.3），同样要「探针独占座位」才观测得到。
⇒ 仍需人 / 需一次可重启的设备窗：停 Stevia 让探针独占 IM 座位（或按该报告 §4 给 phoc 加「不向 OSK 发 im.activate」的调试开关），
   判据 = 探针日志 T2-EVIDENCE / T3-EVIDENCE + 全帧洋红像素计数 > 0（确切命令：bash phosh/stevia/scripts/osk-flows.sh --go popup 后看 plan-popup.txt）。
EOF
}

flow_popup() {
	local why
	why=$(popup_skip_reason)
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-8s %s\n' verdict "SKIP（本机判不了 ⇒ 不造判据）"
		printf '%s\n' "$why" | sed 's/^/[dry-run]            /'
		printf '[dry-run] %-8s %s\n' plan "（无设备动作）；人工复跑命令见 --go popup 落盘的 plan-popup.txt"
		return 0
	fi
	printf '%s\n' "$why" >"$LOGDIR/plan-popup.txt"
	print_popup_plan >>"$LOGDIR/plan-popup.txt"
	record popup SKIP "$(printf '%s' "$why" | tr '\n' ' ')"
	return 0
}

# --------------------------------------------------------------------------- 诊断辅助（不参与判定）

print_click_calib() {
	cat <<EOF
# 真指针点击标定（completion 项用；口径 = grim 落盘 PNG 的物理像素，grim 帧 3040x1902）
# 换算（实测自 phosh/archive/20261219-reports-old/stevia-127-trace-20261201.md §3.1；Transform 90 / Scale 3）：
#     ABS_X = X_logical = 1013 - (grim_py / 3)
#     ABS_Y = Y_logical = grim_px  / 3
# 步骤：
#   1) 起靶子（它会把自身输入框中心以 logical px 打进日志）：
bash $SELF --go completion --print-click-calib
#      → 读 /tmp/$FLOW.log 里的 ENTRY_CENTER=<lx> <ly> 与窗口是否在最前
#   2) 反算 ABS 值（同一命令内已打印 ENTRY_ABS_X/ENTRY_ABS_Y 时可直接用）
#   3) 带标定值真跑：
OSK_FLOWS_CLICK_ABS_X=<X> OSK_FLOWS_CLICK_ABS_Y=<Y> bash $SELF --go completion
# 为什么不做静态坐标表：#769 —— Scale 3.0 + Transform 90 下小目标必错，且注入设备每次重建的
# calibration 未定因 ⇒ 落点只能现标定（与 phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh「行中心不做静态表」同源）。
EOF
}

print_popup_plan() {
	cat <<EOF
# T28 popup：需要一次「可重启的设备窗」+ 人工放行（停 Stevia 会崩会话）。以下命令供那次设备窗用：
# 1) 装探针件（仓内已有 aarch64 件，NEEDED 仅 libwayland-client + libc）：
bash $DC put $POPUP_PROBE /tmp/popup-probe --mode 755
# 2) 会话 env 下跑探针（T2/T3/T5 的判据行由探针自己打）：
bash $DC ssh 'XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=${WAYLAND_DISP:-wayland-0} setsid env WAYLAND_DEBUG=1 /tmp/popup-probe --popup >/tmp/t2.log 2>&1 &'
# 3) 造一个聚焦的 text-input 靶子（本脚本的靶子件），然后读判据行：
bash $DC ssh "grep -E 'T2-EVIDENCE|T3-EVIDENCE|text_input_rectangle|im.activate' /tmp/t2.log"
# 4) 可视层判据 = 像素计数（**不是** grim md5）：
bash $DC grab $LOGDIR/popup-frame.png
python3 - "$LOGDIR/popup-frame.png" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
print("magenta_pixels=", sum(1 for p in im.getdata() if p == (255, 0, 255)))
PY
#    阳性对照标定值：嵌套会话 58816 个洋红像素（600x200/2 减左上 48x48 白角块）；真桌面当前读数 = 0
EOF
}

# --------------------------------------------------------------------------- dry-run 计划

plan_line() { # name -> 一行「将执行 + 预期」
	case "$1" in
	backspace)
		echo "$AS_USER $TARGET_DEV --entry --text '$BACKSPACE_INITIAL' → $AS_USER wtype -k BackSpace ×2 → $TARGET_DEV --dump # 预期：每次 −1 字节、末态 '$BACKSPACE_EXPECTED_AFTER'、无 '$BACKSPACE_LITERAL'" ;;
	keypad)
		echo "$PROBE --name $KEYPAD_ABC_KEY --apply → --path <布局菜单键> --apply → --name '<菜单项>' --apply # 预期：可见数字键 pre≥$KEYPAD_PRE_MIN → 字母 deck 0 → 菜单含 /$KEYPAD_MENU_ITEM_RE/ → post==pre" ;;
	completion)
		echo "uiclick ABS=(${CLICK_ABS_X:-未标定},${CLICK_ABS_Y:-未标定}) + $TARGET_DEV --submit-* # 预期：CLICKS 增加 且 COMMITTED 非空" ;;
	popup)
		echo "（无设备动作）# 固定 SKIP：本机无干净路观测可视层（理由见逐项输出）" ;;
	esac
}

run_dry() {
	echo "# osk-flows --dry-run（默认）：只打印将执行的 device-ctl 调用，不连设备、不建日志目录"
	local f
	for f in "$@"; do
		echo "--- $f"
		"flow_$f"
		printf '[dry-run] %-8s [%s] %s\n' plan "$(flow_tag "$f")" "$(plan_line "$f")"
	done
	echo "== dry-run：$# 项；真跑加 --go。退码 0=无 FAIL（允许 SKIP）/ 1=有 FAIL / 2=用法错 / 3=前置缺失 =="
	return 0
}

# --------------------------------------------------------------------------- 主流程

run_all() {
	mkdir -p "$LOGDIR"
	local f fn
	for f in "$@"; do
		LOG=$LOGDIR/$f.log
		: >"$LOG"
		diag "== osk-flows $f（$(date '+%F %T')）=="
		fn=flow_$f
		if ! "$fn"; then
			# 流程内部异常也记一行，避免静默少一项
			record "$f" FAIL "流程内部返回非 0（见 $LOG）"
		fi
	done
	printf '%s\n' "flows=${SEL[*]} pass=$NPASS fail=$NFAIL skip=$NSKIP" >"$LOGDIR/plan.txt"
	[ "$NFAIL" -gt 0 ] && return 1
	return 0
}

if [ "$DRY" = 1 ]; then
	rc=0
	run_dry "${SEL[@]}" || rc=$?
	exit "$rc"
fi

# ---- --go 的真实入口：前置检查 ----
[ -x "$DC" ] || {
	echo "osk-flows: 缺可执行的 device-ctl：$DC" >&2
	exit 3
}
[ -f "$PROBE" ] || {
	echo "osk-flows: 缺 $PROBE（AT-SPI 实现；keypad 项与语义点选需要它）" >&2
	exit 3
}
command -v python3 >/dev/null 2>&1 || {
	echo "osk-flows: 宿主缺 python3（probe JSON 解析需要）" >&2
	exit 2
}

mkdir -p "$LOGDIR"
LOG=$LOGDIR/main.log
: >"$LOG"
write_uiclick_c "$LOGDIR/uiclick.c" || {
	echo "osk-flows: 写不出 $LOGDIR/uiclick.c" >&2
	exit 2
}
if [ "$PRINT_CLICK_CALIB" = 1 ]; then
	print_click_calib | tee "$LOGDIR/click-calib.txt"
	# （现算标定挪到前置之后：算标定要截帧，锁屏/熄屏时必须先 wake+unlock，见下面的 preflight）


fi

out=$(dctl wait-ssh "${SSH_WAIT:-20}") || {
	echo "osk-flows: 设备不可达（wait-ssh rc≠0）：$out" >&2
	exit 3
}
printf '%s\n' "$out" >>"$LOG"
# 设备已接触（后续可能醒屏/启 OSK/全屏 app）：从此刻起无论正常退出还是提前失败都要熄屏
arm_teardown
# 前置：把设备从锁屏/空闲里拉起来（幂等；2026-12-01 实测踩到 —— LockedHint 在 phosh 0.46 上恒 no，
# 锁屏时它仍报 "already unlocked"，于是 `wtype`/`ydotool` 的注入全落到锁屏上，T55 判成「删了 0 字节」）。
# 判据不看 LockedHint，看**有没有 toplevel**：锁屏/空闲态下 `wlrctl toplevel list` 为空。
# 先叫醒（熄屏时 phoc 不出帧、也没有键盘焦点；`dctl unlock` 靠 LockedHint，熄屏态它恒报 already unlocked）
# ⚠ `kernel/power/scripts/wake-screen.sh` 是**设备侧**脚本（读 /sys/class/drm + 用设备上的 ydotool）：在宿主机直接 `bash`
#   它只会静默失败（2026-12-01 实测 rc=3、但设备屏幕亮着）⇒ 必须远程跑部署件 `/usr/local/bin/elden-wake`，
#   并显式给 XDG_RUNTIME_DIR（ssh 继承的是 /run/user/0，会让 grim 找不到合成器）。
if [ -x "$ROOT/kernel/power/scripts/wake-screen.sh" ]; then
	dsh "XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=${WAYLAND_DISP:-wayland-0} sh /usr/local/bin/elden-wake --quiet" >>"$LOG" 2>&1 ||
		printf '%s\n' '警告：设备侧 elden-wake 缺失/失败（继续）' >>"$LOG"
fi
out=$(dctl unlock) || true
printf '%s\n' "$out" >>"$LOG"
# 退应用网格 / 收掉 shell 搜索框（2026-12-01 实测：网格开着时新窗口拿不到键盘焦点，
# `ydotool`/`wtype` 的输入会被 overview 的搜索框吃掉）。**只打 Escape，别打 Super** ——
# phosh 里 Super 就是「打开 overview」，打它等于把网格重新拉开（实测把 'x' 送进了搜索框）。
dsh "$AS_USER wtype -k Escape" >>"$LOG" 2>&1 || true
sleep 0.5
dsh "$AS_USER wtype -k Escape" >>"$LOG" 2>&1 || true
sleep 1
dctl grab "$LOGDIR/preflight-grab.png" >/dev/null 2>&1 || true
out=$(dctl windows 2>/dev/null) || out=""
printf '%s\n' "$out" >>"$LOG"
if [ -z "$(printf '%s' "$out" | tr -d '[:space:]')" ]; then
	echo "osk-flows: 前置不足 —— 设备在锁屏/空闲态（unlock 后仍无 toplevel：${out:-空}）⇒ 不跑判据（会静默判红）" >&2
	echo "  现场截图：$LOGDIR/preflight-grab.png" >&2
	exit 3
fi
# 顺手留现场（只读）：锁屏探测原始读数（**不可作为判据**，见上）
dctl lock-state >>"$LOG" 2>&1 || true
[ "$USE_BRIDGE" = 1 ] && diag "submit=bridge（$VOSK_BRIDGE_UNIT，fixture=$OSK_FLOWS_VOICE_FIXTURE）"

# 现算真指针落点标定（必须在 wake+unlock+退 overview 之后；2026-12-01 实测：放在前置之前截到的是锁屏帧）
if [ "$PRINT_CLICK_CALIB" = 1 ] && [ "$FLOW" = completion ] && [ "$GO" = 1 ]; then
	calib_entry_center | tee -a "$LOGDIR/click-calib.txt"
fi

rc=0
run_all "${SEL[@]}" || rc=$?

if [ "$JSON" = 1 ]; then
	print_json "$rc"
else
	echo "== $NPASS PASS / $NFAIL FAIL / $NSKIP SKIP =="
	echo "日志：$LOGDIR/（每项一个 .log；main.log 含现场 windows/lock-state；keypad-{pre,menu,post}.json；uiclick.c）"
	case "$rc" in
	0) echo "结论：无 FAIL（SKIP 不影响退码；SKIP 文案里点名了仍需人的部分）" ;;
	1) echo "结论：有 FAIL —— 先看对应 .log 的 before/after 读数，再排「屏熄 / 靶子没在最前 / 用户正在操作设备」" ;;
	esac
fi
[ "$NFAIL" -gt 0 ] && exit 1
exit 0
