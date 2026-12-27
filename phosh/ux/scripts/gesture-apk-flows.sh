#!/bin/bash
# gesture-apk-flows.sh — 三件「真人/目视」验收的机器判据（T36a / T36b / T51）
#
# 背景：这三件的余项一直写着「需真人手势 / 需目视」，本脚本各给它一条 machine check：
#   T36a  back-swipe-osk         OSK 弹出时从屏幕左缘向内滑 ⇒ 最上层 toplevel 被 pop/关闭
#   T36b  back-swipe-fullscreen  全屏视频内做同一条手势 ⇒ 窗口退出全屏或关闭
#   T36c  back-swipe-config      **配置/映射层**：起一只测试用 lisgd 绑注入节点 ⇒ 断言「transform →
#                                物理边/方向档 → 回调」与表一致，且换 transform 后原边**不**触发
#   T51   apk-roundtrip          apk 真装真卸 roundtrip（GUI 目视 + 装完查包 + 卸完查无 + 残留 0）
#
# T36c 的定位（别搞混）：它证的是**配置层**（scripts 与 lisgd-edge-swipe 的手势表/方向映射/回调），
# 不证「phoc 把触摸投给谁、窗口真的关不关」——后两者在**部署实例**层不可注入验证
# （deployed lisgd 按名字绑物理触摸屏）⇒ 仍归人工。口径出处
# phosh/archive/20261219-reports-old/t36-lisgd-automation-eval-20261201.md §2 路线 B。
# 详表 / 判别力 / 假绿风险 = phosh/archive/20261219-reports-old/gesture-apk-flows-20261201.md
#
# 用法（宿主侧运行）：
#   phosh/ux/scripts/gesture-apk-flows.sh --help
#   phosh/ux/scripts/gesture-apk-flows.sh --list
#   phosh/ux/scripts/gesture-apk-flows.sh --selftest              # 纯离线（桩 + 夹具，绝不连设备）
#   phosh/ux/scripts/gesture-apk-flows.sh --dry-run all           # 默认：只打印将执行的调用（不连设备/不建日志/不取锁）
#   phosh/ux/scripts/gesture-apk-flows.sh --go back-swipe-osk
#   phosh/ux/scripts/gesture-apk-flows.sh --go back-swipe-fullscreen [--restore]
#   GESTURE_APK_FLOWS_TEST_LISGD=1 phosh/ux/scripts/gesture-apk-flows.sh --go back-swipe-osk        # route ①
#   GESTURE_APK_FLOWS_TEST_LISGD=1 phosh/ux/scripts/gesture-apk-flows.sh --go back-swipe-fullscreen [--restore]
#   GESTURE_APK_FLOWS_TEST_LISGD=1 phosh/ux/scripts/gesture-apk-flows.sh --go back-swipe-config
#   phosh/ux/scripts/gesture-apk-flows.sh --go apk-roundtrip [--apk PATH] [--make-apk] [--keep-apk] [--force]
#   phosh/ux/scripts/gesture-apk-flows.sh --make-apk [PATH]       # 造一个最小可装 apk（默认 $DEFAULT_APK）
#
# 三项判据（一句话版）
#   back-swipe-osk        pre = 窗口列表里有「本脚本此刻起的」靶子（标题含 gaf-<ts>-<pid>）；
#                         注入物理左缘向内滑；post = 该 id 从 wlrctl toplevel list 消失 ⇒ PASS。
#                         旁证（不进 PASS 条件）：/var/log/lisgd-edge-swipe.log 的行数增量。
#   back-swipe-fullscreen 同一条手势，靶子 = 自建全屏窗（GESTURE_APK_FLOWS_MPV_BIN，带
#                         --input-ipc-server=<设备侧 socket>）；全屏事实只取自靶子自己的
#                         mpv JSON IPC（get_property fullscreen 的布尔 data）；
#                         基线必须先测到「全屏=是」，post = id 消失（关窗/被摘全屏）**或**
#                         全屏标志 是→否 ⇒ PASS；仍在且仍全屏 ⇒ FAIL；IPC 读不出 ⇒ absent ⇒ SKIP。
#   apk-roundtrip         装（apk_install.py install --execute）⇒ `adb shell pm list packages`
#                         逐字命中 `package:<pkg>` + 包数 +1；卸 ⇒ 查无 + 包数 −1；
#                         残留 0 = 三方列表查无 + `/data/data` 列表里无同名目录 + 包数回到装前。
#   两条手势项的 route ①（默认关闭，GESTURE_APK_FLOWS_TEST_LISGD=1 才跑）：部署中的 lisgd 按名字绑
#                      **物理触摸屏**，而注入走 uinput 新建的节点 ⇒ 手势到不了它（2026-12-01/12-02 实测），
#                      默认因此 SKIP。开了开关就在注入前另起一只**测试用** lisgd（ELDEN_TOUCH_NODE=本次
#                      虚拟节点 + 同一手势表 + 部署同一份 ELDEN_BACK_CMD_L/R，真的发 KEY_BACK），
#                      跑完无条件收掉（trap + 硬 TTL）；**部署中的实例一律不动**（不 stop/不 disable、不写
#                      /etc）。开了开关时 PASS/FAIL 才是「窗口真的被手势关掉」这一层的结论。
#   back-swipe-config     每个 transform（0/90/180/270）各跑「注入 + 测试用 lisgd」：
#                         ① 正控 = 该 transform 下的视觉左缘向内滑 ⇒ L 回调必须触发、R 不触发；
#                         ② 阴性对照 = **设备真机上那条边**在同一 transform 下必须不再触发 L
#                            （270 时那条边恰好是右缘 ⇒ R 必须触发，判别力更强）。
#                         两侧回调都由本脚本造的探针脚本写日志，按次数判定（不是「事件发出去了」）。
#
# 判别力（为什么不会恒 PASS；离线自检逐条覆盖，含变异测试 G-MUT）
#   1) 靶子 id 由本脚本**此刻**生成（gaf-<ts>-<pid>），pre 断言要求它逐字出现在窗口列表里；
#      用户自己的窗口（含正在放的 mpv）不可能匹配 ⇒ 没注入 / 手势没生效 / 靶子没起来，一律判红。
#   2) 主判据**不数窗口总数**，只比对这个唯一 id 的在/不在 ⇒「窗口数不变但内容变了」的假绿路不存在。
#   3) apk 项除「包名在/不在」还要求**包数 ±1** 与**装卸前后包数相等**，且包名按整行
#      `package:<pkg>` 精确比对（不是 grep 子串）⇒ 覆盖装、静默失败、同名前缀包都会红。
#   4) 变异测试 G-MUT：把判据函数逐条改坏 ⇒ 同一份夹具必须变红；改坏仍判绿 ⇒ 该用例 FAIL。
#
# 退出码：0 = 无 FAIL（允许 SKIP）；1 = 任一 FAIL；2 = 用法错；
#         3 = 前置不满足 / 设备不可达 / apk 装上了却卸不掉（BLOCKED，需人工）。
# 日志：device/out/gesture-apk-flows/<ts>/（每项一个 <flow>.log + windows-{pre,post}.txt +
#       fullscreen-{pre,post}.txt + pm-*.txt + install.json/uninstall.json + frames/*.png）
#
# 副作用（完整清单 = 报告 §副作用）
#   * 两条手势项：向设备注入触摸（uinput-touch hold-swipe）与手势链里的 KEY_BACK（uinput-back）
#     ⇒ 会真的关一个窗口，但**只关本脚本自己起的靶子**；apk 项不注入任何东西。
#   * back-swipe-fullscreen **默认不碰用户的 mpv**：只读它的进程数/窗口/像素，绝不 kill/pause/重启。
#     设备上没有全屏靶子件（GESTURE_APK_FLOWS_MPV_BIN，默认 /usr/local/bin/uinput-mpv）⇒ 该项 SKIP
#     并给部署命令，不自作主张装。`--restore` 只影响自建靶子（默认不动任何播放状态）。
#   * apk-roundtrip：在 droidloom cell 里**真装再真卸**一个小包（默认 /tmp/apk-roundtrip/tiny.apk
#     或 --apk/--make-apk 指定；没有就 SKIP，绝不碰 182 MB / 1.34 GB 的大包；>8 MiB 直接 FAIL），
#     并在平板 /tmp/apk-install 落一份 apk 副本（收尾删，--keep-apk 保留）。
#   * 两条手势项注入前会**唤醒屏幕**（grim 拿不到帧 = 窗口/像素判据全部作废，#464）。
#   * route ①（TEST_LISGD=1）会多起一只**测试用** lisgd（+ 它的 supervisor），占用注入建立的那个
#     evdev 节点 ≈ attach + 1 s；回调 = 部署那份 elden-swipe-back-*（触觉一次 + KEY_BACK 一次）⇒
#     和真人侧滑一样会关掉**当前聚焦窗**（本脚本只保证聚焦的是自己的靶子，仍请先确认设备无人在用）。
#     收尾无条件（正常路径 kill+复核，异常路径 trap，再兜一层 timeout 硬 TTL）；部署实例不动。
#
# 纪律：
#   * 一切设备访问经 $DEVICE_CTL（device/scripts/device-ctl）：wait-ssh / ssh / windows / grab / unlock /
#     lock-state。**本脚本无一处裸 ssh**，也不改 device-ctl。
#   * 设备写文件只用 `device-ctl put`（#800：`ssh 'cat > f'` 会静默写 0 字节）。
#   * 收尾只清**自己起的东西**（按设备 /tmp/elden-gaf-<id>/pid 记的 pid），绝不 pkill -f 模式串。
#   * 判据是**效果**（窗口没了 / 全屏掉了 / 包真没了），不是「事件发出去了」（AGENT-OPS §3）。
#
# 环境覆盖（验收用的接缝；正常跑不需要设）：
#   DEVICE_CTL=<path>            被调的 device-ctl（默认 device/scripts/device-ctl；自检时指桩）
#   APK_INSTALL_TOOL=<path>      apk 工具（默认 device/scripts/tools/apk-install/apk_install.py）
#   GESTURE_APK_FLOWS_OUT=<dir>  日志根（默认 device/out/gesture-apk-flows）
#   GESTURE_APK_FLOWS_APK=<path> apk 项要装的小包（= --apk）
#   GESTURE_APK_FLOWS_DEFAULT_APK / _FALLBACK_APK   默认小包的两个落点
#   GESTURE_APK_FLOWS_TARGET=foot|mpv               手势项的靶子类型
#   GESTURE_APK_FLOWS_GEOM=1904x3040                注入分辨率（面板 native，与 transform 无关）
#   GESTURE_APK_FLOWS_EDGE_X=8 _EDGE_Y=1520 _SWIPE_IN=400 _ATTACH_MS=6000 _SETTLE=2
#   GESTURE_APK_FLOWS_BACK_LOG=/var/log/lisgd-edge-swipe.log
#   GESTURE_APK_FLOWS_FRAME_MIN_BYTES=20000         「合成器出帧」字节门（同 device-regression 第 5 项）
#   GESTURE_APK_FLOWS_TEST_LISGD=1                  route ① 开关：两条手势项起测试用 lisgd（默认 0 ⇒ SKIP）、
#                                                   back-swipe-config 真跑（默认 0 ⇒ SKIP）
#   GESTURE_APK_FLOWS_LISGD_TEST_SRC / _DEV         route ① 的设备侧 helper（本仓 phosh/ux/scripts/lisgd-test-swipe.sh）
#   GESTURE_APK_FLOWS_LISGD_TEST_STEPS=20 _LISGD_TEST_TIMEOUT=120
#   GESTURE_APK_FLOWS_LISGD_PROBE_SRC / _LISGD_PROBE_DEV   设备侧探针脚本（本仓 phosh/ux/scripts/lisgd-swipe-config-probe.sh）
#   GESTURE_APK_FLOWS_LISGD_ATTACH_MS=5000 _LISGD_STEPS=20 _LISGD_TIMEOUT=180 _LISGD_EDGE_BIN
#   GESTURE_APK_FLOWS_MPV_BIN / _MPV_ARGS / _MPV_WAIT_WINDOWS / _MPV_MEDIA
#   GESTURE_APK_FLOWS_FS_IPC_SRC / _FS_IPC_DEV / _FS_IPC_TIMEOUT
#                                 T36b 的 IPC 取值口（设备侧 python3 客户端 + 目标 socket 超时）
#   GESTURE_APK_FLOWS_FOOT_CMD / _LAUNCH_SETTLE / _SSH_WAIT / _PM_TIMEOUT / _APK_MAX_BYTES
#   SSH_TARGET=root@192.168.7.1                     apk 工具的 --ssh 目标
set -uo pipefail
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
DC=${DEVICE_CTL:-$ROOT/device/scripts/device-ctl}
APK_TOOL=${APK_INSTALL_TOOL:-$ROOT/device/scripts/tools/apk-install/apk_install.py}
RUNROOT=${GESTURE_APK_FLOWS_OUT:-$ROOT/device/out/gesture-apk-flows}
FLOWS="back-swipe-osk back-swipe-fullscreen back-swipe-config apk-roundtrip"

