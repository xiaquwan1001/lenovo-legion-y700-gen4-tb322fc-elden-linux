#!/bin/bash
# osk-flows-selftest.sh — phosh/stevia/scripts/osk-flows.sh 的离线自检（**绝不连设备**）
#
# 打桩法同 device/scripts/device-ctl --selftest / device/scripts/device-regression-selftest.sh：
#   $BIN/device-ctl       按 $STUB 里的「剧本」作答（剧本 = 假设备的状态机），并把收到的 argv
#                         记进 $STUB/cmd.log ⇒ 可断言「没裸 ssh、写设备只用 put」
#   $BIN/atspi-probe.sh   AT-SPI 读树 / DoAction 的桩（剧本 = JSON 序列 + rc 序列）
# 靶子件（elden-osk-flow-target）由桩模拟，机读口径与靶子源件头注**逐字一致**：
#   MODE / PID / WINDOW_MAPPED / CLICKS / IM_PURPOSE / TEXT_BASE /
#   TEXT=<n><TAB><值> / COMMIT_COUNT / COMMITTED=<n><TAB><值> / COMPLETION_ACTIVE
#
# 为什么这能证明「判据会判红」而不是恒 PASS：**剧本就是可注入的变异**。
#   happy 剧本 ⇒ 三项 PASS + popup SKIP（rc=0）；每项各有变异剧本 ⇒ 必须 [FAIL] 且总退码 1：
#     T55 删除无效 / 一次删两字 / 键名被当字面文本插入 / 初值与标定不符 / 期望值本身被改坏
#     T49 点了 Keypad 却没回数字面板 / 菜单里没有 Keypad / 进入前屏上已有面板 /
#         DoAction 被白名单拒(3) / 无该节点(4)
#     T58 点到框外（CLICKS 不涨）/ 点到了但没有非空提交
#   主脚本里没有「rc 非 0 也放行」的兜底：FAIL 只能来自 before/after 读数不一致。
#
# 改剧本前先读这两条（本轮自检踩过，写错会让整批用例假绿/假 SKIP）：
#   1) dump 剧本必须是**每行一个字段**的记录块：主脚本一律用 `^KEY=` 行锚取值，写成
#      「一整行空格分隔」会让所有断言必然判不中 ⇒ 测的是剧本、不是判据。
#   2) SETTLE_* 要给**非空**的极小值：主脚本读法是 ${SETTLE_TAP:-1.2}，空串不回落到默认值。
#
# 用法：bash phosh/stevia/scripts/osk-flows-selftest.sh     退码 0 = 自检全过 / 1 = 有 FAIL / 2 = 缺主脚本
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
#   dump.<app-id>      靶子 --dump 的**当前态**读数块（launch 过才吐；未 launch ⇒ 无响应）。
#                      块内每行一个字段，块前一行 `--`。TAB 用 '@' 占位，桩再还原。
#   deletes / deletedelta / texttail / clicks / submitted
#                      假设备的状态推进量：已删次数 / 每次删几字节 / 正文改成固定尾值 /
#                      已点击次数 / 已提交上屏（存在即 COMMITTED 非空）
#   launched.<app-id>  存在 ⇒ 该 app 的靶子实例在跑
#   launchrc           非 0 ⇒ 起靶子失败（用来验「靶子起不来 ⇒ SKIP」那条路）
#   probe.json.<n>     第 n 次 AT-SPI 读树的 JSON（用满重复最后一个）
#   probe.rc.<n>       对应的 rc（缺 = 0）
#   action.rc          DoAction 的 rc（缺 = 0）
#   target.present     存在 ⇒ 靶子件在位（内容 = 字节数）
#   fail.wtype         存在 ⇒ wtype 注入失败
#   no-ssh             存在 ⇒ wait-ssh 失败（设备不可达）
cat >"$BIN/device-ctl" <<'STUBEOF'
#!/bin/bash
# device-ctl 的离线桩：argv 落 $STUB_DIR/cmd.log，再按剧本作答；任何情况下都不连设备。
# 输出模型 = 真 device-ctl：产物在 stdout、诊断在 stderr（主脚本用 "$DC" "$@" 2>&1 合并捕获）。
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
remote="${args[*]-}"

case "$sub" in
wait-ssh)
	if [ -f "$STUB_DIR/no-ssh" ]; then
		echo "device-ctl: 20s 内 SSH 未通（stub）" >&2
		exit 1
	fi
	printf 'ssh up（0s，stub）\n'
	exit 0
	;;
