#!/bin/bash
# gesture-apk-flows-selftest.sh — scripts/gesture-apk-flows.sh 的离线自检（绝不连设备）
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
# 用法：bash scripts/gesture-apk-flows-selftest.sh [-v]     退出码 0 = 全过 / 1 = 有 FAIL
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
MAIN=${GESTURE_APK_FLOWS_MAIN:-$HERE/gesture-apk-flows.sh}
REAL_APK_TOOL=${APK_INSTALL_TOOL:-$HERE/../tools/apk-install/apk_install.py}
[ -f "$MAIN" ] || { echo "gesture-apk-flows-selftest: 缺 $MAIN" >&2; exit 2; }
[ -f "$REAL_APK_TOOL" ] || { echo "gesture-apk-flows-selftest: 缺 $REAL_APK_TOOL" >&2; exit 2; }

VERBOSE=""
[ "${1:-}" = "-v" ] && VERBOSE=1
TMP=$(mktemp -d /tmp/gesture-apk-flows-selftest.XXXXXX)
trap 'rm -rf "${TMP:-}"' EXIT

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
export P_PKG_NOISE='package:a
package:b
noise line'

# --------------------------------------------------------------------------- A) 判据层
extract_fn() { # extract_fn <函数名> <文件> —— 只取函数体（自检跑的就是生产代码那一份）
	awk -v fn="$1" '
	$0 ~ "^"fn"\\(\\) \\{" { inn=1 }
	inn { print }
	inn && /^}$/ { exit }
	' "$2"
}
FNS=$TMP/fns.sh
: >"$FNS"
for f in windows_has fullscreen_state pkgs_has pkg_count residue_ok edge_geom visual_left_edge scale_factor; do
	extract_fn "$f" "$MAIN" >>"$FNS"
	printf '\n' >>"$FNS"
done
EDGE_X=8
EDGE_Y=1520
SWIPE_IN=400
export EDGE_X EDGE_Y SWIPE_IN
# shellcheck source=/dev/null
. "$FNS"
if [ "$(type -t windows_has)" != function ] || [ "$(type -t residue_ok)" != function ]; then
	echo "gesture-apk-flows-selftest: 判据函数抽取失败（$FNS）——生产脚本的函数定义形态变了？" >&2
	exit 2
fi
ok A0-extract "(8 个判据函数)"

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
check A2i 0 "$([ "$(fullscreen_state 'mpv: fullscreen' mpv)" = yes ] && echo 0 || echo 1)" '裸状态行（无括号）退回整词比对'
check A2j 0 "$([ "$(fullscreen_state 'mpv: fullscreen.mp4' mpv)" = no ] && echo 0 || echo 1)" '裸标题不能当状态'
check A2k 0 "$([ "$(fullscreen_state 'foot: gaf-1 (floating, activated)' gaf-1)" = no ] && echo 0 || echo 1)"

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

residue_ok com.elden.roundtrip "$P1" 'system' 138 138
check A5a 0 "$?" '干净态'
residue_ok com.elden.roundtrip "$P1" 'system' 138 139
check A5b 1 "$?" '包数没回原位 ⇒ 残留'
residue_ok com.elden.roundtrip 'package:com.elden.roundtrip' 'system' 138 138
check A5c 1 "$?" '三方列表仍有 ⇒ 残留'
residue_ok com.elden.roundtrip "$P1" 'com.elden.roundtrip' 138 138
check A5d 1 "$?" '/data/data 仍有 ⇒ 残留'
residue_ok '' "$P1" 'system' 138 138
check A5e 1 "$?" '空包名不接受'

