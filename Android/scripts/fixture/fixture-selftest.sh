#!/bin/bash
# fixture-selftest.sh — Android 首启夹具离线自证（P0-5；不碰设备：fake adb / fake ssh 桩）
#
# 覆盖（草案 §9 N1–N7 + 反例必红）：
#   N1 错误项断言必 FAIL（不存在锚点）
#   N2 空白点不推进 / N3 零输入等待不前进（happy 路径内）
#   N4 --step-deadline 超时必 TIMEOUT（rc=8）
#   N5 多机（HA2EXB0E + MDX5T20730009849）：每条 adb 带 -s、无裸 adb、对他机零调用
#   N6 recovery 立即 rc=7，命令日志零 input 行
#   N7 logcat crash 注入 ⇒ FAIL/STOP；白名单噪声 ⇒ 仍 PASS
#   反例必红：缺 -s / 裸 adb / 未清 window_dump.xml / logcat 白名单误杀 / recovery 发 input
#   附加：未知串号 rc=5、pre/post 快照比对（ok/diff）、白名单过滤单元自证
#
# 用法：bash Android/scripts/fixture/fixture-selftest.sh
set -u

SELF_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SELF_DIR/../../.." && pwd)
FIX="$SELF_DIR/android-firstboot.sh"
LIB="$SELF_DIR/lib-android-adb.sh"
SCENE="$SELF_DIR/android-firstboot-scene.tsv"
TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/fixture-selftest.XXXXXX")
if [ "${SELFTEST_KEEP:-0}" = 1 ]; then
	printf 'selftest: keep tmp %s\n' "$TMPROOT" >&2
else
	trap 'rm -rf "$TMPROOT"' EXIT
fi

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); printf 'PASS  %s\n' "$*"; }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n' "$*"; }

expect_rc() { # <name> <expect> <got>
	if [ "$2" = "$3" ]; then ok "$1 (rc=$3)"; else bad "$1 (expect rc=$2, got rc=$3)"; fi
}
expect_grep() { # <name> <file> <ERE>
	if grep -Eq -- "$3" "$2" 2>/dev/null; then ok "$1"; else bad "$1 (missing /$3/ in $2)"; fi
}
expect_not_grep() { # <name> <file> <ERE>
	if grep -Eq -- "$3" "$2" 2>/dev/null; then bad "$1 (unexpected /$3/ in $2)"; else ok "$1"; fi
}

# ============ fake 桩 ============
mkdir -p "$TMPROOT/fakebin"

cat >"$TMPROOT/fakebin/adb" <<'FAKEADB'
#!/bin/bash
# fake adb — 仅离线自证：记录完整 argv，按状态机响应。
STATE=${FAKE_STATE_DIR:?}
LOG=${FAKE_ADB_LOG:-/dev/null}
printf '%s\n' "$*" >> "$LOG"
if [ "${1:-}" != "-s" ]; then printf 'FAKE_ADB_BARE: %s\n' "$*" >> "$LOG"; fi
if [ "${1:-}" = "-s" ]; then shift 2; fi
cmd=${1:-}
[ $# -gt 0 ] && shift
cmdstr="$*"
if [ -n "${FAKE_SLOW_CMD:-}" ]; then
	case "$cmdstr" in *"$FAKE_SLOW_CMD"*) sleep 1.5 ;; esac
