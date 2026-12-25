#!/bin/bash
# t115-alt-tab-probe.sh — 真机无外接键的 Alt+Tab 行为探针（T115 二阶）
#
# 为什么有它：设备没有外接键盘（T115 一阶的 H34 人肉验收一直卡在这），但会话里有
# `wtype`（zwp_virtual_keyboard），它发的键走的是 phoc 的「外接键盘」通路 ⇒ 可以用来
# 验 phosh 的全局 accelerator。本脚本把整条链固定下来，读数全部落 device/out/<dir>/。
#
# 判据（任一不满足即 rc=1）：
#   1. 解锁成功（截图平均亮度 > 0.40；锁屏是纯黑时钟页 ≈0.25）
#   2. 两个 foot 窗存在
#   3. Alt+Tab #1 的截图与基线不同（展开抽屉）
#   4. Alt+Tab #2 的截图与 #1 不同（在窗口间步进）——这是 T115 二阶要证的那一面
#   5. Shift+Alt+Tab 的第 3 张与 #2 不同（反向可用）
#
# 用法：phosh/shell/scripts/t115-alt-tab-probe.sh [输出子目录名]
# 依赖设备侧：wtype / foot / ImageMagick identify / org.gnome.Shell.Screenshot
# 注意：会在真机上起两个 foot 窗并在结束时关掉；不改任何包与 dconf。
set -uo pipefail
ROOT=$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)
. "$ROOT/device/scripts/lib-ssh.sh" 2>/dev/null || { echo "缺 device/scripts/lib-ssh.sh" >&2; exit 2; }
OUT=${1:-t115-alt-tab-$(date +%Y%m%d-%H%M%S)}
DIR=$ROOT/device/out/$OUT
mkdir -p "$DIR"
UID_=${DEV_UID:-1001}
UNAME_=${DEV_USER:-$(S 'getent passwd 1001 2>/dev/null | cut -d: -f1' 5)}
[ -n "$UNAME_" ] || { echo "需 DEV_USER=<设备桌面用户>" >&2; exit 2; }
PASS=0; FAIL=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }

# 设备侧以登录用户身份跑一段命令（需要 WAYLAND_DISPLAY / DBUS 地址）
U() {
	local b64
	b64=$(printf '%s' "$1" | base64 -w0)
	S --stdin 60 <<EOS
su - $UNAME_ -c "XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus WAYLAND_DISPLAY=wayland-0 sh -c \"echo $b64 | base64 -d | sh\"" 2>&1
EOS
}

STAMP=$(date +%H%M%S)
shot() {  # shot <name> → 设备 /tmp/t115probe-<stamp>-<name>.png，打印平均亮度
	# ★ 必须先 rm：phosh 的 Screenshot D-Bus 方法**拒绝覆盖已存在的文件**（只返回 false，
	#   文件保持旧内容）—— 2026-12-10 实测踩过：不删就一直在读上一轮的旧图，判据全假。
	U "rm -f /tmp/t115probe-$STAMP-$1.png; gdbus call -e -d org.gnome.Shell.Screenshot -o /org/gnome/Shell/Screenshot -m org.gnome.Shell.Screenshot.Screenshot false false /tmp/t115probe-$STAMP-$1.png >/dev/null; identify -format '%[fx:mean]' /tmp/t115probe-$STAMP-$1.png"
}

key() { U "wtype $*"; }

echo "== 0 环境 =="
S 'ps -eo comm | grep -cx phoc; ps -eo comm | grep -cx phosh; dpkg -l phosh | tail -1 | cut -c1-60' | sed 's/^/  /'

echo "== 1 解锁（最多 6 次尝试；锁屏平均亮度 ≈0.26，桌面 ≳0.4）=="
unlocked=0
for i in 1 2 3 4 5 6; do
	# 实测：phosh 锁屏对 Escape 有反应（Return/space 不一定），轮流发三种键
	case $((i % 3)) in
	1) KEY=Escape ;;
	2) KEY=Return ;;
	0) KEY=space ;;
	esac
	key "-k $KEY" >/dev/null 2>&1
	sleep 2
	m=$(shot unlock-$i | tr -dc '0-9.' )
	echo "  attempt $i ($KEY) mean=$m"
	if [ -n "$m" ] && awk -v m="$m" 'BEGIN{exit !(m > 0.40)}'; then unlocked=1; break; fi
done
[ "$unlocked" = 1 ] && ok "解锁成功" || bad "解锁失败（锁屏没退：截图 mean≤0.40）"

echo "== 2 两个窗口 =="
U "pkill -x foot" >/dev/null 2>&1; sleep 1
U "nohup foot -a mruA >/tmp/mruA.log 2>&1 &" >/dev/null; sleep 3
U "nohup foot -a mruB >/tmp/mruB.log 2>&1 &" >/dev/null; sleep 3
n=$(S 'ps -eo args | grep -c "[f]oot -a mru"')
[ "${n:-0}" -ge 2 ] && ok "两个 foot 窗口存在（$n）" || bad "foot 窗口数 = ${n:-0}"

echo "== 3 按键序列 =="
# 防锁屏：注入的键不算「物理活动」，会话可能在中途回到锁屏（实测 13:44/13:59 两次）
U "nohup sh -c 'while :; do wtype -k Shift_L 2>/dev/null; sleep 4; done' >/dev/null 2>&1 &" >/dev/null
b=$(shot base);  echo "  base mean=$b"
sleep 1
key "-M alt -k Tab -m alt" >/dev/null; sleep 2; a1=$(shot alt1); echo "  alt1 mean=$a1"
key "-M alt -k Tab -m alt" >/dev/null; sleep 2; a2=$(shot alt2); echo "  alt2 mean=$a2"
key "-M shift -M alt -k Tab -m alt -m shift" >/dev/null; sleep 2; a3=$(shot shift3); echo "  shift3 mean=$a3"

for i in base alt1 alt2 shift3; do
	timeout -k 5 30 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:/tmp/t115probe-$STAMP-$i.png" "$DIR/" >/dev/null 2>&1
done
h() { sha256sum "$DIR/t115probe-$STAMP-$1.png" 2>/dev/null | cut -c1-16; }
hb=$(h base); h1=$(h alt1); h2=$(h alt2); h3=$(h shift3)
echo "  sha base=$hb alt1=$h1 alt2=$h2 shift3=$h3"
[ -n "$h1" ] && [ "$h1" != "$hb" ] && ok "Alt+Tab #1 改变了画面（抽屉展开）" || bad "Alt+Tab #1 画面未变"
[ -n "$h2" ] && [ "$h2" != "$h1" ] && ok "Alt+Tab #2 改变了画面（窗口步进）" || bad "Alt+Tab #2 画面未变（步进没发生）"
[ -n "$h3" ] && [ "$h3" != "$h2" ] && ok "Shift+Alt+Tab 改变了画面（反向）" || bad "Shift+Alt+Tab 画面未变"

echo "== 4 phosh 日志（有 g_message/g_debug 的 cycle 行时更好读）=="
S 'journalctl -b -t phosh --no-pager | grep -iE "cycl|accelerator" | tail -15' | sed 's/^/  /'

echo "== 5 收尾：关掉探针窗口与保活循环 =="
U "pkill -x foot" >/dev/null 2>&1
U "pkill -f 'while :; do wtype' " >/dev/null 2>&1
echo "读数目录：$DIR"
echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
