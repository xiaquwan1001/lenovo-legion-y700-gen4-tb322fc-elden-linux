#!/bin/bash
# lib-android-adb.sh — Android 首启夹具的 adb / 归属门禁统一原语（P0-2）
#
# 契约（Android/drafts/fixture-draft-20261226.md §1 D3/D4 + §3 + §13 P0-2）：
#   · 所有 adb 调用只走 adbd()：强制 `-s "$S"` + `timeout -k` + 落 cmd.log；壳层不许出现裸 adb。
#   · 设备归属门禁只解析 `device-ctl who` 的输出（不重写判定）：
#       fastboot 在线 ⇒ rc=6（不发 adb）；
#       Linux 在线 ⇒ run/collect 拒绝（rc=6）；pre/post 要求 Linux 在线且 active=_b；
#       目标串号 recovery/unauthorized/offline/sideload ⇒ 立即 STOP（rc=7，不发 input）；
#       多机白名单（MDX5T20730009849 P40pro / 10AF5J0FHQ0039G vivo / emulator-*）只打印不触碰；未知串号 ⇒ rc=5。
#   · 离线自证入口：FIX_DRY=1（只打印不执行）、FIX_CMD_LOG=<file>（审计面）、
#     FIX_ADB_BIN / FIX_DEVICE_CTL 可换桩（selftest 用 fake adb / fake who；默认真路径）。
#
# 退出码（与 device/scripts/fixture/fixture-run.sh 约定一致，另含 §6.2 组 A 的 4）：
#   0 ok / 1 FAIL / 2 用法 / 4 身份不符 / 5 归属不符 / 6 前置不符(含超时 BLOCKED) /
#   7 STOP(recovery/崩溃) / 8 TIMEOUT
: "${FIX_ADB_BIN:=adb}"
: "${FIX_CMD_LOG:=/dev/null}"
: "${FIX_DRY:=0}"
: "${FIX_ADB_TIMEOUT:=30}"
# 已登记他机白名单（只打印不触碰）：P40pro MDX5T20730009849 / vivo V2454A 10AF5J0FHQ0039G
: "${FIX_OTHER_SERIALS:=MDX5T20730009849 10AF5J0FHQ0039G}"

fix_set_serial() {
	S=${1:-}
	[ -n "$S" ] || {
		echo "fixture: serial 不能为空（--serial / ELDEN_SERIAL）" >&2
		return 2
	}
	export S
}

fix_log() {
	printf '%s\n' "$1" >>"$FIX_CMD_LOG" 2>/dev/null || true
}

# adbd — 唯一 adb 出口：`adb -s "$S"` + timeout -k + 落 cmd.log；FIX_DRY=1 只打印。
adbd() {
	if [ -z "${S:-}" ]; then
		echo "fixture: adbd 调用前必须 fix_set_serial" >&2
		return 2
	fi
	local disp="adb -s $S" a
	for a in "$@"; do
		case "$a" in
			*[[:space:]]*) disp="$disp '$a'" ;;
			*) disp="$disp $a" ;;
		esac
	done
	fix_log "$disp"
	if [ "$FIX_DRY" = 1 ]; then
		printf '[dry-run] %s\n' "$disp"
		return 0
	fi
	timeout -k 3 "$FIX_ADB_TIMEOUT" "$FIX_ADB_BIN" -s "$S" "$@" 9>&- </dev/null
}