fi
screen=$(cat "$STATE/screen" 2>/dev/null || echo 1)
swipes=$(cat "$STATE/swipes" 2>/dev/null || echo 0)
sget() { if [ -f "$STATE/$1" ]; then cat "$STATE/$1"; else printf '%s' "${2:-}"; fi; }
focus() {
	if [ "$screen" -ge 8 ] && [ "$screen" -le 11 ]; then
		echo "Window{2 u0 com.android.settings/com.android.settings.Settings}"
	elif [ "$screen" -eq 7 ]; then
		echo "Window{1 u0 com.android.launcher3/.Launcher}"
	else
		echo "Window{3 u0 com.zui.setupwizard/.SetupWizardActivity}"
	fi
}
case "$cmd" in
	devices)
		printf 'List of devices attached\n'
		printf 'HA2EXB0E\t%s\n' "${FAKE_DEVICE_STATE:-device}"
		if [ "${FAKE_OTHER_P40:-0}" = 1 ]; then printf 'MDX5T20730009849\tdevice\n'; fi
		;;
	get-state)
		st=${FAKE_DEVICE_STATE:-device}
		echo "$st"
		[ "$st" = device ] || exit 1
		;;
	logcat)
		case "$cmdstr" in
			*crash*)
				if [ -f "$STATE/crash_after.log" ] && [ "$screen" -ge 11 ]; then
					cat "$STATE/crash_after.log"
				else
					cat "$STATE/crash_baseline.log"
				fi
				;;
			*main*) cat "$STATE/main.log" ;;
			*events*) cat "$STATE/events.log" ;;
		esac
		;;
	shell | exec-out)
		case "$cmdstr" in
			"screencap -p")
				if [ "$swipes" -gt 0 ] 2>/dev/null; then cat "$STATE/png_b.png"; else cat "$STATE/png_a.png"; fi
				;;
			"cat /sdcard/window_dump.xml") cat "$STATE/screens/${screen}.xml" ;;
			"uiautomator dump /sdcard/window_dump.xml")
				echo "UI hierchary dumped to: /sdcard/window_dump.xml"
				touch "$STATE/dump_exists"
				;;
			"rm -f /sdcard/window_dump.xml" | "rm /sdcard/window_dump.xml")
				if [ "${FAKE_KEEP_WINDOW_DUMP:-0}" != 1 ]; then rm -f "$STATE/dump_exists"; fi
				;;
			"ls /sdcard/window_dump.xml")
				if [ -f "$STATE/dump_exists" ]; then
					echo "/sdcard/window_dump.xml"
				else
					echo "ls: /sdcard/window_dump.xml: No such file or directory"
					exit 1
				fi
				;;
			"ls -la /data/local/tmp/"*)
				echo "total 0"
				echo "drwxrwx--x 2 shell shell 4096 2026-12-26 00:00 ."
				;;
			"input tap "*)
				set -- $cmdstr
				x=$3
				y=$4
				if [ "$screen" = 8 ] && [ "$x" = 300 ] && [ "$y" = 800 ]; then
					printf '9\n' > "$STATE/screen"
				elif [ "$screen" = 8 ] && [ "$x" = 300 ] && [ "$y" = 600 ]; then
					printf '10\n' > "$STATE/screen"
				elif [ "$x" = 500 ] && [ "$y" = 1000 ]; then
					printf '%s\n' "$((screen + 1))" > "$STATE/screen"
				fi
				;;
			"input swipe "*) printf '%s\n' "$((swipes + 1))" > "$STATE/swipes" ;;
			"input keyevent "*)
				case "$cmdstr" in
					*KEYCODE_HOME*) printf '7\n' > "$STATE/screen" ;;
					*KEYCODE_POWER*|*KEYCODE_SLEEP*) printf 'asleep\n' > "$STATE/power" ;;
					*KEYCODE_BACK*)
						if [ "$screen" = 9 ] || [ "$screen" = 11 ]; then printf '8\n' > "$STATE/screen"; fi
						;;
				esac
				;;
			*dumpsys\ power*)
				if [ "$(cat "$STATE/power" 2>/dev/null || echo awake)" = asleep ]; then
					echo "mWakefulness=Asleep"; echo "mScreenOn=false"
				else
					echo "mWakefulness=Awake"; echo "mScreenOn=true"
				fi
				;;
			"wm size") echo "Physical size: 3040x1902" ;;
			"getprop sys.boot_completed") sget boot_completed 1 ;;
			getprop\ *)
				key=${cmdstr#getprop }
				awk -F= -v k="$key" '$1 == k { sub(/^[^=]*=/, ""); print; exit }' "$STATE/props"
				;;
			getprop) cat "$STATE/props" ;;
			getenforce) echo Enforcing ;;
			"id -u") echo 2000 ;;
			settings\ get\ *)
				set -- $cmdstr
				sk="$3/$4"
				case "$sk" in
					global/device_provisioned | secure/user_setup_complete)
						if [ "$screen" -ge 7 ]; then echo 1; else echo 0; fi
						;;
					global/development_settings_enabled) echo 0 ;;
					global/adb_enabled) echo 1 ;;
					*) echo null ;;
				esac
				;;
			"dumpsys window windows" | dumpsys\ window*)
				f=$(focus)
				echo "mCurrentFocus=$f"
				echo "mFocusedApp=$f"
				;;
			"dumpsys activity activities")
				f=$(focus)
				echo "mResumedActivity: ActivityRecord{1 u0 $f}"
				;;
			pidof\ *)
				pkg=${cmdstr#pidof }
				case "$pkg" in
					com.android.settings)
						if [ "$screen" -ge 8 ] && [ "$screen" -le 11 ]; then echo 4321; else exit 1; fi
						;;
					*launcher*) echo 1234 ;;
					*) exit 1 ;;
				esac
				;;
			am\ start\ *)
				case "$cmdstr" in
					*APPLICATION_DEVELOPMENT_SETTINGS*)
						printf '11\n' > "$STATE/screen"
						echo "Starting: Intent { act=android.settings.APPLICATION_DEVELOPMENT_SETTINGS }"
						;;
					*) echo "Starting: Intent" ;;
				esac
				;;
			"pm list packages")
				echo "package:com.zui.setupwizard"
				echo "package:com.android.settings"
				;;
			*) echo "FAKE_ADB_UNKNOWN: $cmdstr" >> "$STATE/unknown.log" ;;
		esac
		;;
	*) echo "FAKE_ADB_UNKNOWN_CMD: $cmd" >> "$STATE/unknown.log" ;;
