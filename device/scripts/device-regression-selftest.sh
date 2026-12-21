#!/bin/bash
# device-regression-selftest.sh — device/scripts/device-regression.sh 的离线自检（绝不连设备）
#
# 方法（同 device/scripts/device-ctl --selftest 的打桩法）：在 $TMPROOT/bin 里造两个桩
#   device-ctl        —— 按 STUB_* 环境变量作答，把收到的 argv 记到 $STUB_LOG
#   gtk4-row-probe.sh —— 第 10 项的行探针桩（记 --row 到 $STUB_ROW_LOG）
# 然后用 DEVICE_CTL/GTK4_ROW_PROBE/DEVICE_REGRESSION_OUT 指向临时目录跑真脚本本体，断言：
#   ① 全 PASS ⇒ rc=0；② 每项日志 + 截图落盘；③ SKIP 不影响退码；
#   ④ 一项 FAIL ⇒ rc=1 且**其余项仍跑**；⑤ 设备不可达 ⇒ rc=3 且不跑后续；
#   ⑥ 用法错 rc=2；⑦ --json 结构；⑧ --ui 加第 10 项；⑨ --dry-run 不连设备、不建日志目录。
#
# 用法：bash device/scripts/device-regression-selftest.sh   退出码 0 = 自检全过 / 1 = 有 FAIL
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
MAIN=${DEVICE_REGRESSION_MAIN:-$HERE/device-regression.sh}
[ -f "$MAIN" ] || { echo "device-regression-selftest: 缺 $MAIN" >&2; exit 2; }

TMPROOT=$(mktemp -d /tmp/device-regression-selftest.XXXXXX)
trap 'rm -rf "${TMPROOT:-}"' EXIT

STUB=$TMPROOT/bin/device-ctl
STUB_ROW=$TMPROOT/bin/gtk4-row-probe.sh
STUB_LOG=$TMPROOT/stub-args.log
STUB_ROW_LOG=$TMPROOT/stub-row-args.log
mkdir -p "$TMPROOT/bin"

cat >"$STUB" <<'EOS'
#!/bin/bash
# device-ctl 的离线桩：argv 落 $STUB_LOG，按 STUB_* 作答；任何情况下都不连设备
printf '%s\n' "$*" >>"${STUB_LOG:-/dev/null}"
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
DEF_WPCTL='Audio
 ├─ Devices:
 │      50. 内置音频                        [alsa]
 ├─ Sinks:
 │  *   51. 内置音频 Speaker playback       [vol: 0.42]
 ├─ Sources:
 │  *   52. 内置音频 Internal analog microphone [vol: 1.00]
 └─ Streams:'
DEF_A11Y='4|phosh|button|关闭|点击|0,0,26,26
8|phosh|button|菜单|点击|0,0,1,1
12|phosh|toggle button|开关|点击|0,0,1,1
16|phosh|button|亮度设置|点击|0,0,1,1
20|phosh|button|声音设置|点击|0,0,1,1
24|gnome-control-center|list item|声音||'
case "$sub" in
wait-ssh)
	if [ "${STUB_SSH_RC:-0}" = 0 ]; then
		echo 'ssh up（0s，root@stub）'
		exit 0
	fi
	echo "device-ctl: 20s 内 SSH 未通（stub）" >&2
	exit "${STUB_SSH_RC}"
	;;
ssh)
	case "$remote" in
	*"ps -eo comm"*)
		# 桩按真机口径：一行一个 comm（分开计数才有意义），OSK 用内核截断后的 15 字符名
		printf '%s\n' "${STUB_PROCLIST:-phoc phosh phosh-osk-stevi}" | tr -s ' ' '\n'
		exit 0
		;;
	*"systemctl --failed"*) echo "${STUB_FAILED:-0}"; exit 0 ;;
	*wpctl*)
		if [ "${STUB_WPCTL_NOPIPE:-0}" = 1 ]; then
			echo 'Could not connect to PipeWire'
			exit 0
		fi
		printf '%s\n' "${STUB_WPCTL:-$DEF_WPCTL}"
		exit 0
		;;
	*)
		echo "stub: 未预期远端命令：$remote" >&2
		exit 1
		;;
	esac
	;;