# --- 判据常数（含义见报告 §判据）---
GEOM=${GESTURE_APK_FLOWS_GEOM:-1904x3040}
NVTC_NAME=${GESTURE_APK_FLOWS_TOUCH_NAME:-NVTCapacitiveTouchScreen}
EDGE_X=${GESTURE_APK_FLOWS_EDGE_X:-8}
EDGE_Y=${GESTURE_APK_FLOWS_EDGE_Y:-1520}
SWIPE_IN=${GESTURE_APK_FLOWS_SWIPE_IN:-400}
ATTACH_MS=${GESTURE_APK_FLOWS_ATTACH_MS:-6000}
SETTLE=${GESTURE_APK_FLOWS_SETTLE:-2}
LAUNCH_SETTLE=${GESTURE_APK_FLOWS_LAUNCH_SETTLE:-3}
FRAME_MIN_BYTES=${GESTURE_APK_FLOWS_FRAME_MIN_BYTES:-20000}
BACK_LOG=${GESTURE_APK_FLOWS_BACK_LOG:-/var/log/lisgd-edge-swipe.log}
TARGET_KIND=${GESTURE_APK_FLOWS_TARGET:-foot}
MPV_BIN=${GESTURE_APK_FLOWS_MPV_BIN:-/usr/local/bin/uinput-mpv}
MPV_ARGS=${GESTURE_APK_FLOWS_MPV_ARGS:-}
MPV_WAIT_WINDOWS=${GESTURE_APK_FLOWS_MPV_WAIT_WINDOWS:-10}
# --- T36b 的全屏事实通道（靶子自己的 mpv JSON IPC）---
FS_IPC_SRC=${GESTURE_APK_FLOWS_FS_IPC_SRC:-$ROOT/phosh/ux/scripts/gesture-apk-flows-fs-ipc.py}
FS_IPC_DEV=${GESTURE_APK_FLOWS_FS_IPC_DEV:-/tmp/elden-gaf-fs-ipc.py}
FS_IPC_TIMEOUT=${GESTURE_APK_FLOWS_FS_IPC_TIMEOUT:-8}
FS_IPC_DEPLOYED=0
# FS_IPC_STATE：ok | noipc | timeout | badreply | error（read only by fs_query）
FS_IPC_STATE=""
FS_QUERY_NOTE=""
# --- back-swipe-config（配置/映射层；默认不动，显式开才跑）---
# TEST_LISGD 同时是两条手势项的 route ① 开关（同一语义：允许另起一只**测试用** lisgd）
TEST_LISGD=${GESTURE_APK_FLOWS_TEST_LISGD:-0}
LISGD_PROBE_SRC=${GESTURE_APK_FLOWS_LISGD_PROBE_SRC:-$ROOT/phosh/ux/scripts/lisgd-swipe-config-probe.sh}
LISGD_PROBE_DEV=${GESTURE_APK_FLOWS_LISGD_PROBE_DEV:-/tmp/elden-gaf-probe.sh}
LISGD_ATTACH_MS=${GESTURE_APK_FLOWS_LISGD_ATTACH_MS:-5000}
LISGD_STEPS=${GESTURE_APK_FLOWS_LISGD_STEPS:-20}
LISGD_TIMEOUT=${GESTURE_APK_FLOWS_LISGD_TIMEOUT:-180}
LISGD_EDGE_BIN=${GESTURE_APK_FLOWS_LISGD_EDGE_BIN:-/usr/local/bin/lisgd-edge-swipe}
# --- route ①（两条手势项的「另起一只测试 lisgd」）---
LISGD_TEST_SRC=${GESTURE_APK_FLOWS_LISGD_TEST_SRC:-$ROOT/phosh/ux/scripts/lisgd-test-swipe.sh}
LISGD_TEST_DEV=${GESTURE_APK_FLOWS_LISGD_TEST_DEV:-/tmp/elden-gaf-test-lisgd.sh}
LISGD_TEST_STEPS=${GESTURE_APK_FLOWS_LISGD_TEST_STEPS:-20}
LISGD_TEST_TIMEOUT=${GESTURE_APK_FLOWS_LISGD_TEST_TIMEOUT:-120}
# ROUTE1 = 本次这条手势是不是 route ①（在 gesture_preflight 里定，两条流程共用）
ROUTE1=0
# 一次滑动的回执/证据（swipe_left_edge 写，流程读）：SWIPE_NOTE = 给 detail 的一行证据；
# SWIPE_TLISGD_BROKEN=1 = 测试 lisgd 没起来或进程组没收干净 ⇒ 窗口在/不在都不作结论（判红并点名）
SWIPE_NOTE=""
SWIPE_TLISGD_BROKEN=0
FOOT_CMD=${GESTURE_APK_FLOWS_FOOT_CMD:-foot}
SSH_WAIT=${GESTURE_APK_FLOWS_SSH_WAIT:-20}
PM_TIMEOUT=${GESTURE_APK_FLOWS_PM_TIMEOUT:-60}
LOCK_WAIT=${LOCK_WAIT:-1800}
DEV_UID=${DEV_UID:-1001}
RUN_DIR=${RUN_DIR:-/run/user/$DEV_UID}
AS_USER="setpriv --reuid=$DEV_UID --regid=$DEV_UID --init-groups env HOME=$RUN_DIR XDG_RUNTIME_DIR=$RUN_DIR WAYLAND_DISPLAY=${WAYLAND_DISP:-wayland-0}"
# 自建临时目录前缀 = 「自己东西」的归属标记；收尾只按它清
GAF_TAG=elden-gaf
# 默认小包的两个落点：/tmp 下的是「随手造的小包」，device/out/apk 下的是仓内产物目录
DEFAULT_APK=${GESTURE_APK_FLOWS_DEFAULT_APK:-/tmp/apk-roundtrip/tiny.apk}
FALLBACK_APK=${GESTURE_APK_FLOWS_FALLBACK_APK:-$ROOT/device/out/apk/roundtrip-tiny.apk}
# 尺寸上限 8 MiB：工单明确「不要用 1.34 GB 那个」；超上限 ⇒ FAIL（真要装得显式 --force）
APK_MAX_BYTES=${GESTURE_APK_FLOWS_APK_MAX_BYTES:-8388608}
# apk 工具的 --ssh 目标：cell 的 adb 与 droidloomctl 只在平板本机可达 ⇒ 必须经 ssh
SSH_TARGET=${SSH_TARGET:-${TAB:-root@192.168.7.1}}
# 2026-12-01 修：原来这里把 user@ 前缀剥掉了（`${SSH_TARGET#*@}`），而 apk_install.py 的 --ssh
# 是**直接给 ssh 用**的 ⇒ 变成 ssh 192.168.7.1（默认用户 xuqianhui）⇒ Permission denied。
# 保留下发原样（root@host），要换用户就设 SSH_TARGET。
# 全屏靶子的媒体文件（可选：自建 uinput-mpv 的职责只是「一个全屏 toplevel」）
MPV_MEDIA=${GESTURE_APK_FLOWS_MPV_MEDIA:-}


DRY=1
SELFTEST_MODE=0
LIST_ONLY=0
JSON=0
FORCE=0
RESTORE=0
KEEP_APK=0
MAKE_APK=0
APK_PATH=${GESTURE_APK_FLOWS_APK:-}
FLOW=""


# --------------------------------------------------------------------------- 造最小 apk（纯本地）
# 为什么自带造包器：roundtrip 的判据需要一**个能装**的最小包，而现成的三个包
# （182 MB xhs、32 MB+64 MB+1.34 GB limbus）都不是「小包」。
# 夹具用 apk_install.py 自己的 AXML 写入器 ⇒ 与它的 plan/install 解析路径同源（不自造第二套格式）。
make_apk() {
	# 造一个**真能装**的最小 apk（2026-12-01 更正：旧实现在 Python 里手搓 AXML + 假 classes.dex，
	# droidloom cell 直接拒 —— `INSTALL_PARSE_FAILED_UNEXPECTED_EXCEPTION: Corrupt XML binary file`）。
	# 现在走 aapt2 + apksigner（android SDK build-tools；路径可用 APK_TOOLCHAIN_DIR 覆盖）。
	local out=${1:-$DEFAULT_APK} bt jar ks d
	bt=${APK_TOOLCHAIN_DIR:-$HOME/android-dev/sdk/build-tools/36.0.0}
	jar=${APK_PLATFORM_JAR:-$HOME/android-dev/sdk/platforms/android-36/android.jar}
	ks=${APK_DEBUG_KEYSTORE:-$HOME/.android/debug.keystore}
	[ -x "$bt/aapt2" ] || { echo "gesture-apk-flows: 缺 aapt2（$bt/aapt2）；装 android build-tools 或设 APK_TOOLCHAIN_DIR" >&2; return 3; }
	[ -f "$jar" ] || { echo "gesture-apk-flows: 缺 android.jar（$jar）；设 APK_PLATFORM_JAR" >&2; return 3; }
	[ -f "$ks" ] || { echo "gesture-apk-flows: 缺 debug keystore（$ks）；设 APK_DEBUG_KEYSTORE" >&2; return 3; }
	d=$(mktemp -d /tmp/elden-make-apk.XXXXXX) || return 1
	mkdir -p "$(dirname "$out")"
	cat >"$d/AndroidManifest.xml" <<'MANIFEST'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.elden.roundtrip" android:versionCode="1" android:versionName="1.0">
    <uses-sdk android:minSdkVersion="30" android:targetSdkVersion="34"/>
    <application android:label="Elden Roundtrip" android:hasCode="false"/>
</manifest>
MANIFEST
	"$bt/aapt2" link -o "$d/unsigned.apk" --manifest "$d/AndroidManifest.xml" -I "$jar" >"$d/link.log" 2>&1 || {
		echo "gesture-apk-flows: aapt2 link 失败（日志 $d/link.log）" >&2; return 1; }
	"$bt/apksigner" sign --ks "$ks" --ks-pass pass:android --key-pass pass:android \
		--out "$out" "$d/unsigned.apk" >"$d/sign.log" 2>&1 || {
		echo "gesture-apk-flows: apksigner 失败（日志 $d/sign.log）" >&2; return 1; }
	rm -rf "$d"
	printf 'made %s (%d B) package=com.elden.roundtrip\n' "$out" "$(wc -c <"$out")"
}

usage() { sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'; }
# flow_fn <连字符流程名> → 实现函数名（bash 函数名不能带 `-`，CLI 名保持连字符口径）
flow_fn() { printf 'cmd_%s' "${1//-/_}"; }
die_usage() {
	echo "gesture-apk-flows: $*" >&2
	echo "用法：phosh/ux/scripts/gesture-apk-flows.sh [--dry-run|--go] <back-swipe-osk|back-swipe-fullscreen|back-swipe-config|apk-roundtrip|all> [--apk PATH] [--make-apk] [--keep-apk] [--force] [--restore] [--selftest|--dry-run|--list|--json]" >&2
	exit 2
}

# 逐位扫描而不是 `for a in "$@"`：`--apk` 这类**需要下一个参数作值**的开关，
# 在 for 循环里无法绑定（下一项会被当成裸位置参数 ⇒ “--apk 需要一个路径”假错）。
while [ "$#" -gt 0 ]; do
	a=$1
	shift
	case "$a" in
	--go) DRY=0 ;;
	--dry-run) DRY=1 ;;
	--selftest) SELFTEST_MODE=1 ;;
	--list) LIST_ONLY=1 ;;
	--json) JSON=1 ;;
	--force) FORCE=1 ;;
	--restore) RESTORE=1 ;;
	--keep-apk) KEEP_APK=1 ;;
	--make-apk) MAKE_APK=1 ;;
	--apk)
		[ $# -ge 1 ] || die_usage "--apk 需要一个路径"
		APK_PATH=$1
		shift ;;
	--apk=*) APK_PATH=${a#--apk=} ;;
	--target) # 手势靶子类型（foot|mpv），自检与换靶子件时用
		[ $# -ge 1 ] || die_usage "--target 需要一个值（foot|mpv）"
		TARGET_KIND=$1
		shift ;;
	--id) # 固定靶子 id（只自检用；生产不传 ⇒ 每次唯一）
		[ $# -ge 1 ] || die_usage "--id 需要一个值"
		GESTURE_APK_FLOWS_TARGET_ID=$1
		shift ;;
	-h | --help) usage; exit 0 ;;
	back-swipe-osk | back-swipe-fullscreen | back-swipe-config | apk-roundtrip | all)
		[ -z "$FLOW" ] || die_usage "只接受一个流程名（已有 '$FLOW'，又来 '$a'）"
		FLOW=$a ;;
	-*) die_usage "未知选项 '$a'（--help）" ;;
	*)
		# 裸位置参数 = 小包路径（支持 `--make-apk PATH` 简写）；流程名必须写全（见上一分支）
		APK_PATH=$a ;;
	esac