esac
FAKEADB

cat >"$TMPROOT/fakebin/device-ctl" <<'FAKEDCTL'
#!/bin/bash
case "${1:-}" in
	who)
		cat "${FAKE_WHO_FILE:?}"
		exit 0
		;;
	ssh)
		cat "${FAKE_SSH_FILE:?}"
		exit 0
		;;
esac
exit 2
FAKEDCTL

cat >"$TMPROOT/fakebin/slot-switch" <<'FAKESLOT'
#!/bin/bash
echo "[slot] fake status (offline selftest)"
exit 0
FAKESLOT
chmod +x "$TMPROOT/fakebin/"*

# ============ 场景状态构造 ============
write_props() {
	cat >"$STATE/props" <<'PROPS'
sys.boot_completed=1
ro.boot.slot_suffix=_a
ro.build.fingerprint=Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys
ro.debuggable=0
ro.force.debuggable=0
ro.adb.secure=1
ro.boot.veritymode=disabled
PROPS
}

write_screens() {
	cat >"$STATE/screens/1.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="欢迎" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="选择语言" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,300][900,400]" />
<node index="2" text="简体中文" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/2.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="欢迎" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="开始" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/3.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="选择 WLAN" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="跳过" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
<node index="2" text="" resource-id="" class="android.view.View" content-desc="" clickable="false" bounds="[900,1500][1000,1600]" />
</hierarchy>
XML
	cat >"$STATE/screens/4.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="用户协议" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="同意" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/5.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="登录账号" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="跳过" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/6.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="完成设置" resource-id="com.zui.setupwizard:id/title" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="完成" resource-id="" class="android.widget.Button" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/7.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="设置" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[400,900][600,1100]" />
<node index="1" text="图库" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[100,900][300,1100]" />
<node index="2" text="浏览器" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[700,900][900,1100]" />
</hierarchy>
XML
	cat >"$STATE/screens/8.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="设置" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,100][900,200]" />
<node index="1" text="关于平板" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[200,500][400,700]" />
<node index="2" text="网络与互联网" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[200,300][400,500]" />
<node index="3" text="显示" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[200,700][400,900]" />
</hierarchy>
XML
	cat >"$STATE/screens/9.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="显示" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="亮度" resource-id="" class="android.widget.TextView" content-desc="" clickable="true" bounds="[200,700][400,900]" />
</hierarchy>
XML
	cat >"$STATE/screens/10.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="关于平板" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
<node index="1" text="版本号" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,400][400,500]" />
<node index="2" text="ZUXOS_1.5.10.259_260611_PRC" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,500][900,600]" />
<node index="3" text="型号" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,600][400,700]" />
</hierarchy>
XML
	cat >"$STATE/screens/11.xml" <<'XML'
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
<node index="0" text="开发人员选项" resource-id="" class="android.widget.TextView" content-desc="" clickable="false" bounds="[100,200][900,300]" />
</hierarchy>
XML
}

