#!/bin/bash
# osk-flows-selftest.sh — scripts/osk-flows.sh 的离线自检（**绝不连设备**）
#
# 打桩法同 scripts/device-ctl --selftest / scripts/device-regression-selftest.sh：
#   $BIN/device-ctl       —— 按 $STUB 里的「剧本」作答（剧本 = 假设备的状态机），并把收到的
#                            argv 记进 $STUB/cmd.log（用来断言「没裸 ssh、写设备只用 put」）
#   $BIN/atspi-probe.sh   —— AT-SPI 读树 / DoAction 的桩（剧本 = JSON 序列 + rc 序列）
# 靶子件（elden-osk-flow-target）由桩模拟，机读口径与靶子源件头注逐字一致：
#   MODE / PID / WINDOW_MAPPED / CLICKS / TEXT_BASE / TEXT=<n><TAB><值> /
#   COMMIT_COUNT / COMMITTED=<n><TAB><值> / COMPLETION_ACTIVE / IM_PURPOSE
#
# 为什么这能证明「判据会判红」而不是恒 PASS：**剧本就是可注入的变异**。
#   happy 剧本 ⇒ 三项 PASS + popup SKIP（rc=0）；每项各有若干条变异剧本 ⇒ 必须 [FAIL] 且总退码 1
#   （删除无效 / 一次删两字 / 正文出现字面 KEY_BACKSPACE / 初值与标定不符 / 点 Keypad 却没回数字面板 /
#    菜单里没有 Keypad / 基线脏 / DoAction 被白名单拒 / 无该节点 / 点到框外 / 点到了但没提交上屏）。
#   主脚本里没有任何「rc 非 0 也放行」的兜底：FAIL 只能来自 before/after 读数不一致。
#
# 用法：bash scripts/osk-flows-selftest.sh      退出码 0 = 自检全过 / 1 = 有 FAIL / 2 = 缺主脚本
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
MAIN=${OSK_FLOWS_MAIN:-$HERE/osk-flows.sh}
[ -f "$MAIN" ] || {
	echo "osk-flows-selftest: 缺 $MAIN" >&2
	exit 2
}

TMPROOT=$(mktemp -d /tmp/osk-flows-selftest.XXXXXX)
trap 'rm -rf "${TMPROOT:-}"' EXIT
BIN=$TMPROOT/bin
STUB=$TMPROOT/stub
mkdir -p "$BIN" "$STUB"

# --------------------------------------------------------------------------- device-ctl 桩
#
# 剧本文件（都在 $STUB 下；缺文件 = 该能力无响应）：
#   dump.<app-id>      靶子 --dump 的输出；**每被读一次消费一行**（一行 = 一次读数），读完重复末行
#                      （行内 TAB 用 '@' 占位，桩再 tr 回真空格，免得 heredoc 里制表符歧义）
#   probe.json.<n>     第 n 次 AT-SPI 读树的 JSON（用满重复最后一个）
#   probe.rc.<n>       对应的 rc（缺 = 0）
#   action.rc          DoAction 的 rc（缺 = 0）
#   target.present     存在 ⇒ 靶子件在位（内容 = 字节数）
#   fail.wtype         存在 ⇒ wtype 注入失败
#   no-ssh             存在 ⇒ wait-ssh 失败（设备不可达）
cat >"$BIN/device-ctl" <<'STUBEOF'
#!/bin/bash
# device-ctl 的离线桩：argv 落 $STUB_DIR/cmd.log，再按剧本作答；任何情况下都不连设备
printf '%s\n' "$*" >>"${STUB_DIR:?}/cmd.log"
sub=""
args=()
for a in "$@"; do
	case "$a" in
	--dry-run | --yes | -y) ;;
	*)
		if [ -z "$sub" ]; then sub=$a; else args+=("$a"); fi
		;;
	esac
done
remote="${args[*]:-}"

case "$sub" in
wait-ssh)
	if [ -f "$STUB_DIR/no-ssh" ]; then
		echo "device-ctl: 20s 内 SSH 未通（stub）" >&2
		exit 1
	fi
	echo "ssh up（0s，stub）"
	exit 0
	;;