done

if [ "$SELFTEST_MODE" = 1 ]; then
	exec bash "${GESTURE_APK_FLOWS_SELFTEST:-$ROOT/phosh/ux/scripts/gesture-apk-flows-selftest.sh}"
fi
if [ "$LIST_ONLY" = 1 ]; then
	printf '%s\n' $FLOWS
	exit 0
fi
# --make-apk 可以单独跑（不选流程）：造包是纯本地动作，不碰设备
if [ "$MAKE_APK" = 1 ] && [ -z "$FLOW" ]; then
	make_apk "${APK_PATH:-$DEFAULT_APK}"
	exit $?
fi
[ -n "$FLOW" ] || die_usage "缺流程名（$FLOWS / all）"
if [ "$FLOW" = all ]; then
	read -ra SEL <<<"$FLOWS"
else
	SEL=("$FLOW")
fi

TS=$(date +%Y%m%d-%H%M%S)
LOGDIR=$RUNROOT/$TS
LOG=/dev/null
NPASS=0
NFAIL=0
NSKIP=0
NAMES=()
STS=()
DETS=()
OWNED=()

diag() { printf '%s\n' "$*" >>"$LOG"; }
record() { # record <name> <status> <detail>
	NAMES+=("$1")
	STS+=("$2")
	DETS+=("$3")
	case "$2" in
	PASS) NPASS=$((NPASS + 1)) ;;
	FAIL) NFAIL=$((NFAIL + 1)) ;;
	SKIP) NSKIP=$((NSKIP + 1)) ;;
	esac
	[ "$JSON" = 1 ] || printf '[%s] %-22s %s\n' "$2" "$1" "$3"
}
json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\000-\037'; }
print_json() { # print_json <rc>
	local i sep=""
	printf '{"device":"TB322FC/elden","rc":%s,"ok":%s,"logdir":"%s","summary":{"pass":%d,"fail":%d,"skip":%d},"checks":[' \
		"$1" "$([ "$1" = 0 ] && echo true || echo false)" "$(json_escape "$LOGDIR")" \
		"$NPASS" "$NFAIL" "$NSKIP"
	for i in "${!NAMES[@]}"; do
		printf '%s{"name":"%s","status":"%s","detail":"%s"}' "$sep" \
			"$(json_escape "${NAMES[$i]}")" "${STS[$i]}" "$(json_escape "${DETS[$i]}")"
		sep=","
	done
	printf ']}\n'
}

# --------------------------------------------------------------------------- 设备侧统一口
# 全部经 device-ctl：设备锁、timeout、cmd.log 都在它那里；本脚本不写裸 ssh。
#
# ⚠ stdout = **值**（窗口列表 / 进程计数 / "(N bytes)"），stderr = 诊断，**不能合并**：
# device-ctl 取到锁后往 stderr 打一行 `[lock] acquired（1 pid=<pid>）`；旧实现 `2>&1` 把它并进
# stdout ⇒ 所有「取数字」的解析都吃进 pid（2026-12-02 实测 `ps -eo comm | grep -cx mpv` 被
# 读成 141059480）。现在 stderr 单独落 $DCTL_ERR（--go 时 = $LOGDIR/device-ctl.stderr），
# 失败分支用 dctl_err 取回原因，数值字段不再被污染。
DCTL_ERR=${GESTURE_APK_FLOWS_DCTL_ERR:-/dev/null}
dctl() { "$DC" "$@" 2>>"$DCTL_ERR"; }
dsh() { dctl ssh "$1"; }
# dctl_err [n] —— 最近 n 行 device-ctl 诊断（失败分支附带用；读不到 = 空）
dctl_err() {
	local n=${1:-3}
	[ -r "$DCTL_ERR" ] || return 0
	tail -n "$n" "$DCTL_ERR" 2>/dev/null | sed -e '/^[[:space:]]*$/d' | tr '\n' ' '
}

# --------------------------------------------------------------------------- 判据函数（纯函数）
# 这些是**全部判据所在**：自检直接喂夹具给它们，变异测试改坏它们 ⇒ 必须变红。

# windows_has <窗口列表文本> <唯一 id> → 0 命中 / 1 未命中
# 口径：wlrctl toplevel list 每行 `app_id: 标题`；靶子把唯一 id 写进**标题**。
# 空列表一律判未命中（0 个 toplevel 不能证明任何东西在 —— 同 device-ctl assert-window）。
windows_has() {
	local list=${1:-} id=${2:-}
	[ -n "$id" ] || return 1
	[ -n "$list" ] || return 1
	printf '%s\n' "$list" | grep -qF -- "$id"
}

# fullscreen_state <全屏事实文本> <id> → yes|no|absent
# 事实来源有三种形状，本函数**形状自适应**（都不靠「行内重现 id」来证明这行说的是我的靶子）：
#   ⓪ mpv JSON IPC 应答（**主来源**）= 靶子对 `{"command":["get_property","fullscreen"]}` 的
#      一行应答。**只认布尔 data**：
#        {"data":true,"error":"success"}  ⇒ yes
#        {"data":false,"error":"success"} ⇒ no
#      error≠success / data 非布尔 / 没 data / 不是 JSON ⇒ absent（判据失效，绝不猜）。
#   ① `(states…)` 行 = `wlrctl toplevel list` 的 `app_id: 标题 (states…)`（本机 wlrctl v0.2.2
#      **唯一可用**的全屏面，见 phosh/archive/20261219-reports-old/gesture-apk-flows-wlrctl-probe-20261201.md §2）：
#      只认**自己 id 那一行**的最后一对括号 ⇒ 别的窗口的 `(fullscreen)`、
#      标题/文件名里的 `fullscreen`（`mpv: fullscreen-test.mp4 (activated)`）都不算。
#   ② 裸状态行 = `wlrctl toplevel app_id <id> fullscreen` 的答案（上游 v0.3 才有该选择器；
#      v0.2.2 上它回 `Unknown toplevel action`，本函数把它当形状 ② 读会得 no ⇒
#      调用方一律用「基线非 yes ⇒ SKIP」而不是当「没全屏」判 PASS）。
# 三形状都读不出 = absent = 判据失效（调用方按 SKIP 处理）。
fullscreen_state() {
	local fs=${1:-} id=${2:-} line states ipc compact
	[ -n "$id" ] || { echo absent; return; }
	fs=$(printf '%s\n' "$fs" | sed -e 's/\r$//' | sed -e '/^[[:space:]]*$/d')
	[ -n "$fs" ] || { echo absent; return; }
	# 形状 ⓪：IPC JSON。只取最后一行 JSON（同一次输入里可能夹着 wlrctl 旁证行）。
	ipc=$(printf '%s\n' "$fs" | grep -E '^[[:space:]]*\{.*\}[[:space:]]*$' | tail -1)
	if [ -n "$ipc" ]; then
		compact=$(printf '%s' "$ipc" | tr -d ' \t\r')
		case "$compact" in
		*'"error":"success"'*)
			if printf '%s' "$compact" | grep -qE '"data":true([,}])'; then
				echo yes
				return
			fi
			if printf '%s' "$compact" | grep -qE '"data":false([,}])'; then
				echo no
				return
			fi
			;;
		esac
		echo absent
		return
	fi
	if [ "$(printf '%s\n' "$fs" | tr -dc '()' | wc -c)" = 0 ]; then
		# 逐词都必须是**已知状态词**才当形状 ① 读；否则（wlrctl 的报错文本
		# `Unknown toplevel action: 'app_id'`、`Assertion \`state.display\' failed` 等）
		# 一律 absent = 判据失效 ⇒ 调用方 SKIP。少了这道门，任何无括号文本里
		# 出现 fullscreen 一词都会被当成「已全屏」而假判 PASS。
		local bad=0 tok
		while IFS= read -r tok; do
			[ -n "$tok" ] || continue
			case "$(printf '%s' "$tok" | tr 'A-Z' 'a-z')" in
			fullscreen | not-fullscreen | activated | floating | minimized | maximized | removed) ;;
			*) bad=1; break ;;
			esac
		done <<-ROWS
		$(printf '%s\n' "$fs" | tr ' ,' '\n\n')
		ROWS
		[ "$bad" = 0 ] || { echo absent; return; }
		if printf '%s\n' "$fs" | tr ' ,' '\n\n' | sed -e '/^$/d' | grep -qxiF -- fullscreen; then
			echo yes
		else
			echo no
		fi
		return
	fi
	line=$(printf '%s\n' "$fs" | grep -F -- "$id" | grep -F -- '(' | head -1)
	[ -n "$line" ] || { echo absent; return; }
	states=$(printf '%s\n' "$line" | sed -ne 's/.*(\([^()]*\))[^()]*$/\1/p' |
		tr , '\n' | sed -e 's/[[:space:]]//g' | sed -e '/^$/d')
	if printf '%s\n' "$states" | grep -qxiF -- fullscreen; then
		echo yes
	else
		echo no
	fi
}

# fs_ipc_absent_reason <FS_IPC_STATE> <note> → 一行「为什么全屏态读不出」；空串 = 不是 IPC 层的问题
# 单独成纯函数：SKIP 理由必须能逐字点名（靶子不支持 mpv IPC / 无应答 / 应答不是布尔 data），
# 否则「读不出」会被含混成「没全屏」——那正是 T36b 要防的假判。
fs_ipc_absent_reason() {
	case "${1:-}" in
	noipc) printf '靶子不支持 mpv IPC（socket 连不上：%s）⇒ 读不出全屏事实' "${2:-}" ;;
	timeout) printf '靶子 mpv IPC 无应答（超时：%s）⇒ 读不出全屏事实' "${2:-}" ;;
	badreply) printf '靶子 mpv IPC 应答不是布尔 data（%s）⇒ 读不出全屏事实' "${2:-}" ;;
	error) printf '靶子 mpv IPC 查询失败（%s）⇒ 读不出全屏事实' "${2:-}" ;;
	*) printf '' ;;
	esac
}

# target_ipc_sock <id> —— 靶子的 mpv JSON IPC socket（设备侧，与 target_dir 同一个归属约定）
target_ipc_sock() { printf '%s/ipc.sock' "$(target_dir "$1")"; }

# fs_ipc_deploy —— 把设备侧 IPC 客户端（phosh/ux/scripts/gesture-apk-flows-fs-ipc.py）上机（每次跑一次）
# 为什么客户端要跑在设备上：socket 在平板上（/tmp/elden-gaf-<id>/ipc.sock），宿主只能经
# device-ctl ssh 过去执行；平板上没有 socat/nc（2026-12-03 实测），但有 python3。
# 宿主侧只解析它原样回的那一行 JSON（见 fullscreen_state 形状 ⓪）。
fs_ipc_deploy() {
	[ "$FS_IPC_DEPLOYED" = 1 ] && return 0
	[ -f "$FS_IPC_SRC" ] || { FS_QUERY_NOTE="宿主机缺 IPC 客户端 $FS_IPC_SRC"; return 3; }
	local out
	out=$(dctl put "$FS_IPC_SRC" "$FS_IPC_DEV" --mode 755) || {
		FS_QUERY_NOTE="IPC 客户端上机失败：$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-120) $(dctl_err)"
		return 3
	}
	diag "fs-ipc put: $out"
	FS_IPC_DEPLOYED=1
	return 0
}

# fs_ipc_state_file —— fs_query 的状态落盘处（`fs_query` 总在 $(…) 子 shell 里跑，
# 变量回不到父 shell；状态/原因必须经这个文件传，不能靠全局变量）。
fs_ipc_state_file() { printf '%s/fs-ipc-state.txt' "$LOGDIR"; }

# fs_ipc_state_load —— 把最近一次 fs_query 的 FS_IPC_STATE / FS_QUERY_NOTE 读回父 shell。
fs_ipc_state_load() {
	local sf st note
	sf=$(fs_ipc_state_file)
	FS_IPC_STATE=""
	FS_QUERY_NOTE=""
	[ -f "$sf" ] || return 1
	IFS=$'\t' read -r st note <"$sf" || true
	FS_IPC_STATE=${st:-}
	FS_QUERY_NOTE=${note:-}
}

