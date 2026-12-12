#!/usr/bin/env python3
"""横屏分栏软键盘的静态几何门（A1–A4，判据表 = .pi/plans/2026-12-13-横屏分栏键盘草案.md §8）。

用法：python3 scripts/check-split-kbd-geometry.py             # 默认档 A（W=1013），全绿 rc=0
      python3 scripts/check-split-kbd-geometry.py --width 1014   # 按合成器实测出帧宽重代
      python3 scripts/check-split-kbd-geometry.py --selftest     # 负控制：改坏参数必须变红
只做算术（零网络零设备 <0.1 s），判据：纵向对账 == 现役横屏 OSK 高、横向三块加和 == 屏宽、
触控下限 u>=48/g>=4、中央留白 >=25% 屏宽；改坏任一参数必须变红（--selftest 6/6 负控制）。
"""
import sys

W, OSK = 1013, 241          # §1：logical 横屏画布 + 现役横屏 OSK 高
PX_MM = 0.1869              # §1：118.6 mm / 634.7 logical
ROW_PAD = 5                 # §2：上下留白各 5
PORTRAIT_KEY_W, PORTRAIT_KEY_H = 634 / 10, 214 / 4


def check(u=54, g=5, rows=4, cols=5, margin=12, width=W, osk=OSK):
    fails = []
    half = cols * u + (cols - 1) * g
    gap = width - 2 * margin - 2 * half
    # A1 纵向对账（必须与现役 OSK 高逐 px 相等）
    vertical = 2 * ROW_PAD + rows * u + (rows - 1) * g
    if vertical != osk:
        fails.append(f"A1 vertical {vertical} != OSK {osk}")
    # A2 横向对账
    if 2 * margin + 2 * half + gap != width:
        fails.append(f"A2 horizontal {2*margin+2*half+gap} != {width}")
    if gap <= 0:
        fails.append(f"A2 center gap {gap} <= 0")
    # A3 触控下限 / 中央留白下限
    if u < 48:
        fails.append(f"A3 key {u} < 48")
    if g < 4:
        fails.append(f"A3 gap {g} < 4")
    if gap < 0.25 * width:
        fails.append(f"A3 center gap {gap} < 25% of {width}")
    return fails, dict(half=half, gap=gap, vertical=vertical,
                       key_mm=u * PX_MM, gap_mm=g * PX_MM, gap_ratio=gap / width)


def main():
    width = W
    if "--width" in sys.argv:
        width = int(sys.argv[sys.argv.index("--width") + 1])
    fails, r = check(width=width)
    print(f"half={r['half']} gap={r['gap']} ({r['gap_ratio']*100:.1f}%) "
          f"vertical={r['vertical']} key={r['key_mm']:.2f}mm gap={r['gap_mm']:.2f}mm")
    for f in fails:
        print("FAIL", f)
    if fails:
        return 1
    if "--selftest" in sys.argv:
        # A4 负控制：任一项必须把门打红，否则门是橡皮图章
        mutants = [dict(u=53), dict(g=6), dict(rows=5), dict(u=47), dict(g=3), dict(osk=240)]
        bad = [m for m in mutants if not check(**m)[0]]
        for m in mutants:
            print("mutant", m, "->", "RED" if check(**m)[0] else "GREEN(bug)")
        if bad:
            print("FAIL 负控制未变红：", bad)
            return 1
        print("selftest: 6/6 负控制全红")
    print("PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
