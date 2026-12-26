#!/usr/bin/env python3
"""assert-multioutput.py — host-side assertions for the phoc !838 multi-output
software fixture (evidence produced by device-phoc-nested.sh, fetched by
run-sw.sh).

    assert-multioutput.py --evidence DIR --mode S3 [--build 0002b] [-o summary.json]
    assert-multioutput.py --selftest        # offline: synthetic evidence + mutations

Modes: P0-a P0-b P0-c P0-d P0-f P0-g S1 S2 S3 S3b S4 S5 S6 S7
Builds: 0002b (default, 0001+0002b), 0001 (0001-only control: S3b expects the
        stale-ack assertion), main (no-0001 control: S3 expects B to be stalled)

Exit codes: 0 every check is PASS/SKIP (INFO is recorded, never fatal);
1 at least one FAIL; 2 usage or unreadable evidence.

PNG checks need only the standard library (IHDR/IDAT + zlib; 8-bit
non-interlaced gray/RGB/gray-alpha/RGBA). If libpng hits an unsupported layout
the decoder falls back to PIL when importable, otherwise the check is SKIPped
with an explicit reason (never silently passed).
"""
import argparse
import json
import os
import re
import struct
import sys
import tempfile
import zlib

PNG_MIN_MEAN = 20.0
PNG_MIN_NONBLACK = 0.05

RE_ASSERTION = re.compile(r"assertion|g_return_if_fail")
RE_CRITICAL = re.compile(r"CRITICAL \*\*|critical")
RE_TIMEOUT = re.compile(r"Timeout \(\d+ms\) expired")
RE_UAF = re.compile(r"UAF|use-after-free|corrupted")
RE_RENDERER = re.compile(r"Could not create renderer|Failed to create renderer|EGL|Failed to initialize")
RE_START = re.compile(r"Starting new layout transaction")
RE_FINISH = re.compile(r"Layout transaction finished after (\d+)ms")
RE_OUTPUT_ADDED = re.compile(r"Output '([^']+)' added")


# --------------------------------------------------------------------------- #
# evidence access
# --------------------------------------------------------------------------- #
def parse_kv(text):
    kv = {}
    for line in text.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            kv[k.strip()] = v.strip()
    return kv


class Evidence:
    def __init__(self, root):
        self.root = os.path.abspath(root)
        cand = os.path.join(self.root, "out")
        self.out = cand if os.path.isdir(cand) else self.root
        if not os.path.isdir(self.out):
            raise IOError("evidence dir not found: %s" % self.root)
        self.env = self._kv("env.txt")
        self.markers = self._text("markers.txt") or ""
        self.logsplit = self._parse_logsplit()
        self._logcache = {}
        self._snaps = None

    # -- primitives
    def path(self, name):
        return os.path.join(self.out, name)

    def exists(self, name):
        return os.path.exists(self.path(name))

    def _text(self, name):
        p = self.path(name)
        if not os.path.exists(p):
            return None
        with open(p, "rb") as f:
            return f.read().decode("utf-8", "replace")

    def _bytes(self, name):
        p = self.path(name)
        if not os.path.exists(p):
            return None
        with open(p, "rb") as f:
            return f.read()

    def _kv(self, name):
        t = self._text(name)
        return parse_kv(t) if t else {}

    def _parse_logsplit(self):
        out = []
        t = self._text("logsplit.txt") or ""
        for line in t.splitlines():
            m = re.match(r"^block=(\S+)\s+role=(\S+)\s+bytes=(\d+)\s*$", line)
            if m:
                out.append({"block": m.group(1), "role": m.group(2),
                            "bytes": int(m.group(3))})
        return out

    # -- logs
    def log_bytes(self, role):
        return self._bytes("phoc-%s.log" % role)

    def log(self, role):
        if role not in self._logcache:
            b = self.log_bytes(role)
            self._logcache[role] = None if b is None else b.decode("utf-8", "replace")
        return self._logcache[role]

    def log_roles(self):
        roles = []
        for name in sorted(os.listdir(self.out)):
            m = re.match(r"^phoc-(.+)\.log$", name)
            if m:
                roles.append(m.group(1))
        return roles

    def _offset(self, role, block):
        for e in self.logsplit:
            if e["role"] == role and e["block"] == block:
                return e["bytes"]
        return None

    def log_block(self, role, base):
        """text between markers `<base>-start` and `<base>-end` (byte offsets)."""
        start = self._offset(role, base + "-start")
        end = self._offset(role, base + "-end")
        if start is None or end is None or end < start:
            return None
        b = self.log_bytes(role) or b""
        return b[start:end].decode("utf-8", "replace")

    def log_until(self, role, boundary):
        """text before marker `boundary`; full log if the marker is absent."""
        off = self._offset(role, boundary)
        b = self.log_bytes(role)
        if b is None:
            return None
        if off is None:
            return b.decode("utf-8", "replace")
        return b[:off].decode("utf-8", "replace")

    # -- snapshots
    def snaps(self):
        if self._snaps is None:
            self._snaps = {}
            for name in sorted(os.listdir(self.out)):
                m = re.match(r"^snap-(.+)\.txt$", name)
                if m:
                    self._snaps[m.group(1)] = self._kv(name)
        return self._snaps

    # -- probe readings
    def probe(self, name):
        return self._kv("probe-%s.txt" % name)

    # -- wlr-randr
    def randr(self, step):
        text = self._text("wlr-randr-%s.txt" % step)
        if text is None:
            return None
        return parse_randr(text)


# --------------------------------------------------------------------------- #
# parsers
# --------------------------------------------------------------------------- #
def count_log(text):
    lines = text.splitlines()
    asrt = [l for l in lines if RE_ASSERTION.search(l)]
    crit = [l for l in lines if RE_CRITICAL.search(l) and not RE_ASSERTION.search(l)]
    to = [l for l in lines if RE_TIMEOUT.search(l)]
    uaf = [l for l in lines if RE_UAF.search(l)]
    rnd = [l for l in lines if RE_RENDERER.search(l)]
    starts = [l for l in lines if RE_START.search(l)]
    finishes = []
    for l in lines:
        m = RE_FINISH.search(l)
        if m:
            finishes.append(int(m.group(1)))
    added = []
    for l in lines:
        m = RE_OUTPUT_ADDED.search(l)
        if m:
            added.append(m.group(1))
    return {
        "assertion": len(asrt),
        "critical": len(crit),
        "timeout": len(to),
        "uaf": len(uaf),
        "renderer_err": len(rnd),
        "transaction_starts": len(starts),
        "transaction_finishes": len(finishes),
        "finish_ms": finishes,
        "outputs_added": added,
        "samples": {
            "assertion": asrt[:5],
            "critical": crit[:5],
            "timeout": to[:5],
            "uaf": uaf[:5],
            "renderer_err": rnd[:5],
        },
    }


def parse_randr(text):
    outputs = []
    cur = None
    rc = None
    for line in text.splitlines():
        if not line.strip():
            continue
        m = re.match(r"^rc=(\d+)\s*$", line)
        if m:
            rc = int(m.group(1))
            continue
        if line.startswith("#"):
            continue
        if line[0] not in " \t":
            name = line.split()[0]
            cur = {"name": name, "enabled": None, "transform": None,
                   "position": None, "scale": None, "current_mode": None,
                   "modes": [], "raw": line}
            outputs.append(cur)
            continue
        if cur is None:
            continue
        s = line.strip()
        m = re.match(r"^Enabled:\s*(\S+)", s)
        if m:
            cur["enabled"] = m.group(1).lower() in ("yes", "current", "true")
            cur["enabled_raw"] = m.group(1)
            continue
        m = re.match(r"^Transform:\s*(\S+)", s)
        if m:
            cur["transform"] = m.group(1)
            continue
        m = re.match(r"^Position:\s*(\d+)\s*,\s*(\d+)", s)
        if m:
            cur["position"] = (int(m.group(1)), int(m.group(2)))
            continue
        m = re.match(r"^Scale:\s*([\d.]+)", s)
        if m:
            cur["scale"] = float(m.group(1))
            continue
        m = re.match(r"^(\d+)x(\d+)\s+px,\s+[\d.]+ Hz(.*)$", s)
        if m:
            mode = (int(m.group(1)), int(m.group(2)))
            cur["modes"].append(mode)
            if "current" in m.group(3):
                cur["current_mode"] = mode
            continue
    return {"rc": rc, "outputs": outputs, "by_name": {o["name"]: o for o in outputs}}


# --------------------------------------------------------------------------- #
# PNG (stdlib only; PIL is an optional fallback for exotic layouts)
# --------------------------------------------------------------------------- #
PNG_SIG = b"\x89PNG\r\n\x1a\n"


