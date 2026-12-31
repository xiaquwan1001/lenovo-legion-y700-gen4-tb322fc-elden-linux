#!/bin/bash
# android-firstboot.sh — Android ZUXOS 首启/开机向导 L0 夹具（P0-3/P0-4；草案 §4/§6/§7/§9/§10/§11）
#
# 子命令（相位）：
#   pre     Linux b 侧只读基线快照（who / slot status / uname / qbootctl / sha 头部）
#   run     Android a 侧：归属门禁 → 身份断言组 A → 逐屏驱动（scene tsv）→ 阴性 → 清理读回
#   post    Linux b 侧恢复读回并与 pre 逐项比对
#   collect --collect 只读采样（不点不动），供人工回填 scene tsv 锚点
#
# 纪律（草案 §1/§2）：
#   · 不切槽、不写分区/GPT、不 fastboot、不 push 文件（仅 adb shell/exec-out + /sdcard/window_dump.xml 结束删除）。
#   · 切槽/重启由外部既有入口 `device/scripts/slot-switch.sh a|b --reboot` 负责（D1）。
#   · 所有 adb 调用只走 lib-android-adb.sh 的 adbd()（强制 -s "$S" + timeout -k + 落 cmd.log）。
#   · 设备锁：status 必须 free，之后三相位各自持锁（若 lib 报忙则停手）。
#   · --dry-run 只打印计划命令（不碰设备、不建证据目录）；默认 serial = ELDEN_SERIAL 或 HA2EXB0E。
#
# 退出码：0 ok / 1 FAIL / 2 用法 / 3 需 --yes / 4 身份不符 / 5 归属不符 /
#         6 前置不符(含超时 BLOCKED) / 7 STOP(recovery/崩溃) / 8 TIMEOUT
set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../.." && pwd)
. "$SELF_DIR/lib-android-adb.sh"