windows)
	printf '%s\n' "${STUB_WINDOWS-mpv: mpv}"
	exit 0
	;;
lock-state)
	printf 'state=no\nraw: LockedHint=no\n'
	exit 0
	;;
put)
	src=${args[0]-}
	dst=${args[1]-}
	if [ ! -s "$src" ]; then
		echo "device-ctl: 拒绝 put 空源文件（$src）" >&2
		exit 2
	fi
	cp -- "$src" "$STUB_DIR/put-$(basename "$dst")"
	printf 'put: %s sha=stub size=%s\n' "$dst" "$(wc -c <"$src")"
	exit 0
	;;
grab)
	# 截帧：写一张全黑 PNG（没有洋红）⇒ 供「现算落点失败」用例走洋红分支
	python3 - "$2" <<'PYG'
import sys
try:
    from PIL import Image
    Image.new("RGB", (64, 40), (0, 0, 0)).save(sys.argv[1])
except Exception:
    open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n")
PYG
	printf 'grabbed: %s (stub)\n' "$2"
	exit 0
	;;
ssh)
	# 远程片段按「第一次出现的关键字」分流；顺序即优先级，注释写明理由。
	case "$remote" in
	*ydotool*type*)
		# 正控通道（uinput）：插入一个字符；fail.ydotool ⇒ 注入落空（模拟锁屏/无焦点）
		if [ -f "$STUB_DIR/fail.ydotool" ]; then
			echo "ydotool: 注入落空（stub）" >&2
			exit 0
		fi
		echo $(( $(cat "$STUB_DIR/inserts" 2>/dev/null || echo 0) + 1 )) >"$STUB_DIR/inserts"
		exit 0
		;;
	*--reset*)
		echo 0 >"$STUB_DIR/inserts"
		echo 0 >"$STUB_DIR/deletes"
		rm -f "$STUB_DIR/texttail"
		exit 0
		;;
	*wtype*BackSpace*)
		# 一次删除动作：在假设备里推进状态（删 deletedelta 个字节），不产出
		if [ -f "$STUB_DIR/fail.wtype" ]; then
			echo "wtype: 注入失败（stub）" >&2
			exit 1
		fi
		echo $(( $(cat "$STUB_DIR/deletes" 2>/dev/null || echo 0) + 1 )) >"$STUB_DIR/deletes"
		exit 0
		;;
	*uinput-touch*tap*)
		# 一次触摸点击：CLICKS 按 $STUB/clickstep 推进（默认 1 = 真点到了；设 0 = 点到框外）
		step=1
		[ -f "$STUB_DIR/clickstep" ] && step=$(cat "$STUB_DIR/clickstep")
		echo $(( $(cat "$STUB_DIR/clicks" 2>/dev/null || echo 0) + step )) >"$STUB_DIR/clicks"
		printf 'uiclick_rc=%s\n' "${STUB_UICLICK_RC-0}"
		exit 0
		;;
	*uiclick*)
		# 一次真指针点击：CLICKS 按 $STUB/clickstep 推进（默认 1 = 真点到了；设 0 = 点到框外）
		step=1
		[ -f "$STUB_DIR/clickstep" ] && step=$(cat "$STUB_DIR/clickstep")
		echo $(( $(cat "$STUB_DIR/clicks" 2>/dev/null || echo 0) + step )) >"$STUB_DIR/clicks"
		printf 'uiclick_rc=%s\n' "${STUB_UICLICK_RC-0}"
		exit 0
		;;
	*cc\ -O2*) printf 'uiclick_rc=0\n'; exit 0 ;;
	*--dump*)
		# 靶子的机读面：没起实例 ⇒ 什么都不印；起了 ⇒ 每次都吐「当前态」（同一份块，
		# 但 TEXT / CLICKS / COMMITTED 跟着上面注入推进的计数器走）。
		app=$(printf '%s' "$remote" | sed -n 's/.*--app-id \([A-Za-z0-9_-]*\).*/\1/p')
		f=$STUB_DIR/dump.$app
		[ -f "$STUB_DIR/launched.$app" ] || exit 0
		[ -f "$f" ] || { printf 'MODE=none\n'; exit 0; }
		awk -v want=1 'BEGIN{c=0} /^--$/{c++; next} c==want{print}' "$f" | tr '@' '\t' | \
			python3 -c '
