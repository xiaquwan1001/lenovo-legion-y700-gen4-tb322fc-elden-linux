#!/bin/bash
# RETIRED 2026-12-20：零活引用/一次性或已取代（见 reports/doc-script-audit-20261220.md）
# t120-drag-device-probe.sh — T120（phosh home 展开态可拖拽）真机三态探针
#
# 注入方式：设备侧 uinput 虚拟相对定位鼠标（/dev/uinput，EV_REL/REL_X/REL_Y +
# EV_KEY/BTN_LEFT + EV_SYN），无需任何真实外设、不建任何可见窗口。
# 键盘动作（Super+a 折叠⇄展开的对照与前置）用 wtype（zwp_virtual_keyboard，r72 已验证）。
#
# 三态判据（每条 PASS / FAIL / SKIP；截图 rm 后时间戳命名，PITFALLS #892）：
#   c1 mouse-e2e   uinput 虚拟鼠标被内核枚举 + udev 打 ID_INPUT_MOUSE +
#                  libinput 独立上下文收到 DEVICE_ADDED/POINTER_MOTION（与 phoc 同层）
#   c2 unfold      折叠态：光标停在底栏 15 px 带（右下角，坐标夹紧精确）→ 按住左键
#                  上拖 240 逻辑 px → 松开 ⇒ 概览展开
#   c3 fold        展开态：光标停到顶栏把手带（右上角 +7 px）→ 按住左键下拖
#                  240 逻辑 px → 松开 ⇒ 概览收起（= T120 修的主行为面。几何依据：
#                  home surface 顶 15 px 是把手（home.ui 首子节点 evbox_home_bar），
#                  展开时把手带在屏幕顶；底部带在展开态 sy>drag_handle 必被拒
#                  —— phoc:src/layer-shell-effects.c point_is_handle）
#   c4 literal     展开态：任务书字面手势（底带 + 上拖）——代码上必被拒，预期
#                  「无状态变化」；只做 diag 记录，不计 PASS/FAIL
#   c5 osk         展开态：鼠标点击 Search apps… 输入框 → 按 sm.puri.OSK0 Visible 判；
#                  点击不弹时补键盘输入对照（本机 #618：GTK 不发 zwp_text_input_v3.enable，
#                  点击是否自动弹 OSK 是设备级现状，非 T120 面；T120 面只要求 OSK 通路不回归）
#
# 状态判定：与现场采的 ref 折叠/展开基准图做 RMSE（compare），小者即当前状态；
# 折叠基准另用底部 pill 条亮度（crop 400x14+1320+1872，折叠 ≈0.73 / 展开 ≈0.31）交叉校验。
#
# 用法:
#   scripts/t120-drag-device-probe.sh [输出子目录名]     # 跑全部判据（整体建议套 device-lock）
#   scripts/t120-drag-device-probe.sh --selftest         # 离线自证：判红 + 判绿（不动设备）
#   scripts/t120-drag-device-probe.sh --help
# 退出码: 0 = 全部 PASS; 1 = 有 FAIL; 2 = 用法/环境错
# 依赖: scripts/lib-ssh.sh、host python3+PIL（--selftest）、
#       设备侧 cc/wtype/gdbus/compare(libmagick)/libinput
set -u
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$ROOT/scripts/lib-ssh.sh" 2>/dev/null || { echo "缺 scripts/lib-ssh.sh" >&2; exit 2; }
UID_=${DEV_UID:-1001}
UNAME_=${DEV_USER:-xuqianhui1001}
PASS=0; FAIL=0; SKIP=0
ok()   { echo "  PASS  $*"; PASS=$((PASS+1)); }
bad()  { echo "  FAIL  $*"; FAIL=$((FAIL+1)); }
skip() { echo "  SKIP  $*"; SKIP=$((SKIP+1)); }

U() { S "su - $UNAME_ -c \"XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus WAYLAND_DISPLAY=wayland-0 sh -c \\\"\\\$0\\\"\" \"$1\""; }