windows) printf '%s\n' "${STUB_WINDOWS-org.gnome.Settings: 设置}"; exit "${STUB_WINDOWS_RC:-0}" ;;
grab)
	f=${args[0]:-/tmp/stub-grab.png}
	if [ -n "${STUB_PNG_SRC:-}" ]; then
		cp "$STUB_PNG_SRC" "$f"
	else
		head -c "${STUB_PNG_BYTES:-50000}" /dev/zero >"$f"
	fi
	echo "grabbed: $f ($(wc -c <"$f") bytes)"
	exit 0
	;;
assert-color)
	# rc 取 STUB_COLOR_SEQ 的第 n 段（"1,0" = 第 1 次失败、第 2 次成功，用于顶栏两态分支），
	# 否则一律用 STUB_COLOR_RC
	crc=${STUB_COLOR_RC:-0}
	if [ -n "${STUB_COLOR_SEQ:-}" ]; then
		n=$(cat "${STUB_COLOR_SEQ_FILE:-/dev/null}" 2>/dev/null || echo 0)
		echo $((n + 1)) >"${STUB_COLOR_SEQ_FILE:-/dev/null}"
		crc=$(printf '%s' "$STUB_COLOR_SEQ" | cut -d, -f$((n + 1)))
		[ -n "$crc" ] || crc=1
	fi
	echo "pixel (${args[0]:-0},${args[1]:-0}) = (6,73,93); want (6,73,93); tol 16; |Δ| = (0,0,0)"
	[ "$crc" = 0 ] || echo 'device-ctl: 颜色断言失败（stub）' >&2
	exit "$crc"
	;;
a11y-dump)
	printf '%s\n' "${STUB_A11Y:-$DEF_A11Y}"
	exit "${STUB_A11Y_RC:-0}"
	;;
lock-state)
	printf 'state=%s\nraw: LockedHint=no\n' "${STUB_LOCK_STATE:-no}"
	exit "${STUB_LOCK_RC:-0}"
	;;
*)
	echo "stub: 未知子命令 '$sub'" >&2
	exit 2
	;;
esac
EOS
chmod +x "$STUB"

cat >"$STUB_ROW" <<'EOS'
#!/bin/bash
# gtk4-row-probe.sh 的离线桩：只答 page_switch 与 rc
printf '%s\n' "$*" >>"${STUB_ROW_LOG:-/dev/null}"
echo "page_switch=${STUB_ROW_PAGE:-ok}"
exit "${STUB_ROW_RC:-0}"
EOS
chmod +x "$STUB_ROW"

export DEVICE_CTL=$STUB
export GTK4_ROW_PROBE=$STUB_ROW
export STUB_LOG STUB_ROW_LOG STUB_COLOR_SEQ_FILE=$TMPROOT/color-seq
export DEVICE_REGRESSION_OUT=$TMPROOT/out

# 帧方向夹具（只测「从 PNG IHDR 读宽高」这条解析，**不是合法 PNG**：
# 头八字节 + IHDR 是真的（宽/高由下面参数定），后面用零填到 60000 B 过 screenshot 的字节门）。
# 竖屏 1904x3042 = 设备本轮实际帧尺寸；横屏 3040x1902 = 旧标定口径（反向证据用）。
make_ihdr_fixture() { # make_ihdr_fixture <out> <W> <H>
	python3 - "$1" "$2" "$3" <<'PY'
import struct, sys, zlib
out, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
chunk = struct.pack(">I", len(ihdr)) + b"IHDR" + ihdr + struct.pack(">I", zlib.crc32(b"IHDR" + ihdr) & 0xFFFFFFFF)
data = b"\x89PNG\r\n\x1a\n" + chunk
with open(out, "wb") as f:
    f.write(data + b"\x00" * max(0, 60000 - len(data)))
PY
}
make_ihdr_fixture "$TMPROOT/portrait.png" 1904 3042
make_ihdr_fixture "$TMPROOT/landscape.png" 3040 1902

PASS=0
TOTAL=0
OUT=""
RC=0

ok() {
	TOTAL=$((TOTAL + 1))
	PASS=$((PASS + 1))
	echo "[selftest] $1 PASS"
}
bad() {
	TOTAL=$((TOTAL + 1))
	echo "[selftest] $1 FAIL ($2)"
	if [ -n "$OUT" ]; then printf '%s\n' "$OUT" | sed 's/^/           | /'; fi
}
check_rc() { if [ "$RC" = "$2" ]; then ok "$1 (rc=$RC)"; else bad "$1" "rc=$RC want=$2"; fi; }
check_has() { if printf '%s\n' "$OUT" | grep -qF -- "$2"; then ok "$1"; else bad "$1" "输出缺 '$2'"; fi; }
check_rows() { # check_rows <label> <status> <want count>
	local n
	n=$(printf '%s\n' "$OUT" | grep -c -- "^\[$2\]" || true)
	if [ "$n" = "$3" ]; then ok "$1 (${n}x[$2])"; else bad "$1" "${n}x[$2] want $3"; fi
}

