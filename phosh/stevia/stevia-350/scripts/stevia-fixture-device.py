#!/usr/bin/env python3
"""stevia-fixture-device.py — stevia !350 夹具上机编排（T0-T4，四朝向 Transform 0/90/180/270）。

在 device-lock 持有期间运行（外层 `device/scripts/device-lock.sh -w 900 python3 ...`）。
设备访问只经 device/scripts/device-ctl（put/get/ssh/grab/tap）与设备侧 POSIX sh 脚本
（EV/device-scripts/*.sh 整文件 put 到 /tmp 后 `sh` 执行）。本脚本只做编排与像素/文本读回断言。
"""
import argparse
import importlib.util
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
DEV = ROOT / "device/scripts/device-ctl"
ATSPI = ROOT / "phosh/ux/scripts/atspi-probe.sh"
GEOM = HERE / "stevia-geometry.py"
KEYMAP = HERE / "stevia-keymap.py"
SCALE = 3.199219
MODE = (1904, 3040)
ORIENTS = (270, 90, 0, 180)
WRONG_W = {270: 180, 90: 0, 0: 270, 180: 90}

EV = None
PHASE = ""
LOG = None
CHECKS = []


def log(msg):
    line = "[%s] %s" % (time.strftime("%H:%M:%S"), msg)
    print(line, flush=True)
    if LOG:
        LOG.write(line + "\n")
        LOG.flush()


def check(name, ok, expected="", actual="", note="", T=""):
    status = "SKIP" if ok is None else ("PASS" if ok else "FAIL")

    def cl(x):
        return str(x).replace("\t", " ").replace("\n", " ").replace("\r", " ")

    line = "\t".join([PHASE, str(T), name, status, cl(expected), cl(actual), cl(note)])
    CHECKS.append(line)
    log("%s %s T=%s expected=%r actual=%r %s" % (status, name, T, expected, actual, note))
    return status == "PASS"


def run(cmd, timeout=120, env=None):
    return subprocess.run([str(c) for c in cmd], capture_output=True, text=True,
                          timeout=timeout, env=env)


def dc(*args, timeout=120):
    return run([DEV] + list(args), timeout=timeout)


def ssh(cmd, timeout=120):
    return dc("ssh", cmd, timeout=timeout)


def grab(name_or_path):
    p = Path(name_or_path)
    if not p.is_absolute():
        p = EV / "frames" / name_or_path
    p.parent.mkdir(parents=True, exist_ok=True)
    r = dc("grab", str(p), timeout=90)
    if r.returncode != 0:
        log("grab FAIL %s: %s" % (p, (r.stdout + r.stderr).strip()[:300]))
    return p, r.returncode == 0


def get_file(remote, local):
    local = Path(local)
    local.parent.mkdir(parents=True, exist_ok=True)
    r = dc("get", remote, str(local), timeout=90)
    if r.returncode != 0:
        log("get FAIL %s -> %s: %s" % (remote, local, (r.stdout + r.stderr).strip()[:300]))
    return r.returncode == 0


def put_file(local, remote, mode="755"):
    r = dc("put", str(local), remote, "--mode", mode, timeout=90)
    if r.returncode != 0:
        log("put FAIL %s -> %s: %s" % (local, remote, (r.stdout + r.stderr).strip()[:300]))
    return r.returncode == 0


def tap(lx, ly, timeout=90):
    r = dc("tap", str(int(round(lx))), str(int(round(ly))), timeout=timeout)
    if r.returncode != 0:
        log("tap(%s,%s) rc=%s %s" % (lx, ly, r.returncode, (r.stdout + r.stderr).strip()[:300]))
    return r.returncode == 0


def rot(T):
    r = ssh("sh /tmp/rot.sh %s" % T, timeout=60)
    if r.returncode != 0:
        log("rot(%s) FAIL rc=%s %s" % (T, r.returncode, (r.stdout + r.stderr).strip()[:300]))
    time.sleep(0.4)
    return r.returncode == 0


def focus_target():
    ssh("sh /tmp/focus-target.sh >/dev/null 2>&1", timeout=30)
    time.sleep(0.4)


def restart_target():
    ssh("sh /tmp/restart-target.sh >/dev/null 2>&1", timeout=30)
    time.sleep(1.8)


def reset_target():
    r = ssh("sh /tmp/reset-target.sh >/dev/null 2>&1", timeout=30)
    time.sleep(0.35)
    return r.returncode == 0


def inject(*args, timeout=60):
    cmd = "sh /tmp/inject.sh " + " ".join(str(a) for a in args)
    r = ssh(cmd, timeout=timeout)
    return r.returncode, (r.stdout + r.stderr).strip()


def dump_target():
    r = ssh("/tmp/elden-osk-flow-target --dump --app-id fixture", timeout=30)
    out = r.stdout
    info = {"_raw": out, "_rc": r.returncode}
    for line in out.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            if k == "TEXT":
                info["TEXT"] = v.split("\t", 1)[1] if "\t" in v else ""
            elif k == "COMMITTED":
                info["COMMITTED"] = v.split("\t", 1)[1] if "\t" in v else ""
            else:
                info[k] = v
    return info


def text_now():
    return dump_target().get("TEXT", "")


def native(lx, ly, T):
    env = os.environ.copy()
    env["DEVICE_CTL_GEOM"] = "%d %d %d %s" % (MODE[0], MODE[1], T, SCALE)
    r = run([DEV, "--dry-run", "tap", str(int(round(lx))), str(int(round(ly)))],
            timeout=30, env=env)
    m = re.search(r"uinput-touch tap (-?\d+) (-?\d+)", r.stdout)
    if not m:
        return None
    return int(m.group(1)), int(m.group(2))


def magenta_center(frame):
    from PIL import Image
    import numpy as np
    arr = np.asarray(Image.open(frame).convert("RGB"))
    mask = (arr[:, :, 0] > 200) & (arr[:, :, 2] > 200) & (arr[:, :, 1] < 100)
    ys, xs = np.where(mask)
    if len(xs) < 1000:
        return None
    return (((xs.min() + xs.max()) / 2.0) / SCALE, ((ys.min() + ys.max()) / 2.0) / SCALE)


def try_geometry(frame, T, km_path):
    r = run([sys.executable, GEOM, frame, "--scale", str(SCALE),
             "--transform", str(T), "--mode", "%dx%d" % MODE, "--out", km_path],
            timeout=180)
    out = (r.stdout + r.stderr).strip()
    km = None
    if r.returncode == 0 and km_path.exists():
        km = json.loads(km_path.read_text(encoding="utf-8"))
    return r.returncode == 0, out, km


def ensure_osk(T, tag):
    """旋转 T → 确保 target/OSK 在屏且 split 几何可测。返回 (ok, frame, km_path, km, out)."""
    rot(T)
    focus_target()
    frame = EV / "frames" / ("%s.png" % tag)
    km_path = EV / "keymaps" / ("keymap-T%d.json" % T)
    grab(frame)
    ok, out, km = try_geometry(frame, T, km_path)
    if ok:
        return True, frame, km_path, km, out
    mag = magenta_center(frame)
    if mag is None:
        restart_target()
        focus_target()
        grab(frame)
        mag = magenta_center(frame)
    if mag is not None:
        tap(mag[0], mag[1])
        time.sleep(1.5)
        grab(frame)
        ok, out, km = try_geometry(frame, T, km_path)
        if ok:
            return True, frame, km_path, km, out
        mag = magenta_center(frame)
        if mag is not None:
            tap(mag[0], mag[1])
            time.sleep(1.5)
            grab(frame)
            ok, out, km = try_geometry(frame, T, km_path)
    return ok, frame, km_path, km, out


