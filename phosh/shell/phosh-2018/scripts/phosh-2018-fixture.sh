#!/bin/bash
# phosh-2018-fixture.sh — phosh !2018 夹具 runner 骨架（批次 1，草案 §5 A6 / §8 P0-5）
#
# 本骨架包含的用例（无设备窗口也能写/验的集合）：
#   F0 前置/基线（只读）：who / /usr/libexec/phosh sha / pids / greetd / divert / hold /
#                        orientation-lock 原值 / wlr-randr Transform+Scale
#   F1 部署+置档：put 被测件 + `phosh-install.sh --install` + `.phoshdebug` + `systemctl restart greetd`
#                 → 新 pid 唯一稳定 + /proc/<pid>/exe sha==$BIN_SHA + debug_env=OK →
#                 `wtype -k space` 解锁 → 在线会话总线写 `orientation-lock false` →
#                 `state-ctl set-mode 2` → `wlr-randr --transform 270` → 基线 state 断言
#   F7 进程/日志纪律：pids==1、journal CRITICAL/assertion/claim 失败计数==0、无 coredump
#   F8 恢复读回：先 `restore_device`，再 9 项读回（stock sha/pids/greetd/divert/hold/
#                orientation-lock/transform/residual/iio-sensor-proxy）
#
# **未包含**（需设备注入的用例，草案 P0-6/P0-7/P1-1/P1-5 另有任务）：F2 F3 F4 F5a F5b F5c F5d F5e F6
#   —— 传这些 id 会被本脚本拒绝（rc=2），不静默跳过、不假装 PASS。
#
# 用法:
#   bash phosh-2018-fixture.sh --case F0,F1,F7,F8 --bin <被测件> --bin-sha <sha> \
#        [--out DIR] [--no-deploy] [--dry-run]
#   --case / CASES        逗号分隔（默认 F0,F1,F7,F8；`all` 同默认）
#   --bin  / BIN          被测 phosh 二进制（宿主路径）
#   --bin-sha / BIN_SHA   **必给**（缺 ⇒ rc=2：防拿旧件冒充，草案 §5 A6）
#   --out  / OUT          证据目录（默认 phosh/reports/artifacts/phosh-2018-fixture[-host]-<UTC>）
#   --no-deploy           跳过 F1 的部署（假设设备上已是 $BIN_SHA）
#   --dry-run             只打印将执行的远端命令；不连设备（缺 BIN_SHA 仍 rc=2）
# Env: TAB LOCK_WAIT SSH_TIMEOUT STOCK_SHA OUT_ROOT DEV_UID DEV_USER WAYLAND_DISP
#
# 约定：
#   - **不**自己抢设备锁：调用方 `device/scripts/device-lock.sh -w 7200 bash phosh-2018-fixture.sh …`。
#   - `trap cleanup EXIT`：异常退出也撤件/恢复；cleanup/restore_device 均 idempotent（CLEANED/RESTORED 守卫）。
#   - orientation-lock 走**在线会话总线**读写（草案 §5 A8：`runuser … dbus-run-session` 另起总线写不到在线会话 dconf）。
#   - 证据（<OUT>）：summary.txt / plan.txt / who.txt / pre-state.txt / f1-setup.log /
#     f7-log-clean.txt / restore-verification.log / journal.txt
set -uo pipefail

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../../.." && pwd)
DCTL=${DCTL:-$ROOT/device/scripts/device-ctl}
STATE_CTL=${STATE_CTL:-$SELF_DIR/phosh-2018-state-ctl.sh}
INSTALL_SH=${INSTALL_SH:-$ROOT/phosh/scripts/phosh-install.sh}
DEV_UID=${DEV_UID:-1001}
DEV_USER=${DEV_USER:-xuqianhui1001}
DEV_HOME=${DEV_HOME:-/home/$DEV_USER}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
WAYLAND_DISP=${WAYLAND_DISP:-wayland-0}
BUS_ADDR=${BUS_ADDR:-unix:path=$RUN_DIR/bus}
STOCK_SHA=${STOCK_SHA:-8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e}
GLOBAL_SCHEMA=${GLOBAL_SCHEMA:-org.gnome.settings-daemon.peripherals.touchscreen}
DEV_BIN=/tmp/phosh-2018-bin
DEV_STATE_CTL=/tmp/phosh-2018-state-ctl.sh
DEV_INSTALL_SH=/tmp/phosh-install.sh

usage() {
	cat <<'EOF'
usage: phosh-2018-fixture.sh --bin <被测件> --bin-sha <sha256>
                             [--case F0,F1,F7,F8] [--out DIR] [--no-deploy] [--dry-run]
  可用 case：F0（基线只读） F1（部署+置档） F7（进程/日志纪律） F8（恢复读回）
  未实现 case（需设备注入）：F2 F3 F4 F5a F5b F5c F5d F5e F6 —— 传入即 rc=2
EOF
}

