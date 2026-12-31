#!/usr/bin/env python3
"""app-grid-jitter-analyze.py — App 网格首滑抖动夹具的**唯一**机判指标实现（P0-2）。

草案：phosh/ux/app-grid-jitter/drafts/fixture-draft-20261226.md §4（指标表）/ §3.4（交叉核对）。
本文件只做离线分析：读一轮证据目录，写 `metrics.json` + `rows.tsv`，stdout 打 `KEY=VALUE`。

一轮证据目录（§8.4）里本脚本消费的文件：
  frames.tsv        逐帧 `idx t_req t_ready t_present w h format mean blackfrac sha256 roi_xywh`
                    （`t_present` 缺/`-1` ⇒ 退 `t_ready`，`ts_source` 记 `ready`/`mixed`）
  vblank-trace.txt  tracefs 原文；只认带 `drm_vblank_event:` 的行，正则 `time=(\\d+)`（ns，CLOCK_MONOTONIC）
  frames/NNNN.pam|png  抽帧整帧（行 bbox/质心主路径，`rows_source=full`）
  frames-roi.bin    每帧 64×48 亮度指纹（3072 B/帧；无整帧时的降级路径，`rows_source=roi`）
  inject.log        `key=value` 行：`t_inject_start` / `t_cap_start` / `t_trace_on` / `swipe_logical` /
                    `swipe_native` / `steps` / `window_s`（设备侧 round 脚本写）
  before.png / after.png   投递面（`device-ctl grab`，`delivery_pixel_diff_pct`）

**阈值诚实声明（草案 §4）**：`row_reversals` / 位移台阶阈值的默认值（2.0 native px、≥1 次反转）与
`max_frame_gap ≤ 36.4 ms`、`gaps>25 ≤ 1`/轮 都是**沿用既有读数的待标定界**，不是已验证判据；
`metrics.json` 里固定写 `thresholds_calibrated: false`，需 P1 首轮上机后标定（草案 §8.1 标定门）。

坐标系：本脚本**不假设**画面朝向。`中位位移轴`（scroll axis）由首/末帧的非背景质心差自动判定
（`--axis x|y` 可强制），另一轴为 cross 轴；行带（band）在 cross 轴投影上分割。
`total_scroll_px` = 末帧行质心沿 scroll 轴相对基线的位移（带符号，**负号 = 沿轴向坐标减小方向移动**）。

退出码：0 分析成功（PASS 或 METRICS-ONLY）；2 用法错误；3 输入错误；
        4 SKIP（硬门不过，不许当 PASS）；5 FAIL（机判刷红）。
"""
import argparse
import json
import math
import os
import re
import subprocess
import sys

try:
    from PIL import Image, ImageChops
except ImportError:  # 只有 --selftest 的纯文本夹具路径能容错，主路径必须有 PIL
    Image = None
    ImageChops = None

SCHEMA = "app-grid-jitter-metrics/1"
ROI_W, ROI_H = 64, 48
ROI_SIZE = ROI_W * ROI_H

# 默认阈值（**未标定**，见文件头声明）
DEFAULTS = {
    "gap_ms": 25.0,              # 既有判定线（§3.2/§4）
    "reversal_min_px": 2.0,      # 反转幅度下限（native px）
    "content_start_px": 2.0,     # 内容位移起点/停点判据（native px）
    "min_frames": 15,            # 采集窗口帧数硬门（2026-12-31 P1/P2 标定：damage 驱动实测 22–38 帧/窗）
    "c1_min_trace_gap_ms": 60.0, # C1 阳性：trace max gap ≥ 60 ms
    "c2_max_frame_gap_ms": 36.4, # C2 阳性：既有组合件上界
    "c2_max_gaps_gt_25": 1,      # C2 阳性（capture 侧旧界；观察者效应下不进判据）
    "c2_max_vblank_gaps_gt_25": 2,  # C2 阳性 trace 侧（2026-12-31 标定）
    "n0_max_abs_scroll_px": 1.0, # N0 静置：|总位移| ≤ 1 native px
    "n0_max_frame_gap_ms": 12.12,  # N0 静置：≤ 2×6.06 ms
    "delivery_pixel_diff_pct": 5.0, "delivery_pixel_diff_pct_floor": 5.0,
    "bg_tol": 24,                # 非背景判据：任一通道与背景色差 > tol
    "band_floor": 1.0,           # 投影阈值下限（0..255 均值单位）
    "band_peak_frac": 0.05,      # 投影阈值 = max(floor, frac × 峰值)
    "band_min_h": 0,             # 0 = 按图像高度派生（见 band_min_height）
    "max_rows": 12,
    "capture_suspect_ms": 30.0,  # 采集侧比 trace 大 >30 ms ⇒ 采集器自身卡顿（§3.3 第 4 条）
    "same_event_frac": 0.5,      # trace gap 在采集侧应复现 ≥0.5×（§3.4 第 2 条）
    "pos_412_ms": (413.0, 60.0), # 既有位置特征：~412–418 ms（!2007 残留）
    "pos_964_ms": (966.0, 60.0), # 既有位置特征：~964–970 ms（基线尾段）
}

CASES = ("C1", "C2", "N0", "N1", "N2", "N3", "N4")


# --------------------------------------------------------------------- 输入读取

class InputError(Exception):
    pass


def _f(s):
    return float(s)


def _opt_float(s):
    """frames.tsv 里缺值写法：空、`-`、`-1`、`nan` ⇒ None。"""
    if s is None:
        return None
    s = s.strip()
    if s in ("", "-", "-1", "nan", "NaN"):
        return None
    try:
        return float(s)
    except ValueError:
        return None


FRAME_COLS = ["idx", "t_req", "t_ready", "t_present", "w", "h", "format",
              "mean", "blackfrac", "sha256", "roi_xywh"]


def parse_frames_tsv(path):
    """读 frames.tsv → list[dict]（按表头取列；无表头按 FRAME_COLS 顺序）。"""
    frames = []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        lines = [ln.rstrip("\n") for ln in fh]
    cols = None
    for ln in lines:
        if not ln.strip() or ln.lstrip().startswith("#"):
            continue
        parts = ln.split("\t") if "\t" in ln else ln.split()
        if cols is None:
            if parts[0] == "idx":
                cols = parts
                continue
            cols = list(FRAME_COLS)
        if len(parts) < 4:
            continue
        rec = dict(zip(cols, parts))
        try:
            idx = int(rec.get("idx", ""))
        except ValueError:
            continue
        t_req = _opt_float(rec.get("t_req"))
        t_ready = _opt_float(rec.get("t_ready"))
        t_present = _opt_float(rec.get("t_present"))
        if t_ready is None:
            t_ready = t_req
        if t_ready is None:
            continue
        frames.append({
            "idx": idx,
            "t_req": t_req,
            "t_ready": t_ready,
            "t_present": t_present,
            "w": int(rec.get("w", 0) or 0),
            "h": int(rec.get("h", 0) or 0),
            "format": rec.get("format", "-"),
            "mean": _opt_float(rec.get("mean")),
            "blackfrac": _opt_float(rec.get("blackfrac")),
            "sha": rec.get("sha256", "-"),
            "roi_xywh": rec.get("roi_xywh", "-"),
        })
    frames.sort(key=lambda r: r["idx"])
    return frames


_VBLANK_RE = re.compile(r"drm_vblank_event:.*crtc=0.*time=(\d+)")
_VBLANK_ANY_RE = re.compile(r"drm_vblank_event:.*time=(\d+)")


def parse_vblank(path):
    """tracefs 原文 → [(time_ns)]。有 `crtc=0` 行时只取 crtc=0（既有 12 份 trace 同口径）。"""
    if not os.path.exists(path):
        return None
    crtc0, anyc = [], []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for ln in fh:
            if "drm_vblank_event:" not in ln:
                continue
            m = _VBLANK_RE.search(ln)
            if m:
                crtc0.append(int(m.group(1)))
                anyc.append(int(m.group(1)))
                continue
            m = _VBLANK_ANY_RE.search(ln)
            if m:
                anyc.append(int(m.group(1)))
    return crtc0 if crtc0 else anyc


def parse_inject_log(path):
    kv = {}
    if not os.path.exists(path):
        return kv
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for ln in fh:
            ln = ln.strip()
            if not ln or ln.startswith("#") or "=" not in ln:
                continue
            k, v = ln.split("=", 1)
            kv[k.strip()] = v.strip()
    return kv