# fs_query <id> → 靶子 mpv JSON IPC 的**原样应答行**（stdout）；状态写 fs_ipc_state_file()。
# 失败绝不编造 data=false：rc=4（连不上）⇒ noipc、rc=3（超时）⇒ timeout、应答无布尔 data ⇒ badreply。
# 调用方一律用 fullscreen_state 把这一行读成 yes/no/absent，absent 时按 SKIP/FAIL 并点名原因。
fs_query() {
	local id=${1:-} sock out rc compact sf
	FS_IPC_STATE=error
	FS_QUERY_NOTE=""
	sf=$(fs_ipc_state_file)
	[ -n "$id" ] || { FS_QUERY_NOTE="空 id"; printf 'error\t%s\n' "$FS_QUERY_NOTE" >"$sf"; return 2; }
	sock=$(target_ipc_sock "$id")
	if ! fs_ipc_deploy; then
		printf 'error\t%s\n' "$FS_QUERY_NOTE" >"$sf"
		return 3
	fi
	out=$(dsh "timeout $((FS_IPC_TIMEOUT + 4)) python3 $FS_IPC_DEV $sock $FS_IPC_TIMEOUT 2>/dev/null")
	rc=$?
	out=$(printf '%s\n' "$out" | sed -e 's/\r$//' | sed -e '/^[[:space:]]*$/d' | tail -1)
	case "$rc" in
	0)
		compact=$(printf '%s' "$out" | tr -d ' \t\r')
		case "$compact" in
		*'"error":"success"'*)
			case "$compact" in
			*'"data":true'* | *'"data":false'*) FS_IPC_STATE=ok ;;
			*) FS_IPC_STATE=badreply ;;
			esac
			;;
		*) FS_IPC_STATE=badreply ;;
		esac
		;;
	3) FS_IPC_STATE=timeout ;;
	4) FS_IPC_STATE=noipc ;;
	*) FS_IPC_STATE=error ;;
	esac
	if [ "$FS_IPC_STATE" != ok ]; then
		FS_QUERY_NOTE="socket=$sock rc=$rc 应答=${out:-<空>}"
		diag "fs_query 失败：state=$FS_IPC_STATE $FS_QUERY_NOTE"
	fi
	printf '%s\t%s\n' "$FS_IPC_STATE" "$FS_QUERY_NOTE" >"$sf"
	printf '%s' "$out"
}

# pkgs_has <pm list packages 输出> <pkg> → 0 命中 / 1 未命中（整行 `package:<pkg>` 精确比对）
# 为什么不用 grep -F 子串：装了 com.foo 会让「判 com.foo.bar 在不在」这类断言假绿。
pkgs_has() {
	local pkgs=${1:-} pkg=${2:-}
	[ -n "$pkg" ] || return 1
	[ -n "$pkgs" ] || return 1
	printf '%s\n' "$pkgs" | sed -e 's/\r$//' -e 's/^[[:space:]]*//' | grep -qxF -- "package:$pkg"
}

# pkg_count <pm list packages 输出> → 包数（只数 `package:` 行；adb 的警告/空行不计）
pkg_count() {
	printf '%s\n' "${1:-}" | sed -e 's/\r$//' | grep -c '^package:' || true
}

# residue_ok <pkg> <三方包输出> <data 目录列表> <pre 包数> <post 包数> → 0 残留 0 / 1 有残留
# 三条都要成立：三方列表查无 + /data/data 下无同名目录 + 总包数回到装之前
# （数量法与 `pm list packages` 是否带 -3 无关 ⇒ 不会因某包被归类成 system 而误判）。
residue_ok() {
	local pkg=${1:-} third=${2:-} data=${3:-} pre=${4:-} post=${5:-}
	[ -n "$pkg" ] || return 1
	pkgs_has "$third" "$pkg" && return 1
	printf '%s\n' "$data" | sed -e 's/\r$//' -e 's#/data/data/##' | grep -qxF -- "$pkg" && return 1
	[ "$pre" = "$post" ] || return 1
	return 0
}

# --------------------------------------------------------------------------- 手势几何（离线可判）
# uinput-touch 的坐标 = **面板 native**（1904x3040，恒竖）：它把 0..65535 线性映射到 VS_W×VS_H，
# 而 lisgd 读 evdev 原始值用的也是面板 native（kernel/sensors/archive/20261219-reports-old/edge-swipe-orientation-20261130.md §2）
# ⇒ 物理左缘恒为 x≈0，与 phoc 的 transform 无关；「视觉左缘」在哪由 transform 决定（下表）。
# edge_geom <transform 0|90|180|270> → "x1 y1 x2 y2"（物理左缘向内滑 = x 增大方向）
# 2026-12-01 修正：旧版恒发「物理左缘」的滑动手势，与本机 transform=90 不匹配（实测靶子窗口不关）。
# 现在按 visual_left_edge() 选物理边，再沿该边的**向内法向**滑：
#   L: (E,cy)→(E+IN,cy)   R: (W-E,cy)→(W-E-IN,cy)   T: (cx,E)→(cx,E+IN)   B: (cx,H-E)→(cx,H-E-IN)
edge_geom() {
	local tr=${1:-90} edge w h cx cy e in
	case "$tr" in
	0 | 90 | 180 | 270) ;;
	*) return 1 ;;
	esac
	edge=$(visual_left_edge "$tr") || return 1
	w=${GEOM%x*}
	h=${GEOM#*x}
	cx=$((w / 2))
	cy=$((h / 2))
	e=$EDGE_X
	in=$SWIPE_IN
	case "$edge" in
	L) printf '%s %s %s %s\n' "$e" "$cy" $((e + in)) "$cy" ;;
	R) printf '%s %s %s %s\n' $((w - e)) "$cy" $((w - e - in)) "$cy" ;;
	T) printf '%s %s %s %s\n' "$cx" "$e" "$cx" $((e + in)) ;;
	B) printf '%s %s %s %s\n' "$cx" $((h - e)) "$cx" $((h - e - in)) ;;
	*) return 1 ;;
	esac
}
# visual_left_edge <transform> → 视觉左缘对应的**物理边**（L/T/R/B）
# 与 distro/packaging/elden-userland/files/usr/local/bin/lisgd-edge-swipe 的 rot_k()/dir_edge() 同一张表：
# k = normal 0 / 90→270 / 180→180 / 270→90；视觉左边方位角 270 ⇒ 物理边 = dir_edge((270+k)%360)。
# transform=90（本机横屏实测值）⇒ 物理 B，与工单里「transform=90 下视觉左缘内滑 ⇒ 物理 B+DU」一致。
visual_left_edge() {
	local tr=${1:-90} k
	case "$tr" in
	0) k=0 ;;
	90) k=270 ;;
	180) k=180 ;;
	270) k=90 ;;
	*) return 1 ;;
	esac
	case $(( (270 + k) % 360 )) in
	0) echo T ;;
	90) echo R ;;
	180) echo B ;;
	270) echo L ;;
	esac
}
# visual_right_edge <transform> → 视觉右缘对应的**物理边**（L/T/R/B）
# 同表（lisgd-edge-swipe §1）：视觉右边方位角 90 ⇒ 物理边 = dir_edge((90+k)%360)。
# 这条映射不进 T36 的手势表，但 back-swipe-config 的阴性对照要用它算「同一条物理边
# 会不会落到**另一侧**回调」（270 时设备那条边恰好是右缘）。
visual_right_edge() {
	local tr=${1:-90} k
	case "$tr" in
	0) k=0 ;;
	90) k=270 ;;
	180) k=180 ;;
	270) k=90 ;;
	*) return 1 ;;
	esac
	case $(((90 + k) % 360)) in
	0) echo T ;;
	90) echo R ;;
	180) echo B ;;
	270) echo L ;;
	esac
}
# scale_factor <scale 文本> → 整数倍（"3.000000" → 3）；解析不出 ⇒ rc=1
scale_factor() {
	local s=${1:-}
	printf '%s' "$s" | grep -Eq '^[0-9]+(\.[0-9]+)?$' || return 1
	printf '%s\n' "${s%%.*}"
}

# swipe_probe_verdict <wantL> <wantR> <gotL> <gotR> → 0 一致 / 1 不一致
# want ∈ {0,1}：「该侧回调必须不被/必须被调用」；got = 回调实际被调用的次数。
# 口径：want=0 要求 got **恰好 0**（多触发也是异常）；want=1 只要求 got ≥ 1
# （同一条滑动的度数可能落进相邻档，lisgd 按先命中者执行；我们不把「1 次」写死成抖动源）。
# 两个方向都漏掉 4 个参数的合法性检查就会把「读不到 PROBE 行」当 PASS ⇒ 空串一律 return 1。
swipe_probe_verdict() {
	local wl=${1:-} wr=${2:-} gl=${3:-} gr=${4:-} v
	for v in "$wl" "$wr" "$gl" "$gr"; do
		case "$v" in '' | *[!0-9]*) return 1 ;; esac
	done
	[ "$wl" -ge 1 ] && [ "$gl" -lt 1 ] && return 1
	[ "$wl" -eq 0 ] && [ "$gl" -ne 0 ] && return 1
	[ "$wr" -ge 1 ] && [ "$gr" -lt 1 ] && return 1
	[ "$wr" -eq 0 ] && [ "$gr" -ne 0 ] && return 1
	return 0
}

# test_lisgd_verdict <设备侧 TEST-LISGD 行> → 0 = 测试 lisgd 起来了**且**进程组收干净 / 1 = 不合格
# 两个字段都必须逐值等于 ok：
#   lisgd=ok    ⇒ 它真的把本次虚拟节点绑上了（日志里有手势表行）——没起来时「窗口没关」不能当成
#                  手势失败的结论（否那么任何 route ① 都变成自证）；
#   cleanup=ok  ⇒ 它已经彻底退出（设备上不留孤儿进程组，否则会占着已消失的 event 节点）。
# 行不存在 / 空串 / 字段缺失 一律 return 1（读不到 ≠ 合格）。
test_lisgd_verdict() {
	local line=${1:-} lisgd cleanup
	[ -n "$line" ] || return 1
	lisgd=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^lisgd=//p' | head -1)
	cleanup=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^cleanup=//p' | head -1)
	[ "$lisgd" = ok ] || return 1
	[ "$cleanup" = ok ] || return 1
	return 0
}

# swipe_config_plan <device_transform> <test_transform> → 每个 phase 一行 "x1 y1 x2 y2 wantL wantR"
#   ① 正控（总是有）：test transform 下「视觉左缘向内滑」⇒ L 回调必须触发、R 不触发
#   ② 阴性对照（仅当 test≠device 时的**同一条物理边**）：设备真机上那条边在这个 transform 下
#      必须不再触发 L。它是右缘时（270）反向回调必须触发 ⇒ wantR=1，判别力更强。
# 注：wantR=1 只由「边表」推出方向也一致，步长为「沿该边的向内法向」（edge_geom 就是这条）；
#     2026-12-01 上机实测 tr=270 正是 L=0/R=1（见 phosh/archive/20261219-reports-old/gesture-apk-flows-20261201.md §12）。
swipe_config_plan() {
	local dev_tr=$1 tst_tr=$2 base_edge tst_edge g wl wr
	base_edge=$(visual_left_edge "$dev_tr") || return 1
	tst_edge=$(visual_left_edge "$tst_tr") || return 1
	if [ "$base_edge" != "$tst_edge" ]; then
		wl=0
		wr=0
		[ "$(visual_right_edge "$tst_tr")" = "$base_edge" ] && wr=1
		g=$(edge_geom "$dev_tr") || return 1
		printf '%s %s %s\n' "$g" "$wl" "$wr"
	fi
	g=$(edge_geom "$tst_tr") || return 1
	printf '%s 1 0\n' "$g"
}

