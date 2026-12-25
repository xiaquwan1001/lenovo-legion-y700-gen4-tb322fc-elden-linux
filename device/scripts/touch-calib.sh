#!/bin/bash
# touch-calib.sh — 触摸落点三点标定（T127 D2 / E5，r78）
#
# 用法：
#   device/scripts/touch-calib.sh --run          # 上机实测：TouchPoints 开 + uinput-touch 长按 + grim 取色块 bbox
#   device/scripts/touch-calib.sh --selftest     # 纯离线自检：内嵌实测读数，阳性公式残差 < 阈值、阴性镜像 > 阈值
#
# 原理（device/reports/input-sim-feasibility-r77-20261211.md §5 E5）：
#   1) busctl 开 phoc DebugControl TouchPoints ⇒ 屏上把每个触点画成 60×60 彩色圆块；
#   2) uinput-touch long-press X Y 4000（X,Y = 注入面板坐标）保持按下，期间 grim 连拍；
#   3) 与基线帧差分取最大 60×60 连通色块 = 触点物理 bbox，中心 = 实际物理落点；
#   4) ≥3 个不共线逻辑点 ⇒ 拟合 / 验证仿射，并做阴性对照（镜像符号写反残差必须显著更大）。
#
# r78 实测结论（2026-12-11，详 device/reports/t127-e5-calibration-r78-20261211.md）：
#   标定式 inject_x = mode_w − ly·s，inject_y = lx·s（= PITFALLS #895 公式，旧 t==90 支）；
#   阴性对照（旧 t==270 支 = 镜像符号写反）残差 ≥ 3721 px，判别比 > 600×。
#   ⚠ uinput-touch 默认 VS_W=1904 VS_H=3042（≠ 实际 3040，差 2px，在残差内，见报告）。
#
# 纪律：--run 全部命令过 device/scripts/device-lock.sh -w 900；只读 + 运行时 D-Bus 开关 + 输入注入；
#       不装包、不改件、不重启服务；产物只落 /tmp 与 device/out/touch-calib/。
set -uo pipefail
SELF=$(readlink -f "$0")
TAB=${TAB:-root@192.168.7.1}
LOCK=${LOCK:-scripts/device-lock.sh}
DEV_USER=${DEV_USER:-}
DEV_UID=${DEV_UID:-1001}
OUTDIR=${OUTDIR:-out/touch-calib}

# ---------------- 离线核心：给定读数（注入坐标 → 物理 bbox 中心）与几何，算正/负残差 ----------------
# 标定式（阳性）：物理落点 buffer = (inject_y·(W_b/SH), H_b − inject_x·(H_b/SW))，理论 = (s·lx, s·ly)
#   等价地：由注入坐标反解逻辑：lx = bx/s，ly = (SW − inject_x)/s；阳性预测 lx=Y/s，ly=(mw−X)/s。
# 阴性（镜像写反，旧 t==270 支）：lx = (mh − Y)/s，ly = X/s。
# 读数表 = r78 实测（E5，三点不共线；bbox 中心 = 差分最大 60×60 色块中心）：
#   inject(150,150) → buffer(147.5,1750.5)   inject(450,160) → buffer(159.5,1450.5)
#   inject(160,400) → buffer(399.5,1738.5)
MEASURED='150 150 147.5 1750.5 450 160 159.5 1450.5 160 400 399.5 1738.5'
GEOM='1904 3040 270 3'   # mode_w mode_h transform scale（wlr-randr 实读）
POS_THRESH=20            # 阳性残差阈值（物理 px；实测 ≤6，#769 的 <200 更宽松，这里取 20）
NEG_THRESH=1000          # 阴性残差必须超过（实测 ≥3721）

residuals() { # residuals <mode_w> <mode_h> <scale> <读数...>  → 每点一行 "pos_r neg_r"（物理 px）
	local mw=$1 mh=$2 s=$3; shift 3
	printf '%s\n' "$*" | awk -v mw="$mw" -v mh="$mh" -v s="$s" '
	{
		for (i = 1; i + 3 <= NF; i += 4) {
			X = $(i); Y = $(i+1); bx = $(i+2); by = $(i+3)
			lx = bx / s; ly = by / s          # 实测物理 → 逻辑（grim 帧与显示同向，r78 已证）
			pos_r = (fabs(Y / s - lx) + fabs((mw - X) / s - ly)) * s   # 阳性：X=mw−s·ly, Y=s·lx
			neg_r = (fabs((mh - Y) / s - lx) + fabs(X / s - ly)) * s   # 阴性：X=s·ly, Y=mh−s·lx
			printf "%.1f %.1f\n", pos_r, neg_r
		}
	}
	function fabs(v) { return v < 0 ? -v : v }'
}