BIN=${BIN:-}
BIN_SHA=${BIN_SHA:-}
NO_DEPLOY=${NO_DEPLOY:-0}
DRY=${DRY_RUN:-0}
OUT=${OUT:-}
CASES_RAW=${CASES:-F0,F1,F7,F8}

while [ $# -gt 0 ]; do
	case "$1" in
		--case) CASES_RAW=${2:-}; shift 2 ;;
		--case=*) CASES_RAW=${1#*=}; shift ;;
		--bin) BIN=${2:-}; shift 2 ;;
		--bin=*) BIN=${1#*=}; shift ;;
		--bin-sha) BIN_SHA=${2:-}; shift 2 ;;
		--bin-sha=*) BIN_SHA=${1#*=}; shift ;;
		--out) OUT=${2:-}; shift 2 ;;
		--out=*) OUT=${1#*=}; shift ;;
		--dry-run) DRY=1; shift ;;
		--no-deploy) NO_DEPLOY=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "phosh-2018-fixture: 未知参数 $1" >&2; usage >&2; exit 2 ;;
	esac
done

# ---- 参数校验（先于任何 mkdir / 设备动作：缺 BIN_SHA 一律 rc=2）----
if [ -z "$BIN_SHA" ]; then
	echo "phosh-2018-fixture: 缺 BIN_SHA（--bin-sha 或 env BIN_SHA）；不指定被测件 sha 拒绝跑 ⇒ rc=2" >&2
	exit 2
fi
case "$BIN_SHA" in
	*[!0-9a-f]*|'') echo "phosh-2018-fixture: BIN_SHA 需为 64 位小写 hex sha256：$BIN_SHA" >&2; exit 2 ;;
esac
[ "${#BIN_SHA}" = 64 ] || { echo "phosh-2018-fixture: BIN_SHA 长度需 64：$BIN_SHA" >&2; exit 2; }

CASES_RAW=${CASES_RAW//all/F0,F1,F7,F8}
SELECTED=""
for _c in $(printf '%s' "$CASES_RAW" | tr ',' ' '); do
	case " F0 F1 F7 F8 " in
		*" $_c "*) ;;
		*)
			case " F2 F3 F4 F5a F5b F5c F5d F5e F6 " in
				*" $_c "*) echo "phosh-2018-fixture: case $_c 是设备注入用例（草案 P0-6/P0-7/P1-1/P1-5），本骨架未实现 ⇒ rc=2" >&2 ;;
				*) echo "phosh-2018-fixture: 未知 case：$_c" >&2 ;;
			esac
			exit 2 ;;
	esac
	case " $SELECTED " in *" $_c "*) ;; *) SELECTED="$SELECTED $_c" ;; esac
done
CASES=""
for _c in F0 F1 F7 F8; do
	case " $SELECTED " in *" $_c "*) CASES="$CASES $_c" ;; esac
done
[ -n "$CASES" ] || { echo "phosh-2018-fixture: case 列表为空" >&2; exit 2; }

if [ "$DRY" != 1 ]; then
	case " $CASES " in
		*" F1 "*)
			[ -n "$BIN" ] || { echo "phosh-2018-fixture: F1 需要 --bin（被测 phosh 二进制路径）" >&2; exit 2; }
			if [ "$NO_DEPLOY" != 1 ]; then
				[ -f "$BIN" ] || { echo "phosh-2018-fixture: 被测件不存在：$BIN" >&2; exit 2; }
				_got=$(sha256sum "$BIN" | awk '{print $1}')
				[ "$_got" = "$BIN_SHA" ] || { echo "phosh-2018-fixture: 被测件 sha 不符（got=$_got want=$BIN_SHA）" >&2; exit 2; }
			fi ;;
	esac
fi

TS=$(date -u +%Y%m%dT%H%M%SZ)
OUT_ROOT=${OUT_ROOT:-$ROOT/phosh/reports/artifacts}
if [ -z "$OUT" ]; then
	if [ "$DRY" = 1 ]; then OUT="$OUT_ROOT/phosh-2018-fixture-host-$TS"; else OUT="$OUT_ROOT/phosh-2018-fixture-$TS"; fi
fi
mkdir -p "$OUT"
SUMMARY="$OUT/summary.txt"
PLAN="$OUT/plan.txt"
JOURNAL="$OUT/journal.txt"
: > "$SUMMARY"
TMP=$(mktemp -d /tmp/phosh2018fixture.XXXXXX)
CLEANED=0
RESTORED=0
RESULT=FAIL
ORIG_LOCK=""
START_EPOCH=""

AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$DEV_HOME XDG_RUNTIME_DIR=$RUN_DIR DBUS_SESSION_BUS_ADDRESS=$BUS_ADDR"
WL_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$DEV_HOME XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=$WAYLAND_DISP DBUS_SESSION_BUS_ADDRESS=$BUS_ADDR"

say() { printf '%s\n' "$*" | tee -a "$SUMMARY"; }

dc() {
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl %s\n' "$*"
		return 0
	fi
	LOCK_WAIT="${LOCK_WAIT:-120}" timeout -k 5 "${SSH_TIMEOUT:-60}" "$DCTL" "$@"
}
dc_ssh() { dc ssh "$1"; }

phosh_count() { dc_ssh 'ps -eo comm | grep -cx phosh' 2>/dev/null | tail -1 | tr -d '\r'; }
state_field() { printf '%s\n' "$1" | sed -n "s/.*$2=\([^ ]*\).*/\1/p" | head -1; }
gstate() { dc_ssh "sh $DEV_STATE_CTL state" 2>/dev/null | tr -d '\r' | grep -E '^STATE |^SUGG |^BUTTON ' || true; }
orient_lock_get() { dc_ssh "$AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock 2>/dev/null" 2>/dev/null | tail -1 | tr -d '\r'; }
orient_lock_set() { dc_ssh "$AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock $1 >/dev/null 2>&1 || true" >/dev/null 2>&1 || true; }
wlr_transform() { dc_ssh "$WL_USER wlr-randr --output DSI-1 2>/dev/null | grep -i 'Transform:'" 2>/dev/null | tail -1 | tr -d '\r'; }
wlr_scale() { dc_ssh "$WL_USER wlr-randr --output DSI-1 2>/dev/null | grep -i 'Scale:'" 2>/dev/null | tail -1 | tr -d '\r'; }
journal_phosh() { dc_ssh "journalctl -b --since '@$1' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" 2>/dev/null | tr -d '\r'; }
wait_for_log() {
	local pat="$1" timeout_s="${2:-10}" i
	for i in $(seq 1 $((timeout_s * 2))); do
		if journal_phosh "$START_EPOCH" | grep -qE "$pat"; then return 0; fi
		sleep 0.5
	done
	return 1
}

# ---- 恢复：撤件 + 还原（idempotent；F8 先调它再读回）----
restore_device() {
	[ "$RESTORED" = 1 ] && return 0
	RESTORED=1
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] device-ctl ssh rm -f /usr/libexec/phosh %s %s %s %s/.phoshdebug /usr/local/share/elden-phosh-build.txt\n' \
			"$DEV_BIN" "$DEV_STATE_CTL" "$DEV_INSTALL_SH" "$DEV_HOME"
		printf '[dry-run] device-ctl ssh apt-mark unhold phosh; dpkg-divert --rename --remove /usr/libexec/phosh（如存在）\n'
		printf '[dry-run] device-ctl ssh %s systemctl --user unset-environment G_MESSAGES_DEBUG\n' "$AS_USER"
		printf '[dry-run] device-ctl ssh systemctl restart greetd\n'
		printf '[dry-run] device-ctl ssh %s gsettings set %s orientation-lock %s（在线会话总线）\n' \
			"$AS_USER" "$GLOBAL_SCHEMA" "${ORIG_LOCK:-<原值>}"
		return 0
	fi
	dc_ssh "rm -f /usr/libexec/phosh $DEV_BIN $DEV_STATE_CTL $DEV_INSTALL_SH $DEV_HOME/.phoshdebug /usr/local/share/elden-phosh-build.txt 2>/dev/null; apt-mark unhold phosh >/dev/null 2>&1 || true; if dpkg-divert --list 2>/dev/null | grep -q elden-phosh-override; then dpkg-divert --package elden-phosh-override --divert /usr/libexec/phosh.dpkg-dist --rename --remove /usr/libexec/phosh >/dev/null 2>&1 || true; fi; rm -f /usr/libexec/phosh.dpkg-dist; $AS_USER systemctl --user unset-environment G_MESSAGES_DEBUG >/dev/null 2>&1 || true; systemctl restart greetd >/dev/null 2>&1 || true" >/dev/null 2>&1 || true
	if [ -n "${ORIG_LOCK:-}" ]; then
		orient_lock_set "$ORIG_LOCK"
		say "orientation_lock_restored=$(orient_lock_get) (original=$ORIG_LOCK)"
	fi
	if [ -n "${START_EPOCH:-}" ]; then
		journal_phosh "$((START_EPOCH - 1))" > "$JOURNAL" 2>/dev/null || true
	fi
}