import os, sys
stub = os.environ["STUB_DIR"]
TAB = chr(9)
rows = [l.rstrip("\n") for l in sys.stdin]


def read(name, d=0):
    try:
        with open(os.path.join(stub, name)) as fh:
            return int(fh.read().strip() or d)
    except Exception:
        return d


deletes = read("deletes")
delta = read("deletedelta", 1)
clicks = read("clicks")
submit = 1 if os.path.exists(os.path.join(stub, "submitted")) else 0
if os.path.exists(os.path.join(stub, "submitmode")):
    with open(os.path.join(stub, "submitmode")) as fh:
        submit = 0 if fh.read().strip() == "no-submit" else submit
tail = ""
try:
    with open(os.path.join(stub, "texttail")) as fh:
        tail = fh.read().strip()
except Exception:
    pass
out = []
for r in rows:
    if r.startswith("TEXT=") and tail:
        out.append("TEXT=1" + TAB + tail)
    elif r.startswith("TEXT="):
        base = r.split(TAB, 1)[1] if TAB in r else ""
        cut = deletes * delta
        if cut > len(base):
            cut = len(base)
        out.append("TEXT=1" + TAB + base[:len(base) - cut] + "x" * read("inserts"))
    elif r.startswith("CLICKS="):
        out.append("CLICKS=%d" % (int(r.split("=", 1)[1]) + clicks))
    elif r.startswith("COMMIT_COUNT=") and submit:
        out.append("COMMIT_COUNT=1")
    elif r.startswith("COMMITTED=") and submit:
        out.append("COMMITTED=1" + TAB + "nihao")
    else:
        out.append(r)
sys.stdout.write("\n".join(out) + "\n")
'
		exit 0
		;;
	*--submit-via-bridge*)
		touch "$STUB_DIR/submitted"
		printf 'submit-via-bridge ok\n'
		exit "${STUB_SUBMIT_RC-0}"
		;;
	*--submit-fixture*)
		touch "$STUB_DIR/submitted"
		printf 'submit-fixture ok\n'
		exit "${STUB_SUBMIT_RC-0}"
		;;
	*--print-entry-center*)
		printf 'ENTRY_CENTER=506 300\nENTRY_ABS_X=1127 ENTRY_ABS_Y=1518\n'
		exit 0
		;;
	*is-active*) printf '%s\n' "${STUB_BRIDGE_ACTIVE-active}"; exit 0 ;;
	*--app-id*)
		# 起靶子（设备侧后台常驻）：桩只回 launched，并把该 app 标成「已在跑」。
		# 必须排在 `test -f` 之前——preflight 的片段里也含靶子路径，靠 --app-id 区分。
		app=$(printf '%s' "$remote" | sed -n 's/.*--app-id \([A-Za-z0-9_-]*\).*/\1/p')
		: >"$STUB_DIR/launched.$app"
		# 剧本可以规定「起不来」（launchrc 文件）⇒ 主脚本必须走 SKIP 而不假绿
		if [ -f "$STUB_DIR/launchrc" ] && [ "$(cat "$STUB_DIR/launchrc")" != 0 ]; then
			echo "stub: 靶子起不来（模拟：缺 DISPLAY / 件不可执行）" >&2
			printf 'launched-pid-stub\n'
			exit "$(cat "$STUB_DIR/launchrc")"
		fi
		printf 'launched-pid-stub\n'
		exit "${STUB_LAUNCH_RC-0}"
		;;
	*test\ -f*)
		# 靶子件在位探测：剧本文件缺失 ⇒ 报「缺件」（rc=1，stderr 长得像真件）
		if [ ! -f "$STUB_DIR/target.present" ]; then
			echo "sha256sum: /usr/local/bin/elden-osk-flow-target: 没有那个文件或目录" >&2
			exit 1
		fi
		printf '%s\nsha=stub\n' "$(cat "$STUB_DIR/target.present")"
		exit 0
		;;
	*pkill*)
		# 只按本脚本的 --app-id 模式串收尾：把该 app 标成「不在跑」（之后的 --dump 无响应）
		app=$(printf '%s' "$remote" | sed -n "s/.*--app-id '\([A-Za-z0-9_-]*\)'.*/\1/p")
		[ -n "$app" ] && rm -f "$STUB_DIR/launched.$app"
		exit 0
		;;
	*tail*) printf 'stub: /tmp 日志尾部（略）\n'; exit 0 ;;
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
node_path=""
while [ $# -gt 0 ]; do
	case "$1" in
	--list) mode=list ;;
	--name)
		mode=action
		name=${2:-}
		;;
	--path)
		mode=action
		node_path=${2:-}
		;;
	--apply) apply=1 ;;
	esac
	shift