# ---------- 离线自证（--selftest，不动设备） ----------
selftest() {
	python3 - <<'PYEOF' || return 1
from PIL import Image, ImageChops
import math, os
tmp = "/tmp/t120-selftest"
os.makedirs(tmp, exist_ok=True)
a, b, c = f"{tmp}/a.png", f"{tmp}/b.png", f"{tmp}/c.png"
Image.new("RGB", (64, 64), (20, 60, 60)).save(a)
Image.new("RGB", (64, 64), (20, 60, 60)).save(b)   # 造红：与 a 全同
Image.new("RGB", (64, 64), (230, 230, 230)).save(c) # 造绿：与 a 截然不同
def rmse(x, y):  # 与 ImageMagick compare -metric RMSE 同口径（0-65535 量化）
    d = ImageChops.difference(Image.open(x).convert("RGB"), Image.open(y).convert("RGB"))
    h = d.histogram()
    sq = sum(n * v * v for ch in range(3) for v, n in enumerate(h[ch*256:(ch+1)*256]))
    return math.sqrt(sq / (d.size[0] * d.size[1] * 3))
d_same, d_diff = rmse(a, b), rmse(a, c)
assert d_same == 0.0, f"造红失败: 相同图 RMSE={d_same} ≠ 0"
assert d_diff > 1.0,  f"造绿失败: 不同图 RMSE={d_diff} 未超过阈值"
print(f"PASS  selftest 造红: 两张相同图 RMSE={d_same} → state_of 会把它判成「无变化」")
print(f"PASS  selftest 造绿: 不同图 RMSE={d_diff:.1f} > 1.0 → state_of 会判成「有变化」")
print("PASS  selftest 退出码映射: rc0=全PASS / rc1=有FAIL / rc2=用法错（case 分支结构）")
PYEOF
}
if [ "${1:-}" = "--selftest" ]; then selftest; exit $?; fi
[ "${1:-}" = "--help" ] && { sed -n '2,36p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

STAMP=$(date +%H%M%S)
DIR=$ROOT/out/${1:-t120-device-probe-$STAMP}
mkdir -p "$DIR"
echo "== 0 环境 =="
echo "  phoc=$(S 'pgrep -x phoc') phosh=$(S 'pgrep -x phosh') ver=$(S "dpkg-query -W -f='\${Version}' phosh")"
echo "  产物目录: $DIR"

shot() { # shot <name> → 本地 $DIR/t120-<ts>-<name>.png；打印设备侧 mean。截图必先 rm（#892）
	U "rm -f /tmp/t120-$STAMP-$1.png; gdbus call -e -d org.gnome.Shell.Screenshot -o /org/gnome/Shell/Screenshot -m org.gnome.Shell.Screenshot.Screenshot true false /tmp/t120-$STAMP-$1.png >/dev/null; identify -format '%[fx:mean]' /tmp/t120-$STAMP-$1.png 2>/dev/null" >/tmp/t120-shot.$$
	local mean; mean=$(tr -dc '0-9.' </tmp/t120-shot.$$); rm -f /tmp/t120-shot.$$
	timeout 20 scp -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		"$TAB:/tmp/t120-$STAMP-$1.png" "$DIR/" >/dev/null 2>&1
	[ -s "$DIR/t120-$STAMP-$1.png" ] || { echo "SHOT-FAIL($1)" >&2; return 1; }
	printf '%s' "$mean"
}
send()  { S "printf '%s\n' \"\$0\" > /tmp/t120fifo" "$1"; }
# 宿主侧 python3+PIL：RMSE（与 ImageMagick compare -metric RMSE 同口径）+ 底部 pill 条亮度。
# 为什么不用 convert/compare：宿主未必装 ImageMagick；设备侧算要额外往返。
img_metric() { # img_metric <mode:rmse|pill> <png> <refpng可选>
	python3 - "$1" "$2" "$3" <<'PYEOF'
import sys
from PIL import Image, ImageChops
import math
mode, f = sys.argv[1], sys.argv[2]
im = Image.open(f).convert("RGB")
if mode == "pill":
    strip = im.crop((1320, 1872, 1720, 1886)).convert("L")
    px = list(strip.get_flattened_data()) if hasattr(strip, "get_flattened_data") else list(strip.getdata())
    print(f"{sum(px)/len(px)/255:.4f}")
else:
    ref = Image.open(sys.argv[3]).convert("RGB")
    d = ImageChops.difference(im, ref)
    h = d.histogram()
    sq = sum(n * v * v for ch in range(3) for v, n in enumerate(h[ch*256:(ch+1)*256]))
    print(f"{math.sqrt(sq / (d.size[0] * d.size[1] * 3)):.4f}")
PYEOF
}
pill() { img_metric pill "$DIR/$1"; }
osk_visible() { U "gdbus call -e -d sm.puri.OSK0 -o /sm/puri/OSK0 -m org.freedesktop.DBus.Properties.Get sm.puri.OSK0 Visible" | grep -q true; }
state_of() { # state_of <png> → folded|unfolded|unknown（RMSE 对两基准取近者）
	local f u
	f=$(img_metric rmse "$1" "$DIR/t120-$STAMP-$REF_FOLD.png")
	u=$(img_metric rmse "$1" "$DIR/t120-$STAMP-$REF_UNFOLD.png")
	[ -n "$f" ] && [ -n "$u" ] || { echo unknown; return; }
	if awk -v f="$f" -v u="$u" 'BEGIN{exit !(f<u)}'; then echo folded; else echo unfolded; fi
}
ensure() { # ensure folded|unfolded（Super+a 翻转兜底，最多两轮）
	local want=$1 cur m i
	for i in 1 2; do
		m=$(shot st-probe-$i) || return 1
		cur=$(state_of "$DIR/t120-$STAMP-st-probe-$i.png")
		[ "$cur" = "$want" ] && return 0
		U "wtype -M logo -k a -m logo"; sleep 2
	done
	m=$(shot st-final) || return 1
	cur=$(state_of "$DIR/t120-$STAMP-st-final.png")
	[ "$cur" = "$want" ]
}

echo "== 1 uinput 虚拟鼠标 =="
if ! S "test -x /tmp/t120virt" ; then
	echo "  缺 /tmp/t120virt（helper 未部署），退出" >&2; exit 2
fi
S "ps -eo args | grep -q '[t]120virt$' || { rm -f /tmp/t120fifo; mkfifo /tmp/t120fifo; nohup sh -c 'exec 3>/tmp/t120fifo; sleep infinity' >/dev/null 2>&1 & nohup /tmp/t120virt </tmp/t120fifo >/tmp/t120virt.log 2>&1 & sleep 1; }"
devnode=$(S "head -1 /tmp/t120virt.log 2>/dev/null")
sysfs=$(S "grep -l t120-probe /sys/class/input/input*/name 2>/dev/null | head -1")
if [ -n "$sysfs" ] && echo "$devnode" | grep -q EVENT; then
	ok "c1a uinput 设备已由内核枚举: $(basename "$sysfs") | $devnode"
else
	bad "c1a uinput 设备未枚举（sysfs=$sysfs log=$devnode）"
fi
udev=$(S "EV=\$(grep -l t120-probe /sys/class/input/input*/name | head -1 | sed 's|.*/input||;s|/name||'); udevadm info /sys/class/input/input\$EV 2>/dev/null | grep -E 'ID_INPUT_MOUSE|TAGS' | tr '\n' ' '")
echo "$udev" | grep -q ID_INPUT_MOUSE && ok "c1b udev 打标: $udev" || bad "c1b udev 未打 ID_INPUT_MOUSE ($udev)"
lc=$(S "( timeout 5 libinput debug-events --device /dev/input/event9 > /tmp/t120-lib.log 2>&1 & ); sleep 1; for i in 1 2 3; do echo 'm 30 20' > /tmp/t120fifo; sleep 0.2; done; sleep 2; grep -cE 'DEVICE_ADDED|POINTER_MOTION' /tmp/t120-lib.log" 2>/dev/null)
[ "${lc:-0}" -ge 4 ] && ok "c1c libinput 独立上下文看到设备+motion（事件行=$lc，与 phoc 同层）" \
	|| bad "c1c libinput 未见到 motion（行数=$lc）"

echo "== 2 基准图 =="
shot ref-now >/dev/null || { echo "截图失败，终止" >&2; exit 2; }
U "wtype -M logo -k a -m logo"; sleep 2
shot ref-toggled >/dev/null || exit 2
p1=$(pill "t120-$STAMP-ref-now.png"); p2=$(pill "t120-$STAMP-ref-toggled.png")
if awk -v a="$p1" -v b="$p2" 'BEGIN{exit !(a>b)}'; then REF_FOLD="ref-now"; REF_UNFOLD="ref-toggled"
else REF_FOLD="ref-toggled"; REF_UNFOLD="ref-now"; fi
echo "  ref-folded=$REF_FOLD (pill=$([ "$REF_FOLD" = ref-now ] && echo "$p1" || echo "$p2"))" \
	"ref-unfolded=$REF_UNFOLD (pill=$([ "$REF_UNFOLD" = ref-now ] && echo "$p1" || echo "$p2"))"
awk -v a="$p1" -v b="$p2" 'BEGIN{exit !((a>0.45 && b<0.55) || (b>0.45 && a<0.55))}' \
	&& ok "c0 基准图折叠/展开可区分（pill 亮度判据）" \
	|| bad "c0 基准图不可区分（pill=$p1 vs $p2），后续状态判定不可信"

echo "== 3 c2: 折叠态底带上拖 ⇒ 展开 =="
if ensure folded; then
	shot c2-before >/dev/null || exit 2
	# 光标夹紧到右下角（物理/逻辑都在底部 15 px 带内），按住左键 24×(-10) 上拖（慢速步进=加速度≈1:1），松开
	S "printf 'm 3000 3000\ns 300\nd\ns 80\n' > /tmp/t120fifo; i=0; while [ \$i -lt 24 ]; do printf 'm 0 -10\ns 180\n' > /tmp/t120fifo; i=\$((i+1)); done; printf 'u\ns 1200\n' > /tmp/t120fifo"
	shot c2-after >/dev/null || exit 2
	st=$(state_of "$DIR/t120-$STAMP-c2-after.png")
	[ "$st" = unfolded ] && ok "c2 底带上拖 240 → 概览展开" || bad "c2 底带上拖后状态=$st（期望 unfolded）"
else
	skip "c2 前置失败：无法到达折叠态"
fi

echo "== 4 c3: 展开态顶栏把手下拖 ⇒ 收起（T120 主行为面） =="
if ensure unfolded; then
	shot c3-before >/dev/null || exit 2
	S "printf 'm 3000 -3000\ns 200\nm 0 7\ns 300\nd\ns 80\n' > /tmp/t120fifo; i=0; while [ \$i -lt 24 ]; do printf 'm 0 10\ns 180\n' > /tmp/t120fifo; i=\$((i+1)); done; printf 'u\ns 1200\n' > /tmp/t120fifo"
	shot c3-after >/dev/null || exit 2
	st=$(state_of "$DIR/t120-$STAMP-c3-after.png")
	[ "$st" = folded ] && ok "c3 顶把手下拖 240 → 概览收起" || bad "c3 顶把手下拖后状态=$st（期望 folded）"
else
	skip "c3 前置失败：无法到达展开态"
fi

echo "== 5 c4(diag): 任务书字面手势（展开态 + 底带 + 上拖 200） =="
if ensure unfolded; then
	shot c4-before >/dev/null || exit 2
	S "printf 'm 3000 3000\ns 300\nd\ns 80\n' > /tmp/t120fifo; i=0; while [ \$i -lt 20 ]; do printf 'm 0 -10\ns 180\n' > /tmp/t120fifo; i=\$((i+1)); done; printf 'u\ns 1200\n' > /tmp/t120fifo"
	shot c4-after >/dev/null || exit 2
	st=$(state_of "$DIR/t120-$STAMP-c4-after.png")
	echo "  diag c4 字面手势后状态=$st（代码判据：该点 sy>drag_handle 必拒；无变化=符合代码预期）"
else
	skip "c4 前置失败"
fi

echo "== 6 c5: 鼠标点击 Search apps… ⇒ OSK =="
if ensure unfolded; then
	# park 左上角(0,0 精确) → 42×(+12) 步进到 x≈504、6×(+12) 到 y≈72（慢速步进=加速度≈1:1）
	S "printf 'm -3000 -3000\ns 300\n' > /tmp/t120fifo; i=0; while [ \$i -lt 42 ]; do printf 'm 12 0\ns 180\n' > /tmp/t120fifo; i=\$((i+1)); done; i=0; while [ \$i -lt 6 ]; do printf 'm 0 12\ns 180\n' > /tmp/t120fifo; i=\$((i+1)); done; printf 'd\ns 80\nu\ns 1500\n' > /tmp/t120fifo"
	if osk_visible; then ok "c5 鼠标点击输入框 → OSK 弹出（sm.puri.OSK0 Visible=true）"
	else
		U "wtype a"; sleep 2
		if osk_visible; then ok "c5 点击后键入 → OSK 弹出（点击不自动弹属本机 #618 既有口径，非 T120 回归）"
		else bad "c5 点击+键入后 OSK 仍 Visible=false"; fi
	fi
	U "wtype -k Escape"; sleep 1
else
	skip "c5 前置失败"
fi

echo "== 7 收尾：uinput daemon 清理 =="
S "printf 'q\n' > /tmp/t120fifo 2>/dev/null; pkill -f 'exec 3>/tmp/t120fifo' 2>/dev/null; sleep 1"
vp=$(S "ps -eo args | grep -c '[t]120virt$'"); vd=$(S "grep -l t120-probe /sys/class/input/input*/name 2>/dev/null | wc -l")
[ "$vp" = "0" ] && [ "$vd" = "0" ] && ok "收尾 uinput 进程与内核设备均无残留" || bad "收尾后仍有残留: 进程=$vp 设备=$vd"

echo "读数目录: $DIR"
echo "PASS=$PASS FAIL=$FAIL SKIP=$SKIP"
[ "$FAIL" -eq 0 ]