windows)
	printf '%s\n' "${STUB_WINDOWS:-mpv: mpv}"
	exit 0
	;;
lock-state)
	printf 'state=no\nraw: LockedHint=no\n'
	exit 0
	;;
put)
	src=${args[0]:-}
	dst=${args[1]:-}
	if [ ! -s "$src" ]; then
		echo "device-ctl: 拒绝 put 空源文件（$src）" >&2
		exit 2
	fi
	cp -- "$src" "$STUB_DIR/put-$(basename "$dst")"
	printf 'put: %s sha=stub size=%s\n' "$dst" "$(wc -c <"$src")"
	exit 0
	;;
ssh)
	case "$remote" in
	*--dump*--app-id*)
		app=$(printf '%s' "$remote" | sed -n 's/.*--app-id \([A-Za-z0-9_-]*\).*/\1/p')
		f=$STUB_DIR/dump.$app
		if [ ! -f "$f" ]; then
			printf 'MODE=none\n'
			exit 0
		fi
		n=$(cat "$STUB_DIR/readn.$app" 2>/dev/null || echo 1)
		total=$(wc -l <"$f")
		[ "$n" -gt "$total" ] && n=$total
		sed -n "${n}p" "$f" | tr '@' '\t'
		echo $((n + 1)) >"$STUB_DIR/readn.$app"
		exit 0
		;;
	*--submit-fixture*) echo "submit-fixture ok"; exit "${STUB_SUBMIT_RC:-0}" ;;
	*--submit-via-bridge*) echo "submit-via-bridge ok"; exit "${STUB_SUBMIT_RC:-0}" ;;
	*is-active*) printf '%s\n' "${STUB_BRIDGE_ACTIVE:-active}"; exit 0 ;;
	*--print-entry-center*) printf 'ENTRY_CENTER=506 300\nENTRY_ABS_X=1127 ENTRY_ABS_Y=1518\n'; exit 0 ;;
	*--app-id*)
		# 起靶子（设备侧后台）：桩只回 launched，读数由 dump.<app> 剧本提供。
		# 必须排在 `test -f` 分支**之前**：preflight 那条命令里也含靶子路径，靠 --app-id 区分。
		echo "launched-pid-stub"
		exit "${STUB_LAUNCH_RC:-0}"
		;;
	*pkill*) exit 0 ;;
	*wtype*)
		if [ -f "$STUB_DIR/fail.wtype" ]; then
			echo "wtype: 注入失败（stub）" >&2
			exit 1
		fi
		exit 0
		;;
	*cc\ -O2*) printf 'uiclick_rc=%s\n' "${STUB_UICLICK_RC:-0}"; exit 0 ;;
	*uiclick*) printf 'uiclick_rc=%s\n' "${STUB_UICLICK_RC:-0}"; exit 0 ;;
	*test\ -f*)
		# 靶子件在位探测：`test -f <靶子>`；剧本文件不存在 ⇒ 报「缺件」（rc=1）
		if [ ! -f "$STUB_DIR/target.present" ]; then
			echo "sha256sum: /usr/local/bin/elden-osk-flow-target: 没有那个文件或目录" >&2
			exit 1
		fi
		printf '%s\nsha=stub\n' "$(cat "$STUB_DIR/target.present")"
		exit 0
		;;
	*osk-flows-uiclick.c*)
		printf 'uiclick_rc=%s\n' "${STUB_UICLICK_RC:-0}"
		exit 0
		;;
	*tail*)
		echo "stub: /tmp 日志尾部（略）"
		exit 0
		;;
	*) exit 0 ;;
	esac
	;;
*)
	echo "stub: 未知子命令 '$sub'" >&2
	exit 2
	;;
esac
STUBEOF
chmod +x "$BIN/device-ctl"

# --------------------------------------------------------------------------- atspi-probe.sh 桩
cat >"$BIN/atspi-probe.sh" <<'STUBEOF'
#!/bin/bash
# atspi-probe.sh 的离线桩：--list --json 按剧本序列作答；--name … --apply 记 argv 并按剧本回 rc
printf '%s\n' "$*" >>"${STUB_DIR:?}/probe-args.log"
mode=list
apply=0
name=""
while [ $# -gt 0 ]; do
	case "$1" in
	--list) mode=list ;;
	--name)
		mode=action
		name=${2:-}
		;;
	--apply) apply=1 ;;
	esac
	shift
