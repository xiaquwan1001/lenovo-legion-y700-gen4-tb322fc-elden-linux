#!/bin/bash
# gesture-apk-flows-selftest.sh — phosh/ux/scripts/gesture-apk-flows.sh 的离线自检（绝不连设备）
#
# 三层（全部离线：device-ctl 与 apk_install.py 都换成桩，桩把 argv 落盘）：
#   A) 判据层：把生产脚本里的**判据函数**抽出来 source，直接喂夹具
#      （windows_has / fullscreen_state / pkgs_has / pkg_count / residue_ok / 几何与方向映射）
#      —— 每条都给正例 + 反例；反例不红 = 该判据没有判别力 = FAIL。
#   B) 流程层：dry-run 不建日志目录也不调桩；PASS 路 + 五条**必须判红**的路
#      （手势没生效 / install rc=0 但包列表不变 / 卸不掉 = BLOCKED / 残留非 0 / 超尺寸包）；
#      前置缺失一律 SKIP 不许 PASS，且不许注射手势（不盲注）。
#   C) 变异测试 G-MUT（6 条）：把生产脚本里的判据逐条改坏（只改临时副本），
#      同一份夹具必须变红；改坏仍判绿 ⇒ 该用例 FAIL = 那条判据是摆设。
#
# 用法：bash phosh/ux/scripts/gesture-apk-flows-selftest.sh [-v]     退出码 0 = 全过 / 1 = 有 FAIL
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
MAIN=${GESTURE_APK_FLOWS_MAIN:-$HERE/gesture-apk-flows.sh}
REAL_APK_TOOL=${APK_INSTALL_TOOL:-$HERE/../../../device/scripts/tools/apk-install/apk_install.py}
[ -f "$MAIN" ] || { echo "gesture-apk-flows-selftest: 缺 $MAIN" >&2; exit 2; }
[ -f "$REAL_APK_TOOL" ] || { echo "gesture-apk-flows-selftest: 缺 $REAL_APK_TOOL" >&2; exit 2; }

VERBOSE=""
CASE_N=0
OUT=""
VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1
TMP=$(mktemp -d /tmp/gesture-apk-flows-selftest.XXXXXX)
trap '[ "${KEEP_TMP:-}" = 1 ] || rm -rf "${TMP:-}"' EXIT

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); printf '[selftest] %s PASS%s\n' "$1" "${2:+ $2}"; }
no() { FAIL=$((FAIL + 1)); printf '[selftest] %s FAIL%s\n' "$1" "${2:+ $2}"; }
check() { # check <id> <期望 rc> <实际 rc> [备注]
	if [ "$2" = "$3" ]; then ok "$1" "(rc=$3${4:+ $4})"; else no "$1" "(rc=$3 want=$2${4:+ $4})"; fi
}
contains() { # contains <id> <文件> <ERE> [备注]
	if grep -qE "$3" "$2"; then ok "$1"; else no "$1" "(缺 /$3/${4:+ $4})"; fi
}
not_contains() { # not_contains <id> <文件> <ERE> [备注]
	if grep -qE "$3" "$2"; then no "$1" "(出现了 /$3/${4:+ $4})"; else ok "$1"; fi
}

# --------------------------------------------------------------------------- 夹具输入（export 给变异探针的子 shell）
export W_BASE='org.gnome.Settings: 设置
foot: gaf-20261201-090000-4242'
export P1='package:com.elden.roundtrip
package:com.android.stub'
export P2='package:com.android.stub'
export P_PKG_NOISE='package:a
package:b
noise line'

# extract-fn.sh：<函数名> <文件> —— 只取函数体（自测与变异驱动共用同一种抽取口径）
EXTRACT_FN=$TMP/extract-fn.sh
cat >"$EXTRACT_FN" <<'EXF'
#!/bin/bash
awk -v fn="$1" '
index($0, fn "() {") == 1 { inn=1 }
inn { print }
inn && /^}$/ { exit }
' "$2"
EXF
chmod +x "$EXTRACT_FN"

# --------------------------------------------------------------------------- A) 判据层
extract_fn() { "$EXTRACT_FN" "$1" "$2"; }

FNS=$TMP/fns.sh
: >"$FNS"
for f in windows_has fullscreen_state fs_ipc_absent_reason pkgs_has pkg_count residue_ok edge_geom visual_left_edge visual_right_edge scale_factor swipe_probe_verdict swipe_config_plan test_lisgd_verdict; do
	extract_fn "$f" "$MAIN" >>"$FNS"
	printf '\n' >>"$FNS"
done
EDGE_X=8
EDGE_Y=1520
SWIPE_IN=400
GEOM=1904x3040        # edge_geom 现在按 transform 选物理边，需要面板几何
export EDGE_X EDGE_Y SWIPE_IN GEOM
# shellcheck source=/dev/null
. "$FNS"
if [ "$(type -t windows_has)" != function ] || [ "$(type -t residue_ok)" != function ]; then
	echo "gesture-apk-flows-selftest: 判据函数抽取失败（$FNS）——生产脚本的函数定义形态变了？" >&2
	exit 2
fi
ok A0-extract "(12 个判据/计划函数)"

windows_has "$W_BASE" 'gaf-20261201-090000-4242'
check A1a 0 "$?" '靶子命中'
windows_has "$W_BASE" 'gaf-NOPE'
check A1b 1 "$?"
windows_has '' 'gaf-x'
check A1c 1 "$?" '空列表不能证明在'
windows_has "$W_BASE" ''
check A1d 1 "$?" '空 id 不接受'
windows_has 'mpv: hw_1080p60_hevc10.mp4' 'gaf-20261201-090000-4242'
check A1e 1 "$?" '用户窗口不算靶子'

check A2a 0 "$([ "$(fullscreen_state 'foot: gaf-1 (fullscreen)' gaf-1)" = yes ] && echo 0 || echo 1)"
check A2b 0 "$([ "$(fullscreen_state 'foot: gaf-1 (activated)' gaf-1)" = no ] && echo 0 || echo 1)"
check A2c 0 "$([ "$(fullscreen_state '' gaf-1)" = absent ] && echo 0 || echo 1)" '读不到 = absent（不能当 no）'
check A2d 0 "$([ "$(fullscreen_state 'foot: gaf-1 (fullscreen)' gaf-2)" = absent ] && echo 0 || echo 1)" '别的窗口的全屏态不算'
check A2e 0 "$([ "$(fullscreen_state 'mpv: fullscreen-test.mp4 (activated)' mpv)" = no ] && echo 0 || echo 1)" '标题里的 fullscreen 不算 states'
check A2f 0 "$([ "$(fullscreen_state 'mpv: x (activated, fullscreen)' mpv)" = yes ] && echo 0 || echo 1)" 'fullscreen 在末尾也要认出（&& 后落空的 fall-through 走形）'
check A2g 0 "$([ "$(fullscreen_state 'mpv: my (fullscreen) video (activated)' mpv)" = no ] && echo 0 || echo 1)" '标题括号里的 fullscreen 不算 states（贪婪取最后一对）'
check A2h 0 "$([ "$(fullscreen_state 'mpv: hw_1080p60_hevc10.mp4 (activated, fullscreen)' mpv)" = yes ] && echo 0 || echo 1)" '文件名带括号不截掉状态段'
check A2i 0 "$([ "$(fullscreen_state 'fullscreen, activated' gaf-1)" = yes ] && echo 0 || echo 1)" '裸状态行（无括号）按整词比对'
check A2j 0 "$([ "$(fullscreen_state 'mpv: fullscreen' mpv)" = absent ] && echo 0 || echo 1)" '裸标题不是裸状态行 ⇒ absent（宁可判不出，不猜全屏）'
check A2k 0 "$([ "$(fullscreen_state 'foot: gaf-1 (floating, activated)' gaf-1)" = no ] && echo 0 || echo 1)"
# IPC 应答（主来源）：只认布尔 data；error/非布尔/缺 data ⇒ absent（绝不猜）
check A2l 0 "$([ "$(fullscreen_state '{"data": true, "error": "success"}' gaf-1)" = yes ] && echo 0 || echo 1)" 'IPC data=true ⇒ 全屏'
check A2m 0 "$([ "$(fullscreen_state '{"data": false, "error": "success"}' gaf-1)" = no ] && echo 0 || echo 1)" 'IPC data=false ⇒ 非全屏'
check A2n 0 "$([ "$(fullscreen_state '{"data": null, "error": "property unavailable"}' gaf-1)" = absent ] && echo 0 || echo 1)" 'IPC error ⇒ absent'
check A2o 0 "$([ "$(fullscreen_state '{"data": "true", "error": "success"}' gaf-1)" = absent ] && echo 0 || echo 1)" 'IPC data 非布尔 ⇒ absent'
check A2p 0 "$([ "$(fullscreen_state '{"error": "success"}' gaf-1)" = absent ] && echo 0 || echo 1)" 'IPC 缺 data ⇒ absent'
# IPC 读不出时的 SKIP 理由（必须逐字点名缺什么）
check A2q 0 "$(case "$(fs_ipc_absent_reason noipc 'socket=/tmp/x/ipc.sock rc=4 应答=<空>')" in *'靶子不支持 mpv IPC'*) echo 0 ;; *) echo 1 ;; esac)" 'noipc 理由点名「靶子不支持 mpv IPC」'
check A2r 0 "$(case "$(fs_ipc_absent_reason timeout 'socket=/tmp/x/ipc.sock')" in *'无应答'*) echo 0 ;; *) echo 1 ;; esac)" 'timeout 理由点名无应答'
check A2s 0 "$([ -z "$(fs_ipc_absent_reason ok '')" ] && echo 0 || echo 1)" 'ok 状态不给 IPC 理由'