write_pngs() {
	python3 - "$STATE" <<'PY'
import struct, sys, zlib, os
state = sys.argv[1]
def png(path, pixels):
    w = h = 2
    raw = b""
    for row in pixels:
        raw += b"\x00" + b"".join(bytes(p) for p in row)
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
a = [[(10, 10, 10, 255), (10, 10, 10, 255)], [(10, 10, 10, 255), (10, 10, 10, 255)]]
b = [[(200, 30, 30, 255), (10, 10, 10, 255)], [(10, 10, 10, 255), (30, 200, 30, 255)]]
png(os.path.join(state, "png_a.png"), a)
png(os.path.join(state, "png_b.png"), b)
PY
}

who_device() {
	cat >"$STATE/who.txt" <<EOF
本机平板（TB322FC/elden）
  ssh 目标 : root@192.168.7.1（USB-NCM；不通先 sudo kernel/usb/scripts/ncm-host-up.sh）
  状态     : **SSH 不通**（可能在 BL/fastboot，或宿主 NCM 未起）
adb 侧（⚠ 这些都不是本机平板，禁止任何写操作）
  HA2EXB0E  ${1:-device}  = 本机平板串号（ELDEN_SERIAL 指定；只在 Android/BL 时出现）
${2:-}
EOF
}

who_linux() {
	cat >"$STATE/who.txt" <<'EOF'
本机平板（TB322FC/elden）
  ssh 目标 : root@192.168.7.1（USB-NCM；不通先 sudo kernel/usb/scripts/ncm-host-up.sh）
  状态     : 在线（Linux）  内核=6.12.0-vk189-g0c176e8fd5eb  host=elden
  active槽 : _b ✓ Linux 槽（dtbo_b 假件）—— fastboot boot 安全
adb 侧（⚠ 这些都不是本机平板，禁止任何写操作）
  无设备（正常：本机平板在 Linux 时不走 adb）
EOF
}

setup_case() { # <name>
	CDIR="$TMPROOT/$1"
	CASE_EV="$CDIR/ev"
	STATE="$CDIR/state"
	mkdir -p "$STATE/screens" "$CASE_EV"
	printf '1\n' >"$STATE/screen"
	printf '0\n' >"$STATE/swipes"
	printf '1\n' >"$STATE/boot_completed"
	write_props
	write_screens
	write_pngs
	: >"$STATE/crash_baseline.log"
	: >"$STATE/main.log"
	: >"$STATE/events.log"
	who_device device ""
	cat >"$STATE/ssh.txt" <<'EOF'
uname_r=6.12.0-vk189-g0c176e8fd5eb
qbootctl=Current slot: _b
boot_b_sha=d7265948aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaae46b41
misc_head4k_sha=8ac9baa0ce2f52dda6debef8f8ffb4fcd8e85d44bf05882dbcb552dd06b46881
linux17_head_sha=1111111111111111111111111111111111111111111111111111111111111111
linux17_fs_id=f00ac2ea-259b-4021-9c22-973fd1f9de4b:203000000000
drm_dpms=On
bl_power=0
actual_brightness=1024
idle_delay=uint32 0
EOF
	: >"$CDIR/adb.argv.log"
}

run_fixture() { # <case-dir> <phase> [args...]
	local cdir=$1 phase=$2
	shift 2
	env PATH="$TMPROOT/fakebin:$PATH" \
		FIX_DEVICE_CTL="$TMPROOT/fakebin/device-ctl" \
		FIX_SLOT_SWITCH="$TMPROOT/fakebin/slot-switch" \
		FAKE_STATE_DIR="$cdir/state" \
		FAKE_ADB_LOG="$cdir/adb.argv.log" \
		FAKE_WHO_FILE="$cdir/state/who.txt" \
		FAKE_SSH_FILE="$cdir/state/ssh.txt" \
		FAKE_DEVICE_STATE="${FAKE_DEVICE_STATE:-device}" \
		FAKE_OTHER_P40="${FAKE_OTHER_P40:-0}" \
		FAKE_KEEP_WINDOW_DUMP="${FAKE_KEEP_WINDOW_DUMP:-0}" \
		FAKE_SLOW_CMD="${FAKE_SLOW_CMD:-}" \
		DEVICE_LOCK="$cdir/device.lock" \
		SCREEN_TEARDOWN_SH="$TMPROOT/fakebin/screen-teardown-stub" \
		FIX_SETTLE=0.02 FIX_NEG_WAIT=0.05 FIX_S9_SETTLE=0.05 \
		bash "$FIX" "$phase" --yes --evidence-dir "$cdir/ev" "$@"
}