done
if [ "$mode" = action ] && [ "$apply" = 1 ]; then
	rc=${ACT_RC:-0}
	[ -f "$STUB_DIR/action.rc" ] && rc=$(cat "$STUB_DIR/action.rc")
	printf 'node: app=phosh-osk-stevia role=push button name=%s\nchosen: 点击 (index 0)\nwhitelist: allowed — stub\napplied: DoAction(0) -> true\n' "$name"
	if [ "$rc" != 0 ]; then
		printf 'atspi-probe: refused, --apply is limited — stub rc=%s\n' "$rc" >&2
	fi
	exit "$rc"
fi
total=$(ls "$STUB_DIR"/probe.json.* 2>/dev/null | wc -l)
if [ "$total" = 0 ]; then
	printf '[]\n'
	exit 5
fi
n=$(cat "$STUB_DIR/probe.n" 2>/dev/null || echo 1)
[ "$n" -gt "$total" ] && n=$total
cat "$STUB_DIR/probe.json.$n"
rc=0
[ -f "$STUB_DIR/probe.rc.$n" ] && rc=$(cat "$STUB_DIR/probe.rc.$n")
echo $((n + 1)) >"$STUB_DIR/probe.n"
exit "$rc"
STUBEOF
chmod +x "$BIN/atspi-probe.sh"

# --------------------------------------------------------------------------- 剧本写入器

reset_stub() {
	rm -f "$STUB"/probe.json.* "$STUB"/dump.* "$STUB"/readn.* "$STUB"/probe.n "$STUB"/probe.rc.* \
		"$STUB"/action.rc "$STUB"/target.present "$STUB"/fail.* "$STUB"/no-ssh \
		"$STUB"/cmd.log "$STUB"/probe-args.log "$STUB"/put-* 2>/dev/null || true
	: >"$STUB/cmd.log"
	: >"$STUB/probe-args.log"
	printf '9000\n' >"$STUB/target.present"
	printf '1\n' >"$STUB/probe.n"
}

dump_line() { # <mapped> <clicks> <base> <text> <commit_count> <committed> <completion> <purpose>
	printf 'MODE=entry PID=4242 WINDOW_MAPPED=%s CLICKS=%s IM_PURPOSE=%s TEXT_BASE=%s TEXT=1@%s COMMIT_COUNT=%s COMMITTED=1@%s COMPLETION_ACTIVE=%s\n' \
		"$1" "$2" "$8" "$3" "$4" "$5" "$6" "$7"
}

# Stevia 的数字键节点 = name 为单个数字 + actions 含「点击」；再放一条**干扰项**
# （cc 的 list item，名字也叫 "5" 但没有动作）⇒ 计数必须不受它影响。
stevia_keypad_json() { # <digits> [额外精确名]
	local digits=$1 extra=${2:-} out="[" first=1 i d
	i=0
	while [ "$i" -lt "${#digits}" ]; do
		d=${digits:$i:1}
		[ "$first" = 1 ] || out+=","
		first=0
		out+="{\"depth\":6,\"app\":\"phosh-osk-stevia\",\"role\":\"push button\",\"name\":\"$d\",\"actions\":[\"点击\"],\"extents\":null}"
		i=$((i + 1))
	done
	if [ -n "$extra" ]; then
		[ "$first" = 1 ] || out+=","
		out+="{\"depth\":7,\"app\":\"phosh-osk-stevia\",\"role\":\"push button\",\"name\":\"$extra\",\"actions\":[\"点击\"],\"extents\":null}"
		first=0
	fi
	[ "$first" = 1 ] || out+=","
	out+="{\"depth\":3,\"app\":\"gnome-control-center\",\"role\":\"list item\",\"name\":\"5\",\"actions\":[],\"extents\":null}"
	out+="]"
	printf '%s\n' "$out"
}

