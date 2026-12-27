#!/usr/bin/env python3
"""assert_lib.py — 夹具平台的断言原语库（host-only，只读观察面）。

统一契约：
  assert_lib.py <primitive> [--args...]
  退出码：0=PASS / 1=FAIL / 4=BLOCKED（依赖/证据缺失）/ 5=SKIP（如日志源缺失）
  stdout：KEY=VALUE 读数（一行一个），原始读数由调用方（fixture_runner）落盘到
          $FIXTURE_OUT/effects|negative/assert-<n>.txt。

原语（与 device/drafts/fixture-platform-runner-20261226.md §4.1 对齐）：
  screen_bbox   两帧 PNG 区域像素 diff（PIL 裁区域；口径同 ux-capture 的 changed/ratio/bbox）
  screen_px     单点像素颜色容差
  a11y          AT-SPI 树（JSON 或文本）名字/path 命中
  prop          属性/读回 KEY=VALUE（wlr-randr/gsettings/dumpsys/getprop 快照）
  no_log        日志时间窗内不得命中正则；日志源缺失只 SKIP
  audio_metrics 裸 PCM -> audio-metrics.py 指标 + 场景阈值
  transform     显示变换/输出列表（读 readback 快照）
  display_off   屏态终态读回（drm_dpms=Off / bl_power=4；可选 suspend_stats 增量）
  exit_restore  基线 vs 恢复后读回逐字段比对（不一致 RESTORE_FAIL）
  process       进程计数（只读快照里的 ps_<comm>=，禁用 pgrep -x 的来源）
  qmp_serial    串口日志令牌
  uia           uiautomator XML 控件文本/资源 id
  screen_has_text  可选 OCR；无 OCR 源时 SKIP(source_absent)

本脚步不连设备（host-only）：只读证据目录里的观察面文件；采集由 adapters/observe.sh
与 device/fixtures/device/*.sh 负责。--selftest 用合成证据离线自证（不碰设备）。
"""

import json
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]  # device/fixtures/asserts/assert_lib.py -> repo root

PRIMITIVES = (
    "screen_bbox", "screen_px", "a11y", "prop", "no_log", "audio_metrics",
    "transform", "display_off", "exit_restore", "process", "qmp_serial", "uia",
    "screen_has_text",
)

HELP = """usage: assert_lib.py <primitive> [args...]
       assert_lib.py --selftest
       assert_lib.py --help
primitives: """ + ", ".join(PRIMITIVES) + """

退出码：0=PASS 1=FAIL 4=BLOCKED 5=SKIP（stdout 为 KEY=VALUE 读数）
环境：FIXTURE_OUT（证据根）、FIXTURE_EVIDENCE_DIR（可选）、FIXTURE_NEG（0/1）"""


class Ctx:
    def __init__(self, out=None, evidence_dir=None, neg=False, root=ROOT):
        self.out = Path(out) if out else None
        self.evidence_dir = Path(evidence_dir) if evidence_dir else None
        self.neg = neg
        self.root = Path(root)

    def resolve(self, path):
        """把相对路径按证据根解析；显式绝对路径原样。"""
        p = Path(path)
        if p.is_absolute():
            return p
        if p.exists():
            return p
        if self.out is not None:
            candidate = self.out / p
            if candidate.exists():
                return candidate
            return candidate
        return p


def find_latest(ctx, patterns):
    if ctx.out is None:
        return None
    cands = []
    for pat in patterns:
        cands.extend(ctx.out.glob(pat))
    cands = [p for p in cands if p.is_file()]
    if not cands:
        return None
    cands.sort(key=lambda p: (p.stat().st_mtime, str(p)))
    return cands[-1]


def parse_kv(text):
    """解析 KEY=VALUE 与 Android `[key]: [value]` 两类快照行。"""
    kv = {}
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        m = re.match(r"^([A-Za-z0-9_.:-]+)=(.*)$", line)
        if m:
            kv[m.group(1)] = m.group(2).strip()
            continue
        m = re.match(r"^\[([^\]]+)\]:\s*\[(.*)\]$", line)
        if m:
            kv[m.group(1)] = m.group(2).strip()
    return kv


def split_opt(argv, name, default=None, value_required=True):
    """极简选项解析：返回 (value, rest)。支持 --k=v 与 --k v。"""
    rest = []
    found = default
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == name:
            if value_required:
                if i + 1 >= len(argv):
                    raise ValueError("%s 缺值" % name)
                found = argv[i + 1]
                i += 2
            else:
                found = True
                i += 1
            continue
        if a.startswith(name + "="):
            found = a[len(name) + 1:]
            i += 1
            continue
        rest.append(a)
        i += 1
    return found, rest


def parse_cmp_token(tok):
    """解析 `>=0.02` / `<0.005` / `>= 2` 这类比较表达式。"""
    for op in (">=", "<=", "==", ">", "<"):
        if tok.startswith(op):
            return op, tok[len(op):].strip()
    raise ValueError("比较表达式需以 >= <= == > < 开头：%r" % tok)


def cmp_ok(op, actual, expected):
    if op == ">=":
        return actual >= expected
    if op == "<=":
        return actual <= expected
    if op == ">":
        return actual > expected
    if op == "<":
        return actual < expected
    if op == "==":
        return actual == expected
    raise ValueError("unknown op %r" % op)


# ------------------------------------------------------------------ primitives