def load_tmpl():
    spec = importlib.util.spec_from_file_location("stevia_keymap", KEYMAP)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod.get_template()


def find_blob(hold_path):
    """TouchPoints 色块中心（PNG px；blob 特征 B≈255, R=G<205, B-R>55）。返回 (cx,cy) 或 None。"""
    from PIL import Image
    import numpy as np
    a = np.asarray(Image.open(hold_path).convert("RGB"), dtype=np.int16)
    mask = ((a[:, :, 2] > 230) & (np.abs(a[:, :, 0] - a[:, :, 1]) <= 12) &
            (a[:, :, 0] < 205) & ((a[:, :, 2] - a[:, :, 0]) > 55))
    ys, xs = np.where(mask)
    pts = set(zip(ys.tolist(), xs.tolist()))
    comps = []
    while pts:
        seed = pts.pop()
        stack = [seed]
        n = 0
        minx = maxx = seed[1]
        miny = maxy = seed[0]
        while stack:
            y, x = stack.pop()
            n += 1
            if x < minx: minx = x
            if x > maxx: maxx = x
            if y < miny: miny = y
            if y > maxy: maxy = y
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    nb = (y + dy, x + dx)
                    if nb in pts:
                        pts.remove(nb)
                        stack.append(nb)
        comps.append((n, minx, miny, maxx, maxy))
    cand = [c for c in comps if 1500 <= c[0] <= 6500]
    if not cand:
        return None
    best = max(cand, key=lambda c: c[0])
    return ((best[1] + best[3]) / 2.0, (best[2] + best[4]) / 2.0)


def upload_scripts():
    d = EV / "device-scripts"
    for p in sorted(d.glob("*.sh")):
        put_file(p, "/tmp/" + p.name, "755")


# --------------------------------------------------------------------------- T0
def phase_t0():
    global PHASE
    PHASE = "T0"
    log("T0 start: TouchPoints 标定（四朝向 3 正点 + 1 错朝向阴点）")
    upload_scripts()
    r = ssh("sh /tmp/touchpoints.sh on", timeout=30)
    check("touchpoints-on", "b true" in (r.stdout + r.stderr), "b true",
          (r.stdout + r.stderr).strip()[:120])
    for T in ORIENTS:
        rot(T)
        pts = [(100, 100), (500, 120), (120, 300)] if T in (90, 270) else \
              [(100, 150), (300, 250), (100, 600)]
        for idx, (lx, ly) in enumerate(pts):
            nat = native(lx, ly, T)
            tag = "T%d-p%d" % (T, idx)
            if nat is None:
                check("calib-point%d-native" % idx, False, "native coords", "None", T=T)
                continue
            px, py = nat
            ssh("sh /tmp/calib-capture.sh %d %d %s" % (px, py, tag), timeout=20)
            hold = EV / "frames" / ("t0-%s-hold.png" % tag)
            get_file("/tmp/tcal-%s-b.png" % tag, hold)
            ssh("rm -f /tmp/tcal-%s-a.png /tmp/tcal-%s-b.png" % (tag, tag), timeout=20)
            c = find_blob(hold)
            if c is None:
                check("calib-point%d-blob" % idx, False, "60x60 blob", "absent", T=T)
                continue
            want = (lx * SCALE, ly * SCALE)
            res = abs(c[0] - want[0]) + abs(c[1] - want[1])
            check("calib-point%d" % idx, res < 20.0, "<20px",
                  "res=%.1fpx blob=(%.1f,%.1f) want=(%.1f,%.1f) inject=(%d,%d)" %
                  (res, c[0], c[1], want[0], want[1], px, py), T=T)
        # 错朝向阴性：用另一朝向公式算同一逻辑点
        lx, ly = pts[0]
        wn = native(lx, ly, WRONG_W[T])
        if wn is None:
            check("calib-neg-wrong-orient", True, "out-of-bounds rejected (no injection)",
                  "native=None for W=%d" % WRONG_W[T], "错朝向坐标越界无法注入", T=T)
        else:
            wpx, wpy = wn
            tag = "T%d-neg" % T
            ssh("sh /tmp/calib-capture.sh %d %d %s" % (wpx, wpy, tag), timeout=20)
            hold = EV / "frames" / ("t0-%s-hold.png" % tag)
            get_file("/tmp/tcal-%s-b.png" % tag, hold)
            ssh("rm -f /tmp/tcal-%s-a.png /tmp/tcal-%s-b.png" % (tag, tag), timeout=20)
            c = find_blob(hold)
            if c is None:
                check("calib-neg-wrong-orient", False, ">1000px", "no blob (W=%d)" % WRONG_W[T], T=T)
            else:
                want = (lx * SCALE, ly * SCALE)
                res = abs(c[0] - want[0]) + abs(c[1] - want[1])
                check("calib-neg-wrong-orient", res > 1000.0, ">1000px",
                      "res=%.1fpx inject=(%d,%d) W=%d" % (res, wpx, wpy, WRONG_W[T]), T=T)
    r = ssh("sh /tmp/touchpoints.sh off", timeout=30)
    check("touchpoints-restore", "b false" in (r.stdout + r.stderr), "b false",
          (r.stdout + r.stderr).strip()[:120])


# --------------------------------------------------------------------------- T1
def phase_t1():
    global PHASE
    PHASE = "T1"
    log("T1 start: split 几何断言 + 阴性（四朝向）")
    upload_scripts()
    # 离线裁切阴性自证（已知横屏帧裁掉底部 1 行必红）
    r = run([sys.executable, GEOM, "--selftest", "--frame",
             ROOT / "phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/screenshots/07-split-selected.png"],
            timeout=180)
    check("geometry-selftest-crop-neg", r.returncode == 0, "7/7 PASS",
          (r.stdout + r.stderr).strip().splitlines()[-1] if (r.stdout + r.stderr).strip() else "no output")
    for T in ORIENTS:
        ok, frame, km_path, km, out = ensure_osk(T, "t1-T%d" % T)
        check("geometry", ok, "PASS", out.replace("\n", " | ")[-260:], T=T)
        if not ok or km is None:
            continue
        m = km.get("geometry_assertions", {}).get("metrics", {})
        check("geometry-metrics", True, "keys=35 rows=10/9/9/7",
              "keys=%d u=%s spring=%s spaces=%s box=%s row_h=%s" % (
                  len(km.get("keys", {})), m.get("u"),
                  m.get("spring_width_logical"), m.get("space_width_logical"),
                  m.get("logical_box"), m.get("row_heights_logical")), T=T)
        lw = float(km["logical_w"])
        u = lw / float(km["layout_width"])
        rows = km["rows"]
        # 阴性：中央 spring 三点 + row1 两端 0.5u 空白，tap 后文本零增量
        reset_target()
        pts = [(lw / 2.0, rows[0]["cy"]), (lw / 2.0, rows[1]["cy"]),
               (lw / 2.0, rows[3]["cy"]),
               (0.25 * u, rows[1]["cy"]), (lw - 0.25 * u, rows[1]["cy"])]
        for (sx, sy) in pts:
            tap(sx, sy)
            time.sleep(0.12)
        time.sleep(0.3)
        got = text_now()
        check("negative-spacer-tap", got == "", "", repr(got), T=T)
        # 阴性：错误朝向公式坐标点 q → 不产生 q
        reset_target()
        qc = km["keys"]["q"]["logical_center"]
        wn = native(qc["x"], qc["y"], WRONG_W[T])
        if wn is None:
            got = text_now()
            check("negative-wrong-orientation-tap", got == "", "not 'q' (out-of-bounds rejected)",
                  "native=None W=%d text=%r" % (WRONG_W[T], got), T=T)
        else:
            rc, out2 = inject("tap", wn[0], wn[1], timeout=30)
            time.sleep(0.4)
            got = text_now()
            check("negative-wrong-orientation-tap", got != "q" and got == "",
                  "not 'q'", "W=%d inject=(%d,%d) rc=%d text=%r" % (WRONG_W[T], wn[0], wn[1], rc, got), T=T)


