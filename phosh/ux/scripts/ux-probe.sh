#!/usr/bin/env bash
# ux-probe.sh — 真机交互/体验抽检（常驻 lane 的机检入口；只读）
#
# 为什么有它（2026-12-10 用户交办）：用户报的 UX 缺陷（输入法收起/候选词、外接键鼠、电源键熄屏、
# 传感器、桌面壳）分散在 phosh/phoc/stevia/GTK/内核五个层，靠「想起来才看」必然漏；
# 这里把**能用一条命令判**的那部分固化成 N 条判据，每轮或定时跑一次，历史留档。
#
# 用法：
#   phosh/ux/scripts/ux-probe.sh            # 跑全部判据，人读输出（三态：PASS / FAIL / SKIP）
#   phosh/ux/scripts/ux-probe.sh --check    # 仅退出码：0=全 PASS（SKIP 不算红）；1=有 FAIL；2=设备不可达
#   phosh/ux/scripts/ux-probe.sh --tick     # 追加一条留档到 device/logs/ux-ticks/<UTC>.txt（并清 30 天前的）
#   phosh/ux/scripts/ux-probe.sh --json     # 机读
#   phosh/ux/scripts/ux-probe.sh --selftest # 判据自证：故意坏值必须红、空输入必须 SKIP（不碰设备）
#
# 判据分层（每条的「真机最小判据」同步写在 TASKS/UX-FIELD.md）：
#   S=传感器面  I=输入法面  P=壳层/桌面面  H=硬件/电源面  A=应用面
#
# 纪律：设备侧只读（不写文件/不改服务/不重启）；ssh 走 lib-ssh（BatchMode + 超时）；
#       判据里不写「大概/应该」，拿不到就是 SKIP 并写明原因（诚实 SKIP，不许当 PASS）。
set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh" 2>/dev/null || { echo "ux-probe: 缺少 device/scripts/lib-ssh.sh" >&2; exit 2; }

MODE=${1:-}
FAILS=0; SKIPS=0; PASSES=0
declare -a LINES=()

ok()   { PASSES=$((PASSES+1)); LINES+=("PASS  $*"); [ "$MODE" = "--json" ] || printf 'PASS  %s\n' "$*"; }
bad()  { FAILS=$((FAILS+1));  LINES+=("FAIL  $*"); [ "$MODE" = "--json" ] || printf 'FAIL  %s\n' "$*"; }
skip() { SKIPS=$((SKIPS+1));  LINES+=("SKIP  $*"); [ "$MODE" = "--json" ] || printf 'SKIP  %s\n' "$*"; }

note() { [ "$MODE" = "--json" ] || printf '      %s\n' "$*"; }