check A6a 0 "$([ "$(edge_geom 90)" = '8 1520 408 1520' ] && echo 0 || echo 1)" "edge=$(edge_geom 90)"
edge_geom 47
check A6b 1 "$?" '非法 transform 被拒'
check A6c 0 "$([ "$(visual_left_edge 90)" = B ] && echo 0 || echo 1)" 'transform=90 ⇒ 物理 B（D13 口径）'
check A6d 0 "$([ "$(visual_left_edge 0)" = L ] && echo 0 || echo 1)" 'normal ⇒ 物理 L'
check A6e 0 "$([ "$(visual_left_edge 270)" = T ] && echo 0 || echo 1)" 'transform=270 ⇒ 物理 T'
check A6f 0 "$([ "$(visual_left_edge 180)" = R ] && echo 0 || echo 1)" 'transform=180 ⇒ 物理 R'
check A6g 0 "$([ "$(scale_factor 3.000000)" = 3 ] && echo 0 || echo 1)"
scale_factor 'yes'
check A6h 1 "$?"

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
	*"pm list packages -3")
		if [ "$(cat "$ST")" = installed ]; then echo "package:${STUB_PKG:-com.elden.roundtrip}"
		else echo package:com.android.stub; fi
		exit 0 ;;
	*"pm list packages")
		i=0
		while [ "$i" -lt "${STUB_PKG_BASE:-138}" ]; do echo "package:com.stub.p$i"; i=$((i + 1)); done
		[ "$(cat "$ST")" = installed ] && echo "package:${STUB_PKG:-com.elden.roundtrip}"
		exit 0 ;;
	*"ls /data/data")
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

# 窗口/全屏 device-ctl 桩（两条手势项）：windows 按 WIN_MODE 答；全屏行按 FS_LINE 答
# FS_LINE 里的空格用 _ 传（STUB_ENV 是空格分隔的 env 串），桩还原成空格。
cat >"$TMP/bin/device-ctl-win" <<'EOS'
#!/bin/bash
printf '%s\n' "$*" >>"${STUB_LOG:-/dev/null}"
sub=""
for a in "$@"; do case "$a" in --dry-run | --yes) ;; *) [ -n "$sub" ] || sub=$a ;; esac; done
FS_LINE=${FS_LINE//_/ }
case "$sub" in
wait-ssh)
	echo "ssh up"
	exit 0 ;;
lock-state)
	echo "state=no（stub）"
	exit 0 ;;
windows)
	case "${WIN_MODE:-pre}" in
	pre) printf 'foot: %s\n' "${STUB_TARGET_LINE:-gaf-NOTFOUND}" ;;
	post) printf 'org.gnome.Settings: 设置\n' ;;
	stuck) printf 'foot: %s\n' "${STUB_TARGET_LINE:-gaf-NOTFOUND}" ;;
	esac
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
	*fullscreen*) printf '%s\n' "$FS_LINE"; exit 0 ;;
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