def _unfilter(raw, height, stride, bpp):
    out = bytearray()
    prev = bytearray(stride)
    pos = 0
    for _ in range(height):
        ftype = raw[pos]
        pos += 1
        line = bytearray(raw[pos:pos + stride])
        if len(line) != stride:
            raise ValueError("truncated scanline")
        pos += stride
        if ftype == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa = abs(p - a)
                pb = abs(p - b)
                pc = abs(p - c)
                if pa <= pb and pa <= pc:
                    pr = a
                elif pb <= pc:
                    pr = b
                else:
                    pr = c
                line[i] = (line[i] + pr) & 0xFF
        elif ftype != 0:
            raise ValueError("unsupported PNG filter %d" % ftype)
        out += line
        prev = line
    return out


def png_stats_stdlib(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != PNG_SIG:
        raise ValueError("not a PNG")
    pos = 8
    idat = b""
    width = height = bit_depth = color_type = interlace = None
    while pos + 8 <= len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        ctype = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, _c, _f, interlace = struct.unpack(">IIBBBBB", chunk)
        elif ctype == b"IDAT":
            idat += chunk
        elif ctype == b"IEND":
            break
    if width is None:
        raise ValueError("PNG without IHDR")
    if bit_depth != 8 or interlace != 0 or color_type not in (0, 2, 4, 6):
        raise ValueError("unsupported PNG layout: bit_depth=%s color_type=%s interlace=%s"
                         % (bit_depth, color_type, interlace))
    channels = {0: 1, 2: 3, 4: 2, 6: 4}[color_type]
    raw = zlib.decompress(idat)
    stride = width * channels
    if len(raw) < (stride + 1) * height:
        raise ValueError("truncated PNG pixel data")
    pix = _unfilter(raw, height, stride, channels)
    total = width * height
    step = max(1, total // 40000)
    n = 0
    acc = 0.0
    nonblack = 0
    black = 0
    idx = 0
    while idx < total:
        off = idx * channels
        if channels >= 3:
            v = max(pix[off], pix[off + 1], pix[off + 2])
        else:
            v = pix[off]
        acc += v
        if v >= 32:
            nonblack += 1
        if v < 16:
            black += 1
        n += 1
        idx += step
    return {
        "width": width,
        "height": height,
        "channels": channels,
        "samples": n,
        "mean": round(acc / n, 2),
        "nonblack_fraction": round(nonblack / n, 4),
        "black_fraction": round(black / n, 4),
        "decoder": "stdlib",
    }


def png_stats(path):
    try:
        return png_stats_stdlib(path)
    except Exception as exc:  # noqa: BLE001 - fall back, then SKIP with reason
        try:
            from PIL import Image  # type: ignore
        except Exception:
            raise RuntimeError("%s (stdlib decoder; PIL unavailable)" % exc)
        im = Image.open(path).convert("RGB")
        px = im.load()
        w, h = im.size
        total = w * h
        step = max(1, total // 40000)
        acc = 0.0
        nonblack = 0
        black = 0
        n = 0
        idx = 0
        while idx < total:
            r, g, b = px[idx % w, idx // w]
            v = max(r, g, b)
            acc += v
            if v >= 32:
                nonblack += 1
            if v < 16:
                black += 1
            n += 1
            idx += step
        return {
            "width": w, "height": h, "channels": 3, "samples": n,
            "mean": round(acc / n, 2),
            "nonblack_fraction": round(nonblack / n, 4),
            "black_fraction": round(black / n, 4),
            "decoder": "PIL(%s)" % exc,
        }


# --------------------------------------------------------------------------- #
# check collector
# --------------------------------------------------------------------------- #
class Checker:
    def __init__(self):
        self.checks = []

    def add(self, cid, status, detail, **values):
        item = {"id": cid, "status": status, "detail": detail}
        if values:
            item["values"] = values
        self.checks.append(item)

    def check(self, cid, ok, ok_detail, fail_detail, **values):
        self.add(cid, "PASS" if ok else "FAIL", ok_detail if ok else fail_detail, **values)
        return ok

    def info(self, cid, detail, **values):
        self.add(cid, "INFO", detail, **values)

    def skip(self, cid, detail, **values):
        self.add(cid, "SKIP", detail, **values)

    def counts(self):
        out = {"PASS": 0, "FAIL": 0, "SKIP": 0, "INFO": 0}
        for c in self.checks:
            out[c["status"]] = out.get(c["status"], 0) + 1
        return out

    def result(self):
        return "FAIL" if any(c["status"] == "FAIL" for c in self.checks) else "PASS"


class Ctx:
    def __init__(self, ev, mode, build, usr_phoc_sha=None):
        self.ev = ev
        self.mode = mode
        self.build = build
        self.usr_phoc_sha = usr_phoc_sha
        self.c = Checker()

    # -- shared helpers
    def have(self, tool):
        return self.ev.env.get(tool, "missing") not in ("", "missing")

    def randr(self, step):
        r = self.ev.randr(step)
        if r is None:
            self.c.add("randr-%s-present" % step, "FAIL", "missing wlr-randr-%s.txt" % step)
        return r

    def png(self, step, expect_nonblack=True):
        path = self.ev.path("%s.png" % step)
        if not os.path.exists(path):
            self.c.add("png-%s-nonblack" % step, "FAIL", "missing %s.png" % step)
            return None
        if os.path.getsize(path) == 0:
            self.c.add("png-%s-nonblack" % step, "FAIL", "%s.png is empty" % step)
            return None
        try:
            st = png_stats(path)
        except Exception as exc:  # noqa: BLE001
            self.c.skip("png-%s-nonblack" % step, "cannot decode %s.png: %s" % (step, exc))
            return None
        ok = st["mean"] >= PNG_MIN_MEAN and st["nonblack_fraction"] >= PNG_MIN_NONBLACK
        if expect_nonblack:
            self.c.check(
                "png-%s-nonblack" % step, ok,
                "%dx%d mean=%.1f nonblack=%.3f" % (st["width"], st["height"], st["mean"], st["nonblack_fraction"]),
                "%dx%d mean=%.1f nonblack=%.3f (< mean %.0f or nonblack %.2f)"
                % (st["width"], st["height"], st["mean"], st["nonblack_fraction"],
                   PNG_MIN_MEAN, PNG_MIN_NONBLACK),
                **st)
        return st

    def log_counts(self, role):
        text = self.ev.log(role)
        if text is None:
            return None
        return count_log(text)

    def assert_clean_log(self, role, allow_timeout=0, allow_assertion=0, prefix=None):
        text = self.ev.log(role) if prefix is None else self.ev.log_until(role, prefix)
        if text is None:
            self.c.add("log-%s-present" % role, "FAIL", "missing phoc-%s.log" % role)
            return None
        cnt = count_log(text)
        self.c.check("log-critical-%s" % role, cnt["critical"] == 0, "critical=0",
                     "critical=%d %s" % (cnt["critical"], cnt["samples"]["critical"]), **cnt)
        self.c.check("log-uaf-%s" % role, cnt["uaf"] == 0, "uaf=0",
                     "uaf=%d %s" % (cnt["uaf"], cnt["samples"]["uaf"]))
        self.c.check(
            "log-timeout-%s" % role, cnt["timeout"] == allow_timeout,
            "timeout=%d (expected %d)" % (cnt["timeout"], allow_timeout),
            "timeout=%d (expected %d) %s" % (cnt["timeout"], allow_timeout, cnt["samples"]["timeout"]))
        self.c.check(
            "log-assertion-%s" % role, cnt["assertion"] == allow_assertion,
            "assertion=%d (expected %d)" % (cnt["assertion"], allow_assertion),
            "assertion=%d (expected %d) %s"
            % (cnt["assertion"], allow_assertion, cnt["samples"]["assertion"]))
        return cnt


# --------------------------------------------------------------------------- #
# common (all modes): live-session isolation readback
# --------------------------------------------------------------------------- #
def assert_common(ctx):
    ev, c = ctx.ev, ctx.c
    snaps = ev.snaps()
    if not snaps:
        c.add("snaps-present", "FAIL", "no snap-*.txt in evidence")
        return
    c.add("snaps-present", "PASS", "%d snapshots" % len(snaps), tags=sorted(snaps))
    tags = sorted(snaps)
    first = snaps[tags[0]]
    for tag in tags:
        s = snaps[tag]
        c.check("live-phosh-%s" % tag, s.get("phosh_comm") == "1",
                "phosh_comm=1", "phosh_comm=%s (live phosh not 1)" % s.get("phosh_comm"))
        try:
            phoc_comm = int(s.get("phoc_comm", "0"))
        except ValueError:
            phoc_comm = 0
        c.check("live-phoc-alive-%s" % tag, phoc_comm >= 1,
                "phoc_comm=%s >= 1" % s.get("phoc_comm"),
                "phoc_comm=%s (live phoc gone)" % s.get("phoc_comm"))
        if tag.endswith("after-kill"):
            c.check("nested-gone-%s" % tag, phoc_comm == 1,
                    "phoc_comm=1", "phoc_comm=%s (nested phoc left running)" % s.get("phoc_comm"))
            c.check("nested-procs-gone-%s" % tag, s.get("nested_alive") == "0",
                    "nested_alive=0", "nested_alive=%s (nested client/phoc left running)"
                    % s.get("nested_alive"))
        for key in ("dmesg_gpu", "core_files", "journal_phoc_boot", "divert_count",
                    "usr_bin_phoc_sha"):
            if first.get(key) is None:
                continue
            c.check("iso-%s-%s" % (key, tag), s.get(key) == first.get(key),
                    "%s=%s (unchanged)" % (key, first.get(key)),
                    "%s changed: %s -> %s" % (key, first.get(key), s.get(key)))
        c.check("iso-opt-elden-phoc-%s" % tag, s.get("opt_elden_phoc_059") == "absent",
                "no /opt/elden-phoc-059", "/opt/elden-phoc-059=%s" % s.get("opt_elden_phoc_059"))
        if ctx.usr_phoc_sha:
            c.check("iso-usr-phoc-sha-%s" % tag, s.get("usr_bin_phoc_sha") == ctx.usr_phoc_sha,
                    "/usr/bin/phoc sha unchanged", "/usr/bin/phoc sha=%s != %s"
                    % (s.get("usr_bin_phoc_sha"), ctx.usr_phoc_sha))


# --------------------------------------------------------------------------- #
# P0 probes
# --------------------------------------------------------------------------- #
def mode_P0_a(ctx):
    ev, c = ctx.ev, ctx.c
    p = ev.probe("p0a")
    if not p:
        c.add("p0a-readout", "FAIL", "missing probe-p0a.txt")
        return
    c.check("p0a-socket", p.get("socket_rc") == "0", "socket created",
            "socket_rc=%s (headless phoc did not create its socket)" % p.get("socket_rc"))
    c.check("p0a-alive", p.get("phoc_alive") == "yes", "phoc alive after 3s",
            "phoc not alive (renderer/headless startup failure)")
    c.check("p0a-renderer", p.get("renderer_errors") == "0", "no renderer/EGL errors",
            "renderer_errors=%s -> draft §5 P0-a degradation: rebuild with "
            "-Dwlroots:renderers=gles2,pixman" % p.get("renderer_errors"))
    r = ctx.randr("p0a")
    if r:
        c.check("p0a-wlr-randr", r["rc"] == 0 and len(r["outputs"]) == 1,
                "wlr-randr rc=0, 1 output", "wlr-randr rc=%s outputs=%d"
                % (r["rc"], len(r["outputs"])))


def mode_P0_b(ctx):
    c = ctx.c
    r = ctx.randr("p0b")
    if not r:
        return
    names = sorted(r["by_name"])
    c.check("p0b-two-outputs", names == ["HEADLESS-1", "HEADLESS-2"],
            "HEADLESS-1+HEADLESS-2 listed", "outputs=%s (expected HEADLESS-1, HEADLESS-2)" % names)
    for name in ("HEADLESS-1", "HEADLESS-2"):
        o = r["by_name"].get(name)
        if o:
            c.check("p0b-enabled-%s" % name, o["enabled"] is True,
                    "Enabled=%s" % o.get("enabled_raw"), "Enabled=%s" % o.get("enabled_raw"))


def mode_P0_c(ctx):
    ev, c = ctx.ev, ctx.c
    if not ctx.have("grim"):
        c.skip("p0c-grim", "grim not installed on device")
        return
    p = ev.probe("p0c")
    c.check("p0c-grim-o-png", p.get("grim_o_png") == "yes",
            "grim -o produced a PNG", "grim -o did not produce a PNG (draft §5 P0-c degradation)")
    help_txt = ev._text("probe-grim-help.txt") or ""
    c.check("p0c-grim-o-flag", re.search(r"^\s*-o", help_txt, re.M) is not None,
            "grim --help lists -o", "grim --help has no -o flag (degrade to full-frame + bbox crop)")
    ctx.png("p0c-headless2")
    ctx.png("p0c-full")


def mode_P0_d(ctx):
    ev, c = ctx.ev, ctx.c
    r = ctx.randr("child-initial")
    if r:
        names = sorted(r["by_name"])
        c.check("p0d-child-outputs", names == ["WL-1", "WL-2"],
                "child lists WL-1+WL-2", "child outputs=%s (expected WL-1, WL-2)" % names)
    rp = ctx.randr("initial")
    if rp:
        c.check("p0d-parent-output", "HEADLESS-1" in rp["by_name"],
                "parent HEADLESS-1 listed", "parent outputs=%s" % sorted(rp["by_name"]))
    t = ev._text("toplevels-initial.txt")
    if not ctx.have("wlrctl"):
        c.skip("p0d-toplevels", "wlrctl not installed on device")
        return
    if t is None:
        c.add("p0d-toplevels", "FAIL", "missing toplevels-initial.txt")
        return
    n = len([l for l in t.splitlines() if "wlroots - WL-" in l])
    c.check("p0d-toplevels", n == 2, "%d toplevels 'wlroots - WL-*'" % n,
            "%d toplevels 'wlroots - WL-*' (expected 2); output=%r" % (n, t[:400]))


def mode_P0_f(ctx):
    ev, c = ctx.ev, ctx.c
    if not ctx.have("gdbus"):
        c.skip("p0f-gdbus", "gdbus not installed on device")
        return
    t = ev._text("probe-p0f.txt")
    if t is None:
        c.add("p0f-readout", "FAIL", "missing probe-p0f.txt")
        return
    kv = parse_kv(t)
    c.check("p0f-set-rc", kv.get("set_rc") == "0", "Properties.Set rc=0",
            "Properties.Set rc=%s; output=%r" % (kv.get("set_rc"), t[:400]))
    c.check("p0f-get-rc", kv.get("get_rc") == "0", "Properties.Get rc=0",
            "Properties.Get rc=%s" % kv.get("get_rc"))
    c.check("p0f-get-domains", "phoc-layout-transaction" in t,
            "LogDomains readback contains phoc-layout-transaction",
            "LogDomains readback missing phoc-layout-transaction")


def mode_P0_g(ctx):
    ev, c = ctx.ev, ctx.c
    p = ev.probe("p0g")
    if not p:
        c.add("p0g-readout", "FAIL", "missing probe-p0g.txt")
        return
    c.check("p0g-phoc-alive", p.get("phoc_alive") == "yes", "phoc alive",
            "phoc not alive")
    c.check("p0g-stall-alive", p.get("stall_alive") == "yes", "stall client alive",
            "stall client exited")
    log = ev._text("stall-p0g.log") or ""
    nconf = len(re.findall(r"^CONFIGURE ", log, re.M))
    nack = len(re.findall(r"^ACK ", log, re.M))
    c.check("p0g-configure", nconf >= 1, "CONFIGURE x%d" % nconf,
            "no CONFIGURE in stall log (layer surface never configured)")
    c.check("p0g-ack", nack >= 1, "ACK x%d" % nack, "no ACK in stall log (ack-delay 0)")


# --------------------------------------------------------------------------- #
# S1 static multi-output
# --------------------------------------------------------------------------- #
def mode_S1(ctx):
    ev, c = ctx.ev, ctx.c
    try:
        n_out = int(ev.env.get("outputs", "2"))
    except ValueError:
        n_out = 2
    r = ctx.randr("s1-initial")
    if r:
        names = sorted(r["by_name"])
        want = ["HEADLESS-%d" % i for i in range(1, n_out + 1)]
        c.check("s1-outputs", names == want, "outputs=%s" % names,
                "outputs=%s (expected %s)" % (names, want))
        for name in want:
            o = r["by_name"].get(name)
            if o:
                c.check("s1-enabled-%s" % name, o["enabled"] is True,
                        "Enabled=%s" % o.get("enabled_raw"),
                        "Enabled=%s" % o.get("enabled_raw"))
    cnt = ctx.assert_clean_log("a")
    if cnt is not None:
        added = cnt["outputs_added"]
        c.check("s1-output-create-path", len(added) == n_out,
                "Output '...' added x%d" % len(added),
                "Output '...' added x%d (expected %d): %s" % (len(added), n_out, added))
    for i in range(1, n_out + 1):
        ctx.png("s1-initial-headless%d" % i)
    if n_out >= 2:
        ctx.png("s1-initial-full")
    ra = ctx.randr("s1-after-kill")
    if ra:
        c.check("s1-socket-down-after-kill", ra["rc"] not in (None, 0),
                "wlr-randr fails after kill (rc=%s)" % ra["rc"],
                "wlr-randr still rc=0 after nested phoc was killed")


# --------------------------------------------------------------------------- #
# S2 per-output transform / position / screenshots
# --------------------------------------------------------------------------- #
def _transform_of(r, name):
    o = r["by_name"].get(name) if r else None
    return o["transform"] if o else None


def _position_of(r, name):
    o = r["by_name"].get(name) if r else None
    return o["position"] if o else None


def mode_S2(ctx):
    c = ctx.c
    r_init = ctx.randr("s2-initial")
    if r_init:
        c.check("s2-initial-transforms", _transform_of(r_init, "HEADLESS-1") == "normal"
                and _transform_of(r_init, "HEADLESS-2") == "normal",
                "both outputs normal",
                "initial transforms=%s/%s" % (_transform_of(r_init, "HEADLESS-1"),
                                              _transform_of(r_init, "HEADLESS-2")))
    r1 = ctx.randr("s2-after-rot1")
    if r1:
        c.check("s2-rot1-headless1", _transform_of(r1, "HEADLESS-1") == "90"
                and _position_of(r1, "HEADLESS-1") == (0, 0),
                "HEADLESS-1 transform=90 pos=0,0",
                "HEADLESS-1 transform=%s pos=%s" % (_transform_of(r1, "HEADLESS-1"),
                                                    _position_of(r1, "HEADLESS-1")))
        c.check("s2-rot1-headless2-untouched", _transform_of(r1, "HEADLESS-2") == "normal",
                "HEADLESS-2 still normal",
                "HEADLESS-2 transform=%s (cross-output interference)"
                % _transform_of(r1, "HEADLESS-2"))
    r2 = ctx.randr("s2-after-rot2")
    if r2:
        c.check("s2-rot2-headless2", _transform_of(r2, "HEADLESS-2") == "270",
                "HEADLESS-2 transform=270", "HEADLESS-2 transform=%s"
                % _transform_of(r2, "HEADLESS-2"))
        c.check("s2-rot2-headless1-kept", _transform_of(r2, "HEADLESS-1") == "90",
                "HEADLESS-1 still 90", "HEADLESS-1 transform=%s"
                % _transform_of(r2, "HEADLESS-1"))
    rr = ctx.randr("s2-restored")
    if rr:
        c.check("s2-restored", _transform_of(rr, "HEADLESS-1") == "normal"
                and _transform_of(rr, "HEADLESS-2") == "normal",
                "both outputs normal again",
                "restored transforms=%s/%s" % (_transform_of(rr, "HEADLESS-1"),
                                               _transform_of(rr, "HEADLESS-2")))
    ctx.assert_clean_log("a")
    for base in ("s2-rot1", "s2-rot2", "s2-restore1", "s2-restore2"):
        blk = ctx.ev.log_block("a", base)
        if blk is None:
            c.add("s2-transaction-%s" % base, "FAIL", "no logsplit block %s in phoc-a.log" % base)
            continue
        cnt = count_log(blk)
        c.check("s2-transaction-%s" % base,
                cnt["transaction_starts"] >= 1 and cnt["transaction_finishes"] >= 1,
                "starts=%d finishes=%d finish_ms=%s"
                % (cnt["transaction_starts"], cnt["transaction_finishes"], cnt["finish_ms"]),
                "starts=%d finishes=%d (expected >=1/>=1)"
                % (cnt["transaction_starts"], cnt["transaction_finishes"]),
                starts=cnt["transaction_starts"], finishes=cnt["transaction_finishes"],
                finish_ms=cnt["finish_ms"])
        c.info("s2-per-output-transaction-%s" % base,
               "starts=%d finishes=%d (draft S2 expects exactly 1/1 per --transform)"
               % (cnt["transaction_starts"], cnt["transaction_finishes"]),
               starts=cnt["transaction_starts"], finishes=cnt["transaction_finishes"])
    for step in ("s2-initial-headless1", "s2-initial-headless2",
                 "s2-after-rot1-headless1", "s2-after-rot2-headless2",
                 "s2-restored-headless1"):
        st = ctx.png(step)
        if st:
            c.info("s2-png-dims-%s" % step, "%dx%d" % (st["width"], st["height"]),
                   width=st["width"], height=st["height"])


# --------------------------------------------------------------------------- #
# S3 transaction isolation (A timeout must not drag B)
# --------------------------------------------------------------------------- #
def mode_S3(ctx):
    c = ctx.c
    build = ctx.build
    cnt = ctx.assert_clean_log("a", allow_timeout=1, allow_assertion=0)
    if cnt is not None:
        c.check("s3-a-timeout-expected", cnt["timeout"] == 1,
                "Timeout(3000ms) x1 (expected: injected stalled configure)",
                "timeout x%d (expected exactly 1)" % cnt["timeout"])
    for step in ("s3-rot-a", "s3-rot-b"):
        t = ctx.ev._text("%s.txt" % step)
        kv = parse_kv(t) if t else {}
        c.check("s3-%s-rc" % step, kv.get("rc") == "0", "wlr-randr rc=0",
                "wlr-randr rc=%s" % kv.get("rc"))

    blk_a = ctx.ev.log_block("a", "s3-rot-a")
    blk_b = ctx.ev.log_block("a", "s3-rot-b")
    if blk_a is None or blk_b is None:
        c.add("s3-blocks", "FAIL", "missing logsplit block for s3-rot-a/s3-rot-b")
    else:
        ca = count_log(blk_a)
        cb = count_log(blk_b)
        c.check("s3-a-transaction-stuck", ca["transaction_starts"] >= 1 and ca["transaction_finishes"] == 0,
                "A: starts=%d finishes=0 (stalled by never-ack)"
                % ca["transaction_starts"],
                "A: starts=%d finishes=%d (expected starts>=1, finishes=0)"
                % (ca["transaction_starts"], ca["transaction_finishes"]))
        fast = [ms for ms in cb["finish_ms"] if ms < 500]
        if build == "main":
            # control: no 0001 => single global transaction => B must be dragged
            c.check("s3-b-stalled-control", not fast,
                    "main control: B not finished quickly (finish_ms=%s)" % cb["finish_ms"],
                    "main control did NOT reproduce the global-transaction stall "
                    "(finish_ms=%s)" % cb["finish_ms"],
                    finish_ms=cb["finish_ms"])
            c.info("s3-control-note", "build=main: expected regression = B dragged by A")
        else:
            c.check("s3-b-transaction-fast", bool(fast) and max(fast) < 500,
                    "B finished in %s ms (<500)" % cb["finish_ms"],
                    "B transaction finish_ms=%s (expected >=1 finish <500 ms)"
                    % cb["finish_ms"],
                    finish_ms=cb["finish_ms"])
    ra = ctx.randr("s3-after")
    if ra:
        c.check("s3-b-transform-applied", _transform_of(ra, "HEADLESS-2") == "90",
                "HEADLESS-2 transform=90", "HEADLESS-2 transform=%s"
                % _transform_of(ra, "HEADLESS-2"))
    for step in ("s3-t1-headless2", "s3-t2-headless2", "s3-t3-headless2"):
        ctx.png(step)


# --------------------------------------------------------------------------- #
# S3b late ack / generation (R3 + 0002b)
# --------------------------------------------------------------------------- #
def mode_S3b(ctx):
    c = ctx.c
    build = ctx.build
    text = ctx.ev.log("a") or ""
    cnt = count_log(text)
    c.check("s3b-critical", cnt["critical"] == 0, "critical=0",
            "critical=%d %s" % (cnt["critical"], cnt["samples"]["critical"]))
    c.check("s3b-uaf", cnt["uaf"] == 0, "uaf=0", "uaf=%d" % cnt["uaf"])
    c.check("s3b-timeout", cnt["timeout"] == 2, "timeout x2 (two delayed-ack rotations)",
            "timeout x%d (expected 2) %s" % (cnt["timeout"], cnt["samples"]["timeout"]))
    if build == "0001":
        c.check("s3b-assertion-control", cnt["assertion"] >= 1,
                "assertion x%d (expected for 0001: stale ack hits pending_layer_configures==0)"
                % cnt["assertion"],
                "assertion=%d (0001 control expected >=1)" % cnt["assertion"],
                samples=cnt["samples"]["assertion"])
        c.info("s3b-control-note", "build=0001: >=1 assertion is the expected R3 reproduction")
    else:
        c.check("s3b-assertion-clean", cnt["assertion"] == 0,
                "assertion=0 (0002b generation drops the stale ack)",
                "assertion=%d (0002b expected 0) %s"
                % (cnt["assertion"], cnt["samples"]["assertion"]),
                samples=cnt["samples"]["assertion"])
    for base in ("s3b-rot1", "s3b-rot2"):
        blk = ctx.ev.log_block("a", base)
        if blk is None:
            c.add("s3b-block-%s" % base, "FAIL", "missing logsplit block %s" % base)
            continue
        cb = count_log(blk)
        c.check("s3b-block-%s" % base, cb["transaction_starts"] >= 1 and cb["transaction_finishes"] == 0,
                "starts=%d finishes=0" % cb["transaction_starts"],
                "starts=%d finishes=%d (expected starts>=1, finishes=0)"
                % (cb["transaction_starts"], cb["transaction_finishes"]))
    ra = ctx.randr("s3b-after")
    if ra:
        c.check("s3b-transform-applied", _transform_of(ra, "HEADLESS-1") == "270",
                "HEADLESS-1 transform=270", "HEADLESS-1 transform=%s"
                % _transform_of(ra, "HEADLESS-1"))


# --------------------------------------------------------------------------- #
# S4 --off/--on (F3: disable is not destroy)
# --------------------------------------------------------------------------- #
def mode_S4(ctx):
    c = ctx.c
    r_off = ctx.randr("s4-after-off")
    if r_off:
        o2 = r_off["by_name"].get("HEADLESS-2")
        c.check("s4-off-keeps-output", o2 is not None,
                "HEADLESS-2 still listed after --off (F3: no destroy)",
                "HEADLESS-2 disappeared after --off (destroyed? unexpected)")
        if o2 is not None:
            c.check("s4-off-disabled", o2["enabled"] is False,
                    "HEADLESS-2 Enabled=%s" % o2.get("enabled_raw"),
                    "HEADLESS-2 Enabled=%s (expected disabled)"
                    % o2.get("enabled_raw"))
        o1 = r_off["by_name"].get("HEADLESS-1")
        c.check("s4-off-other-enabled", o1 is not None and o1["enabled"] is True,
                "HEADLESS-1 Enabled=%s" % (o1.get("enabled_raw") if o1 else None),
                "HEADLESS-1 not enabled while HEADLESS-2 is disabled")
    r_off_rot = ctx.randr("s4-after-off-rot")
    if r_off_rot:
        c.check("s4-off-rot-other", _transform_of(r_off_rot, "HEADLESS-1") == "90",
                "HEADLESS-1 transform=90 while HEADLESS-2 disabled",
                "HEADLESS-1 transform=%s" % _transform_of(r_off_rot, "HEADLESS-1"))
        o2 = r_off_rot["by_name"].get("HEADLESS-2")
        c.check("s4-off-still-disabled", o2 is not None and o2["enabled"] is False,
                "HEADLESS-2 still listed+disabled",
                "HEADLESS-2=%s" % (o2,))
    r_on = ctx.randr("s4-after-on")
    if r_on:
        o2 = r_on["by_name"].get("HEADLESS-2")
        c.check("s4-on-reenabled", o2 is not None and o2["enabled"] is True,
                "HEADLESS-2 Enabled=%s after --on" % (o2.get("enabled_raw") if o2 else None),
                "HEADLESS-2 not re-enabled: %s" % (o2,))
    r_on_rot = ctx.randr("s4-after-on-rot")
    if r_on_rot:
        c.check("s4-on-rotatable", _transform_of(r_on_rot, "HEADLESS-2") == "270",
                "HEADLESS-2 transform=270 after --on",
                "HEADLESS-2 transform=%s" % _transform_of(r_on_rot, "HEADLESS-2"))
    r_rest = ctx.randr("s4-restored")
    if r_rest:
        c.check("s4-restored", _transform_of(r_rest, "HEADLESS-1") == "normal"
                and _transform_of(r_rest, "HEADLESS-2") == "normal",
                "both normal", "restored transforms=%s/%s"
                % (_transform_of(r_rest, "HEADLESS-1"), _transform_of(r_rest, "HEADLESS-2")))
    cnt = ctx.assert_clean_log("a")
    if cnt is not None:
        c.check("s4-no-readd", len(cnt["outputs_added"]) == 2,
                "Output added x2 (no re-add => --off/--on does not destroy/recreate)",
                "Output added x%d (expected 2; a re-add means destroy+create): %s"
                % (len(cnt["outputs_added"]), cnt["outputs_added"]))
    ctx.png("s4-after-off-headless1")
    ctx.png("s4-after-on-headless2")
    ctx.png("s4-after-on-rot-headless2")


# --------------------------------------------------------------------------- #
# S5 real output destroy (nested wayland close, R2/R6)
# --------------------------------------------------------------------------- #
def mode_S5(ctx):
    c = ctx.c
    r0 = ctx.randr("child-initial")
    if r0:
        names = sorted(r0["by_name"])
        c.check("s5-child-initial", names == ["WL-1", "WL-2"],
                "child outputs WL-1+WL-2", "child outputs=%s" % names)
    r1 = ctx.randr("child-after-close-wl2")
    if r1:
        c.check("s5-wl2-gone", "WL-2" not in r1["by_name"],
                "WL-2 gone from child output list (output destroyed)",
                "WL-2 still listed after toplevel close (outputs=%s)" % sorted(r1["by_name"]))
        c.check("s5-wl1-kept", "WL-1" in r1["by_name"] and r1["by_name"]["WL-1"]["enabled"] is True,
                "WL-1 present+enabled", "WL-1=%s" % (r1["by_name"].get("WL-1"),))
    r2 = ctx.randr("child-after-rot-wl1")
    if r2:
        c.check("s5-wl1-rotatable", _transform_of(r2, "WL-1") == "90",
                "WL-1 transform=90 after WL-2 destroy",
                "WL-1 transform=%s" % _transform_of(r2, "WL-1"))
    t = ctx.ev._text("toplevels-after-close-wl2.txt")
    if not ctx.have("wlrctl"):
        c.skip("s5-one-toplevel-left", "wlrctl not installed on device")
    elif t is None:
        c.add("s5-one-toplevel-left", "FAIL", "missing toplevels-after-close-wl2.txt")
    else:
        n = len([l for l in t.splitlines() if "wlroots - WL-" in l])
        c.check("s5-one-toplevel-left", n == 1, "1 toplevel left", "%d toplevels left: %r" % (n, t[:300]))
    cnt = ctx.assert_clean_log("c", prefix="s5-close-wl1-start")
    if cnt is not None:
        c.check("s5-no-assertion-on-destroy", cnt["assertion"] == 0,
                "assertion=0 up to WL-2 destroy (R2 not triggered)",
                "assertion=%d up to WL-2 destroy: %s"
                % (cnt["assertion"], cnt["samples"]["assertion"]))
    tail = ctx.ev.log("c") or ""
    off = 0
    for e in ctx.ev.logsplit:
        if e["role"] == "c" and e["block"] == "s5-close-wl1-start":
            off = e["bytes"]
    tail_cnt = count_log((ctx.ev.log_bytes("c") or b"")[off:].decode("utf-8", "replace"))
    c.info("s5-0output-facts",
           "after closing the last child output: assertion=%d critical=%d timeout=%d (facts only, no expectation)"
           % (tail_cnt["assertion"], tail_cnt["critical"], tail_cnt["timeout"]),
           assertion=tail_cnt["assertion"], critical=tail_cnt["critical"],
           timeout=tail_cnt["timeout"])
    for step in ("s5-after-close-wl2-wl1", "s5-after-rot-wl1-wl1"):
        ctx.png(step)
    p = ctx.ev.probe("s5-alive-wl2gone")
    if p:
        c.check("s5-child-alive", p.get("child_alive") == "yes", "child phoc alive",
                "child phoc died on WL-2 destroy")
        c.check("s5-parent-alive", p.get("parent_alive") == "yes", "parent phoc alive",
                "parent phoc died")
    else:
        c.add("s5-alive-readout", "FAIL", "missing probe-s5-alive-wl2gone.txt")
    stall = ctx.ev._text("stall-s5-wl2.log") or ""
    c.info("s5-stall-wl2-log",
           "CLOSED x%d OUTPUT_REMOVED x%d"
           % (len(re.findall(r"^CLOSED ", stall, re.M)),
              len(re.findall(r"^OUTPUT_REMOVED ", stall, re.M))),
           closed=len(re.findall(r"^CLOSED ", stall, re.M)),
           output_removed=len(re.findall(r"^OUTPUT_REMOVED ", stall, re.M)))


# --------------------------------------------------------------------------- #
# S6 destroy/arrange race stress (N rounds)
# --------------------------------------------------------------------------- #
def mode_S6(ctx):
    ev, c = ctx.ev, ctx.c
    try:
        rounds = int(ev.env.get("rounds", "5"))
    except ValueError:
        rounds = 5
    total_assertion = 0
    for i in range(1, rounds + 1):
        role = "c%d" % i
        if ev.log(role) is None:
            c.add("s6-round%d-log" % i, "FAIL", "missing phoc-%s.log" % role)
            continue
        cnt = ctx.assert_clean_log(role)
        if cnt is not None:
            total_assertion += cnt["assertion"]
        r = ctx.randr("s6-r%d-after" % i)
        if r:
            names = sorted(r["by_name"])
            c.check("s6-round%d-wl2-gone" % i, "WL-2" not in names and "WL-1" in names,
                    "round %d: WL-2 gone, WL-1 kept" % i, "round %d: outputs=%s" % (i, names))
        close_txt = ev._text("s6-r%d-close.txt" % i)
        kv = parse_kv(close_txt) if close_txt else {}
        c.check("s6-round%d-close-rc" % i, kv.get("rc") == "0",
                "wlr-ftl-close rc=0", "wlr-ftl-close rc=%s" % kv.get("rc"))
        ctx.png("s6-r%d-after-wl1" % i)
    c.check("s6-assertion-total", total_assertion == 0,
            "0 assertions over %d rounds" % rounds,
            "%d assertions over %d rounds (R2 reproduced)" % (total_assertion, rounds),
            rounds=rounds, assertions=total_assertion)


# --------------------------------------------------------------------------- #
# S7 zero outputs (facts only, no regression expectation)
# --------------------------------------------------------------------------- #
def mode_S7(ctx):
    ev, c = ctx.ev, ctx.c
    for step in ("s7-initial", "s7-after-off1", "s7-after-off2",
                 "s7-after-on1", "s7-after-on2"):
        r = ctx.randr(step)
        if not r:
            continue
        enabled = [n for n, o in sorted(r["by_name"].items()) if o["enabled"]]
        c.info("s7-%s" % step, "outputs=%s enabled=%s" % (sorted(r["by_name"]), enabled),
               outputs=sorted(r["by_name"]), enabled=enabled)
    p0 = ev.probe("s7-zero")
    p1 = ev.probe("s7-after-on")
    c.info("s7-zero-output-facts",
           "phoc alive with 0 outputs: %s; alive after --on: %s"
           % (p0.get("phoc_alive"), p1.get("phoc_alive")),
           alive_zero=p0.get("phoc_alive"), alive_reon=p1.get("phoc_alive"))
    cnt = ctx.log_counts("a")
    if cnt:
        c.info("s7-log-facts",
               "assertion=%d critical=%d timeout=%d (facts only)"
               % (cnt["assertion"], cnt["critical"], cnt["timeout"]),
               assertion=cnt["assertion"], critical=cnt["critical"], timeout=cnt["timeout"])


MODE_FUNCS = {
    "P0-a": mode_P0_a, "P0-b": mode_P0_b, "P0-c": mode_P0_c, "P0-d": mode_P0_d,
    "P0-f": mode_P0_f, "P0-g": mode_P0_g,
    "S1": mode_S1, "S2": mode_S2, "S3": mode_S3, "S3b": mode_S3b,
    "S4": mode_S4, "S5": mode_S5, "S6": mode_S6, "S7": mode_S7,
}
MODES = sorted(MODE_FUNCS)


def run_checks(evidence_dir, mode, build="0002b", usr_phoc_sha=None):
    ev = Evidence(evidence_dir)
    if mode not in MODE_FUNCS:
        raise ValueError("unknown mode %r (known: %s)" % (mode, ", ".join(MODES)))
    ctx = Ctx(ev, mode, build, usr_phoc_sha)
    assert_common(ctx)
    MODE_FUNCS[mode](ctx)
    summary = {
        "mode": mode,
        "build": build,
        "evidence": ev.root,
        "env": ev.env,
        "result": ctx.c.result(),
        "counts": ctx.c.counts(),
        "checks": ctx.c.checks,
    }
    return summary


# --------------------------------------------------------------------------- #
# selftest: synthetic evidence, positive + negative mutations
# --------------------------------------------------------------------------- #
def _mkpng(path, w, h, rgb, filt=0):
    """minimal 8-bit RGB PNG writer (filter type applies to every row)."""
    raw = bytearray()
    prev = bytearray(w * 3)
    for _y in range(h):
        line = bytearray()
        for _x in range(w):
            line += bytes(rgb)
        raw.append(filt)
        if filt == 0:
            raw += line
        else:
            enc = bytearray(w * 3)
            for i in range(w * 3):
                left = line[i - 3] if i >= 3 else 0
                up = prev[i]
                upleft = prev[i - 3] if i >= 3 else 0
                if filt == 1:
                    pred = left
                elif filt == 2:
                    pred = up
                elif filt == 3:
                    pred = (left + up) >> 1
                else:
                    p = left + up - upleft
                    pa, pb, pc = abs(p - left), abs(p - up), abs(p - upleft)
                    pred = left if (pa <= pb and pa <= pc) else (up if pb <= pc else upleft)
                enc[i] = (line[i] - pred) & 0xFF
            raw += enc
        prev = line

    def chunk(ctype, data):
        return (struct.pack(">I", len(data)) + ctype + data
                + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF))

    png = PNG_SIG
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 6))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def _write(root, name, content):
    p = os.path.join(root, "out", name)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    mode = "wb" if isinstance(content, (bytes, bytearray)) else "w"
    with open(p, mode) as f:
        f.write(content)


def _mklog(parts):
    """parts: [(marker_name_or_None, text)] -> (bytes, [(name, offset)])."""
    buf = bytearray()
    splits = []
    for name, text in parts:
        if name:
            splits.append((name, len(buf)))
        buf += text.encode() if isinstance(text, str) else text
    return bytes(buf), splits


def _snap(root, tag, **over):
    kv = {
        "tag": tag, "epoch": "1766700000", "phoc_comm": "1" if tag.endswith("after-kill") else "2",
        "phosh_comm": "1", "nested_alive": "0" if tag.endswith("after-kill") else "2",
        "dmesg_gpu": "0", "core_files": "0", "journal_phoc_boot": "0",
        "usr_bin_phoc_sha": "0f2b6bd8" + "0" * 56, "opt_elden_phoc_059": "absent",
        "divert_count": "0",
    }
    kv.update({k: str(v) for k, v in over.items()})
    _write(root, "snap-%s.txt" % tag,
           "".join("%s=%s\n" % (k, v) for k, v in kv.items()))


def _randr_text(rc=0, outputs=None):
    lines = []
    for o in outputs or []:
        lines.append('%s "(headless)"' % o["name"])
        lines.append("  Physical size: 0x0 mm")
        lines.append("  Enabled: %s" % ("yes" if o.get("enabled", True) else "no"))
        lines.append("  Modes:")
        lines.append("    1280x720 px, 0.000000 Hz (preferred, current)")
        lines.append("  Position: %s" % o.get("pos", "0,0"))
        lines.append("  Transform: %s" % o.get("transform", "normal"))
        lines.append("  Scale: 1.000000")
        lines.append("  Adaptive Sync: disabled")
    lines.append("rc=%d" % rc)
    return "\n".join(lines) + "\n"


def _base_env(root, mode, **over):
    kv = {"mode": mode, "tag": mode, "base": "/tmp/phoc-838-mo", "run": "/tmp/phoc-838-mo/run/x",
          "uid": "1001", "phoc_bin": "/tmp/phoc-838-mo/phoc", "phoc_bin_sha": "d" * 64,
          "phoc_lib_present": "yes", "wlr_randr": "/usr/bin/wlr-randr", "grim": "/usr/bin/grim",
          "wlrctl": "/usr/bin/wlrctl", "gdbus": "/usr/bin/gdbus", "python3": "/usr/bin/python3",
          "phoc_layer_stall": "/tmp/phoc-838-mo/bin/phoc-layer-stall",
          "wlr_ftl_close": "/tmp/phoc-838-mo/bin/wlr-ftl-close", "outputs": "2",
          "parent_mode": "1904x1520", "renderer": "", "debug_domains": "phoc-layout-transaction",
          "rounds": "5"}
    kv.update({k: str(v) for k, v in over.items()})
    _write(root, "env.txt", "".join("%s=%s\n" % (k, v) for k, v in kv.items()))
    _write(root, "markers.txt", "1766700000 setup\n")


def synth_s1(root, mutate=None):
    mutate = mutate or (lambda *a: None)
    _base_env(root, "S1")
    _write(root, "phoc-a.log",
           "phoc: Output 'HEADLESS-1' added ('x'/'y'/'z')\n"
           "phoc: Output 'HEADLESS-2' added ('x'/'y'/'z')\n")
    for tag in ("s1-before-kill", "s1-after-kill"):
        _snap(root, tag)
    _write(root, "wlr-randr-s1-initial.txt", _randr_text(
        0, [{"name": "HEADLESS-1"}, {"name": "HEADLESS-2", "pos": "1280,0"}]))
    _write(root, "wlr-randr-s1-after-kill.txt", "wlr-randr: failed to connect\nrc=1\n")
    _mkpng(os.path.join(root, "out", "s1-initial-headless1.png"), 32, 18, (0x33, 0x66, 0xcc))
    _mkpng(os.path.join(root, "out", "s1-initial-headless2.png"), 32, 18, (0x33, 0x66, 0xcc))
    _mkpng(os.path.join(root, "out", "s1-initial-full.png"), 32, 18, (0x33, 0x66, 0xcc))
    mutate(root)


def synth_s3(root, finish_ms=220, mutate=None):
    _base_env(root, "S3")
    for tag in ("s3-before-kill", "s3-after-kill"):
        _snap(root, tag)
    _write(root, "wlr-randr-s3-initial.txt", _randr_text(0, [{"name": "HEADLESS-1"}, {"name": "HEADLESS-2", "pos": "1280,0"}]))
    _write(root, "wlr-randr-s3-after.txt", _randr_text(
        0, [{"name": "HEADLESS-1", "transform": "90"}, {"name": "HEADLESS-2", "transform": "90", "pos": "720,0"}]))
    _write(root, "s3-rot-a.txt", "rc=0\n")
    _write(root, "s3-rot-b.txt", "rc=0\n")
    for step in ("s3-t1-headless2", "s3-t2-headless2", "s3-t3-headless2"):
        _mkpng(os.path.join(root, "out", "%s.png" % step), 32, 18, (0xcc, 0xb3, 0x33))
    seg_a = "phoc-layout-transaction-DEBUG: Starting new layout transaction\n" \
            "phoc-layout-transaction-DEBUG: Layout transaction, adding 2th pending configure\n"
    seg_b = "phoc-layout-transaction-DEBUG: Starting new layout transaction\n" \
            "phoc-layout-transaction-DEBUG: Layout transaction finished after %dms\n" % finish_ms
    timeout = "phoc-layout-transaction-WARNING: Timeout (3000ms) expired with 1 configures pending\n"
    log, splits = _mklog([
        (None, "phoc: startup\n"),
        ("s3-rot-a-start", ""), (None, seg_a), ("s3-rot-a-end", ""),
        ("s3-rot-b-start", ""), (None, seg_b), ("s3-rot-b-end", ""),
        (None, timeout),
    ])
    _write(root, "phoc-a.log", log)
    _write(root, "logsplit.txt",
           "".join("block=%s role=a bytes=%d\n" % (n, b) for n, b in splits))
    if mutate:
        mutate(root)


def synth_s3b(root, assertions=0, mutate=None):
    _base_env(root, "S3b")
    for tag in ("s3b-before-kill", "s3b-after-kill"):
        _snap(root, tag)
    _write(root, "wlr-randr-s3b-initial.txt", _randr_text(0, [{"name": "HEADLESS-1"}, {"name": "HEADLESS-2", "pos": "1280,0"}]))
    _write(root, "wlr-randr-s3b-after.txt", _randr_text(0, [{"name": "HEADLESS-1", "transform": "270"}, {"name": "HEADLESS-2", "pos": "1280,0"}]))
    seg = "phoc-layout-transaction-DEBUG: Starting new layout transaction\n"
    to = "phoc-layout-transaction-WARNING: Timeout (3000ms) expired with 1 configures pending\n"
    asrt = "phoc-layout-transaction-CRITICAL **: phoc_layout_transaction_notify_layer_configured: assertion \'self->pending_layer_configures > 0\' failed\n"
    parts = [
        (None, "phoc: startup\n"),
        ("s3b-rot1-start", ""), (None, seg), ("s3b-rot1-end", ""),
        (None, to),
        ("s3b-rot2-start", ""), (None, seg), ("s3b-rot2-end", ""),
        (None, to),
        (None, asrt * assertions),
    ]
    log, splits = _mklog(parts)
    _write(root, "phoc-a.log", log)
    _write(root, "logsplit.txt",
           "".join("block=%s role=a bytes=%d\n" % (n, b) for n, b in splits))
    if mutate:
        mutate(root)


def synth_s5(root, mutate=None):
    _base_env(root, "S5")
    for tag in ("s5-mid", "s5-after-last-close", "s5-after-kill"):
        _snap(root, tag)
    _write(root, "wlr-randr-child-initial.txt", _randr_text(
        0, [{"name": "WL-1", "pos": "0,0"}, {"name": "WL-2", "pos": "320,0"}]))
    _write(root, "wlr-randr-initial.txt", _randr_text(0, [{"name": "HEADLESS-1"}]))
    _write(root, "wlr-randr-child-after-close-wl2.txt", _randr_text(0, [{"name": "WL-1"}]))
    _write(root, "wlr-randr-child-after-rot-wl1.txt", _randr_text(0, [{"name": "WL-1", "transform": "90"}]))
    _write(root, "wlr-randr-child-after-close-wl1.txt", "rc=0\n")
    _write(root, "toplevels-initial.txt", "wlroots - WL-1\nwlroots - WL-2\n")
    _write(root, "toplevels-after-close-wl2.txt", "wlroots - WL-1\n")
    _write(root, "probe-s5-close-wl2.txt", "RESULT matched=1 closed=1\nrc=0\n")
    _write(root, "probe-s5-alive-wl2gone.txt", "child_alive=yes\nparent_alive=yes\nstall_wl2_alive=no\n")
    _write(root, "stall-s5-wl2.log", "CONFIGURE serial=1 width=640 height=480 t=1.0\nCLOSED t=2.0\n"
                                     "OUTPUT_REMOVED global=7 name=WL-2 t=2.0\n")
    for step in ("s5-after-close-wl2-wl1", "s5-after-rot-wl1-wl1"):
        _mkpng(os.path.join(root, "out", "%s.png" % step), 32, 18, (0xff, 0x00, 0xff))
    log, splits = _mklog([
        (None, "phoc: startup\n"),
        ("child-initial", "phoc: Output 'WL-1' added\nphoc: Output 'WL-2' added\n"),
        ("s5-close-wl2-start", "phoc-layout-transaction-DEBUG: Starting new layout transaction\n"
                              "phoc-layout-transaction-DEBUG: Layout transaction finished after 5ms\n"),
        ("s5-rot-wl1-start", "phoc-layout-transaction-DEBUG: Starting new layout transaction\n"
                            "phoc-layout-transaction-DEBUG: Layout transaction finished after 7ms\n"),
        ("s5-rot-wl1-end", "phoc: after wl1 rotate\n"),
        ("s5-close-wl1-start", "phoc: closing last toplevel\n"),
        ("s5-close-wl1-end", "phoc: last output gone\n"),
    ])
    _write(root, "phoc-c.log", log)
    _write(root, "logsplit.txt",
           "".join("block=%s role=c bytes=%d\n" % (n, b) for n, b in splits))
    if mutate:
        mutate(root)


def selftest():
    fails = []
    ran = 0

    def expect(name, got_rc, want_rc):
        nonlocal ran
        ran += 1
        if got_rc != want_rc:
            fails.append("%s: rc=%d (want %d)" % (name, got_rc, want_rc))

    def rc_of(summary):
        return 1 if summary["result"] == "FAIL" else 0

    tmp = tempfile.mkdtemp(prefix="phoc-mo-selftest-")
    try:
        # 0. PNG decoder unit checks (all five filter types)
        for filt in (0, 1, 2, 3, 4):
            p = os.path.join(tmp, "f%d.png" % filt)
            _mkpng(p, 8, 4, (200, 100, 50), filt=filt)
            st = png_stats(p)
            expect("png-filter-%d" % filt, 0 if (st["width"] == 8 and st["height"] == 4 and st["mean"] > 100) else 1, 0)

        # 1. S1 positive
        d = os.path.join(tmp, "s1-pos")
        synth_s1(d)
        expect("S1 positive", rc_of(run_checks(d, "S1")), 0)

        # 2. S1 negative mutations (each must turn red)
        def mutate_log(line):
            def f(root):
                with open(os.path.join(root, "out", "phoc-a.log"), "a") as fh:
                    fh.write(line + "\n")
            return f

        for label, line in [
            ("critical", "phoc-CRITICAL **: something"),
            ("assertion", "phoc-layout-transaction-CRITICAL **: notify_layer_configured: assertion 'x > 0' failed"),
            ("timeout", "phoc-layout-transaction-WARNING: Timeout (3000ms) expired with 1 configures pending"),
            ("uaf", "phoc: use-after-free detected"),
        ]:
            d = os.path.join(tmp, "s1-neg-" + label)
            synth_s1(d, mutate_log(line))
            expect("S1 neg log %s" % label, rc_of(run_checks(d, "S1")), 1)

        def mutate_black(root):
            _mkpng(os.path.join(root, "out", "s1-initial-headless2.png"), 32, 18, (0, 0, 0))
        d = os.path.join(tmp, "s1-neg-black")
        synth_s1(d, mutate_black)
        expect("S1 neg black png", rc_of(run_checks(d, "S1")), 1)

        def mutate_disabled(root):
            _write(root, "wlr-randr-s1-initial.txt", _randr_text(
                0, [{"name": "HEADLESS-1"}, {"name": "HEADLESS-2", "enabled": False}]))
        d = os.path.join(tmp, "s1-neg-disabled")
        synth_s1(d, mutate_disabled)
        expect("S1 neg output disabled", rc_of(run_checks(d, "S1")), 1)

        def mutate_phosh(root):
            _snap(root, "s1-after-kill", phosh_comm=0)
        d = os.path.join(tmp, "s1-neg-phosh")
        synth_s1(d, mutate_phosh)
        expect("S1 neg phosh_comm=0", rc_of(run_checks(d, "S1")), 1)

        def mutate_nested_left(root):
            _snap(root, "s1-after-kill", phoc_comm=2, nested_alive=1)
        d = os.path.join(tmp, "s1-neg-nested-left")
        synth_s1(d, mutate_nested_left)
        expect("S1 neg nested left alive", rc_of(run_checks(d, "S1")), 1)

        def mutate_dmesg(root):
            _snap(root, "s1-after-kill", dmesg_gpu=3)
        d = os.path.join(tmp, "s1-neg-dmesg")
        synth_s1(d, mutate_dmesg)
        expect("S1 neg dmesg delta", rc_of(run_checks(d, "S1")), 1)

        def mutate_journal(root):
            _snap(root, "s1-after-kill", journal_phoc_boot=2)
        d = os.path.join(tmp, "s1-neg-journal")
        synth_s1(d, mutate_journal)
        expect("S1 neg live journal delta", rc_of(run_checks(d, "S1")), 1)

        def mutate_sha(root):
            _snap(root, "s1-after-kill", usr_bin_phoc_sha="ffff")
        d = os.path.join(tmp, "s1-neg-usrsha")
        synth_s1(d, mutate_sha)
        expect("S1 neg /usr/bin/phoc sha", rc_of(run_checks(d, "S1")), 1)

        # 3. S3 (isolation) positive + build-dependent controls
        d = os.path.join(tmp, "s3-pos")
        synth_s3(d, finish_ms=220)
        expect("S3 positive", rc_of(run_checks(d, "S3")), 0)
        d = os.path.join(tmp, "s3-neg-slow")
        synth_s3(d, finish_ms=2800)
        expect("S3 neg B dragged", rc_of(run_checks(d, "S3")), 1)
        d = os.path.join(tmp, "s3-main-control")
        synth_s3(d, finish_ms=2800)
        expect("S3 main control reproduces stall", rc_of(run_checks(d, "S3", build="main")), 0)
        d = os.path.join(tmp, "s3-main-neg")
        synth_s3(d, finish_ms=200)
        expect("S3 main control without stall must fail", rc_of(run_checks(d, "S3", build="main")), 1)

        # 4. S3b late ack: 0002b clean vs 0001 control
        d = os.path.join(tmp, "s3b-0002b-pos")
        synth_s3b(d, assertions=0)
        expect("S3b 0002b positive", rc_of(run_checks(d, "S3b", build="0002b")), 0)
        d = os.path.join(tmp, "s3b-0002b-neg")
        synth_s3b(d, assertions=1)
        expect("S3b 0002b with assertion must fail", rc_of(run_checks(d, "S3b", build="0002b")), 1)
        d = os.path.join(tmp, "s3b-0001-control")
        synth_s3b(d, assertions=1)
        expect("S3b 0001 control expects assertion", rc_of(run_checks(d, "S3b", build="0001")), 0)
        d = os.path.join(tmp, "s3b-0001-neg")
        synth_s3b(d, assertions=0)
        expect("S3b 0001 without assertion must fail", rc_of(run_checks(d, "S3b", build="0001")), 1)

        # 5. S5 (nested destroy path)
        d = os.path.join(tmp, "s5-pos")
        synth_s5(d)
        expect("S5 positive", rc_of(run_checks(d, "S5")), 0)

        def mutate_wl2_stays(root):
            _write(root, "wlr-randr-child-after-close-wl2.txt", _randr_text(
                0, [{"name": "WL-1", "pos": "0,0"}, {"name": "WL-2", "pos": "320,0"}]))
        d = os.path.join(tmp, "s5-neg-wl2-stays")
        synth_s5(d, mutate_wl2_stays)
        expect("S5 neg WL-2 not destroyed", rc_of(run_checks(d, "S5")), 1)

        def mutate_assert_before_close(root):
            segs = [
                (None, "phoc: startup\n"),
                ("child-initial", "phoc: Output 'WL-1' added\n"),
                ("s5-close-wl2-start", "phoc-CRITICAL **: phoc_layer_surface_send_configure: assertion 'output' failed\n"),
                ("s5-rot-wl1-start", "phoc-layout-transaction-DEBUG: Layout transaction finished after 7ms\n"),
                ("s5-rot-wl1-end", ""),
                ("s5-close-wl1-start", ""),
                ("s5-close-wl1-end", ""),
            ]
            newlog, newsplits = _mklog(segs)
            with open(os.path.join(root, "out", "phoc-c.log"), "wb") as fh:
                fh.write(newlog)
            with open(os.path.join(root, "out", "logsplit.txt"), "w") as fh:
                fh.write("".join("block=%s role=c bytes=%d\n" % (n, b) for n, b in newsplits))
        d = os.path.join(tmp, "s5-neg-assertion")
        synth_s5(d, mutate_assert_before_close)
        expect("S5 neg R2 assertion before close", rc_of(run_checks(d, "S5")), 1)

        # 6. error paths
        ran += 1
        try:
            run_checks(os.path.join(tmp, "does-not-exist"), "S1")
            fails.append("missing evidence dir should raise IOError")
        except IOError:
            pass

        ran += 1
        d = os.path.join(tmp, "s1-pos2")
        synth_s1(d)
        try:
            run_checks(d, "BOGUS")
            fails.append("unknown mode should raise ValueError")
        except ValueError:
            pass
    finally:
        import shutil
        shutil.rmtree(tmp, ignore_errors=True)

    if fails:
        print("assert-multioutput.py --selftest: FAIL (%d/%d)" % (len(fails), ran))
        for f in fails:
            print("  - " + f)
        return 1
    print("assert-multioutput.py --selftest: OK (%d cases)" % ran)
    return 0


# --------------------------------------------------------------------------- #
def main(argv=None):
    ap = argparse.ArgumentParser(description="assert phoc !838 multi-output fixture evidence")
    ap.add_argument("--evidence", help="evidence dir (contains out/ or is out/)")
    ap.add_argument("--mode", help="one of: " + ", ".join(MODES))
    ap.add_argument("--build", default="0002b", choices=["0002b", "0001", "main"])
    ap.add_argument("--usr-phoc-sha", default=None,
                    help="expected sha256 of /usr/bin/phoc (stock baseline readback)")
    ap.add_argument("-o", "--out", default=None, help="summary.json path (default <evidence>/summary.json)")
    ap.add_argument("--no-write", action="store_true", help="do not write summary.json")
    ap.add_argument("--selftest", action="store_true", help="offline synthetic evidence self-test")
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()
    if not args.evidence or not args.mode:
        ap.error("--evidence and --mode are required (or use --selftest)")
    try:
        summary = run_checks(args.evidence, args.mode, args.build, args.usr_phoc_sha)
    except (IOError, ValueError) as exc:
        print("assert-multioutput.py: %s" % exc, file=sys.stderr)
        return 2

    out_path = args.out
    if out_path is None and not args.no_write:
        out_path = os.path.join(os.path.abspath(args.evidence), "summary.json")
    if out_path and not args.no_write:
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        with open(out_path, "w") as f:
            json.dump(summary, f, indent=2, sort_keys=False)
            f.write("\n")

    counts = summary["counts"]
    print("%s mode=%s build=%s PASS=%d FAIL=%d SKIP=%d INFO=%d"
          % (summary["result"], args.mode, args.build,
             counts["PASS"], counts["FAIL"], counts["SKIP"], counts["INFO"]))
    for chk in summary["checks"]:
        if chk["status"] in ("FAIL",):
            print("  FAIL %-34s %s" % (chk["id"], chk["detail"]))
        elif chk["status"] == "SKIP":
            print("  SKIP %-34s %s" % (chk["id"], chk["detail"]))
    if out_path and not args.no_write:
        print("summary: %s" % out_path)
    return 0 if summary["result"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