UI_ANCHOR=$SELF_DIR/ui-anchor.py
PNG_DIFF=$SELF_DIR/png-diff-ratio.py
SCENE=${FIX_SCENE:-$SELF_DIR/android-firstboot-scene.tsv}
FIX_DEVICE_CTL=${FIX_DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
SLOT_SWITCH=${FIX_SLOT_SWITCH:-$ROOT/device/scripts/slot-switch.sh}
LOCK_TOOL=$ROOT/device/scripts/device-lock.sh

PHASE=""
EV=""
DRY=0
YES=0
COLLECT_SAMPLES=1
SERIAL_ARG=""
SERIAL_SET=0
STEP_DEADLINE=0
WAIT_BOOT_BUDGET=${FIX_WAIT_BOOT:-240}
NEGATIVES=1
SETTLE=${FIX_SETTLE:-1.5}
NEG_WAIT_ENV=${FIX_NEG_WAIT:-}
NEG_WAIT=${FIX_NEG_WAIT:-15}
S9_SETTLE=${FIX_S9_SETTLE:-5}

SEQNO=0
SCREENS_TOTAL=0
SCREENS_PASSED=0
EXTRA_LINES=()
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
STOP_REASON=""
RESTORE_STATUS="ok"
CRASH_BASELINE=""
DEADLINE_AT=0
TAP_X=""
TAP_Y=""

DEFAULT_IDENTITY='sys.boot_completed=1;ro.boot.slot_suffix=_a;ro.build.fingerprint=Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys;ro.debuggable=0;ro.force.debuggable=0;ro.adb.secure=1;ro.boot.veritymode=disabled;getenforce=Enforcing;shell_uid=2000'

usage() {
	cat <<'EOF'
android-firstboot.sh — Android ZUXOS 首启/开机向导 L0 夹具（host-only 入口；不切槽）

usage: android-firstboot.sh <pre|run|post|collect> [选项]

选项：
  --evidence-dir DIR    证据目录（默认 Android/reports/artifacts/android-zuxos-firstboot-fixture-<UTC>）
  --dry-run             只打印将下发的命令（不碰设备、不建目录、不取锁）
  --serial SN           目标串号（覆盖 ELDEN_SERIAL；默认 HA2EXB0E；空值 ⇒ rc=2）
  --yes                 确认执行（真实相位必需；无 --yes ⇒ rc=3）
  --collect             只读采样模式（= collect 相位；不点按）
  --collect-samples N   collect 采样次数（默认 1）
  --scene FILE          场景 tsv（默认 Android/scripts/fixture/android-firstboot-scene.tsv）
  --step-deadline SEC   单步墙钟上限（超时 ⇒ rc=8）
  --wait-boot SEC       sys.boot_completed 等待预算（默认 240）
  --no-negatives        跳过阴性 N2/N3（默认执行）
  -h, --help            本帮助

相位说明：
  pre     Linux b 只读基线（who/slot/uname/qbootctl/boot_b/misc/linux17 头部 sha）
  run     Android a：归属门禁 → 组A → 逐屏驱动 → 阴性 → 清理读回
  post    Linux b 读回并与 pre 比对（restore=ok|diff）
  collect 只 dump 不点（供回填 scene tsv 锚点）

退出码：0 ok / 1 FAIL / 2 用法 / 3 需 --yes / 4 身份不符 / 5 归属不符 /
        6 前置不符(含 BLOCKED) / 7 STOP(recovery/崩溃) / 8 TIMEOUT
EOF
}

# ---------- 通用小工具 ----------
next_seq() {
	SEQNO=$((SEQNO + 1))
	printf '%02d' "$SEQNO"
}

param_get() { # <params> <key> [default]
	local p=$1 k=$2 d=${3:-} v
	v=$(printf '%s\n' "$p" | tr ';' '\n' | awk -F= -v k="$k" '$1==k { sub(/^[^=]*=/, ""); print; exit }')
	printf '%s' "${v:-$d}"
}

scene_rows() { # <phase>
	awk -F'\t' -v phase="$1" '
		/^#/ { next }
		NF < 14 { next }
		$1 == "id" { next }
		$3 == phase { print }
	' "$SCENE"
}

scene_identity_props() {
	local p
	p=$(awk -F'\t' '$1 == "A" { print $12 }' "$SCENE")
	if [ -z "$p" ] || [ "$p" = "-" ]; then p=$DEFAULT_IDENTITY; fi
	printf '%s' "$p"
}

setup_evidence() {
	mkdir -p "$EV/logs" "$EV/ui" "$EV/screens" "$EV/video" "$EV/hil" || exit 1
	printf 'seq\tphase\tstep\taction\ttime\tfile\tsha256\tbytes\n' >"$EV/MANIFEST.tsv"
	: >"$EV/cmd.log"
	printf 'hil:unexecuted — 本夹具只跑 L0；P2 相机/HID 未启用（草案 §8/§12）\n' >"$EV/hil/README"
	printf 'scrcpy 录屏为 P1 可选件，未启用（缺件 SKIP；草案 §5/§13 P1-2）\n' >"$EV/video/README"
	FIX_CMD_LOG="$EV/cmd.log"
	FIX_WHO_LOG="$EV/logs/who.log"
	export FIX_CMD_LOG FIX_WHO_LOG
	CRASH_BASELINE="$EV/logs/logcat-crash-baseline.log"
}

manifest_row() { # <phase> <step> <action> <file>
	local phase=$1 step=$2 action=$3 file=$4 rel sum="-" bytes="-"
	rel=${file#"$EV"/}
	if [ -f "$file" ]; then
		sum=$(sha256sum "$file" | cut -c1-64)
		bytes=$(wc -c <"$file" | tr -d ' ')
	fi
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(next_seq)" "$phase" "$step" "$action" \
		"$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$rel" "$sum" "$bytes" >>"$EV/MANIFEST.tsv"
}

write_summary() { # <rc>
	local rc=${1:-0} l
	{
		printf 'phase=%s\n' "$PHASE"
		printf 'fixture=android-firstboot\n'
		printf 'layer=L0\n'
		printf 'hil:unexecuted\n'
		printf 'serial=%s\n' "$S"
		printf 'screens_passed=%s/%s\n' "$SCREENS_PASSED" "$SCREENS_TOTAL"
		for l in ${EXTRA_LINES[@]+"${EXTRA_LINES[@]}"}; do
			printf '%s\n' "$l"
		done
		printf 'restore=%s\n' "$RESTORE_STATUS"
		printf 'stop_reason=%s\n' "$STOP_REASON"
		printf 'unresolved=anchors_uncalibrated;scrcpy;tesseract;linux17-head-sha\n'
		printf 'rc=%s\n' "$rc"
	} >"$EV/summary.txt"
}

step_fail() { # <id> <reason>
	[ -n "$STOP_REASON" ] || STOP_REASON="step $1: $2"
	EXTRA_LINES+=("step:$1=FAIL:$2")
	printf 'FAIL step %s: %s\n' "$1" "$2" >&2
	return 1
}

# ---------- 时间预算（--step-deadline） ----------
deadline_start() {
	local d=$STEP_DEADLINE
	if [ "$d" -gt 0 ] 2>/dev/null; then
		DEADLINE_AT=$(($(date +%s) + d))
	else
		DEADLINE_AT=0
	fi
}
deadline_check() {
	if [ "${DEADLINE_AT:-0}" -gt 0 ] && [ "$(date +%s)" -ge "$DEADLINE_AT" ]; then
		return 8
	fi
	return 0
}

# ---------- adb 采集原语 ----------
settings_get() { # <namespace/key>
	adbd shell "settings get ${1%%/*} ${1#*/}" 2>/dev/null | tr -d '\r' | head -1
}

anchor_hit() { # <xml> <re>
	python3 "$UI_ANCHOR" hits "$1" "$2" >/dev/null 2>&1
}

anchor_match() { # <xml> <re>
	python3 "$UI_ANCHOR" match "$1" "$2" 2>/dev/null
}

tap_anchor_in_xml() { # <xml> <re> → 设置 TAP_X/TAP_Y
	local out
	out=$(anchor_match "$1" "$2") || return 1
	TAP_X=$(printf '%s\n' "$out" | awk '{print $1}')
	TAP_Y=$(printf '%s\n' "$out" | awk '{print $2}')
	[ -n "$TAP_X" ] && [ -n "$TAP_Y" ] || return 1
	return 0
}

screencap() { # <out_png>
	adbd exec-out screencap -p >"$1" 2>/dev/null || true
	[ -s "$1" ] || return 1
	return 0
}

dump_ui() { # <out_xml> <step_id>
	local out=$1 step=$2 try=1 dumpout log
	log="$EV/logs/step-${step}.log"
	while [ "$try" -le 3 ]; do
		dumpout=$(adbd shell 'uiautomator dump /sdcard/window_dump.xml' 2>&1 | tr -d '\r')
		printf '[dump try %d] %s\n' "$try" "$dumpout" >>"$log" 2>/dev/null || true
		case "$dumpout" in
			*"could not get idle state"*)
				sleep 1
				try=$((try + 1))
				continue
				;;
		esac
		adbd exec-out cat /sdcard/window_dump.xml >"$out" 2>/dev/null
		if [ -s "$out" ] && grep -q '<hierarchy' "$out" 2>/dev/null; then
			return 0
		fi
		sleep 1
		try=$((try + 1))
	done
	return 1
}

capture_focus() { # <out_file>
	local out=$1
	: >"$out"
	adbd shell 'dumpsys window windows' 2>/dev/null | tr -d '\r' | grep -E 'mCurrentFocus|mFocusedApp' >>"$out" || true
	adbd shell 'dumpsys activity activities' 2>/dev/null | tr -d '\r' | grep -E 'mResumedActivity|ResumedActivity' >>"$out" || true
	[ -n "${EV:-}" ] && cat "$out" >>"$EV/logs/dumpsys-focus.log" 2>/dev/null
	return 0
}

focus_matches() { # <file> <re>
	grep -Eq "$2" "$1" 2>/dev/null
}

png_diff_ratio() { # <a.png> <b.png>
	if [ "$(sha256sum "$1" | cut -c1-64)" = "$(sha256sum "$2" | cut -c1-64)" ]; then
		echo 0.000000
		return 0
	fi
	python3 "$PNG_DIFF" "$1" "$2" 2>/dev/null || echo 1.000000
}

# ---------- 锁 / 门禁 / 身份 ----------
ensure_lock() {
	local st
	if [ -x "$LOCK_TOOL" ]; then
		st=$("$LOCK_TOOL" --status 2>&1) || true
		printf '%s\n' "$st" >>"$EV/logs/precheck.log"
		case "$st" in
			free*) : ;;
			*)
				echo "fixture: 前置不符：device lock 非 free：$st" >&2
				STOP_REASON="lock_busy"
				return 6
				;;
		esac
	fi
	# shellcheck source=/dev/null
	. "$ROOT/device/scripts/lib-device-lock.sh"
	device_lock_acquire || return 6
	[ -f "$(device_lock_path)" ] && printf 'holder pid=%s cmd=%s\n' "$$" "android-firstboot.sh $PHASE" >"$(device_lock_path)" 2>/dev/null || true
	return 0
}

assert_identity() { # <label> <out_log>
	local label=$1 out=$2 specs spec k expect got rc=0 oldifs
	specs=$(scene_identity_props)
	: >"$out"
	printf '# identity assert (%s) %s\n' "$label" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >>"$out"
	oldifs=$IFS
	IFS=';'
	for spec in $specs; do
		[ -n "$spec" ] || continue
		k=${spec%%=*}
		expect=${spec#*=}
		case "$k" in
			getenforce) got=$(adbd shell 'getenforce' 2>/dev/null | tr -d '\r' | head -1) ;;
			shell_uid) got=$(adbd shell 'id -u' 2>/dev/null | tr -d '\r' | head -1) ;;
			*) got=$(adbd shell "getprop $k" 2>/dev/null | tr -d '\r' | head -1) ;;
		esac
		printf '%s=%s (expect %s)\n' "$k" "$got" "$expect" >>"$out"
		if [ "$got" != "$expect" ]; then rc=4; fi
	done
	IFS=$oldifs
	return $rc
}

take_begin_snapshot() {
	local k
	: >"$EV/logs/settings-begin.txt"
	for k in global/device_provisioned secure/user_setup_complete global/development_settings_enabled global/adb_enabled; do
		printf '%s=%s\n' "$k" "$(settings_get "$k")" >>"$EV/logs/settings-begin.txt"
	done
	adbd shell 'ls -la /data/local/tmp/' 2>/dev/null | tr -d '\r' >"$EV/logs/tmp-begin.txt" || true
	adbd logcat -d -b crash -v threadtime >"$CRASH_BASELINE" 2>/dev/null || true
}