# 屏态终态桩（selftest 不碰设备；真件是 device/scripts/fixture-screen-teardown.sh）
cat >"$TMPROOT/fakebin/screen-teardown-stub" <<'FAKETD'
#!/bin/sh
echo "drm_dpms=Off"
echo "screen_teardown=PASS"
exit 0
FAKETD
chmod +x "$TMPROOT/fakebin/screen-teardown-stub"

# ============ 单元：审计函数与白名单过滤 ============
. "$LIB"

printf '== 单元：审计 / 过滤 ==\n'
printf 'adb shell id\n' >"$TMPROOT/bad_bare.log"
printf '[dry-run] adb -s HA2EXB0E shell id\n[ok] host device-ctl who\n' >"$TMPROOT/good.log"
fix_audit_text_no_bare_adb "$TMPROOT/good.log" HA2EXB0E && ok "audit: 合法文本通过" || bad "audit: 合法文本误判"
fix_audit_text_no_bare_adb "$TMPROOT/bad_bare.log" HA2EXB0E && bad "反例：裸 adb 未检出" || ok "反例：裸 adb 必红"
printf 'adb -s HA2EXB0E shell id\nadb -s HA2EXB0E shell input tap 1 1\n' >"$TMPROOT/has_input.log"
fix_audit_no_input "$TMPROOT/has_input.log" && bad "反例：input 行未检出" || ok "反例：recovery 发 input 必红"
printf 'adb -s HA2EXB0E shell id\n' >"$TMPROOT/no_input.log"
fix_audit_no_input "$TMPROOT/no_input.log" && ok "audit: 零 input 通过" || bad "audit: 零 input 误判"
printf 'adb -s HA2EXB0E shell id\nadb -s MDX5T20730009849 get-state\n' >"$TMPROOT/foreign.log"
fix_audit_no_foreign_serial "$TMPROOT/foreign.log" HA2EXB0E && bad "反例：他机串号未检出" || ok "反例：他机调用必红"

printf 'linker: vendor.qti.qvirt-service_rs: cannot find liblogger.dylib.so\nseapp: vendor.qti.frameworks.utils context error\n' |
	fix_filter_logcat_noise >"$TMPROOT/noise.out"
[ -s "$TMPROOT/noise.out" ] && bad "过滤：白名单噪声未滤掉" || ok "过滤：白名单噪声滤掉"
printf 'FATAL EXCEPTION: main vendor.qti.qvirt-service_rs liblogger.dylib.so\n' |
	fix_filter_logcat_noise >"$TMPROOT/crash_keep.out"
grep -q 'FATAL EXCEPTION' "$TMPROOT/crash_keep.out" && ok "反例：崩溃行含 liblogger 不被误杀" || bad "反例：白名单误杀崩溃行"

# ============ dry-run 审计（不碰设备） ============
printf '== dry-run 审计 ==\n'
OUT="$TMPROOT/dryrun.out"
ELDEN_SERIAL=HA2EXB0E bash "$FIX" run --dry-run >"$OUT" 2>&1
expect_rc "dry-run(run) rc" 0 $?
fix_audit_text_no_bare_adb "$OUT" HA2EXB0E && ok "dry-run 输出无裸 adb（每条带 -s）" || bad "dry-run 输出出现裸 adb/缺 -s"
expect_grep "dry-run 含计划 adb 行" "$OUT" "\[dry-run\] adb -s HA2EXB0E shell 'uiautomator dump"
expect_not_grep "dry-run 不创建证据目录" "$OUT" "evidence-dir \(created\)"
[ ! -d "$ROOT/Android/reports/artifacts/android-zuxos-firstboot-fixture-dryrun" ] && ok "dry-run 未落盘（未创建 evidence dir）" || bad "dry-run 落了目录"
ELDEN_SERIAL=HA2EXB0E bash "$FIX" run --dry-run --serial TEST123 >"$TMPROOT/dryrun-serial.out" 2>&1
fix_audit_text_no_bare_adb "$TMPROOT/dryrun-serial.out" TEST123 && ok "--serial 覆盖后每条 adb 带 -s TEST123" || bad "--serial 覆盖失效"