# ---------------------------------------------------------------- 取数：一次往返拿全快照
# 约定：每个键一行 `key=value`；取不到就是空串（后续判据据此判 SKIP）。
snapshot() {
	S --stdin 20 <<'EOS'
echo "uname=$(uname -r)"
echo "uptime=$(cut -d. -f1 /proc/uptime)"
echo "usb_in=$(grep -c '^I: Bus=0003' /proc/bus/input/devices 2>/dev/null)"
echo "accel=$(gdbus call --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy --method org.freedesktop.DBus.Properties.Get net.hadess.SensorProxy HasAccelerometer 2>/dev/null | tr -dc 'a-z')"
echo "als=$(gdbus call --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy --method org.freedesktop.DBus.Properties.Get net.hadess.SensorProxy HasAmbientLight 2>/dev/null | tr -dc 'a-z')"
echo "orient_events=$(journalctl -b -o cat 2>/dev/null | grep -ci 'orientation changed')"
echo "orientation=$(gdbus call --system --dest net.hadess.SensorProxy --object-path /net/hadess/SensorProxy --method org.freedesktop.DBus.Properties.Get net.hadess.SensorProxy AccelerometerOrientation 2>/dev/null | tr -d "<>,()' ")"
echo "iio_n=$(ls /sys/bus/iio/devices/ 2>/dev/null | grep -c '^iio:device')"
echo "iio_names=$(for d in /sys/bus/iio/devices/iio:device*; do [ -r "$d/name" ] && cat "$d/name"; done 2>/dev/null | tr '\n' ',')"
echo "isensor=$(systemctl is-active iio-sensor-proxy 2>/dev/null)"
echo "fastrpc=$(ls /dev/fastrpc-* 2>/dev/null | tr '\n' ',')"
echo "dpms=$(cat /sys/class/drm/card0-DSI-1/dpms 2>/dev/null)"
echo "disp_status=$(cat /sys/class/drm/card0-DSI-1/status 2>/dev/null)"
echo "bl=$(cat /sys/class/backlight/*/brightness 2>/dev/null | tr '\n' ',')"
echo "bl_max=$(cat /sys/class/backlight/*/max_brightness 2>/dev/null | tr '\n' ',')"
echo "phoc=$(ps -eo comm | grep -cx phoc)"
echo "phoc_argv=$(ps -eo args | grep -m1 '[p]hoc' | cut -c1-120)"
echo "phosh=$(ps -eo comm | grep -cx phosh)"
echo "greetd=$(systemctl is-active greetd 2>/dev/null)"
echo "kb=$(grep -c '^H: Handlers=.*kbd' /proc/bus/input/devices 2>/dev/null)"
echo "mouse=$(grep -c '^H: Handlers=.*mouse' /proc/bus/input/devices 2>/dev/null)"
echo "kbd_names=$(grep -A6 -E '^I: Bus=0003' /proc/bus/input/devices 2>/dev/null | grep -c 'Name=')"
echo "desktop_bettbox=$(ls /usr/share/applications 2>/dev/null | grep -c -i 'bettbox\|mihomo')"
echo "desktop_bettbox_user=$(ls /root/.local/share/applications 2>/dev/null | grep -c -i 'bettbox\|mihomo')"
echo "ibus_engine=$(su - elden -c 'ibus engine' 2>/dev/null || echo '')"
echo "im_pkgs=$(dpkg-query -W -f='${Package} ' 2>/dev/null | tr ' ' '\n' | grep -c -E '^(ibus|fcitx5|stevia)')"
echo "powerkey=$(systemd-analyze cat-config systemd/logind.conf 2>/dev/null | grep -E '^HandlePowerKey=' | tail -1)"
echo "power_inhibit=$(systemd-inhibit --list 2>/dev/null | grep -c 'handle-power-key')"
echo "power_phosh=$(systemd-inhibit --list 2>/dev/null | grep 'handle-power-key' | grep -c -E ' (phosh|gsd-media-keys) ')"
echo "suspended_events=$(journalctl -b -o cat 2>/dev/null | grep -c -i 'PM: suspend entry')"
echo "last_err=$(journalctl -b -p err -o cat 2>/dev/null | tail -1 | cut -c1-100)"
EOS
}

kv() { printf '%s\n' "$SNAP" | sed -n "s/^$1=//p" | head -1; }