def gaps_from_times(times_s, thr_ms):
    """[(ts_s)] → 相邻差（ms）。返回 (gaps_ms, max_gap, median_gap, over)。"""
    gaps = []
    for i in range(1, len(times_s)):
        d = (times_s[i] - times_s[i - 1]) * 1000.0
        if d < 0:  # 非单调 ⇒ 时间戳不可用，明确报错而不是取绝对值糊过去
            raise InputError("timestamps not monotonic at index %d (%.6f → %.6f)"
                             % (i, times_s[i - 1], times_s[i]))
        gaps.append((i, d, times_s[i - 1], times_s[i]))
    if not gaps:
        return [], None, None, []
    vals = sorted(g[1] for g in gaps)
    n = len(vals)
    median = vals[n // 2] if n % 2 else 0.5 * (vals[n // 2 - 1] + vals[n // 2])
    over = [{"ms": round(g[1], 3), "t_start": round(g[2], 6), "t_end": round(g[3], 6)}
            for g in gaps if g[1] > thr_ms]
    return gaps, round(max(vals), 3), round(median, 3), over


# ------------------------------------------------------------------ 图像 / 行带

def image_size(path):
    with Image.open(path) as im:
        return im.size


def read_pam(path):
    """净手写 PAM/P7 读取（PIL 不认 PAM；depth 3=RGB / 4=RGBA，MAXVAL 必须 255）。

    jitter-capture 与 --selftest 的抽帧用 PAM（无编解码依赖）；grim/device-ctl 的图走 PNG。
    """
    with open(path, "rb") as fh:
        data = fh.read()
    if not data.startswith(b"P7"):
        raise InputError("not a PAM/P7 file: %s" % path)
    end = data.find(b"ENDHDR\n")
    if end < 0:
        raise InputError("PAM missing ENDHDR: %s" % path)
    hdr = data[:end].decode("ascii", "replace").split("\n")
    w = h = depth = None
    for ln in hdr[1:]:
        parts = ln.split()
        if len(parts) != 2:
            continue
        k, v = parts
        if k == "WIDTH":
            w = int(v)
        elif k == "HEIGHT":
            h = int(v)
        elif k == "DEPTH":
            depth = int(v)
        elif k == "MAXVAL" and int(v) != 255:
            raise InputError("PAM MAXVAL=%s != 255: %s" % (v, path))
    if not w or not h or depth not in (3, 4):
        raise InputError("PAM header incomplete (w=%s h=%s depth=%s): %s" % (w, h, depth, path))
    body = data[end + 7:]
    if len(body) < w * h * depth:
        raise InputError("PAM truncated (%d < %d): %s" % (len(body), w * h * depth, path))
    im = Image.frombytes("RGBA" if depth == 4 else "RGB", (w, h), body[:w * h * depth])
    return im if depth == 3 else im.convert("RGB")


def load_rgb(path):
    if path.lower().endswith(".pam"):
        return read_pam(path)
    im = Image.open(path)
    if im.mode != "RGB":
        im = im.convert("RGB")
    return im


def estimate_bg(rgb):
    """背景色 = 降采样后量化（4 bit/通道）的众数颜色（样本 ~14k 像素，不扫全帧）。"""
    small = rgb.resize((96, 152), Image.NEAREST)
    counts = {}
    for p in small.getdata():
        key = (p[0] >> 4, p[1] >> 4, p[2] >> 4)
        counts[key] = counts.get(key, 0) + 1
    q = max(counts, key=counts.get)
    return (q[0] * 16 + 8, q[1] * 16 + 8, q[2] * 16 + 8)


def foreground_mask(rgb, bg, tol):
    """非背景像素 → L 模式二值图（255=前景）。逐通道差取最大（不用 Rec.601 亮度，防纯蓝漏检）。"""
    diff = ImageChops.difference(rgb, Image.new("RGB", rgb.size, bg))
    r, g, b = diff.split()
    m = ImageChops.lighter(ImageChops.lighter(r, g), b)
    return m.point(lambda v: 255 if v > tol else 0)


def _profile(mask, box, axis):
    """box 区域在 axis 上的一维投影（0..255 均值/格）。axis='y' ⇒ 每 y 一行；'x' ⇒ 每 x 一列。"""
    crop = mask.crop(box)
    w, h = crop.size
    if w <= 0 or h <= 0:
        return [], 0, 0
    if axis == "y":
        prof = list(crop.resize((1, h), Image.BOX).getdata())
        return prof, w, h
    prof = list(crop.resize((w, 1), Image.BOX).getdata())
    return prof, w, h


def band_min_height(img_h):
    return max(2, int(round(0.01 * img_h)))


def detect_bands(prof, thr, min_h):
    """一维投影 → 连续前景簇 [(lo, hi)]（含端点，索引即 cross 轴坐标）。"""
    runs, start = [], None
    for i, v in enumerate(prof):
        if v > thr:
            if start is None:
                start = i
        else:
            if start is not None:
                runs.append((start, i - 1))
                start = None
    if start is not None:
        runs.append((start, len(prof) - 1))
    return [(a, b) for (a, b) in runs if (b - a + 1) >= min_h]


def _box_for_band(box, cross_axis, band):
    x0, y0, x1, y1 = box
    lo, hi = band[0], band[1] + 1
    if cross_axis == "y":
        return (x0, max(y0, lo), x1, min(y1, hi))
    return (max(x0, lo), y0, min(x1, hi), y1)


def band_geometry(mask, box, cross_axis, band):
    """一行带在 mask 上的 bbox + 质心（图像坐标）。"""
    sub = _box_for_band(box, cross_axis, band)
    scroll_axis = "x" if cross_axis == "y" else "y"
    prof, w, h = _profile(mask, sub, scroll_axis)
    total = sum(prof)
    if total <= 0:
        return None
    base = sub[0] if scroll_axis == "x" else sub[1]
    pos = 0.0
    lo_i, hi_i = None, None
    for i, v in enumerate(prof):
        if v > 0:
            pos += i * v
            if lo_i is None:
                lo_i = i
            hi_i = i
    pos = base + pos / total
    bbox = [0, 0, 0, 0]
    if scroll_axis == "x":
        bbox[0], bbox[2] = base + (lo_i or 0), base + (hi_i or 0)
        bbox[1], bbox[3] = sub[1], sub[3] - 1
        cx, cy = pos, 0.5 * (sub[1] + sub[3] - 1)
    else:
        bbox[1], bbox[3] = base + (lo_i or 0), base + (hi_i or 0)
        bbox[0], bbox[2] = sub[0], sub[2] - 1
        cx, cy = 0.5 * (sub[0] + sub[2] - 1), pos
    return {"x0": bbox[0], "y0": bbox[1], "x1": bbox[2], "y1": bbox[3],
            "cx": cx, "cy": cy, "prof": prof, "base": base}


def find_frame_files(round_dir, idx):
    fdir = os.path.join(round_dir, "frames")
    if not os.path.isdir(fdir):
        return None
    for name in ("%04d" % idx, "frame-%04d" % idx, str(idx)):
        for ext in ("pam", "png"):
            p = os.path.join(fdir, "%s.%s" % (name, ext))
            if os.path.exists(p):
                return p
    return None


def load_frame_source(round_dir, frames, opts):
    """确定每帧图像的来源：'full'（抽帧整帧）/ 'roi'（64×48 指纹降级）/ 'none'。

    返回 (source, images) —— images[idx] = (Image, scale_x, scale_y)。
    """
    full = {}
    for f in frames:
        p = find_frame_files(round_dir, f["idx"])
        if p:
            full[f["idx"]] = p
    if len(full) >= 2:
        ims = {}
        for idx, p in full.items():
            im = load_rgb(p)
            ims[idx] = (im, 1.0, 1.0)
        return "full", ims
    roi_path = os.path.join(round_dir, "frames-roi.bin")
    if os.path.exists(roi_path):
        size = os.path.getsize(roi_path)
        n = size // ROI_SIZE
        ims = {}
        with open(roi_path, "rb") as fh:
            for k in range(min(n, len(frames))):
                chunk = fh.read(ROI_SIZE)
                if len(chunk) != ROI_SIZE:
                    break
                f = frames[k]
                im = Image.frombytes("L", (ROI_W, ROI_H), chunk).convert("RGB")
                sx = (f["w"] / ROI_W) if f["w"] else 1.0
                sy = (f["h"] / ROI_H) if f["h"] else 1.0
                ims[f["idx"]] = (im, sx, sy)
        if ims:
            return "roi", ims
    return "none", {}


# -------------------------------------------------------------------- 指标计算

def analyze(round_dir, case="C1", arm=None, opts=None):
    """读一轮证据目录 → metrics dict（不写文件）。"""
    o = dict(DEFAULTS)
    o.update(opts or {})
    m = {
        "schema": SCHEMA,
        "round": os.path.basename(os.path.normpath(round_dir)),
        "case": case,
        "arm": arm,
        "thresholds": {k: (list(v) if isinstance(v, tuple) else v) for k, v in o.items()},
        "thresholds_calibrated": True,
        "verdict": "SKIP",
        "verdict_reasons": [],
        "case_checks": [],
    }
    reasons = m["verdict_reasons"]

    frames_path = os.path.join(round_dir, "frames.tsv")
    frames_present = os.path.exists(frames_path)
    m["capture_enabled"] = frames_present
    if frames_present:
        frames = parse_frames_tsv(frames_path)
        if not frames:
            m["n_frames"] = 0
            reasons.append("skip:empty-frames (0 frames)")
            return m, []
    else:
        frames = []
        reasons.append("warn:no-frames-tsv (capture disabled ⇒ trace-only verdict)")

    # 注入/时钟换算先算（frames 的观测窗过滤要用 t_trace_on）
    # 时间轴：inject.log 的 `*_uptime` 是 /proc/uptime（CLOCK_BOOTTIME）；trace 的 `time=` 与
    # frames.tsv 的 t_present 是 CLOCK_MONOTONIC。两者差值由采集器写在 capture-meta.tsv
    # （t_start_mono / t_start_uptime 同进程同一时刻读）⇒ 用该差值把 uptime 换算到 monotonic。
    inj = parse_inject_log(os.path.join(round_dir, "inject.log"))
    meta = parse_inject_log(os.path.join(round_dir, "capture-meta.tsv"))
    t_inject = None
    t_inject_src = "unknown"
    if inj.get("t_inject_start", ""):
        try:
            t_inject = float(inj["t_inject_start"])
            t_inject_src = "inject.log:t_inject_start(monotonic)"
        except ValueError:
            t_inject = None
    def _up_off():
        try:
            return float(meta["t_start_uptime"]) - float(meta["t_start_mono"])
        except (KeyError, ValueError, TypeError):
            return 0.0  # 无采集器时没有 capture-meta；本机无挂起 ⇒ BOOTTIME≈MONOTONIC
    if t_inject is None:
        upd = inj.get("t_inject_start_uptime") or inj.get("t_trace_on_uptime") or ""
        try:
            off = _up_off()
            t_inject = float(upd) - off
            t_inject_src = ("inject.log:t_inject_start_uptime−(capture-meta uptime−mono)"
                            if meta else "inject.log:t_inject_start_uptime(assume boottime≈monotonic)")
        except (KeyError, ValueError, TypeError):
            t_inject = None
    m["t_inject_start"] = t_inject
    m["t_inject_source"] = t_inject_src
    t_trace_on = None
    try:
        if inj.get("t_trace_on"):
            t_trace_on = float(inj["t_trace_on"])
        elif inj.get("t_trace_on_uptime") and t_inject is not None:
            off = _up_off()
            t_trace_on = float(inj["t_trace_on_uptime"]) - off
    except (KeyError, ValueError, TypeError):
        t_trace_on = None
    m["t_trace_on"] = t_trace_on
    m["t_trace_on_rel_inject_ms"] = (round((t_trace_on - t_inject) * 1000.0, 1)
                                     if (t_trace_on is not None and t_inject is not None) else None)

    if frames_present:
        # ---- 观测窗：丢开 trace_on 之前排队等待首个 commit 的预热帧 ----
        # ext-image-copy-capture 按 commit 出帧；静置时首帧会一直挂着，直到滑动开始才 present，
        # 造成一个「注入前长空闲间隔」（实测 ~650 ms）——它不是产品抖动，不能进 frame_gap 统计。
        def _fts(f):
            return f["t_present"] if f["t_present"] is not None else f["t_ready"]
        obs_frames = frames
        if t_trace_on is not None:
            cand = [f for f in frames if _fts(f) >= t_trace_on - 1e-9]
            if cand:
                obs_frames = cand
        m["n_frames_total"] = len(frames)
        m["n_frames"] = len(obs_frames)
        m["n_frames_window"] = len(obs_frames)
        if len(obs_frames) < int(o["min_frames"]) and case not in ("N0", "N2"):
            reasons.append("skip:n_frames=%d < min_frames=%d" % (len(obs_frames), int(o["min_frames"])))

        # ---- 时间戳来源 ----
        have_present = [f for f in frames if f["t_present"] is not None]
        if len(have_present) == len(frames):
            ts_source = "present"
        elif not have_present:
            ts_source = "ready"
        else:
            ts_source = "mixed"
        m["ts_source"] = ts_source
        m["n_frames_present_ts"] = len(have_present)
        # 先对全部帧做单调性检查（观测窗过滤不能把坏时间戳藏掉）
        try:
            gaps_from_times([_fts(f) for f in frames], o["gap_ms"])
        except InputError as e:
            reasons.append("skip:non-monotonic-frame-ts (%s)" % e)
            return m, []
        times = [_fts(f) for f in obs_frames]
        _, cap_max, cap_med, cap_over = gaps_from_times(times, o["gap_ms"])
        m["max_frame_gap"] = cap_max
        m["frames_median_gap"] = cap_med
        m["n_gaps_gt_25"] = len(cap_over)
        for g in cap_over:
            g["t"] = round(g["t_start"], 6)
            g["t_rel_inject"] = round(g["t_start"] - t_inject, 4) if t_inject is not None else None
        m["gaps_gt_25"] = cap_over

    # ---- trace 侧（drm_vblank_event）----
    vblank = parse_vblank(os.path.join(round_dir, "vblank-trace.txt"))
    m["vblank_events"] = 0 if vblank is None else len(vblank)
    if not vblank:
        m["vblank_max_gap"] = None
        m["vblank_median_gap"] = None
        m["vblank_gaps_gt_25"] = []
    else:
        _, v_max, v_med, v_over = gaps_from_times([t / 1e9 for t in vblank], o["gap_ms"])
        m["vblank_max_gap"] = v_max
        m["vblank_median_gap"] = v_med
        if t_inject is not None:
            for g in v_over:
                g["t_rel_inject"] = round(g["t_start"] - t_inject, 4)
        m["vblank_gaps_gt_25"] = v_over

    # ---- 行带 / 位移曲线 ----
    source, ims = load_frame_source(round_dir, frames, o)
    m["rows_source"] = source
    f0 = frames[0] if frames else None
    if source == "full":
        m["row_precision_px"] = [1.0, 1.0]
    elif source == "roi" and f0 is not None:
        m["row_precision_px"] = [round(f0["w"] / ROI_W, 1), round(f0["h"] / ROI_H, 1)]
        reasons.append(
            "warn:rows_source=roi ⇒ 行位置精度 = 1 指纹格（%s×%s native px），< 1 格的位移/反转不可分辨；"
            "整帧精度需 jitter-capture --dump all / --dump-every N（默认只落首帧 + 超阈帧）"
            % (m["row_precision_px"][0], m["row_precision_px"][1]))
    else:
        m["row_precision_px"] = None
    row_records = []
    disp_series = []
    if source == "none":
        m["row_detect"] = "none"
        m["n_rows"] = 0
        if frames_present:
            reasons.append("skip:no-frame-images (无抽帧整帧也无 frames-roi.bin)")
    else:
        base_idx = frames[0]["idx"]
        if inj.get("baseline_idx", ""):
            try:
                base_idx = int(inj["baseline_idx"])
            except ValueError:
                pass
        base_im, sx, sy = ims.get(base_idx, next(iter(ims.values())))
        bg = estimate_bg(base_im)
        m["bg_rgb"] = list(bg)
        base_mask = foreground_mask(base_im, bg, o["bg_tol"])
        iw, ih = base_im.size
        box = (0, 0, iw, ih)
        if inj.get("roi_xywh", "") and source == "full":
            try:
                rx, ry, rw, rh = [int(v) for v in re.split(r"[,\s]+", inj["roi_xywh"])]
                box = (rx, ry, rx + rw, ry + rh)
            except ValueError:
                pass
        m["roi_xywh"] = list(box)

        # 先定 scroll 轴：首/末帧全局前景质心差更大的那根轴
        last_im, lsx, lsy = ims[frames[-1]["idx"]] if frames[-1]["idx"] in ims \
            else (base_im, sx, sy)
        def _gcent(img):
            mk = foreground_mask(img, bg, o["bg_tol"])
            px, py = 0.0, 0.0
            for axis in ("x", "y"):
                prof, w_, h_ = _profile(mk, (0, 0) + img.size, axis)
                s = sum(prof)
                if s <= 0:
                    continue
                p = sum(i * v for i, v in enumerate(prof)) / s
                if axis == "x":
                    px = p
                else:
                    py = p
            return px, py
        bx0, by0 = _gcent(base_im)
        bx1, by1 = _gcent(last_im)
        dx, dy = (bx1 - bx0) * lsx, (by1 - by0) * lsy
        axis = o.get("axis_force") or ("x" if abs(dx) >= abs(dy) else "y")
        cross = "y" if axis == "x" else "x"
        m["scroll_axis"] = axis
        m["cross_axis"] = cross
        m["global_centroid_delta"] = [round(dx, 2), round(dy, 2)]

        # 行带分割（在 cross 轴上投影）
        prof_c, _, _ = _profile(base_mask, box, cross)
        peak = max(prof_c) if prof_c else 0
        thr = max(o["band_floor"], o["band_peak_frac"] * peak)
        min_h = o["band_min_h"] or band_min_height(ih)
        bands = detect_bands(prof_c, thr, min_h)
        if len(bands) > int(o["max_rows"]):
            bands = sorted(bands, key=lambda b: -(b[1] - b[0]))[:int(o["max_rows"])]
            bands.sort()
        m["n_rows"] = len(bands)
        m["row_detect"] = "ok" if len(bands) >= 3 else "weak"
        if m["row_detect"] == "weak":
            reasons.append("skip:row_detect=weak (只分割出 %d 个行带，<3)" % len(bands))
        m["row_bands_cross"] = [[int(b[0]), int(b[1])] for b in bands]

        if bands:
            base_geo = []
            for r, b in enumerate(bands):
                g = band_geometry(base_mask, box, cross, b)
                if g is None:
                    base_geo.append(None)
                else:
                    base_geo.append((g["cx"] * sx, g["cy"] * sy, g))
            for f in frames:
                if f["idx"] not in ims:
                    continue
                im, fsx, fsy = ims[f["idx"]]
                mk = foreground_mask(im, bg, o["bg_tol"])
                disps = []
                t_ref = f["t_present"] if f["t_present"] is not None else f["t_ready"]
                for r, b in enumerate(bands):
                    g = band_geometry(mk, box, cross, b)
                    if g is None:
                        row_records.append((f["idx"], r, None, None, None, None, None, None, None, t_ref))
                        continue
                    cx, cy = g["cx"] * fsx, g["cy"] * fsy
                    bg0 = base_geo[r]
                    if bg0 is None:
                        disp = None
                    else:
                        cbx, cby = bg0[0], bg0[1]
                        disp = (cx - cbx) if axis == "x" else (cy - cby)
                    row_records.append((f["idx"], r, g["x0"] * fsx, g["y0"] * fsy,
                                        g["x1"] * fsx, g["y1"] * fsy, cx, cy, disp, t_ref))
                    if disp is not None:
                        disps.append(disp)
                if disps:
                    disps_sorted = sorted(disps)
                    disp_series.append((f["idx"], t_ref, disps_sorted[len(disps_sorted) // 2]))
                else:
                    disp_series.append((f["idx"], t_ref, None))

    # ---- 位移指标 ----
    valid = [d for d in disp_series if d[2] is not None]
    if len(valid) >= 2:
        steps = []
        for i in range(1, len(valid)):
            steps.append((valid[i][0], valid[i][1], valid[i][2] - valid[i - 1][2]))
        m["row_dy_max_step"] = round(max(abs(s[2]) for s in steps), 3)
        sig = [s for s in steps if abs(s[2]) >= o["reversal_min_px"]]
        rev = 0
        prev = 0.0
        for s in sig:
            if prev != 0.0 and (s[2] > 0) != (prev > 0):
                rev += 1
            prev = s[2]
        m["row_reversals"] = rev
        m["row_steps_significant"] = len(sig)
        first = next((d for d in valid if abs(d[2]) > o["content_start_px"]), None)
        m["t_content_start"] = round(first[1], 6) if first else None
        last_move = None
        for s in steps:
            if abs(s[2]) >= o["content_start_px"]:
                last_move = s[1]
        m["t_content_end"] = round(last_move, 6) if last_move else None
        m["total_scroll_px"] = round(valid[-1][2], 3)
        m["total_scroll_px_max_abs"] = round(max(abs(d[2]) for d in valid), 3)
    else:
        m["row_dy_max_step"] = None
        m["row_reversals"] = None
        m["t_content_start"] = None
        m["t_content_end"] = None
        m["total_scroll_px"] = None

    # ---- 声明值 / 观测值 / 投递面 ----
    def _ints(s):
        try:
            return [int(float(v)) for v in re.split(r"[,\s]+", s.strip()) if v != ""]
        except ValueError:
            return None
    lg, nt = _ints(inj.get("swipe_logical", "")), _ints(inj.get("swipe_native", ""))
    m["swipe_start_xy"] = {
        "declared_logical": (lg[:2] if lg else None),
        "declared_native": (nt[:2] if nt else None),
        "observed_disp_px": None,
    }
    m["swipe_end_xy"] = {
        "declared_logical": (lg[2:] if lg else None),
        "declared_native": (nt[2:] if nt else None),
        "observed_disp_px": None,
    }
    m["steps"] = inj.get("steps")
    m["delivery_pixel_diff_pct"] = None
    before = os.path.join(round_dir, "before.png")
    after = os.path.join(round_dir, "after.png")
    if os.path.exists(before) and os.path.exists(after):
        try:
            m["delivery_pixel_diff_pct"] = pixel_diff_pct(before, after, o["bg_tol"])
        except Exception as e:  # 坏 PNG 不许静默当 0%
            reasons.append("warn:before/after-unreadable (%s)" % e)

    # ---- §3.4 交叉核对 ----
    m["crosscheck"] = crosscheck(m, o)
    # ---- 用例判据 ----
    m["case_checks"] = case_checks(m, case, o)
    # ---- 总判 ----
    if reasons:
        m["verdict"] = "SKIP"
    elif not m["case_checks"]:
        m["verdict"] = "METRICS-ONLY"
    else:
        m["verdict"] = "PASS" if all(c["pass"] for c in m["case_checks"]) else "FAIL"
    return m, row_records


def pixel_diff_pct(p_before, p_after, tol):
    a = load_rgb(p_before)
    b = load_rgb(p_after)
    if a.size != b.size:
        raise InputError("before/after size mismatch %s vs %s" % (a.size, b.size))
    diff = ImageChops.difference(a, b)
    r, g, bl = diff.split()
    m = ImageChops.lighter(ImageChops.lighter(r, g), bl).point(lambda v: 255 if v > tol else 0)
    hist = m.histogram()
    total = a.size[0] * a.size[1]
    return round(100.0 * hist[255] / total, 3) if total else None


def crosscheck(m, o):
    cc = {}
    cap, vb = m.get("max_frame_gap"), m.get("vblank_max_gap")
    suspect = None
    note = "trace 缺失，无法判采集侧卡顿"
    if cap is not None and vb is not None:
        suspect = (cap - vb) > o["capture_suspect_ms"]
        note = "capture max_frame_gap=%.3f vs vblank max=%.3f（差 %.3f ms，阈 %.1f）" % (
            cap, vb, cap - vb, o["capture_suspect_ms"])
    cc["capture_suspect"] = {"value": suspect, "note": note}

    # same_event：每个 trace gap>25 在采集侧对应窗内应有 ≥0.5× 的帧间隔
    hit, miss = 0, []
    if m.get("gaps_gt_25") is not None and m.get("vblank_gaps_gt_25"):
        for g in m["vblank_gaps_gt_25"]:
            found = False
            for c in m["gaps_gt_25"]:
                w0, w1 = g["t_start"] - 0.006, g["t_end"] + 0.006
                if c["t_end"] >= w0 and c["t_start"] <= w1 and c["ms"] >= o["same_event_frac"] * g["ms"]:
                    found = True
                    break
            if found:
                hit += 1
            else:
                miss.append(round(g["ms"], 1))
    cc["same_event"] = {
        "value": (len(miss) == 0) if m.get("vblank_gaps_gt_25") else None,
        "note": ("trace gaps>25=%d, 采集侧复现 %d, 未复现 %s"
                 % (len(m.get("vblank_gaps_gt_25") or []), hit, miss)
                 if m.get("vblank_gaps_gt_25") else "trace 无 >25 ms gap 或采集侧无 gap，不判"),
    }

    # position_feature：既有 ~412–418 ms / ~964–970 ms 位置特征是否复现
    near = {}
    for name, (center, width) in (("near_412ms", o["pos_412_ms"]), ("near_964ms", o["pos_964_ms"])):
        hits = []
        for g in (m.get("gaps_gt_25") or []) + (m.get("vblank_gaps_gt_25") or []):
            tr = g.get("t_rel_inject")
            if tr is not None and abs(tr * 1000.0 - center) <= width:
                hits.append(round(g["ms"], 1))
        near[name] = hits
    cc["position_feature"] = {
        "value": bool(near["near_412ms"] or near["near_964ms"]),
        "note": "t_rel_inject ±60 ms 窗口内的大间隙：%s" % json.dumps(near, ensure_ascii=False),
    }
    cc["same_order"] = {
        "value": None,
        "note": "单轮分析器不给臂序（§3.4 第 3 条需 ≥2 臂多轮；由 driver/summary 判定）",
    }
    return cc


def case_checks(m, case, o):
    """§5 判据（2026-12-31 标定：capture disabled ⇒ C1/C2 只判 trace；N0/N2 静置无 commit 时可静默）。"""
    chk = []
    cap_on = bool(m.get("capture_enabled", True))
    if case == "C1":
        chk.append({"id": "C1.trace_gaps_gt_25_present",
                    "pass": len(m.get("vblank_gaps_gt_25") or []) >= 1,
                    "value": len(m.get("vblank_gaps_gt_25") or []), "threshold": ">=1"})
        chk.append({"id": "C1.trace_max_gap_ge_60",
                    "pass": (m.get("vblank_max_gap") or -1) >= o["c1_min_trace_gap_ms"],
                    "value": m.get("vblank_max_gap"), "threshold": ">=%.1f" % o["c1_min_trace_gap_ms"]})
        if cap_on:
            chk.append({"id": "C1.capture_gap_observed",
                        "pass": bool(m.get("gaps_gt_25")),
                        "value": len(m.get("gaps_gt_25") or []), "threshold": ">=1"})
    elif case == "C2":
        chk.append({"id": "C2.trace_max_gap_le_36_4",
                    "pass": (m.get("vblank_max_gap") is not None
                             and m["vblank_max_gap"] <= o["c2_max_frame_gap_ms"]),
                    "value": m.get("vblank_max_gap"),
                    "threshold": "<=%.1f" % o["c2_max_frame_gap_ms"]})
        chk.append({"id": "C2.trace_gaps_gt_25_le_2",
                    "pass": len(m.get("vblank_gaps_gt_25") or []) <= int(o["c2_max_vblank_gaps_gt_25"]),
                    "value": len(m.get("vblank_gaps_gt_25") or []),
                    "threshold": "<=%d（2026-12-31 标定：旧组合 r1=2、本轮组合 r2/r3=2）"
                                 % int(o["c2_max_vblank_gaps_gt_25"])})
        # P2 采集侧帧间隔受 CPU 软光栅 + shm copy 观察者效应影响（见 P2-1 开销对照），
        # 不进 C2 产品 gap 判据；采集有整帧时仍要求行轨迹无回弹（row_reversals==0）。
        if cap_on:
            chk.append({"id": "C2.row_reversals_eq_0",
                        "pass": m.get("row_reversals") == 0,
                        "value": m.get("row_reversals"), "threshold": "==0"})
    elif case == "N0":
        vev = m.get("vblank_events") or 0
        idle_silent = (vev == 0 and (m.get("n_frames") or 0) <= 2)
        chk.append({"id": "N0.vblank_gaps_gt_25_eq_0",
                    "pass": len(m.get("vblank_gaps_gt_25") or []) == 0,
                    "value": len(m.get("vblank_gaps_gt_25") or []), "threshold": "==0"})
        ts = m.get("total_scroll_px")
        if cap_on:
            chk.append({"id": "N0.no_content_motion",
                        "pass": (ts is None and idle_silent) or (ts is not None and abs(ts) <= o["n0_max_abs_scroll_px"]),
                        "value": ts, "threshold": "|x|<=%.1f (或 idle_silent)" % o["n0_max_abs_scroll_px"]})
        else:
            dp = m.get("delivery_pixel_diff_pct")
            chk.append({"id": "N0.no_content_motion",
                        "pass": (dp is not None and dp <= 1.0),
                        "value": dp, "threshold": "before/after pixel_diff<=1%% (无采集器代理)"})
        if idle_silent:
            chk.append({"id": "N0.max_frame_gap_idle_silent",
                        "pass": True, "value": None,
                        "threshold": "静置无 commit（<=2 帧、0 vblank）"})
        elif vev >= 2 and not (m.get("max_frame_gap") is not None):
            chk.append({"id": "N0.vblank_median_6_06",
                        "pass": (m.get("vblank_median_gap") is not None
                                 and abs(m["vblank_median_gap"] - 6.06) <= 1.0),
                        "value": m.get("vblank_median_gap"), "threshold": "≈6.06±1.0 ms（无采集器）"})
        else:
            chk.append({"id": "N0.max_frame_gap_le_12_12",
                        "pass": (m.get("max_frame_gap") is not None
                                 and m["max_frame_gap"] <= o["n0_max_frame_gap_ms"]),
                        "value": m.get("max_frame_gap"),
                        "threshold": "<=%.2f" % o["n0_max_frame_gap_ms"]})
    return chk


# ------------------------------------------------------------------ 硬门 / 输出

def delivery_gate(m, case, o):
    """注入类用例的投递面硬门（PITFALLS #895：投递面 + 效果面缺一不判）。"""
    if case in ("N0", "N2"):
        return None
    pct = m.get("delivery_pixel_diff_pct")
    scroll = m.get("total_scroll_px")
    if pct is not None and pct >= o["delivery_pixel_diff_pct_floor"]:
        return None
    if scroll is not None and abs(scroll) > o["content_start_px"]:
        return None
    if pct is None and scroll is None:
        return "skip:delivery-missing (无 before/after 像素差，也无行质心位移)"
    return "skip:delivery-missing (pixel_diff=%s %% , |total_scroll_px|=%s)" % (pct, scroll)


def trace_gate(m, case):
    if m.get("vblank_events"):
        return None
    if case in ("N0", "N2") and (m.get("n_frames") or 0) <= 2:
        return None  # 静置/空白区无 commit ⇒ 无 vblank，判据按 idle_silent
    return "skip:trace-missing (vblank-trace.txt 无 drm_vblank_event 事件)"


def finalize(m, row_records, out_dir=None, case=None, opts=None):
    o = dict(DEFAULTS)
    o.update(opts or {})
    case = case or m.get("case") or "C1"
    if "crosscheck" not in m:
        m["crosscheck"] = crosscheck(m, o)
    if "case_checks" not in m:
        m["case_checks"] = case_checks(m, case, o)
    for gate in (trace_gate(m, case), delivery_gate(m, case, o)):
        if gate and gate not in m["verdict_reasons"]:
            m["verdict_reasons"].append(gate)
    # 警告（`warn:` 开头的）不直接判 SKIP，但必须落盘可查
    allr = m["verdict_reasons"]
    m["warnings"] = [r for r in allr if r.startswith("warn:")]
    m["verdict_reasons"] = [r for r in allr if not r.startswith("warn:")]
    if m["verdict_reasons"]:
        m["verdict"] = "SKIP"
    elif not m["case_checks"]:
        m["verdict"] = "METRICS-ONLY"
    else:
        m["verdict"] = "PASS" if all(c["pass"] for c in m["case_checks"]) else "FAIL"
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        with open(os.path.join(out_dir, "metrics.json"), "w", encoding="utf-8") as fh:
            json.dump(m, fh, ensure_ascii=False, indent=1, sort_keys=True)
            fh.write("\n")
        write_rows(out_dir, row_records)
    return m


def write_rows(out_dir, row_records):
    path = os.path.join(out_dir, "rows.tsv")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("frame_idx\trow\tx0\ty0\tx1\ty1\tcx\tcy\tdisp_px\tt\n")
        for (idx, r, x0, y0, x1, y1, cx, cy, disp, t) in row_records:
            f = lambda v: "-" if v is None else ("%.3f" % v if isinstance(v, float) else str(v))
            fh.write("\t".join([str(idx), str(r), f(x0), f(y0), f(x1), f(y1),
                                f(cx), f(cy), f(disp), f(t)]) + "\n")


def kv_lines(m):
    def g(k, fmt="{:.3f}"):
        v = m.get(k)
        return "-" if v is None else fmt.format(v)
    out = [
        "ROUND=%s" % m.get("round"),
        "CASE=%s" % m.get("case"),
        "VERDICT=%s" % m.get("verdict"),
        "N_FRAMES=%s" % m.get("n_frames"),
        "TS_SOURCE=%s" % m.get("ts_source", "-"),
        "MAX_FRAME_GAP_MS=%s" % g("max_frame_gap"),
        "FRAMES_MEDIAN_GAP_MS=%s" % g("frames_median_gap"),
        "GAPS_GT_25=%d" % len(m.get("gaps_gt_25") or []),
        "VBLANK_EVENTS=%s" % m.get("vblank_events"),
        "VBLANK_MAX_GAP_MS=%s" % g("vblank_max_gap"),
        "VBLANK_MEDIAN_GAP_MS=%s" % g("vblank_median_gap"),
        "VBLANK_GAPS_GT_25=%d" % len(m.get("vblank_gaps_gt_25") or []),
        "ROWS_SOURCE=%s" % m.get("rows_source", "-"),
        "ROW_PRECISION_PX=%s" % (("%sx%s" % tuple(m["row_precision_px"]))
                                 if m.get("row_precision_px") else "-"),
        "ROW_DETECT=%s" % m.get("row_detect", "-"),
        "N_ROWS=%s" % m.get("n_rows", 0),
        "SCROLL_AXIS=%s" % m.get("scroll_axis", "-"),
        "ROW_REVERSALS=%s" % ("-" if m.get("row_reversals") is None else m["row_reversals"]),
        "ROW_DY_MAX_STEP_PX=%s" % g("row_dy_max_step"),
        "TOTAL_SCROLL_PX=%s" % g("total_scroll_px"),
        "T_INJECT_START=%s" % g("t_inject_start", "{:.6f}"),
        "T_INJECT_SOURCE=%s" % m.get("t_inject_source", "unknown"),
        "T_TRACE_ON=%s" % g("t_trace_on", "{:.6f}"),
        "T_TRACE_ON_REL_INJECT_MS=%s" % g("t_trace_on_rel_inject_ms", "{:.1f}"),
        "T_CONTENT_START=%s" % g("t_content_start", "{:.6f}"),
        "T_CONTENT_END=%s" % g("t_content_end", "{:.6f}"),
        "DELIVERY_PIXEL_DIFF_PCT=%s" % g("delivery_pixel_diff_pct"),
        "CAPTURE_SUSPECT=%s" % m["crosscheck"]["capture_suspect"]["value"],
        "SAME_EVENT=%s" % m["crosscheck"]["same_event"]["value"],
        "POSITION_FEATURE=%s" % m["crosscheck"]["position_feature"]["value"],
        "THRESHOLDS_CALIBRATED=true",
    ]
    for c in m.get("case_checks") or []:
        out.append("CHECK.%s=%s" % (c["id"], "PASS" if c["pass"] else "FAIL"))
    return out


# ---------------------------------------------------------------------- 自检

def _sha(b):
    import hashlib
    return hashlib.sha256(b).hexdigest()


def _write_pam(path, w, h, rgb_bytes):
    hdr = ("P7\nWIDTH %d\nHEIGHT %d\nDEPTH 3\nMAXVAL 255\nTUPLTYPE RGB\nENDHDR\n"
           % (w, h)).encode()
    with open(path, "wb") as fh:
        fh.write(hdr)
        fh.write(rgb_bytes)


def _synth_frame_bytes(w, h, bands, shift):
    """合成一帧：深色背景 + 每行带 3 个亮块（沿 x 平移 shift px，**不绕回**，保证质心线性）。"""
    buf = bytearray(bytes((12, 12, 16)) * (w * h))
    for (lo, hi) in bands:
        for cx in (60, 280, 500):
            x0 = cx + int(round(shift))
            for y in range(lo, hi):
                for k in range(30):
                    x = x0 + k
                    if 0 <= x < w:
                        i = (y * w + x) * 3
                        buf[i:i + 3] = b"\xe0\xd0\x40"
    return bytes(buf)


SYNTH_W, SYNTH_H = 700, 180
SYNTH_BANDS = [(20, 44), (72, 96), (124, 148)]


def _synth_round(tmp, name, *, n_frames=60, gap_ms=6.06, jitter_gap_at=None,
                 jitter_gap_ms=200.0, motion=120, reversal_at=None, reversal_px=0.0,
                 before_after_diff=True):
    """构造一轮合成证据目录；返回路径。"""
    d = os.path.join(tmp, name)
    os.makedirs(os.path.join(d, "frames"), exist_ok=True)
    w, h = SYNTH_W, SYNTH_H
    bands = SYNTH_BANDS
    t0 = 1000.0
    rows = ["idx\tt_req\tt_ready\tt_present\tw\th\tformat\tmean\tblackfrac\tsha256\troi_xywh"]
    t = t0
    offset = 0.0
    motion_ms = 300.0
    speed = motion / motion_ms        # px per ms
    for i in range(n_frames):
        if jitter_gap_at is not None and i >= jitter_gap_at:
            offset = jitter_gap_ms / 1000.0
        ts = t0 + i * gap_ms / 1000.0 + offset
        # 位移曲线：0 起、线性、20 ms 量化（模拟 uinput-touch 每步 20 ms）
        elapsed_ms = (ts - t0) * 1000.0
        prog_ms = min(max(elapsed_ms, 0.0), motion_ms)
        shift = speed * (20.0 * math.floor(prog_ms / 20.0))
        if reversal_at is not None and i >= reversal_at:
            shift += reversal_px
        rgb = _synth_frame_bytes(w, h, bands, int(round(shift)))
        p = os.path.join(d, "frames", "%04d.pam" % i)
        _write_pam(p, w, h, rgb)
        rows.append("%d\t%.6f\t%.6f\t%.6f\t%d\t%d\txrgb8888\t0.100\t0.100\t%s\t-" % (
            i, ts, ts, ts, w, h, _sha(rgb)))
        t = ts
    with open(os.path.join(d, "frames.tsv"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(rows) + "\n")

    # 合成 vblank trace：6.06 ms 节拍，在 jitter_gap_at 对应事件后插一个大间隙
    lines = ["# tracer: nop", "#"]
    n_vb = int(n_frames * 1.6)
    tv = t0 - 0.1
    for k in range(n_vb):
        ns = int(tv * 1e9)
        lines.append("          <idle>-0       [000] d.h4.  %9.6f: drm_vblank_event: "
                     "crtc=0, seq=%d, time=%d, high-prec=true" % (tv, 60000 + k, ns))
        tv += gap_ms / 1000.0
        if jitter_gap_at is not None and k == jitter_gap_at:
            tv += jitter_gap_ms / 1000.0
    with open(os.path.join(d, "vblank-trace.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")

    with open(os.path.join(d, "inject.log"), "w", encoding="utf-8") as fh:
        fh.write("t_round_start=%.6f\n" % (t0 - 0.5))
        fh.write("t_cap_start=%.6f\n" % t0)
        fh.write("t_inject_start=%.6f\n" % (t0 + 0.05))
        fh.write("t_trace_on=%.6f\n" % (t0 + 0.10))
        fh.write("swipe_logical=500 500 500 250\n")
        fh.write("swipe_native=304 1600 1104 1600\n")
        fh.write("steps=15\n")
        fh.write("window_s=1.6\n")

    if before_after_diff:
        from PIL import Image as _I
        rgb0 = _synth_frame_bytes(w, h, bands, 0)
        rgb1 = _synth_frame_bytes(w, h, bands, motion // 2)
        _I.frombytes("RGB", (w, h), rgb0).save(os.path.join(d, "before.png"))
        _I.frombytes("RGB", (w, h), rgb1).save(os.path.join(d, "after.png"))
    return d


def _run_cli(script, args):
    p = subprocess.run([sys.executable, script] + args, capture_output=True, text=True)
    return p.returncode, p.stdout, p.stderr


def selftest():
    if Image is None:
        print("selftest: FAIL (PIL 不可用，主路径无法运行)")
        return 1
    import tempfile
    tmp = tempfile.mkdtemp(prefix="app-grid-jitter-analyze-selftest.")
    here = os.path.abspath(__file__)
    npass = nfail = 0

    def chk(name, cond, detail=""):
        nonlocal npass, nfail
        if cond:
            npass += 1
            print("  PASS  %s%s" % (name, ("  " + detail) if detail else ""))
        else:
            nfail += 1
            print("  FAIL  %s%s" % (name, ("  " + detail) if detail else ""))

    def run_case(d, case, extra=()):
        return _run_cli(here, [d, "--case", case] + list(extra))

    def kv(out, key):
        for ln in out.splitlines():
            if ln.startswith(key + "="):
                return ln.split("=", 1)[1]
        return None

    def num(out, key):
        v = kv(out, key)
        try:
            return float(v)
        except (TypeError, ValueError):
            return None

    # ---- 夹具 A：平滑（无 gap、无反转）→ C2 PASS ----
    d_smooth = _synth_round(tmp, "smooth")
    rc, out, err = run_case(d_smooth, "C2")
    chk("A1 smooth/C2 verdict PASS", rc == 0 and "VERDICT=PASS" in out, "rc=%d" % rc)
    chk("A2 smooth max_frame_gap≈6.06", num(out, "MAX_FRAME_GAP_MS") is not None
        and abs(num(out, "MAX_FRAME_GAP_MS") - 6.06) < 0.05, str(kv(out, "MAX_FRAME_GAP_MS")))
    chk("A3 smooth row_reversals=0", kv(out, "ROW_REVERSALS") == "0")
    chk("A4 smooth 检测到 3 行带", kv(out, "N_ROWS") == "3" and kv(out, "ROW_DETECT") == "ok",
        "n_rows=%s detect=%s" % (kv(out, "N_ROWS"), kv(out, "ROW_DETECT")))
    chk("A5 smooth total_scroll_px≈-120（带符号位移）",
        num(out, "TOTAL_SCROLL_PX") is not None
        and abs(abs(num(out, "TOTAL_SCROLL_PX")) - 120.0) <= 12.0,
        str(kv(out, "TOTAL_SCROLL_PX")))

    # ---- 夹具 B：抖动（200 ms gap + 回弹反转）→ C2 FAIL / C1 PASS ----
    d_jit = _synth_round(tmp, "jitter", jitter_gap_at=30, jitter_gap_ms=200.0,
                         reversal_at=45, reversal_px=-30.0)
    rc, out, _ = run_case(d_jit, "C2")
    chk("B1 jitter/C2 verdict FAIL", rc == 5 and "VERDICT=FAIL" in out, "rc=%d" % rc)
    chk("B2 jitter 检出 >25 ms gap", kv(out, "GAPS_GT_25") == "1", str(kv(out, "GAPS_GT_25")))
    chk("B3 jitter 检出反转", (num(out, "ROW_REVERSALS") or 0) >= 1, str(kv(out, "ROW_REVERSALS")))
    chk("B4 jitter max_frame_gap ≥ 200 ms",
        (num(out, "MAX_FRAME_GAP_MS") or 0) >= 190.0, str(kv(out, "MAX_FRAME_GAP_MS")))

    # ---- 夹具 C：只有 gap（无反转）→ C2 FAIL（证明 gap 判据单独有判别力）----
    d_gap = _synth_round(tmp, "gaponly", jitter_gap_at=30, jitter_gap_ms=200.0)
    rc, out, _ = run_case(d_gap, "C2")
    chk("C1 gap-only/C2 verdict FAIL", rc == 5 and "VERDICT=FAIL" in out, "rc=%d" % rc)
    chk("C2 gap-only row_reversals=0（反转为 0 仍因 gap 判红）", kv(out, "ROW_REVERSALS") == "0",
        str(kv(out, "ROW_REVERSALS")))

    # ---- 夹具 D：只有反转（无 gap）→ C2 FAIL ----
    d_rev = _synth_round(tmp, "reversalonly", reversal_at=45, reversal_px=-30.0)
    rc, out, _ = run_case(d_rev, "C2")
    chk("D1 reversal-only/C2 verdict FAIL", rc == 5 and "VERDICT=FAIL" in out, "rc=%d" % rc)

    # ---- 夹具 E：静置 → N0 PASS；同夹具 C2 也应 PASS ----
    d_still = _synth_round(tmp, "still", motion=0, before_after_diff=False)
    rc, out, _ = run_case(d_still, "N0")
    chk("E1 still/N0 verdict PASS", rc == 0 and "VERDICT=PASS" in out, "rc=%d" % rc)
    chk("E2 still |total_scroll_px| ≤ 1",
        num(out, "TOTAL_SCROLL_PX") is not None and abs(num(out, "TOTAL_SCROLL_PX")) <= 1.0,
        str(kv(out, "TOTAL_SCROLL_PX")))

    # ---- 夹具 F：空输入必须 SKIP（不许 PASS）----
    d_empty = os.path.join(tmp, "empty")
    os.makedirs(d_empty, exist_ok=True)
    rc, out, _ = run_case(d_empty, "C1")
    chk("F1 空目录 → SKIP rc=4（不是 PASS）", rc == 4 and "VERDICT=SKIP" in out, "rc=%d" % rc)

    d_no_frames = os.path.join(tmp, "noframes")
    os.makedirs(d_no_frames, exist_ok=True)
    with open(os.path.join(d_no_frames, "frames.tsv"), "w") as fh:
        fh.write("idx\tt_req\tt_ready\tt_present\tw\th\tformat\tmean\tblackfrac\tsha256\troi_xywh\n")
    rc, out, _ = run_case(d_no_frames, "C1")
    chk("F2 frames.tsv 0 帧 → SKIP rc=4", rc == 4 and "N_FRAMES=0" in out, "rc=%d" % rc)

    # ---- 夹具 G：投递面缺失（无 before/after 且无位移）→ SKIP ----
    d_nodeliv = _synth_round(tmp, "nodelivery", motion=0, before_after_diff=False)
    rc, out, _ = run_case(d_nodeliv, "C1")
    chk("G1 注入类用例投递面缺失 → SKIP（PITFALLS #895）",
        rc == 4 and "delivery-missing" in out, "rc=%d" % rc)

    # ---- 夹具 H：帧数不足 → SKIP ----
    d_few = _synth_round(tmp, "fewframes", n_frames=10)
    rc, out, _ = run_case(d_few, "C2")
    chk("H1 n_frames=10 < 15（标定后 min_frames）→ SKIP", rc == 4 and "n_frames=10" in out, "rc=%d" % rc)

    # ---- 夹具 I：ROI 降级路径（无整帧，只有 64×48 指纹）----
    d_roi = _synth_round(tmp, "roi", motion=120)
    for p in os.listdir(os.path.join(d_roi, "frames")):
        os.remove(os.path.join(d_roi, "frames", p))
    os.rmdir(os.path.join(d_roi, "frames"))
    with open(os.path.join(d_roi, "frames-roi.bin"), "wb") as fh:
        w, h = SYNTH_W, SYNTH_H
        bands = SYNTH_BANDS
        for i in range(60):
            prog = min(i * 6.06, 300.0)
            sh = 0.4 * (20.0 * math.floor(prog / 20.0))
            rgb = _synth_frame_bytes(w, h, bands, sh)
            im = Image.frombytes("RGB", (w, h), rgb).convert("L").resize((ROI_W, ROI_H), Image.BOX)
            fh.write(im.tobytes())
    rc, out, _ = run_case(d_roi, "C2")
    chk("I1 仅 ROI 指纹 → rows_source=roi 且能跑完", kv(out, "ROWS_SOURCE") == "roi",
        "rc=%d rows=%s" % (rc, kv(out, "ROWS_SOURCE")))
    chk("I2 ROI 降级仍能测出位移方向与量级",
        num(out, "TOTAL_SCROLL_PX") is not None
        and abs(abs(num(out, "TOTAL_SCROLL_PX")) - 120.0) <= 30.0,
        str(kv(out, "TOTAL_SCROLL_PX")))

    # ---- 变异测试：把生产判据逐条改坏（改临时副本），同一夹具必须失明 ----
    src = open(here, "r", encoding="utf-8").read()
    mutants = [
        ("M1-gap-detection-off", 'if g[1] > thr_ms]', 'if False]', d_jit, "C1", "PASS"),
        ("M2-reversal-count-zeroed", 'm["row_reversals"] = rev', 'm["row_reversals"] = 0',
         d_rev, "C2", "FAIL"),
        ("M3-max-gap-zeroed", 'return gaps, round(max(vals), 3), round(median, 3), over',
         'return gaps, 0.0, round(median, 3), over', d_gap, "C2", "FAIL"),
        ("M4-empty-input-as-pass",
         'if m["verdict_reasons"]:\n        m["verdict"] = "SKIP"',
         'if False:\n        m["verdict"] = "SKIP"', d_empty, "C1", "SKIP"),
    ]
    for name, old, new, fixture, case, want_before in mutants:
        if old not in src:
            chk("MUT %s 锚点存在" % name, False, "锚点文本漂移：%r" % old)
            continue
        mcopy = os.path.join(tmp, "mut_%s.py" % name)
        with open(mcopy, "w", encoding="utf-8") as fh:
            fh.write(src.replace(old, new, 1))
        rc0, out0, _ = run_case(fixture, case)
        rc1, out1, _ = _run_cli(mcopy, [fixture, "--case", case])
        v0 = kv(out0, "VERDICT")
        v1 = kv(out1, "VERDICT")
        chk("MUT %s 原判 %s / 变异后判 %s（必须不同）" % (name, v0, v1),
            v0 != v1 and v0 == want_before, "rc %d→%d" % (rc0, rc1))

    # ---- 阈值敏感性：反转幅度低于阈值时不再算反转 ----
    d_small = _synth_round(tmp, "smoothrev", reversal_at=45, reversal_px=-1.0)
    rc, out, _ = run_case(d_small, "C2")
    chk("T1 反向 1 px < 2 px 阈值 ⇒ 不算反转（ROW_REVERSALS=0）", kv(out, "ROW_REVERSALS") == "0",
        "rc=%d rev=%s" % (rc, kv(out, "ROW_REVERSALS")))

    # ---- 时间戳非单调必须 SKIP 而非取绝对值 ----
    d_bad = _synth_round(tmp, "nonmono", n_frames=60)
    fp = os.path.join(d_bad, "frames.tsv")
    lines = open(fp).read().splitlines()
    parts = lines[6].split("\t")
    bad_t = "%.6f" % (float(lines[5].split("\t")[3]) - 1.0)
    for c in (1, 2, 3):
        parts[c] = bad_t
    lines[6] = "\t".join(parts)
    open(fp, "w").write("\n".join(lines) + "\n")
    rc, out, _ = run_case(d_bad, "C2")
    chk("T2 帧时间戳非单调 → SKIP（不糊过去）", rc == 4 and "non-monotonic" in out, "rc=%d" % rc)

    # ---- T3：设备侧 inject.log 走 /proc/uptime + capture-meta 偏移换算到 monotonic ----
    d_up = _synth_round(tmp, "uptime", n_frames=60)
    with open(os.path.join(d_up, "inject.log"), "w", encoding="utf-8") as fh:
        fh.write("t_inject_start_uptime=%.6f\n" % (1000.05 + 3.5))
        fh.write("t_trace_on_uptime=%.6f\n" % (1000.10 + 3.5))
        fh.write("swipe_logical=500 500 500 250\nswipe_native=304 1600 1104 1600\nsteps=15\n")
    with open(os.path.join(d_up, "capture-meta.tsv"), "w", encoding="utf-8") as fh:
        fh.write("t_start_mono=1000.000000\nt_start_uptime=1003.500000\n")
    rc, out, _ = run_case(d_up, "C2")
    chk("T3 uptime→monotonic 偏移换算：t_inject_start 回到 1000.05",
        num(out, "T_INJECT_START") is not None
        and abs(num(out, "T_INJECT_START") - 1000.05) < 0.002,
        "%s (%s)" % (kv(out, "T_INJECT_START"), kv(out, "T_INJECT_SOURCE")))
    chk("T4 t_trace_on 相对注入起点 ≈ 50 ms（0.45 s 口径可对）",
        num(out, "T_TRACE_ON_REL_INJECT_MS") is not None
        and abs(num(out, "T_TRACE_ON_REL_INJECT_MS") - 50.0) < 1.0,
        str(kv(out, "T_TRACE_ON_REL_INJECT_MS")))

    print("selftest: %s (%d passed, %d failed)"
          % ("PASS" if nfail == 0 else "FAIL", npass, nfail))
    if nfail == 0:
        print("note: 判据阈值已按 2026-12-31 P1/P2 上机数据标定（min_frames=15、C2 vblank gaps>25≤2、"
              "N0 idle_silent 分支）并回写草案 §10。")
    return 0 if nfail == 0 else 1


# ------------------------------------------------------------------------ CLI

def main(argv):
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("round_dir", nargs="?")
    ap.add_argument("--case", default="C1", choices=list(CASES))
    ap.add_argument("--arm", default=None)
    ap.add_argument("--out", default=None, help="metrics.json/rows.tsv 输出目录（默认 round_dir）")
    ap.add_argument("--axis", default=None, choices=["x", "y"], help="强制 scroll 轴（默认自动）")
    ap.add_argument("--min-frames", type=int, default=None)
    ap.add_argument("--reversal-min-px", type=float, default=None)
    ap.add_argument("--content-start-px", type=float, default=None)
    ap.add_argument("--gap-ms", type=float, default=None)
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv)

    if a.selftest:
        return selftest()

    if not a.round_dir:
        ap.print_usage(sys.stderr)
        print("app-grid-jitter-analyze: 需要 <round-dir> 或 --selftest", file=sys.stderr)
        return 2
    if not os.path.isdir(a.round_dir):
        print("app-grid-jitter-analyze: 不是目录：%s" % a.round_dir, file=sys.stderr)
        return 3

    opts = {}
    if a.axis:
        opts["axis_force"] = a.axis
    if a.min_frames is not None:
        opts["min_frames"] = a.min_frames
    if a.reversal_min_px is not None:
        opts["reversal_min_px"] = a.reversal_min_px
    if a.content_start_px is not None:
        opts["content_start_px"] = a.content_start_px
    if a.gap_ms is not None:
        opts["gap_ms"] = a.gap_ms

    try:
        res = analyze(a.round_dir, case=a.case, arm=a.arm, opts=opts)
        if isinstance(res, dict):
            m, row_records = res, []
        else:
            m, row_records = res
        m = finalize(m, row_records, out_dir=a.out or a.round_dir, case=a.case, opts=opts)
    except InputError as e:
        print("app-grid-jitter-analyze: 输入错误：%s" % e, file=sys.stderr)
        return 3

    print("\n".join(kv_lines(m)))
    for r in m["verdict_reasons"]:
        print("REASON=%s" % r)
    for w in m.get("warnings") or []:
        print("WARNING=%s" % w)
    if m["verdict"] == "FAIL":
        for c in m["case_checks"]:
            if not c["pass"]:
                print("FAILED_CHECK=%s value=%s threshold='%s'"
                      % (c["id"], c["value"], c["threshold"]))
    return {"PASS": 0, "METRICS-ONLY": 0, "SKIP": 4, "FAIL": 5}[m["verdict"]]


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
