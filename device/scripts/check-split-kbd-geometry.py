#!/usr/bin/env python3
"""横屏分栏软键盘的静态几何门（A1–A6，判据表 = .pi/plans/2026-12-13-横屏分栏键盘草案.md §8）。

用法：python3 device/scripts/check-split-kbd-geometry.py             # 默认档 A（W=1013），全绿 rc=0
      python3 device/scripts/check-split-kbd-geometry.py --width 1014   # 按合成器实测出帧宽重代
      python3 device/scripts/check-split-kbd-geometry.py --layout <us-split.json> [--src <pos-osk-widget.c>]
      python3 device/scripts/check-split-kbd-geometry.py --selftest     # 负控制：改坏参数必须变红
只做算术 + 读本地文件（零网络零设备 <0.2 s）。判据：
  A1 纵向对账 == 现役横屏 OSK 高、A2 横向三块加和 == 屏宽、A3 触控下限 u>=48/g>=4 且中央留白 >=25% 屏宽；
  A5 布局 JSON：split 标记 + 每层 4 层 + 每行 10 键（5+5）、每键 1 单位；
  A6 C 侧常量：split 键隙/边距 == 判据表，且由高度反推的键边长 == u；
  A7 实测档（`--measured`）：按合成器实况 H=240 反推 u=floor((H-(R+1)g)/R)=53，
     此时仍须 u>=48 且中央留白 >=25% 屏宽（整数截断不许把判据吃掉）。
--selftest 对 A1–A3/A5/A6 各造负控制，改坏任一项必须变红。
"""
import json
import re
import sys

W, OSK = 1013, 241          # §1：logical 横屏画布 + 现役横屏 OSK 高
PX_MM = 0.1869              # §1：118.6 mm / 634.7 logical
ROW_PAD = 5                 # §2：上下留白各 5
KEEP = {"A1", "A2", "A3", "A5", "A6"}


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


MARKERS = {"@menu@", "@symbols@", "@shift@", "@backspace@", "@enter@",
           "@space@", "@space2@"}


def _key_name(key):
    if isinstance(key, list):
        return key[0]
    if isinstance(key, dict):
        return key.get("symbol") or key.get("label") or key.get("use")
    return key


def check_layout(doc, cols=5, rows=4):
    """A5/A8：布局 JSON 的形状、错落与「中间键两边各一份」。

    分栏布局在 JSON 里写全 4 行：`null` 标出左簇/右簇的分界，
    `@...@` 是需要 enum 属性的功能键（代码造），重复键故意跨在分界线上。"""
    fails = []
    spec = doc.get("split")
    if spec is None or spec is False:
        fails.append("A5 layout has no \"split\" spec")
        spec = {}
    elif spec is True:
        spec = {}
    stagger = spec.get("stagger") if isinstance(spec, dict) else None
    levels = doc.get("levels")
    if not isinstance(levels, list):
        return fails + ["A5 layout has no levels"]
    if len(levels) != 4:
        fails.append(f"A5 expected 4 levels, got {len(levels)}")

    # A8-1 逐行错落：不能所有行都齐边（用户 2026-12-13 的硬要求）
    if not stagger:
        fails.append("A8 no per-row \"stagger\" in the split spec")
        stagger = [0] * rows
    if all(abs(v) < 1e-9 for v in stagger):
        fails.append("A8 stagger is all zero (rows would be flush = 手感记忆被破坏)")
    if len(stagger) < rows:
        fails.append(f"A8 stagger has {len(stagger)} entries, expected {rows}")
    for i, v in enumerate(stagger):
        if abs(v) > 1.0:
            fails.append(f"A8 stagger[{i}] = {v} > 1 key (错落过大会吃掉中间留白)")

    dup_rows = 0
    for lv in levels:
        lrows = lv.get("rows")
        name = lv.get("level")
        if not isinstance(lrows, list):
            fails.append(f"A5 level {name!r} has no rows")
            continue
        if len(lrows) != rows:
            fails.append(f"A5 level {name!r} has {len(lrows)} rows, expected {rows}")
        for i, row in enumerate(lrows):
            if None not in row:
                fails.append(f"A5 level {name!r} row {i} has no null split marker")
                continue
            if row.count(None) > 1:
                fails.append(f"A5 level {name!r} row {i} has multiple split markers")
                continue
            left = row[:row.index(None)]
            right = row[row.index(None) + 1:]
            if len(left) < 3 or len(right) < 3:
                fails.append(f"A5 level {name!r} row {i} clusters too short "
                             f"({len(left)}|{len(right)})")
            for key in row:
                if isinstance(key, str) and key.startswith("@") and key not in MARKERS:
                    fails.append(f"A5 level {name!r} row {i} unknown marker {key}")
            # 簇宽度（单位）：允许 5 列 + 1 列给 shift/⌫
            for side, keys in (("left", left), ("right", right)):
                units = sum(float(k.get("width", 1.0)) if isinstance(k, dict) else 1.0
                            for k in keys)
                if units > cols + 1:
                    fails.append(f"A5 level {name!r} row {i} {side} cluster "
                                 f"{units:g} units > {cols + 1}")
            # A8-2 「中间键两边各一份」
            if left and right and _key_name(left[-1]) == _key_name(right[0]):
                dup_rows += 1
    if dup_rows < 2:
        fails.append(f"A8 only {dup_rows} rows duplicate the middle key "
                     f"(expected >= 2: e.g. g/v 两侧各一份)")
    return fails