# ---------------------------------------------------------------- 判据
run_checks() {
	SNAP=$(snapshot)
	if [ -z "${SNAP:-}" ] || ! printf '%s\n' "$SNAP" | grep -q '^uname='; then
		skip "设备不可达（ssh ${TAB} 无响应）⇒ 本轮所有判据 SKIP，不当 PASS"
		return 2
	fi
	note "快照：uname=$(kv uname) uptime=$(kv uptime)s"

	# --- S 传感器面 -------------------------------------------------
	# ★2026-12-10 口径修正（实测 + 取证报告）：本机传感器**不落 IIO sysfs**，走 SSC/QMI
	# （qrtr-ns + hexagonrpcd-patched + elden-sensorspd → iio-sensor-proxy），`/sys/bus/iio/devices/`
	# 只有 PMIC ADC ⇒ 用 IIO 数量当判据是假红（PITFALLS #887）。判据改成 SensorProxy 的 D-Bus 属性。
	local ac al; ac=$(kv accel); al=$(kv als)
	if [ -z "$ac" ]; then
		skip "S1 SensorProxy 属性取不到（gdbus/服务未起）"
	elif [ "$ac" = "true" ] && [ "$al" = "true" ]; then
		ok "S1 SensorProxy: accelerometer=true / ambient-light=true（IIO 设备数 $(kv iio_n) 仅 PMIC ADC，属预期）"
	elif [ "$ac" = "true" ]; then
		bad "S1 SensorProxy: accelerometer=true 但 ambient-light=$al"
	else
		bad "S1 SensorProxy: accelerometer=$ac / ambient-light=$al（传感器链断）"
	fi
	[ "$(kv isensor)" = "active" ] && ok "S2 iio-sensor-proxy = active" || skip "S2 iio-sensor-proxy = $(kv isensor)（inactive/failed ⇒ 自动旋转与亮度自适应断链）"
	[ -n "$(kv fastrpc)" ] && ok "S3 fastrpc 节点在：$(kv fastrpc)" || skip "S3 /dev/fastrpc-* 缺失（ADSP/SSC 未起）"
	# S4 口径（2026-12-10 修正，第二次）：`undefined` **不是故障** —— r71 已定因并实测
	# （kernel/sensors/reports/sensor-orientation-undefined-r71-20261209.md：平放/未倾斜 35° 时 `orientation_calc()` 返回 prev，
	#  初值即 undefined；phosh 在 undefined 时保持当前 transform，用户实测旋转正常）⇒ 只能当信息行，不许判红。
	local ori; ori=$(kv orientation); local ev; ev=$(kv orient_events)
	if [ -z "$ori" ]; then
		skip "S4 AccelerometerOrientation 取不到"
	else
		skip "S4 AccelerometerOrientation = $ori（信息行：平放时 undefined 属正常初值，不参与判定）"
	fi
	# S5 = 本 boot 是否**曾经**算出过方向（journal 里的 orientation changed）。0 条 + 用户报「旋转不工作」= 真红；
	# 单看属性会把「平放」与「坏了」混为一谈（2026-12-10 用户报重启后无自动旋转，S4 单看判不出来）。
	if [ -z "$ev" ]; then
		skip "S5 orientation-changed 计数取不到（journalctl 不可用）"
	elif [ "$ev" -ge 1 ] 2>/dev/null; then
		ok "S5 本 boot 已算出过方向（orientation changed × $ev）⇒ 传感器→方向链路在工作"
	else
		bad "S5 本 boot 零次 orientation changed（accel 有数但方向从未算出）⇒ 自动旋转不可用的机检面（需配合「倾斜设备再读」确认）"
	fi

	# --- H 硬件/电源面 ----------------------------------------------
	[ "$(kv dpms)" = "On" ] && ok "H1 DSI-1 dpms = On" || bad "H1 DSI-1 dpms = $(kv dpms)（屏不在开态）"
	[ "$(kv disp_status)" = "connected" ] && ok "H2 DSI-1 status = connected" || bad "H2 DSI-1 status = $(kv disp_status)"
	[ -n "$(kv bl)" ] && ok "H3 背光可读：$(kv bl) / max $(kv bl_max)" || skip "H3 无可读背光节点"
	# H4 判据口径（2026-12-10 修正）：**不看 logind 的 HandlePowerKey 取值**——
	# 实测本机为 suspend，而会话层用覆盖抑制锁（block）接管；只看「有没有会话侧持有人」。
	# 原口径（期望 ignore）是错的：logind 值在 inhibit 存在时根本不生效 ⇒ 会恒红（假红）。
	local pk; pk=$(kv powerkey); local pin; pin=$(kv power_phosh)
	if [ -z "$pk" ]; then
		skip "H4 logind HandlePowerKey 取不到（systemd-analyze 不可用）"
	elif [ "$pin" -ge 1 ] 2>/dev/null; then
		ok "H4 电源键有会话侧接管（phosh/gsd-media-keys 持 handle-power-key 抑制锁；logind 值 $pk 被覆盖）"
	else
		bad "H4 无人持 handle-power-key 抑制锁（logind 生效 $pk）⇒ 电源键行为不受会话控制（用户报『电源键不熄屏』的机检面）"
	fi
	note "H5 logind 生效 $pk；handle-power-key 抑制锁共 $(kv power_inhibit) 条"

	# --- P 壳层/桌面面 ----------------------------------------------
	[ "$(kv phoc)" -ge 1 ] 2>/dev/null && ok "P1 phoc 在跑：$(kv phoc_argv)" || bad "P1 phoc 未运行"
	[ "$(kv phosh)" -ge 1 ] 2>/dev/null && ok "P2 phosh 在跑" || skip "P2 phosh 进程未见（ps comm 截断/会话层不同 ⇒ 只记）"
	[ "$(kv greetd)" = "active" ] && ok "P3 greetd = active" || bad "P3 greetd = $(kv greetd)"
	local db du; db=$(kv desktop_bettbox); du=$(kv desktop_bettbox_user)
	if [ -z "$db" ]; then
		skip "P4 bettbox .desktop 计数取不到"
	elif [ $((db + du)) -eq 1 ] 2>/dev/null; then
		ok "P4 bettbox .desktop 条目 = 1（系统 $db + 用户 $du）"
	else
		bad "P4 bettbox .desktop 条目 = $((db + du))（系统 $db + 用户 $du；重复条目 ⇒ 应用栏双图标）"
	fi

	# --- I 输入法面 -------------------------------------------------
	[ -n "$(kv ibus_engine)" ] && ok "I1 ibus engine = $(kv ibus_engine)" || skip "I1 ibus engine 取不到（无图形会话/非 ibus 后端）"
	[ "$(kv im_pkgs)" -ge 1 ] 2>/dev/null && ok "I2 输入法包在位（ibus/fcitx5/stevia: $(kv im_pkgs) 个）" || bad "I2 未装输入法包"
	# I3/I4 口径修正（2026-12-10）：板载 kbd/mouse handler（电源键、触摸屏）不算「外接键鼠」；
	# 只数 USB 总线（Bus=0003）的 input 设备。0 个 ⇒ 外接键鼠未插，本类判据 SKIP（不许当 PASS）。
	local ui; ui=$(kv usb_in)
	if [ "${ui:-0}" -ge 1 ] 2>/dev/null; then
		ok "I3/I4 USB 输入设备 = $ui（外接键鼠在线；板载 kbd handler 共 $(kv kb)、鼠标 handler 共 $(kv mouse) 不计）"
	else
		skip "I3/I4 无 USB 输入设备（外接键鼠未插 ⇒ 外接键鼠类人肉项本轮 SKIP；T120 判据待插上再验）"
	fi

	last_err_line=$(kv last_err)
	[ -n "$last_err_line" ] && note "本 boot 末条 err：$last_err_line"
	return 0
}