selftest() {
	local rc=0 n=0
	echo "[touch-calib] 离线自检（几何 $GEOM；阈值 阳性<$POS_THRESH / 阴性>$NEG_THRESH）"
	local out pos neg
	out=$(residuals 1904 3040 3 $MEASURED) || { echo "FAIL  residuals 崩了"; return 1; }   # GEOM 第4字段才是 scale，这里显式传 mw mh scale
	while read -r pos neg; do
		n=$((n + 1))
		if awk -v p="$pos" -v t="$POS_THRESH" 'BEGIN { exit !(p < t) }'; then
			echo "PASS  点$n 阳性残差 $pos px < $POS_THRESH"
		else echo "FAIL  点$n 阳性残差 $pos px ≥ $POS_THRESH"; rc=1; fi
		if awk -v n_="$neg" -v t="$NEG_THRESH" 'BEGIN { exit !(n_ > t) }'; then
			echo "PASS  点$n 阴性（镜像写反）残差 $neg px > $NEG_THRESH"
		else echo "FAIL  点$n 阴性残差 $neg px ≤ $NEG_THRESH（标定无判别力）"; rc=1; fi
	done <<<"$out"
	# 判别力总闸：阴性最小值 / 阳性最大值 必须 > 100×
	local ratio
	ratio=$(printf '%s\n' "$out" | awk '{if($1>m)m=$1;if(n==""||$2<n)n=$2}END{printf "%.0f", n/m}')
	if [ "$ratio" -gt 100 ]; then echo "PASS  判别比 ${ratio}×（阴性/阳性）> 100×"
	else echo "FAIL  判别比 ${ratio}× ≤ 100×，标定无判别力"; rc=1; fi
	# 公式一致性：r78 标定式必须与 device-ctl touch_native 对同一几何给出同值（离线接缝）
	local conv want
	conv=$(DEVICE_CTL_GEOM="$GEOM" bash "$(dirname "$SELF")/device-ctl" --dry-run tap 560 405 2>/dev/null \
		| grep -o 'uinput-touch tap [0-9]* [0-9]*')
	want='uinput-touch tap 689 1680'
	if [ "$conv" = "$want" ]; then echo "PASS  与 device-ctl touch_native 一致（(560,405)→(689,1680)）"
	else echo "FAIL  device-ctl 换算漂移：'$conv' ≠ '$want'"; rc=1; fi
	[ "$rc" = 0 ] && echo "[touch-calib] selftest PASS ($((n * 2 + 2)) 项)" \
		|| echo "[touch-calib] selftest FAIL"
	return $rc
}

# ---------------- 上机实测（--run）----------------
rsh() { timeout -k 5 90 "$LOCK" -w 900 ssh "$TAB" "$1"; }
rcp() { timeout -k 5 90 "$LOCK" -w 900 scp "${TAB}:$1" "$2"; }