# ============ N5 + happy path（N2/N3 在流程内） ============
printf '== N5 多机 + happy path ==\n'
setup_case n5
who_device device '  MDX5T20730009849  device  = P40pro（他人机；device/docs/DEVICE/README §1.1 已登记）'
FAKE_OTHER_P40=1 run_fixture "$CDIR" run >"$TMPROOT/n5.out" 2>&1
rc=$?
expect_rc "happy run rc" 0 "$rc"
expect_grep "summary phase=run" "$CASE_EV/summary.txt" '^phase=run$'
expect_grep "summary layer=L0" "$CASE_EV/summary.txt" '^layer=L0$'
expect_grep "summary hil:unexecuted" "$CASE_EV/summary.txt" '^hil:unexecuted$'
expect_grep "summary screens_passed" "$CASE_EV/summary.txt" '^screens_passed=11/11$'
expect_grep "summary assert:identity=PASS" "$CASE_EV/summary.txt" '^assert:identity=PASS$'
expect_grep "summary assert:no_crash=PASS" "$CASE_EV/summary.txt" '^assert:no_crash=PASS$'
expect_grep "summary negative:N2=PASS" "$CASE_EV/summary.txt" '^negative:N2=PASS$'
expect_grep "summary negative:N3=PASS" "$CASE_EV/summary.txt" '^negative:N3=PASS$'
expect_grep "summary restore=ok" "$CASE_EV/summary.txt" '^restore=ok$'
expect_grep "summary screen_teardown=PASS（Android run 相位熄屏）" "$CASE_EV/summary.txt" '^screen_teardown=PASS$'
expect_grep "summary rc=0" "$CASE_EV/summary.txt" '^rc=0$'
expect_grep "N3 summary 含 negative 行" "$CASE_EV/logs/step-N3.log" 'wait_no_input 0\.05s'
if [ -s "$STATE/unknown.log" ]; then bad "fake adb 收到未知命令：$(cat "$STATE/unknown.log")"; else ok "无未知 fake 命令"; fi
fix_audit_text_no_bare_adb "$CASE_EV/cmd.log" HA2EXB0E && ok "N5 cmd.log 每条 adb 带 -s HA2EXB0E" || bad "N5 cmd.log 缺 -s/裸 adb"
fix_audit_no_foreign_serial "$CASE_EV/cmd.log" HA2EXB0E && ok "N5 cmd.log 无他机串号" || bad "N5 cmd.log 出现他机串号"
if grep -Ev '^-s HA2EXB0E( |$)' "$CDIR/adb.argv.log" >"$TMPROOT/n5_bad_argv.log" && [ -s "$TMPROOT/n5_bad_argv.log" ]; then
	bad "N5 fake adb 收到缺 -s 的 argv"
else
	ok "N5 fake adb argv 全部 -s HA2EXB0E"
fi
if grep -q 'MDX5T20730009849' "$CDIR/adb.argv.log"; then bad "N5 对他机有调用"; else ok "N5 对 MDX5 他机零调用"; fi
expect_grep "N5 他机仅在 who.log 打印" "$CASE_EV/logs/who.log" 'MDX5T20730009849'

# ============ collect 只读模式 ============
printf '== collect 只读 ==\n'
setup_case collect1
run_fixture "$CDIR" collect >"$TMPROOT/collect.out" 2>&1
expect_rc "collect rc" 0 $?
expect_grep "collect summary phase=collect" "$CASE_EV/summary.txt" '^phase=collect$'
expect_grep "collect summary collect=done" "$CASE_EV/summary.txt" '^collect=done$'
if grep -q 'input' "$CDIR/adb.argv.log" 2>/dev/null; then bad "collect 只读却发 input"; else ok "collect 零 input"; fi
expect_grep "collect 落盘 texts（锚点回填面）" "$CASE_EV/logs/collect-01-texts.txt" '欢迎'