run_case() { # run_case [args...] —— 跑真脚本本体（env 已指向桩）
	: >"$STUB_LOG"
	: >"$STUB_ROW_LOG"
	rm -f "$STUB_COLOR_SEQ_FILE"
	OUT=$(bash "$MAIN" "$@" 2>&1)
	RC=$?
}

reset_stub_env() {
	unset STUB_SSH_RC STUB_PROCLIST STUB_FAILED STUB_WPCTL STUB_WPCTL_NOPIPE STUB_WINDOWS \
		STUB_WINDOWS_RC STUB_PNG_BYTES STUB_PNG_SRC STUB_COLOR_RC STUB_A11Y STUB_A11Y_RC STUB_LOCK_STATE \
		STUB_LOCK_RC STUB_ROW_RC STUB_ROW_PAGE STUB_COLOR_SEQ 2>/dev/null
	return 0
}

# ① 全 PASS ⇒ rc=0，9 项全 PASS
reset_stub_env
run_case --quick
check_rc "all-pass" 0
check_rows "all-pass" PASS 9
check_has "all-pass summary" "== 9 PASS / 0 FAIL / 1 SKIP =="
check_has "all-pass screenshot 只说「出帧」" "只证出帧，不证「桌面正常」"
check_has "all-pass session 计数" "phoc=1 phosh=1 phosh-osk-stevia=1"
check_has "all-pass audio" "Sink 含 Speaker"
check_has "all-pass ui-row 未跑也占一行" "[SKIP] ui-row"