# run_main <args…> —— 统一调用口：输出进 $OUT，rc 透传。
# ⚠ 桩开关必须走 **env 前缀串**：`FOO=bar run_main …`（函数名）对 shell 函数不生效，
#   而在函数体里赋值又会泄漏到后续用例 ⇒ 统一 STUB_ENV + eval。
# STUB_ENV 里的 RUN_DC=<路径> / RUN_AT=<路径> 取出默认桩路径（它们不进被调环境），
# 其余原样当作 env 前缀（路径里不要有空格）。
STUB_ENV=""
run_main() {
	local envp=$STUB_ENV base dc at
	dc=${envp#*RUN_DC=}
	if [ "$dc" != "$envp" ]; then
		dc=${dc%% *}
		base_dc=$dc
		envp=${envp//RUN_DC=$dc/}
	fi
	at=${envp#*RUN_AT=}
	if [ "$at" != "$envp" ]; then
		at=${at%% *}
		base_at=$at
		envp=${envp//RUN_AT=$at/}
	fi
	base="DEVICE_CTL=${base_dc:-$TMP/bin/device-ctl} APK_INSTALL_TOOL=${base_at:-$TMP/bin/apk-state.py} GESTURE_APK_FLOWS_OUT=$TMP/out GESTURE_APK_FLOWS_LAUNCH_SETTLE=0 GESTURE_APK_FLOWS_SETTLE=0 GESTURE_APK_FLOWS_BACK_LOG=$TMP/back.log"
	OUT=$(eval "$envp $base bash $(printf '%q' "$MAIN") $(printf '%q ' "$@") 2>&1")
	return $?
}

# --------------------------------------------------------------------------- B) 流程层
before=$(wc -l <"$STUB_LOG")
rm -rf "$TMP/out"
run_main --dry-run all
check B1-dry-run-rc 0 "$?"
printf '%s' "$OUT" >"$TMP/b1.log"
contains B1-dry-run-osk "$TMP/b1.log" 'back-swipe-osk'
contains B1-dry-run-fs "$TMP/b1.log" 'back-swipe-fullscreen'
contains B1-dry-run-apk "$TMP/b1.log" 'apk-roundtrip'
check B1-dry-run-no-logdir 0 "$([ ! -e "$TMP/out" ] && echo 0 || echo 1)"
check B1-dry-run-no-call 0 "$([ "$(wc -l <"$STUB_LOG")" = "$before" ] && echo 0 || echo 1)" 'dry-run 一次都没调桩'

run_main nosuchflow
check B2-unknown 2 "$?"
run_main back-swipe-osk --nope
check B2-bad-opt 2 "$?"

# 脚本此刻的靶子 id（dry-run 会打出来；与真跑同一形状 gaf-<ts>-<pid>）
ID=$(bash "$MAIN" --dry-run back-swipe-osk 2>&1 | grep -o 'gaf-[0-9]*-[0-9]*' | head -1)
check B3-id-shape 0 "$([ -n "$ID" ] && echo 0 || echo 1)" "$ID"

# B3 手势生效（post 里 id 没了）⇒ PASS
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID WIN_MODE=pre" run_main --go back-swipe-osk
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b3.log"
contains B3-osk-pass "$TMP/b3.log" '\[PASS\] back-swipe-osk'
check B3-osk-rc 0 "$?"
contains B3-osk-evidence "$TMP/b3.log" '靶子 id='

# B3b 手势没生效（post 仍在）⇒ 必须 FAIL
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=$ID WIN_MODE=stuck" run_main --go back-swipe-osk
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b3b.log"
contains B3b-osk-fail "$TMP/b3b.log" '\[FAIL\] back-swipe-osk' '手势没生效 ⇒ 判红'
check B3b-osk-rc 1 "$?"

# B3c 靶子窗口根本没出现（桩答不上这个 id）⇒ SKIP，且不注射手势
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win STUB_TARGET_LINE=gaf-OTHER WIN_MODE=pre" run_main --go back-swipe-osk
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b3c.log"
contains B3c-skip "$TMP/b3c.log" '\[SKIP\] back-swipe-osk'
check B3c-rc 0 "$?"

# B4 apk roundtrip PASS + GUI 面固定 SKIP + 包数 138→139
echo absent >"$STATE_FILE"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py" run_main --go apk-roundtrip --apk "$REAL_APK"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4.log"
contains B4-apk-pass "$TMP/b4.log" '\[PASS\] apk-roundtrip'
check B4-apk-rc 0 "$?"
contains B4-apk-gui-skip "$TMP/b4.log" '\[SKIP\] apk-gui' 'GUI 面本机判不了 ⇒ SKIP'
contains B4-apk-counts "$TMP/b4.log" '包数 138→139'

# B4b install 桩 rc=0 但包列表不变 ⇒ 必须判红（反「命令成功 = 装成功」假绿）
echo absent >"$STATE_FILE"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-silent.py" run_main --go apk-roundtrip --apk "$REAL_APK"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4b.log"
contains B4b-install-red "$TMP/b4b.log" '\[FAIL\] apk-roundtrip' 'install 静默失败 ⇒ 判红'
check B4b-rc 1 "$?"

# B4c 卸不掉 ⇒ FAIL + BLOCKED（需人工）
echo absent >"$STATE_FILE"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py BLOCK_UNINSTALL=1" run_main --go apk-roundtrip --apk "$REAL_APK"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4c.log"
contains B4c-blocked "$TMP/b4c.log" 'BLOCKED'
check B4c-rc 1 "$?"

# B4d /data/data 残留 ⇒ FAIL
echo absent >"$STATE_FILE"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py DATA_HAS_PKG=1" run_main --go apk-roundtrip --apk "$REAL_APK"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4d.log"
contains B4d-residue-red "$TMP/b4d.log" '\[FAIL\] apk-roundtrip.*残留非 0'
check B4d-rc 1 "$?"

# B4e 已装着 ⇒ SKIP（覆盖装不算 roundtrip）
echo installed >"$STATE_FILE"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-state RUN_AT=$TMP/bin/apk-state.py" run_main --go apk-roundtrip --apk "$REAL_APK"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4e.log"
contains B4e-already-installed "$TMP/b4e.log" '\[SKIP\] apk-roundtrip'
check B4e-rc 0 "$?"

# B4f 没有小包 ⇒ SKIP（且不许把指针指向大包）
STUB_ENV="RUN_DC=$TMP/bin/device-ctl RUN_AT=$TMP/bin/apk-state.py GESTURE_APK_FLOWS_DEFAULT_APK=$TMP/none1.apk GESTURE_APK_FLOWS_FALLBACK_APK=$TMP/none2.apk" run_main --go apk-roundtrip --apk "$TMP/none.apk"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4f.log"
contains B4f-no-apk-skip "$TMP/b4f.log" '\[SKIP\] apk-roundtrip'
not_contains B4f-no-big-apk "$TMP/b4f.log" 'dl-apps|1340289371|UnityData' '不许指向大包'

# B4g 大包（> 上限）⇒ FAIL（尺寸门）
head -c 9000000 /dev/zero >"$TMP/fixture/big.apk"
STUB_ENV="RUN_DC=$TMP/bin/device-ctl RUN_AT=$TMP/bin/apk-state.py" run_main --go apk-roundtrip --apk "$TMP/fixture/big.apk"
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b4g.log"
contains B4g-size-gate "$TMP/b4g.log" '上限'
check B4g-rc 1 "$?"

# B5 出不了帧 ⇒ SKIP 且不注射手势
STUB_ENV="STUB_GRAB_BYTES=100" run_main --go back-swipe-osk
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b5.log"
contains B5-no-frame-skip "$TMP/b5.log" '\[SKIP\] back-swipe-osk'
not_contains B5-no-blind-swipe "$TMP/b5.log" 'hold-swipe' '无帧时不许注射'

# B6 设备不可达 ⇒ rc=3 且不跑后续
STUB_ENV="STUB_SSH_RC=3" run_main --go all
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b6.log"
check B6-unreachable 3 "$?"
contains B6-msg "$TMP/b6.log" '设备不可达'

# B7 全屏项：靶子件不在 ⇒ SKIP（不自作主张装东西）
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win STUB_MPV_PRESENT=no" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b7.log"
contains B7-no-target-skip "$TMP/b7.log" '\[SKIP\] back-swipe-fullscreen'
not_contains B7-no-install "$TMP/b7.log" 'apt install|device-ctl put' '不许自己装靶子件'

# B8 全屏基线不是「是」⇒ SKIP 且不注射
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win FS_LINE=mpv:_x_(activated) STUB_TARGET_LINE=$ID WIN_MODE=pre" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b8.log"
contains B8-baseline-red "$TMP/b8.log" '\[SKIP\] back-swipe-fullscreen' '基线非全屏 ⇒ SKIP'
not_contains B8-no-blind-swipe "$TMP/b8.log" 'hold-swipe' '基线不成立不许注射'

# B9 全屏项 PASS 路 ①：post 里 id 消失
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win FS_LINE=mpv:_x_(fullscreen) STUB_TARGET_LINE=$ID WIN_MODE=post" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b9.log"
contains B9-fs-pass "$TMP/b9.log" '\[PASS\] back-swipe-fullscreen'

# B10 全屏项 PASS 路 ②：窗口还在但全屏标志 是→否
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win FS_LINE=mpv:_x_(activated) STUB_TARGET_LINE=$ID WIN_MODE=stuck" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b10.log"
contains B10-unfullscreen-pass "$TMP/b10.log" '\[PASS\] back-swipe-fullscreen.*退出全屏'

# B11 全屏项 FAIL 路：仍在且仍全屏
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win FS_LINE=mpv:_x_(fullscreen) STUB_TARGET_LINE=$ID WIN_MODE=stuck" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b11.log"
contains B11-still-fullscreen-fail "$TMP/b11.log" '\[FAIL\] back-swipe-fullscreen'
check B11-rc 1 "$?"

# B12 全屏项：件在但 toplevel 一直不出现 ⇒ SKIP
STUB_ENV="RUN_DC=$TMP/bin/device-ctl-win FS_LINE=mpv:_x_(fullscreen) STUB_TARGET_LINE=gaf-NOPE WIN_MODE=pre" run_main --go back-swipe-fullscreen
STUB_ENV=""
printf '%s' "$OUT" >"$TMP/b12.log"
contains B12-no-window-skip "$TMP/b12.log" '\[SKIP\] back-swipe-fullscreen'

# --------------------------------------------------------------------------- C) 变异测试 G-MUT
# 把生产脚本里的判据逐条改坏（只改临时副本），同一份夹具必须变红；仍判绿 = 那条判据是摆设。
mutate() { # mutate <id> <原片段> <坏片段> <探针（子 shell 里跑；非 0 = 变红）>
	local id=$1 from=$2 to=$3 probe=$4 copy=$TMP/mut-$id.sh tf=$TMP/fns-$id.sh
	cp "$MAIN" "$copy" || { no "$id" '复制生产脚本失败'; return; }
	if ! MUT_COPY=$copy MUT_FROM=$from MUT_TO=$to python3 -c '
import os, sys
p = os.environ["MUT_COPY"]
a, b = os.environ["MUT_FROM"], os.environ["MUT_TO"]
s = open(p).read()
if a not in s:
    sys.stderr.write("锚点不存在: %r" % a[:60])
    sys.exit(3)
open(p, "w").write(s.replace(a, b, 1))
' 2>"$TMP/mut-$id.anchor"; then
		no "$id" "变异锚点没找到（生产脚本改过 ⇒ 请同步自检）：$(tr -d '\n' <"$TMP/mut-$id.anchor")"
		return
	fi
	: >"$tf"
	for f in windows_has fullscreen_state pkgs_has pkg_count residue_ok; do
		extract_fn "$f" "$copy" >>"$tf"
		printf '\n' >>"$tf"
	done
	if (
		# shellcheck source=/dev/null
		. "$tf"
		eval "$probe"
	) >"$TMP/mut-$id.log" 2>&1; then
		no "$id" '判据改坏后夹具仍判绿 ⇒ 这条判据没有判别力'
	else
		ok "$id" '判据改坏 ⇒ 夹具变红'
	fi
}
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
export MUT_PROBE_RES='residue_ok com.elden.roundtrip "$P1" "system" 138 138 || exit 1
residue_ok com.elden.roundtrip "$P1" "system" 138 139 && exit 1
residue_ok com.elden.roundtrip "package:com.elden.roundtrip" "system" 138 138 && exit 1
residue_ok com.elden.roundtrip "$P1" "com.elden.roundtrip" 138 138 && exit 1'

mutate G-MUT1-windows-empty-green \
	'windows_has() {
	local list=${1:-} id=${2:-}' \
	'windows_has() {
	local list=${1:-} id=${2:-}
	return 0' \
	"$MUT_PROBE_WIN"
mutate G-MUT2-fullscreen-absent-as-no \
	'[ -n "$line" ] || { echo absent; return; }' \
	'[ -n "$line" ] || { echo no; return; }' \
	"$MUT_PROBE_FS"
mutate G-MUT3-pkgs-substring \
	'grep -qxF -- "package:$pkg"' \
	'grep -qF -- "$pkg"' \
	"$MUT_PROBE_PKG"
mutate G-MUT4-residue-count-ignored \
	'	[ "$pre" = "$post" ] || return 1' \
	'	:' \
	"$MUT_PROBE_RES"
mutate G-MUT5-residue-data-ignored \
	'	printf '"'"'%s\n'"'"' "$data" | sed -e '"'"'s/\r$//'"'"' -e '"'"'s#/data/data/##'"'"' | grep -qxF -- "$pkg" && return 1' \
	'	:' \
	"$MUT_PROBE_RES"
mutate G-MUT6-count-no-filter \
	"grep -c '^package:'" \
	'grep -c .' \
	"$MUT_PROBE_PKG"

# --------------------------------------------------------------------------- 汇总
echo "== gesture-apk-flows selftest $PASS/$((PASS + FAIL)) PASS =="
[ "$FAIL" = 0 ] || exit 1
exit 0