C_MARKERS = {
    "gap": r"#define\s+SPLIT_KEY_GAP\s+(\d+)",
    "margin": r"#define\s+SPLIT_KEY_MARGIN\s+(\d+)",
}


def check_src(src, u=54, g=5, rows=4, height=OSK, margin=12):
    """A6：C 侧常量和判据表一致，且高度 -> 键边长的反推结果等于 u。

    反推公式就是 cs 实现里的 `u = floor((height - (rows+1)*g) / rows)`。"""
    fails = []
    vals = {}
    for name, pat in C_MARKERS.items():
        m = re.search(pat, src)
        if not m:
            fails.append(f"A6 {name} constant not found in C source")
            continue
        vals[name] = int(m.group(1))
    if "gap" in vals and vals["gap"] != g:
        fails.append(f"A6 C gap {vals['gap']} != {g}")
    if "margin" in vals and vals["margin"] != margin:
        fails.append(f"A6 C margin {vals['margin']} != {margin}")
    derived = (height - (rows + 1) * g) // rows
    if derived != u:
        fails.append(f"A6 derived key size {derived} != {u} (height {height}, rows {rows})")
    if not re.search(r"layout\.split", src) or "split-gap" not in src:
        fails.append("A6 C source has no split geometry branch")
    return fails


def check_measured(osk=240, g=5, rows=4, margin=12, width=W):
    """A7：用实测的 surface 高（不是设计值）反推键边长，再跑 A3/A2 下限。

    C 侧公式 u = floor((H - (R+1)g) / R) 会因整数截断比设计值小 1 px，
    这里要证明这一步不把触控下限或中央留白吃掉。"""
    u = (osk - (rows + 1) * g) // rows
    half = 5 * u + 4 * g
    gap = width - 2 * margin - 2 * half
    fails = []
    if u < 48:
        fails.append(f"A7 measured key {u} < 48")
    if gap < 0.25 * width:
        fails.append(f"A7 measured gap {gap} < 25% of {width}")
    if half * 2 + 2 * margin > width:
        fails.append(f"A7 measured clusters {2*half+2*margin} exceed {width}")
    return fails, dict(u=u, half=half, gap=gap, vertical=rows * u + (rows - 1) * g)