# ② 每项一个日志文件 + 截图落盘
latest=$(ls -1d "$DEVICE_REGRESSION_OUT"/*/ 2>/dev/null | tail -1)
missing=""
for f in ssh session failed-units windows screenshot topbar-color a11y audio lock-state; do
	[ -s "${latest}$f.log" ] || missing+="$f.log "
done
[ -s "${latest}grab.png" ] || missing+="grab.png "
if [ -z "$missing" ]; then ok "logs-per-check"; else bad "logs-per-check" "缺 $missing"; fi

# ③ SKIP 不影响退码：windows 空 + wpctl 连不上 + lock-state unknown ⇒ rc=0
reset_stub_env
STUB_WINDOWS="" STUB_WPCTL_NOPIPE=1 STUB_LOCK_STATE=unknown run_case --quick
check_rc "skip-not-fail" 0
check_rows "skip-not-fail" SKIP 4
check_has "skip-not-fail summary" "== 6 PASS / 0 FAIL / 4 SKIP =="
check_has "skip-not-fail windows 理由" "空输出既不能证明"

# ④ 一项 FAIL ⇒ rc=1，且其余项仍跑（FAIL 落第 3 项，断言第 9 项也跑过）
reset_stub_env
STUB_FAILED=2 run_case --quick
check_rc "one-fail" 1
check_rows "one-fail" FAIL 1
check_has "one-fail summary" "== 8 PASS / 1 FAIL / 1 SKIP =="
check_has "one-fail 后续仍跑" "[PASS] lock-state"
if grep -q 'lock-state' "$STUB_LOG"; then ok "one-fail 后续真的调了设备"; else bad "one-fail 后续真的调了设备" "桩日志无 lock-state"; fi

# ⑤ 其它判据的 FAIL 通道：颜色错值（阴性对照的离线版）、a11y 动作不足、a11y bus rc 透传
reset_stub_env
STUB_COLOR_RC=1 run_case --quick
check_rc "color-fail" 1
check_has "color-fail" "[FAIL] topbar-color"
reset_stub_env
STUB_COLOR_SEQ=1,0 run_case --quick
check_rc "topbar-alt-state" 0
check_has "topbar-alt-state" "有窗口态"
# ★ 帧方向自适应（2026-12-03 加）：竖屏帧 ⇒ 坐标改成 (W/2,20)，不能再写死横屏 2400
reset_stub_env
STUB_PNG_SRC=$TMPROOT/portrait.png run_case --quick
check_rc "topbar-portrait" 0
check_has "topbar-portrait" "[PASS] topbar-color"
if grep -q '^assert-color 952 20 ' "$STUB_LOG"; then ok "topbar-portrait 用竖屏坐标 (952,20)"; else bad "topbar-portrait 用竖屏坐标 (952,20)" "桩日志无 'assert-color 952 20'（见 $STUB_LOG）"; fi
check_has "topbar-portrait 方向写进 detail" "竖屏 1904x3042"
# 反向证据：同一夹具改成横屏（交换 IHDR 宽高）⇒ 回到旧坐标 2400 20
reset_stub_env
STUB_PNG_SRC=$TMPROOT/landscape.png run_case --quick
if grep -q '^assert-color 2400 20 ' "$STUB_LOG"; then ok "topbar-landscape 仍用 (2400,20)"; else bad "topbar-landscape 仍用 (2400,20)" "桩日志无 'assert-color 2400 20'（见 $STUB_LOG）"; fi
reset_stub_env
STUB_A11Y="24|gnome-control-center|list item|声音||" run_case --quick
check_rc "a11y-fail" 1
check_has "a11y-fail" "[FAIL] a11y"
reset_stub_env
STUB_A11Y_RC=5 run_case --quick
check_rc "a11y-bus-rc-passthrough" 1
check_has "a11y-bus-rc-passthrough" "a11y-dump rc=5"

# ⑥ 设备不可达 ⇒ rc=3，且不跑后续（第 1 项 FAIL ⇒ 停）
reset_stub_env
STUB_SSH_RC=255 run_case --quick
check_rc "unreachable" 3
check_has "unreachable summary" "== 0 PASS / 1 FAIL / 8 SKIP =="
check_has "unreachable 后续标 SKIP" "未跑（设备不可达"
if grep -q 'ps -eo comm' "$STUB_LOG"; then
	bad "unreachable 不跑后续" "桩日志里出现了 ps -eo comm"
else
	ok "unreachable 不跑后续"
fi

# ⑦ 用法错 ⇒ rc=2
reset_stub_env
run_case --no-such-flag
check_rc "usage-error" 2
check_has "usage-error" "未知参数"

# ⑧ --json：可解析、rc 字段与条数对齐
reset_stub_env
run_case --quick --json
check_rc "json" 0
if printf '%s' "$OUT" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["rc"] == 0, d["rc"]
assert d["ok"] is True
assert len(d["checks"]) == 10, len(d["checks"])
assert {c["status"] for c in d["checks"]} == {"PASS", "SKIP"}, d["checks"]
assert d["summary"] == {"pass": 9, "fail": 0, "skip": 1}, d["summary"]
' 2>"$TMPROOT/json.err"; then
	ok "json 结构"
else
	bad "json 结构" "$(head -2 "$TMPROOT/json.err" | tr '\n' ' ')"
fi

# ⑨ --ui：加第 10 项（桩版行探针）
reset_stub_env
run_case --quick --ui
check_rc "ui-row-pass" 0
check_rows "ui-row-pass" PASS 10
check_has "ui-row-pass" "[PASS] ui-row"
if grep -q -- '--row 蓝牙' "$STUB_ROW_LOG"; then ok "ui-row 传默认行名"; else bad "ui-row 传默认行名" "桩未收到 --row 蓝牙"; fi
reset_stub_env
STUB_ROW_RC=1 run_case --ui
check_rc "ui-row-fail" 1
check_has "ui-row-fail" "[FAIL] ui-row"

# ⑩ --dry-run：不连设备、不建日志目录
reset_stub_env
rm -rf "$DEVICE_REGRESSION_OUT"
run_case --dry-run
check_rc "dry-run" 0
check_has "dry-run 列出 topbar-color" "[dry-run] topbar-color"
check_has "dry-run 计划条数" "== dry-run：9 项将执行"
if [ -e "$DEVICE_REGRESSION_OUT" ]; then bad "dry-run 不建日志目录" "创建了 $DEVICE_REGRESSION_OUT"; else ok "dry-run 不建日志目录"; fi
if [ -s "$STUB_LOG" ]; then bad "dry-run 不碰设备" "桩被调用了：$(tr '\n' ' ' <"$STUB_LOG")"; else ok "dry-run 不碰设备"; fi

echo "== device-regression selftest $PASS/$TOTAL PASS =="
[ "$PASS" = "$TOTAL" ]