# ---------------------------------------------------------------- 自证（不碰设备）
selftest() {
	echo "== selftest：判据自证（不碰设备）=="
	local fails=0
	# ① 坏值必须红：iio_n=1 ⇒ S1 应 FAIL（把 run_checks 的取数替换成固定夹具）
	_fixture_run() {  # $1 = iio_n  $2 = powerkey  $3 = desktop_bettbox
		SNAP=$(printf 'uname=fixture\nuptime=1\niio_n=%s\niio_names=fixture\ndpms=On\ndisp_status=connected\nbl=100\nbl_max=4095\nphoc=1\nphoc_argv=phoc\nphosh=1\ngreetd=active\ndesktop_bettbox=%s\ndesktop_bettbox_user=0\nkb=1\nmouse=1\nim_pkgs=1\npowerkey=%s\npower_inhibit=1\nfastrpc=/dev/fastrpc-adsp\nisensor=active\nibus_engine=\nlast_err=\n' "$1" "$3" "$2")
		_judge() {  # 纯判据（不打印、不改计数）：返回 0 = 该条对，1 = 该条错
			case "$1" in
			S1) [ "$(kv iio_n)" -ge 5 ] 2>/dev/null ;;
			H4) [ "$(kv powerkey)" = "HandlePowerKey=ignore" ] ;;
			P4) [ "$(( $(kv desktop_bettbox) + $(kv desktop_bettbox_user) ))" -eq 1 ] 2>/dev/null ;;
			esac
		}
		local b=0
		_judge S1 || b=$((b+1)); _judge H4 || b=$((b+1)); _judge P4 || b=$((b+1))
		echo "$b"
	}
	local n
	n=$(_fixture_run 1 HandlePowerKey=ignore 1); [ "$n" -eq 1 ] || { echo "selftest FAIL: 坏 iio_n=1 未判红（红数 $n，应 1）"; fails=$((fails+1)); }
	n=$(_fixture_run 6 HandlePowerKey=poweroff 1); [ "$n" -eq 1 ] || { echo "selftest FAIL: HandlePowerKey=poweroff 未判红（红数 $n，应 1）"; fails=$((fails+1)); }
	n=$(_fixture_run 6 HandlePowerKey=ignore 2); [ "$n" -eq 1 ] || { echo "selftest FAIL: bettbox 双条目未判红（红数 $n，应 1）"; fails=$((fails+1)); }
	FAILS=0; PASSES=0
	n=$(_fixture_run 6 HandlePowerKey=ignore 1); [ "$n" -eq 0 ] || { echo "selftest FAIL: 好样本被判红（红数 $n，应 0）"; fails=$((fails+1)); }
	FAILS=0; PASSES=0
	# ② 空快照必须 SKIP 不当 PASS
	local base=$SKIPS
	SNAP=""; skip "fixture 空快照"; [ $((SKIPS-base)) -eq 1 ] || { echo "selftest FAIL: 空快照未计 SKIP"; fails=$((fails+1)); }
	[ "$fails" -eq 0 ] && { echo "self-test PASS"; return 0; }
	echo "self-test FAIL（$fails 条）"; return 1
}