post_asserts() { # <id> <xml> <next> <efocus> <exml> <eset> <log>
	local id=$1 xml=$2 next=$3 efocus=$4 exml=$5 eset=$6 log=$7 f spec k v got oldifs
	if [ "$next" != "-" ]; then
		anchor_hit "$xml" "$next" || {
			printf 'next anchor miss /%s/\n' "$next" >>"$log"
			return 1
		}
	fi
	if [ "$efocus" != "-" ]; then
		f="$EV/logs/focus-${id}.tmp"
		capture_focus "$f"
		focus_matches "$f" "$efocus" || {
			printf 'focus miss /%s/\n' "$efocus" >>"$log"
			cat "$f" >>"$log"
			return 1
		}
	fi
	if [ "$exml" != "-" ]; then
		anchor_hit "$xml" "$exml" || {
			printf 'xml expect miss /%s/\n' "$exml" >>"$log"
			return 1
		}
	fi
	if [ "$eset" != "-" ]; then
		oldifs=$IFS
		IFS=';'
		for spec in $eset; do
			[ -n "$spec" ] || continue
			k=${spec%%=*}
			v=${spec#*=}
			got=$(settings_get "$k")
			printf 'settings %s=%s (expect %s)\n' "$k" "$got" "$v" >>"$log"
			if [ "$got" != "$v" ]; then
				IFS=$oldifs
				return 1
			fi
		done
		IFS=$oldifs
	fi
	return 0
}

# ---------- 逐屏驱动 ----------
do_step_row() { # id screen anchor tap next action efocus exml eset eprop params
	local id=$1 screen=$2 anchor=$3 tap=$4 next=$5 action=$6 efocus=$7 exml=$8 eset=$9 eprop=${10} params=${11}
	local seq xml before after log max_taps i cur f pid size W H lpkg sw ratio dmin
	local x1 y1 x2 y2 dur p_x1 p_y1 p_x2 p_y2 oldifs new
	seq=$(next_seq)
	xml="$EV/ui/${seq}-${screen}.xml"
	log="$EV/logs/step-${id}.log"
	before="$EV/screens/${seq}-${screen}-before.png"
	after="$EV/screens/${seq}-${screen}-after.png"
	: >"$log"
	printf '== step %s action=%s screen=%s ==\n' "$id" "$action" "$screen" >>"$log"
	deadline_start

	dump_ui "$xml" "$id" || {
		step_fail "$id" "uiautomator dump 3 次失败"
		return 1
	}
	deadline_check || {
		step_fail "$id" "step-deadline 超时"
		return 8
	}
	anchor_hit "$xml" "$anchor" || {
		step_fail "$id" "当前屏锚点未命中 /$anchor/"
		return 1
	}

	case "$action" in
		start|tap|launch_app)
			screencap "$before" && manifest_row run "$id" screencap "$before"
			if tap_anchor_in_xml "$xml" "$tap"; then
				adbd shell "input tap $TAP_X $TAP_Y" >>"$log" 2>&1
				printf 'tap %s %s\n' "$TAP_X" "$TAP_Y" >>"$log"
				sleep "$SETTLE"
			elif [ "$action" = start ]; then
				printf 'tap skipped: /%s/ 未命中（默认项/已配置）\n' "$tap" >>"$log"
			else
				# §6.1：未命中先试一次提示键再重 dump；仍无命中不盲点
				adbd shell 'input keyevent KEYCODE_DPAD_DOWN' >>"$log" 2>&1
				sleep "$SETTLE"
				xml="$EV/ui/${seq}-${screen}-hint.xml"
				dump_ui "$xml" "$id" || {
					step_fail "$id" "hint 后 dump 失败"
					return 1
				}
				if tap_anchor_in_xml "$xml" "$tap"; then
					adbd shell "input tap $TAP_X $TAP_Y" >>"$log" 2>&1
					printf 'tap(hint) %s %s\n' "$TAP_X" "$TAP_Y" >>"$log"
					sleep "$SETTLE"
				else
					step_fail "$id" "tap 锚点未命中 /$tap/（不盲点）"
					return 1
				fi
			fi
			deadline_check || {
				step_fail "$id" "step-deadline 超时"
				return 8
			}
			dump_ui "$after" "$id" || {
				step_fail "$id" "after dump 失败"
				return 1
			}
			post_asserts "$id" "$after" "$next" "$efocus" "$exml" "$eset" "$log" || {
				step_fail "$id" "post 断言未过（next/focus/xml/settings）"
				return 1
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			;;
		tap_until)
			max_taps=$(param_get "$params" max_taps 3)
			cur=$xml
			i=1
			while [ "$i" -le "$max_taps" ]; do
				tap_anchor_in_xml "$cur" "$tap" || {
					step_fail "$id" "tap 锚点未命中 /$tap/（第 $i 次）"
					return 1
				}
				adbd shell "input tap $TAP_X $TAP_Y" >>"$log" 2>&1
				printf 'tap[%d] %s %s\n' "$i" "$TAP_X" "$TAP_Y" >>"$log"
				sleep "$SETTLE"
				deadline_check || {
					step_fail "$id" "step-deadline 超时"
					return 8
				}
				after="$EV/ui/${seq}-${screen}-try${i}.xml"
				dump_ui "$after" "$id" || {
					step_fail "$id" "dump 失败（第 $i 次）"
					return 1
				}
				if [ "$next" != "-" ] && anchor_hit "$after" "$next"; then break; fi
				cur=$after
				i=$((i + 1))
			done
			[ "$i" -le "$max_taps" ] || {
				step_fail "$id" "tap_until ${max_taps} 次仍未到下一屏 /$next/"
				return 1
			}
			post_asserts "$id" "$after" "-" "$efocus" "$exml" "$eset" "$log" || {
				step_fail "$id" "post 断言未过"
				return 1
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			;;
		tap_then_home)
			screencap "$before" && manifest_row run "$id" screencap "$before"
			tap_anchor_in_xml "$xml" "$tap" || {
				step_fail "$id" "tap 锚点未命中 /$tap/"
				return 1
			}
			adbd shell "input tap $TAP_X $TAP_Y" >>"$log" 2>&1
			printf 'tap %s %s\n' "$TAP_X" "$TAP_Y" >>"$log"
			sleep "$SETTLE"
			deadline_check || {
				step_fail "$id" "step-deadline 超时"
				return 8
			}
			dump_ui "$after" "$id" || {
				step_fail "$id" "after dump 失败"
				return 1
			}
			post_asserts "$id" "$after" "$next" "$efocus" "$exml" "$eset" "$log" || {
				step_fail "$id" "post 断言未过"
				return 1
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			adbd shell 'input keyevent KEYCODE_HOME' >>"$log" 2>&1
			sleep "$SETTLE"
			dump_ui "$EV/ui/${seq}-${screen}-home.xml" "$id" || {
				step_fail "$id" "HOME 后 dump 失败"
				return 1
			}
			;;
		tap_then_back)
			screencap "$before" && manifest_row run "$id" screencap "$before"
			tap_anchor_in_xml "$xml" "$tap" || {
				step_fail "$id" "tap 锚点未命中 /$tap/"
				return 1
			}
			adbd shell "input tap $TAP_X $TAP_Y" >>"$log" 2>&1
			printf 'tap %s %s\n' "$TAP_X" "$TAP_Y" >>"$log"
			sleep "$SETTLE"
			deadline_check || {
				step_fail "$id" "step-deadline 超时"
				return 8
			}
			dump_ui "$after" "$id" || {
				step_fail "$id" "after dump 失败"
				return 1
			}
			post_asserts "$id" "$after" "$next" "$efocus" "$exml" "$eset" "$log" || {
				step_fail "$id" "post 断言未过"
				return 1
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			adbd shell 'input keyevent KEYCODE_BACK' >>"$log" 2>&1
			sleep "$SETTLE"
			dump_ui "$EV/ui/${seq}-${screen}-back.xml" "$id" || {
				step_fail "$id" "BACK 后 dump 失败"
				return 1
			}
			anchor_hit "$EV/ui/${seq}-${screen}-back.xml" "$anchor" || {
				step_fail "$id" "BACK 后未回到原屏 /$anchor/"
				return 1
			}
			;;
		desktop_swipe_assert)
			f="$EV/logs/focus-${id}.tmp"
			capture_focus "$f"
			focus_matches "$f" "$efocus" || {
				step_fail "$id" "桌面焦点未命中 /$efocus/"
				return 1
			}
			lpkg=$(param_get "$params" launcher_pkg com.android.launcher3)
			pid=$(adbd shell "pidof $lpkg" 2>/dev/null | tr -d '\r' | head -1)
			printf 'pidof %s=%s\n' "$lpkg" "${pid:-<empty>}" >>"$log"
			[ -n "$pid" ] || {
				step_fail "$id" "launcher 进程不在（pidof $lpkg 空）"
				return 1
			}
			adbd logcat -d -b main -v threadtime >"$EV/logs/logcat-main.log" 2>/dev/null || true
			if grep -Eq 'ANR in' "$EV/logs/logcat-main.log" 2>/dev/null; then
				step_fail "$id" "logcat main 有 ANR in"
				return 1
			fi
			size=$(adbd shell 'wm size' 2>/dev/null | tr -d '\r' | sed -n 's/.*Physical size: \([0-9]*\)x\([0-9]*\).*/\1 \2/p' | head -1)
			set -- $size
			W=${1:-3040}
			H=${2:-1902}
			sw=$(param_get "$params" swipe "50,50,25,50,300")
			oldifs=$IFS
			IFS=',' read -r p_x1 p_y1 p_x2 p_y2 dur <<<"$sw"
			IFS=$oldifs
			x1=$((W * ${p_x1:-50} / 100))
			y1=$((H * ${p_y1:-50} / 100))
			x2=$((W * ${p_x2:-25} / 100))
			y2=$((H * ${p_y2:-50} / 100))
			dur=${dur:-300}
			screencap "$before" && manifest_row run "$id" screencap "$before"
			adbd shell "input swipe $x1 $y1 $x2 $y2 $dur" >>"$log" 2>&1
			printf 'swipe %s %s %s %s %s\n' "$x1" "$y1" "$x2" "$y2" "$dur" >>"$log"
			sleep "$SETTLE"
			deadline_check || {
				step_fail "$id" "step-deadline 超时"
				return 8
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			ratio=$(png_diff_ratio "$before" "$after")
			dmin=$(param_get "$params" diff_min 0.0001)
			printf 'desktop swipe diff ratio=%s (min %s)\n' "$ratio" "$dmin" >>"$log"
			awk -v r="$ratio" -v m="$dmin" 'BEGIN { exit !(r + 0 >= m + 0) }' || {
				step_fail "$id" "swipe 前后帧差 ${ratio} < ${dmin}"
				return 1
			}
			adbd logcat -d -b events -v threadtime >"$EV/logs/logcat-events.log" 2>/dev/null || true
			;;
		open_dev_options)
			adbd shell 'am start -a android.settings.APPLICATION_DEVELOPMENT_SETTINGS' >>"$log" 2>&1
			sleep "$S9_SETTLE"
			deadline_check || {
				step_fail "$id" "step-deadline 超时"
				return 8
			}
			dump_ui "$after" "$id" || {
				step_fail "$id" "after dump 失败"
				return 1
			}
			screencap "$after" && manifest_row run "$id" screencap "$after"
			post_asserts "$id" "$after" "$next" "$efocus" "$exml" "$eset" "$log" || {
				step_fail "$id" "焦点断言未过"
				return 1
			}
			pid=$(adbd shell 'pidof com.android.settings' 2>/dev/null | tr -d '\r' | head -1)
			printf 'pidof com.android.settings=%s\n' "${pid:-<empty>}" >>"$log"
			[ -n "$pid" ] || {
				EXTRA_LINES+=("assert:no_crash=FAIL")
				step_fail "$id" "com.android.settings 进程已死"
				return 7
			}
			adbd logcat -d -b crash -v threadtime >"$EV/logs/logcat-crash.log" 2>/dev/null || true
			new=$(fix_logcat_new_lines "$EV/logs/logcat-crash.log" "$CRASH_BASELINE" | fix_filter_logcat_noise)
			printf '%s\n' "$new" >"$EV/logs/step-${id}-crash-new.log"
			if printf '%s\n' "$new" | grep -Eq 'FATAL EXCEPTION|RuntimeException: failed to set system property|Process: com\.android\.settings'; then
				printf 'STOP: crash signature (12-25 regression)\n' >>"$log"
				cp "$EV/logs/logcat-crash.log" "$EV/logs/step-${id}-crash-full.log" 2>/dev/null || true
				EXTRA_LINES+=("assert:no_crash=FAIL")
				step_fail "$id" "12-25 崩溃签名（logcat crash 增量命中）"
				return 7
			fi
			EXTRA_LINES+=("assert:no_crash=PASS")
			adbd shell 'input keyevent KEYCODE_BACK' >>"$log" 2>&1
			sleep "$SETTLE"
			adbd shell 'input keyevent KEYCODE_HOME' >>"$log" 2>&1
			sleep "$SETTLE"
			dump_ui "$EV/ui/${seq}-${screen}-back-home.xml" "$id" || true
			;;
		*)
			step_fail "$id" "未知 action=$action（scene tsv 解析拒绝）"
			return 2
			;;
	esac

	SCREENS_PASSED=$((SCREENS_PASSED + 1))
	EXTRA_LINES+=("step:${id}=PASS")
	manifest_row run "$id" step "$log"
	return 0
}