run_calib() {
	if [ -z "${DEV_USER:-}" ]; then
		DEV_USER=$(rsh "getent passwd 1001 2>/dev/null | cut -d: -f1" 2>/dev/null || true)
	fi
	[ -n "${DEV_USER:-}" ] || { echo "[touch-calib] 需 DEV_USER=<设备桌面用户>" >&2; return 2; }
	local p X Y f tag
	mkdir -p "$OUTDIR" || return 1
	echo "[touch-calib] 1/4 开 TouchPoints（运行时 D-Bus 开关，结束会复原）"
	rsh "su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; busctl --user set-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints b true'" || return 1
	echo "[touch-calib] 2/4 基线帧"
	rsh "su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; grim /tmp/tcal-base.png'" || return 1
	rcp /tmp/tcal-base.png "$OUTDIR/base.png" || return 1
	: >"$OUTDIR/readings.tsv"
	# 三点：不共线（逻辑布局 1013×634 内）；注入坐标 = 当下标定式算出的面板坐标 + 手动扰动
	for p in "50 50" "550 60" "60 400"; do
		set -- $p; X=$1; Y=$2
		tag="p${X}-${Y}"
		echo "[touch-calib] 3/4 注入 long-press ($X,$Y) 4000ms + 连拍"
		rsh "su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; /usr/local/bin/uinput-touch long-press $X $Y 4000' >/dev/null 2>&1 & sleep 1.6; su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; grim /tmp/tcal-a.png'; sleep 0.8; su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; grim /tmp/tcal-b.png'" || return 1
		rcp /tmp/tcal-a.png "$OUTDIR/$tag-a.png" || return 1
		rcp /tmp/tcal-b.png "$OUTDIR/$tag-b.png" || return 1
	done
	echo "[touch-calib] 4/4 关 TouchPoints（复原）"
	rsh "su - $DEV_USER -c 'export XDG_RUNTIME_DIR=/run/user/$DEV_UID; busctl --user set-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints b false'"
	echo "[touch-calib] 解 bbox（宿主 python3+PIL，与基线差分取 ≥300px 连通块中的 60×60 触点圆）"
	python3 - "$OUTDIR" <<'PY' || return 1
import sys, os
from PIL import Image
import numpy as np
from collections import deque
d = sys.argv[1]
base = np.asarray(Image.open(os.path.join(d, 'base.png')).convert('RGB'), dtype=np.int16)
rows = []
for tag in sorted({f[:-6] for f in os.listdir(d) if f.endswith('-a.png')}):
    for suf in ('a', 'b'):
        fp = os.path.join(d, f'{tag}-{suf}.png')
        if not os.path.exists(fp): continue
        im = np.asarray(Image.open(fp).convert('RGB'), dtype=np.int16)
        diff = (np.abs(im - base).sum(axis=2) > 90)
        seen = np.zeros_like(diff, bool); H, W = diff.shape
        best = None
        for yy in range(H):
            for xx in range(W):
                if diff[yy, xx] and not seen[yy, xx]:
                    q = deque([(yy, xx)]); seen[yy, xx] = True; pts = []
                    while q:
                        a, b = q.popleft(); pts.append((a, b))
                        for dy in (-1, 0, 1):
                            for dx in (-1, 0, 1):
                                na, nb = a + dy, b + dx
                                if 0 <= na < H and 0 <= nb < W and diff[na, nb] and not seen[na, nb]:
                                    seen[na, nb] = True; q.append((na, nb))
                    if 3000 <= len(pts) <= 4600 and (best is None or len(pts) > len(best)):
                        best = pts   # 触点圆 = 恰好 ~3600px 的连通块（60×60），别把涟漪等大块算进来
        if best is None:
            print(f'{tag}-{suf}: 无触点色块（不可检出）', file=sys.stderr); continue
        xs = [p_[1] for p_ in best]; ys = [p_[0] for p_ in best]
        cx = (min(xs) + max(xs)) / 2.0; cy = (min(ys) + max(ys)) / 2.0
        print(f'{tag}-{suf}: bbox x[{min(xs)}..{max(xs)}] y[{min(ys)}..{max(ys)}] center=({cx},{cy})', file=sys.stderr)
        rows.append((tag, suf, cx, cy))
# 注入坐标从 tag 解回（tag=p<X>-<Y>）
with open(os.path.join(d, 'readings.tsv'), 'w') as f:
    f.write('# inject_x inject_y phys_cx phys_cy\n')
    for tag, suf, cx, cy in rows:
        x, y = tag[1:].split('-')
        f.write(f'{x} {y} {cx} {cy}\n')
print(f'wrote {os.path.join(d, "readings.tsv")}（{len(rows)} 帧）', file=sys.stderr)
PY
	[ -s "$OUTDIR/readings.tsv" ] || { echo "touch-calib: 没解出任何触点色块 ⇒ 不可检出"; return 2; }
	echo "[touch-calib] 读数在 $OUTDIR/readings.tsv；把新读数填回 MEASURED 并重跑 --selftest 复核"
}

case "${1:-}" in
--selftest) selftest ;;
--run) run_calib ;;
*) echo "usage: $0 --run | --selftest" >&2; exit 2 ;;
esac