# --------------------------------------------------------------------------- 设备侧小工具（现读）
# read_display → "transform=<n> scale=<n.n> enabled=<yes|no>"（读不到 = 空）
read_display() {
	dsh "timeout 12 $AS_USER wlr-randr 2>/dev/null | awk '
/^DSI|^Output|^[A-Z][A-Za-z0-9_-]* / { out=1 }
/Enabled:/ { en = (\$2 == \"yes\") ? \"yes\" : \"no\" }
/Transform:/ { t = \$2 }
/Scale:/ { s = \$2 }
END { gsub(/[^0-9.]/, \"\", t); gsub(/[^0-9.]/, \"\", s); if (t != \"\") printf \"transform=%s scale=%s enabled=%s\\n\", t, s, en }'" | tail -1
}
# grab_frame <名字.png> → rc=0 = 拿到了 ≥FRAME_MIN_BYTES 的帧
# 副作用：device-ctl grab 在 grim 失败时会注入两次 mousemove 唤醒屏幕（亮屏 = 已声明的副作用）
grab_frame() {
	local name=$1 out bytes
	mkdir -p "$LOGDIR/frames"
	out=$(dctl grab "$LOGDIR/frames/$name") || {
		diag "grab: $out $(dctl_err)（再发一次唤醒移动后重试）"
		dsh "timeout 8 $AS_USER ydotool mousemove -- 6 6 >/dev/null 2>&1; sleep 1" >>"$LOG" 2>&1
		out=$(dctl grab "$LOGDIR/frames/$name") || {
			diag "grab: $out $(dctl_err)"
			return 1
		}
	}
	bytes=$(printf '%s\n' "$out" | sed -n 's/.*(\([0-9]*\) bytes).*/\1/p' | tail -1)
	diag "grab: $out"
	[ "${bytes:-0}" -ge "$FRAME_MIN_BYTES" ] || {
		diag "帧过小：${bytes:-0} B < $FRAME_MIN_BYTES B（只证出帧，不证桌面正常）"
		return 1
	}
	return 0
}

# --------------------------------------------------------------------------- 靶子（两条手势项）
# 靶子身份 = 窗口标题里的唯一串 gaf-<ts>-<pid>：用户的窗口（含正在放的 mpv）永远不可能匹配它
# ⇒ 靶子没起来 / 手势没生效一定判红，也绝不会误杀别人的窗。
# GESTURE_APK_FLOWS_TARGET_ID = 自检注入固定 id 用（生产不设 → 每次唯一，防误认/防误杀）。
target_id() { printf '%s' "${GESTURE_APK_FLOWS_TARGET_ID:-gaf-$TS-$$}"; }
target_dir() { printf '/tmp/%s-%s' "$GAF_TAG" "$1"; }
# target_launch <kind> <id> —— 起靶子（stdout = pid）；pid 记在设备 /tmp/elden-gaf-<id>/pid
#   foot：终端窗口，标题用 --title 钉成 id；设备无 foot ⇒ pre 断言 SKIP 并点名
#   mpv ：自建无 AV 的 mpv 构建变体（--force-window --idle --fullscreen），标题用 --title；
#         同时传 --input-ipc-server=<target_dir>/ipc.sock（mpv 同名参数）——T36b 的全屏事实通道。
#         不支持 IPC 的靶子（如 GTK 桩）不建 socket ⇒ fs_query 回 noipc ⇒ SKIP 并点名。
target_launch() {
	local kind=$1 id=$2 d
	d=$(target_dir "$id")
	case "$kind" in
	foot)
		# `cd /tmp`：ssh 会话的 cwd 是 /root，setpriv 成普通用户后 foot 的 shell 起不来
		# （实测 `failed to change working directory to /root: Permission denied`）
		dsh "timeout 20 $AS_USER sh -c 'cd /tmp || exit 3; mkdir -p $d || exit 3; setsid $FOOT_CMD --title=$id >$d/log 2>&1 & echo \$! > $d/pid; sleep 1; cat $d/pid 2>/dev/null'" ;;
	mpv)
		dsh "timeout 20 $AS_USER sh -c 'cd /tmp || exit 3; mkdir -p $d || exit 3; setsid $MPV_BIN --force-window --idle --fullscreen --input-ipc-server=$d/ipc.sock ${MPV_ARGS:+$MPV_ARGS} ${MPV_MEDIA:+$MPV_MEDIA} --title=$id >$d/log 2>&1 & echo \$! > $d/pid; sleep 1; cat $d/pid 2>/dev/null'" ;;
	*) return 2 ;;
	esac
}
# target_kill <id> —— 只杀自己起的 pid（+ 删自己的临时目录）。绝不按进程名/命令行匹配。
target_kill() {
	local id=$1 d
	d=$(target_dir "$id")
	dsh "p=\$(cat $d/pid 2>/dev/null); [ -n \"\$p\" ] && kill \"\$p\" 2>/dev/null; rm -rf $d; true" >>"$LOG" 2>&1 || true
}
# swipe_left_edge <transform> —— 物理左缘向内滑（hold-swipe：先等 attach 让 lisgd 认到新 evdev 节点）
#   ROUTE1=0（默认）：直推 hold-swipe。此时把部署实例看不到的这条滑动当「手势」，会被前置 ④b 拦住；
#                     真执行到这里只说明部署实例已能收到（口径不变）。
#   ROUTE1=1：交给设备侧 helper（$LISGD_TEST_SRC → $LISGD_TEST_DEV）——它先起注入、在 attach 窗口
#              内把一只**测试用** lisgd 绑到本次虚拟节点上（同一手势表 + 部署同一份
#              ELDEN_BACK_CMD_L/R），再滑、再无条件收掉。这条滑动真的会触发 KEY_BACK。
# 回执：SWIPE_NOTE（给 detail 的证据一行）；SWIPE_TLISGD_BROKEN=1 + return 4 = 测试 lisgd 没起来
# 或进程组没收干净 ⇒ 调用方判红并点名（窗口在/不在都不作结论）。
swipe_left_edge() {
	local tr=$1 g gg out line
	g=$(edge_geom "$tr") || return 2
	gg=${g// /:}	# 设备侧 helper 的几何参数是 x1:y1:x2:y2（同 lisgd-swipe-config-probe.sh 口径）
	SWIPE_NOTE=""
	SWIPE_TLISGD_BROKEN=0
	if [ "$ROUTE1" != 1 ]; then
		dsh "timeout 40 env VS_W=${GEOM%x*} VS_H=${GEOM#*x} /usr/local/bin/uinput-touch hold-swipe $g $ATTACH_MS 20"
		return
	fi
	# 与 swipe_config_run 同一个超时口径：device-ctl ssh 的 S_TIMEOUT（默认 10 s）必须包住整段
	out=$(S_TIMEOUT=$((LISGD_TEST_TIMEOUT + 20)) dsh "timeout -k 5 $LISGD_TEST_TIMEOUT sh $LISGD_TEST_DEV $tr $GEOM $ATTACH_MS $LISGD_TEST_STEPS $gg")
	printf '%s\n' "$out" >>"$LOG" 2>/dev/null
	line=$(printf '%s\n' "$out" | grep -m1 '^TEST-LISGD ')
	if test_lisgd_verdict "$line"; then
		SWIPE_NOTE="; route ①：$(printf '%s' "$line" | sed -e 's/^TEST-LISGD //')"
		diag "route ① 回执：$(printf '%s' "$line" | grep -o 'node=[^ ]* lisgd=[^ ]* cleanup=[^ ]*')"
		return 0
	fi
	SWIPE_TLISGD_BROKEN=1
	SWIPE_NOTE="; route ① 失效：${line:-<无 TEST-LISGD 行>}（看 $LOGDIR/main.log 与设备 /tmp/elden-gaf-test-lisgd/lisgd.log）"
	diag "route ① 失效：${line:-<无 TEST-LISGD 行>}；原始输出: $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-400)"
	return 4
}
# execute_lines → lisgd 日志的行数（读不到 = 空）；只当旁证，不进 PASS 条件
execute_lines() { dsh "timeout 10 wc -l < $BACK_LOG 2>/dev/null" | tr -dc '0-9'; }

# --------------------------------------------------------------------------- 手势项的公共前置
# gesture_preflight <flow-name> <id> —— 通过 return 0；不满足则 record SKIP 并 return 1
gesture_preflight() {
	local flow=$1 id=$2 procs osk st disp tr sc out
	# ① OSK 组件在跑（OSK 在 layer-shell 上，wlrctl 看不见 ⇒ 只能查进程；不证它已展开）
	if procs=$(dsh 'ps -eo comm'); then
		printf '%s\n' "$procs" >"$LOGDIR/session-procs.txt"
		osk=$(printf '%s\n' "$procs" | grep -Ec 'phosh-osk|stevia' || true)
		diag "osk-ish 进程数=${osk:-0}（OSK 在 layer-shell 上；这里只证组件在跑）"
		[ "${osk:-0}" -gt 0 ] || diag "警告：OSK 进程计数 0 ⇒ 本次是在无 OSK 的面上下结论"
	else
		record "$flow" SKIP "读不到进程列表（device-ctl ssh 失败）⇒ 前置无法判定"
		return 1
	fi
	# ② 解锁（在锁屏上注射手势等于白注入）
	st=$(dctl lock-state) || true
	diag "lock-state: $st"
	if printf '%s\n' "${st:-}" | grep -q 'state=yes'; then
		dctl unlock >>"$LOG" 2>&1 || {
			record "$flow" SKIP "锁屏且 unlock 失败 ⇒ 不盲注射手势"
			return 1
		}
	fi
	# ③ 出帧（否则窗口/像素判据全部作废，#464）
	if ! grab_frame pre.png; then
		record "$flow" SKIP "合成器出不了帧（熄屏/DPMS Off，#464）⇒ 已试过唤醒；先亮屏再跑"
		return 1
	fi
	# ④ 显示参数现读（注入几何与 lisgd 口径对得上才继续）
	disp=$(read_display)
	diag "display: ${disp:-<读不到>}"
	tr=$(printf '%s' "${disp:-}" | sed -n 's/.*transform=\([0-9]*\).*/\1/p')
	sc=$(scale_factor "$(printf '%s' "${disp:-}" | sed -n 's/.*scale=\([0-9.]*\).*/\1/p')" || true)
	[ -n "$tr" ] || tr=90
	diag "transform=$tr scale=${sc:-?} 视觉左缘 → 物理边 $(visual_left_edge "$tr" || echo '?')（表同 lisgd-edge-swipe）"
	# ④b 注入能否到达 lisgd：部署中的 lisgd-edge-swipe **按名字绑定物理触摸屏节点**
	# （`ELDEN_TOUCH_NAME=NVTCapacitiveTouchScreen` → /dev/input/eventN，启动时解析一次），
	# 而我们的手势是 `uinput-touch` 新建的**另一个** evdev 节点 ⇒ 部署实例永远看不到。
	# 2026-12-01/12-02 两次实测：靶子窗口在、手势命令 rc=0、lisgd 日志零触发行。
	#   * 默认（TEST_LISGD≠1）：SKIP，并点名开关（不把它写成「未 pop（FAIL）」那种误导性结论）；
	#   * TEST_LISGD=1（route ①）：把设备侧 helper 上机，后续 swipe_left_edge 会另起一只
	#     **测试用** lisgd 绑本次虚拟节点（同一手势表 + 部署同一份 ELDEN_BACK_CMD_L/R）。
	local ln
	# 日志里有 NUL（二进制）⇒ 必须 grep -a，否则只输出「匹配到二进制文件」
	ln=$(dsh "grep -a -m1 -o 'node=/dev/input/event[0-9]*' $BACK_LOG 2>/dev/null" 2>/dev/null | grep -o 'node=/dev/input/event[0-9]*' | tail -1)
	diag "lisgd 绑定节点：${ln:-<读不到>}"
	if [ -n "$ln" ]; then
		if [ "$TEST_LISGD" != 1 ]; then
			record "$flow" SKIP "注入打不到部署中的 lisgd：它按名字绑定物理触摸屏（$ln = $NVTC_NAME），而 uinput-touch 造的是新 evdev 节点 ⇒ 手势永远到不了它（2026-12-01/12-02 实测：窗口在、手势 rc=0、lisgd 日志零触发）。设 GESTURE_APK_FLOWS_TEST_LISGD=1 才跑 route ①（另起一只绑注入节点的**测试用** lisgd + 同一手势表/回调，跑完无条件收掉；部署实例不动）；否则保留人工真手指。"
			return 1
		fi
		if [ ! -f "$LISGD_TEST_SRC" ]; then
			record "$flow" SKIP "route ① 缺设备侧 helper $LISGD_TEST_SRC"
			return 1
		fi
		if [ "$(lisgd_ready)" != LISGD_READY ]; then
			record "$flow" SKIP "route ① 的设备侧就绪性不满足（需 lisgd + $LISGD_EDGE_BIN + uinput-touch，以及部署那份 elden-swipe-back-left/right）；缺则先部署 desktop shell"
			return 1
		fi
		out=$(dctl put "$LISGD_TEST_SRC" "$LISGD_TEST_DEV" --mode 755) || {
			record "$flow" SKIP "route ① 的设备侧 helper 上机失败：$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-120) $(dctl_err)"
			return 1
		}
		diag "put: $out"
		ROUTE1=1
		diag "route ①：注入前起一只测试 lisgd（sh $LISGD_TEST_DEV）绑本次注入节点，回调 = 部署那份 ELDEN_BACK_CMD_L/R；部署实例（$ln）不动"
	fi
	# ⑤ 起靶子（id 唯一；是否在窗口列表里由各自流程自己断言，好把「窗口没出现」写成 SKIP）
	out=$(target_launch "$TARGET_KIND" "$id") || {
		record "$flow" SKIP "靶子起不来（kind=$TARGET_KIND）：$(printf '%s' "${out:-}" | tr '\n' ' ' | cut -c1-160)"
		return 1
	}
	OWNED+=("$id")
	diag "target kind=$TARGET_KIND id=$id pid=$(printf '%s\n' "$out" | grep -E '^[0-9]+$' | tail -1)"
	sleep "$LAUNCH_SETTLE"
	return 0
}

# --------------------------------------------------------------------------- 流程：T36a back-swipe-osk
cmd_back_swipe_osk() {
	local id tr win_pre win_post ex0 ex1 rc=0 side via=""
	id=$(target_id)
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-18s pre: %s windows（须含 %s）→ unlock → grab(可能亮屏) → hold-swipe 物理左缘 x=%s→%s @y=%s（attach %sms，几何 %s）→ post: %s windows（须不含该 id）\n' \
			back-swipe-osk "$DC" "$id" "$EDGE_X" "$((EDGE_X + SWIPE_IN))" "$EDGE_Y" "$ATTACH_MS" "$GEOM" "$DC"
		printf '[dry-run] %-18s 判据：靶子 id（此刻生成）在 post 窗口列表里消失 ⇒ PASS；旁证 = %s 行数增量（不进 PASS 条件）\n' "" "$BACK_LOG"
		printf '[dry-run] %-18s 靶子=%s（foot 窗口，标题=%s）；OSK 未展开/靶子没起 ⇒ SKIP 而非 PASS\n' "" "$TARGET_KIND" "$id"
		printf '[dry-run] %-18s route ①（需 GESTURE_APK_FLOWS_TEST_LISGD=1）：注入前 %s put %s %s 并在 attach 窗口内起一只测试 lisgd（ELDEN_TOUCH_NODE=本次虚拟节点 ELDEN_TRANSFORM=<tr> 回调=部署那份 ELDEN_BACK_CMD_L/R）⇒ 默认 SKIP\n' "" "$DC" "$LISGD_TEST_SRC" "$LISGD_TEST_DEV"
		return 0
	fi
	if ! gesture_preflight back-swipe-osk "$id"; then
		[ "${STS[-1]:-}" = FAIL ] && return 1
		return 0
	fi
	tr=$(printf '%s' "$(read_display)" | sed -n 's/.*transform=\([0-9]*\).*/\1/p')
	[ -n "$tr" ] || tr=90
	win_pre=$(dctl windows)
	printf '%s\n' "${win_pre:-}" >"$LOGDIR/windows-pre.txt"
	if ! windows_has "$win_pre" "$id"; then
		target_kill "$id"
		OWNED=()
		record back-swipe-osk SKIP "靶子窗口没出现在列表里（id=$id；kind=$TARGET_KIND）⇒ 没有可断言的最上层窗；看 $(target_dir "$id")/log 或换 GESTURE_APK_FLOWS_TARGET=mpv"
		return 0
	fi
	ex0=$(execute_lines)
	swipe_left_edge "$tr" >>"$LOG" 2>&1 || rc=$?
	diag "hold-swipe rc=$rc${SWIPE_NOTE:+ $SWIPE_NOTE}"
	sleep "$SETTLE"
	win_post=$(dctl windows)
	printf '%s\n' "${win_post:-}" >"$LOGDIR/windows-post.txt"
	ex1=$(execute_lines)
	target_kill "$id"
	OWNED=()
	if [ -n "$ex0" ] && [ -n "$ex1" ]; then
		if [ "$ex1" -gt "$ex0" ]; then
			side="；旁证：$BACK_LOG 新增 $((ex1 - ex0)) 行"
		else
			side="；旁证：$BACK_LOG 无新增行（$ex0→$ex1）"
		fi
	else
		side="；旁证不可读（$BACK_LOG）"
	fi
	[ "$ROUTE1" = 1 ] && via="；手势链 = route ① 的测试用 lisgd（真发 KEY_BACK）"
	if [ "$SWIPE_TLISGD_BROKEN" = 1 ]; then
		record back-swipe-osk FAIL "route ① 不可信：测试用 lisgd 没起来或进程组没收干净（rc=$rc）⇒ 这条滑动没有可信接收方，窗口在/不在都不作结论$side$SWIPE_NOTE"
		return 0
	fi
	if windows_has "$win_post" "$id"; then
		record back-swipe-osk FAIL "左缘内滑后靶子仍在（id=$id；transform=$tr；attach=${ATTACH_MS}ms；手势 rc=$rc）⇒ 未 pop/关闭$side$via$SWIPE_NOTE"
		return 0
	fi
	record back-swipe-osk PASS "左缘内滑（物理左缘 x=$EDGE_X→$((EDGE_X + SWIPE_IN)) @y=$EDGE_Y，transform=$tr，几何 $GEOM）后靶子 id=$id 从 wlrctl 列表消失$side$via$SWIPE_NOTE"
	return 0
}

# --------------------------------------------------------------------------- 流程：T36b back-swipe-fullscreen
# **默认不碰用户的 mpv**：只读它的进程数/窗口/像素。全屏靶子 = 自建件（$MPV_BIN），
# 没有该件 ⇒ SKIP + 给部署命令（不自作主张往设备上装东西）。
mpv_present() { dsh "test -x $MPV_BIN && echo yes || echo no" | tail -1; }

cmd_back_swipe_fullscreen() {
	local id mpv_n tr out win_pre fs_pre st_pre ex0 ex1 rc=0 win_post fs_post st_post verdict detail side i via="" why=""
	id=$(target_id)
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-18s 只读取证用户 mpv（ps 计数 + windows + grab；绝不 kill/pause/重启）\n' back-swipe-fullscreen
		printf '[dry-run] %-18s 起自建全屏靶子：%s --force-window --idle --fullscreen --input-ipc-server=%s --title=%s（缺该件 ⇒ SKIP）\n' "" "$MPV_BIN" "$(target_ipc_sock "$id")" "$id"
		printf '[dry-run] %-18s 全屏事实只取自靶子 mpv IPC（get_property fullscreen 的布尔 data；error/超时/连不上 ⇒ absent ⇒ SKIP，绝不猜）\n' ""
		printf '[dry-run] %-18s pre: state=yes → 同一条左缘内滑 → post: id 消失 或 全屏标志 是→否 ⇒ PASS；仍在且仍全屏 ⇒ FAIL\n' ""
		printf '[dry-run] %-18s --restore 只重启自建靶子（默认不动任何播放状态，也不动用户的 mpv）\n' ""
		printf '[dry-run] %-18s route ①（需 GESTURE_APK_FLOWS_TEST_LISGD=1）：同 back-swipe-osk，注入前起一只绑本次虚拟节点的测试 lisgd（回调 = 部署那份 ELDEN_BACK_CMD_L/R）⇒ 默认 SKIP\n' ""
		return 0
	fi
	# ① 现场取证（只读）：用户的 mpv 在不在
	mpv_n=$(dsh 'ps -eo comm | grep -cx mpv' | tr -dc '0-9')
	diag "用户 mpv 进程数=${mpv_n:-0}（本流程不 kill、不暂停、不重启它）"
	printf 'user_mpv_count=%s\n' "${mpv_n:-0}" >"$LOGDIR/user-mpv.txt"
	# ② 前置：全屏靶子件在位
	if [ "$(mpv_present)" != yes ]; then
		record back-swipe-fullscreen SKIP "设备无全屏靶子 $MPV_BIN（不自作主张装）。装法见报告 §前置；或 GESTURE_APK_FLOWS_MPV_BIN=<已有全屏件> 重跑"
		return 0
	fi
	TARGET_KIND=mpv
	if ! gesture_preflight back-swipe-fullscreen "$id"; then
		[ "${STS[-1]:-}" = FAIL ] && return 1
		return 0
	fi
	tr=$(printf '%s' "$(read_display)" | sed -n 's/.*transform=\([0-9]*\).*/\1/p')
	[ -n "$tr" ] || tr=90
	# ③ 等它的 toplevel 出现（全屏窗必须真的在）
	i=0
	win_pre=""
	while [ "$i" -lt "$MPV_WAIT_WINDOWS" ]; do
		win_pre=$(dctl windows)
		printf '%s\n' "${win_pre:-}" | grep -qF -- "$id" && break
		sleep 1
		i=$((i + 1))
	done
	printf '%s\n' "${win_pre:-}" >"$LOGDIR/windows-pre.txt"
	if ! windows_has "$win_pre" "$id"; then
		target_kill "$id"
		OWNED=()
		record back-swipe-fullscreen SKIP "全屏靶子的窗口 ${MPV_WAIT_WINDOWS}s 内没出现（id=$id）⇒ 无从断言全屏；看 $(target_dir "$id")/log"
		return 0
	fi
	# ④ 基线：全屏标志必须是「是」，否则判据失效（不盲注射手势）
	# 主来源 = 靶子自己的 mpv JSON IPC（fs_query 原样应答；fullscreen_state 只认布尔 data）。
	# wlrctl 的 toplevel list 行只作**旁证**落盘（同一份 fullscreen-pre.txt），不参与判定
	# —— v0.2.2 不打印 (states…)、v0.3 的 app_id 选择器在本机不存在。
	fs_pre=$(fs_query "$id")
	fs_ipc_state_load || true
	printf '%s\n%s\n' "$win_pre" "$fs_pre" >"$LOGDIR/fullscreen-pre.txt"
	st_pre=$(fullscreen_state "$fs_pre" "$id")
	if [ "$st_pre" != yes ]; then
		target_kill "$id"
		OWNED=()
		why=$(fs_ipc_absent_reason "$FS_IPC_STATE" "$FS_QUERY_NOTE")
		if [ -n "$why" ]; then
			record back-swipe-fullscreen SKIP "$why；不注射手势（先确认靶子实现了 mpv IPC 且启动即全屏）"
		else
			record back-swipe-fullscreen SKIP "靶子的全屏基线不是「是」（state=$st_pre）⇒ 判据失效，不注射手势（先确认靶子真进全屏）"
		fi
		return 0
	fi
	grab_frame pre-full.png || diag "警告：全屏态截图失败（主判据走窗口面，不受影响）"
	# ⑤ 手势 + 断言
	ex0=$(execute_lines)
	swipe_left_edge "$tr" >>"$LOG" 2>&1 || rc=$?
	diag "hold-swipe rc=$rc${SWIPE_NOTE:+ $SWIPE_NOTE}"
	sleep "$SETTLE"
	win_post=$(dctl windows)
	printf '%s\n' "${win_post:-}" >"$LOGDIR/windows-post.txt"
	fs_post=$(fs_query "$id")
	fs_ipc_state_load || true
	printf '%s\n%s\n' "$win_post" "$fs_post" >"$LOGDIR/fullscreen-post.txt"
	st_post=$(fullscreen_state "$fs_post" "$id")
	grab_frame post.png || true
	ex1=$(execute_lines)
	[ -n "$ex0" ] && [ -n "$ex1" ] && side="；旁证：$BACK_LOG $ex0→$ex1 行"
	[ "$ROUTE1" = 1 ] && via="；手势链 = route ① 的测试用 lisgd（真发 KEY_BACK）"
	verdict=FAIL
	if [ "$SWIPE_TLISGD_BROKEN" = 1 ]; then
		detail="route ① 不可信：测试用 lisgd 没起来或进程组没收干净（rc=$rc）⇒ 这条滑动没有可信接收方，全屏态在/不在都不作结论"
	elif ! windows_has "$win_post" "$id"; then
		verdict=PASS
		detail="左缘内滑后全屏靶子 id=$id 从窗口列表消失（关窗或被摘全屏）；手势 rc=$rc，transform=$tr"
	elif [ "$st_post" = no ]; then
		verdict=PASS
		detail="左缘内滑后靶子仍在但全屏标志 是→否（退出全屏）；id=$id 手势 rc=$rc"
	elif [ "$st_post" = yes ]; then
		detail="左缘内滑后靶子仍在全屏（全屏标志未变、id 仍在；手势 rc=$rc，transform=$tr）⇒ 未退出全屏也未关窗"
	else
		why=$(fs_ipc_absent_reason "$FS_IPC_STATE" "$FS_QUERY_NOTE")
		detail="左缘内滑后靶子状态读不出（state=$st_post；id=$id${why:+；$why}）⇒ 判据失效，按 FAIL 处理"
	fi
	# ⑥ 收尾：默认不动任何东西；--restore 只重启自建靶子（仍不碰用户的 mpv）
	if [ "$RESTORE" = 1 ]; then
		out=$(target_launch mpv "$id") || diag "--restore 重启失败：$(printf '%s' "${out:-}" | tr '\n' ' ' | cut -c1-120)"
		diag "--restore：已重启自建全屏靶子（用户的 mpv 全程未动）"
	fi
	target_kill "$id"
	OWNED=()
	record back-swipe-fullscreen "$verdict" "$detail$side$via$SWIPE_NOTE"
	return 0
}

# --------------------------------------------------------------------------- 流程：T36c back-swipe-config
# 配置/映射层（phosh/archive/20261219-reports-old/t36-lisgd-automation-eval-20261201.md §2 路线 B）。
#
# 为什么只能这样测：部署中的 lisgd-edge-swipe 按**名字**绑物理触摸屏节点（启动时解析一次），
# 而 uinput-touch 每次都新建一个 evdev 节点 ⇒ 注入到不了它（2026-12-01 上机实测）。
# 所以另起一只 lisgd 绑到本次注入的节点上；它用的仍是**部署中那份** lisgd-edge-swipe
# （ELDEN_TOUCH_NODE / ELDEN_TRANSFORM / ELDEN_BACK_CMD_L|R 是它自带的接缝）⇒ 验的正是
# 「transform → 物理边/方向档 → 回调」这一层。回调 = 本脚本造的探针脚本（写一行日志），
# 判据是**回调被调用的次数**，不是「注入命令 rc=0」。
#
# 副作用（比其它项更重，跑前先确认设备没人在用）：每次注入都会在合成器上投一次**真实触摸**
# （沿面板边向内滑，时长 ≈ attach + 0.5 s），可能被前台应用看到。
# 默认不动：只有 GESTURE_APK_FLOWS_TEST_LISGD=1 才真跑，否则 SKIP。
# lisgd_ready —— 设备侧「能不能另起一只 lisgd」的共时就绪探测（back-swipe-config 与 route ① 共用）
# → 打印 LISGD_READY / LISGD_MISSING
lisgd_ready() {
	dsh "if [ -x $LISGD_EDGE_BIN ] && command -v lisgd >/dev/null 2>&1 && [ -x /usr/local/bin/uinput-touch ]; then echo LISGD_READY; else echo LISGD_MISSING; fi" | tail -1
}
# swipe_config_run <test_transform> <geom…> → 设备侧探针脚本的原始输出（PROBE 行）
swipe_config_run() {
	local tr=$1
	shift
	S_TIMEOUT=$((LISGD_TIMEOUT + 20)) dsh "timeout -k 5 $LISGD_TIMEOUT sh $LISGD_PROBE_DEV $tr $GEOM $LISGD_ATTACH_MS $LISGD_STEPS $*"
}
cmd_back_swipe_config() {
	local tr_dev tr plan geoms out i nfails=0 nphases=0 ncleanup=0 g wl wr line gotL gotR lisgd cleanup det
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-18s 起测试用 lisgd（%s 绑注入节点）验配置层/映射层（默认不开，需 GESTURE_APK_FLOWS_TEST_LISGD=1）\n' back-swipe-config "$LISGD_EDGE_BIN"
		printf '[dry-run] %-18s 每个 transform(0/90/180/270)：uinput-touch hold-swipe 建虚拟节点（attach %sms）→ %s put %s %s → sh %s <tr> %s %s %s <geom>\n' "" "$LISGD_ATTACH_MS" "$DC" "$LISGD_PROBE_SRC" "$LISGD_PROBE_DEV" "$LISGD_PROBE_DEV" "$GEOM" "$LISGD_ATTACH_MS" "$LISGD_STEPS"
		printf '[dry-run] %-18s 判据：正控（该 transform 下的视觉左缘向内滑）L 回调≥1 且 R=0；阴性对照（设备那条边）L=0\n' ""
		printf '[dry-run] %-18s 注：只证“手势表/方向映射/回调”；“窗口真的关不关”仍归人工（部署层不可注入）\n' ""
		for tr in 0 90 180 270; do
			plan=$(swipe_config_plan "90" "$tr") || continue
			printf '[dry-run] %-18s   transform=%-3s 边=%s phases=%s（%s）\n' "" "$tr" "$(visual_left_edge "$tr")" "$(printf '%s\n' "$plan" | grep -c .)" "$(printf '%s\n' "$plan" | awk '{printf "%s->%s wantL=%s wantR=%s; ", $1","$2, $3","$4, $5, $6}')"
		done
		return 0
	fi
	if [ "$TEST_LISGD" != 1 ]; then
		record back-swipe-config SKIP "未开：本项会另起一只 lisgd 并投 7 次真实触摸（副作用见脚本头注释）。要真跑：GESTURE_APK_FLOWS_TEST_LISGD=1 bash $SELF --go back-swipe-config"
		return 0
	fi
	if [ ! -f "$LISGD_PROBE_SRC" ]; then
		record back-swipe-config SKIP "缺设备侧探针脚本 $LISGD_PROBE_SRC"
		return 0
	fi
	if [ "$(lisgd_ready)" != LISGD_READY ]; then
		record back-swipe-config SKIP "设备侧就绪性不满足（需 lisgd + $LISGD_EDGE_BIN + uinput-touch）；缺则先部署 desktop shell"
		return 0
	fi
	out=$(dctl put "$LISGD_PROBE_SRC" "$LISGD_PROBE_DEV" --mode 755) || {
		record back-swipe-config SKIP "探针脚本上机失败：#$(printf '%s' "$out" | tr '\n' ' ' | cut -c1-160) $(dctl_err)"
		return 0
	}
	diag "put: $out"
	# 设备当前 transform = 基准边（其“视觉左缘”就是部署中 lisgd 该响应的那条边）
	tr_dev=$(printf '%s' "$(read_display)" | sed -n 's/.*transform=\([0-9]*\).*/\1/p')
	[ -n "$tr_dev" ] || tr_dev=90
	diag "设备 transform=${tr_dev} 基准边=$(visual_left_edge "$tr_dev")（同 lisgd-edge-swipe 表）"
	for tr in 0 90 180 270; do
		plan=$(swipe_config_plan "$tr_dev" "$tr") || {
			nfails=$((nfails + 1))
			diag "transform=$tr 的计划生成失败"
			continue
		}
		printf 'transform=%s plan:\n%s\n' "$tr" "$plan" >"$LOGDIR/swipe-config-plan-$tr.txt"
		geoms=$(printf '%s\n' "$plan" | awk '{print $1":"$2":"$3":"$4}' | paste -sd' ' -)
		out=$(swipe_config_run "$tr" $geoms) || diag "transform=$tr 探针脚本返回非 0（输出见下）"
		printf '%s\n' "$out" >"$LOGDIR/swipe-config-$tr.log"
		grep -E '^PROBE-TABLE ' "$LOGDIR/swipe-config-$tr.log" >>"$LOGDIR/swipe-config-tables.log" 2>/dev/null || true
		i=0
		while read -r x1 y1 x2 y2 wl wr; do
			[ -n "${x1:-}" ] || continue
			i=$((i + 1))
			nphases=$((nphases + 1))
			line=$(printf '%s\n' "$out" | awk -v p="$i" '$1 == "PROBE" && $3 == "phase=" p')
			# 按 key 取值（不依赖字段顺序：设备侧契约 2026-12-01 加过 cleanup=，位置会再变）
			gotL=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^L=//p' | head -1)
			gotR=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^R=//p' | head -1)
			lisgd=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^lisgd=//p' | head -1)
			cleanup=$(printf '%s\n' "$line" | tr ' ' '\n' | sed -n 's/^cleanup=//p' | head -1)
			if [ "$cleanup" != ok ]; then
				# 收尾没干净 = 设备上留下测试 lisgd 进程组（会占着已消失的虚拟节点）⇒ 判红并点名
				nfails=$((nfails + 1))
				ncleanup=$((ncleanup + 1))
				diag "transform=$tr phase=$i FAIL：测试 lisgd 进程组未收干净（cleanup=${cleanup:-<无 PROBE 行>}）⇒ 先 ps -eo pid,args | grep '[l]isgd-edge-swipe' 清理"
				continue
			fi
			if [ "$lisgd" != ok ]; then
				nfails=$((nfails + 1))
				diag "transform=$tr phase=$i FAIL：测试 lisgd 未起来（lisgd=${lisgd:-<无 PROBE 行>}）；看 $LOGDIR/swipe-config-$tr.log"
				continue
			fi
			if swipe_probe_verdict "$wl" "$wr" "$gotL" "$gotR"; then
				diag "transform=$tr phase=$i ok geom=$x1,$y1,$x2,$y2 wantL=$wl wantR=$wr gotL=$gotL gotR=$gotR"
			else
				nfails=$((nfails + 1))
				diag "transform=$tr phase=$i FAIL geom=$x1,$y1,$x2,$y2 wantL=$wl wantR=$wr gotL=${gotL:-?} gotR=${gotR:-?}"
			fi
		done <<EOF
$plan
EOF
	done
	if [ "$nfails" -gt 0 ]; then
		if [ "$ncleanup" -gt 0 ]; then
			record back-swipe-config FAIL "$nphases 个 phase 中 $nfails 个不合格，其中 $ncleanup 个是**测试 lisgd 进程组未收干净**（设备上留了孤儿，会占着已消失的虚拟节点）⇒ 先 ps -eo pid,args | grep '[l]isgd-edge-swipe' 清理；逐条看 $LOGDIR/swipe-config-<tr>.log"
		else
			record back-swipe-config FAIL "$nphases 个 phase 中 $nfails 个与手势表不一致（transform=$tr_dev 基准边=$(visual_left_edge "$tr_dev")）；逐条看 $LOGDIR/swipe-config-<tr>.log 与 swipe-config-plan-<tr>.txt"
		fi
		return 0
	fi
	det="配置/映射层与表一致：$nphases 个 phase 全过（0/90/180/270 的正控 + 换 transform 后设备那条边（$(visual_left_edge "$tr_dev")）不触发 L；270 时反向回调触发）"
	record back-swipe-config PASS "$det"
	return 0
}

# --------------------------------------------------------------------------- 流程：T51 apk-roundtrip
# 包名不写死：现场用 apk 工具自己的 AXML 解析器读（`plan --json`）⇒ 与安装路径同一个真源。
apk_pkg_of() { # apk_pkg_of <apk> → 唯一包名（rc≠0 = 读不出/多包）
	"$APK_TOOL" plan "$1" --json 2>>"$LOG" | python3 -c '
import json,sys
try:
    d=json.load(sys.stdin)
except Exception as exc:
    sys.stderr.write("plan JSON 解析失败: %s\n" % exc); sys.exit(1)
pk=d.get("packages") or []
if len(pk)!=1:
    sys.stderr.write("期望恰好 1 个包，实际 %d\n" % len(pk)); sys.exit(1)
print(pk[0]["package"])
'
}

cmd_apk_roundtrip() {
	local src=$APK_PATH pkg bytes pre pkgs0 n0 pkgs1 n1 inst rc_i un rc_u pkgs2 n2 third data
	if [ "$DRY" = 1 ]; then
		printf '[dry-run] %-18s 选包：%s → 尺寸门 ≤%s B（超 ⇒ FAIL）→ 读包名：%s plan --json\n' \
			apk-roundtrip "${src:-$DEFAULT_APK 或 $FALLBACK_APK}" "$APK_MAX_BYTES" "$APK_TOOL"
		printf '[dry-run] %-18s pre: adb shell pm list packages（基线包数 n0，且必须查无该包）\n' ""
		printf '[dry-run] %-18s install --ssh %s --serial auto --execute ⇒ assert: 逐字命中 package:<pkg> 且包数 = n0+1\n' "" "$SSH_TARGET"
		printf '[dry-run] %-18s uninstall --execute ⇒ assert: 查无该包且包数回 n0（卸不掉先重试一次，仍不掉 ⇒ FAIL/BLOCKED）\n' ""
		printf '[dry-run] %-18s 残留 0：pm list packages -3 查无 + adb shell ls /data/data 无同名目录 + 包数 == n0\n' ""
		printf '[dry-run] %-18s GUI 面（装/卸提示窗）固定 SKIP：wlrctl 与 AT-SPI 都看不见 cell 内的窗（#753）\n' ""
		return 0
	fi
	# ① 选包 + 尺寸门
	if [ "$MAKE_APK" = 1 ]; then
		make_apk "${src:-$DEFAULT_APK}" || {
			record apk-roundtrip SKIP "造包失败 ⇒ 不装"
			return 0
		}
		src=${src:-$DEFAULT_APK}
	fi
	if [ ! -f "${src:-}" ]; then
		[ -f "$DEFAULT_APK" ] && src=$DEFAULT_APK
		[ -f "${src:-}" ] || { [ -f "$FALLBACK_APK" ] && src=$FALLBACK_APK; }
	fi
	if [ ! -f "${src:-}" ]; then
		record apk-roundtrip SKIP "没有小包可装（${APK_PATH:-未指定} / $DEFAULT_APK / $FALLBACK_APK 都不存在）⇒ 绝不碰 182 MB / 1.34 GB 的大包。造包：bash $SELF --make-apk"
		record apk-gui SKIP "GUI 面（装/卸提示窗）随主项一起 SKIP：没装就没有窗"
		return 0
	fi
	bytes=$(wc -c <"$src" 2>/dev/null || echo 0)
	if [ "${bytes:-0}" -gt "$APK_MAX_BYTES" ] && [ "$FORCE" != 1 ]; then
		record apk-roundtrip FAIL "apk=$src 有 $bytes B > 上限 $APK_MAX_BYTES B ⇒ 拒绝（工单：不要拿大包做 roundtrip；确认要装加 --force）"
		return 0
	fi
	# ② 包名
	pkg=$(apk_pkg_of "$src") || {
		record apk-roundtrip FAIL "读不出唯一包名（apk_install.py plan 失败 / 包内含多个包？）：$src"
		return 0
	}
	printf 'package=%s\napk=%s\nbytes=%s\n' "$pkg" "$src" "$bytes" >"$LOGDIR/apk.txt"
	diag "package=$pkg apk=$src ($bytes B)"
	# ③ 基线
	pkgs0=$(dsh "timeout $PM_TIMEOUT adb shell pm list packages" | sed -e 's/\r$//')
	if [ -z "$pkgs0" ]; then
		record apk-roundtrip SKIP "读不到 cell 的应用列表（adb shell pm list packages 空）⇒ 基线无从建立，不装"
		return 0
	fi
	printf '%s\n' "$pkgs0" >"$LOGDIR/pm-pre.txt"
	n0=$(pkg_count "$pkgs0")
	if pkgs_has "$pkgs0" "$pkg"; then
		record apk-roundtrip SKIP "目标包 $pkg 已装着 ⇒ 先卸掉再跑（覆盖装不算 roundtrip，也会让「包数 +1」失真）"
		return 0
	fi
	# ④ 装
	inst=$("$APK_TOOL" install "$src" --ssh "$SSH_TARGET" --serial auto --execute --json 2>>"$LOG")
	rc_i=$?
	printf '%s\n' "$inst" >"$LOGDIR/install.json"
	diag "install rc=$rc_i"
	if [ "$rc_i" != 0 ]; then
		record apk-roundtrip FAIL "install 失败（rc=$rc_i）：$(printf '%s' "${inst:-}" | tr '\n' ' ' | cut -c1-220)"
		return 0
	fi
	sleep 1
	pkgs1=$(dsh "timeout $PM_TIMEOUT adb shell pm list packages" | sed -e 's/\r$//')
	printf '%s\n' "${pkgs1:-}" >"$LOGDIR/pm-after-install.txt"
	n1=$(pkg_count "${pkgs1:-}")
	if ! pkgs_has "${pkgs1:-}" "$pkg" || [ "$n1" != "$((n0 + 1))" ]; then
		record apk-roundtrip FAIL "装后断言失败：命中=$(pkgs_has "${pkgs1:-}" "$pkg" && echo yes || echo no) 包数 $n0→${n1:-?}（应为 +1）"
		pkgs_has "${pkgs1:-}" "$pkg" && dsh "timeout $PM_TIMEOUT adb uninstall $pkg" >>"$LOG" 2>&1 || true
		return 0
	fi
	# ⑤ 卸（工具的 uninstall 是 fail-closed：目标不在就拒绝 ⇒ 重试不会误伤）
	un=$("$APK_TOOL" uninstall "$pkg" --ssh "$SSH_TARGET" --serial auto --execute --json 2>>"$LOG")
	rc_u=$?
	printf '%s\n' "$un" >"$LOGDIR/uninstall.json"
	diag "uninstall rc=$rc_u"
	pkgs2=$(dsh "timeout $PM_TIMEOUT adb shell pm list packages" | sed -e 's/\r$//')
	printf '%s\n' "${pkgs2:-}" >"$LOGDIR/pm-after-uninstall.txt"
	if pkgs_has "${pkgs2:-}" "$pkg"; then
		diag "卸后仍在 ⇒ 重试一次 adb uninstall"
		dsh "timeout $PM_TIMEOUT adb uninstall $pkg" >>"$LOG" 2>&1 || true
		sleep 2
		pkgs2=$(dsh "timeout $PM_TIMEOUT adb shell pm list packages" | sed -e 's/\r$//')
		printf '%s\n' "${pkgs2:-}" >"$LOGDIR/pm-after-uninstall-retry.txt"
	fi
	if pkgs_has "${pkgs2:-}" "$pkg"; then
		record apk-roundtrip FAIL "BLOCKED：装上了但卸不掉（$pkg 仍在 pm 列表；uninstall rc=$rc_u）⇒ 需人工：adb uninstall $pkg"
		return 1
	fi
	n2=$(pkg_count "${pkgs2:-}")
	# ⑥ 残留 0
	third=$(dsh "timeout $PM_TIMEOUT adb shell pm list packages -3" | sed -e 's/\r$//')
	printf '%s\n' "$third" >"$LOGDIR/pm-third-party.txt"
	data=$(dsh "timeout 20 adb shell ls /data/data 2>/dev/null" | sed -e 's/\r$//')
	printf '%s\n' "$data" >"$LOGDIR/data-dir.txt"
	if ! residue_ok "$pkg" "$third" "$data" "$n0" "$n2"; then
		record apk-roundtrip FAIL "残留非 0：三方列表命中=$(pkgs_has "$third" "$pkg" && echo yes || echo no) /data/data 命中=$(printf '%s\n' "$data" | grep -qxF -- "$pkg" && echo yes || echo no) 包数 $n0→$n2（应相等）"
		return 0
	fi
	record apk-roundtrip PASS "roundtrip 通：$pkg 装后 pm 逐字命中且包数 $n0→$n1，卸后查无且包数回 $n2（=$n0）；残留 0（三方列表无 $pkg、/data/data 无 $pkg）"
	record apk-gui SKIP "装/卸提示窗在 **cell 内**：wlrctl（wlr-foreign-toplevel）与 AT-SPI 都只覆盖宿主侧，看不见容器内窗口（#753 同源）⇒ 本机判不了；要判需 cell 内 uiautomator dump（未做，见报告 §T51-GUI）"
	[ "$KEEP_APK" = 1 ] || dsh "rm -f /tmp/apk-install/$(basename "$src")" >>"$LOG" 2>&1 || true
	return 0
}

# --------------------------------------------------------------------------- dry-run 计划
plan_line() {
	case "$1" in
	back-swipe-osk) echo "$DC windows/unlock/grab + uinput-touch hold-swipe $EDGE_X $EDGE_Y $((EDGE_X + SWIPE_IN)) $EDGE_Y $ATTACH_MS 20（route ①＝TEST_LISGD=1 时改为：put $LISGD_TEST_SRC $LISGD_TEST_DEV + 测试 lisgd 绑虚拟节点 + 同一滑动）# 判据：靶子 id 从窗口列表消失" ;;
	back-swipe-fullscreen) echo "只读取证 mpv + $MPV_BIN --fullscreen 起靶子 + 同一条 hold-swipe # 判据：id 消失 或 全屏标志 是→否" ;;
	back-swipe-config) echo "put $LISGD_PROBE_SRC $LISGD_PROBE_DEV + 每 transform uinput-touch hold-swipe($LISGD_ATTACH_MS ms) → 测试 lisgd（ELDEN_TOUCH_NODE=虚拟节点 ELDEN_TRANSFORM=<tr> ELDEN_BACK_CMD_L|R=探针） # 判据：正控 L 回调≥1/R=0、阴性对照 L=0" ;;
	apk-roundtrip) echo "$APK_TOOL install/uninstall --ssh $SSH_TARGET --execute + adb shell pm list packages # 判据：逐字命中 + 包数 ±1 + 残留 0" ;;
	esac
}
run_dry() {
	echo "# gesture-apk-flows --dry-run（默认）：只打印将执行的调用，不连设备、不建日志目录、不取锁"
	local f
	for f in "$@"; do
		echo "--- $f"
		"$(flow_fn "$f")"
		printf '[dry-run] %-8s %s\n' plan "$(plan_line "$f")"
	done
	echo "== dry-run：$# 项；真跑加 --go。退码 0=无 FAIL（允许 SKIP）/1=有 FAIL/2=用法错/3=前置缺失或不可达 =="
	return 0
}