do_negative_row() { # id screen anchor action params
	local id=$1 screen=$2 anchor=$3 action=$4 params=$5
	local seq xml before after log ratio dmax f1 f2 out bx by w fb fa
	deadline_start
	seq=$(next_seq)
	log="$EV/logs/step-${id}.log"
	: >"$log"
	printf '== negative %s action=%s ==\n' "$id" "$action" >>"$log"
	xml="$EV/ui/${seq}-${id}-before.xml"
	dump_ui "$xml" "$id" || {
		step_fail "$id" "dump 失败"
		return 1
	}
	anchor_hit "$xml" "$anchor" || {
		step_fail "$id" "阴性基线锚点未命中 /$anchor/"
		return 1
	}
	f1="$EV/logs/focus-${id}-before.tmp"
	capture_focus "$f1"
	before="$EV/screens/${seq}-${id}-before.png"
	screencap "$before" && manifest_row run "$id" screencap "$before"
	case "$action" in
		negative_blank_tap)
			out=$(python3 "$UI_ANCHOR" blank "$xml" 2>/dev/null) || {
				EXTRA_LINES+=("negative:$id=SKIP")
				printf 'no clickable=false blank node → SKIP\n' >>"$log"
				return 0
			}
			bx=$(printf '%s\n' "$out" | awk '{print $1}')
			by=$(printf '%s\n' "$out" | awk '{print $2}')
			printf 'blank tap %s %s\n' "$bx" "$by" >>"$log"
			adbd shell "input tap $bx $by" >>"$log" 2>&1
			sleep "$SETTLE"
			;;
		negative_wait_no_input)
			if [ -n "$NEG_WAIT_ENV" ]; then
				w=$NEG_WAIT_ENV
			else
				w=$(param_get "$params" wait "$NEG_WAIT")
			fi
			printf 'wait_no_input %ss\n' "$w" >>"$log"
			sleep "$w"
			;;
		*)
			step_fail "$id" "未知 negative action=$action"
			return 2
			;;
	esac
	deadline_check || {
		step_fail "$id" "step-deadline 超时"
		return 8
	}
	after="$EV/ui/${seq}-${id}-after.xml"
	dump_ui "$after" "$id" || {
		step_fail "$id" "after dump 失败"
		return 1
	}
	f2="$EV/logs/focus-${id}-after.tmp"
	capture_focus "$f2"
	anchor_hit "$after" "$anchor" || {
		step_fail "$id" "阴性后当前屏锚点改变 /$anchor/"
		return 1
	}
	fb=$(grep -m1 'mCurrentFocus' "$f1" 2>/dev/null || true)
	fa=$(grep -m1 'mCurrentFocus' "$f2" 2>/dev/null || true)
	if [ "$fb" != "$fa" ]; then
		step_fail "$id" "阴性后 mCurrentFocus 改变（$fb -> $fa）"
		return 1
	fi
	screencap "$after" && manifest_row run "$id" screencap "$after"
	ratio=$(png_diff_ratio "$before" "$after")
	dmax=$(param_get "$params" diff_max 0.001)
	printf 'negative %s diff ratio=%s (max %s)\n' "$id" "$ratio" "$dmax" >>"$log"
	awk -v r="$ratio" -v m="$dmax" 'BEGIN { exit !(r + 0 <= m + 0) }' || {
		step_fail "$id" "阴性后画面变化 ${ratio} > ${dmax}（若为自动前进 ⇒ 首轮校准口径）"
		return 1
	}
	EXTRA_LINES+=("negative:${id}=PASS")
	manifest_row run "$id" negative "$log"
	return 0
}