cleanup() {
	[ "$CLEANED" = 1 ] && return 0
	CLEANED=1
	trap - INT TERM EXIT
	echo
	echo "== 恢复设备（撤件 + 还原）=="
	restore_device
	printf 'RESULT=%s\n' "$RESULT" >> "$SUMMARY"
	rm -rf "$TMP" 2>/dev/null || true
	echo "证据目录：$OUT"
	echo "摘要：$SUMMARY"
}

trap cleanup INT TERM EXIT

# ---- dry-run：只打印命令计划 ----
plan_cases() {
	{
		echo "# phosh-2018-fixture.sh --dry-run 计划（不连设备）"
		echo "ts_utc=$TS"
		echo "bin=${BIN:-<未给>}"
		echo "bin_sha=$BIN_SHA"
		echo "stock_sha=$STOCK_SHA"
		echo "cases=$CASES"
		echo "out=$OUT"
		echo "no_deploy=$NO_DEPLOY"
		echo
		for c in $CASES; do
			case "$c" in
				F0) cat <<EOF
== F0 前置/基线（只读）==
device-ctl who                                        # 必须含「在线（Linux）」
device-ctl ssh sha256sum /usr/libexec/phosh           # 须 = STOCK_SHA 或 BIN_SHA，否则拒绝继续
device-ctl ssh ps -eo comm | grep -cx phosh
device-ctl ssh systemctl is-active greetd
device-ctl ssh dpkg-divert --list | grep -c elden-phosh-override
device-ctl ssh apt-mark showhold
device-ctl ssh $AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock   # 记 ORIG_LOCK（在线会话总线）
device-ctl ssh $WL_USER wlr-randr --output DSI-1      # Transform/Scale
EOF
					;;
				F1) cat <<EOF
== F1 部署+置档 ==
device-ctl put ${BIN:-<bin>} $DEV_BIN --mode 755
device-ctl put $STATE_CTL $DEV_STATE_CTL --mode 755
device-ctl put $INSTALL_SH $DEV_INSTALL_SH --mode 755        # --no-deploy 时跳过 install
device-ctl ssh sh $DEV_INSTALL_SH --install $DEV_BIN
device-ctl put <临时 .phoshdebug> $DEV_HOME/.phoshdebug --mode 644 --owner $DEV_UID:$DEV_UID
device-ctl ssh systemctl restart greetd
轮询 ≤80 s：phosh pid 唯一且 != 旧 pid、/proc/<pid>/exe sha == $BIN_SHA、G_MESSAGES_DEBUG=all 在 environ
device-ctl ssh $WL_USER wtype -k space               # 解锁；journal Removing PHOSH_STATE_LOCKED|Shell state changed: 0
device-ctl ssh $AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock false
device-ctl ssh sh $DEV_STATE_CTL set-mode 2
device-ctl ssh $WL_USER wlr-randr --output DSI-1 --transform 270
device-ctl ssh sh $DEV_STATE_CTL state               # 断言 mode=2 claimed=1 inhibited=0 blanked=0 shell=0 SUGG=(null) BUTTON=0
EOF
					;;
				F7) cat <<EOF
== F7 进程/日志纪律 ==
device-ctl ssh ps -eo comm | grep -cx phosh          # 须 1
device-ctl ssh journalctl -b --since @\$START_EPOCH | grep -E 'phosh\\[[0-9]+\\]' > journal.txt
计数：CRITICAL / assertion / Failed to claim accelerometer / Ignoring stale claim result 均须 0
device-ctl ssh coredumpctl list --since @\$START_EPOCH | grep -c phosh   # 须 0
EOF
					;;
				F8) cat <<EOF
== F8 恢复读回（9 项）==
先 restore_device（撤件 / divert / unhold / rm .phoshdebug / unset G_MESSAGES_DEBUG / restart greetd
 / 在线会话总线写回 orientation-lock=\${ORIG_LOCK}）
1) sha256sum /usr/libexec/phosh == $STOCK_SHA
2) ps -eo comm | grep -cx phosh == 1（轮询 ≤60 s）
3) systemctl is-active greetd == active
4) dpkg-divert --list | grep -c elden-phosh-override == 0
5) apt-mark showhold：无 phosh 且仍含 iio-sensor-proxy / libssc-bin / libssc2
6) gsettings get … orientation-lock == 原值（在线会话总线）
7) wlr-randr：Transform: 270 + Scale 行在
8) /tmp/{$DEV_BIN,$DEV_STATE_CTL,$DEV_INSTALL_SH} 与 $DEV_HOME/.phoshdebug 均不在、phosh environ 无 G_MESSAGES_DEBUG
9) systemctl is-active iio-sensor-proxy == active 且 HasAccelerometer == b true
EOF
					;;
			esac
			echo
		done
	} > "$PLAN"
	cat "$PLAN"
	say "dry_run=1 cases=$CASES bin_sha=$BIN_SHA out=$OUT"
	say "RESULT=DRY_RUN"
	printf 'RESULT=%s\n' "DRY_RUN" >> "$SUMMARY"
}

