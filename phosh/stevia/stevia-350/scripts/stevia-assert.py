#!/usr/bin/env python3
"""stevia-assert.py — split 键盘几何断言库（§4.2 / T1 判据）。

输入: keymap.json（stevia-geometry.py 产出）+ 期望单位网格（stevia-keymap.py 从 us-split.json 导出）。
判据（全部来自草案 §4.2/T1，容差以 u = 逻辑宽/声明宽 为单位）:
  - 键集合/行键数 == 模板（10/9/9/7，共 35）；行序自上而下；
  - 每键中心 x 与模板差 ≤ 0.20u；每键 fill bbox 完全落在屏内；
  - 簇边界：行首键左缘 vs 模板首键 units[0]·u ≤ 0.25u；行尾键右缘 vs 模板末键 units[1]·u ≤ 0.25u；
  - 中央 spring 实测宽 7u ± 0.25u 且中心对模板中心 ≤ 0.25u；
  - 双 space 各 2u ± 0.25u 且关于 W/2 对称（|cL+cR-W| ≤ 0.15u）；
  - 任意两键 bbox 不相交；4 行 y 带互不重叠、行高一致（±15%）；横屏行距 ≈ u（±0.25u）；
  - 逻辑盒与 wlr mode/transform 一致（当 keymap 带 mode/transform 时）。

用法:
  python3 stevia-assert.py geometry --keymap keymap.json [--layout PATH]
  python3 stevia-assert.py --selftest
"""
import argparse
import copy
import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def _load_keymap_mod():
    spec = importlib.util.spec_from_file_location("stevia_keymap", HERE / "stevia-keymap.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


KM = _load_keymap_mod()

TOL_CENTER_U = 0.20
TOL_EDGE_U = 0.25
TOL_SPRING_U = 0.25
TOL_SPACE_U = 0.25
TOL_SYMMETRY_U = 0.15
TOL_ROW_HEIGHT_REL = 0.15
TOL_LAND_PITCH_U = 0.25
TOL_BOX_LOGICAL = 1.0


def _get(k, path, default=None):
    cur = k
    for p in path:
        if not isinstance(cur, dict) or p not in cur:
            return default
        cur = cur[p]
    return cur


def check_geometry(tmpl: dict, keymap: dict) -> tuple[list[str], dict]:
    fails = []
    metrics = {}
    lw = float(keymap.get("logical_w", 0))
    lh = float(keymap.get("logical_h", 0))
    layout_w = float(tmpl["layout_width"])
    if lw <= 0 or lh <= 0:
        return ["keymap 缺 logical_w/logical_h"], metrics
    u = lw / layout_w
    metrics["u"] = round(u, 4)
    keys = keymap.get("keys", {})
    want_ids = tmpl["key_order"]
    missing = [k for k in want_ids if k not in keys]
    extra = [k for k in keys if k not in tmpl["keys"]]
    if missing:
        fails.append(f"缺键 {missing}")
    if extra:
        fails.append(f"多出未知键 {extra}")
    if missing or extra:
        return fails, metrics

    rows_m = keymap.get("rows", [])
    if len(rows_m) != len(tmpl["rows"]):
        fails.append(f"检出 {len(rows_m)} 行，期望 {len(tmpl['rows'])} 行")
    for i, (r_t, r_m) in enumerate(zip(tmpl["rows"], rows_m)):
        if r_m.get("keys") != r_t["keys"]:
            fails.append(f"row{i} 键序不符: got={r_m.get('keys')} want={r_t['keys']}")
        if r_m.get("count") != r_t["count"]:
            fails.append(f"row{i} 键数 {r_m.get('count')} != {r_t['count']}")

    # 逐键：屏内 + 中心 x 对齐模板
    max_center_err = 0.0
    for kid in want_ids:
        km = keys[kid]
        b = km.get("logical_bbox") or {}
        try:
            x0, y0, x1, y1 = float(b["x0"]), float(b["y0"]), float(b["x1"]), float(b["y1"])
        except (KeyError, TypeError, ValueError):
            fails.append(f"{kid}: 缺 logical_bbox")
            continue
        if x0 < -0.05 or y0 < -0.05 or x1 > lw + 0.05 or y1 > lh + 0.05:
            fails.append(f"{kid}: bbox 裁切/越界 ({x0:.2f},{y0:.2f})-({x1:.2f},{y1:.2f}) / ({lw:.2f}x{lh:.2f})")
        c = km.get("logical_center") or {}
        if "x" not in c:
            fails.append(f"{kid}: 缺 logical_center")
            continue
        u_t = tmpl["keys"][kid]["units"]
        want_cx = (u_t[0] + u_t[1]) / 2.0 * u
        err = abs(float(c["x"]) - want_cx)
        max_center_err = max(max_center_err, err)
        if err > TOL_CENTER_U * u:
            fails.append(f"{kid}: 中心 x={float(c['x']):.2f} 期望 {want_cx:.2f}（差 {err/u:.3f}u > {TOL_CENTER_U}u）")
    metrics["max_center_err_u"] = round(max_center_err / u, 4)

    # 簇边界（行首/行尾 fill 边 vs 模板 units 边界）
    for i, r_t in enumerate(tmpl["rows"]):
        if i >= len(rows_m):
            break
        ks = r_t["keys"]
        if not ks:
            continue
        first, last = tmpl["keys"][ks[0]], tmpl["keys"][ks[-1]]
        bf = keys[ks[0]]["logical_bbox"]
        bl = keys[ks[-1]]["logical_bbox"]
        left_err = abs(float(bf["x0"]) - first["units"][0] * u)
        right_err = abs(float(bl["x1"]) - last["units"][1] * u)
        if left_err > TOL_EDGE_U * u:
            fails.append(f"row{i} 左簇边界 {bf['x0']:.2f} vs {first['units'][0]*u:.2f}（差 {left_err/u:.3f}u）")
        if right_err > TOL_EDGE_U * u:
            fails.append(f"row{i} 右簇边界 {bl['x1']:.2f} vs {last['units'][1]*u:.2f}（差 {right_err/u:.3f}u）")

    # 中央 spring 宽/居中 + 双 space 宽/对称
    spring_w = {}
    for i, r_t in enumerate(tmpl["rows"]):
        sp = r_t.get("spring")
        if not sp:
            continue
        left = [k for k in r_t["keys"] if tmpl["keys"][k]["units"][1] <= sp["units"][0] + 1e-6]
        right = [k for k in r_t["keys"] if tmpl["keys"][k]["units"][0] >= sp["units"][1] - 1e-6]
        if not left or not right:
            fails.append(f"row{i}: 模板缺 spring 两侧键")
            continue
        lb = keys[left[-1]]["logical_bbox"]
        rb = keys[right[0]]["logical_bbox"]
        gap = float(rb["x0"]) - float(lb["x1"])
        want = (sp["units"][1] - sp["units"][0]) * u
        spring_w[i] = round(gap, 2)
        if abs(gap - want) > TOL_SPRING_U * u:
            fails.append(f"row{i} spring 宽 {gap:.2f} 期望 {want:.2f}（差 {abs(gap-want)/u:.3f}u）")
        c_meas = (float(lb["x1"]) + float(rb["x0"])) / 2.0
        c_want = (sp["units"][0] + sp["units"][1]) / 2.0 * u
        if abs(c_meas - c_want) > TOL_SPRING_U * u:
            fails.append(f"row{i} spring 中心 {c_meas:.2f} 期望 {c_want:.2f}")
    metrics["spring_width_logical"] = spring_w

    # 双 space
    if "spaceL" in keys and "spaceR" in keys:
        wL = float(keys["spaceL"]["logical_bbox"]["x1"]) - float(keys["spaceL"]["logical_bbox"]["x0"])
        wR = float(keys["spaceR"]["logical_bbox"]["x1"]) - float(keys["spaceR"]["logical_bbox"]["x0"])
        for name, w in (("spaceL", wL), ("spaceR", wR)):
            if abs(w - 2.0 * u) > TOL_SPACE_U * u:
                fails.append(f"{name} 宽 {w:.2f} 期望 2u={2*u:.2f}（差 {abs(w-2*u)/u:.3f}u）")
        cL = float(keys["spaceL"]["logical_center"]["x"])
        cR = float(keys["spaceR"]["logical_center"]["x"])
        if abs(cL + cR - lw) > TOL_SYMMETRY_U * u:
            fails.append(f"双 space 关于 W/2 不对称: cL+cR={cL+cR:.2f} W={lw:.2f}（差 {abs(cL+cR-lw)/u:.3f}u）")
        metrics["space_width_logical"] = [round(wL, 2), round(wR, 2)]
        metrics["space_symmetry_err_u"] = round(abs(cL + cR - lw) / u, 4)

    # 任意两键 bbox 不重叠
    ids = [k for k in want_ids if k in keys]
    for a in range(len(ids)):
        ba = keys[ids[a]]["logical_bbox"]
        for b in range(a + 1, len(ids)):
            bb = keys[ids[b]]["logical_bbox"]
            ox = min(float(ba["x1"]), float(bb["x1"])) - max(float(ba["x0"]), float(bb["x0"]))
            oy = min(float(ba["y1"]), float(bb["y1"])) - max(float(ba["y0"]), float(bb["y0"]))
            if ox > 0.05 and oy > 0.05:
                fails.append(f"键重叠: {ids[a]} 与 {ids[b]}（{ox:.2f}x{oy:.2f} logical）")
                break

    # 纵向：行序/不重叠/行高一致/横屏行距 ≈u
    if len(rows_m) == len(tmpl["rows"]) and rows_m:
        prev_y1 = None
        heights = []
        cys = []
        for i, r_m in enumerate(rows_m):
            try:
                y0, y1, cy = float(r_m["y0"]), float(r_m["y1"]), float(r_m["cy"])
            except (KeyError, TypeError, ValueError):
                fails.append(f"row{i}: keymap rows 缺 y0/y1/cy")
                break
            if y1 <= y0:
                fails.append(f"row{i}: 行高 <=0 ({y0:.2f}..{y1:.2f})")
            if prev_y1 is not None and y0 < prev_y1 - 0.05:
                fails.append(f"row{i}: 行带与上一行重叠（{y0:.2f} < {prev_y1:.2f}）")
            prev_y1 = y1
            heights.append(y1 - y0)
            cys.append(cy)
        if len(heights) == len(rows_m) and heights:
            hmax, hmin, hmed = max(heights), min(heights), sorted(heights)[len(heights) // 2]
            if hmed > 0 and (hmax - hmin) / hmed > TOL_ROW_HEIGHT_REL + 1e-6:
                fails.append(f"行高不一致: {heights}（容差 ±{TOL_ROW_HEIGHT_REL:.0%}）")
            metrics["row_heights_logical"] = [round(h, 2) for h in heights]
            trans = keymap.get("transform")
            if trans in (90, 270):
                pitch = (cys[-1] - cys[0]) / (len(cys) - 1)
                metrics["row_pitch_logical"] = round(pitch, 3)
                if abs(pitch - u) > TOL_LAND_PITCH_U * u:
                    fails.append(f"横屏行距 {pitch:.2f} 期望 ≈u={u:.2f}（差 {abs(pitch-u)/u:.3f}u）")

    # 逻辑盒 vs wlr mode/transform
    mode = keymap.get("mode")
    trans = keymap.get("transform")
    scale = keymap.get("scale")
    if mode and trans is not None and scale:
        mw, mh = float(mode[0]), float(mode[1])
        s = float(scale)
        if trans in (90, 270):
            want_lw, want_lh = mh / s, mw / s
        else:
            want_lw, want_lh = mw / s, mh / s
        if abs(lw - want_lw) > TOL_BOX_LOGICAL or abs(lh - want_lh) > TOL_BOX_LOGICAL:
            fails.append(
                f"逻辑盒 {lw:.2f}x{lh:.2f} != mode/transform 期望 {want_lw:.2f}x{want_lh:.2f}"
                f"（mode {mw:.0f}x{mh:.0f} t={trans} s={s}）")
        metrics["logical_box"] = [round(lw, 2), round(lh, 2)]

    return fails, metrics


def _synthetic_keymap(tmpl: dict) -> dict:
    """按模板生成一个完美 keymap（填充分隔 margin 0.05u，行高 0.9u、行距 u）。"""
    lw, lh = 950.23, 595.15
    u = lw / tmpl["layout_width"]
    scale = 3.199219
    keys = {}
    rows = []
    top = 358.0
    for r_t in tmpl["rows"]:
        r = r_t["row"]
        y0 = top + r * u + 0.05 * u
        y1 = top + (r + 1) * u - 0.05 * u
        cy = (y0 + y1) / 2.0
        for kid in r_t["keys"]:
            ks = tmpl["keys"][kid]
            x0 = ks["units"][0] * u + 0.05 * u
            x1 = ks["units"][1] * u - 0.05 * u
            keys[kid] = {
                "id": kid,
                "row": r,
                "units": ks["units"],
                "label": ks["label"],
                "symbols": ks["symbols"],
                "logical_center": {"x": (x0 + x1) / 2.0, "y": cy},
                "logical_bbox": {"x0": x0, "y0": y0, "x1": x1, "y1": y1},
            }
        rows.append({"row": r, "count": len(r_t["keys"]), "keys": list(r_t["keys"]),
                     "y0": y0, "y1": y1, "cy": cy})
    return {
        "png": {"w": 3040, "h": 1904},
        "scale": scale,
        "transform": 270,
        "mode": [1904, 3040],
        "logical_w": lw,
        "logical_h": lh,
        "rows": rows,
        "keys": keys,
    }


def selftest() -> int:
    tmpl = KM.get_template()
    fails_n, total = 0, 0

    def expect(cond, name, detail=""):
        nonlocal fails_n, total
        total += 1
        if cond:
            print(f"[selftest] {name} PASS")
        else:
            fails_n += 1
            print(f"[selftest] {name} FAIL {detail}")

    good = _synthetic_keymap(tmpl)
    fails, metrics = check_geometry(tmpl, good)
    expect(not fails, "positive-synthetic-keymap", str(fails[:3]))

    # 阴性 1：中心偏 0.5u
    m = copy.deepcopy(good)
    m["keys"]["q"]["logical_center"]["x"] += 0.5 * (950.23 / 17)
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("q: 中心" in x for x in f), "negative-center-shift-0.5u", str(f[:2]))

    # 阴性 2：整体镜像（x -> W - x）
    m = copy.deepcopy(good)
    for kid, km in m["keys"].items():
        b = km["logical_bbox"]
        b["x0"], b["x1"] = 950.23 - b["x1"], 950.23 - b["x0"]
        km["logical_center"]["x"] = (b["x0"] + b["x1"]) / 2.0
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("中心" in x for x in f), "negative-mirrored", str(f[:2]))

    # 阴性 3：缺一行（裁切底部 1 行）
    m = copy.deepcopy(good)
    for kid in tmpl["rows"][3]["keys"]:
        m["keys"].pop(kid, None)
    m["rows"] = m["rows"][:3]
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("缺键" in x for x in f), "negative-missing-row", str(f[:2]))

    # 阴性 4：spaceL 缩成 1.5u（不对称）
    m = copy.deepcopy(good)
    b = m["keys"]["spaceL"]["logical_bbox"]
    b["x1"] = b["x0"] + 1.5 * (950.23 / 17)
    m["keys"]["spaceL"]["logical_center"]["x"] = (b["x0"] + b["x1"]) / 2.0
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("spaceL 宽" in x for x in f), "negative-space-width", str(f[:2]))

    # 阴性 5：错误朝向（transform 0 但对横屏帧逻辑盒）
    m = copy.deepcopy(good)
    m["transform"] = 0
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("逻辑盒" in x for x in f), "negative-wrong-orientation", str(f[:2]))

    # 阴性 6：键被裁出屏（行下移）
    m = copy.deepcopy(good)
    for kid in tmpl["rows"][3]["keys"]:
        b = m["keys"][kid]["logical_bbox"]
        b["y0"] += 100
        b["y1"] += 100
        m["keys"][kid]["logical_center"]["y"] += 100
    f, _ = check_geometry(tmpl, m)
    expect(len(f) > 0 and any("裁切" in x or "重叠" in x for x in f), "negative-clipped-out", str(f[:2]))

    print(f"[stevia-assert] {'FAIL' if fails_n else 'PASS'} ({total - fails_n}/{total})")
    return 1 if fails_n else 0


def main() -> int:
    ap = argparse.ArgumentParser(description="split 键盘几何断言")
    sub = ap.add_subparsers(dest="cmd")
    g = sub.add_parser("geometry")
    g.add_argument("--keymap", required=True)
    g.add_argument("--layout", default=None)
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    if args.cmd != "geometry":
        ap.print_help()
        return 2
    tmpl = KM.get_template(args.layout)
    keymap = json.loads(Path(args.keymap).read_text(encoding="utf-8"))
    fails, metrics = check_geometry(tmpl, keymap)
    for f in fails:
        print(f"[assert-FAIL] {f}")
    if not fails:
        print(f"[stevia-assert] PASS metrics={json.dumps(metrics, ensure_ascii=False)}")
        return 0
    print(f"[stevia-assert] FAIL ({len(fails)} 项)")
    return 1


if __name__ == "__main__":
    sys.exit(main())