# ============ N1 错误锚点必 FAIL ============
printf '== N1 错误项断言 ==\n'
setup_case n1
awk -F'\t' -v OFS='\t' '$1 == "S1a" { $5 = "__fixture_missing_none__" } { print }' "$SCENE" >"$CDIR/scene.tsv"
run_fixture "$CDIR" run --scene "$CDIR/scene.tsv" >"$TMPROOT/n1.out" 2>&1
rc=$?
expect_rc "N1 不存在锚点必 FAIL" 1 "$rc"
expect_grep "N1 summary step:S1a=FAIL" "$CASE_EV/summary.txt" '^step:S1a=FAIL'

# ============ N4 等待超时 ============
printf '== N4 step-deadline TIMEOUT ==\n'
setup_case n4
FAKE_SLOW_CMD="uiautomator dump" run_fixture "$CDIR" run --step-deadline 1 >"$TMPROOT/n4.out" 2>&1
rc=$?
expect_rc "N4 step-deadline 超时必 rc=8" 8 "$rc"
expect_grep "N4 summary rc=8" "$CASE_EV/summary.txt" '^rc=8$'
expect_grep "N4 summary 标 TIMEOUT 原因" "$CASE_EV/summary.txt" 'step-deadline 超时'

# ============ N6 recovery 停手（零 input） ============
printf '== N6 recovery 停手门 ==\n'
setup_case n6
who_device recovery ""
FAKE_DEVICE_STATE=recovery run_fixture "$CDIR" run >"$TMPROOT/n6.out" 2>&1
rc=$?
expect_rc "N6 recovery 立即 rc=7" 7 "$rc"
expect_grep "N6 summary rc=7" "$CASE_EV/summary.txt" '^rc=7$'
fix_audit_no_input "$CASE_EV/cmd.log" && ok "N6 cmd.log 零 input 行" || bad "N6 cmd.log 出现 input 行"
if grep -q 'input' "$CDIR/adb.argv.log" 2>/dev/null; then bad "N6 fake adb 收到 input"; else ok "N6 fake adb 零 input 调用"; fi

# ============ 附加：未知串号 rc=5 ============
printf '== 未知串号归属不符 ==\n'
setup_case unk
who_device device '  ZZUNKNOWN999  device  = 未知串号（先查 device/docs/DEVICE/README §1.1 再动）'
run_fixture "$CDIR" run >"$TMPROOT/unk.out" 2>&1
expect_rc "未知串号 rc=5" 5 $?

# ============ N7 logcat 崩溃灵敏性 / 白名单 ============
printf '== N7 logcat 崩溃断言 ==\n'
setup_case n7crash
cat >"$STATE/crash_after.log" <<'CRASH'
12-25 10:00:00.000  1234  1234 E AndroidRuntime: FATAL EXCEPTION: main
12-25 10:00:00.000  1234  1234 E AndroidRuntime: Process: com.android.settings, PID: 1234
12-25 10:00:00.000  1234  1234 E AndroidRuntime: java.lang.RuntimeException: failed to set system property "persist.logd.logpersistd.buffer" to ""
CRASH
run_fixture "$CDIR" run >"$TMPROOT/n7crash.out" 2>&1
rc=$?
expect_rc "N7 注入 12-25 崩溃必 STOP rc=7" 7 "$rc"
expect_grep "N7 crash summary assert:no_crash=FAIL" "$CASE_EV/summary.txt" '^assert:no_crash=FAIL$'
expect_grep "N7 crash 落盘 step-S9-crash-new.log" "$CASE_EV/logs/step-S9-crash-new.log" 'RuntimeException: failed to set system property'