pkgs_has "$P1" com.elden.roundtrip
check A3a 0 "$?"
pkgs_has "$P1" com.elden.roundtrip2
check A3b 1 "$?"
pkgs_has 'package:com.elden.roundtrip.extra' com.elden.roundtrip
check A3c 1 "$?" '整行比对，不是子串'
pkgs_has '' com.x
check A3d 1 "$?"
pkgs_has "$P1" ''
check A3e 1 "$?"

check A4a 0 "$([ "$(pkg_count "$P_PKG_NOISE")" = 2 ] && echo 0 || echo 1)" 'adb 噪声不计'
check A4b 0 "$([ "$(pkg_count '')" = 0 ] && echo 0 || echo 1)"

residue_ok com.elden.roundtrip "$P2" 'system' 138 138
check A5a 0 "$?" '干净态（三方列表已无该包、包数回到基线）'
residue_ok com.elden.roundtrip "$P2" 'system' 138 139
check A5b 1 "$?" '包数没回原位 ⇒ 残留'
residue_ok com.elden.roundtrip 'package:com.elden.roundtrip' 'system' 138 138
check A5c 1 "$?" '三方列表仍有 ⇒ 残留'
residue_ok com.elden.roundtrip "$P2" 'com.elden.roundtrip' 138 138
check A5d 1 "$?" '/data/data 仍有 ⇒ 残留'
residue_ok '' "$P2" 'system' 138 138
check A5e 1 "$?" '空包名不接受'

# A2z：整套 fullscreen_state 真值表（38 条，独立文件 phosh/ux/scripts/gesture-apk-flows-fs-cases.sh）
# 单独成文件的原因：真值表只有一份，评审时可以直接喂别的实现比对判定差异。
FS_CASES=$HERE/gesture-apk-flows-fs-cases.sh
if [ -f "$FS_CASES" ]; then
	run_out=$(bash "$FS_CASES" "$MAIN" 2>&1)
	check A2z-fs-cases 0 "$?" "$(printf '%s' "$run_out" | tail -1)"
else
	no A2z-fs-cases "缺 $FS_CASES"
fi

# transform=90 ⇒ 视觉左缘 = 物理 B ⇒ 沿底部竖直向内（y 减小）：(cx, H-8) → (cx, H-8-in)
check A6a 0 "$([ "$(edge_geom 90)" = '952 3032 952 2632' ] && echo 0 || echo 1)" "edge=$(edge_geom 90)"
edge_geom 47
check A6b 1 "$?" '非法 transform 被拒'
check A6c 0 "$([ "$(visual_left_edge 90)" = B ] && echo 0 || echo 1)" 'transform=90 ⇒ 物理 B（D13 口径）'
check A6d 0 "$([ "$(visual_left_edge 0)" = L ] && echo 0 || echo 1)" 'normal ⇒ 物理 L'
check A6e 0 "$([ "$(visual_left_edge 270)" = T ] && echo 0 || echo 1)" 'transform=270 ⇒ 物理 T'
check A6f 0 "$([ "$(visual_left_edge 180)" = R ] && echo 0 || echo 1)" 'transform=180 ⇒ 物理 R'
check A6g 0 "$([ "$(scale_factor 3.000000)" = 3 ] && echo 0 || echo 1)"
scale_factor 'yes'
check A6h 1 "$?"

# --- A7：back-swipe-config 的判定与计划（T36c 配置层）---
check A7a 0 "$([ "$(visual_right_edge 90)" = T ] && echo 0 || echo 1)" 'transform=90 ⇒ 视觉右缘 = 物理 T'
check A7b 0 "$([ "$(visual_right_edge 0)" = R ] && echo 0 || echo 1)" 'normal ⇒ 物理 R'
check A7c 0 "$([ "$(visual_right_edge 270)" = B ] && echo 0 || echo 1)" 'transform=270 ⇒ 设备那条边恰好是右缘'

swipe_probe_verdict 1 0 1 0
check A7d 0 "$?" '正控：L 触发一次、R 静默'
swipe_probe_verdict 0 0 0 0
check A7e 0 "$?" '阴性对照：两侧都静默'
swipe_probe_verdict 0 1 0 1
check A7f 0 "$?" '反向：只有 R 触发（270 阴性对照的强判别）'
swipe_probe_verdict 1 0 0 0
check A7g 1 "$?" '该触发却没触发 ⇒ 红'
swipe_probe_verdict 1 0 1 2
check A7h 1 "$?" '不该触发的一侧触发了 ⇒ 红'
swipe_probe_verdict 0 0 1 0
check A7i 1 "$?" '期望静默却触发 ⇒ 红'
swipe_probe_verdict 0 1 0 0
check A7j 1 "$?" '期望 R 触发却没有 ⇒ 红'
swipe_probe_verdict '' 0 0 0
check A7k 1 "$?" '空串（读不到 PROBE 行）不许当 PASS'
swipe_probe_verdict 1 x 1 0
check A7l 1 "$?" '非数字参数被拒'

# 计划：设备 transform=90（视觉左缘=物理 B）为基准
PLAN_0=$(swipe_config_plan 90 0)
check A8a 0 "$([ "$(printf '%s\n' "$PLAN_0" | wc -l)" = 2 ] && echo 0 || echo 1)" 'tr=0：阴性对照 + 正控两 phase'
check A8b 0 "$([ "$(printf '%s\n' "$PLAN_0" | sed -n '1p' | awk '{print $5, $6}')" = '0 0' ] && echo 0 || echo 1)" 'tr=0 阴性对照期望两侧静默（B 既非左缘也非右缘）'
check A8c 0 "$([ "$(printf '%s\n' "$PLAN_0" | sed -n '2p' | awk '{print $1, $2, $3, $4}')" = '8 1520 408 1520' ] && echo 0 || echo 1)" 'tr=0 正控沿物理 L 向内'
check A8d 0 "$([ "$(swipe_config_plan 90 90 | wc -l)" = 1 ] && echo 0 || echo 1)" 'test=device transform 时只留正控（边重合，不重复跑）'
check A8e 0 "$([ "$(swipe_config_plan 90 270 | sed -n '1p' | awk '{print $5, $6}')" = '0 1' ] && echo 0 || echo 1)" 'tr=270 阴性对照期望 R 反向触发'
check A8f 0 "$([ "$(swipe_config_plan 90 270 | sed -n '2p' | awk '{print $1, $2}')" = '952 8' ] && echo 0 || echo 1)" 'tr=270 正控沿物理 T 向内'
swipe_config_plan 90 47
check A8g 1 "$?" '非法 transform 被拒'