# ---- 用例实现 ----
case_f0() {
	say "== F0 前置/基线（只读）=="
	local who sha pids greetd divert holds tr scale
	if [ "$DRY" = 1 ]; then
		dc who
		dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1'
		dc_ssh 'ps -eo comm | grep -cx phosh'
		dc_ssh 'systemctl is-active greetd'
		dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true'
		dc_ssh 'apt-mark showhold 2>/dev/null'
		dc_ssh "$AS_USER gsettings get $GLOBAL_SCHEMA orientation-lock"
		dc_ssh "$WL_USER wlr-randr --output DSI-1"
		return 0
	fi
	who=$(dc who 2>&1 | tail -20)
	printf '%s\n' "$who" > "$OUT/who.txt"
	printf '%s\n' "$who" | grep -q '在线（Linux）' || { say "f0=FAIL reason=device-not-linux"; return 1; }
	sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
	pids=$(phosh_count)
	greetd=$(dc_ssh 'systemctl is-active greetd 2>/dev/null' | tail -1 | tr -d '\r')
	divert=$(dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true' | tail -1 | tr -d '\r')
	holds=$(dc_ssh 'apt-mark showhold 2>/dev/null' | tr -d '\r')
	ORIG_LOCK=$(orient_lock_get)
	tr=$(wlr_transform)
	scale=$(wlr_scale)
	START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	[ -n "$START_EPOCH" ] && START_EPOCH=$((START_EPOCH - 1))
	{
		echo "when_utc=$TS"
		echo "phosh_sha=$sha"
		echo "phosh_pids=$pids"
		echo "greetd=$greetd"
		echo "divert_elden_phosh_override=$divert"
		echo "orientation_lock=$ORIG_LOCK"
		echo "wlr_$tr"
		echo "wlr_$scale"
		echo "-- apt-mark showhold --"
		printf '%s\n' "$holds"
	} > "$OUT/pre-state.txt"
	say "pre_phosh_sha=$sha stock_sha=$STOCK_SHA bin_sha=$BIN_SHA"
	say "pre_pids=$pids greetd=$greetd divert=$divert orientation_lock=${ORIG_LOCK:-none}"
	say "pre_$tr"
	say "pre_$scale"
	local ok=0
	if [ "$sha" = "$STOCK_SHA" ] || [ "$sha" = "$BIN_SHA" ]; then
		ok=1
	else
		say "f0=FAIL reason=phosh-sha-neither-stock-nor-bin got=$sha"
	fi
	[ "$ok" = 1 ] || return 1
	[ "$greetd" = active ] || { say "f0=FAIL reason=greetd-not-active status=$greetd"; return 1; }
	[ "${pids:-0}" -ge 1 ] 2>/dev/null || { say "f0=FAIL reason=no-phosh-pid pids=$pids"; return 1; }
	if printf '%s\n' "$holds" | grep -qx phosh; then say "f0=FAIL reason=phosh-unexpectedly-held"; return 1; fi
	say "f0=PASS"
	return 0
}

case_f1() {
	say "== F1 部署+置档 =="
	if [ "$DRY" = 1 ]; then
		dc put "$BIN" "$DEV_BIN" --mode 755
		dc put "$STATE_CTL" "$DEV_STATE_CTL" --mode 755
		[ "$NO_DEPLOY" = 1 ] || dc put "$INSTALL_SH" "$DEV_INSTALL_SH" --mode 755
		[ "$NO_DEPLOY" = 1 ] || dc_ssh "sh $DEV_INSTALL_SH --install $DEV_BIN"
		dc_ssh "$WL_USER wtype -k space"
		dc_ssh "$AS_USER gsettings set $GLOBAL_SCHEMA orientation-lock false"
		dc_ssh "sh $DEV_STATE_CTL set-mode 2"
		dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270"
		dc_ssh "sh $DEV_STATE_CTL state"
		return 0
	fi
	printf 'export G_MESSAGES_DEBUG=all\n' > "$TMP/.phoshdebug"
	dc put "$STATE_CTL" "$DEV_STATE_CTL" --mode 755 >/dev/null || { say "f1=FAIL reason=put-state-ctl"; return 1; }
	if [ "$NO_DEPLOY" != 1 ]; then
		dc put "$BIN" "$DEV_BIN" --mode 755 >/dev/null || { say "f1=FAIL reason=put-bin"; return 1; }
		dc put "$INSTALL_SH" "$DEV_INSTALL_SH" --mode 755 >/dev/null || { say "f1=FAIL reason=put-install-sh"; return 1; }
		dc_ssh "sh $DEV_INSTALL_SH --install $DEV_BIN" 2>&1 | tee -a "$OUT/f1-setup.log" | tail -12
	fi
	dc put "$TMP/.phoshdebug" "$DEV_HOME/.phoshdebug" --mode 644 --owner "$DEV_UID:$DEV_UID" >/dev/null \
		|| { say "f1=FAIL reason=put-phoshdebug"; return 1; }
	local old_pid new_pid pids pids2 exe_sha try
	old_pid=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); echo "${pid:-none}"' | tail -1 | tr -d '\r')
	dc_ssh 'systemctl restart greetd >/dev/null 2>&1; echo restart_issued=1' >/dev/null
	local phosh_pid=""
	for try in $(seq 1 40); do
		sleep 2
		pids=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
		if [ "$(printf '%s\n' "$pids" | wc -w)" = 1 ] && [ -n "$pids" ] && [ "$pids" != "${old_pid:-none}" ]; then
			sleep 2
			pids2=$(dc_ssh 'ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1}"' 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
			if [ "$pids2" = "$pids" ]; then phosh_pid=$pids; break; fi
		fi
	done
	[ -n "$phosh_pid" ] || { say "f1=FAIL reason=phosh-pid-unstable old=$old_pid"; return 1; }
	new_pid=$phosh_pid
	exe_sha=$(dc_ssh "sha256sum /proc/$new_pid/exe 2>/dev/null | cut -d' ' -f1" | tail -1 | tr -d '\r')
	say "new_phosh_pid=$new_pid old=${old_pid:-none} exe_sha=$exe_sha"
	dc_ssh "tr '\\0' '\\n' < /proc/$new_pid/environ | grep -q '^G_MESSAGES_DEBUG=all$' && echo debug_env=OK || echo debug_env=MISSING" | tail -1 | tee -a "$SUMMARY"
	if [ "$NO_DEPLOY" != 1 ] && [ "$exe_sha" != "$BIN_SHA" ]; then
		say "f1=FAIL reason=exe-sha-mismatch got=$exe_sha want=$BIN_SHA"
		return 1
	fi
	START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	[ -n "$START_EPOCH" ] && START_EPOCH=$((START_EPOCH - 1))

	# 解锁（无密码 ⇒ wtype 空格；不依赖 loginctl 的 LockedHint，看 journal 行）
	local unlocked=0
	for try in 1 2 3 4 5 6; do
		dc_ssh "$WL_USER wtype -k space" >/dev/null 2>&1 || true
		sleep 0.5
		if journal_phosh "$START_EPOCH" | grep -qE 'Removing PHOSH_STATE_LOCKED|Shell state changed: 0$'; then unlocked=1; break; fi
	done
	say "unlock_via_wtype=$unlocked"
	# 在线会话总线写 orientation-lock（草案 §5 A8 坑）
	orient_lock_set false
	say "orientation_lock_now=$(orient_lock_get)"
	dc_ssh "sh $DEV_STATE_CTL set-mode 2" 2>&1 | tee -a "$SUMMARY" | tail -6
	sleep 1
	dc_ssh "$WL_USER wlr-randr --output DSI-1 --transform 270" 2>&1 | tee -a "$SUMMARY" | tail -5
	sleep 1
	wait_for_log 'Setting mode: 2' 5 || say "set_mode_log=MISSING"
	wait_for_log 'Claimed accelerometer' 10 || true

	local base st b_mode b_claimed b_inh b_blanked b_shell b_sugg b_btn
	base=$(gstate)
	printf '%s\n' "$base" | tee -a "$SUMMARY"
	b_mode=$(state_field "$base" mode); b_claimed=$(state_field "$base" claimed)
	b_inh=$(state_field "$base" inhibited); b_blanked=$(state_field "$base" blanked)
	b_shell=$(state_field "$base" shell); b_sugg=$(state_field "$base" orient)
	b_btn=$(state_field "$base" transform)
	say "baseline_vals mode=$b_mode claimed=$b_claimed inhibited=$b_inh blanked=$b_blanked shell=$b_shell sugg=$b_sugg button=$b_btn pids=$(phosh_count)"
	if [ "$b_mode" = 2 ] && [ "$b_claimed" = 1 ] && [ "$b_inh" = 0 ] && [ "$b_blanked" = 0 ] \
	   && [ "$b_shell" = 0 ] && [ "$b_sugg" = "(null)" ] && [ "$b_btn" = 0 ]; then
		say "baseline=PASS"
		say "f1=PASS"
		return 0
	fi
	say "baseline=FAIL"
	say "f1=FAIL reason=baseline-state-mismatch"
	return 1
}

case_f7() {
	say "== F7 进程/日志纪律 =="
	local pids crit assertion failed_claim stale coredump jt
	if [ "$DRY" = 1 ]; then
		dc_ssh 'ps -eo comm | grep -cx phosh'
		dc_ssh "journalctl -b --since '@\$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'"
		dc_ssh "coredumpctl list --no-pager --since '@\$START_EPOCH' 2>/dev/null | grep -c phosh || true"
		return 0
	fi
	[ -n "$START_EPOCH" ] || { say "f7=FAIL reason=no-start-epoch（F0/F1 未跑过 ⇒ 无法取 journal 窗口）"; return 1; }
	pids=$(phosh_count)
	jt="$TMP/f7-journal.txt"
	journal_phosh "$START_EPOCH" > "$jt" 2>/dev/null || true
	crit=$(grep -c 'CRITICAL' "$jt" || true)
	assertion=$(grep -c 'assertion' "$jt" || true)
	failed_claim=$(grep -c 'Failed to claim accelerometer' "$jt" || true)
	stale=$(grep -c 'Ignoring stale claim result' "$jt" || true)
	coredump=$(dc_ssh "command -v coredumpctl >/dev/null 2>&1 && coredumpctl list --no-pager --since '@$START_EPOCH' 2>/dev/null | grep -c phosh || echo 0" 2>/dev/null | tail -1 | tr -d '\r')
	{
		echo "phosh_pids=$pids"
		echo "journal_critical=$crit"
		echo "journal_assertion=$assertion"
		echo "journal_failed_claim=$failed_claim"
		echo "journal_ignoring_stale_claim=$stale"
		echo "coredump_phosh=${coredump:-0}"
		echo "journal_lines=$(wc -l < "$jt" | tr -d ' ')"
	} | tee -a "$SUMMARY" | tee "$OUT/f7-log-clean.txt"
	if [ "${pids:-0}" = 1 ] && [ "${crit:-1}" = 0 ] && [ "${assertion:-1}" = 0 ] \
	   && [ "${failed_claim:-1}" = 0 ] && [ "${stale:-1}" = 0 ] && [ "${coredump:-1}" = 0 ]; then
		say "f7=PASS"
		return 0
	fi
	say "f7=FAIL"
	return 1
}

case_f8() {
	say "== F8 恢复读回（9 项）=="
	if [ "$DRY" = 1 ]; then
		restore_device
		dc_ssh "journalctl -b --since '@\$START_EPOCH' --no-pager -o short-precise | grep -E 'phosh\\[[0-9]+\\]'" > "$JOURNAL"
		return 0
	fi
	restore_device
	[ -n "$START_EPOCH" ] || START_EPOCH=$(dc_ssh 'date +%s' | tail -1 | tr -d '\r')
	journal_phosh "$((START_EPOCH - 1))" > "$JOURNAL" 2>/dev/null || true

	local r="$OUT/restore-verification.log" sha pids greetd divert holds lock tr scale badtmpenv hasexists
	local active accel
	: > "$r"
	# 1) stock sha（轮询 ≤60 s：greetd 重启后 phosh 才起来）
	sha=""
	local i
	for i in $(seq 1 30); do
		sleep 2
		sha=$(dc_ssh 'sha256sum /usr/libexec/phosh 2>/dev/null | cut -d" " -f1' | tail -1 | tr -d '\r')
		[ "$sha" = "$STOCK_SHA" ] && break
	done
	# 2) pids==1
	pids=""
	for i in $(seq 1 30); do
		pids=$(phosh_count)
		[ "$pids" = 1 ] && break
		sleep 2
	done
	greetd=$(dc_ssh 'systemctl is-active greetd 2>/dev/null' | tail -1 | tr -d '\r')
	divert=$(dc_ssh 'dpkg-divert --list 2>/dev/null | grep -c elden-phosh-override || true' | tail -1 | tr -d '\r')
	holds=$(dc_ssh 'apt-mark showhold 2>/dev/null' | tr -d '\r')
	lock=$(orient_lock_get)
	tr=$(wlr_transform)
	scale=$(wlr_scale)
	bad=$(dc_ssh "for f in $DEV_BIN $DEV_STATE_CTL $DEV_INSTALL_SH $DEV_HOME/.phoshdebug; do [ -e \"\$f\" ] && echo \$f; done; true" 2>/dev/null | tr -d '\r' | tr '\n' ' ' | xargs 2>/dev/null || true)
	hasexists=$(dc_ssh 'pid=$(ps -eo pid=,comm= | awk "\$2==\"phosh\"{print \$1; exit}"); [ -n "$pid" ] && (tr "\0" "\n" < /proc/$pid/environ | grep -c "^G_MESSAGES_DEBUG=" || true) || echo none' 2>/dev/null | tail -1 | tr -d '\r')
	active=$(dc_ssh 'systemctl is-active iio-sensor-proxy 2>/dev/null || true' | tail -1 | tr -d '\r')
	accel=$(dc_ssh 'busctl --system get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy HasAccelerometer 2>/dev/null || true' | tail -1 | tr -d '\r')

	local ok=0 fail_items=""
	{
		echo "when_utc=$TS"
		echo "1_phosh_sha=$sha (expect $STOCK_SHA)"
		echo "2_phosh_pids=$pids (expect 1)"
		echo "3_greetd=$greetd (expect active)"
		echo "4_divert_elden_phosh_override=$divert (expect 0)"
		echo "5_apt_hold_has_phosh=$(printf '%s\n' "$holds" | grep -cx phosh || true) (expect 0)"
		echo "5_apt_hold_has_iio=$(printf '%s\n' "$holds" | grep -cx iio-sensor-proxy || true) (expect >=1)"
		echo "5_apt_hold_has_libssc_bin=$(printf '%s\n' "$holds" | grep -cx libssc-bin || true) (expect >=1)"
		echo "5_apt_hold_has_libssc2=$(printf '%s\n' "$holds" | grep -cx libssc2 || true) (expect >=1)"
		echo "6_orientation_lock=$lock (expect ${ORIG_LOCK:-<F0 原值>})"
		echo "7_wlr_transform=$tr (expect Transform: 270) / scale=$scale"
		echo "8_residual_tmp=[$bad] (expect empty)"
		echo "8_phosh_environ_G_MESSAGES_DEBUG=$hasexists (expect 0)"
		echo "9_iio_sensor_proxy=$active (expect active)"
		echo "9_has_accelerometer=$accel (expect b true)"
	} | tee "$r"
	[ "$sha" = "$STOCK_SHA" ] || fail_items="$fail_items phosh_sha"
	[ "$pids" = 1 ] || fail_items="$fail_items phosh_pids"
	[ "$greetd" = active ] || fail_items="$fail_items greetd"
	[ "${divert:-1}" = 0 ] || fail_items="$fail_items divert"
	[ "$(printf '%s\n' "$holds" | grep -cx phosh || true)" = 0 ] || fail_items="$fail_items hold_phosh"
	[ "$(printf '%s\n' "$holds" | grep -cx iio-sensor-proxy || true)" -ge 1 ] || fail_items="$fail_items hold_iio"
	[ "$(printf '%s\n' "$holds" | grep -cx libssc-bin || true)" -ge 1 ] || fail_items="$fail_items hold_libssc_bin"
	[ "$(printf '%s\n' "$holds" | grep -cx libssc2 || true)" -ge 1 ] || fail_items="$fail_items hold_libssc2"
	if [ -n "${ORIG_LOCK:-}" ]; then [ "$lock" = "$ORIG_LOCK" ] || fail_items="$fail_items orientation_lock"; fi
	printf '%s' "$tr" | grep -q '270' || fail_items="$fail_items wlr_transform"
	[ -n "$scale" ] || fail_items="$fail_items wlr_scale"
	[ -z "$bad" ] || fail_items="$fail_items residual_tmp"
	[ "$hasexists" = 0 ] || fail_items="$fail_items phosh_env_debug"
	[ "$active" = active ] || fail_items="$fail_items iio_sensor_proxy"
	[ "$accel" = "b true" ] || fail_items="$fail_items has_accelerometer"
	if [ -z "$fail_items" ]; then
		ok=1
		say "f8=PASS restore_verification=9/9"
		return 0
	fi
	say "f8=FAIL failed_items=$fail_items"
	echo "failed_items=$fail_items" >> "$r"
	return 1
}

# ---- 主流程 ----
say "start_utc=$TS target_bin_sha=$BIN_SHA stock_sha=$STOCK_SHA cases=$CASES out=$OUT dry_run=$DRY no_deploy=$NO_DEPLOY"

if [ "$DRY" = 1 ]; then
	plan_cases
	exit 0
fi

ALLCASES_OK=1
for c in $CASES; do
	case "$c" in
		F0) case_f0 || ALLCASES_OK=0 ;;
		F1) case_f1 || ALLCASES_OK=0 ;;
		F7) case_f7 || ALLCASES_OK=0 ;;
		F8) case_f8 || ALLCASES_OK=0 ;;
	esac
done

if [ "$ALLCASES_OK" = 1 ]; then RESULT=PASS; else RESULT=FAIL; fi
say "cases=$CASES result=$RESULT"
cleanup
trap - INT TERM EXIT
cat "$SUMMARY"
[ "$RESULT" = PASS ]
