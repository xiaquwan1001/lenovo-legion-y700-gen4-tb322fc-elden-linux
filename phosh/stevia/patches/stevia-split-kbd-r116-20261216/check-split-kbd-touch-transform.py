#!/usr/bin/env python3
"""D6 静态/离线检查 — 竖屏（Transform 0）触摸坐标换算 + 竖屏分栏逐键回放计划（r116）。

背景（phosh/archive/2026-12-21-decisions/stevia-split-kbd-decisions-r96-20261213.md D6）：
  `scripts/device-ctl touch_native()` 在 r78 之后只保留 Transform 270 一条公式，其它
  transform（含竖屏 Transform 0）直接 rc=1 ⇒ 竖屏 `tap` 不可用。
根因（源码级）：
  wlroots `apply_output_transform()`（types/wlr_cursor.c）把 libinput 归一化触摸坐标按
  output transform 旋转/镜像后，再映射进逻辑布局盒（尺寸 = wlr_output_effective_resolution，
  90/270 交换宽高）。r78 真机三点实测只覆盖 t=270；其余三支是同一公式的解析推论：
    t=0   : px = lx·s,          py = ly·s
    t=90  : px = ly·s,          py = mh − lx·s
    t=180 : px = mw − lx·s,     py = mh − ly·s
    t=270 : px = mw − ly·s,     py = lx·s          （r78 E5 实测，残差 ≤6 px）
  修法 = 0004-device-ctl-touch-transform-generic.patch（四支齐全 + 按 transform 取逻辑尺寸）。
本脚本的 `--selftest` 证明：
  * 四支公式与 wlroots apply_output_transform 参考实现互逆（往返误差 < 1 px）；
  * r78 实测 3 点（t=270）：阳性残差 <20 px，阴性（用 t=90 公式/其它 transform）>1000 px，判别比 >100×；
  * 竖屏（t=0）合成锚点 + 越界判定（逻辑 634×1013，x=700 必须越界）+ 阴性（用 t=270 公式必偏）；
  * 单变量：同一 `device-ctl` 打补丁后 4 个 transform 都能换算，未打补丁的 stock 在 t=0 必 rc=1；
  * `--frame`：竖屏 v3 帧（out/stevia-split-v3/port_v3_zh.png）上 5 个回放落点确在键盒内、
    中缝阴性点（x=317 逻辑）不是键面。
"""
import json
import math
import os
import re
import subprocess
import sys

MW, MH, SCALE = 1904, 3040, 3
# r78 实测（reports/t127-e5-calibration-r78-20261211.md §3）：注入面板 (X,Y) → grim 物理 bbox 中心 (bx,by)
R78_MEASURED = [(150, 150, 147.5, 1750.5), (450, 160, 159.5, 1450.5), (160, 400, 399.5, 1738.5)]

# 竖屏分栏回放（v3 布局几何不变；逻辑坐标 = 帧像素/3，帧 = out/stevia-split-v3/port_v3_zh.png）
# 布局公式：u=48,g=4,m=8, a 行 stagger=12；surface 634x212（v3 报告 §2）。
REPLAY_TAPS = [
    ("q", 32, 814),
    ("space_left", 212, 970),
    ("v_left", 240, 918),
    ("space_right", 422, 970),
    ("v_right", 394, 918),
]
REPLAY_TARGET = "abq v v"


def effective_lw_lh(t, mw=MW, mh=MH, s=SCALE):
    if t in (90, 270):
        return mh / s, mw / s
    return mw / s, mh / s


def forward_wlroots(t, px, py, mw=MW, mh=MH, s=SCALE):
    """wlroots: libinput 归一化 [0,1] → apply_output_transform → 映射到逻辑布局盒。"""
    x = px / mw
    y = py / mh
    if t == 0:
        dx, dy = x, y
    elif t == 90:
        dx, dy = 1.0 - y, x
    elif t == 180:
        dx, dy = 1.0 - x, 1.0 - y
    elif t == 270:
        dx, dy = y, 1.0 - x
    else:
        raise ValueError(t)
    lw, lh = effective_lw_lh(t, mw, mh, s)
    return lw * dx, lh * dy


def inverse_formula(t, lx, ly, mw=MW, mh=MH, s=SCALE):
    if t == 0:
        px, py = lx * s, ly * s
    elif t == 90:
        px, py = ly * s, mh - lx * s
    elif t == 180:
        px, py = mw - lx * s, mh - ly * s
    elif t == 270:
        px, py = mw - ly * s, lx * s
    else:
        raise ValueError(t)
    return int(px + 0.5), int(py + 0.5)