done
if [ "$mode" = action ] && [ "$apply" = 1 ]; then
	rc=${ACT_RC:-0}
	[ -f "$STUB_DIR/action.rc" ] && rc=$(cat "$STUB_DIR/action.rc")
	# 只让「按 path 的那次调用」失败（打整行布局菜单键）——用来测那一路的报错文案
	[ -n "$node_path" ] && [ -f "$STUB_DIR/action-path.rc" ] && rc=$(cat "$STUB_DIR/action-path.rc")
	printf 'node: app=phosh-osk-stevia role=push button name=%s path=%s\nchosen: 点击 (index 0)\nwhitelist: allowed — stub\napplied: DoAction(0) -> true\n' "$name" "$node_path"
	[ "$rc" = 0 ] || printf 'atspi-probe: refused / not found — stub rc=%s\n' "$rc" >&2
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

# clear_stub_state = 只清「假设备的状态推进量」，**保留剧本**（dump.* / probe.json.* /
# target.present / launchrc）——「一次调用跑完四项」要求四项的剧本同时在位，
# 所以 t55_happy / t49_happy / t58_happy 连着调时不能互相抹掉剧本。
clear_stub_state() {
	rm -f "$STUB"/readn.* "$STUB"/action.rc "$STUB"/fail.* "$STUB"/no-ssh \
		"$STUB"/cmd.log "$STUB"/probe-args.log "$STUB"/put-* "$STUB"/launched.* \
		"$STUB"/deletes "$STUB"/deletedelta "$STUB"/texttail "$STUB"/clicks \
		"$STUB"/clickstep "$STUB"/submitmode "$STUB"/submitted 2>/dev/null || true
	: >"$STUB/cmd.log"
	: >"$STUB/probe-args.log"
	printf '1\n' >"$STUB/probe.n"
	printf '1\n' >"$STUB/deletedelta"
}

# reset_stub = 剧本 + 状态一起清零（单流程用例用；连着装三份剧本的 --go all 别用它）
reset_stub() {
	rm -f "$STUB"/dump.* "$STUB"/probe.json.* "$STUB"/probe.rc.* 2>/dev/null || true
	printf '9000\n' >"$STUB/target.present"
	printf '0\n' >"$STUB/launchrc"
	clear_stub_state
}