# --- A9：route ① 的回执行判定（test_lisgd_verdict）---
# 两个字段都必须逐值 = ok：lisgd=ok（它真绑上了本次节点）且 cleanup=ok（已彻底退出）。
# 缺任一条都不许当「手势没生效」/「手势生效」的结论（否则 route ① 变成自证）。
check A9a 0 "$(test_lisgd_verdict 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=ok bak=/l,/r geom=952,3032,952,2632' && echo 0 || echo 1)" '两个字段都 ok ⇒ 回执可信'
check A9b 1 "$(test_lisgd_verdict 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=failed bak=/l,/r geom=1,2,3,4' && echo 0 || echo 1)" '进程组没收干净 ⇒ 不可信'
check A9c 1 "$(test_lisgd_verdict 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=fail cleanup=ok bak=/l,/r geom=1,2,3,4' && echo 0 || echo 1)" '测试 lisgd 没起来 ⇒ 不可信'
check A9d 1 "$(test_lisgd_verdict 'TEST-LISGD tr=90 node=none lisgd=skip cleanup=ok bak=/l,/r geom=1,2,3,4' && echo 0 || echo 1)" '节点没出现（lisgd=skip）⇒ 不可信'
check A9e 1 "$(test_lisgd_verdict '' && echo 0 || echo 1)" '空串（读不到 TEST-LISGD 行）不许当可信'
check A9f 1 "$(test_lisgd_verdict 'TEST-LISGD tr=90 lisgd=ok' && echo 0 || echo 1)" '缺 cleanup 字段 ⇒ 不可信'
check A9g 0 "$(test_lisgd_verdict 'noise line
TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=ok geom=1,2,3,4' >/dev/null; test_lisgd_verdict 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=ok geom=1,2,3,4' && echo 0 || echo 1)" '字段序变化（按 key 取）不影响判定'

# --------------------------------------------------------------------------- 桩
mkdir -p "$TMP/bin" "$TMP/fixture"
export STUB_LOG=$TMP/stub-args.log
: >"$STUB_LOG"
export STATE_FILE=$TMP/state STUB_PKG=com.elden.roundtrip
echo absent >"$STATE_FILE"

# 无状态 device-ctl 桩
cat >"$TMP/bin/device-ctl" <<'EOS'
#!/bin/bash
printf '%s\n' "$*" >>"${STUB_LOG:-/dev/null}"
sub=""
for a in "$@"; do
	case "$a" in
	--dry-run | --yes) ;;
	*) [ -n "$sub" ] || sub=$a ;;
	esac
done
case "$sub" in
wait-ssh)
	[ "${STUB_SSH_RC:-0}" = 0 ] || exit 3
	echo "ssh up（0s，root@stub）"
	exit 0 ;;
windows)
	[ -n "${STUB_WINDOWS:-}" ] || exit 1
	printf '%s\n' "$STUB_WINDOWS"
	exit 0 ;;
lock-state)
	printf '%s\n' "${STUB_LOCKSTATE:-state=no（stub）}"
	exit 0 ;;
unlock)
	echo "unlocked（1s）"
	exit 0 ;;