def in_bounds(t, lx, ly, mw=MW, mh=MH, s=SCALE):
    lw, lh = effective_lw_lh(t, mw, mh, s)
    return 0 <= lx <= lw and 0 <= ly <= lh


def r78_residual(t):
    """r78 残差口径（物理 px）：|预测逻辑 − 实测 bbox/3|_1 × s。"""
    total = 0.0
    for X, Y, bx, by in R78_MEASURED:
        plx, ply = forward_wlroots(t, X, Y)
        total += (abs(plx - bx / SCALE) + abs(ply - by / SCALE)) * SCALE
    return total / len(R78_MEASURED)


def run_device_ctl(path, t, lx, ly):
    env = dict(os.environ, DEVICE_CTL_GEOM=f"{MW} {MH} {t} {SCALE}")
    p = subprocess.run(["bash", path, "--dry-run", "tap", str(lx), str(ly)],
                       capture_output=True, text=True, env=env, timeout=30)
    m = re.search(r"uinput-touch tap (\d+) (\d+)", p.stdout)
    return p.returncode, (int(m.group(1)), int(m.group(2))) if m else None, p.stderr.strip()


def frame_checks(path):
    """竖屏 v3 帧上验证 5 个回放落点确在键面内，且中缝阴性点不在键面内。"""
    from PIL import Image
    import numpy as np

    im = np.asarray(Image.open(path).convert("RGB")).astype(int)
    H, W, _ = im.shape
    fails = []

    def fill_frac(px, py, r=45):
        x0, x1 = max(0, px - r), min(W, px + r)
        y0, y1 = max(0, py - r), min(H, py + r)
        patch = im[y0:y1, x0:x1]
        if patch.size == 0:
            return 0.0
        m = ((abs(patch[:, :, 0] - 108) < 14) & (abs(patch[:, :, 1] - 108) < 14)
             & (abs(patch[:, :, 2] - 108) < 14))
        return float(m.mean())

    if (W, H) != (MW, MH + 2):
        fails.append(f"frame size {W}x{H} != expected {MW}x{MH + 2} (portrait Transform 0/T=0 帧)")
    results = {}
    for name, lx, ly in REPLAY_TAPS:
        px, py = inverse_formula(0, lx, ly)
        f = fill_frac(px, py)
        results[name] = f
        if f < 0.5:
            fails.append(f"tap target {name} at ({px},{py}) fill={f:.2f} < 0.5 (not on a key)")
    # 阴性：中缝（左右两簇之间）不应有键面
    gap_lx = 317
    gap_px, gap_py = inverse_formula(0, gap_lx, 814)
    gf = fill_frac(gap_px, gap_py)
    results["gap_neg"] = gf
    if gf > 0.05:
        fails.append(f"negative gap point ({gap_px},{gap_py}) fill={gf:.2f} > 0.05 (should be empty)")
    return fails, results