# 一次 --dump 读数 = 一个记录块：块前一行 `--`，块内每行一个字段（= 靶子 --dump 的行形状）
dump_block() { # <mapped> <clicks> <base> <text> <commit_count> <committed> <completion> <purpose> [focused]
	# FOCUSED 默认 yes（2026-12-01 加：锁屏/未聚焦时注入必落空，主脚本据此 SKIP 而不是判红）
	printf -- '--\nMODE=entry\nPID=4242\nWINDOW_MAPPED=%s\nCLICKS=%s\nIM_PURPOSE=%s\nTEXT_BASE=%s\nTEXT=1@%s\nCOMMIT_COUNT=%s\nCOMMITTED=1@%s\nCOMPLETION_ACTIVE=%s\nFOCUSED=%s\n' \
		"$1" "$2" "$8" "$3" "$4" "$5" "$6" "$7" "${9:-yes}"
}
# Stevia a11y 树夹具（T49）。**extents 是判据的一部分**：HdyDeck 里隐藏的 deck 子控件仍留在
# a11y 树里，只是 extents 变成 INT_MIN 哨兵 ⇒ 「可见」必须靠 extents 判断，光看有没有动作会假绿。
# state:
#   keypad         数字面板在屏上（10 个数字键 extents 真实）+ 布局菜单键（无名、整行、可点，path …/18）
#   keypad-nomenu  同上但**没有**布局菜单键（模拟 layout/0004 没进在机件）
#   letters        字母 deck：数字键与菜单键都在树里，但 extents = INT_MIN（隐藏）
#   menu           letters + 布局菜单项（含「小键盘」= patch 0003 的 menu_add_keypad）
#   menu-no-keypad letters + 菜单项，但**没有** Keypad 项
stevia_keypad_json() { # <state>
	local state=$1 vx=0 vy=1 out="[" first=1 i d
	case "$state" in
	letters | menu | menu-no-keypad) vx=-2147483648 vy=-2147483648 ;;
	keypad | keypad-nomenu) ;;
	*)
		echo "stevia_keypad_json: 未知 state '$state'" >&2
		return 2
		;;
	esac
	i=0
	while [ "$i" -lt 10 ]; do
		d=$i
		[ "$first" = 1 ] || out+=","
		first=0
		out+="{\"depth\":7,\"app\":\"phosh-osk-stevia\",\"role\":\"button\",\"name\":\"$d\",\"actions\":[\"点击\"],\"extents\":[$vx,$((vy + i * 48)),253,48],\"path\":\"/org/a11y/atspi/accessible/d$d\"}"
		i=$((i + 1))
	done
	if [ "$state" != keypad-nomenu ]; then
		# patch 0004 的第 5 行整行按钮：AT-SPI 里**没有名字**（icon-only）⇒ 只能按 path 点
		out+=",{\"depth\":7,\"app\":\"phosh-osk-stevia\",\"role\":\"button\",\"name\":\"\",\"actions\":[\"点击\"],\"extents\":[$vx,$((vy + 192)),1013,48],\"path\":\"/org/a11y/atspi/accessible/18\"}"
	fi
	case "$state" in
	menu)
		out+=",{\"depth\":5,\"app\":\"phosh-osk-stevia\",\"role\":\"radio button\",\"name\":\"小键盘\",\"actions\":[\"点击\"],\"extents\":[521,61,138,36],\"path\":\"/org/a11y/atspi/accessible/m1\"}"
		out+=",{\"depth\":5,\"app\":\"phosh-osk-stevia\",\"role\":\"radio button\",\"name\":\"表情符号\",\"actions\":[\"点击\"],\"extents\":[521,25,138,36],\"path\":\"/org/a11y/atspi/accessible/m2\"}"
		;;
	menu-no-keypad)
		out+=",{\"depth\":5,\"app\":\"phosh-osk-stevia\",\"role\":\"radio button\",\"name\":\"表情符号\",\"actions\":[\"点击\"],\"extents\":[521,25,138,36],\"path\":\"/org/a11y/atspi/accessible/m2\"}"
		;;
	esac
	# 干扰项：别的 app 的 list item 名字也叫 "5" 却没有动作 ⇒ 计数必须不受它影响
	out+=",{\"depth\":3,\"app\":\"gnome-control-center\",\"role\":\"list item\",\"name\":\"5\",\"actions\":[],\"extents\":[0,0,10,10]}]"
	printf '%s\n' "$out"
}

# --------------------------------------------------------------------------- 断言器

PASS=0
TOTAL=0
OUT=""
RC=0
RUNENV="PATH=$BIN:$PATH DEVICE_CTL=$BIN/device-ctl ATSPI_PROBE=$BIN/atspi-probe.sh
		STUB_DIR=$STUB OSK_FLOWS_OUT=$TMPROOT/out OSK_FLOWS_AUTO_INSTALL=0
SETTLE_TAP=0.01 SETTLE_ACTION=0.01 SETTLE_LAUNCH=0 SETTLE_POLL_STEP=0.01 SETTLE_ACTION_MAX=2"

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