do_restore_row() { # id action params
	local id=$1 action=$2 params=$3
	local text="$EV/logs/restore-run.txt" lsout lsrc key orig now bad=0
	: >"$text"
	printf '# restore run cleanup %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >>"$text"
	adbd shell 'rm -f /sdcard/window_dump.xml' >>"$text" 2>&1 || true
	lsout=$(adbd shell 'ls /sdcard/window_dump.xml' 2>&1)
	lsrc=$?
	lsout=$(printf '%s' "$lsout" | tr -d '\r')
	printf 'window_dump_ls_rc=%s\n' "$lsrc" >>"$text"
	printf 'window_dump_ls=%s\n' "$lsout" >>"$text"
	if [ "$lsrc" = 0 ] && printf '%s' "$lsout" | grep -q '/sdcard/window_dump.xml' && ! printf '%s' "$lsout" | grep -q 'No such file'; then
		printf 'window_dump=present\n' >>"$text"
		bad=1
	else
		printf 'window_dump=absent\n' >>"$text"
	fi
	adbd shell 'ls -la /data/local/tmp/' 2>/dev/null | tr -d '\r' >"$EV/logs/tmp-end.txt" || true
	if [ -f "$EV/logs/tmp-begin.txt" ] && ! diff -q "$EV/logs/tmp-begin.txt" "$EV/logs/tmp-end.txt" >/dev/null 2>&1; then
		printf 'tmp_residual=diff\n' >>"$text"
		bad=1
	else
		printf 'tmp_residual=none\n' >>"$text"
	fi
	: >"$EV/logs/settings.txt"
	while IFS='=' read -r key orig; do
		[ -n "$key" ] || continue
		now=$(settings_get "$key")
		printf '%s begin=%s end=%s\n' "$key" "$orig" "$now" >>"$EV/logs/settings.txt"
		printf 'settings %s begin=%s end=%s\n' "$key" "$orig" "$now" >>"$text"
		case "$key" in
			global/device_provisioned | secure/user_setup_complete)
				if [ "$now" = "$orig" ] || { [ "$orig" = "0" ] && [ "$now" = "1" ]; }; then :; else bad=1; fi
				;;
			*) [ "$now" = "$orig" ] || bad=1 ;;
		esac
	done <"$EV/logs/settings-begin.txt"
	if ! assert_identity "run-post" "$EV/logs/precheck-post.log"; then
		printf 'identity_reread=FAIL\n' >>"$text"
		bad=1
	else
		printf 'identity_reread=ok\n' >>"$text"
	fi
	if [ "$bad" = 1 ]; then
		RESTORE_STATUS="diff"
		printf 'restore=diff\n' >>"$text"
		manifest_row run "$id" restore "$text"
		step_fail "$id" "清理读回有残留/非预期 delta（restore=diff）"
		return 1
	fi
	printf 'restore=ok\n' >>"$text"
	RESTORE_STATUS="ok"
	manifest_row run "$id" restore "$text"
	return 0
}

run_scene() {
	local id kind phase screen anchor tap next action efocus exml eset eprop params notes rc
	while IFS=$'\t' read -r id kind phase screen anchor tap next action efocus exml eset eprop params notes; do
		[ -n "$id" ] || continue
		case "$kind" in
			identity) continue ;;
			step)
				SCREENS_TOTAL=$((SCREENS_TOTAL + 1))
				do_step_row "$id" "$screen" "$anchor" "$tap" "$next" "$action" "$efocus" "$exml" "$eset" "$eprop" "$params"
				rc=$?
				[ "$rc" = 0 ] && continue
				return "$rc"
				;;
			negative)
				[ "$NEGATIVES" = 1 ] || continue
				do_negative_row "$id" "$screen" "$anchor" "$action" "$params"
				rc=$?
				[ "$rc" = 0 ] && continue
				return "$rc"
				;;
			restore)
				do_restore_row "$id" "$action" "$params"
				rc=$?
				[ "$rc" = 0 ] && continue
				return "$rc"
				;;
		esac
	done < <(scene_rows run)
	return 0
}