def selftest(device_ctl, stock_device_ctl, frame):
    bad = []
    n_neg = 0

    def neg(name, is_red, detail=""):
        nonlocal n_neg
        n_neg += 1
        print(f"NEG {name} -> {'RED' if is_red else 'GREEN(bug)'} {detail}")
        if not is_red:
            bad.append(name)

    # 1) 四支互逆（往返误差 < 1.5 px）
    for t in (0, 90, 180, 270):
        lw, lh = effective_lw_lh(t)
        maxerr = 0.0
        for fx in (0.05, 0.33, 0.5, 0.77, 0.95):
            for fy in (0.05, 0.4, 0.6, 0.95):
                lx, ly = lw * fx, lh * fy
                px, py = inverse_formula(t, lx, ly)
                rlx, rly = forward_wlroots(t, px, py)
                maxerr = max(maxerr, abs(rlx - lx), abs(rly - ly))
        assert maxerr < 1.5, f"roundtrip t={t} err {maxerr}"

    # 2) r78 实测 t=270：阳性 < 20 px；阴性（错支）> 1000 px，判别比 > 100×
    pos = r78_residual(270)
    neg90 = r78_residual(90)
    neg0 = r78_residual(0)
    neg180 = r78_residual(180)
    if pos >= 20:
        bad.append(f"r78 positive residual {pos:.1f} >= 20")
    for label, val in (("t90", neg90), ("t0", neg0), ("t180", neg180)):
        if val <= 1000:
            bad.append(f"r78 negative {label} residual {val:.1f} <= 1000")
    ratio = min(neg90, neg0, neg180) / max(pos, 1e-9)
    if ratio <= 100:
        bad.append(f"r78 discrimination ratio {ratio:.0f} <= 100")
    print(f"r78 t=270: pos={pos:.1f}px neg(90/0/180)={neg90:.1f}/{neg0:.1f}/{neg180:.1f}px "
          f"ratio={ratio:.0f}x")

    # 3) 竖屏 t=0：逻辑 634×1013 的锚点 + 越界 + 阴性（错用 t=270 公式）
    lw, lh = effective_lw_lh(0)
    assert abs(lw - 634.67) < 0.1 and abs(lh - 1013.33) < 0.1
    for lx, ly, wx, wy in [(0, 0, 0, 0), (50, 50, 150, 150),
                           (317, 506, 951, 1518), (633, 1012, 1899, 3036)]:
        got = inverse_formula(0, lx, ly)
        if got != (wx, wy):
            bad.append(f"t=0 anchor ({lx},{ly}) -> {got} != {(wx, wy)}")
    if in_bounds(0, 700, 200):
        bad.append("t=0 bounds wrongly accept lx=700 (portrait width 634)")
    if not in_bounds(0, 317, 506):
        bad.append("t=0 bounds reject valid (317,506)")
    neg("t0-uses-t270-formula",
        inverse_formula(270, 317, 506) != inverse_formula(0, 317, 506),
        f"wrong={inverse_formula(270, 317, 506)} correct={inverse_formula(0, 317, 506)}")
    neg("t0-swapped-axes",
        inverse_formula(0, 506, 317) != inverse_formula(0, 317, 506),
        f"wrong={inverse_formula(0, 506, 317)} correct={inverse_formula(0, 317, 506)}")

    # 4) single-variable: 打补丁的 device-ctl 四支全通；stock 在 t=0/90/180 必 rc=1
    if device_ctl:
        for t in (0, 90, 180, 270):
            lx, ly = 560, 405
            rc, got, err = run_device_ctl(device_ctl, t, lx, ly)
            want = inverse_formula(t, lx, ly)
            if rc != 0 or got != want:
                bad.append(f"patched device-ctl t={t} ({lx},{ly}) rc={rc} got={got} want={want} err={err}")
            else:
                print(f"patched device-ctl t={t}: ({lx},{ly}) -> {got} OK")
    if stock_device_ctl:
        for t in (0, 90, 180):
            rc, got, err = run_device_ctl(stock_device_ctl, t, 560, 405)
            neg(f"stock-device-ctl-t{t}-refuses", rc != 0 and "只标定了 Transform 270" in err,
                f"rc={rc} err={err!r}")

    # 5) 回放点（逻辑/面板）与干跑输出一致
    for name, lx, ly in REPLAY_TAPS:
        px, py = inverse_formula(0, lx, ly)
        if not in_bounds(0, lx, ly):
            bad.append(f"replay tap {name} ({lx},{ly}) out of portrait bounds")
        print(f"replay {name}: logical=({lx},{ly}) native(t=0)=({px},{py})")

    # 6) 竖屏 v3 帧实测（正点在键面、阴性中缝为空）
    if frame:
        fails, results = frame_checks(frame)
        print("frame fill fractions:", {k: round(v, 2) for k, v in results.items()})
        if fails:
            bad.extend(fails)
        neg("frame-gap-fill", results.get("gap_neg", 1.0) < 0.05,
            f"gap fill={results.get('gap_neg')}")
        neg("frame-key-fill", all(results.get(k, 0) >= 0.5 for k, _, _ in REPLAY_TAPS),
            "")

    if bad:
        print("FAIL", bad)
        return 1
    print(f"selftest: {n_neg} 个 NEG 全红 + 四支往返 + r78 实测回归 PASS（target={REPLAY_TARGET!r}）")
    return 0


def main():
    argv = sys.argv[1:]
    opt = lambda name: argv[argv.index(name) + 1] if name in argv else None
    if "--replay-plan" in argv:
        print(f"# portrait split replay plan (expected text: {REPLAY_TARGET!r})")
        for name, lx, ly in REPLAY_TAPS:
            px, py = inverse_formula(0, lx, ly)
            print(f"DEVICE_CTL_GEOM='{MW} {MH} 0 {SCALE}' device-ctl --dry-run tap {lx} {ly} "
                  f"  # {name} -> native ({px},{py})")
        return 0
    if "--selftest" in argv:
        return selftest(opt("--device-ctl"), opt("--stock-device-ctl"), opt("--frame"))
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