grab)
	out=""
	for a in "$@"; do case "$a" in /*) out=$a ;; esac; done
	[ -n "$out" ] && mkdir -p "$(dirname "$out")" && head -c "${STUB_GRAB_BYTES:-30000}" /dev/zero >"$out"
	echo "grabbed: ${out:-?} (${STUB_GRAB_BYTES:-30000} bytes)"
	exit 0 ;;
ssh)
	body=${*: -1}
	case "$body" in
	*"grep -cx mpv"*) printf '%s\n' "${STUB_MPV_COUNT:-0}"; exit 0 ;;
	*"ps -eo comm"*) printf 'phoc\nphosh\nphosh-osk-stevi\n'; exit 0 ;;
	*wlr-randr*) printf 'transform=%s scale=%s enabled=yes\n' "${STUB_TRANSFORM:-90}" "${STUB_SCALE:-3.000000}"; exit 0 ;;
	*"test -x "*) printf '%s\n' "${STUB_MPV_PRESENT:-no}"; exit 0 ;;
	*hold-swipe*) printf 'stub hold-swipe\n' >&2; exit 0 ;;
	*mkdir*) printf '4242\n'; exit 0 ;;
	*) exit 0 ;;
	esac ;;
*) exit 0 ;;
esac
EOS
chmod +x "$TMP/bin/device-ctl"

# 状态机 device-ctl 桩（apk 项）：pm 读状态文件；adb uninstall 改状态
cat >"$TMP/bin/device-ctl-state" <<'EOS'
#!/bin/bash
printf '%s\n' "$*" >>"${STUB_LOG:-/dev/null}"
sub=""
for a in "$@"; do case "$a" in --dry-run | --yes) ;; *) [ -n "$sub" ] || sub=$a ;; esac; done
ST=${STATE_FILE:?STATE_FILE 未设}
[ -f "$ST" ] || echo absent >"$ST"
case "$sub" in
wait-ssh)
	echo "ssh up"
	exit 0 ;;
ssh)
	body=${*: -1}
	case "$body" in
	# 顺序敏感：更具体的分支（-3 / /data/data / adb uninstall）排在前
	*"pm list packages -3")
		if [ "$(cat "$ST")" = installed ]; then echo "package:${STUB_PKG:-com.elden.roundtrip}"
		else echo package:com.android.stub; fi
		exit 0 ;;
	*"pm list packages")
		i=0
		while [ "$i" -lt "${STUB_PKG_BASE:-138}" ]; do echo "package:com.stub.p$i"; i=$((i + 1)); done
		[ "$(cat "$ST")" = installed ] && echo "package:${STUB_PKG:-com.elden.roundtrip}"
		exit 0 ;;
	*"ls /data/data"*)
		echo system
		[ "${DATA_HAS_PKG:-0}" = 1 ] && echo "${STUB_PKG:-com.elden.roundtrip}"
		exit 0 ;;
	*"adb uninstall"*)
		[ "${BLOCK_UNINSTALL:-0}" = 1 ] || echo absent >"$ST"
		exit 0 ;;
	*) exit 0 ;;
	esac ;;
*) exit 0 ;;
esac
EOS
chmod +x "$TMP/bin/device-ctl-state"

# 窗口/全屏 device-ctl 桩（两条手势项）：**有状态** —— 第 ① 次 windows = pre（含靶子），
# 注射手势之后的第 ② 次 = post。post 的行为由 WIN_MODE 决定：
#   post  = 靶子消失（= 返回生效）        stuck = 靶子仍在（= 手势没生效）
# WIN_SEEN 文件存在与否区分「注射前/后」：第一次调用只落标记并回 pre，之后回 WIN_MODE。
# 行形状 = `app_id: 标题 (states…)`（本机 wlrctl v0.2.2 唯一可用的全屏面），
# states 由 WIN_STATES_PRE / WIN_STATES_POST 控制。
cat >"$TMP/bin/device-ctl-win" <<'EOS'
#!/bin/bash
printf '%s\n' "$*" >>"${STUB_LOG:-/dev/null}"
sub=""
for a in "$@"; do case "$a" in --dry-run | --yes) ;; *) [ -n "$sub" ] || sub=$a ;; esac; done
case "$sub" in
wait-ssh)
	echo "ssh up"
	exit 0 ;;
lock-state)
	echo "state=no（stub）"
	exit 0 ;;
windows)
	# 相位机（脚本会问多次 windows：前置探测 → 注射前 → 注射后）：
	#   第 1 次 = 前置探测（答「靶子在」，让前置过）
	#   第 2 次 = 注射前 pre（答「靶子在」+ 基线 states）
	#   第 3 次起 = 注射后，按 WIN_MODE 答（post=靶子消失 / stuck=仍在）
	n=0
	if [ -n "${WIN_SEEN:-}" ]; then
		[ -f "$WIN_SEEN" ] && n=$(cat "$WIN_SEEN" 2>/dev/null || echo 0)
		n=$((n + 1))
		printf '%s' "$n" >"$WIN_SEEN"
	fi
	if [ "$n" -ge 3 ]; then
		case "${WIN_MODE:-post}" in
		stuck) printf 'foot: %s (%s)\n' "${STUB_TARGET_LINE:-gaf-NOTFOUND}" "${WIN_STATES_POST:-activated}" ;;
		*) printf 'org.gnome.Settings: \xe8\xae\xbe\xe7\xbd\xae (activated)\n' ;;
		esac
	else
		printf 'foot: %s (%s)\n' "${STUB_TARGET_LINE:-gaf-NOTFOUND}" "${WIN_STATES_PRE:-activated}"
	fi
	exit 0 ;;
grab)
	out=""
	for a in "$@"; do case "$a" in /*) out=$a ;; esac; done
	[ -n "$out" ] && mkdir -p "$(dirname "$out")" && head -c "${STUB_GRAB_BYTES:-30000}" /dev/zero >"$out"
	echo "grabbed: ${out:-?} (${STUB_GRAB_BYTES:-30000} bytes)"
	exit 0 ;;
ssh)
	body=${*: -1}
	case "$body" in
	*"grep -cx mpv"*) echo "${STUB_MPV_COUNT:-1}"; exit 0 ;;
	*"ps -eo comm"*) printf 'phoc\nphosh\nphosh-osk-stevi\n'; exit 0 ;;
	*wlr-randr*) printf 'transform=%s scale=3.000000 enabled=yes\n' "${STUB_TRANSFORM:-90}"; exit 0 ;;
	*"test -x "*) echo "${STUB_MPV_PRESENT:-yes}"; exit 0 ;;
	# T36b 的全屏事实通道：设备侧 IPC 客户端（phosh/ux/scripts/gesture-apk-flows-fs-ipc.py）。
	# 相位与 windows 共用 WIN_SEEN（n<=2 = 注射前 / n>=3 = 注射后），这样 pre/post 可以给不同应答。
	*fs-ipc.py*)
		case "${STUB_FS_IPC:-auto}" in
		noipc) exit 4 ;;            # 连不上 = 靶子没建 socket（不支持 IPC）
		timeout) exit 3 ;;
		error) echo '{"data": null, "error": "property unavailable"}'; exit 0 ;;
		esac
		n=0
		if [ -n "${WIN_SEEN:-}" ] && [ -f "$WIN_SEEN" ]; then n=$(cat "$WIN_SEEN"); fi
		if [ "$n" -ge 3 ]; then resp=${STUB_FS_IPC_POST:-true}; else resp=${STUB_FS_IPC_PRE:-true}; fi
		case "$resp" in
		false) echo '{"data": false, "error": "success"}' ;;
		err) echo '{"data": null, "error": "property unavailable"}' ;;
		*) echo '{"data": true, "error": "success"}' ;;
		esac
		exit 0 ;;
	*LISGD_READY*) echo "${STUB_LISGD_READY:-LISGD_READY}"; exit 0 ;;
	# 部署实例的「绑定节点」取证（前置 ④b）：默认空 ⇒ 旧用例仍走「部署实例看不到注入」之外的路径
	*"grep -a -m1"*)
		printf '%s\n' "${STUB_DEPLOYED_NODE:-}"
		exit 0 ;;
	# route ① 的设备侧 helper（phosh/ux/scripts/lisgd-test-swipe.sh）：按 STUB_TLISGD_MODE 回一行回执
	# 形状与真机一致（TEST-LISGD tr=… node=… lisgd=… cleanup=… bak=… geom=…），让宿主侧解析/判定
	# 走同一条路径（桩不许绕开被测代码）。
	*elden-gaf-test-lisgd.sh*)
		case "${STUB_TLISGD_MODE:-good}" in
		broken) printf 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=fail cleanup=ok bak=/usr/local/bin/elden-swipe-back-left,/usr/local/bin/elden-swipe-back-right geom=952,3032,952,2632\n'; exit 0 ;;
		dirty) printf 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=failed bak=/usr/local/bin/elden-swipe-back-left,/usr/local/bin/elden-swipe-back-right geom=952,3032,952,2632\n'; exit 0 ;;
		silent) exit 0 ;;
		esac
		printf 'TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=ok bak=/usr/local/bin/elden-swipe-back-left,/usr/local/bin/elden-swipe-back-right geom=952,3032,952,2632\n'
		printf 'TEST-TABLE tr=90 手势表 transform=90: -g 1,DU,B,*,R,/usr/local/bin/elden-swipe-back-left\n'
		exit 0 ;;
	# back-swipe-config 的设备侧探针脚本：按命令行里的 transform 回预置 PROBE 行。
	# 形状与真机一致（PROBE tr=<t> phase=<n> node=… lisgd=ok cleanup=ok L=<n> R=<n> geom=…），
	# 让宿主机侧的解析/判定走同一条路径（桩不许绕开被测代码）。
	*elden-gaf-probe.sh*)
		# transform = 脚本路径之后的第一个词（不能全行扫 0/90/180/270：`timeout -k 5 180` 会先命中）
		tr=""
		seen=0
		for a in $body; do
			case "$a" in */elden-gaf-probe.sh) seen=1; continue ;; esac
			[ "$seen" = 1 ] && {
				tr=$a
				break
			}
		done
		case "${STUB_PROBE_MODE:-good}" in
		bad) printf 'PROBE tr=%s phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=0 R=0 geom=1,1,2,2\n' "$tr"; exit 0 ;;
		lisgd-dead) printf 'PROBE tr=%s phase=1 node=/dev/input/event9 lisgd=fail cleanup=ok L=0 R=0 geom=1,1,2,2\n' "$tr"; exit 0 ;;
		dirty) printf 'PROBE tr=%s phase=1 node=/dev/input/event9 lisgd=ok cleanup=failed L=1 R=0 geom=1,1,2,2\n' "$tr"; exit 0 ;;
		esac
		case "$tr" in
		90) printf 'PROBE tr=90 phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=1 R=0 geom=952,3032,952,2632\n' ;;
		0) printf 'PROBE tr=0 phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=0 R=0 geom=952,3032,952,2632\nPROBE tr=0 phase=2 node=/dev/input/event9 lisgd=ok cleanup=ok L=1 R=0 geom=8,1520,408,1520\n' ;;
		180) printf 'PROBE tr=180 phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=0 R=0 geom=952,3032,952,2632\nPROBE tr=180 phase=2 node=/dev/input/event9 lisgd=ok cleanup=ok L=1 R=0 geom=1896,1520,1496,1520\n' ;;
		270) printf 'PROBE tr=270 phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=0 R=1 geom=952,3032,952,2632\nPROBE tr=270 phase=2 node=/dev/input/event9 lisgd=ok cleanup=ok L=1 R=0 geom=952,8,952,408\n' ;;
		*) printf 'PROBE tr=%s phase=1 node=/dev/input/event9 lisgd=ok cleanup=ok L=0 R=0 geom=1,1,2,2\n' "$tr" ;;
		esac
		exit 0 ;;
	*"wc -l <"*) echo "${STUB_BACK_LINES:-40}"; exit 0 ;;
	*hold-swipe*) exit 0 ;;
	*mkdir*) printf '4242\n'; exit 0 ;;
	*) exit 0 ;;
	esac ;;
*) exit 0 ;;
esac
EOS
chmod +x "$TMP/bin/device-ctl-win"