# ---------- collect ----------
collect_pass() {
	local i=1 seq
	while [ "$i" -le "$COLLECT_SAMPLES" ]; do
		seq=$(next_seq)
		dump_ui "$EV/ui/collect-${seq}.xml" "collect-${seq}" || true
		screencap "$EV/screens/collect-${seq}.png" && manifest_row collect "collect-${seq}" screencap "$EV/screens/collect-${seq}.png"
		python3 "$UI_ANCHOR" texts "$EV/ui/collect-${seq}.xml" >"$EV/logs/collect-${seq}-texts.txt" 2>/dev/null || true
		capture_focus "$EV/logs/collect-${seq}-focus.tmp"
		adbd shell 'pm list packages' 2>/dev/null | tr -d '\r' | grep -i -E 'setup|wizard|zui' >"$EV/logs/packages-setupwizard.txt" || true
		manifest_row collect "collect-${seq}" dump "$EV/ui/collect-${seq}.xml"
		i=$((i + 1))
		if [ "$i" -le "$COLLECT_SAMPLES" ]; then sleep 2; fi
	done
	EXTRA_LINES+=("collect=done")
	write_summary 0
	return 0
}

# ---------- Linux 侧快照（pre/post） ----------
snapshot_linux() { # <outfile>
	local out=$1 remote rc=0
	printf '# restore snapshot %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >"$out"
	remote='echo "uname_r=$(uname -r)"; echo "qbootctl=$(qbootctl -a 2>/dev/null | head -1)"; echo "boot_b_sha=$(sha256sum /dev/disk/by-partlabel/boot_b 2>/dev/null | cut -c1-64)"; echo "misc_head4k_sha=$(dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum | cut -c1-64)"; echo "linux17_head_sha=$(dd if=/dev/disk/by-partlabel/linux17 bs=1M count=16 2>/dev/null | sha256sum | cut -c1-64)"; echo "linux17_fs_id=$(blkid -s UUID -o value /dev/disk/by-partlabel/linux17 2>/dev/null):$(blockdev --getsize64 /dev/disk/by-partlabel/linux17 2>/dev/null)"; echo "drm_dpms=$(cat /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | head -1)"; echo "bl_power=$(cat /sys/class/backlight/*/bl_power 2>/dev/null | head -1)"; echo "actual_brightness=$(cat /sys/class/backlight/*/actual_brightness 2>/dev/null | head -1)"; U=1001; H=$(getent passwd $U 2>/dev/null | cut -d: -f6); echo "idle_delay=$(setpriv --reuid=$U --regid=$U --init-groups env HOME=${H:-/run/user/$U} XDG_RUNTIME_DIR=/run/user/$U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus gsettings get org.gnome.desktop.session idle-delay 2>/dev/null | head -1)"'
	fix_log "host device-ctl ssh <restore snapshot>"
	if [ ! -x "$FIX_DEVICE_CTL" ]; then
		printf 'device-ctl absent: %s\n' "$FIX_DEVICE_CTL" >>"$out"
		return 1
	fi
	"$FIX_DEVICE_CTL" ssh "$remote" 2>&1 | tr -d '\r' >>"$out" || rc=1
	return $rc
}

run_slot_status() {
	local out="$EV/logs/slot-status.log"
	fix_log "host slot-switch.sh status (SER=$S)"
	if [ -x "$SLOT_SWITCH" ]; then
		SER="$S" "$SLOT_SWITCH" status >"$out" 2>&1 || true
	else
		printf 'slot-switch.sh absent: %s\n' "$SLOT_SWITCH" >"$out"
	fi
	manifest_row "$PHASE" "slot-status" host "$out"
}

snap_get() { # <file> <key>
	sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1 | tr -d '\r'
}

compare_snapshot() { # <pre> <post>
	local pre=$1 post=$2 bad=0 params
	local u_pre u_post qb_pre qb_post b_pre b_post m_pre m_post l_pre l_post f_pre f_post
	local uname_re1 uname_re2 qb_re b_prefix b_suffix m_prefix
	params=$(awk -F'\t' '$1 == "R2" && $3 == "post" { print $13 }' "$SCENE")
	uname_re1=$(param_get "$params" uname_re vk189)
	uname_re2=$(param_get "$params" uname_re2 g0c176e8fd5eb)
	qb_re=$(param_get "$params" qbootctl_re _b)
	b_prefix=$(param_get "$params" boot_b_sha_prefix d7265948)
	b_suffix=$(param_get "$params" boot_b_sha_suffix e46b41)
	m_prefix=$(param_get "$params" misc_head4k_sha_prefix 8ac9baa0)
	u_pre=$(snap_get "$pre" uname_r)
	u_post=$(snap_get "$post" uname_r)
	qb_pre=$(snap_get "$pre" qbootctl)
	qb_post=$(snap_get "$post" qbootctl)
	b_pre=$(snap_get "$pre" boot_b_sha)
	b_post=$(snap_get "$post" boot_b_sha)
	m_pre=$(snap_get "$pre" misc_head4k_sha)
	m_post=$(snap_get "$post" misc_head4k_sha)
	l_pre=$(snap_get "$pre" linux17_head_sha)
	l_post=$(snap_get "$post" linux17_head_sha)
	f_pre=$(snap_get "$pre" linux17_fs_id)
	f_post=$(snap_get "$post" linux17_fs_id)
	{
		printf 'compare uname pre=%s post=%s (expect equal; *%s* & *%s*)\n' "$u_pre" "$u_post" "$uname_re1" "$uname_re2"
		printf 'compare qbootctl pre=%s post=%s (expect *%s*)\n' "$qb_pre" "$qb_post" "$qb_re"
		printf 'compare boot_b_sha pre=%s post=%s (expect %s*...*%s)\n' "$b_pre" "$b_post" "$b_prefix" "$b_suffix"
		printf 'compare misc_head4k_sha pre=%s post=%s (expect %s*)\n' "$m_pre" "$m_post" "$m_prefix"
		printf 'compare linux17_fs_id pre=%s post=%s (expect equal)\n' "$f_pre" "$f_post"
		printf 'compare linux17_head_sha pre=%s post=%s (info only: ext4 rw root 每 boot 变化)\n' "$l_pre" "$l_post"
	} >>"$post"
	if [ -z "$u_pre" ] || [ "$u_pre" != "$u_post" ]; then printf 'mismatch: uname_r 与 pre 不等\n' >>"$post"; bad=1; fi
	case "$u_post" in *"$uname_re1"*) : ;; *) printf 'mismatch: uname_r 缺 %s\n' "$uname_re1" >>"$post"; bad=1 ;; esac
	case "$u_post" in *"$uname_re2"*) : ;; *) printf 'mismatch: uname_r 缺 %s\n' "$uname_re2" >>"$post"; bad=1 ;; esac
	case "$qb_post" in *"$qb_re"*) : ;; *) printf 'mismatch: qbootctl 非 %s\n' "$qb_re" >>"$post"; bad=1 ;; esac
	case "$b_post" in "$b_prefix"*"$b_suffix") : ;; *) printf 'mismatch: boot_b_sha 非基线 %s...%s\n' "$b_prefix" "$b_suffix" >>"$post"; bad=1 ;; esac
	case "$m_post" in "$m_prefix"*) : ;; *) printf 'mismatch: misc_head4k_sha 非基线 %s*\n' "$m_prefix" >>"$post"; bad=1 ;; esac
	if [ -z "$f_pre" ] || [ "$f_pre" != "$f_post" ] || [ "$f_pre" = ":" ]; then printf 'mismatch: linux17_fs_id 与 pre 不等/缺失（分区被格式化或身份变化）\n' >>"$post"; bad=1; fi
	if [ "$b_pre" != "$b_post" ]; then printf 'mismatch: boot_b_sha 与 pre 不等（被写？）\n' >>"$post"; bad=1; fi
	if [ "$m_pre" != "$m_post" ]; then printf 'mismatch: misc_head4k_sha 与 pre 不等\n' >>"$post"; bad=1; fi
	# 屏态字段：pre/post 均读回，非空时必须一致（与 baseline/restore 一致口径）
	local d_pre d_post i_pre i_post
	d_pre=$(snap_get "$pre" drm_dpms); d_post=$(snap_get "$post" drm_dpms)
	i_pre=$(snap_get "$pre" idle_delay); i_post=$(snap_get "$post" idle_delay)
	printf 'compare drm_dpms pre=%s post=%s (info only: post 熄屏在比对后单独断言)\n' "$d_pre" "$d_post" >>"$post"
	printf 'compare idle_delay pre=%s post=%s (expect equal)\n' "$i_pre" "$i_post" >>"$post"
	if [ -n "$i_pre" ] && [ -n "$i_post" ] && [ "$i_pre" != "$i_post" ]; then printf 'mismatch: idle_delay pre=%s post=%s\n' "$i_pre" "$i_post" >>"$post"; bad=1; fi
	return $bad
}