# --------------------------------------------------------------------------- 收尾（只清自己的东西）
SCREEN_TEARDOWN_SH=${SCREEN_TEARDOWN_SH:-$ROOT/device/scripts/fixture-screen-teardown.sh}
TEARDOWN_ARMED=0
TEARDOWN_DONE=0
teardown_screen() {
	[ "${TEARDOWN_ARMED:-0}" = 1 ] || return 0
	[ "$TEARDOWN_DONE" = 1 ] && return 0
	TEARDOWN_DONE=1
	TEARDOWN_ARMED=0
	if [ ! -x "$SCREEN_TEARDOWN_SH" ]; then
		echo "gesture-apk-flows: screen_teardown=FAIL reason=missing-helper $SCREEN_TEARDOWN_SH" >&2
		return 4
	fi
	local tout rc=0
	tout=$(bash "$SCREEN_TEARDOWN_SH" --out "$LOGDIR" 2>&1) || rc=$?
	printf '%s\n' "$tout" >> "$LOGDIR/main.log" 2>/dev/null || true
	printf '%s\n' "$tout" | grep -E '^(drm_dpms|bl_power|screen_off|screen_teardown|screen_teardown_reason)=' >&2 || true
	return "$rc"
}

cleanup() {
	local id
	for id in "${OWNED[@]:-}"; do
		[ -n "$id" ] || continue
		target_kill "$id"
	done
	teardown_screen || true
}
trap 'cleanup' EXIT INT TERM