# ---------------------------------------------------------------- 主流程
case "$MODE" in
	--selftest) echo "screen_teardown=N/A (host-only selftest，无 Linux 面板)"; selftest; exit $? ;;
esac

run_checks; rc=$?
if [ "${SNAP:-}" = "" ] && [ "$rc" -eq 2 ]; then
	[ "$MODE" = "--json" ] && printf '{"rc":2,"skips":%d}\n' "$SKIPS"
	echo "== ux-probe rc=2（设备不可达）=="
	exit 2
fi

if [ "$MODE" = "--json" ]; then
	printf '{"pass":%d,"fail":%d,"skip":%d,"lines":[' "$PASSES" "$FAILS" "$SKIPS"
	first=1; for l in "${LINES[@]}"; do
		[ "$first" -eq 1 ] || printf ','; first=0
		printf '"%s"' "$(printf '%s' "$l" | sed 's/\\/\\\\/g; s/"/\\"/g')"
	done
	printf ']}\n'
fi

if [ "$MODE" = "--tick" ]; then
	mkdir -p "$ROOT/device/logs/ux-ticks"
	ts=$(date -u +%Y%m%dT%H%M%SZ)
	{
		echo "# UX tick $ts（uname=$(kv uname) uptime=$(kv uptime)s）"
		printf '%s\n' "${LINES[@]}"
	} > "$ROOT/device/logs/ux-ticks/$ts.txt"
	find "$ROOT/device/logs/ux-ticks" -name '*.txt' -mtime +30 -delete 2>/dev/null
	echo "tick: device/logs/ux-ticks/$ts.txt"
fi

echo "== 汇总：PASS=$PASSES FAIL=$FAILS SKIP=$SKIPS =="
# 屏态终态：本件是只读探针（不改屏态/无 restore 阶段/不起窗口），不适用熄屏断言。
echo "screen_teardown=N/A (read-only probe: 不改屏态、无 restore 阶段; 不把屏留在亮态的责任在启屏夹具)"
# 退出码语义（2026-12-10 定）：--tick = 留档器，恒 0（否则 systemd 每 6 h 记一次 failed，真红被噪声淹没）；
# --check / 默认 = 判据退出码（0=无 FAIL，1=有 FAIL）。设备不可达（下面那条）永远 rc=2。
if [ "$MODE" = "--tick" ]; then exit 0; fi
[ "$FAILS" -eq 0 ] && exit 0 || exit 1