# ---------- 屏态终态（run：Android a 槽；post：Linux b 槽） ----------
# run 相位：Android a 槽结束时显式熄屏（KEYCODE_POWER）或确认 mWakefulness=Asleep；
# 环境不支持/字段缺失时记录 N/A + 原因（不假装已熄屏）。
android_screen_off() {
	local st wake
	st=$(adbd shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true)
	printf 'android_power_before=%s\n' "$(printf '%s' "$st" | tr '\n' ';')" >>"$EV/logs/screen-off.log"
	case "$st" in
	*Asleep*|*mScreenOn=false*) android_screen_verdict PASS "already_off"; return 0 ;;
	*Awake*|*mScreenOn=true*)
		adbd shell 'input keyevent KEYCODE_POWER' >/dev/null 2>&1 || true
		sleep 1.2
		st=$(adbd shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true)
		case "$st" in
		*Asleep*|*mScreenOn=false*) android_screen_verdict PASS "keyevent_power"; return 0 ;;
		esac
		adbd shell 'input keyevent KEYCODE_SLEEP' >/dev/null 2>&1 || true
		sleep 1.0
		st=$(adbd shell 'dumpsys power 2>/dev/null | grep -E "mWakefulness=|mScreenOn=" | head -4' 2>/dev/null | tr -d '\r' || true)
		case "$st" in
		*Asleep*|*mScreenOn=false*) android_screen_verdict PASS "keyevent_sleep"; return 0 ;;
		esac
		printf 'android_power_after=%s\n' "$(printf '%s' "$st" | tr '\n' ';')" >>"$EV/logs/screen-off.log"
		android_screen_verdict FAIL "still_awake"; return 1 ;;
		esac
	android_screen_verdict NA "dumpsys_power_unavailable"; return 0
}
android_screen_verdict() { # <verdict> <reason>
	printf 'screen_teardown=%s\nscreen_teardown_reason=%s\n' "$1" "$2" >>"$EV/logs/screen-off.log"
	EXTRA_LINES+=("screen_teardown=$1" "screen_teardown_reason=$2")
}
# post 相位：回到 Linux b 槽后统一调 fixture-screen-teardown.sh 熄屏并读回 dpms=Off
teardown_screen_linux() {
	local tdout tdrc=0
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		EXTRA_LINES+=("screen_teardown=FAIL" "screen_teardown_reason=missing-helper")
		return 4
	fi
	tdout=$(bash "$SCREEN_TEARDOWN_SH" --out "$EV" 2>&1) || tdrc=$?
	printf '%s\n' "$tdout" > "$EV/logs/screen-teardown.log"
	EXTRA_LINES+=("$(printf '%s\n' "$tdout" | grep -E '^screen_teardown=' | head -1)")
	return "$tdrc"
}

# ---------- 相位入口 ----------
main_pre() {
	local rc
	ensure_lock || {
		write_summary 6
		return 6
	}
	fix_gate_who pre || {
		rc=$?
		STOP_REASON="who_gate:$rc"
		write_summary "$rc"
		return "$rc"
	}
	run_slot_status
	snapshot_linux "$EV/logs/restore-pre.txt" || {
		STOP_REASON="snapshot_failed"
		write_summary 6
		return 6
	}
	manifest_row pre "snapshot" "restore-pre" "$EV/logs/restore-pre.txt"
	RESTORE_STATUS="ok"
	EXTRA_LINES+=("snapshot=pre_saved")
	write_summary 0
	return 0
}

main_post() {
	local rc bad=0 pre="$EV/logs/restore-pre.txt" post="$EV/logs/restore-post.txt"
	ensure_lock || {
		write_summary 6
		return 6
	}
	fix_gate_who post || {
		rc=$?
		STOP_REASON="who_gate:$rc"
		write_summary "$rc"
		return "$rc"
	}
	run_slot_status
	snapshot_linux "$post" || {
		STOP_REASON="snapshot_failed"
		RESTORE_STATUS="diff"
		write_summary 6
		return 6
	}
	manifest_row post "snapshot" "restore-post" "$post"
	if [ ! -f "$pre" ]; then
		printf 'mismatch: pre 快照缺失（%s）\n' "$pre" >>"$post"
		bad=1
	elif ! compare_snapshot "$pre" "$post"; then
		bad=1
	fi
	if [ "$bad" = 1 ]; then
		RESTORE_STATUS="diff"
		EXTRA_LINES+=("assert:restore_post=FAIL")
		STOP_REASON="restore_diff"
		write_summary 1
		return 1
	fi
	RESTORE_STATUS="ok"
	EXTRA_LINES+=("assert:restore_post=PASS")
	# post 相位收尾：回到 Linux b 槽后熄屏并读回 drm_dpms=Off
	if ! teardown_screen_linux; then
		EXTRA_LINES+=("assert:screen_teardown=FAIL")
		STOP_REASON="screen_teardown_failed"
		write_summary 1
		return 1
	fi
	EXTRA_LINES+=("assert:screen_teardown=PASS")
	write_summary 0
	return 0
}

main_run_or_collect() {
	local rc
	ensure_lock || {
		write_summary 6
		return 6
	}
	fix_gate_who "$PHASE" || {
		rc=$?
		STOP_REASON="who_gate:$rc"
		write_summary "$rc"
		return "$rc"
	}
	fix_wait_boot "$WAIT_BOOT_BUDGET" "$EV/logs/wait-boot.log" || {
		rc=$?
		STOP_REASON="wait_boot:$rc"
		write_summary "$rc"
		return "$rc"
	}
	if ! assert_identity "$PHASE" "$EV/logs/precheck.log"; then
		EXTRA_LINES+=("assert:identity=FAIL")
		STOP_REASON="identity_mismatch"
		write_summary 4
		return 4
	fi
	EXTRA_LINES+=("assert:identity=PASS")
	manifest_row "$PHASE" "identity" "assert" "$EV/logs/precheck.log"
	if [ "$PHASE" = collect ]; then
		collect_pass
		return $?
	fi
	take_begin_snapshot
	run_scene
	rc=$?
	# run 相位收尾：Android a 槽结束前显式熄屏（不把容器面留在亮屏）
	if ! android_screen_off; then
		[ "$rc" = 0 ] && rc=1
	fi
	write_summary "$rc"
	return "$rc"
}