run_all() {
	mkdir -p "$LOGDIR"
	local f
	for f in "$@"; do
		LOG=$LOGDIR/${f}.log
		: >"$LOG"
		"$(flow_fn "$f")" || {
			[ "${STS[-1]:-}" = FAIL ] || record "$f" FAIL "流程内部返回非 0（见 $LOG）"
		}
	done
	[ "$NFAIL" -gt 0 ] && return 1
	return 0
}

if [ "$DRY" = 1 ]; then
	rc=0
	run_dry "${SEL[@]}" || rc=$?
	exit "$rc"
fi

# ---- --go 的真实入口：前置检查（缺依赖 ⇒ rc=3）----
[ -x "$DC" ] || { echo "gesture-apk-flows: 缺可执行的 device-ctl：$DC" >&2; exit 3; }
command -v python3 >/dev/null 2>&1 || { echo "gesture-apk-flows: 宿主缺 python3（plan --json / 造包要用）" >&2; exit 2; }
for f in "${SEL[@]}"; do
	[ "$f" != apk-roundtrip ] && continue
	[ -f "$APK_TOOL" ] || { echo "gesture-apk-flows: 缺 apk 工具 $APK_TOOL（APK_INSTALL_TOOL 可覆盖）" >&2; exit 3; }
done
mkdir -p "$LOGDIR"
LOG=$LOGDIR/main.log
: >"$LOG"
# device-ctl 的 stderr（含 `[lock] acquired（… pid=…）`）单独落一份：绝不并进 stdout 的值
DCTL_ERR=$LOGDIR/device-ctl.stderr
: >"$DCTL_ERR"
export LOCK_WAIT
out=$(dctl wait-ssh "$SSH_WAIT") || {
	echo "gesture-apk-flows: 设备不可达（wait-ssh rc≠0）：$out $(dctl_err)" >&2
	exit 3
}
printf '%s\n' "$out" >>"$LOG"
# 设备已接触（后续会启 app/全屏/手势）：从此刻起无论正常还是提前退出都要熄屏并读回 dpms=Off
TEARDOWN_ARMED=1
dctl windows >>"$LOG" 2>&1 || true
dctl lock-state >>"$LOG" 2>&1 || true
printf 'geom=%s edge_x=%s edge_y=%s swipe_in=%s attach_ms=%s settle=%s target=%s\n' \
	"$GEOM" "$EDGE_X" "$EDGE_Y" "$SWIPE_IN" "$ATTACH_MS" "$SETTLE" "$TARGET_KIND" >>"$LOG"
rc=0
run_all "${SEL[@]}" || rc=$?
local_trc=0
teardown_screen || local_trc=$?
if [ "$local_trc" != 0 ] && [ "$rc" = 0 ]; then rc=1; fi
if [ "$JSON" = 1 ]; then
	print_json "$rc"
else
	echo "== $NPASS PASS / $NFAIL FAIL / $NSKIP SKIP =="
	echo "日志：$LOGDIR/（每项一个 .log；windows-{pre,post}.txt、fullscreen-{pre,post}.txt、pm-*.txt、install.json、uninstall.json、frames/*.png）"
	case "$rc" in
	0) echo "结论：无 FAIL（SKIP 不影响退码；SKIP 的理由里点明缺什么、怎么补）" ;;
	1) echo "结论：有 FAIL —— 看对应 .log 与 pre/post 三份对照（windows / fullscreen / pm）" ;;
	esac
fi
if [ "$NFAIL" -gt 0 ]; then exit 1; fi
exit 0