# --------------------------------------------------------------------------- 断言器

PASS=0
TOTAL=0
OUT=""
RC=0
RUNENV="PATH=$BIN:$PATH DEVICE_CTL=$BIN/device-ctl ATSPI_PROBE=$BIN/atspi-probe.sh
STUB_DIR=$STUB OSK_FLOWS_OUT=$TMPROOT/out OSK_FLOWS_AUTO_INSTALL=0
SETTLE_TAP=0 SETTLE_ACTION=0 SETTLE_LAUNCH=0 SETTLE_POLL_STEP=0"

ok() {
	TOTAL=$((TOTAL + 1))
	PASS=$((PASS + 1))
	echo "[selftest] $1 PASS"
}
bad() {
	TOTAL=$((TOTAL + 1))
	echo "[selftest] $1 FAIL"
	printf '%s\n' "${OUT:-}" | sed 's/^/           | /'
}

run_main() { # run_main <flow...>：默认环境（A11Y=enabled + 点击已标定 + 零等待）
	OUT=$(env $RUNENV STEVIA_A11Y=enabled OSK_FLOWS_CLICK_ABS_X=1127 OSK_FLOWS_CLICK_ABS_Y=1518 \
		bash "$MAIN" "$@" 2>&1)
	RC=$?
}

run_env() { # run_env <K=V...> -- <flow...>：定制环境（前置类用例）
	local -a kv=()
	while [ $# -gt 0 ] && [ "$1" != "--" ]; do
		kv+=("$1")
		shift
	done
	[ "${1:-}" = "--" ] && shift
	OUT=$(env $RUNENV "${kv[@]}" bash "$MAIN" "$@" 2>&1)
	RC=$?
}

line_of() { printf '%s\n' "$OUT" | grep -E "^\[(PASS|FAIL|SKIP)\] +$1 " | head -1; }
st_of() { line_of "$1" | sed -E 's/^\[([A-Z]+)\].*/\1/'; }
has() { printf '%s\n' "$OUT" | grep -qF -- "$1"; }

expect() { # expect <名字> <flow> <want ST> <detail 必含子串|->
	local nm=$1 flow=$2 want=$3 det=${4:--} got st
	got=$(line_of "$flow")
	if [ -z "$got" ]; then
		bad "$nm（输出里没有 $flow 这一行；rc=$RC）"
		return
	fi
	st=$(st_of "$flow")
	if [ "$st" != "$want" ]; then
		bad "$nm（$flow st=$st want=$want）"
		return
	fi
	if [ "$det" != - ] && ! printf '%s' "$got" | grep -qF -- "$det"; then
		bad "$nm（$flow 的 detail 缺 '$det'）"
		return
	fi
	ok "$nm"
}

expect_rc() { # expect_rc <名字> <want rc>
	if [ "$RC" = "$2" ]; then
		ok "$1 (rc=$2)"
	else
		bad "$1 (rc=$RC want=$2)"
	fi
}

loghas() { # loghas <名字> <固定串>：device-ctl 桩必须收到含该串的调用
	if grep -qF -- "$2" "$STUB/cmd.log" 2>/dev/null; then
		ok "$1"
	else
		bad "$1（cmd.log 缺 '$2'）"
	fi
}

# --------------------------------------------------------------------------- 剧本：T55

t55_happy() {
	reset_stub
	{
		dump_line yes 0 abcde abcde 0 "" no normal
		dump_line yes 0 abcde abcd 0 "" no normal
		dump_line yes 0 abcde abc 0 "" no normal
	} >"$STUB/dump.elden-osk-flow-t55"
}
t55_mutation_noop() {
	reset_stub
	{
		dump_line yes 0 abcde abcde 0 "" no normal
		dump_line yes 0 abcde abcde 0 "" no normal
	} >"$STUB/dump.elden-osk-flow-t55"
}
t55_mutation_double() {
	reset_stub
	{
		dump_line yes 0 abcde abcde 0 "" no normal
		dump_line yes 0 abcde abc 0 "" no normal
	} >"$STUB/dump.elden-osk-flow-t55"
}
t55_mutation_literal() {
	reset_stub
	{
		dump_line yes 0 abcde abcde 0 "" no normal
		dump_line yes 0 abcde abcd 0 "" no normal
		dump_line yes 0 abcde abcKEY_BACKSPACE 0 "" no normal
	} >"$STUB/dump.elden-osk-flow-t55"
}
t55_mutation_stale_base() {
	reset_stub
	dump_line yes 0 abcde abcd 0 "" no normal >"$STUB/dump.elden-osk-flow-t55"
}

# --------------------------------------------------------------------------- 剧本：T49

t49_happy() {
	reset_stub
	printf '%s\n' '[]' >"$STUB/probe.json.1"
	stevia_keypad_json 0123456789 Keypad >"$STUB/probe.json.2"
	stevia_keypad_json 0123456789 >"$STUB/probe.json.3"
	{
		dump_line yes 0 1234567890 1234567890 0 "" no digits
		dump_line yes 0 1234567890 1234567890 0 "" no digits
	} >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_return() {
	reset_stub
	printf '%s\n' '[]' >"$STUB/probe.json.1"
	stevia_keypad_json 0123456789 Keypad >"$STUB/probe.json.2"
	printf '%s\n' '[]' >"$STUB/probe.json.3"
	dump_line yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_item() {
	reset_stub
	printf '%s\n' '[]' >"$STUB/probe.json.1"
	stevia_keypad_json 0123456789 >"$STUB/probe.json.2"
	stevia_keypad_json 0123456789 >"$STUB/probe.json.3"
	dump_line yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_dirty_baseline() {
	reset_stub
	stevia_keypad_json 0123456789 >"$STUB/probe.json.1"
	stevia_keypad_json 0123456789 Keypad >"$STUB/probe.json.2"
	stevia_keypad_json 0123456789 >"$STUB/probe.json.3"
	dump_line yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}

# --------------------------------------------------------------------------- 剧本：T58

t58_happy() {
	reset_stub
	{
		dump_line yes 0 voice: voice: 0 "" yes free-form
		dump_line yes 1 voice: voice: 0 "" yes free-form
		dump_line yes 1 voice: 'voice: nihao' 1 nihao yes free-form
	} >"$STUB/dump.elden-osk-flow-t58"
}
t58_mutation_click_miss() {
	reset_stub
	{
		dump_line yes 0 voice: voice: 0 "" yes free-form
		dump_line yes 0 voice: voice: 0 "" yes free-form
	} >"$STUB/dump.elden-osk-flow-t58"
}
t58_mutation_no_commit() {
	reset_stub
	{
		dump_line yes 0 voice: voice: 0 "" yes free-form
		dump_line yes 2 voice: voice: 0 "" yes free-form
		dump_line yes 2 voice: voice: 0 "" yes free-form
	} >"$STUB/dump.elden-osk-flow-t58"
}

# --------------------------------------------------------------------------- 用例

echo "== osk-flows 离线自检（device-ctl / atspi-probe 全换桩，绝不连设备）=="

# --- 用法与默认 dry-run
run_main
expect_rc "无流程名 ⇒ 用法错 rc=2" 2
has "缺流程名" && ok "用法错带中文提示" || bad "用法错无提示"
run_main --help
expect_rc "--help rc=0" 0
has "osk-flows.sh —" && ok "--help 打得到判据说明" || bad "--help 缺判据说明"
run_main all
expect_rc "默认 = dry-run（all）rc=0" 0
has "dry-run：4 项" && ok "dry-run 覆盖四项" || bad "dry-run 没覆盖四项"
[ ! -e "$TMPROOT/out" ] && ok "dry-run 不建日志目录" || bad "dry-run 建了日志目录"
run_main nosuchflow
expect_rc "未知流程 ⇒ rc=2" 2
OUT=$(env $RUNENV bash "$MAIN" --list 2>&1)
[ "$(printf '%s\n' "$OUT" | grep -c .)" = 4 ] && ok "--list 列四项" || bad "--list 输出：$OUT"

# --- happy path
t55_happy
run_main --go backspace
expect "T55 happy ⇒ PASS" backspace PASS "两次独立删除各删 1 字节"
expect_rc "T55 happy rc=0" 0
loghas "T55 用 wtype 命名键（device-ctl type 打不了 BackSpace）" "wtype -k BackSpace"

t49_happy
run_main --go keypad
expect "T49 happy ⇒ PASS" keypad PASS "回到数字面板"
expect_rc "T49 happy rc=0" 0
loghas "T49 真发 DoAction（--apply）打布局菜单键" "--name layout-menu-symbolic --app phosh-osk-stevia --apply"
loghas "T49 真发 DoAction 打 Keypad 项" "--name Keypad --app phosh-osk-stevia --apply"

t58_happy
run_main --go completion
expect "T58 happy ⇒ PASS" completion PASS "真实点击到达"
expect_rc "T58 happy rc=0" 0
loghas "T58 写设备只用 device-ctl put" "put "
loghas "T58 一次真指针点击（uiclick 现编现点）" "cc -O2 -o /tmp/osk-flows-uiclick"

run_main --go popup
expect "T28 popup ⇒ SKIP 且点名仍需人" popup SKIP "仍需人"
expect_rc "popup SKIP 不影响退码" 0

t55_happy
t49_happy
t58_happy
run_main --go all
expect "all：backspace PASS" backspace PASS -
expect "all：keypad PASS" keypad PASS -
expect "all：completion PASS" completion PASS -
expect "all：popup SKIP" popup SKIP -
expect_rc "all happy rc=0" 0

# --- 变异：T55
t55_mutation_noop
run_main --go backspace
expect "变异 T55：删除无效 ⇒ FAIL" backspace FAIL "删了 0 字节"
expect_rc "变异 T55：删除无效退码 1" 1

t55_mutation_double
run_main --go backspace
expect "变异 T55：一次删两字 ⇒ FAIL" backspace FAIL "删了 2 字节"

t55_mutation_literal
run_main --go backspace
expect "变异 T55：正文出现字面 KEY_BACKSPACE ⇒ FAIL" backspace FAIL "字面 'KEY_BACKSPACE'"

t55_mutation_stale_base
run_main --go backspace
expect "变异 T55：TEXT_BASE 与标定初值不符 ⇒ FAIL" backspace FAIL "TEXT_BASE"

t55_happy
run_env BACKSPACE_INITIAL=abcd BACKSPACE_EXPECTED_AFTER=abcd -- --go backspace
expect "变异 T55：把初值/期望值改坏 ⇒ FAIL（判据不恒绿）" backspace FAIL -
expect_rc "变异 T55：期望值改坏退码 1" 1

# --- 变异：T49
t49_mutation_no_return
run_main --go keypad
expect "变异 T49：点了 Keypad 却没回数字面板 ⇒ FAIL" keypad FAIL "没回到数字面板"
expect_rc "变异 T49：无回程退码 1" 1

t49_mutation_no_item
run_main --go keypad
expect "变异 T49：菜单里没有 Keypad ⇒ FAIL" keypad FAIL "无精确名"

t49_mutation_dirty_baseline
run_main --go keypad
expect "变异 T49：进入前屏上已有面板 ⇒ 前置断言 FAIL" keypad FAIL "前置不成立"

t49_happy
printf '3\n' >"$STUB/action.rc"
run_main --go keypad
expect "变异 T49：DoAction 被白名单拒（rc=3）⇒ FAIL 并点名白名单" keypad FAIL "白名单"

t49_happy
printf '4\n' >"$STUB/action.rc"
run_main --go keypad
expect "变异 T49：无该节点（rc=4）⇒ FAIL 并指向 layout/0004" keypad FAIL "layout/0004"

# --- 变异：T58
t58_mutation_click_miss
run_main --go completion
expect "变异 T58：点到框外（CLICKS 不涨）⇒ FAIL" completion FAIL "点击没到达"
expect_rc "变异 T58：点外退码 1" 1

t58_mutation_no_commit
run_main --go completion
expect "变异 T58：点到了但没提交上屏 ⇒ FAIL" completion FAIL "没有非空提交"

# --- 前置缺失 ⇒ SKIP（既不判红也不假绿）
t49_happy
run_env STEVIA_A11Y=auto -- --go keypad
expect "前置 T49：STEVIA_A11Y≠enabled ⇒ SKIP" keypad SKIP "GTK_A11Y"
expect_rc "前置 SKIP 不影响退码" 0

reset_stub
rm -f "$STUB/target.present"
run_main --go completion
expect "前置：缺靶子 ⇒ SKIP + 给 device-ctl put 命令" completion SKIP "device-ctl put"
expect_rc "缺靶子 rc=0（SKIP 不判红）" 0

run_env OSK_FLOWS_CLICK_ABS_X= OSK_FLOWS_CLICK_ABS_Y= -- --go completion
expect "前置：点击未标定 ⇒ SKIP" completion SKIP "未标定"

t49_happy
printf '5\n' >"$STUB/probe.rc.1"
run_main --go keypad
expect "前置：AT-SPI bus 不通（probe rc=5）⇒ SKIP 不猜" keypad SKIP "AT-SPI"

# --- 设备不可达 ⇒ rc=3
t55_happy
touch "$STUB/no-ssh"
run_main --go all
expect_rc "设备不可达 ⇒ rc=3（前置缺失）" 3
rm -f "$STUB/no-ssh"

# --- --json 结构 + 日志落盘
t55_happy
run_main --go --json backspace
LAST=$(printf '%s\n' "$OUT" | tail -1)
printf '%s' "$LAST" | python3 -c '
import json
import sys
d = json.load(sys.stdin)
assert d["rc"] == 0, d
assert d["summary"]["pass"] == 1, d
assert d["checks"][0]["name"] == "backspace", d
print(d["logdir"])
' >"$TMPROOT/logdir" 2>/dev/null
if [ -s "$TMPROOT/logdir" ]; then
	ok "--json 可解析且 summary 正确"
	LOGD=$(cat "$TMPROOT/logdir")
	if [ -s "$LOGD/backspace.log" ]; then
		ok "每项日志落盘（backspace.log）"
	else
		bad "日志没落盘（$LOGD）"
	fi
else
	bad "--json 解析失败：$(printf '%s' "$LAST" | cut -c1-120)"
fi

# --- 纪律：一切经 device-ctl；写设备只用 put；不杀别人的进程
# 只扫**真调用**：`ssh` 作为 bash 命令出现才算裸 ssh；`device-ctl ssh ...`（含 $DC/$PROBE 形式）
# 与注释/文案里的 "ssh" 都不算（AGENT-OPS §3 允许 device-ctl ssh 逃生口，禁的是自己拼 ssh）
code_ssh=$(sed -e 's/#.*$//' "$MAIN" \
	| grep -nE '(^|[;&|({]|\$\(|[[:space:]])(ssh|timeout[^[:space:]]*[[:space:]]+ssh)([[:space:]]|$)' \
	| grep -vE '(device-ctl|\$DC|\$\{DC|dctl)[[:space:]]+ssh' || true)
if [ -n "$code_ssh" ]; then
	bad "脚本里出现裸 ssh：$(printf '%s' "$code_ssh" | head -2 | tr '\n' ' ')"
else
	ok "脚本无裸 ssh（一切经 device-ctl）"
fi
if grep -n "ssh 'cat >" "$MAIN" | grep -v '^[0-9]*:[[:space:]]*#' | grep -q .; then
	bad "脚本里出现 ssh 'cat > f'（PITFALLS #800 的写法）"
else
	ok "设备写文件只走 put（无 ssh 'cat >'）"
fi
if grep -nE 'pkill -x|pkill -f .{0,4}(mpv|phosh|gnome-control)' "$MAIN" | grep -v '^[0-9]*:[[:space:]]*#' | grep -q .; then
	bad "脚本里有按名字扫进程/杀 OSK 的写法（会动到用户的窗）"
else
	ok "收尾只按本脚本的 --app-id 关自己的靶子（不扫别人的进程）"
fi

echo "== osk-flows selftest $PASS/$TOTAL PASS =="
[ "$PASS" = "$TOTAL" ]