def prim_screen_bbox(ctx, argv):
    base = frame = region_s = tag = None
    tol = 0
    crit = None
    i = 0
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--base":
                base = rest[1]; rest = rest[2:]
            elif a == "--frame":
                frame = rest[1]; rest = rest[2:]
            elif a == "--region":
                region_s = rest[1]; rest = rest[2:]
            elif a == "--tol":
                tol = int(rest[1]); rest = rest[2:]
            elif a == "--tag":
                tag = rest[1]; rest = rest[2:]
            elif a == "--diff-ratio":
                if len(rest) < 2:
                    raise ValueError("--diff-ratio 缺比较表达式")
                crit = parse_cmp_token(rest[1]); rest = rest[2:]
            elif a.startswith("--diff-ratio"):
                crit = parse_cmp_token(a[len("--diff-ratio"):]); rest = rest[1:]
            else:
                raise ValueError("screen_bbox 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if crit is None:
        return 2, ["error=screen_bbox 需要 --diff-ratio<op><value>"]

    def resolve_frame(name, kind):
        if Path(name).is_file():
            return Path(name)
        kinds = [kind] + [k for k in ("baseline", "capture") if k != kind]
        cands = ["effects/%s-%s.png" % (k, name) for k in kinds] + ["effects/%s.png" % name]
        for rel in cands:
            p = ctx.out / rel if ctx.out else Path(rel)
            if p.is_file():
                return p
        p = ctx.resolve(name)
        return p if p.is_file() else None

    bpath = resolve_frame(base, "baseline") if base else find_latest(ctx, ["effects/baseline-*.png"])
    fpath = resolve_frame(frame, "capture") if frame else find_latest(ctx, ["effects/capture-*.png"])
    if bpath is None or fpath is None:
        return 4, ["error=source_missing", "base=%s" % bpath, "frame=%s" % fpath]
    try:
        from PIL import Image, ImageChops
    except Exception as exc:
        return 4, ["error=dependency_missing", "need=PIL", "detail=%s" % exc]
    try:
        ia = Image.open(str(bpath)); ia.load()
        ib = Image.open(str(fpath)); ib.load()
        ia = ia.convert("RGB"); ib = ib.convert("RGB")
    except Exception as exc:
        return 4, ["error=bad_png", "detail=%s" % exc]
    if ia.size != ib.size:
        return 4, ["error=size_mismatch", "base=%dx%d" % ia.size, "frame=%dx%d" % ib.size]
    w, h = ia.size
    rx, ry, rw, rh = 0, 0, w, h
    if region_s:
        try:
            rx, ry, rw, rh = [int(v) for v in region_s.split(",")]
        except Exception:
            return 2, ["error=region 需为 X,Y,W,H（收到 %r）" % region_s]
        if rx < 0 or ry < 0 or rw <= 0 or rh <= 0 or rx + rw > w or ry + rh > h:
            return 2, ["error=region_out_of_bounds", "image=%dx%d" % (w, h), "region=%s" % region_s]
    if region_s:
        ia = ia.crop((rx, ry, rx + rw, ry + rh))
        ib = ib.crop((rx, ry, rx + rw, ry + rh))
    dm = ImageChops.difference(ia, ib)
    bands = [bd.point(lambda v: 255 if v > tol else 0) for bd in dm.split()]
    mask = ImageChops.lighter(ImageChops.lighter(bands[0], bands[1]), bands[2])
    total = ia.size[0] * ia.size[1]
    changed = total - mask.histogram()[0]
    ratio = changed / float(total) if total else 0.0
    box = mask.getbbox()
    if box:
        bbox = "%d,%d,%d,%d" % (box[0] + rx, box[1] + ry, box[2] - 1 + rx, box[3] - 1 + ry)
    else:
        bbox = "none"
    val_s = crit[1]
    try:
        expected = float(val_s)
    except ValueError:
        return 2, ["error=diff-ratio 阈值不是数字：%r" % val_s]
    ok = cmp_ok(crit[0], ratio, expected)
    verdict = "PASS" if ok else "FAIL"
    lines = [
        "base=%s" % bpath.name,
        "frame=%s" % fpath.name,
        "region=%s" % (region_s or ("0,0,%d,%d" % (w, h))),
        "changed_px=%d" % changed,
        "total_px=%d" % total,
        "ratio=%.6f" % ratio,
        "bbox=%s" % bbox,
        "criterion=ratio%s%s" % (crit[0], val_s),
        "verdict=%s" % verdict,
    ]
    if tag:
        lines.append("tag=%s" % tag)
    return (0 if ok else 1), lines


def prim_screen_px(ctx, argv):
    png = None
    x = y = None
    rgb = None
    tol = 16
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--png":
                png = rest[1]; rest = rest[2:]
            elif a == "--x":
                x = int(rest[1]); rest = rest[2:]
            elif a == "--y":
                y = int(rest[1]); rest = rest[2:]
            elif a == "--rgb":
                rgb = tuple(int(v) for v in rest[1].split(",")); rest = rest[2:]
            elif a == "--tol":
                tol = int(rest[1]); rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("screen_px 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if x is None or y is None or rgb is None or len(rgb) != 3:
        return 2, ["error=screen_px 需要 --x --y --rgb R,G,B"]
    p = ctx.resolve(png) if png else find_latest(ctx, ["effects/capture-*.png", "effects/*.png"])
    if p is None or not Path(p).is_file():
        return 4, ["error=source_missing", "png=%s" % p]
    try:
        from PIL import Image
        im = Image.open(str(p)).convert("RGB")
        actual = im.getpixel((x, y))
    except Exception as exc:
        return 4, ["error=bad_png", "detail=%s" % exc]
    ok = all(abs(actual[i] - rgb[i]) <= tol for i in range(3))
    return (0 if ok else 1), [
        "png=%s" % Path(p).name, "xy=%d,%d" % (x, y),
        "actual_rgb=%d,%d,%d" % actual, "expected_rgb=%d,%d,%d" % rgb,
        "tol=%d" % tol, "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]


def _a11y_texts(data):
    """从 JSON 结构抓所有可能承载名字的字符串（含 name/text/description/path）。"""
    out = []
    if isinstance(data, dict):
        for k, v in data.items():
            if isinstance(v, str) and k in ("name", "text", "description", "path", "role"):
                out.append(v)
            else:
                out.extend(_a11y_texts(v))
    elif isinstance(data, list):
        for item in data:
            out.extend(_a11y_texts(item))
    elif isinstance(data, str):
        out.append(data)
    return out


def prim_a11y(ctx, argv):
    grep = path_needle = explicit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--grep":
                grep = rest[1]; rest = rest[2:]
            elif a == "--path":
                path_needle = rest[1]; rest = rest[2:]
            elif a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("a11y 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not grep and not path_needle:
        return 2, ["error=a11y 需要 --grep NAME 或 --path PATH"]
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p]
    else:
        p = find_latest(ctx, ["effects/capture-a11y-dump.txt", "effects/a11y-dump.json", "effects/a11y-dump.txt",
                              "effects/a11y-*.json", "effects/a11y-*.txt", "effects/baseline-a11y-dump.txt"])
        if p is None:
            return 4, ["error=source_missing", "source=a11y-dump"]
    text = p.read_text(errors="replace")
    matched = 0
    entries = []
    parsed_json = False
    try:
        if text.lstrip().startswith(("[", "{")):
            data = json.loads(text)
            entries = _a11y_texts(data)
            parsed_json = True
    except Exception:
        parsed_json = False
    if parsed_json:
        if grep:
            matched = sum(1 for e in entries if grep in e)
        if path_needle:
            pm = sum(1 for e in entries if e == path_needle or path_needle in e)
            if grep:
                matched = min(matched, pm) if pm else 0
            else:
                matched = pm
    else:
        lines = text.splitlines()
        if grep:
            matched = sum(1 for ln in lines if grep in ln)
        if path_needle:
            pm = sum(1 for ln in lines if path_needle in ln)
            matched = min(matched, pm) if (grep and matched) else (matched if grep else pm)
    ok = matched > 0
    return (0 if ok else 1), [
        "source=%s" % p.name,
        "json=%d" % (1 if parsed_json else 0),
        "grep=%s" % (grep or ""),
        "path=%s" % (path_needle or ""),
        "matched=%d" % matched,
        "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]


PROP_ALIASES = {
    "wlr-randr.transform": "transform",
    "wlr-randr.scale": "scale",
    "wlr-randr.mode": "geom",
    "wlr-randr.geometry": "geom",
    "wlr-randr.outputs": "outputs",
}


def prim_prop(ctx, argv):
    key = eq = ne = contains = explicit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--key":
                key = rest[1]; rest = rest[2:]
            elif a == "--eq":
                eq = rest[1]; rest = rest[2:]
            elif a == "--ne":
                ne = rest[1]; rest = rest[2:]
            elif a == "--contains":
                contains = rest[1]; rest = rest[2:]
            elif a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("prop 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not key or (eq is None and ne is None and contains is None):
        return 2, ["error=prop 需要 --key K 与 --eq/--ne/--contains"]
    key = PROP_ALIASES.get(key, key)
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p]
    else:
        p = find_latest(ctx, [
            "effects/readback-*.txt", "restore/*.txt",
            "effects/prop-*.txt", "effects/wlr-randr*.txt",
            "effects/a11y-dump.txt",
        ])
        if p is None:
            return 4, ["error=source_missing", "source=readback"]
    text = p.read_text(errors="replace")
    kv = parse_kv(text)
    if key not in kv:
        return 4, ["error=key_missing", "key=%s" % key, "source=%s" % p.name]
    actual = kv[key]
    if eq is not None:
        ok = actual == eq
        crit = "eq:%s" % eq
    elif ne is not None:
        ok = actual != ne
        crit = "ne:%s" % ne
    else:
        ok = contains in actual
        crit = "contains:%s" % contains
    return (0 if ok else 1), [
        "source=%s" % p.name, "key=%s" % key, "actual=%s" % actual,
        "criterion=%s" % crit, "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]


def prim_transform(ctx, argv):
    eq = contains = explicit = None
    count_crit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--eq":
                eq = rest[1]; rest = rest[2:]
            elif a == "--contains":
                contains = rest[1]; rest = rest[2:]
            elif a == "--count":
                count_crit = parse_cmp_token(rest[1]); rest = rest[2:]
            elif a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("transform 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if eq is None and contains is None and count_crit is None:
        return 2, ["error=transform 需要 --eq/--contains/--count"]
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p]
    else:
        p = find_latest(ctx, [
            "effects/readback-*.txt", "effects/geometry*.txt",
            "effects/prop-*.txt", "restore/*.txt",
        ])
        if p is None:
            return 4, ["error=source_missing", "source=readback"]
    text = p.read_text(errors="replace")
    kv = parse_kv(text)
    lines = ["source=%s" % p.name]
    ok = True
    crit_parts = []
    if eq is not None:
        actual = kv.get("transform")
        if actual is None:
            return 4, ["error=key_missing", "key=transform", "source=%s" % p.name]
        try:
            ok = ok and (int(float(actual)) == int(float(eq)))
        except ValueError:
            ok = False
        lines.append("transform=%s" % actual)
        crit_parts.append("eq:%s" % eq)
    if contains is not None:
        actual = kv.get("outputs", text)
        ok = ok and (contains in actual)
        lines.append("outputs=%s" % kv.get("outputs", ""))
        crit_parts.append("contains:%s" % contains)
    if count_crit is not None:
        actual = kv.get("outputs", "")
        n = len([x for x in re.split(r"[,\s]+", actual.strip()) if x])
        try:
            expected = int(float(count_crit[1]))
        except ValueError:
            return 2, ["error=--count 阈值不是数字"]
        ok = ok and cmp_ok(count_crit[0], n, expected)
        lines.append("output_count=%d" % n)
        crit_parts.append("count%s%s" % (count_crit[0], count_crit[1]))
    lines.append("criterion=%s" % ",".join(crit_parts))
    lines.append("verdict=%s" % ("PASS" if ok else "FAIL"))
    return (0 if ok else 1), lines


def prim_no_log(ctx, argv):
    win = re_s = source = comm = explicit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--win":
                win = rest[1]; rest = rest[2:]
            elif a == "--re":
                re_s = rest[1]; rest = rest[2:]
            elif a == "--source":
                source = rest[1]; rest = rest[2:]
            elif a == "--comm":
                comm = rest[1]; rest = rest[2:]
            elif a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("no_log 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not re_s:
        return 2, ["error=no_log 需要 --re REGEX"]
    try:
        rx = re.compile(re_s)
    except re.error as exc:
        return 2, ["error=bad_regex", "detail=%s" % exc]
    source = source or "journal"
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 5, ["source=%s" % source, "source_absent=file", "verdict=SKIP"]
    else:
        p = find_latest(ctx, ["effects/log-window*.txt", "negative/log-window*.txt"])
        if p is None:
            return 5, ["source=%s" % source, "source_absent=no_log_window_evidence",
                       "verdict=SKIP"]
    text = p.read_text(errors="replace")
    if ("SOURCE_ABSENT %s" % source) in text:
        return 5, ["source=%s" % source, "source_absent=marker", "file=%s" % p.name,
                   "verdict=SKIP"]
    section_markers = {
        "journal": ("source=journal", "journalctl"),
        "dmesg": ("source=dmesg",),
        "logcat": ("source=logcat",),
    }
    if source in section_markers and not any(m in text for m in section_markers[source]):
        return 5, ["source=%s" % source, "source_absent=section_missing",
                   "file=%s" % p.name, "verdict=SKIP"]
    # 只取目标 source 的段（journal 行与 dmesg 行格式不同）；给了 --comm 时只匹配该进程名
    scan_text = text
    if source in section_markers:
        key = section_markers[source][0]
        marker = "== %s ==" % key
        idx = text.find(marker)
        if idx >= 0:
            rest_txt = text[idx + len(marker):]
            end = rest_txt.find("\n== source=")
            scan_text = rest_txt if end < 0 else rest_txt[:end]
    comm_rx = None
    if comm:
        comm_rx = re.compile(r"(?:^|\s)%s\[\d+\]:" % re.escape(comm))
    hits = []
    for ln in scan_text.splitlines():
        if not rx.search(ln):
            continue
        if comm_rx is not None and not comm_rx.search(ln):
            continue
        hits.append(ln.strip()[:160])
    ok = not hits
    lines = [
        "source=%s" % source, "file=%s" % p.name,
        "window=%s" % (win or "?"), "re=%s" % re_s,
        "comm=%s" % (comm or ""), "hits=%d" % len(hits),
        "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]
    for h in hits[:3]:
        lines.append("hit=%s" % h.replace("\t", " "))
    return (0 if ok else 1), lines


def prim_audio_metrics(ctx, argv):
    opts = {"--raw": None, "--rate": "48000", "--channels": "1", "--sample": "s16",
            "--freq": "1000", "--band": "50"}
    checks = {}
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a in opts:
                opts[a] = rest[1]; rest = rest[2:]
            elif a in ("--min-band-frac", "--min-rms-dbfs", "--max-rms-dbfs", "--max-clip-frac"):
                checks[a] = float(rest[1]); rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("audio_metrics 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not opts["--raw"]:
        return 2, ["error=audio_metrics 需要 --raw FILE"]
    raw = ctx.resolve(opts["--raw"])
    if not raw.is_file():
        return 4, ["error=source_missing", "raw=%s" % raw]
    script = Path(os.environ.get("AUDIO_METRICS", str(ctx.root / "kernel/audio/scripts/audio-metrics.py")))
    if not script.is_file():
        return 4, ["error=dependency_missing", "need=audio-metrics.py", "path=%s" % script]
    cmd = [sys.executable, str(script), str(raw),
           "--rate", opts["--rate"], "--channels", opts["--channels"],
           "--sample", opts["--sample"], "--freq", opts["--freq"], "--band", opts["--band"]]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip().replace("\n", " ")[:160]
        if proc.returncode == 3 or "numpy" in detail:
            return 4, ["error=dependency_missing", "need=numpy", "detail=%s" % detail]
        return 4, ["error=audio_metrics_failed", "rc=%d" % proc.returncode, "detail=%s" % detail]
    kv = parse_kv(proc.stdout)
    if not kv:
        return 4, ["error=audio_metrics_empty"]
    ok = True
    lines = ["raw=%s" % raw.name]
    for k in ("rms_dbfs", "band_frac", "band_dbfs", "clip_frac", "headroom_db", "dur_ms"):
        if k in kv:
            lines.append("%s=%s" % (k, kv[k]))

    def fnum(key):
        try:
            return float(kv[key])
        except Exception:
            return None

    if "--min-band-frac" in checks:
        v = fnum("band_frac")
        ok = ok and v is not None and v >= checks["--min-band-frac"]
        lines.append("check_band_frac=ge:%s" % checks["--min-band-frac"])
    if "--min-rms-dbfs" in checks:
        v = fnum("rms_dbfs")
        ok = ok and v is not None and v >= checks["--min-rms-dbfs"]
        lines.append("check_rms_min=%s" % checks["--min-rms-dbfs"])
    if "--max-rms-dbfs" in checks:
        v = fnum("rms_dbfs")
        ok = ok and v is not None and v <= checks["--max-rms-dbfs"]
        lines.append("check_rms_max=%s" % checks["--max-rms-dbfs"])
    if "--max-clip-frac" in checks:
        v = fnum("clip_frac")
        ok = ok and v is not None and v <= checks["--max-clip-frac"]
        lines.append("check_clip_max=%s" % checks["--max-clip-frac"])
    lines.append("verdict=%s" % ("PASS" if ok else "FAIL"))
    return (0 if ok else 1), lines


IGNORED_RESTORE_KEYS = {"timestamp", "utc", "at", "_at", "_note"}


def prim_display_off(ctx, argv):
    """屏态终态读回断言（夹具收尾）：drm_dpms=Off 或 bl_power=4（缺 dpms/bl 时退 fb_blank=4）。

    --file PATH   读回快照（缺省取 restore/screen-teardown*.txt 最新）
    --expect off|on  默认 off
    --mode blank|suspend  suspend 分支断言 suspend_ok_after > suspend_ok_before
    --tag neg     仅分段标注（runner 用）
    """
    explicit = None
    expect = "off"
    mode = "blank"
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--expect":
                expect = rest[1]; rest = rest[2:]
            elif a == "--mode":
                mode = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("display_off 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if expect not in ("off", "on"):
        return 2, ["error=--expect 只支持 off|on"]
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p, "verdict=FAIL"]
    else:
        p = find_latest(ctx, ["restore/screen-teardown*.txt", "effects/screen-status*.txt"])
        if p is None:
            return 4, ["error=source_missing", "source=screen-teardown", "verdict=FAIL"]
    kv = parse_kv(p.read_text(errors="replace"))
    dpms = kv.get("drm_dpms")
    blp = kv.get("bl_power")
    fbb = kv.get("fb_blank")
    abri = kv.get("actual_brightness", "na")
    lines = [
        "source=%s" % p.name,
        "drm_dpms=%s" % (dpms or "na"),
        "bl_power=%s" % (blp or "na"),
        "fb_blank=%s" % (fbb or "na"),
        "actual_brightness=%s" % abri,
        "expect=%s" % expect,
        "mode=%s" % mode,
    ]
    if mode == "suspend":
        before = kv.get("suspend_ok_before")
        after = kv.get("suspend_ok_after")
        if before is None or after is None:
            lines += ["error=suspend_stats_missing", "verdict=FAIL"]
            return 4, lines
        try:
            delta = int(after) - int(before)
        except ValueError:
            lines += ["error=suspend_stats_not_int", "verdict=FAIL"]
            return 1, lines
        ok = delta >= 1
        lines += ["suspend_ok_before=%s" % before, "suspend_ok_after=%s" % after,
                  "suspend_success_delta=%d" % delta,
                  "criterion=suspend_success_delta>=1",
                  "screen_off=%d" % (1 if ok else 0),
                  "verdict=%s" % ("PASS" if ok else "FAIL")]
        return (0 if ok else 1), lines
    if dpms is None and blp is None and fbb is None:
        lines += ["error=key_missing", "need=drm_dpms|bl_power|fb_blank", "verdict=FAIL"]
        return 4, lines
    fmt = lambda v: "na" if v in (None, "", "na", "<missing>") else v
    dpms_v, blp_v, fbb_v = fmt(dpms), fmt(blp), fmt(fbb)
    have_dpms = dpms_v != "na"
    have_blp = blp_v != "na"
    if expect == "off":
        ok = (dpms_v == "Off") or (blp_v == "4")
        crit = "drm_dpms=Off|bl_power=4"
        if not ok and not have_dpms and not have_blp and fbb_v == "4":
            # 兜底：dpms/bl 双双缺失（非本机 Linux 面板）时才退 fb_blank=4；
            # 注意 fb_blank 恒 4 不能单独判屏灭（display-state 报告 §6.1）。
            ok = True
            crit = "fb_blank=4(fallback:no_dpms_no_bl)"
    else:
        ok = (dpms_v == "On") or (blp_v == "0")
        crit = "drm_dpms=On|bl_power=0"
    lines += ["criterion=%s" % crit, "screen_off=%d" % (1 if (ok and expect == "off") else 0),
              "verdict=%s" % ("PASS" if ok else "FAIL")]
    return (0 if ok else 1), lines


def prim_exit_restore(ctx, argv):
    baseline = restore = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--baseline":
                baseline = rest[1]; rest = rest[2:]
            elif a == "--restore":
                restore = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("exit_restore 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    bpath = ctx.resolve(baseline) if baseline else find_latest(ctx, ["restore/baseline-*.txt", "restore/baseline.txt"])
    rpath = ctx.resolve(restore) if restore else find_latest(ctx, ["restore/restore-*.txt", "restore/restore.txt"])
    if bpath is None or not Path(bpath).is_file():
        return 4, ["error=baseline_missing", "restore=BASELINE_MISSING", "verdict=FAIL"]
    if rpath is None or not Path(rpath).is_file():
        return 4, ["error=restore_missing", "restore=RESTORE_MISSING", "verdict=FAIL"]
    bkv = parse_kv(Path(bpath).read_text(errors="replace"))
    rkv = parse_kv(Path(rpath).read_text(errors="replace"))
    keys = sorted((set(bkv) | set(rkv)) - IGNORED_RESTORE_KEYS - {k for k in (set(bkv) | set(rkv)) if k.startswith("_")})
    if not keys:
        return 4, ["error=empty_snapshot", "verdict=FAIL"]
    diffs = []
    for k in keys:
        bv = bkv.get(k, "<missing>")
        rv = rkv.get(k, "<missing>")
        if bv != rv:
            diffs.append("%s:%s->%s" % (k, bv, rv))
    ok = not diffs
    lines = [
        "baseline=%s" % Path(bpath).name,
        "restore=%s" % Path(rpath).name,
        "compared=%d" % len(keys),
        "diff_fields=%d" % len(diffs),
        "restore=%s" % ("BASELINE_MATCH" if ok else "RESTORE_FAIL"),
        "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]
    for d in diffs[:10]:
        lines.append("diff=%s" % d)
    return (0 if ok else 1), lines


def prim_process(ctx, argv):
    comm = exists = count_crit = explicit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--comm":
                comm = rest[1]; rest = rest[2:]
            elif a == "--exists":
                exists = rest[1]; rest = rest[2:]
            elif a == "--count":
                count_crit = parse_cmp_token(rest[1]); rest = rest[2:]
            elif a == "--file":
                explicit = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("process 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not comm:
        comm = exists
    if not comm:
        return 2, ["error=process 需要 --comm COMM [--exists COMM]"]
    # 内核 comm 截断 15 字符（#821；与 device-ctl kill-by-name 同口径）
    norm = comm[:15].lower().replace("-", "_")
    key = "ps_%s" % norm
    if explicit:
        p = ctx.resolve(explicit)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p]
    else:
        p = find_latest(ctx, ["effects/readback-*.txt", "restore/*.txt"])
        if p is None:
            return 4, ["error=source_missing", "source=readback"]
    kv = parse_kv(p.read_text(errors="replace"))
    if key not in kv:
        return 4, ["error=key_missing", "key=%s" % key, "source=%s" % p.name]
    try:
        n = int(kv[key])
    except ValueError:
        return 1, ["source=%s" % p.name, "key=%s" % key, "actual=%s" % kv[key], "verdict=FAIL"]
    if count_crit is not None:
        try:
            expect = int(float(count_crit[1]))
        except ValueError:
            return 2, ["error=--count 阈值不是数字"]
        ok = cmp_ok(count_crit[0], n, expect)
        crit = "count%s%s" % (count_crit[0], count_crit[1])
    else:
        ok = n >= 1
        crit = "exists"
    return (0 if ok else 1), [
        "source=%s" % p.name, "key=%s" % key, "count=%d" % n,
        "criterion=%s" % crit, "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]


def prim_qmp_serial(ctx, argv):
    serial = None
    tokens = []
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--serial" or a == "--file":
                serial = rest[1]; rest = rest[2:]
            elif a == "--token":
                tokens.append(rest[1]); rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("qmp_serial 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not serial or not tokens:
        return 2, ["error=qmp_serial 需要 --serial FILE --token T ..."]
    p = ctx.resolve(serial)
    if not p.is_file():
        return 4, ["error=source_missing", "serial=%s" % p]
    text = p.read_text(errors="replace")
    missing = [t for t in tokens if t not in text]
    ok = not missing
    lines = ["serial=%s" % p.name, "tokens=%d" % len(tokens),
             "missing=%d" % len(missing), "verdict=%s" % ("PASS" if ok else "FAIL")]
    for t in tokens:
        lines.append("token_%s=%s" % ("ok" if t not in missing else "missing", t.replace(" ", "_")))
    return (0 if ok else 1), lines


def prim_uia(ctx, argv):
    xml = text_needle = rid = explicit = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a in ("--xml", "--file"):
                xml = rest[1]; rest = rest[2:]
            elif a == "--text":
                text_needle = rest[1]; rest = rest[2:]
            elif a == "--resource-id":
                rid = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("uia 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not xml or (not text_needle and not rid):
        return 2, ["error=uia 需要 --xml FILE 与 --text/--resource-id"]
    p = ctx.resolve(xml)
    if not p.is_file():
        return 4, ["error=source_missing", "xml=%s" % p]
    try:
        import xml.etree.ElementTree as ET
        tree = ET.parse(str(p))
    except Exception as exc:
        return 4, ["error=bad_xml", "detail=%s" % exc]
    texts = []
    rids = []
    for el in tree.iter():
        for attr in ("text", "content-desc"):
            v = el.attrib.get(attr)
            if v:
                texts.append(v)
        v = el.attrib.get("resource-id")
        if v:
            rids.append(v)
    matched_t = sum(1 for t in texts if text_needle in t) if text_needle else 0
    matched_r = sum(1 for r in rids if rid in r) if rid else 0
    if text_needle and rid:
        ok = matched_t > 0 and matched_r > 0
    elif text_needle:
        ok = matched_t > 0
    else:
        ok = matched_r > 0
    return (0 if ok else 1), [
        "xml=%s" % p.name, "text=%s" % (text_needle or ""), "resource_id=%s" % (rid or ""),
        "matched_text=%d" % matched_t, "matched_rid=%d" % matched_r,
        "verdict=%s" % ("PASS" if ok else "FAIL"),
    ]


def prim_screen_has_text(ctx, argv):
    needle = text_file = None
    rest = list(argv)
    try:
        while rest:
            a = rest[0]
            if a == "--text":
                needle = rest[1]; rest = rest[2:]
            elif a == "--text-file":
                text_file = rest[1]; rest = rest[2:]
            elif a == "--tag":
                rest = rest[2:]
            else:
                raise ValueError("screen_has_text 未知参数 %r" % a)
    except (IndexError, ValueError) as exc:
        return 2, ["error=%s" % exc]
    if not needle:
        return 2, ["error=screen_has_text 需要 --text TEXT"]
    if text_file:
        p = ctx.resolve(text_file)
        if not p.is_file():
            return 4, ["error=source_missing", "file=%s" % p]
        ok = needle in p.read_text(errors="replace")
        return (0 if ok else 1), ["source=%s" % p.name, "text=%s" % needle,
                                  "verdict=%s" % ("PASS" if ok else "FAIL")]
    return 5, ["text=%s" % needle, "source_absent=ocr", "verdict=SKIP"]


DISPATCH = {
    "screen_bbox": prim_screen_bbox,
    "screen_px": prim_screen_px,
    "a11y": prim_a11y,
    "prop": prim_prop,
    "no_log": prim_no_log,
    "audio_metrics": prim_audio_metrics,
    "transform": prim_transform,
    "display_off": prim_display_off,
    "exit_restore": prim_exit_restore,
    "process": prim_process,
    "qmp_serial": prim_qmp_serial,
    "uia": prim_uia,
    "screen_has_text": prim_screen_has_text,
}


# ------------------------------------------------------------------ selftest

def selftest():
    ok = bad = skipped = 0

    def chk(name, cond, extra=""):
        nonlocal ok, bad
        if cond:
            ok += 1
            print("PASS  %-42s %s" % (name, extra))
        else:
            bad += 1
            print("FAIL  %-42s %s" % (name, extra))

    def skip(name, why):
        nonlocal skipped
        skipped += 1
        print("SKIP  %-42s %s" % (name, why))

    print("== assert_lib --selftest（合成证据，纯离线，不碰设备）==")
    with tempfile.TemporaryDirectory(prefix="fixture-assert-selftest.") as td:
        tmp = Path(td)
        out = tmp / "out"
        for d in ("effects", "restore", "negative", "inputs"):
            (out / d).mkdir(parents=True)

        # --- screen_bbox / screen_px (PIL) ---
        try:
            from PIL import Image
            have_pil = True
        except Exception:
            have_pil = False
        if have_pil:
            a = Image.new("RGB", (20, 20), (0, 0, 0))
            b = a.copy()
            for x in range(5, 10):
                for y in range(5, 10):
                    b.putpixel((x, y), (255, 255, 255))
            a.save(out / "effects/baseline-pre.png")
            b.save(out / "effects/capture-after.png")
            a.save(out / "effects/capture-same.png")
            ctx = Ctx(out=out)
            rc, lines = prim_screen_bbox(ctx, ["--base", "pre", "--frame", "after",
                                               "--region", "0,0,20,20", "--diff-ratio>=0.02"])
            chk("screen_bbox 变化区域命中", rc == 0, lines[-1])
            rc, lines = prim_screen_bbox(ctx, ["--base", "pre", "--frame", "same",
                                               "--diff-ratio<0.005", "--tag", "neg"])
            chk("screen_bbox 阴性零效应", rc == 0, lines[-1])
            rc, lines = prim_screen_bbox(ctx, ["--base", "pre", "--frame", "same",
                                               "--diff-ratio>=0.02"])
            chk("screen_bbox 阈值未达必红", rc == 1, lines[-1])
            rc, lines = prim_screen_bbox(ctx, ["--base", "pre", "--frame", "nope",
                                               "--diff-ratio>=0.02"])
            chk("screen_bbox 缺帧 BLOCKED", rc == 4, lines[0])
            rc, lines = prim_screen_px(ctx, ["--png", "effects/capture-after.png",
                                             "--x", "6", "--y", "6", "--rgb", "255,255,255"])
            chk("screen_px 命中", rc == 0, lines[-1])
            rc, lines = prim_screen_px(ctx, ["--png", "effects/capture-after.png",
                                             "--x", "0", "--y", "0", "--rgb", "255,255,255"])
            chk("screen_px 未命中必红", rc == 1, lines[-1])
        else:
            skip("screen_bbox/screen_px", "PIL 缺失")

        # --- a11y ---
        (out / "effects/a11y-dump.json").write_text(json.dumps(
            [{"name": "设置", "role": "push button", "path": "/org/a11y/atspi/accessible/12"}],
            ensure_ascii=False))
        ctx = Ctx(out=out)
        rc, lines = prim_a11y(ctx, ["--grep", "设置"])
        chk("a11y JSON grep 命中", rc == 0, lines[-1])
        rc, lines = prim_a11y(ctx, ["--grep", "不存在按钮"])
        chk("a11y JSON 未命中必红", rc == 1, lines[-1])
        rc, lines = prim_a11y(ctx, ["--path", "/org/a11y/atspi/accessible/12"])
        chk("a11y JSON path 命中", rc == 0, lines[-1])
        rc, lines = prim_a11y(ctx, ["--grep", "设置", "--file", "effects/nope.json"])
        chk("a11y 缺证据 BLOCKED", rc == 4, lines[0])

        # --- prop ---
        (out / "effects/readback-capture.txt").write_text(
            "transform=270\nscale=3.0\ngeom=1904x3042\noutputs=DSI-1\nps_phoc=1\n")
        rc, lines = prim_prop(ctx, ["--key", "wlr-randr.transform", "--eq", "270"])
        chk("prop 别名 wlr-randr.transform", rc == 0, lines[-1])
        rc, lines = prim_prop(ctx, ["--key", "transform", "--eq", "0"])
        chk("prop 不等必红", rc == 1, lines[-1])
        rc, lines = prim_prop(ctx, ["--key", "no_such_key", "--eq", "1"])
        chk("prop 缺 key BLOCKED", rc == 4, lines[0])

        # --- transform ---
        rc, lines = prim_transform(ctx, ["--eq", "270"])
        chk("transform eq 命中", rc == 0, lines[-1])
        rc, lines = prim_transform(ctx, ["--eq", "90"])
        chk("transform 不符必红", rc == 1, lines[-1])
        rc, lines = prim_transform(ctx, ["--contains", "DSI-1", "--count", ">=1"])
        chk("transform outputs contains/count", rc == 0, lines[-1])

        # --- no_log ---
        (out / "effects/log-window.txt").write_text(
            "== source=journal ==\nDec 26 phoc[1]: CRITICAL assertion failed\n")
        rc, lines = prim_no_log(ctx, ["--win", "30", "--re", "CRITICAL|Timeout", "--source", "journal"])
        chk("no_log 命中告警必红", rc == 1, lines[-1])
        (out / "effects/log-window.txt").write_text("== source=journal ==\nDec 26 phoc[1]: ok\n")
        rc, lines = prim_no_log(ctx, ["--win", "30", "--re", "CRITICAL|Timeout", "--source", "journal"])
        chk("no_log 干净窗口 PASS", rc == 0, lines[-1])
        (out / "effects/log-window.txt").write_text("== source=dmesg ==\nok\nSOURCE_ABSENT journal\n")
        rc, lines = prim_no_log(ctx, ["--win", "30", "--re", "CRITICAL", "--source", "journal"])
        chk("no_log 源缺失 SKIP", rc == 5, lines[-1])
        rc, lines = prim_no_log(ctx, ["--win", "30", "--re", "CRITICAL", "--source", "journal",
                                      "--file", "effects/nope.log"])
        chk("no_log 缺证据文件 SKIP", rc == 5, lines[-1])

        # --- exit_restore ---
        (out / "restore/baseline-readback.txt").write_text(
            "uname_r=x\ngeom=1904x3042\ntransform=270\nps_phoc=1\n")
        (out / "restore/restore-readback.txt").write_text(
            "uname_r=x\ngeom=1904x3042\ntransform=270\nps_phoc=1\n")
        rc, lines = prim_exit_restore(ctx, [])
        chk("exit_restore 基线一致", rc == 0, lines[0] + " " + lines[-1])
        (out / "restore/restore-readback.txt").write_text(
            "uname_r=x\ngeom=1904x3042\ntransform=90\nps_phoc=1\n")
        rc, lines = prim_exit_restore(ctx, [])
        chk("exit_restore 不一致必红(RESTORE_FAIL)",
            rc == 1 and any("RESTORE_FAIL" in x for x in lines), lines[-1])
        (out / "restore/restore-readback.txt").unlink()
        rc, lines = prim_exit_restore(ctx, [])
        chk("exit_restore 缺恢复读回 BLOCKED", rc == 4, lines[0])

        # --- display_off（屏态终态：drm_dpms=Off / bl_power=4 / suspend 增量）---
        (out / "restore/screen-teardown.txt").write_text(
            "drm_dpms=Off\nbl_power=4\nfb_blank=4\nactual_brightness=1024\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off dpms=Off PASS", rc == 0 and any("drm_dpms=Off" in x for x in lines), lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "drm_dpms=On\nbl_power=4\nfb_blank=4\nactual_brightness=1024\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off bl_power=4 PASS", rc == 0, lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "drm_dpms=On\nbl_power=0\nfb_blank=4\nactual_brightness=1024\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off 屏亮必红（fb_blank=4 不得单独判屏灭）", rc == 1, lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "drm_dpms=na\nbl_power=na\nfb_blank=4\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off 无 dpms/bl 时 fb_blank=4 兜底 PASS", rc == 0, lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "drm_dpms=na\nbl_power=na\nfb_blank=0\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off 兜底也不成立必红", rc == 1, lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "suspend_ok_before=0\nsuspend_ok_after=1\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt", "--mode", "suspend"])
        chk("display_off suspend 增量 PASS", rc == 0, lines[-1])
        (out / "restore/screen-teardown.txt").write_text(
            "suspend_ok_before=1\nsuspend_ok_after=1\n")
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt", "--mode", "suspend"])
        chk("display_off suspend 无增量必红", rc == 1, lines[-1])
        (out / "restore/screen-teardown.txt").unlink()
        rc, lines = prim_display_off(ctx, ["--file", "restore/screen-teardown.txt"])
        chk("display_off 缺证据 BLOCKED", rc == 4, lines[0])

        # --- process ---
        (out / "restore/restore-readback.txt").write_text("ps_phoc=1\nps_iio_sensor_prox=0\n")
        rc, lines = prim_process(ctx, ["--comm", "phoc", "--count", "==1"])
        chk("process count 命中", rc == 0, lines[-1])
        rc, lines = prim_process(ctx, ["--comm", "iio-sensor-proxy", "--exists", "iio-sensor-proxy"])
        chk("process 不存在必红", rc == 1, lines[-1])

        # --- qmp_serial ---
        (out / "effects/serial.log").write_text("Linux version 6.x\nefi: EFI v2.70\n")
        rc, lines = prim_qmp_serial(ctx, ["--serial", "effects/serial.log",
                                          "--token", "Linux version", "--token", "efi: EFI v"])
        chk("qmp_serial 令牌全中", rc == 0, lines[-1])
        rc, lines = prim_qmp_serial(ctx, ["--serial", "effects/serial.log", "--token", "Run /init"])
        chk("qmp_serial 缺令牌必红", rc == 1, lines[-1])
        rc, lines = prim_qmp_serial(ctx, ["--serial", "effects/none.log", "--token", "x"])
        chk("qmp_serial 缺串口 BLOCKED", rc == 4, lines[0])

        # --- uia ---
        (out / "effects/ui-1.xml").write_text(
            '<?xml version="1.0"?><hierarchy><node text="Settings" resource-id="com.android.settings:id/title"/></hierarchy>')
        rc, lines = prim_uia(ctx, ["--xml", "effects/ui-1.xml", "--text", "Settings",
                                   "--resource-id", "settings:id/title"])
        chk("uia 文本+rid 命中", rc == 0, lines[-1])
        rc, lines = prim_uia(ctx, ["--xml", "effects/ui-1.xml", "--text", "NoSuch"])
        chk("uia 未命中必红", rc == 1, lines[-1])

        # --- screen_has_text ---
        rc, lines = prim_screen_has_text(ctx, ["--text", "Settings"])
        chk("screen_has_text 无 OCR ⇒ SKIP", rc == 5, lines[-1])
        (out / "effects/ocr.txt").write_text("Settings\n")
        rc, lines = prim_screen_has_text(ctx, ["--text", "Settings", "--text-file", "effects/ocr.txt"])
        chk("screen_has_text text-file 命中", rc == 0, lines[-1])

        # --- audio_metrics ---
        rate = 48000
        n = rate // 5
        tone = b"".join(struct.pack("<h", int(0.5 * 32767 * math.sin(2 * math.pi * 1000 * i / rate)))
                        for i in range(n))
        (out / "effects/tone.raw").write_bytes(tone)
        (out / "effects/silence.raw").write_bytes(b"\x00\x00" * n)
        rc, lines = prim_audio_metrics(ctx, [
            "--raw", "effects/tone.raw", "--min-band-frac", "0.9",
            "--min-rms-dbfs", "-30", "--max-clip-frac", "0"])
        if rc == 4 and any("dependency_missing" in x for x in lines):
            skip("audio_metrics 纯音", "numpy/audio-metrics 缺失")
        else:
            chk("audio_metrics 纯音 1kHz PASS", rc == 0,
                " ".join(x for x in lines if x.startswith(("band_frac", "rms_dbfs"))))
            rc, lines = prim_audio_metrics(ctx, [
                "--raw", "effects/silence.raw", "--min-rms-dbfs", "-30"])
            chk("audio_metrics 静音不达 rms 必红", rc == 1, lines[-1])
            rc, lines = prim_audio_metrics(ctx, [
                "--raw", "effects/silence.raw", "--max-rms-dbfs", "-60"])
            chk("audio_metrics 静音阴性对照 PASS", rc == 0, lines[-1])
        rc, lines = prim_audio_metrics(ctx, ["--raw", "effects/nope.raw"])
        chk("audio_metrics 缺文件 BLOCKED", rc == 4, lines[0])

    total = ok + bad
    print("== assert_lib selftest %d/%d PASS%s ==" % (
        ok, total, (" (%d skipped)" % skipped) if skipped else ""))
    return 0 if bad == 0 else 1


def main(argv):
    if len(argv) < 2 or argv[1] in ("-h", "--help"):
        print(HELP)
        return 0
    if argv[1] == "--selftest":
        return selftest()
    name = argv[1]
    if name not in DISPATCH:
        print("assert_lib: 未知原语 %r（--help）" % name, file=sys.stderr)
        return 2
    out = os.environ.get("FIXTURE_OUT") or None
    ev = os.environ.get("FIXTURE_EVIDENCE_DIR") or None
    neg = os.environ.get("FIXTURE_NEG", "0") == "1"
    ctx = Ctx(out=out, evidence_dir=ev, neg=neg)
    rc, lines = DISPATCH[name](ctx, argv[2:])
    for ln in lines:
        print(ln)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv))
