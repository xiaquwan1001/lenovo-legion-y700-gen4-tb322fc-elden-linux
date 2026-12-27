#!/usr/bin/env python3
"""stevia-geometry.py — 从 grim 帧量测 split 键位几何 → keymap.json + 期望几何断言。

主路（P0，草案 §4.2）：
  1) 在帧下半屏用 Otsu 自适应灰度阈值（不写死深色主题常量）定位键 fill 行带；
  2) 每行按列 fill 覆盖找键盒，校验行键数 10/9/9/7；
  3) 键盒中心/边界 → 逻辑坐标（logical = png_px / scale），与 us-split.json 单位网格模板比对；
  4) 输出 keymap.json：key_id -> {row, units, label, symbols, logical_center, logical_bbox}；
  5) 判不过时 fail-with-sample（打印阈值/行带/段数），不静默出空表。

用法:
  python3 stevia-geometry.py <frame.png> [--scale S] [--transform T] [--mode WxH]
                             [--layout PATH] [--out keymap.json]
  python3 stevia-geometry.py --selftest --frame <frame.png> [--scale S] [--transform T] [--mode WxH]
  # 离线自证：既有横屏帧 07-split-selected.png 阳性 PASS；裁一行/镜像/错朝向阴性必红
"""
import argparse
import copy
import importlib.util
import json
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
DEFAULT_FRAME = (
    ROOT / "phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226"
    / "screenshots/07-split-selected.png"
)
DEFAULT_SCALE = 3.199219
DEFAULT_TRANSFORM = 270
DEFAULT_MODE = (1904, 3040)


def _load(name, filename):
    spec = importlib.util.spec_from_file_location(name, HERE / filename)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


KM = _load("stevia_keymap", "stevia-keymap.py")
SA = _load("stevia_assert", "stevia-assert.py")


class GeometryError(Exception):
    pass


def otsu_threshold(vals):
    import numpy as np
    hist, _ = np.histogram(vals, bins=256, range=(0, 256))
    total = vals.size
    if total == 0:
        raise GeometryError("空帧")
    sum_all = float((np.arange(256) * hist).sum())
    sum_b, w_b, best, thr = 0.0, 0.0, -1.0, 0
    for i in range(256):
        w_b += float(hist[i])
        if w_b == 0:
            continue
        w_f = total - w_b
        if w_f == 0:
            break
        sum_b += i * float(hist[i])
        m_b = sum_b / w_b
        m_f = (sum_all - sum_b) / w_f
        var = w_b * w_f * (m_b - m_f) ** 2
        if var > best:
            best, thr = var, i
    return thr