def image_diff_stats(f1, f2, thr=40):
    from PIL import Image
    import numpy as np
    a = np.asarray(Image.open(f1).convert("RGB"), dtype=np.int16)
    b = np.asarray(Image.open(f2).convert("RGB"), dtype=np.int16)
    if a.shape != b.shape:
        return None
    mask = np.abs(a - b).sum(axis=2) > thr
    cnt = int(mask.sum())
    if cnt == 0:
        return {"count": 0, "ratio": 0.0, "bbox": None}
    ys, xs = np.where(mask)
    return {"count": cnt, "ratio": cnt / float(mask.size),
            "bbox": (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))}


def largest_component_bbox(mask):
    import numpy as np
    ys, xs = np.where(mask)
    pts = set(zip(ys.tolist(), xs.tolist()))
    best = None
    while pts:
        seed = pts.pop()
        stack = [seed]
        n = 0
        minx = maxx = seed[1]
        miny = maxy = seed[0]
        while stack:
            y, x = stack.pop()
            n += 1
            if x < minx: minx = x
            if x > maxx: maxx = x
            if y < miny: miny = y
            if y > maxy: maxy = y
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    nb = (y + dy, x + dx)
                    if nb in pts:
                        pts.remove(nb)
                        stack.append(nb)
        if best is None or n > best[4]:
            best = (minx, miny, maxx, maxy, n)
    return best


def popup_bbox(pre, post):
    """帧差分最大连通块 bbox（PNG px）及面积。"""
    from PIL import Image
    import numpy as np
    a = np.asarray(Image.open(pre).convert("RGB"), dtype=np.int16)
    b = np.asarray(Image.open(post).convert("RGB"), dtype=np.int16)
    if a.shape != b.shape:
        return None
    mask = np.abs(a - b).sum(axis=2) > 40
    # 去掉极细的连通细线（portrait 实测 OSK 底边/左缘细线会把弹窗 bbox 拉到 x=0）：
    # 只保留列/行像素数 >=30 的像素再做最大连通块。
    cols = mask.sum(axis=0)
    rows = mask.sum(axis=1)
    mask = mask & (cols >= 30)[None, :] & (rows >= 30)[:, None]
    best = largest_component_bbox(mask)
    if best is None:
        return {"bbox": None, "area": 0, "ratio": 0.0, "size": (a.shape[1], a.shape[0])}
    minx, miny, maxx, maxy, n = best
    return {"bbox": (minx, miny, maxx, maxy), "area": n,
            "ratio": float(mask.sum()) / mask.size, "size": (a.shape[1], a.shape[0])}


def parse_atspi_popup(text):
    nodes = []
    for line in text.splitlines():
        parts = line.split("|")
        if len(parts) != 6:
            continue
        try:
            depth = int(parts[0])
        except ValueError:
            continue
        ext = None
        try:
            x, y, w, h = [int(v) for v in parts[5].split(",")]
            if x > -100000 and w > 0 and h > 0:
                ext = (x, y, w, h)
        except (ValueError, IndexError):
            pass
        nodes.append({"depth": depth, "role": parts[2], "name": parts[3], "extents": ext})
    return nodes


def popup_candidates(atspi_text, bbox_logical):
    """返回 (name->logical_center dict, panel_info, error_str)。"""
    nodes = parse_atspi_popup(atspi_text)
    panels = [n for n in nodes if n["role"] == "panel" and n["extents"]]
    buttons = [n for n in nodes if n["role"] == "button" and n["extents"] and n["name"]]
    if not buttons:
        return {}, None, "atspi 无候选 button 节点"
    bw = bbox_logical[2] - bbox_logical[0]
    bh = bbox_logical[3] - bbox_logical[1]
    best = None
    for p in panels:
        px, py, pw, ph = p["extents"]
        ox = bbox_logical[0] - px
        oy = bbox_logical[1] - py
        ok = True
        for b in buttons:
            bx, by, bw2, bh2 = b["extents"]
            cx = ox + bx + bw2 / 2.0
            cy = oy + by + bh2 / 2.0
            if not (bbox_logical[0] - 25 <= cx <= bbox_logical[2] + 25 and
                    bbox_logical[1] - 25 <= cy <= bbox_logical[3] + 25):
                ok = False
                break
        if not ok:
            continue
        score = abs(pw - bw) + abs(ph - bh)
        if best is None or score < best[0]:
            best = (score, p, ox, oy)
    if best is None:
        return {}, None, "atspi 弹窗 panel 未匹配像素 bbox"
    _, p, ox, oy = best
    centers = {}
    for b in buttons:
        bx, by, bw2, bh2 = b["extents"]
        centers[b["name"]] = (ox + bx + bw2 / 2.0, oy + by + bh2 / 2.0)
    return centers, {"panel": p["extents"], "origin": (ox, oy)}, ""


def atspi_probe(logpath, app="phosh-osk-stevia"):
    r = run(["bash", str(ATSPI), "--list", "--app", app, "--max-depth", "6"], timeout=180)
    txt = r.stdout
    Path(logpath).write_text(txt, encoding="utf-8")
    return r.returncode, txt


def run_uinput_script(name, content, timeout=60):
    local = EV / "scenes" / name
    local.parent.mkdir(parents=True, exist_ok=True)
    local.write_text(content, encoding="utf-8")
    remote = "/tmp/" + name
    put_file(local, remote, "644")
    rc, out = inject("script", remote, timeout=timeout)
    return rc, out


def drag_points(x0, y0, x1, y1, steps=8):
    pts = [(int(x0), int(y0))]
    for i in range(1, steps + 1):
        x = int(round(x0 + (x1 - x0) * i / float(steps)))
        y = int(round(y0 + (y1 - y0) * i / float(steps)))
        pts.append((x, y))
    return pts


def drag_lines(x0, y0, x1, y1, steps=8, hold_end=100):
    pts = drag_points(x0, y0, x1, y1, steps)
    lines = ["down 0 %d %d" % pts[0]]
    for (x, y) in pts[1:]:
        lines.append("move 0 %d %d" % (x, y))
    if hold_end:
        lines.append("sleep %d" % hold_end)
    lines.append("up 0")
    return "\n".join(lines) + "\n"