# apk_install.py 桩：plan 回固定包名；install/uninstall 改状态文件
cat >"$TMP/bin/apk-state.py" <<'EOS'
#!/bin/bash
printf 'apk %s\n' "$*" >>"${STUB_LOG:-/dev/null}"
verb=""
for a in "$@"; do case "$a" in --* | /*) ;; *) [ -n "$verb" ] || verb=$a ;; esac; done
ST=${STATE_FILE:?STATE_FILE 未设}
PKG=${STUB_PKG:-com.elden.roundtrip}
F=${STUB_APK_FILE:-/tmp/x.apk}
case "$verb" in
plan)
	printf '{"schema":1,"verb":"plan","ok":true,"packages":[{"package":"%s","version_code":1,"version_name":"0.1","abi_split":[],"abis_in_payload":[],"mode":"droidloomctl","splits":[{"file":"%s","split":"base","kind":"base","abis":[],"size":512}],"command":["droidloomctl","install","%s"],"command_line":"droidloomctl install x","warnings":[]}]}\n' "$PKG" "$F" "$F"
	exit 0 ;;
install)
	[ "${BLOCK_INSTALL:-0}" = 1 ] && { echo '{"ok":false}'; exit "${BLOCK_INSTALL_RC:-1}"; }
	echo installed >"$ST"
	echo '{"ok":true}'
	exit 0 ;;
uninstall)
	# BLOCK_UNINSTALL=1 ⇒ 「命令回 0 但包还在」：卸不掉必须由 pm 复检查出来，
	# 不能因为工具 rc=0 就算成功（同 install 的假绿形状）。
	if [ "${BLOCK_UNINSTALL:-0}" = 1 ]; then
		echo '{"ok":false,"error":"blocked"}'
		exit 1
	fi
	echo absent >"$ST"
	echo '{"ok":true}'
	exit 0 ;;
*) exit 0 ;;
esac
EOS
chmod +x "$TMP/bin/apk-state.py"
# 「rc=0 但什么都没装」的桩（专治假绿：install 返回 0 而 pm 列表不变）
sed -e 's/^\techo installed >"\$ST"$/\t: # 静默失败：状态不变/' "$TMP/bin/apk-state.py" >"$TMP/bin/apk-silent.py"
chmod +x "$TMP/bin/apk-silent.py"
grep -q '静默失败' "$TMP/bin/apk-silent.py" || { echo "gesture-apk-flows-selftest: apk-silent 桩构造失败" >&2; exit 2; }

# 夹具 apk：走生产 make_apk 的路径（顺带验它）
REAL_APK=$TMP/fixture/tiny.apk
DEVICE_CTL="$TMP/bin/device-ctl" APK_INSTALL_TOOL="$REAL_APK_TOOL" \
	GESTURE_APK_FLOWS_OUT="$TMP/out" bash "$MAIN" --make-apk "$REAL_APK" >"$TMP/make.log" 2>&1
check B0-make-apk 0 "$?" "$(wc -c <"$REAL_APK" 2>/dev/null || echo 0) B"
contains B0-make-pkg "$TMP/make.log" 'com\.elden\.roundtrip'
export STUB_APK_FILE=$REAL_APK

# run_main <env 前缀 tok…> -- <flow args…>
# 桩开关**作为参数传入**而不是全局变量：`FOO=bar run_main …`（函数名）对 shell 函数不生效，
# 用全局 STUB_ENV 又必须记得清空（set -u 下漏一次就整片假红）⇒ 一律走参数，无状态可泄漏。
# RUN_DC=/RUN_AT= 两个 tok 取出后用作默认桩路径，其余原样作为被调进程的环境变量。
base_dc=""
base_at=""
run_main() {
	local envp="" tok
	base_dc=""
	base_at=""
	while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do
		tok=$1
		shift
		case "$tok" in
		DCWIN)
			base_dc=$TMP/bin/device-ctl-win
			CASE_N=$((CASE_N + 1))
			envp="$envp WIN_SEEN=$TMP/winseen-$CASE_N"
			;;
		RUN_DC=*) base_dc=${tok#RUN_DC=} ;;
		RUN_AT=*) base_at=${tok#RUN_AT=} ;;
		*) envp="$envp $tok" ;;
		esac
	done
	[ "${1:-}" = "--" ] && shift
	# env 前缀与流程参数分道：env 走 eval（只有 KEY=VAL，无特殊字符），
	# 流程参数留在 "$@" 里原样传递。
	# ⚠ 不要用 printf %q + eval 传流程参数：%q 把中文转成 $'\xx' 串，
	# 外层 $() 的引号扫描会在空格处断开 ⇒ 参数被拆坏（实测 --apk 收到空值）。
	local envline
	envline="env $envp DEVICE_CTL=${base_dc:-$TMP/bin/device-ctl} APK_INSTALL_TOOL=${base_at:-$TMP/bin/apk-state.py} GESTURE_APK_FLOWS_OUT=$TMP/out GESTURE_APK_FLOWS_LAUNCH_SETTLE=0 GESTURE_APK_FLOWS_SETTLE=0 GESTURE_APK_FLOWS_BACK_LOG=$TMP/back.log GESTURE_APK_FLOWS_FRAME_MIN_BYTES=${FRAME_MIN:-1000}"
	for _a in "$@"; do printf '[%s]\n' "$_a" >>"$TMP/argv.log"; done
	# shellcheck disable=SC2294  # env 前缀必须 eval；流程参数仍走 "$@"，不丢空白/符号
	OUT=$(eval "$envline" bash "$MAIN" "$@" 2>&1)
	RC=$?
	return $RC
}

# log_of <标签>：把上一次 run_main 的 $OUT 落成 $TMP/<标签>.log（contains/not_contains 的输入）
log_of() {
	printf '%s' "$OUT" >"$TMP/$1.log"
	[ "$VERBOSE" = 1 ] && sed -e "s/^/[$1] /" "$TMP/$1.log"
	return 0
}


# --------------------------------------------------------------------------- B) 流程层
# 约定：每个用例 = 一次 run_main（env 开关走参数，无全局残留）+ 紧跟一组断言，
# 断言只看 $OUT（输出文本）与 $RC（退出码）。⚠ 不要拿 "$?" 当断言输入：
# "$(...)"、printf、grep 都会改写 $? —— 本自检初版就是这样成片假红的。
before=$(wc -l <"$STUB_LOG")
rm -rf "$TMP/out"
run_main -- --dry-run all
check B1-dry-run-rc 0 "$RC"
log_of B1
contains B1-dry-run-osk "$TMP/B1.log" 'back-swipe-osk'
contains B1-dry-run-fs "$TMP/B1.log" 'back-swipe-fullscreen'
contains B1-dry-run-apk "$TMP/B1.log" 'apk-roundtrip'
check B1-dry-run-no-logdir 0 "$([ ! -e "$TMP/out" ] && echo 0 || echo 1)"
check B1-dry-run-no-call 0 "$([ "$(wc -l <"$STUB_LOG")" = "$before" ] && echo 0 || echo 1)" 'dry-run 一次都没调桩'

run_main -- nosuchflow
check B2-unknown 2 "$RC"
run_main -- back-swipe-osk --nope
check B2-bad-opt 2 "$RC"

# 固定靶子 id：生产用 gaf-<ts>-<pid>（每次唯一），自测用 GESTURE_APK_FLOWS_TARGET_ID
# 钉成固定值，才能预先写进桩（否则桩永远答不上脚本此刻生成的 id ⇒ 恒 SKIP、测不到判红路）。
export GESTURE_APK_FLOWS_TARGET_ID=gaf-selftest-1
ID=$GESTURE_APK_FLOWS_TARGET_ID
check B3-id-shape 0 "$([ -n "$ID" ] && echo 0 || echo 1)" "$ID"

# B3 手势生效（注射后桩改答「靶子没了」）⇒ PASS
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID WIN_MODE=post -- --go back-swipe-osk
check B3-osk-rc 0 "$RC"
log_of B3
contains B3-osk-pass "$TMP/B3.log" '\[PASS\] back-swipe-osk'
contains B3-osk-evidence "$TMP/B3.log" '靶子 id='

# B3b 手势没生效（注射后靶子仍在）⇒ 必须 FAIL
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID WIN_MODE=stuck WIN_STATES_POST=activated -- --go back-swipe-osk
check B3b-osk-rc 1 "$RC"
log_of B3b
contains B3b-osk-fail "$TMP/B3b.log" '\[FAIL\] back-swipe-osk' '手势没生效 ⇒ 判红'

# B3c 靶子窗口根本没出现（桩答不上这个 id）⇒ SKIP，且不注射手势
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=gaf-OTHER -- --go back-swipe-osk
check B3c-rc 0 "$RC"
log_of B3c
contains B3c-skip "$TMP/B3c.log" '\[SKIP\] back-swipe-osk'

# B4 apk roundtrip PASS + GUI 面固定 SKIP + 包数 138→139
echo absent >"$STATE_FILE"
run_main RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py -- --go apk-roundtrip --apk "$REAL_APK"
check B4-apk-rc 0 "$RC"
log_of B4
contains B4-apk-pass "$TMP/B4.log" '\[PASS\] apk-roundtrip'
contains B4-apk-gui-skip "$TMP/B4.log" '\[SKIP\] apk-gui' 'GUI 面本机判不了 ⇒ SKIP'
contains B4-apk-counts "$TMP/B4.log" '包数 138→139'

# B4b install 桩 rc=0 但包列表不变 ⇒ 必须判红（反「命令成功 = 装成功」假绿）
echo absent >"$STATE_FILE"
run_main RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-silent.py -- --go apk-roundtrip --apk "$REAL_APK"
check B4b-rc 1 "$RC"
log_of B4b
contains B4b-install-red "$TMP/B4b.log" '\[FAIL\] apk-roundtrip' 'install 静默失败 ⇒ 判红'

# B4c 卸不掉 ⇒ FAIL + BLOCKED（需人工）
# ⚠ env 开关一律放 `--` 之前：`run_main` 之前是「环境区」，之后原样传给生产脚本。
echo absent >"$STATE_FILE"
run_main BLOCK_UNINSTALL=1 RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py -- --go apk-roundtrip --apk "$REAL_APK"
check B4c-rc 1 "$RC"
log_of B4c
contains B4c-blocked "$TMP/B4c.log" 'BLOCKED'

# B4d /data/data 残留 ⇒ FAIL
echo absent >"$STATE_FILE"
run_main DATA_HAS_PKG=1 RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py -- --go apk-roundtrip --apk "$REAL_APK"
check B4d-rc 1 "$RC"
log_of B4d
contains B4d-residue-red "$TMP/B4d.log" '\[FAIL\] apk-roundtrip.*残留非 0'

# B4e 已装着 ⇒ SKIP（覆盖装不算 roundtrip）
echo installed >"$STATE_FILE"
run_main RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py -- --go apk-roundtrip --apk "$REAL_APK"
check B4e-rc 0 "$RC"
log_of B4e
contains B4e-already-installed "$TMP/B4e.log" '\[SKIP\] apk-roundtrip'

# B4f 没有小包 ⇒ SKIP（且不许把指针指向大包）
run_main GESTURE_APK_FLOWS_DEFAULT_APK=$TMP/none1.apk GESTURE_APK_FLOWS_FALLBACK_APK=$TMP/none2.apk -- --go apk-roundtrip --apk "$TMP/none.apk"
check B4f-rc 0 "$RC"
log_of B4f
contains B4f-no-apk-skip "$TMP/B4f.log" '\[SKIP\] apk-roundtrip'
not_contains B4f-no-big-apk "$TMP/B4f.log" 'dl-apps|1340289371|UnityData' '不许指向大包'

# B4g 大包（> 上限）⇒ FAIL（尺寸门）
head -c 9000000 /dev/zero >"$TMP/fixture/big.apk"
run_main -- --go apk-roundtrip --apk "$TMP/fixture/big.apk"
check B4g-rc 1 "$RC"
log_of B4g
contains B4g-size-gate "$TMP/B4g.log" '上限'

# B5 出不了帧 ⇒ SKIP 且不注射手势
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_GRAB_BYTES=100 STUB_TARGET_LINE=$ID -- --go back-swipe-osk
check B5-rc 0 "$RC"
log_of B5
contains B5-no-frame-skip "$TMP/B5.log" '\[SKIP\] back-swipe-osk'
not_contains B5-no-blind-swipe "$TMP/B5.log" 'hold-swipe' '无帧时不许注射'

# B6 设备不可达 ⇒ rc=3 且不跑后续
run_main STUB_SSH_RC=3 -- --go all
check B6-unreachable 3 "$RC"
log_of B6
contains B6-msg "$TMP/B6.log" '设备不可达'

# B7 全屏项：靶子件不在 ⇒ SKIP（不自作主张装东西）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_MPV_PRESENT=no -- --go back-swipe-fullscreen
check B7-rc 0 "$RC"
log_of B7
contains B7-no-target-skip "$TMP/B7.log" '\[SKIP\] back-swipe-fullscreen'
not_contains B7-no-install "$TMP/B7.log" 'apt install|device-ctl put' '不许自己装靶子件'

# B8 全屏基线不是「是」⇒ SKIP 且不注射（false 夹具：IPC data=false = 非全屏）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_FS_IPC_PRE=false -- --go back-swipe-fullscreen
check B8-rc 0 "$RC"
log_of B8
contains B8-baseline-red "$TMP/B8.log" '\[SKIP\] back-swipe-fullscreen' '基线非全屏 ⇒ SKIP'
not_contains B8-no-blind-swipe "$TMP/B8.log" 'hold-swipe' '基线不成立不许注射'

# B9 全屏项 PASS 路 ①：注射后 id 消失
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID WIN_STATES_PRE=fullscreen WIN_MODE=post -- --go back-swipe-fullscreen
check B9-rc 0 "$RC"
log_of B9
contains B9-fs-pass "$TMP/B9.log" '\[PASS\] back-swipe-fullscreen'

# B10 全屏项 PASS 路 ②：窗口还在但全屏标志 是→否（IPC pre=true / post=false）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_FS_IPC_PRE=true STUB_FS_IPC_POST=false WIN_MODE=stuck -- --go back-swipe-fullscreen
check B10-rc 0 "$RC"
log_of B10
contains B10-unfullscreen-pass "$TMP/B10.log" '\[PASS\] back-swipe-fullscreen.*退出全屏'

# B11 全屏项 FAIL 路：仍在且仍全屏（IPC pre=true / post=true）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_FS_IPC_PRE=true STUB_FS_IPC_POST=true WIN_MODE=stuck -- --go back-swipe-fullscreen
check B11-rc 1 "$RC"
log_of B11
contains B11-still-fullscreen-fail "$TMP/B11.log" '\[FAIL\] back-swipe-fullscreen'

# B12 全屏项：件在但 toplevel 一直不出现 ⇒ SKIP
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=gaf-NOPE WIN_STATES_PRE=fullscreen -- --go back-swipe-fullscreen
check B12-rc 0 "$RC"
log_of B12
contains B12-no-window-skip "$TMP/B12.log" '\[SKIP\] back-swipe-fullscreen'

# B13 back-swipe-config：默认不开 ⇒ SKIP，且**一次都不往设备投**
before=$(wc -l <"$STUB_LOG")
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID -- --go back-swipe-config
check B13-rc 0 "$RC"
log_of B13
contains B13-gate-skip "$TMP/B13.log" '\[SKIP\] back-swipe-config'
contains B13-gate-hint "$TMP/B13.log" 'GESTURE_APK_FLOWS_TEST_LISGD=1' 'SKIP 理由要给开关'
# 「没开开关 ⇒ 不投」只看本项自己的两类调用（全局前置 wait-ssh/windows/lock-state 照旧会发）
delta=$(tail -n +$((before + 1)) "$STUB_LOG")
check B13-no-call 0 "$(printf '%s' "$delta" | grep -qE 'gaf-probe|LISGD_READY' && echo 1 || echo 0)" '没开开关一次探针/就绪探测都不许有'

# B14 开了开关 + 设备侧回报与手势表一致 ⇒ PASS（4 个 transform / 7 phase）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win GESTURE_APK_FLOWS_TEST_LISGD=1 -- --go back-swipe-config
check B14-rc 0 "$RC"
log_of B14
contains B14-pass "$TMP/B14.log" '\[PASS\] back-swipe-config'
contains B14-phases "$TMP/B14.log" '7 个 phase'
grep -q 'elden-gaf-probe.sh' "$STUB_LOG" && ok B14-put-or-run "(探针脚本经 device-ctl 上机并调用)" || no B14-put-or-run "没看到探针脚本调用"

# B15 设备侧回报「该触发的没触发」⇒ 必须 FAIL（判据有判别力）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win GESTURE_APK_FLOWS_TEST_LISGD=1 STUB_PROBE_MODE=bad -- --go back-swipe-config
check B15-rc 1 "$RC"
log_of B15
contains B15-fail "$TMP/B15.log" '\[FAIL\] back-swipe-config'

# B16 测试 lisgd 没起来 ⇒ FAIL（不许因为「回调 0 次」就当成阴性对照通过）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win GESTURE_APK_FLOWS_TEST_LISGD=1 STUB_PROBE_MODE=lisgd-dead -- --go back-swipe-config
check B16-rc 1 "$RC"
log_of B16
contains B16-lisgd-dead "$TMP/B16.log" '\[FAIL\] back-swipe-config'

# B17 收尾没干净（设备上留下测试 lisgd 进程组）⇒ 必须判红并点名（不许只看回调数就 PASS）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win GESTURE_APK_FLOWS_TEST_LISGD=1 STUB_PROBE_MODE=dirty -- --go back-swipe-config
check B17-rc 1 "$RC"
log_of B17
contains B17-cleanup-red "$TMP/B17.log" '进程组未收干净'

# B18 route ① 默认关闭：部署实例按名字绑物理屏（日志里有 node=）⇒ SKIP，并点名开关；不注射
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_DEPLOYED_NODE=node=/dev/input/event4 -- --go back-swipe-osk
check B18-rc 0 "$RC"
log_of B18
contains B18-gate-skip "$TMP/B18.log" '\[SKIP\] back-swipe-osk'
contains B18-gate-hint "$TMP/B18.log" 'GESTURE_APK_FLOWS_TEST_LISGD=1' 'SKIP 理由要给 route ① 开关'
not_contains B18-no-swipe "$TMP/B18.log" 'hold-swipe' '没开开关不许注射'

# B19 开了开关（route ①）：起测试 lisgd 绑注入节点 ⇒ 手势生效 ⇒ PASS（且回执进 detail）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_DEPLOYED_NODE=node=/dev/input/event4 GESTURE_APK_FLOWS_TEST_LISGD=1 WIN_MODE=post -- --go back-swipe-osk
check B19-rc 0 "$RC"
log_of B19
contains B19-pass "$TMP/B19.log" '\[PASS\] back-swipe-osk'
contains B19-route1 "$TMP/B19.log" 'route ①' 'detail 里要点明手势链是测试用 lisgd'
check B19-helper-run 0 "$(grep -q 'elden-gaf-test-lisgd.sh' "$STUB_LOG" && echo 0 || echo 1)" '设备侧 helper 必须被调'
# 几何口径：helper 收的是 x1:y1:x2:y2 一个词（同 lisgd-swipe-config-probe.sh）。写成四个空格分开的词
# 会被 helper 当成 1 个不完整几何 ⇒ 注入一个点（实测：geom=952,952,952,952，窗口当然不关）。
contains B19-helper-geom "$STUB_LOG" 'elden-gaf-test-lisgd\.sh 90 1904x3040 6000 20 952:3032:952:2632' '必须传合法几何'

# B20 测试 lisgd 收尾不干净（留孤儿进程组）⇒ 必须判红并点名（不许当成「手势没生效」或忽略）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_DEPLOYED_NODE=node=/dev/input/event4 GESTURE_APK_FLOWS_TEST_LISGD=1 WIN_MODE=post STUB_TLISGD_MODE=dirty -- --go back-swipe-osk
check B20-rc 1 "$RC"
log_of B20
contains B20-dirty-red "$TMP/B20.log" '\[FAIL\] back-swipe-osk.*route ① 不可信'

# B21 测试 lisgd 没起来（lisgd=fail / 无回执行）⇒ 判红（窗口没掉也不归因于「手势没生效」）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_DEPLOYED_NODE=node=/dev/input/event4 GESTURE_APK_FLOWS_TEST_LISGD=1 WIN_MODE=stuck STUB_TLISGD_MODE=broken -- --go back-swipe-osk
check B21-rc 1 "$RC"
log_of B21
contains B21-lisgd-dead "$TMP/B21.log" '\[FAIL\] back-swipe-osk.*route ① 不可信'

# B22 全屏项也走 route ①（同一条手势，靶子消失 ⇒ PASS）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_DEPLOYED_NODE=node=/dev/input/event4 GESTURE_APK_FLOWS_TEST_LISGD=1 WIN_STATES_PRE=fullscreen WIN_MODE=post -- --go back-swipe-fullscreen
check B22-rc 0 "$RC"
log_of B22
contains B22-fs-route1-pass "$TMP/B22.log" '\[PASS\] back-swipe-fullscreen'
contains B22-fs-route1-note "$TMP/B22.log" 'route ①'

# B23 靶子不支持 mpv IPC（socket 连不上）⇒ SKIP，且理由必须逐字点名「靶子不支持 mpv IPC」；不注射
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_FS_IPC=noipc -- --go back-swipe-fullscreen
check B23-rc 0 "$RC"
log_of B23
contains B23-noipc-skip "$TMP/B23.log" '\[SKIP\] back-swipe-fullscreen.*靶子不支持 mpv IPC' 'IPC 连不上 ⇒ SKIP 并点名'
not_contains B23-no-blind-swipe "$TMP/B23.log" 'hold-swipe' 'IPC 读不出不许注射'

# B24 IPC 有应答但 error≠success ⇒ absent ⇒ SKIP（不把「读不出」当「没全屏」）
run_main DCWIN RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID STUB_FS_IPC=error -- --go back-swipe-fullscreen
check B24-rc 0 "$RC"
log_of B24
contains B24-badreply-skip "$TMP/B24.log" '\[SKIP\] back-swipe-fullscreen.*不是布尔 data' 'error 应答 ⇒ absent ⇒ SKIP'
not_contains B24-no-blind-swipe "$TMP/B24.log" 'hold-swipe' '无布尔 data 不许注射'

# 把生产脚本里的判据逐条改坏（只改临时副本），同一份夹具必须变红；仍判绿 = 那条判据是摆设。
export MUT_PROBE_WIN='windows_has "$W_BASE" gaf-20261201-090000-4242 || exit 1
windows_has "$W_BASE" gaf-NOPE && exit 1
windows_has "" gaf-x && exit 1
windows_has "$W_BASE" "" && exit 1'
export MUT_PROBE_FS='[ "$(fullscreen_state "foot: gaf-1 (fullscreen)" gaf-1)" = yes ] || exit 1
[ "$(fullscreen_state "foot: gaf-1 (activated)" gaf-1)" = no ] || exit 1
[ "$(fullscreen_state "" gaf-1)" = absent ] || exit 1
[ "$(fullscreen_state "mpv: fullscreen-test.mp4 (activated)" mpv)" = no ] || exit 1
[ "$(fullscreen_state "mpv: x (activated, fullscreen)" mpv)" = yes ] || exit 1
[ "$(fullscreen_state "mpv: my (fullscreen) video (activated)" mpv)" = no ] || exit 1
[ "$(fullscreen_state "mpv: fullscreen" mpv)" = yes ] || exit 1'
export MUT_PROBE_PKG='pkgs_has "$P1" com.elden.roundtrip || exit 1
pkgs_has "package:com.elden.roundtrip.extra" com.elden.roundtrip && exit 1
pkgs_has "" com.x && exit 1
[ "$(pkg_count "$P_PKG_NOISE")" = 2 ] || exit 1'
# FS2 = 形状 ① 的报错文本白名单探针（白名单关掉时必须变红）
# FS3 = IPC 形状的「只认布尔 data」探针（把 error/非布尔当 yes 时必须变红）
export MUT_PROBE_FS3='[ "$(fullscreen_state "{\"data\": true, \"error\": \"success\"}" gaf-1)" = yes ] || exit 1
[ "$(fullscreen_state "{\"data\": false, \"error\": \"success\"}" gaf-1)" = no ] || exit 1
[ "$(fullscreen_state "{\"data\": null, \"error\": \"property unavailable\"}" gaf-1)" = absent ] || exit 1
[ "$(fullscreen_state "{\"data\": \"true\", \"error\": \"success\"}" gaf-1)" = absent ] || exit 1'
export MUT_PROBE_FS2='[ "$(fullscreen_state "Unknown toplevel action: app_id" gaf-1)" = absent ] || exit 1
[ "$(fullscreen_state "fullscreen" gaf-1)" = yes ] || exit 1
[ "$(fullscreen_state "not-fullscreen" gaf-1)" = no ] || exit 1'
export MUT_PROBE_RES='residue_ok com.elden.roundtrip "$P2" "system" 138 138 || exit 1
residue_ok com.elden.roundtrip "$P2" "system" 138 139 && exit 1
residue_ok com.elden.roundtrip "package:com.elden.roundtrip" "system" 138 138 && exit 1
residue_ok com.elden.roundtrip "$P2" "com.elden.roundtrip" 138 138 && exit 1'
# T36c 配置层判定 + 计划：改坏 swipe_probe_verdict / swipe_config_plan 必须让下面任一条变红
export MUT_PROBE_SWCFG='swipe_probe_verdict 1 0 1 0 || exit 1
swipe_probe_verdict 0 0 0 0 || exit 1
swipe_probe_verdict 0 1 0 1 || exit 1
swipe_probe_verdict 1 0 0 0 && exit 1
swipe_probe_verdict 1 0 1 2 && exit 1
swipe_probe_verdict 0 0 1 0 && exit 1
swipe_probe_verdict 0 1 0 0 && exit 1
swipe_probe_verdict "" 0 0 0 && exit 1'
export MUT_PROBE_SWCFGPLAN='[ "$(swipe_config_plan 90 0 | sed -n 1p | awk "{print \$5, \$6}")" = "0 0" ] || exit 1
[ "$(swipe_config_plan 90 270 | sed -n 1p | awk "{print \$5, \$6}")" = "0 1" ] || exit 1
[ "$(swipe_config_plan 90 0 | grep -c .)" = 2 ] || exit 1
[ "$(swipe_config_plan 90 90 | grep -c .)" = 1 ] || exit 1'
# route ① 回执判定：两个字段任一坏掉都必须让探针变红（否则孤儿进程组/没起来的 lisgd 都算可信）
export MUT_PROBE_TLISGD='test_lisgd_verdict "TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=ok bak=/l,/r geom=1,2,3,4" || exit 1
test_lisgd_verdict "TEST-LISGD tr=90 node=/dev/input/event9 lisgd=ok cleanup=failed geom=1,2,3,4" && exit 1
test_lisgd_verdict "TEST-LISGD tr=90 node=/dev/input/event9 lisgd=fail cleanup=ok geom=1,2,3,4" && exit 1
test_lisgd_verdict "" && exit 1'

# 变异表在 phosh/ux/scripts/gesture-apk-flows-mutants.json（id / why / from / to / probe）。
# 表放 JSON、驱动逻辑放外部小文件，两个理由：
#   ① 锚点里的引号在 shell 参数中要再套一层，凑出连续引号会把后续整段吞进引号
#      （本文件踩过，症状 = 文件末尾报「寻找匹配的引号」）；
#   ② `x="…("` 这类**不配对括号**的赋值会让 bash 一路读到后面的 `)`，同样炸整文件。
MUT_DB=$(dirname "$MAIN")/gesture-apk-flows-mutants.json
MUT_DRIVER=$TMP/mut-driver.sh
cat >"$MUT_DRIVER" <<'DRV'
#!/bin/bash
# 用法：mut-driver.sh <main> <db.json> <fns 抽取前缀>；stdout = ok/no 行（由调用方汇总）
# 依赖调用方已导出的夹具与探针（MUT_PROBE_WIN/FS/PKG/RES、W_BASE、P1、P2、P_PKG_NOISE）
main=$1; db=$2; tmp=$3; extract_fn=$4
python3 - "$db" <<'PYSEL' >"$tmp/mut.rec"
import json, sys
for m in json.load(open(sys.argv[1])):
    # NUL 分隔：why/from/to 里可能有制表符与换行，任何分隔符方案都会歧义
    sys.stdout.write("\0".join(m[k] for k in ("id", "why", "from", "to", "probe")) + "\0\0")
PYSEL
while IFS= read -r -d '' id && IFS= read -r -d '' why && IFS= read -r -d '' from &&
	IFS= read -r -d '' to && IFS= read -r -d '' key && IFS= read -r -d '' _pad; do
	copy=$tmp/mut-$id.sh
	tf=$tmp/fns-$id.sh
	cp "$main" "$copy" || { echo "no $id 复制生产脚本失败"; continue; }
	if ! MUT_COPY=$copy MUT_FROM=$from MUT_TO=$to python3 -c '
import os, sys
p, a, b = os.environ["MUT_COPY"], os.environ["MUT_FROM"], os.environ["MUT_TO"]
s = open(p).read()
n = s.count(a)
if n != 1:
    sys.stderr.write("锚点出现 %d 次（需恰好 1）: %r" % (n, a[:60]))
    sys.exit(3)
open(p, "w").write(s.replace(a, b))
' 2>"$tmp/mut-$id.err"; then
		echo "no $id 变异锚点失配（生产脚本改过 ⇒ 同步 mutants.json）: $(tr -d '\n' <"$tmp/mut-$id.err")"
		continue
	fi
	: >"$tf"
	for f in windows_has fullscreen_state fs_ipc_absent_reason pkgs_has pkg_count residue_ok swipe_probe_verdict visual_left_edge visual_right_edge edge_geom swipe_config_plan test_lisgd_verdict; do
		"$extract_fn" "$f" "$copy" >>"$tf"
		printf '\n' >>"$tf"
	done
	if (
		# shellcheck source=/dev/null
		. "$tf"
		eval "MUT_PROBE_$key"
	) >"$tmp/mut-$id.log" 2>&1; then
		echo "no $id 判据改坏后夹具仍判绿 ⇒ 无判别力（${why//$'\n'/ }）"
	else
		echo "ok $id 判据改坏 ⇒ 夹具变红（${why//$'\n'/ }）"
	fi
done <"$tmp/mut.rec"
DRV
chmod +x "$MUT_DRIVER"
if [ -f "$MUT_DB" ]; then
	while read -r verdict id rest; do
		[ "$verdict" = ok ] && ok "$id" "$rest"
		[ "$verdict" = no ] && no "$id" "$rest"
	done < <(bash "$MUT_DRIVER" "$MAIN" "$MUT_DB" "$TMP" "$EXTRACT_FN")
else
	no G-MUT0-db "缺 $MUT_DB"
fi

# --------------------------------------------------------------------------- 汇总
echo "== gesture-apk-flows selftest $PASS/$((PASS + FAIL)) PASS =="
[ "$FAIL" = 0 ] || exit 1
exit 0