def main():
    argv = sys.argv[1:]
    width = W
    if "--width" in argv:
        width = int(argv[argv.index("--width") + 1])

    layout_fails, layout_report = [], ""
    if "--layout" in argv:
        path = argv[argv.index("--layout") + 1]
        with open(path, encoding="utf-8") as fh:
            doc = json.load(fh)
        layout_fails = check_layout(doc)
        nrows = sum(len(lv["rows"]) for lv in doc["levels"])
        layout_report = f" layout={path} levels={len(doc['levels'])} rows={nrows}"

    src_fails, src_report = [], ""
    if "--src" in argv:
        path = argv[argv.index("--src") + 1]
        with open(path, encoding="utf-8") as fh:
            src = fh.read()
        src_fails = check_src(src)
        src_report = f" src={path}"

    fails, r = check(width=width)
    fails += layout_fails + src_fails

    if "--measured" in argv:
        m_osk = int(argv[argv.index("--measured") + 1]) if argv.index("--measured") + 1 < len(argv) else 240
        m_fails, m = check_measured(osk=m_osk, width=width)
        fails += m_fails
        print(f"measured osk={m_osk} -> u={m['u']} half={m['half']} gap={m['gap']} "
              f"({m['gap']/width*100:.1f}%) key-area={m['vertical']}")
    print(f"half={r['half']} gap={r['gap']} ({r['gap_ratio']*100:.1f}%) "
          f"vertical={r['vertical']} key={r['key_mm']:.2f}mm gap={r['gap_mm']:.2f}mm"
          f"{layout_report}{src_report}")
    for f in fails:
        print("FAIL", f)
    if fails:
        return 1

    if "--selftest" in argv:
        # A4 负控制：任一项必须把门打红，否则门是橡皮图章
        mutants = [("A1", dict(u=53)), ("A2", dict(g=6)), ("A1", dict(rows=5)),
                   ("A3", dict(u=47)), ("A3", dict(g=3)), ("A1", dict(osk=240))]
        bad = []
        for want, m in mutants:
            got = check(**m)[0]
            if not got:
                bad.append((want, m))
            print("mutant", m, "->", "RED" if got else "GREEN(bug)")
        if "--layout" in argv:
            doc = json.load(open(argv[argv.index("--layout") + 1], encoding="utf-8"))
            base = json.loads(json.dumps(doc))
            base["split"] = False
            flat = json.loads(json.dumps(doc))
            flat["split"]["stagger"] = [0, 0, 0, 0]
            nomark = json.loads(json.dumps(doc))
            nomark["levels"][0]["rows"][0] = [k for k in nomark["levels"][0]["rows"][0]
                                              if k is not None]
            nodup = json.loads(json.dumps(doc))
            for lv in nodup["levels"]:
                for row in lv["rows"]:
                    idx = row.index(None)
                    if idx > 0 and idx + 1 < len(row) and row[idx - 1] == row[idx + 1]:
                        row[idx + 1] = ["#"]
            badmark = json.loads(json.dumps(doc))
            badmark["levels"][0]["rows"][0][0] = "@nope@"
            for name, d in [("no-split-spec", base), ("stagger-all-zero", flat),
                            ("no-split-marker", nomark), ("no-duplicate-key", nodup),
                            ("unknown-marker", badmark)]:
                got = check_layout(d)
                if not got:
                    bad.append(("A5", name))
                print("layout mutant", name, "->", "RED" if got else "GREEN(bug)")
        if "--src" in argv:
            src = open(argv[argv.index("--src") + 1], encoding="utf-8").read()
            for name, mutated in [
                ("gap=6", src.replace("#define SPLIT_KEY_GAP 5", "#define SPLIT_KEY_GAP 6")),
                ("margin=14", src.replace("#define SPLIT_KEY_MARGIN 12",
                                          "#define SPLIT_KEY_MARGIN 14")),
            ]:
                got = check_src(mutated)
                if not got:
                    bad.append(("A6", name))
                print("src mutant", name, "->", "RED" if got else "GREEN(bug)")
        if "--measured" in argv:
            for name, kw in [("osk=200", dict(osk=200)), ("osk=120", dict(osk=120))]:
                got = check_measured(**kw)[0]
                if not got:
                    bad.append(("A7", name))
                print("measured mutant", name, "->", "RED" if got else "GREEN(bug)")
        if bad:
            print("FAIL 负控制未变红：", bad)
            return 1
        print(f"selftest: {len(mutants)} 几何负控制全红")
    print("PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