def detect_rows(img_arr, tmpl):
    """返回 (rows, meta)；rows[i] = {"row": i, "y0", "y1", "segs": [(x0,x1)...]}。"""
    import numpy as np
    h, w, _ = img_arr.shape
    g = img_arr.mean(axis=2)
    # 键 fill 以中性灰为主：Otsu 阈值只在“中性且非纯白”像素上统计（portrait 实测洋红靶子输入框/
    # 青绿壁纸会把阈值从 72 抬到 83，把功能键 fill 落到阈值下）；is_fill 仍按 g>thr 全场取（绿色
    # enter 键是高饱和但必须计入），非键盘亮带由下方 min_row_keys 过滤。
    chroma = img_arr.max(axis=2).astype("int16") - img_arr.min(axis=2).astype("int16")
    neutral = (chroma < 25) & (g < 230)
    ybase = int(h * 0.5)
    lower = g[ybase:, :][neutral[ybase:, :]]
    if lower.size == 0 or float(lower.std()) < 1.0:
        raise GeometryError(f"下半屏中性像素方差过小（n={lower.size}），无法分割键 fill")
    thr = otsu_threshold(lower.astype("float64"))
    is_fill = g > thr
    row_has = is_fill[ybase:, :].any(axis=1)
    ys = np.where(row_has)[0] + ybase
    if ys.size == 0:
        raise GeometryError(f"下半屏无 fill 像素（Otsu thr={thr}）")
    bands = []
    s = prev = int(ys[0])
    for y in ys[1:]:
        y = int(y)
        if y - prev > 5:
            bands.append((s, prev))
            s = y
        prev = y
    bands.append((s, prev))
    min_band_h = max(20, int(0.02 * h))
    min_seg_w = max(10, int(0.01 * w))
    merge_gap = max(2, int(0.0015 * w))
    min_row_keys = min(int(r["count"]) for r in tmpl["rows"])
    rows = []
    sample = []
    for (y0, y1) in bands:
        if y1 - y0 + 1 < min_band_h:
            continue
        inset = max(1, min(4, (y1 - y0) // 4))
        frac = is_fill[y0 + inset:y1 - inset + 1, :].mean(axis=0)
        on = frac > 0.5
        segs, start = [], None
        for x in range(w):
            if on[x] and start is None:
                start = x
            elif not on[x] and start is not None:
                if x - start >= min_seg_w:
                    segs.append([start, x - 1])
                start = None
        if start is not None and w - start >= min_seg_w:
            segs.append([start, w - 1])
        merged = []
        for seg in segs:
            if merged and seg[0] - merged[-1][1] - 1 <= merge_gap:
                merged[-1][1] = seg[1]
            else:
                merged.append(seg)
        sample.append({"y0": y0, "y1": y1, "nseg": len(merged)})
        if not merged:
            continue
        # 背景亮带过滤（portrait 青绿壁纸实测 2 段亮带混入下半屏）：split 每行至少
        # min_row_keys=7 键（row3=7），段数更少的亮带不是键行。整行真缺陷少键时该行被
        # 滤掉 ⇒ 行数 <4 仍 FAIL，不放松行键数断言。
        if len(merged) < min_row_keys:
            continue
        rows.append({"row": len(rows), "y0": y0, "y1": y1, "segs": [tuple(s) for s in merged]})
    if len(rows) != len(tmpl["rows"]):
        raise GeometryError(
            f"检出 {len(rows)} 条键行带，期望 {len(tmpl['rows'])} 条"
            f"（Otsu thr={thr}；bands={sample}）")
    for r, r_t in zip(rows, tmpl["rows"]):
        if len(r["segs"]) != r_t["count"]:
            raise GeometryError(
                f"row{r['row']} 检出 {len(r['segs'])} 键，期望 {r_t['count']}"
                f"（Otsu thr={thr}；segs={r['segs']}）")
    meta = {"threshold": int(thr), "png": [w, h], "bands": sample}
    return rows, meta


def build_keymap(frame_path, scale, transform, mode, tmpl, layout_path=None):
    from PIL import Image
    import numpy as np
    img = Image.open(frame_path).convert("RGB")
    arr = np.array(img)
    h, w, _ = arr.shape
    rows_px, meta = detect_rows(arr, tmpl)
    keys = {}
    rows_out = []
    for r_t, r_px in zip(tmpl["rows"], rows_px):
        y0l, y1l = r_px["y0"] / scale, (r_px["y1"] + 1) / scale
        cyl = (r_px["y0"] + r_px["y1"]) / 2.0 / scale
        row_keys = []
        for kid, (x0, x1) in zip(r_t["keys"], r_px["segs"]):
            ks = tmpl["keys"][kid]
            bx0, bx1 = x0 / scale, (x1 + 1) / scale
            cx = (x0 + x1) / 2.0 / scale
            keys[kid] = {
                "id": kid,
                "row": r_t["row"],
                "units": ks["units"],
                "label": ks["label"],
                "symbols": ks["symbols"],
                "logical_center": {"x": round(cx, 3), "y": round(cyl, 3)},
                "logical_bbox": {
                    "x0": round(bx0, 3), "y0": round(y0l, 3),
                    "x1": round(bx1, 3), "y1": round(y1l, 3),
                },
                "png_bbox": [int(x0), int(r_px["y0"]), int(x1 + 1), int(r_px["y1"] + 1)],
            }
            row_keys.append(kid)
        rows_out.append({
            "row": r_t["row"],
            "count": len(row_keys),
            "keys": row_keys,
            "y0": round(y0l, 3),
            "y1": round(y1l, 3),
            "cy": round(cyl, 3),
        })
    keymap = {
        "frame": str(frame_path),
        "png": {"w": w, "h": h},
        "scale": float(scale),
        "transform": int(transform) if transform is not None else None,
        "mode": list(mode) if mode else None,
        "logical_w": round(w / scale, 3),
        "logical_h": round(h / scale, 3),
        "layout_name": tmpl["layout_name"],
        "layout_width": tmpl["layout_width"],
        "detection": meta,
        "rows": rows_out,
        "keys": keys,
    }
    fails, metrics = SA.check_geometry(tmpl, keymap)
    keymap["geometry_assertions"] = {"pass": not fails, "failures": fails, "metrics": metrics}
    return keymap, fails


def parse_mode(s):
    if not s:
        return None
    parts = s.lower().replace(",", "x").split("x")
    if len(parts) != 2:
        raise ValueError(f"--mode 要 WxH，得到 {s!r}")
    return (int(parts[0]), int(parts[1]))


def selftest(frame, scale, transform, mode, layout) -> int:
    tmpl = KM.get_template(layout)
    fails_n, total = 0, 0

    def expect(cond, name, detail=""):
        nonlocal fails_n, total
        total += 1
        if cond:
            print(f"[selftest] {name} PASS")
        else:
            fails_n += 1
            print(f"[selftest] {name} FAIL {detail}")

    frame = Path(frame)
    if not frame.is_file():
        print(f"[stevia-geometry] selftest 缺帧: {frame}", file=sys.stderr)
        return 2
    # 阳性：既有横屏帧 07-split-selected.png
    try:
        km, fails = build_keymap(frame, scale, transform, mode, tmpl, layout)
    except GeometryError as e:
        expect(False, "positive-detect-07-frame", str(e))
        km, fails = None, ["compare-error"]
    if km is not None:
        expect(not fails, "positive-assert-07-frame", str(fails[:3]))
        expect(len(km["keys"]) == 35, "positive-35-keys", str(len(km["keys"])))
        # 与既有 logs/03-geometry.log 实测读数对账（取填充盒中心，容差 1.0 logical）
        log_centers = {"q": 27.4, "a": 54.4, "shift": 41.4, "v": 278.5,
                       "m": 837.5, "backspace": 907.6, "spaceR": 725.5, "enter": 893.5}
        diffs = {k: abs(km["keys"][k]["logical_center"]["x"] - v)
                 for k, v in log_centers.items()}
        worst = max(diffs, key=diffs.get)
        expect(diffs[worst] <= 1.0, "cross-check-03-geometry-log",
               f"worst {worst} diff={diffs[worst]:.3f} logical")
        m = km["geometry_assertions"]["metrics"]
        print(f"  [info] u={m.get('u')} spring={m.get('spring_width_logical')} "
              f"spaces={m.get('space_width_logical')} pitch={m.get('row_pitch_logical')}")

    # 阴性 1：裁掉底部 1 行 → 必红
    from PIL import Image, ImageOps
    with tempfile.TemporaryDirectory(prefix="stevia-geom-selftest.") as td:
        im = Image.open(frame).convert("RGB")
        w, h = im.size
        cropped = im.crop((0, 0, w, int(h * 0.80)))
        p1 = Path(td) / "crop-bottom-row.png"
        cropped.save(p1)
        try:
            _, f1 = build_keymap(p1, scale, transform, mode, tmpl, layout)
            expect(bool(f1), "negative-crop-bottom-row-red", f"fails={f1[:2]}")
        except GeometryError as e:
            expect(True, "negative-crop-bottom-row-red")
            print(f"  [info] crop red: {str(e)[:120]}")

        # 阴性 2：左右镜像 → 中心/边界/对称必红
        mirrored = ImageOps.mirror(im)
        p2 = Path(td) / "mirrored.png"
        mirrored.save(p2)
        try:
            _, f2 = build_keymap(p2, scale, transform, mode, tmpl, layout)
            expect(bool(f2), "negative-mirrored-red", "镜像帧居然通过断言")
        except GeometryError:
            expect(True, "negative-mirrored-red")

        # 阴性 3：错误朝向模板（transform 0 对横屏帧）
        try:
            _, f3 = build_keymap(frame, scale, 0, mode, tmpl, layout)
            expect(any("逻辑盒" in x for x in f3), "negative-wrong-orientation-red",
                   str(f3[:2]))
        except GeometryError:
            expect(True, "negative-wrong-orientation-red")

        # 阴性 4：错位 1u 模板（把模板整体右移 1u 后对同一帧断言必红）
        bad_tmpl = copy.deepcopy(tmpl)
        for k in bad_tmpl["keys"].values():
            k["units"] = [u + 1.0 for u in k["units"]]
        km_main = km if km is not None else None
        if km_main is not None:
            fb, _ = SA.check_geometry(bad_tmpl, km_main)
            expect(bool(fb), "negative-shifted-template-1u-red", "错位模板未报红")

    print(f"[stevia-geometry] {'FAIL' if fails_n else 'PASS'} ({total - fails_n}/{total})")
    return 1 if fails_n else 0


def main() -> int:
    ap = argparse.ArgumentParser(description="grim 帧 -> split keymap.json + 几何断言")
    ap.add_argument("frame", nargs="?", default=None, help="grim 帧 PNG")
    ap.add_argument("--frame", dest="frame_opt", default=None, help="grim 帧 PNG（同位置参数）")
    ap.add_argument("--scale", type=float, default=DEFAULT_SCALE)
    ap.add_argument("--transform", type=int, default=DEFAULT_TRANSFORM)
    ap.add_argument("--mode", default=f"{DEFAULT_MODE[0]}x{DEFAULT_MODE[1]}")
    ap.add_argument("--layout", default=None)
    ap.add_argument("--out", default=None)
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.frame is None:
        args.frame = args.frame_opt
    try:
        mode = parse_mode(args.mode)
    except ValueError as e:
        print(f"stevia-geometry: {e}", file=sys.stderr)
        return 2
    if args.selftest:
        frame = args.frame or str(DEFAULT_FRAME)
        return selftest(frame, args.scale, args.transform, mode, args.layout)
    if not args.frame:
        ap.print_help()
        return 2
    tmpl = KM.get_template(args.layout)
    try:
        km, fails = build_keymap(args.frame, args.scale, args.transform, mode, tmpl, args.layout)
    except GeometryError as e:
        print(f"[stevia-geometry] FAIL detect: {e}")
        return 1
    if args.out:
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.out).write_text(json.dumps(km, ensure_ascii=False, indent=2) + "\n",
                                  encoding="utf-8")
    for f in fails:
        print(f"[geometry-FAIL] {f}")
    m = km["geometry_assertions"]["metrics"]
    if not fails:
        print(f"[stevia-geometry] PASS keys={len(km['keys'])} u={m.get('u')} "
              f"spring={m.get('spring_width_logical')} {args.out or ''}".rstrip())
        return 0
    print(f"[stevia-geometry] FAIL ({len(fails)} 项)")
    return 1


if __name__ == "__main__":
    sys.exit(main())