# ---------- dry-run 计划（不碰设备、不建目录） ----------
dry_run_plan() {
	local id kind phase screen anchor tap next action efocus exml eset eprop params notes k oldifs
	printf 'phase=%s dry-run=1 serial=%s\n' "$PHASE" "$S"
	printf '# no device access: dry-run prints planned commands only\n'
	printf '# evidence-dir (not created in dry-run): %s\n' "$EV"
	case "$PHASE" in
		pre | post)
			printf '[dry-run] host device-lock.sh --status\n'
			printf '[dry-run] host device-ctl who (ELDEN_SERIAL=%s)\n' "$S"
			printf '[dry-run] host slot-switch.sh status (SER=%s)\n' "$S"
			printf '[dry-run] host device-ctl ssh <restore snapshot: uname_r / qbootctl -a / boot_b sha / misc head4k sha / linux17 head16M sha>\n'
			;;
		run | collect)
			printf '[dry-run] host device-lock.sh --status\n'
			printf '[dry-run] host device-ctl who (ELDEN_SERIAL=%s)\n' "$S"
			adbd get-state
			adbd shell 'getprop sys.boot_completed'
			while IFS=$'\t' read -r id kind phase screen anchor tap next action efocus exml eset eprop params notes; do
				[ -n "$id" ] || continue
				printf '# scene row %s kind=%s action=%s screen=%s\n' "$id" "$kind" "$action" "$screen"
				case "$kind" in
					identity)
						oldifs=$IFS
						IFS=';'
						for k in $eprop; do
							k=${k%%=*}
							case "$k" in
								getenforce) adbd shell 'getenforce' ;;
								shell_uid) adbd shell 'id -u' ;;
								*) adbd shell "getprop $k" ;;
							esac
						done
						IFS=$oldifs
						;;
					step)
						adbd shell 'uiautomator dump /sdcard/window_dump.xml'
						adbd exec-out cat /sdcard/window_dump.xml
						adbd exec-out screencap -p
						case "$action" in
							start | tap | launch_app | tap_then_home | tap_then_back | tap_until)
								adbd shell 'input tap <anchor-center-x> <anchor-center-y>'
								;;
							desktop_swipe_assert)
								adbd shell 'wm size'
								adbd logcat -d -b main -v threadtime
								adbd shell 'pidof com.android.launcher3'
								adbd shell 'input swipe <x1> <y1> <x2> <y2> 300'
								adbd logcat -d -b events -v threadtime
								;;
							open_dev_options)
								adbd shell 'am start -a android.settings.APPLICATION_DEVELOPMENT_SETTINGS'
								adbd shell 'pidof com.android.settings'
								adbd logcat -d -b crash -v threadtime
								;;
						esac
						adbd shell 'dumpsys window windows'
						adbd shell 'dumpsys activity activities'
						;;
					negative)
						adbd shell 'uiautomator dump /sdcard/window_dump.xml'
						adbd exec-out cat /sdcard/window_dump.xml
						if [ "$action" = negative_blank_tap ]; then
							adbd shell 'input tap <blank-x> <blank-y>'
						fi
						adbd exec-out screencap -p
						;;
					restore)
						adbd shell 'rm -f /sdcard/window_dump.xml'
						adbd shell 'ls /sdcard/window_dump.xml'
						adbd shell 'ls -la /data/local/tmp/'
						adbd shell 'settings get global device_provisioned'
						adbd shell 'settings get secure user_setup_complete'
						adbd shell 'settings get global development_settings_enabled'
						adbd shell 'settings get global adb_enabled'
						;;
				esac
			done < <(scene_rows "$PHASE")
			;;
	esac
	return 0
}

# ---------- 参数解析 ----------
while [ $# -gt 0 ]; do
	case "$1" in
		pre | run | post | collect) PHASE=$1 ;;
		--evidence-dir)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --evidence-dir 需要值" >&2
				exit 2
			}
			EV=$2
			shift
			;;
		--dry-run) DRY=1 ;;
		--serial)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --serial 需要值" >&2
				exit 2
			}
			SERIAL_ARG=$2
			SERIAL_SET=1
			shift
			;;
		--yes) YES=1 ;;
		--collect) PHASE=collect ;;
		--collect-samples)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --collect-samples 需要值" >&2
				exit 2
			}
			COLLECT_SAMPLES=$2
			shift
			;;
		--scene)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --scene 需要值" >&2
				exit 2
			}
			SCENE=$2
			shift
			;;
		--step-deadline)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --step-deadline 需要值" >&2
				exit 2
			}
			STEP_DEADLINE=$2
			shift
			;;
		--wait-boot)
			[ $# -ge 2 ] || {
				echo "android-firstboot.sh: --wait-boot 需要值" >&2
				exit 2
			}
			WAIT_BOOT_BUDGET=$2
			shift
			;;
		--no-negatives) NEGATIVES=0 ;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			echo "android-firstboot.sh: 未知参数 $1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

[ -n "$PHASE" ] || {
	usage >&2
	exit 2
}
case "$STEP_DEADLINE" in '' | *[!0-9]*)
	echo "android-firstboot.sh: --step-deadline 必须是非负整数" >&2
	exit 2
	;;
esac
case "$WAIT_BOOT_BUDGET" in '' | *[!0-9]*)
	echo "android-firstboot.sh: --wait-boot 必须是非负整数" >&2
	exit 2
	;;
esac
case "$COLLECT_SAMPLES" in '' | *[!0-9]* | 0)
	echo "android-firstboot.sh: --collect-samples 必须是正整数" >&2
	exit 2
	;;
esac

if [ "$SERIAL_SET" = 1 ]; then S=$SERIAL_ARG; else S=${ELDEN_SERIAL:-HA2EXB0E}; fi
fix_set_serial "$S" || exit 2
export FIX_DRY="$DRY"
export FIX_OTHER_SERIALS

if [ -z "$EV" ]; then
	EV="$ROOT/Android/reports/artifacts/android-zuxos-firstboot-fixture-$(date -u +%Y%m%dT%H%M%SZ)"
fi

if [ "$DRY" = 1 ]; then
	dry_run_plan
	exit 0
fi
if [ "$YES" != 1 ]; then
	echo "android-firstboot.sh: 需要 --yes 确认（或 --dry-run 先看计划）" >&2
	exit 3
fi
if [ ! -f "$SCENE" ]; then
	echo "android-firstboot.sh: scene 文件不存在：$SCENE" >&2
	exit 2
fi

setup_evidence

case "$PHASE" in
	pre) main_pre ;;
	post) main_post ;;
	run | collect) main_run_or_collect ;;
	*) exit 2 ;;
esac
exit $?