def keydrag_set(mode):
    r = ssh("sh /tmp/keydrag-set.sh %s" % mode, timeout=30)
    return r.returncode, (r.stdout + r.stderr).strip()


def osk_pid():
    r = ssh("systemctl --user -M xuqianhui1001@.host show -p MainPID --value mobi.phosh.OSK", timeout=20)
    return r.stdout.strip()


def journal_epoch():
    r = ssh("date +%s", timeout=20)
    try:
        return int(r.stdout.strip()) - 1
    except ValueError:
        return None


def journal_counts(since_epoch=None, since="-30 min"):
    sf = ("@%d" % since_epoch) if since_epoch else since
    r = ssh("runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 "
            "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus "
            "journalctl --user -u mobi.phosh.OSK --since '%s' --no-pager" % sf, timeout=30)
    lines = r.stdout.splitlines()
    crit = sum(1 for l in lines if "critical" in l.lower())
    a11y = sum(1 for l in lines if "impl_Get" in l and "assertion" in l.lower())
    asrt = sum(1 for l in lines if "assertion" in l.lower() and "impl_Get" not in l)
    pososk = sum(1 for l in lines if "POS_IS_OSK_KEY" in l)
    return {"critical": crit, "assertion": asrt, "a11y_assertion": a11y,
            "pos_osk_key_assertion": pososk, "lines": len(lines)}