# 审计：文本（cmd.log 或 --dry-run 输出）里每条 adb 都必须带 `-s <serial>`；否则返回 1。
fix_audit_text_no_bare_adb() {
	local f=$1 ser=$2 bad
	[ -f "$f" ] || return 1
	bad=$(awk -v ser="$ser" '
		/(^|[^A-Za-z0-9_\/-])adb([[:space:]]|$)/ {
			if ($0 !~ ("adb[[:space:]]+-s[[:space:]]+" ser "([[:space:]]|$)")) {
				print NR ": " $0
				bad = 1
			}
		}
		END { exit bad ? 1 : 0 }
	' "$f")
	if [ -n "$bad" ]; then
		printf '%s\n' "$bad" >&2
		return 1
	fi
	return 0
}

# 审计：日志里除目标串号外不得出现别的 `-s <SN>`（N5：他机零调用）。
fix_audit_no_foreign_serial() {
	local f=$1 ser=$2
	[ -f "$f" ] || return 1
	awk -v ser="$ser" '
		{
			for (i = 1; i < NF; i++) {
				if ($i == "-s" && $(i + 1) != ser) { print NR ": " $0; bad = 1 }
			}
		}
		END { exit bad ? 1 : 0 }
	' "$f"
}

# 审计：recovery 停手后日志里不得出现任何 input 行（N6）。
fix_audit_no_input() {
	local f=$1
	[ -f "$f" ] || return 1
	! grep -Eq '(^|[[:space:]])input[[:space:]]' "$f"
}

# logcat 已知噪声白名单过滤（§7.2）：只丢「整行是已知噪声」的行，崩溃标记行永不丢
# （防止白名单误杀：crash 行即使同时含 liblogger 字样也必须保留）。
fix_filter_logcat_noise() {
	awk '
		/FATAL EXCEPTION|RuntimeException|ANR in|Process: / { print; next }
		/vendor\.qti\.qvirt-service_rs/ && /liblogger\.dylib\.so/ { next }
		/vendor\.qti\.frameworks\.utils/ && /seapp/ { next }
		{ print }
	'
}

# <new_log> <baseline_log> → 新增行（baseline 缺失/为空时全部算新增）。
fix_logcat_new_lines() {
	local new=$1 base=$2
	if [ -s "$base" ]; then
		grep -Fxv -f "$base" "$new" 2>/dev/null || true
	else
		cat "$new" 2>/dev/null || true
	fi
}

# 12-25 崩溃签名 / FATAL / Settings 进程崩溃：命中打印命中行返回 0；无命中返回 1。
fix_crash_hits() {
	local f=$1
	grep -En -e 'FATAL EXCEPTION' \
		-e 'RuntimeException: failed to set system property' \
		-e 'Process: com\.android\.settings' "$f" 2>/dev/null
}

# 归属门禁：只解析 `device-ctl who` 输出（不重写判定）。
# 用法：fix_gate_who <pre|post|run|collect>
# 输出原文写 $FIX_WHO_LOG（若设置）；rc 见文件头。
fix_gate_who() {
	local phase=$1 out line sn st eq note saw_adb=0
	local fastboot_online=0 linux_online=0 active="" target_state=""
	local other="" unknown=""
	if [ "$FIX_DRY" = 1 ]; then
		printf '[dry-run] host device-ctl who (ELDEN_SERIAL=%s)\n' "$S"
		return 0
	fi
	fix_log "host device-ctl who (ELDEN_SERIAL=$S)"
	out=$(ELDEN_SERIAL="$S" "${FIX_DEVICE_CTL:-device/scripts/device-ctl}" who 2>&1) || true
	[ -n "${FIX_WHO_LOG:-}" ] && printf '%s\n' "$out" >"$FIX_WHO_LOG"
	while IFS= read -r line; do
		case "$line" in
			*"在线（Linux）"*) linux_online=1 ;;
			*"active槽 : _a"*) active="_a" ;;
			*"active槽 : _b"*) active="_b" ;;
			*"fastboot : 在线"*) fastboot_online=1 ;;
			"adb 侧"*) saw_adb=1; continue ;;
		esac
		[ "$saw_adb" = 1 ] || continue
		read -r sn st eq note <<<"$line"
		[ "${eq:-}" = "=" ] || continue
		case "$sn" in
			"$S") target_state=$st ;;
			emulator-*) other="$other $sn($st)" ;;
			*)
				case " $FIX_OTHER_SERIALS " in
					*" $sn "*) other="$other $sn($st)" ;;
					*) unknown="$unknown $sn($st)" ;;
				esac
				;;
		esac
	done <<<"$out"

	if [ -n "$unknown" ]; then
		echo "fixture: 归属不符：未知串号（只打印不触碰）:$unknown" >&2
		return 5
	fi
	[ -n "$other" ] && echo "fixture: 他机（白名单，只打印不触碰）:$other" >&2
	case "$target_state" in
		recovery | unauthorized | offline | sideload)
			echo "fixture: STOP 目标 $S 状态=$target_state（立即停手，不发 input）" >&2
			return 7
			;;
	esac
	case "$phase" in
		run | collect)
			if [ "$fastboot_online" = 1 ]; then
				echo "fixture: STOP fastboot 在线（不发 adb）" >&2
				return 6
			fi
			if [ "$linux_online" = 1 ]; then
				echo "fixture: 前置不符：$phase 拒绝启动（设备 Linux 在线，active=${active:-?}）；先外部 slot-switch.sh a --reboot" >&2
				return 6
			fi
			;;
		pre | post)
			if [ "$fastboot_online" = 1 ]; then
				echo "fixture: 前置不符：fastboot 在线，$phase 需要 Linux" >&2
				return 6
			fi
			if [ "$linux_online" != 1 ]; then
				echo "fixture: 前置不符：$phase 需要 Linux SSH 在线" >&2
				return 6
			fi
			if [ "${active:-}" != "_b" ]; then
				echo "fixture: 前置不符：active 槽=${active:-?}，期望 _b" >&2
				return 6
			fi
			;;
	esac
	FIX_WHO_ACTIVE=${active:-}
	FIX_WHO_TARGET_STATE=${target_state:-}
	FIX_WHO_LINUX=$linux_online
	FIX_WHO_FASTBOOT=$fastboot_online
	return 0
}

# 等待 Android 可用：adb device 且 sys.boot_completed=1（预算默认 240 s，≥180 s 口径 §8）。
# 轮询里见 recovery/unauthorized/offline/sideload ⇒ 立即 rc=7；超时 ⇒ rc=6 BLOCKED。
fix_wait_boot() {
	local budget=${1:-${FIX_WAIT_BOOT:-240}} log=${2:-/dev/null}
	local t0 now state bc
	if [ "$FIX_DRY" = 1 ]; then
		printf '[dry-run] wait_boot: poll adb -s %s get-state -> getprop sys.boot_completed (budget %ss)\n' "$S" "$budget"
		return 0
	fi
	t0=$(date +%s)
	while :; do
		now=$(date +%s)
		state=$(adbd get-state 2>/dev/null | tr -d '\r' | head -1)
		printf '%s poll state=%s\n' "$(date -u +%H:%M:%SZ)" "${state:-none}" >>"$log" 2>/dev/null || true
		case "$state" in
			recovery | unauthorized | offline | sideload)
				echo "fixture: STOP 目标 $S 状态=$state（wait_boot 期间，不发 input）" >&2
				return 7
				;;
			device)
				bc=$(adbd shell 'getprop sys.boot_completed' 2>/dev/null | tr -d '\r' | head -1)
				printf '%s poll boot_completed=%s\n' "$(date -u +%H:%M:%SZ)" "${bc:-none}" >>"$log" 2>/dev/null || true
				[ "$bc" = "1" ] && return 0
				;;
		esac
		if [ $((now - t0)) -ge "$budget" ]; then
			echo "fixture: BLOCKED wait_boot 超时 ${budget}s（state=${state:-none}）" >&2
			return 6
		fi
		sleep 1
	done
}