run_main() { # run_main <flow...>：默认环境（A11Y=enabled + 点击已标定 + 极短等待）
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

loghas() { # loghas <名字> <剧本日志文件> <固定串>：桩必须收到含该串的调用
	if grep -qF -- "$3" "$STUB/$2" 2>/dev/null; then
		ok "$1"
	else
		bad "$1（$2 缺 '$3'）"
	fi
}

# --------------------------------------------------------------------------- 剧本：T55

# 剧本模型（改剧本前先读，写错会整批假绿/假 SKIP）：
#   * 靶子是**常驻实例**：有实例在跑就每次都吐「当前态」那份键值行；没在跑就什么都不印。
#     ⇒ dump 剧本 = 一个固定读数块（`!!` 除外），不是每次读数换一行的脚本带。
#   * 起靶子前的探测（launch_target 第一次 --dump）必须拿不到东西 ⇒ 桩在 app 未 launch 时
#     一律回空（$STUB/launched.<app> 不存在 ⇒ 无响应），launch 之后才吐读数块。
#   * 「删了几个字节」这类**状态推进**由计数器驱动（$STUB/deletedelta）：
#     默认每次删除 −1 字节；变异剧本把它设成 0 / 2 / 期望值改坏 ⇒ 判据必须判红。
# 通用 dump 剧本装填器：$1=app  $2..=读数块（第一块 = launch 前的无响应，用 `!!` 传）
# 这里只负责把块写进 $STUB/dump.<app>；桩读时按「launch 过没有」决定给不给。
load_dump() { local app=$1; shift; cat >"$STUB/dump.$app"; }

t55_script() { # t55_script <每次删除的字节数> [末态正文]
	local delta=${1:-1} tail=${2:-}
	printf '%s\n' "$delta" >"$STUB/deletedelta"
	if [ -n "$tail" ]; then
		printf '%s\n' "$tail" >"$STUB/texttail"
	else
		rm -f "$STUB/texttail"
	fi
	{
		dump_block yes 0 abcde abcde 0 "" no normal
	} | load_dump elden-osk-flow-t55
}

t55_happy() {
	reset_stub
	t55_script 1
}
t55_mutation_noop() { # 变异：⌫ 不起作用（删 0 字节）
	reset_stub
	t55_script 0
}
t55_mutation_double() { # 变异：一次删两字（delete_surrounding_text 的长度错了）
	reset_stub
	t55_script 2
}
t55_mutation_literal() { # 变异：键名被当字面文本插入（keysym 解析失败的典型形态）
	reset_stub
	t55_script 1 abcdKEY_BACKSPACE
}
t55_mutation_inject_dead() { # 变异：注入链路不通（锁屏/熄屏/无焦点）⇒ 正控拦住，SKIP 而不是判红
	reset_stub
	t55_script 0
	: >"$STUB/fail.ydotool"
}
t55_mutation_stale_base() { # 变异：靶子是上一轮被删过的实例 ⇒ 基线断言必须拦住
	reset_stub
	t55_script 1
	# 读数块里的 TEXT_BASE 仍是 abcde，但当前正文已被上一轮删过 ⇒ TEXT ≠ TEXT_BASE
	{
		dump_block yes 0 abcde abcd 0 "" no normal
	} | load_dump elden-osk-flow-t55
	sed -i 's/^TEXT_BASE=abcde$/TEXT_BASE=abcd/' "$STUB/dump.elden-osk-flow-t55"
}

# --------------------------------------------------------------------------- 剧本：T49

t49_happy() {
	reset_stub
	# 四次读树：起点(数字面板) → 点 ABC 后(字母 deck) → 布局菜单开着 → 点 Keypad 后(数字面板)
	stevia_keypad_json keypad >"$STUB/probe.json.1"
	stevia_keypad_json letters >"$STUB/probe.json.2"
	stevia_keypad_json menu >"$STUB/probe.json.3"
	stevia_keypad_json keypad >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_return() { # 变异：点了 Keypad 却没回到数字面板（回程动作没换 deck）
	reset_stub
	stevia_keypad_json keypad >"$STUB/probe.json.1"
	stevia_keypad_json letters >"$STUB/probe.json.2"
	stevia_keypad_json menu >"$STUB/probe.json.3"
	stevia_keypad_json letters >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_item() { # 变异：菜单里没有 Keypad 项（patch 0003 没生效）
	reset_stub
	stevia_keypad_json keypad >"$STUB/probe.json.1"
	stevia_keypad_json letters >"$STUB/probe.json.2"
	stevia_keypad_json menu-no-keypad >"$STUB/probe.json.3"
	stevia_keypad_json keypad >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_stuck_on_letters() { # 变异：点了 ABC 还留在数字面板（「真离开过」的证据缺失 ⇒ pre==post 会假绿）
	reset_stub
	stevia_keypad_json keypad >"$STUB/probe.json.1"
	stevia_keypad_json keypad >"$STUB/probe.json.2"
	stevia_keypad_json menu >"$STUB/probe.json.3"
	stevia_keypad_json keypad >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_keypad_at_start() { # 变异：起点不是数字面板（purpose=digits 没唤出 keypad）
	reset_stub
	stevia_keypad_json letters >"$STUB/probe.json.1"
	stevia_keypad_json letters >"$STUB/probe.json.2"
	stevia_keypad_json menu >"$STUB/probe.json.3"
	stevia_keypad_json keypad >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}
t49_mutation_no_menu_key() { # 变异：keypad 上没有 layout/0004 的整行布局菜单键 ⇒ 定位不出来就不许点
	reset_stub
	stevia_keypad_json keypad-nomenu >"$STUB/probe.json.1"
	stevia_keypad_json keypad-nomenu >"$STUB/probe.json.2"
	stevia_keypad_json menu >"$STUB/probe.json.3"
	stevia_keypad_json keypad >"$STUB/probe.json.4"
	dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
}

# --------------------------------------------------------------------------- 剧本：T58

t58_happy() {
	reset_stub
	# 读数序列（launch_target 会先探一次 = 无响应，然后主脚本自己再读三次）：
	#   无响应 → 前置（CLICKS=0）→ 点击后（CLICKS=1）→ 提交后（COMMITTED 非空）
	# 当前态块：CLICKS 基线 0；桩按 $STUB/clicks 累加、提交后把 COMMITTED 填成 nihao
	dump_block yes 0 voice: voice: 0 "" yes free-form >"$STUB/dump.elden-osk-flow-t58"
}
t58_mutation_click_miss() { # 变异：点到框外 ⇒ CLICKS 不涨
	reset_stub
	# 与 happy 同一份当前态，但桩里 uiclick 不推进 CLICKS ⇒ 「点到框外」
	dump_block yes 0 voice: voice: 0 "" yes free-form >"$STUB/dump.elden-osk-flow-t58"
	printf '0\n' >"$STUB/clickstep"
}
t58_mutation_no_commit() { # 变异：点到了（CLICKS 0→2）但没有非空提交上屏
	reset_stub
	# 点到了（CLICKS 会涨）但故意**不**装 submitted ⇒ 提交为空
	dump_block yes 0 voice: voice: 0 "" yes free-form >"$STUB/dump.elden-osk-flow-t58"
	printf 'no-submit\n' >"$STUB/submitmode"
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
loghas "T55 用 wtype 命名键（device-ctl type 打不了 BackSpace）" cmd.log "wtype -k BackSpace"
loghas "T55 收尾只关自己的靶子（按 --app-id 模式串）" cmd.log "pkill -f -- '--app-id elden-osk-flow-t55'"

t49_happy
run_main --go keypad
expect "T49 happy ⇒ PASS" keypad PASS "回数字面板"
expect_rc "T49 happy rc=0" 0
loghas "T49 先点 ABC 切字母（真发 DoAction）" probe-args.log "--name ABC --app phosh-osk-stevia --apply"
loghas "T49 按**精确 path** 点无名布局菜单键" probe-args.log "--path /org/a11y/atspi/accessible/18 --app phosh-osk-stevia --apply"
loghas "T49 点菜单里的「小键盘」项（zh_CN 名）" probe-args.log "--name 小键盘 --app phosh-osk-stevia --apply"

t58_happy
run_main --go completion
expect "T58 happy ⇒ PASS" completion PASS "真实点击到达"
expect_rc "T58 happy rc=0" 0
loghas "T58 一次真实落点点击（触摸通道 uinput-touch）" cmd.log "uinput-touch tap"
loghas "T58 点击带 portrait 分辨率参数（1904x3040）" cmd.log "1904 3040"

run_main --go popup
expect "T28 popup ⇒ SKIP 且点名仍需人" popup SKIP "仍需人"
expect_rc "popup SKIP 不影响退码" 0

# --go all = 日常默认用法：一次调用跑完四项 ⇒ 三个 app 的当前态块必须同时在位。
# 所以这里用 reset_stub（一次清零）+ 直接装三份剧本，而不是连调三个带 reset_stub 的装填器。
reset_stub
t55_script 1
dump_block yes 0 1234567890 1234567890 0 "" no digits >"$STUB/dump.elden-osk-flow-t49"
dump_block yes 0 voice: voice: 0 "" yes free-form >"$STUB/dump.elden-osk-flow-t58"
if [ -s "$STUB/dump.elden-osk-flow-t55" ] && [ -s "$STUB/dump.elden-osk-flow-t49" ] &&
	[ -s "$STUB/dump.elden-osk-flow-t58" ]; then
	ok "三个 app 的剧本可同时存在（--go all 跑得齐）"
else
	bad "剧本互相覆盖：一次 --go all 跑不齐四项"
fi
stevia_keypad_json keypad >"$STUB/probe.json.1"
stevia_keypad_json letters >"$STUB/probe.json.2"
stevia_keypad_json menu >"$STUB/probe.json.3"
stevia_keypad_json keypad >"$STUB/probe.json.4"
printf '1\n' >"$STUB/probe.n"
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
expect "变异 T55：正文出现字面键名 ⇒ FAIL" backspace FAIL "KEY_BACKSPACE"

t55_mutation_inject_dead
run_main --go backspace
expect "变异 T55：注入链路不通 ⇒ 正控拦住并 SKIP（不判红）" backspace SKIP "注入链路不通"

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
expect "变异 T49：菜单里没有 Keypad ⇒ FAIL" keypad FAIL "菜单里没有整名匹配"

t49_mutation_stuck_on_letters
run_main --go keypad
expect "变异 T49：点 ABC 没离开数字面板 ⇒ FAIL（缺「真离开过」的证据）" keypad FAIL "没离开数字面板"

t49_mutation_no_keypad_at_start
run_main --go keypad
expect "变异 T49：起点不是数字面板 ⇒ FAIL（不猜）" keypad FAIL "起点不是数字面板"

t49_mutation_no_menu_key
run_main --go keypad
expect "变异 T49：keypad 上没有整行布局菜单键 ⇒ FAIL 并指向 layout/0004" keypad FAIL "layout/0004"

t49_happy
printf '3\n' >"$STUB/action.rc"
run_main --go keypad
expect "变异 T49：DoAction 被白名单拒（rc=3）⇒ FAIL 并点名白名单" keypad FAIL "白名单"

t49_happy
printf '4\n' >"$STUB/action-path.rc"
run_main --go keypad
expect "变异 T49：布局菜单键点不动（rc=4）⇒ FAIL 并指向 layout/0004" keypad FAIL "layout/0004"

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

t58_happy   # 先把靶子/窗口这些前置恢复好（上一用例把靶子设成缺失）
run_env OSK_FLOWS_CLICK_ABS_X= OSK_FLOWS_CLICK_ABS_Y= -- --go completion
# 未给标定值 ⇒ 现算落点；桩里截帧没有洋红输入框 ⇒ 必须 SKIP 而不是盲点
expect "前置：现算落点失败（帧里无从洋红）⇒ SKIP 不盲点" completion SKIP "洋红"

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
# 只扫**真调用**：`ssh` 作为 bash 命令出现才算裸 ssh；`device-ctl ssh …`（含 $DC/$dctl 形式）
# 与注释/文案里的 "ssh" 都不算（AGENT-OPS §3 允许 device-ctl ssh 逃生口，禁的是自己拼 ssh）
code_ssh=$(sed -e 's/#.*$//' "$MAIN" |
	grep -nE '(^|[;&|({]|\$\(|[[:space:]])(ssh|timeout[^[:space:]]*[[:space:]]+ssh)([[:space:]]|$)' |
	grep -vE '(device-ctl|\$DC|\$\{DC|dctl)[[:space:]]+ssh' || true)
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

# --- 判据本身的变异测试（meta）：把主脚本复制一份、故意放宽一条断言 ⇒ 自检必须判红。
# 上面那些「剧本变异」证的是“设备坏了会报红”；这里证的是“判据被改松也会报红”——
# 两者合起来才能反驳「你是不是写了个恒 PASS 的东西」。
MUTROOT=$TMPROOT/mut
mkdir -p "$MUTROOT"
cp "$MAIN" "$MUTROOT/mut.sh"
if python3 - "$MUTROOT/mut.sh" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
old = 'if [ "$delta" -ne 1 ] || [ "$text" != "$expected" ]; then'
assert old in s, "断言行形变了，变异测试需同步"
open(p, "w", encoding="utf-8").write(s.replace(old, 'if [ "$delta" -ne 999 ] || [ "$text" != "$expected" ]; then', 1))
PY
then
	OUT=$(env $RUNENV STEVIA_A11Y=enabled OSK_FLOWS_CLICK_ABS_X=1127 OSK_FLOWS_CLICK_ABS_Y=1518 \
		bash "$MUTROOT/mut.sh" --go backspace 2>&1)
	expect "变异主脚本（把「恰好 1 字节」改成「恰好 999」）⇒ 自检判红" backspace FAIL -
else
	bad "变异注入失败（主脚本断言行形与自检不匹配）"
fi

echo "== osk-flows selftest $PASS/$TOTAL PASS =="
[ "$PASS" = "$TOTAL" ]