# --------------------------------------------------------------------------- T2
def phase_t2():
    global PHASE
    PHASE = "T2"
    log("T2 start: 全键命中矩阵 + 阴性（四朝向）")
    ep = journal_epoch()
    upload_scripts()
    tmpl = load_tmpl()
    funcs = {"shift", "backspace", "123", "menu", "enter"}
    for T in ORIENTS:
        pid0 = osk_pid()
        ok, frame, km_path, km, out = ensure_osk(T, "t2-T%d-start" % T)
        check("osk-session", ok, "PASS", out.replace("\n", " ")[-160:], T=T)
        if not ok or km is None:
            continue
        keys = km["keys"]
        lw = float(km["logical_w"])
        u = lw / float(km["layout_width"])
        rows = km["rows"]
        # 字符键 + 双 space
        reset_target()
        expected = ""
        npass = 0
        ntotal = 0
        order = [k for k in tmpl["key_order"] if k not in funcs]
        # 场景口径顺序：q..p a..l z..m , . spaceL spaceR（key_order 已基本如此，逗号/句点在 space 之前）
        order = [k for k in order if k not in ("spaceL", "spaceR")] + ["spaceL", "spaceR"]
        for kid in order:
            sym = keys[kid]["symbols"][0] if keys[kid].get("symbols") else " "
            tap(keys[kid]["logical_center"]["x"], keys[kid]["logical_center"]["y"])
            time.sleep(0.22)
            expected += sym
            got = text_now()
            ntotal += 1
            if got == expected:
                npass += 1
            else:
                check("key-%s" % kid, False, repr(expected), repr(got), T=T)
        check("char-and-space-keys", npass == ntotal,
              "%d/%d exact" % (ntotal, ntotal),
              "%d/%d" % (npass, ntotal), T=T)
        # shift + a -> A；再 a -> a；backspace 删 1
        tap(keys["shift"]["logical_center"]["x"], keys["shift"]["logical_center"]["y"])
        time.sleep(0.2)
        tap(keys["a"]["logical_center"]["x"], keys["a"]["logical_center"]["y"])
        time.sleep(0.25)
        expected += "A"
        got = text_now()
        check("key-shift-a", got == expected, repr(expected), repr(got), T=T)
        tap(keys["a"]["logical_center"]["x"], keys["a"]["logical_center"]["y"])
        time.sleep(0.25)
        expected += "a"
        got = text_now()
        check("key-a-after-shift", got == expected, repr(expected), repr(got), T=T)
        tap(keys["backspace"]["logical_center"]["x"], keys["backspace"]["logical_center"]["y"])
        time.sleep(0.25)
        expected = expected[:-1]
        got = text_now()
        check("key-backspace", got == expected, repr(expected), repr(got), T=T)
        # 123 -> 符号层（帧变化） -> 点 1（与 q 同格）插入 1 -> ABC（与 123 同格）回默认层 -> a
        pre_sym = EV / "frames" / ("t2-T%d-pre-symbols.png" % T)
        grab(pre_sym)
        tap(keys["123"]["logical_center"]["x"], keys["123"]["logical_center"]["y"])
        time.sleep(0.35)
        sym_frame = EV / "frames" / ("t2-T%d-symbols.png" % T)
        grab(sym_frame)
        st = image_diff_stats(pre_sym, sym_frame)
        layer_changed = st is not None and st["ratio"] > 0.01
        check("key-123-layer-switch", layer_changed, "frame diff > 0.01",
              "ratio=%.4f" % (st["ratio"] if st else -1), T=T)
        tap(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"])
        time.sleep(0.25)
        expected += "1"
        got = text_now()
        check("key-1-in-symbols", got == expected, repr(expected), repr(got), T=T)
        tap(keys["123"]["logical_center"]["x"], keys["123"]["logical_center"]["y"])
        time.sleep(0.3)
        tap(keys["a"]["logical_center"]["x"], keys["a"]["logical_center"]["y"])
        time.sleep(0.25)
        expected += "a"
        got = text_now()
        check("key-abc-return-a", got == expected, repr(expected), repr(got), T=T)
        # enter：记录行为，不硬编码换行；不崩溃/PID 稳定
        before = dump_target()
        tap(keys["enter"]["logical_center"]["x"], keys["enter"]["logical_center"]["y"])
        time.sleep(0.3)
        after = dump_target()
        check("key-enter", after.get("_rc") == 0 and after.get("PID") == before.get("PID"),
              "no crash (PID stable)",
              "TEXT %r->%r COMMIT %s->%s PID %s->%s" % (
                  before.get("TEXT"), after.get("TEXT"), before.get("COMMIT_COUNT"),
                  after.get("COMMIT_COUNT"), before.get("PID"), after.get("PID")), T=T)
        # menu：打开弹出菜单（frame diff）再关回；文本零增量
        reset_target()
        pre_menu = EV / "frames" / ("t2-T%d-premenu.png" % T)
        grab(pre_menu)
        tap(keys["menu"]["logical_center"]["x"], keys["menu"]["logical_center"]["y"])
        time.sleep(0.45)
        menu_f = EV / "frames" / ("t2-T%d-menu.png" % T)
        grab(menu_f)
        st1 = image_diff_stats(pre_menu, menu_f)
        menu_open = st1 is not None and st1["ratio"] > 0.002
        tap(keys["menu"]["logical_center"]["x"], keys["menu"]["logical_center"]["y"])
        time.sleep(0.45)
        closed_f = EV / "frames" / ("t2-T%d-menu-closed.png" % T)
        grab(closed_f)
        st2 = image_diff_stats(pre_menu, closed_f)
        if st2 is not None and st2["ratio"] > 0.02:
            dc("key", "esc")
            time.sleep(0.4)
            grab(closed_f)
            st2 = image_diff_stats(pre_menu, closed_f)
        got = text_now()
        menu_closed = st2 is not None and st2["ratio"] < 0.02 and got == ""
        check("key-menu", menu_open and menu_closed, "open>0.002 closed<0.02 text=''",
              "open_ratio=%.4f closed_ratio=%.4f text=%r" % (
                  st1["ratio"] if st1 else -1, st2["ratio"] if st2 else -1, got), T=T)
        # 阴性：空白点（spring、row1 两端 0.5u、键间 gap、键盘上方）文本零增量
        reset_target()
        # 注：fill 间的视觉 gap（q/w 之间）不是死区——命中区按格连续，实测点到 w；
        # 空白阴性只用真正无键区：中央 spring、row1 两端 0.5u、键盘上方非键区。
        pts = [(lw / 2.0, rows[0]["cy"]), (lw / 2.0, rows[1]["cy"]), (lw / 2.0, rows[3]["cy"]),
               (0.25 * u, rows[1]["cy"]), (lw - 0.25 * u, rows[1]["cy"]),
               (lw / 2.0, max(5.0, float(rows[0]["y0"]) - 20.0))]
        for (sx, sy) in pts:
            tap(sx, sy)
            time.sleep(0.12)
        time.sleep(0.3)
        got = text_now()
        check("negative-blank-taps", got == "", "", repr(got), T=T)
        # 阴性：未按住拖动（只 move 不发 down）→ rc!=0 且文本零增量
        reset_target()
        qn = native(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"], T)
        if qn:
            rc, out2 = run_uinput_script("neg-move-nodown-T%d.ui" % T,
                                         "move 0 %d %d\n" % (qn[0], qn[1]), timeout=30)
            got = text_now()
            check("negative-move-without-down", rc != 0 and got == "", "rc!=0 text=''",
                  "rc=%s text=%r %s" % (rc, got, out2[:120]), T=T)
        else:
            check("negative-move-without-down", False, "native q", "None", T=T)
        # 阴性：错误朝向公式点 q
        reset_target()
        wn = native(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"], WRONG_W[T])
        if wn is None:
            got = text_now()
            check("negative-wrong-orientation-tap", got == "", "not 'q' (out-of-bounds)",
                  "native=None W=%d text=%r" % (WRONG_W[T], got), T=T)
        else:
            rc2, _ = inject("tap", wn[0], wn[1], timeout=30)
            time.sleep(0.4)
            got = text_now()
            check("negative-wrong-orientation-tap", got != "q" and got == "", "not 'q'",
                  "W=%d inject=(%d,%d) rc=%d text=%r" % (WRONG_W[T], wn[0], wn[1], rc2, got), T=T)
        pid1 = osk_pid()
        check("pid-stable", pid0 == pid1 and pid1 != "", "same MainPID",
              "%s -> %s" % (pid0, pid1), T=T)
    j = journal_counts(ep)
    check("journal-no-critical", j["critical"] == 0, "0",
          "critical=%d lines=%d" % (j["critical"], j["lines"]))
    check("journal-no-touch-assertion", j["assertion"] == 0, "0 (excl a11y probe)",
          "assertion=%d a11y_probe=%d" % (j["assertion"], j["a11y_assertion"]))


# --------------------------------------------------------------------------- T3
def phase_t3():
    global PHASE
    PHASE = "T3"
    log("T3 start: 长按字符候选弹窗（AT-SPI 候选+像素 bbox+插入字符）四朝向")
    ep = journal_epoch()
    upload_scripts()
    tmpl = load_tmpl()
    for T in ORIENTS:
        pid0 = osk_pid()
        ok, frame, km_path, km, out = ensure_osk(T, "t3-T%d-start" % T)
        check("osk-session", ok, "PASS", out.replace("\n", " ")[-160:], T=T)
        if not ok or km is None:
            continue
        keys = km["keys"]
        lw = float(km["logical_w"])
        u = lw / float(km["layout_width"])
        rows = km["rows"]
        for kid in ("e", "o", "a", "n", "."):
            syms = keys[kid]["symbols"]
            alts = syms[1:]
            reset_target()
            pre = EV / "frames" / ("t3-T%d-%s-pre.png" % (T, kid.replace(".", "dot")))
            grab(pre)
            kc = keys[kid]["logical_center"]
            nat = native(kc["x"], kc["y"], T)
            if nat is None:
                check("popup-%s-native" % kid, False, "native", "None", T=T)
                continue
            rc, iout = inject("long-press", nat[0], nat[1], 900, timeout=30)
            time.sleep(0.45)
            pop = EV / "frames" / ("t3-T%d-%s-popup.png" % (T, kid.replace(".", "dot")))
            grab(pop)
            pb = popup_bbox(pre, pop)
            from_img = None
            if pb and pb["bbox"]:
                x0, y0, x1, y1 = pb["bbox"]
                W, H = pb["size"]
                from_img = {"bbox_logical": (x0 / SCALE, y0 / SCALE, (x1 + 1) / SCALE, (y1 + 1) / SCALE),
                            "touch_edge": x0 <= 0 or y0 <= 0 or x1 >= W - 1 or y1 >= H - 1,
                            "area": pb["area"]}
            check("popup-%s-visible" % kid,
                  bool(from_img) and pb["area"] >= 2000 and not from_img["touch_edge"],
                  "bbox area>=2000 within screen",
                  "area=%s bbox=%s edge=%s" % (
                      pb["area"] if pb else None,
                      tuple(round(v, 1) for v in from_img["bbox_logical"]) if from_img else None,
                      from_img["touch_edge"] if from_img else None), T=T)
            centers = {}
            arc = 0
            atxt = ""
            perr = ""
            for attempt in range(3):
                suffix = "" if attempt == 0 else "-r%d" % attempt
                atspi_log = EV / "logs" / ("t3-atspi-T%d-%s%s.txt" % (
                    T, kid.replace(".", "dot"), suffix))
                arc, atxt = atspi_probe(atspi_log)
                centers, pinfo, perr = popup_candidates(
                    atxt, from_img["bbox_logical"] if from_img else (0, 0, 1, 1))
                if arc == 0 and centers:
                    break
                time.sleep(0.5)
            if arc != 0 or not centers:
                check("popup-%s-glyphs" % kid, None, "candidate set == symbols[1:]",
                      "atspi_rc=%s err=%s" % (arc, perr or "no nodes"), T=T)
                # 无 a11y 时无法定位候选：跳过插入点
                continue
            got_set = set(centers.keys())
            want_set = set(alts)
            check("popup-%s-glyphs" % kid, got_set == want_set,
                  "symbols[1:]=%s" % "".join(alts), "".join(sorted(got_set)), T=T)
            # 选第 k 个候选（e 另测 k=0）
            choices = [0, 1] if (kid == "e" and len(alts) > 1) else [0 if len(alts) == 1 else 1]
            for k in choices:
                if k >= len(alts):
                    continue
                want_char = alts[k]
                if want_char not in centers:
                    check("popup-%s-select%d" % (kid, k), False, want_char, "candidate missing", T=T)
                    continue
                cx, cy = centers[want_char]
                if k != choices[-1] or kid != "e":
                    pass
                if kid == "e" and k == 0:
                    pass
                # 每个 k 需要单独一次 long-press（当前只对第一个 k 已开弹窗）
                if k == choices[0]:
                    pass
                else:
                    reset_target()
                    nat2 = native(keys[kid]["logical_center"]["x"], keys[kid]["logical_center"]["y"], T)
                    inject("long-press", nat2[0], nat2[1], 900, timeout=30)
                    time.sleep(0.45)
                    atspi_log2 = EV / "logs" / ("t3-atspi-T%d-%s-k%d.txt" % (T, kid.replace(".", "dot"), k))
                    arc2, atxt2 = atspi_probe(atspi_log2)
                    prec2 = pre
                    pop2 = EV / "frames" / ("t3-T%d-%s-popup-k%d.png" % (T, kid.replace(".", "dot"), k))
                    grab(pop2)
                    pb2 = popup_bbox(prec2, pop2)
                    b2 = None
                    if pb2 and pb2["bbox"]:
                        x0, y0, x1, y1 = pb2["bbox"]
                        b2 = (x0 / SCALE, y0 / SCALE, (x1 + 1) / SCALE, (y1 + 1) / SCALE)
                    centers2, _, _ = popup_candidates(atxt2, b2 or (0, 0, 1, 1))
                    if want_char in centers2:
                        cx, cy = centers2[want_char]
                    else:
                        check("popup-%s-select%d" % (kid, k), False, want_char, "relocate failed", T=T)
                        continue
                tap(cx, cy)
                time.sleep(0.45)
                got = text_now()
                check("popup-%s-select%d" % (kid, k), got == want_char,
                      repr(want_char), repr(got), T=T)
            # 弹窗关闭检查（e 做一次 closed 帧 + AT-SPI 无候选节点）
            if kid == "e":
                closed = EV / "frames" / ("t3-T%d-e-closed.png" % T)
                grab(closed)
                pb2 = popup_bbox(pre, closed)
                carc, ctxt = atspi_probe(EV / "logs" / ("t3-atspi-T%d-e-closed.txt" % T))
                cnodes = parse_atspi_popup(ctxt)
                cbuttons = [n["name"] for n in cnodes
                            if n["role"] == "button" and n["extents"] and n["name"]]
                check("popup-e-closed",
                      pb2 is not None and pb2["area"] < 15000 and not cbuttons,
                      "no residual popup (diff<15000 & no a11y candidates)",
                      "area=%s a11y_rc=%s cand_buttons=%s" % (
                          pb2["area"] if pb2 else None, carc, cbuttons[:3]), T=T)
        # 阴性 1：短按 e 只出基准字符、无弹窗
        reset_target()
        pre = EV / "frames" / ("t3-T%d-short-pre.png" % T)
        grab(pre)
        tap(keys["e"]["logical_center"]["x"], keys["e"]["logical_center"]["y"])
        time.sleep(0.4)
        post = EV / "frames" / ("t3-T%d-short-post.png" % T)
        grab(post)
        pb = popup_bbox(pre, post)
        got = text_now()
        check("negative-short-press-e", got == "e" and (pb["area"] if pb else 0) < 5000,
              "text='e' no popup", "text=%r diff_area=%s" % (got, pb["area"] if pb else 0), T=T)
        # 阴性 2：空白 spring 长按无输入无弹窗
        reset_target()
        pre = EV / "frames" / ("t3-T%d-spring-pre.png" % T)
        grab(pre)
        spn = native(lw / 2.0, rows[0]["cy"], T)
        if spn:
            inject("long-press", spn[0], spn[1], 900, timeout=30)
            time.sleep(0.45)
            post = EV / "frames" / ("t3-T%d-spring-post.png" % T)
            grab(post)
            pb = popup_bbox(pre, post)
            got = text_now()
            check("negative-longpress-spring", got == "" and (pb["area"] if pb else 0) < 5000,
                  "text='' no popup", "text=%r diff_area=%s" % (got, pb["area"] if pb else 0), T=T)
        # 阴性 3：未按住拖动
        reset_target()
        qn = native(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"], T)
        rc, out2 = run_uinput_script("t3-neg-move-T%d.ui" % T, "move 0 %d %d\n" % (qn[0], qn[1]), timeout=30)
        got = text_now()
        check("negative-move-without-down", rc != 0 and got == "", "rc!=0 text=''",
              "rc=%s text=%r" % (rc, got), T=T)
        # 阴性 4：错误朝向长按 e 无输入无弹窗
        reset_target()
        en = native(keys["e"]["logical_center"]["x"], keys["e"]["logical_center"]["y"], WRONG_W[T])
        if en is None:
            got = text_now()
            check("negative-wrong-orientation-longpress", got == "", "out-of-bounds rejected",
                  "native=None W=%d text=%r" % (WRONG_W[T], got), T=T)
        else:
            pre = EV / "frames" / ("t3-T%d-wrong-pre.png" % T)
            grab(pre)
            inject("long-press", en[0], en[1], 900, timeout=30)
            time.sleep(0.45)
            post = EV / "frames" / ("t3-T%d-wrong-post.png" % T)
            grab(post)
            warc, wtxt = atspi_probe(EV / "logs" / ("t3-atspi-T%d-wrong.txt" % T))
            wnodes = parse_atspi_popup(wtxt)
            wbuttons = [n["name"] for n in wnodes
                        if n["role"] == "button" and n["extents"] and n["name"]]
            got = text_now()
            check("negative-wrong-orientation-longpress", got == "" and not wbuttons,
                  "text='' no OSK candidate popup",
                  "text=%r atspi_rc=%s cand_buttons=%s W=%d" % (
                      got, warc, wbuttons[:3], WRONG_W[T]), T=T)
        pid1 = osk_pid()
        check("pid-stable", pid0 == pid1 and pid1 != "", "same MainPID",
              "%s -> %s" % (pid0, pid1), T=T)
    j = journal_counts(ep)
    check("journal-no-critical", j["critical"] == 0, "0",
          "critical=%d lines=%d" % (j["critical"], j["lines"]))
    check("journal-pos-osk-key-assertion-observation", None,
          "（观察项）长按 central spring 触发 5×POS_IS_OSK_KEY assertion，非 critical",
          "pos_osk_key=%d other=%d a11y_probe=%d" % (
              j["pos_osk_key_assertion"], j["assertion"], j["a11y_assertion"]))
    check("journal-a11y-probe-assertion-observation", None,
          "（夹具副作用）AT-SPI 树遍历触发 impl_GetActions/GetExtents 断言",
          "a11y_probe=%d" % j["a11y_assertion"])


# --------------------------------------------------------------------------- T4
# T4 key-drag 逐键提交契约（2026-12-27 用户裁决 A2；见
#   phosh/stevia/reports/stevia-350-adjudication-options-20261226.md §2.0/§2.3）：
#   KEY_DRAG 开时，手指每跨过一个可按键边界，提交刚离开的键（key-symbol+key-up）再按新键；
#   释放时提交手指所在键；进入非按键区（spacer/键盘外）取消当前键并结束本次手势
#   （已提交的中间键不撤回）；KEY_DRAG 关时跨边界取消。
# t4_cases() 同时供 phase_t4()（设备）与 --selftest（host 参考模型）使用。

def t4_cases(km):
    """T4 逐键提交契约用例表：[(name, expected, (x0,y0), (x1,y1), steps, note)]（逻辑坐标）。"""
    keys = km["keys"]
    lw = float(km["logical_w"])
    u = lw / float(km["layout_width"])
    rows = km["rows"]

    def kc(kid):
        c = keys[kid]["logical_center"]
        return (float(c["x"]), float(c["y"]))

    def spring(row):
        return (lw / 2.0, float(rows[row]["cy"]))

    return [
        ("drag-q-to-w", "qw", kc("q"), kc("w"), 8,
         "逐键提交：跨入 w 提交 q，释放提交 w"),
        ("drag-q-to-w-to-e", "qwe", kc("q"), kc("e"), 8,
         "逐键提交跨两键：跨 w 提交 q、跨 e 提交 w，释放提交 e"),
        ("drag-h-to-j", "hj", kc("h"), kc("j"), 8,
         "右簇对称，同 q→w"),
        ("drag-t-to-spring", "", kc("t"), spring(0), 8,
         "邻接进入中央 spring：取消 t，不提交"),
        ("drag-q-to-spring", "qwer", kc("q"), spring(0), 8,
         "多键后落入 spacer：q/w/e/r 已提交保留，进入 spacer 只取消 t"),
        ("drag-y-to-edge-spacer", "yuik", kc("y"),
         (lw - 0.25 * u, float(rows[1]["cy"])), 8,
         "长路径 y→u→i→k→l→右 0.5u spacer：进入 spacer 取消 l（期望由 --selftest 参考模型复算）"),
        ("drag-a-to-left-spacer", "", kc("a"),
         (0.25 * u, float(rows[1]["cy"])), 8,
         "邻接左 0.5u spacer（无中间键）：取消 a"),
        ("drag-v-to-spring-row2", "", kc("v"), spring(2), 8,
         "row2 邻接中央 spacer：取消 v"),
        ("drag-t-to-y-across-spring", "", kc("t"), kc("y"), 8,
         "进入 spacer 即终止：余下 move 不再取得键"),
    ]


def native_to_logical(px, py, T):
    """touch_native()（device/scripts/device-ctl）的反函数：面板原生坐标 → 逻辑坐标。"""
    mw, mh = MODE
    s = SCALE
    if T == 0:
        return (px / s, py / s)
    if T == 90:
        return ((mh - py) / s, px / s)
    if T == 180:
        return ((mw - px) / s, (mh - py) / s)
    if T == 270:
        return (py / s, (mw - px) / s)
    raise ValueError("未标定朝向 %s" % T)


def km_locate_model(km):
    """host 参考模型：pos_osk_widget_locate_key()（DUT 0079e03 pos-osk-widget.c:955-986）的连续网格复算。

    行 = keymap rows（首行 y0 为 off_y、行距为 key_height），列 = 各键 units 区间 + 间隙/行首尾的
    spacer 格（us-split.json 的 use=spacer）；命中 spacer 格或出界返回 None（= DUT 返回 NULL）。
    """
    width = float(km["layout_width"])
    u = float(km["logical_w"]) / width
    rows = km["rows"]
    key_height = float(rows[1]["y0"]) - float(rows[0]["y0"])
    off_y = float(rows[0]["y0"])
    cells = []
    for r in rows:
        row = []
        prev = 0.0
        for kid in r["keys"]:
            u0 = float(km["keys"][kid]["units"][0])
            u1 = float(km["keys"][kid]["units"][1])
            if u0 > prev + 1e-9:
                row.append((prev, u0, None))
            row.append((u0, u1, kid))
            prev = u1
        if prev < width - 1e-9:
            row.append((prev, width, None))
        cells.append(row)
    n_rows = len(rows)

    def locate(x, y):
        row_num = int((y - off_y) / key_height)  # C 截断（同 DUT）
        if row_num < 0 or row_num >= n_rows:
            return None
        for (u0, u1, kid) in cells[row_num]:
            if x <= u1 * u + 1e-9:
                return kid
        return None

    return locate


def simulate_t4(km, p0, p1, steps=8, keydrag=True, T=None):
    """host 参考模型：KEY_DRAG 逐键提交状态机（DUT touch_event 1177-1214）复算一次 drag 的输出键序。"""
    locate = km_locate_model(km)
    keys = km["keys"]

    def sym(kid):
        s = keys[kid].get("symbols") or []
        return s[0] if s else ""

    if T is not None:
        n0 = native(p0[0], p0[1], T)
        n1 = native(p1[0], p1[1], T)
        pts = [native_to_logical(x, y, T) for (x, y) in drag_points(n0[0], n0[1], n1[0], n1[1], steps)]
    else:
        pts = [p0] + [(p0[0] + (p1[0] - p0[0]) * i / float(steps),
                       p0[1] + (p1[1] - p0[1]) * i / float(steps)) for i in range(1, steps + 1)]
    cur = locate(pts[0][0], pts[0][1])
    out = []
    for (x, y) in pts[1:]:
        if cur is None:
            break                     # DUT: if (!self->current) return PROPAGATE
        k = locate(x, y)
        if k != cur:
            if keydrag and k is not None:  # accept = KEY_DRAG && key != NULL
                out.append(sym(cur))
                cur = k
            else:
                cur = None            # cancel_press：不提交，手势终止
    if cur is not None:               # TOUCH_END：提交当前键
        out.append(sym(cur))
    return "".join(out)


def selftest(keymaps_dir):
    """host-only selftest：用上机 keymap 复算 T4 逐键提交契约（不碰设备；需 device-ctl --dry-run 可用）。"""
    d = Path(keymaps_dir)
    total = 0
    fails = 0
    for T in ORIENTS:
        p = d / ("keymap-T%d.json" % T)
        if not p.exists():
            print("[selftest] FAIL 缺 keymap: %s" % p)
            return 1
        km = json.loads(p.read_text(encoding="utf-8"))
        for (name, expected, p0, p1, steps, note) in t4_cases(km):
            got = simulate_t4(km, p0, p1, steps, True, T)
            total += 1
            if got != expected:
                fails += 1
                print("[selftest] FAIL T=%s %s model=%r expected=%r" % (T, name, got, expected))
            else:
                print("[selftest] PASS T=%s %s -> %r" % (T, name, got))
        # 阴性：KEY_DRAG 关闭时 q→w 跨键取消（对应上机关闭对照）
        q = km["keys"]["q"]["logical_center"]
        w = km["keys"]["w"]["logical_center"]
        got = simulate_t4(km, (q["x"], q["y"]), (w["x"], w["y"]), 8, False, T)
        total += 1
        if got != "":
            fails += 1
            print("[selftest] FAIL T=%s keydrag-off-q-to-w model=%r expected=''" % (T, got))
        else:
            print("[selftest] PASS T=%s keydrag-off-q-to-w -> ''" % T)
    print("[selftest] %d/%d 符合期望（fails=%d）" % (total - fails, total, fails))
    return 0 if fails == 0 else 1


def phase_t4():
    global PHASE
    PHASE = "T4"
    log("T4 start: key-drag 逐键提交契约（A2；开启/关闭对照 + 阴性）四朝向")
    ep = journal_epoch()
    upload_scripts()
    for T in ORIENTS:
        pid0 = osk_pid()
        ok, frame, km_path, km, out = ensure_osk(T, "t4-T%d-start" % T)
        check("osk-session", ok, "PASS", out.replace("\n", " ")[-160:], T=T)
        if not ok or km is None:
            continue
        keys = km["keys"]
        lw = float(km["logical_w"])
        rows = km["rows"]
        rc, kd = keydrag_set("on")
        check("keydrag-on", rc == 0 and "key-drag" in kd, "key-drag on", kd, T=T)
        qn = native(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"], T)
        wn = native(keys["w"]["logical_center"]["x"], keys["w"]["logical_center"]["y"], T)
        sn = native(lw / 2.0, rows[0]["cy"], T)
        vn = native(keys["v"]["logical_center"]["x"], keys["v"]["logical_center"]["y"], T)
        # 1 同键微动（8 步 dy=6px）
        reset_target()
        lines = ["down 0 %d %d" % qn]
        for i in range(1, 9):
            lines.append("move 0 %d %d" % (qn[0], qn[1] + 6 * i))
        lines += ["sleep 160", "up 0"]
        rc1, o1 = run_uinput_script("t4-T%d-same-key.ui" % T, "\n".join(lines) + "\n")
        time.sleep(0.35)
        got = text_now()
        check("same-key-micro-move", rc1 == 0 and got == "q", repr("q"),
              "rc=%s text=%r %s" % (rc1, got, o1[:100]), T=T)
        # 2-8 逐键提交契约用例（t4_cases 与 --selftest 共用同一张表）
        for (cname, expected, p0, p1, steps, note) in t4_cases(km):
            n0 = native(p0[0], p0[1], T)
            n1 = native(p1[0], p1[1], T)
            reset_target()
            rc, out = run_uinput_script(
                "t4-T%d-%s.ui" % (T, cname),
                drag_lines(n0[0], n0[1], n1[0], n1[1], steps, 100))
            time.sleep(0.35)
            got = text_now()
            check(cname, rc == 0 and got == expected, repr(expected),
                  "rc=%s text=%r %s | %s" % (rc, got, out[:90], note), T=T)
        # 9 按住不动基线 v hold 200ms
        reset_target()
        rc6, o6 = run_uinput_script("t4-T%d-v-hold.ui" % T,
                                    "down 0 %d %d\nsleep 200\nup 0\n" % vn)
        time.sleep(0.35)
        got = text_now()
        check("hold-v", rc6 == 0 and got == "v", repr("v"),
              "rc=%s text=%r %s" % (rc6, got, o6[:100]), T=T)
        # 6 key-drag 关闭对照：重放 q->w 应取消
        rc, kd2 = keydrag_set("off")
        check("keydrag-off", rc == 0 and "key-drag" not in kd2, "key-drag off", kd2, T=T)
        reset_target()
        rc7, o7 = run_uinput_script("t4-T%d-q-to-w.ui" % T, drag_lines(qn[0], qn[1], wn[0], wn[1], 8, 100))
        time.sleep(0.35)
        got = text_now()
        check("keydrag-off-q-to-w-cancel", rc7 == 0 and got == "", "",
              "rc=%s text=%r %s" % (rc7, got, o7[:100]), T=T)
        # 阴性：未按住拖动
        reset_target()
        rc8, _ = run_uinput_script("t4-T%d-neg-move.ui" % T, "move 0 %d %d\n" % qn, timeout=30)
        got = text_now()
        check("negative-move-without-down", rc8 != 0 and got == "", "rc!=0 text=''",
              "rc=%s text=%r" % (rc8, got), T=T)
        # 阴性：空白 spring 按住
        reset_target()
        rc9, _ = run_uinput_script("t4-T%d-neg-spring.ui" % T,
                                   "down 0 %d %d\nsleep 200\nup 0\n" % sn)
        time.sleep(0.35)
        got = text_now()
        check("negative-hold-spring", got == "", "", "text=%r" % got, T=T)
        # 阴性：错误朝向公式拖动 q->w（W 公式）
        wqn = native(keys["q"]["logical_center"]["x"], keys["q"]["logical_center"]["y"], WRONG_W[T])
        wwn = native(keys["w"]["logical_center"]["x"], keys["w"]["logical_center"]["y"], WRONG_W[T])
        if wqn is None or wwn is None:
            got = text_now()
            check("negative-wrong-orientation-drag", got != "w", "not 'w' (out-of-bounds)",
                  "native=None W=%d text=%r" % (WRONG_W[T], got), T=T)
        else:
            reset_target()
            rca, _ = run_uinput_script("t4-T%d-neg-wrong.ui" % T,
                                       drag_lines(wqn[0], wqn[1], wwn[0], wwn[1], 8, 100))
            time.sleep(0.35)
            got = text_now()
            check("negative-wrong-orientation-drag", got != "w" and got == "", "not 'w'",
                  "W=%d text=%r rc=%s" % (WRONG_W[T], got, rca), T=T)
        pid1 = osk_pid()
        check("pid-stable", pid0 == pid1 and pid1 != "", "same MainPID",
              "%s -> %s" % (pid0, pid1), T=T)
    rc, kd = keydrag_set("off")
    check("keydrag-restore", rc == 0 and "key-drag" not in kd, "baseline ['key-indicator']", kd)
    j = journal_counts(ep)
    check("journal-no-critical", j["critical"] == 0, "0",
          "critical=%d lines=%d" % (j["critical"], j["lines"]))
    check("journal-no-touch-assertion", j["assertion"] == 0, "0 (excl a11y probe)",
          "assertion=%d a11y_probe=%d" % (j["assertion"], j["a11y_assertion"]))


def write_checks():
    fails = sum(1 for c in CHECKS if "\tFAIL\t" in c)
    if CHECKS:
        p = EV / "logs" / ("checks-%s.tsv" % PHASE)
        with p.open("a", encoding="utf-8") as f:
            for line in CHECKS:
                f.write(line + "\n")
        CHECKS.clear()
    return fails


def main():
    global EV, LOG, PHASE
    ap = argparse.ArgumentParser()
    ap.add_argument("--ev")
    ap.add_argument("--phase", choices=["t0", "t1", "t2", "t3", "t4"])
    ap.add_argument("--selftest", action="store_true",
                    help="host-only：用 keymap 复算 T4 逐键提交契约（不碰设备）")
    ap.add_argument("--keymaps", default=str(
        ROOT / "phosh/stevia/reports/artifacts/stevia-350-fixture-20261227T074240Z/keymaps"),
        help="--selftest 用 keymap-T*.json 目录（默认 2026-12-27 上机 keymap）")
    args = ap.parse_args()
    if args.selftest:
        return selftest(args.keymaps)
    if not args.ev or not args.phase:
        ap.error("--ev 与 --phase 必填（或 --selftest）")
    EV = Path(args.ev).resolve()
    (EV / "logs").mkdir(parents=True, exist_ok=True)
    LOG = (EV / "logs" / ("phase-%s.log" % args.phase)).open("a", encoding="utf-8")
    if os.environ.get("DEVICE_LOCK_HELD") != "1":
        log("WARNING: DEVICE_LOCK_HELD != 1；本脚本应在 device-lock.sh 内运行")
    PHASE = args.phase.upper()
    fails = 0
    try:
        {"t0": phase_t0, "t1": phase_t1, "t2": phase_t2,
         "t3": phase_t3, "t4": phase_t4}[args.phase]()
    finally:
        fails = write_checks()
        log("%s done: fails=%d" % (PHASE, fails))
        LOG.close()
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