setup_case n7noise
cat >"$STATE/crash_after.log" <<'NOISE'
12-25 10:00:01.000  100  100 E linker  : vendor.qti.qvirt-service_rs: cannot locate symbol in liblogger.dylib.so
12-25 10:00:02.000  101  101 E seapp   : vendor.qti.frameworks.utils seapp context error
NOISE
run_fixture "$CDIR" run >"$TMPROOT/n7noise.out" 2>&1
rc=$?
expect_rc "N7 白名单噪声仍 PASS" 0 "$rc"
expect_grep "N7 noise summary assert:no_crash=PASS" "$CASE_EV/summary.txt" '^assert:no_crash=PASS$'

setup_case n7mixed
cat >"$STATE/crash_after.log" <<'MIXED'
12-25 10:00:01.000  100  100 E linker  : vendor.qti.qvirt-service_rs: cannot locate symbol in liblogger.dylib.so
12-25 10:00:00.000  1234  1234 E AndroidRuntime: FATAL EXCEPTION: main
12-25 10:00:00.000  1234  1234 E AndroidRuntime: Process: com.android.settings, PID: 1234
MIXED
run_fixture "$CDIR" run >"$TMPROOT/n7mixed.out" 2>&1
expect_rc "N7 噪声+真崩溃必 FAIL/STOP" 7 $?

setup_case n7liblogger
cat >"$STATE/crash_after.log" <<'LIBLOG'
12-25 10:00:00.000  1234  1234 E AndroidRuntime: FATAL EXCEPTION: main vendor.qti.qvirt-service_rs liblogger.dylib.so
12-25 10:00:00.000  1234  1234 E AndroidRuntime: Process: com.android.settings, PID: 1234
LIBLOG
run_fixture "$CDIR" run >"$TMPROOT/n7lib.log" 2>&1
expect_rc "反例：白名单模式行含崩溃标记必红" 7 $?

# ============ 反例：未清 window_dump.xml ============
printf '== 反例：残留 window_dump.xml ==\n'
setup_case resid
FAKE_KEEP_WINDOW_DUMP=1 run_fixture "$CDIR" run >"$TMPROOT/resid.out" 2>&1
rc=$?
expect_rc "未清 window_dump.xml 必 FAIL rc=1" 1 "$rc"
expect_grep "残留 summary restore=diff" "$CASE_EV/summary.txt" '^restore=diff$'
expect_grep "残留 restore-run.txt 标 present" "$CASE_EV/logs/restore-run.txt" '^window_dump=present$'

# ============ pre/post 快照比对 ============
printf '== pre/post 快照 ==\n'
setup_case prepost
who_linux
run_fixture "$CDIR" pre >"$TMPROOT/pre.out" 2>&1
expect_rc "pre rc" 0 $?
expect_grep "pre restore-pre.txt 有 uname" "$CASE_EV/logs/restore-pre.txt" '^uname_r=6\.12\.0-vk189-g0c176e8fd5eb$'
expect_grep "pre restore-pre.txt 含 drm_dpms" "$CASE_EV/logs/restore-pre.txt" '^drm_dpms=On$'
expect_grep "pre restore-pre.txt 含 idle_delay" "$CASE_EV/logs/restore-pre.txt" '^idle_delay=uint32 0$'
run_fixture "$CDIR" post >"$TMPROOT/post.out" 2>&1
expect_rc "post rc" 0 $?
expect_grep "post summary restore=ok" "$CASE_EV/summary.txt" '^restore=ok$'
expect_grep "post summary assert:restore_post=PASS" "$CASE_EV/summary.txt" '^assert:restore_post=PASS$'
expect_grep "post summary assert:screen_teardown=PASS" "$CASE_EV/summary.txt" '^assert:screen_teardown=PASS$'
expect_grep "post summary screen_teardown=PASS" "$CASE_EV/summary.txt" '^screen_teardown=PASS$'

setup_case postdiff
who_linux
run_fixture "$CDIR" pre >"$TMPROOT/pre2.out" 2>&1
sed -i 's/^boot_b_sha=d7265948/boot_b_sha=deadbeef/' "$STATE/ssh.txt"
run_fixture "$CDIR" post >"$TMPROOT/post2.out" 2>&1
expect_rc "post 快照不符 rc=1" 1 $?
expect_grep "postdiff summary restore=diff" "$CASE_EV/summary.txt" '^restore=diff$'

# ============ 汇总 ============
printf '\n==== fixture-selftest: PASS=%d FAIL=%d ====\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
