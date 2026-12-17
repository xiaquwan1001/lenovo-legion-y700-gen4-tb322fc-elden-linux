#!/usr/bin/env python3
"""host-u345-classify.py — host-side classifier for the r96 U3/U4/U5 surfaces.

Reads device-captured text (never touches a device) and emits a single-variable
verdict row for one of the three surfaces:

  u3-environ FILE            /proc/<pid>/environ (NUL-separated KEY=VALUE)
  u4-kernel MODULES KALLSYMS [SYSMODULE_LIST]
                             /proc/modules + /proc/kallsyms (+ optional `ls /sys/module` output)
  u5-mountstats FILE         /proc/<pid>/mountstats

Verdicts: HIT (brand/root token found) / CLEAN (parsed, no token) / RED (bad input).
Bad input is always RED with exit code 2 so a broken sample can never pass as CLEAN.

Usage:
  host-u345-classify.py u3-environ FILE [--out TSV]
  host-u345-classify.py u4-kernel MODULES KALLSYMS [SYSMODULE_LIST] [--out TSV]
  host-u345-classify.py u5-mountstats FILE [--out TSV]
  host-u345-classify.py --self-test
Exit: 0 = CLEAN/HIT (valid sample) or all self-tests pass; 2 = RED / self-test failure.
"""
import os
import re
import sys
import tempfile

# Brand/root tokens for the r96 U3/U4/U5 surfaces. `rust` is NOT here on purpose:
# a bare grep for rust matches trust/trusted (r108 U4 pitfall: 1804 raw vs 1767 after
# removing trust; 1715 of those are kernel rust_binder/rust_helper).
TOKEN_RE = re.compile(
    r"(?i)(droidloom|elden|kernelsu|sukisu|apatch|magisk|zygisk|shamiko|riru|lsposed|frida|xposed)"
)
ENV_EXTRA_RE = re.compile(r"(?i)(LD_PRELOAD|DROIDLOOM_CELL)")


def red(msg):
    print("RED " + msg)
    return 2


def read_text(path):
    with open(path, "rb") as fh:
        data = fh.read()
    return data.decode("utf-8", "replace")


def write_out(rows, out_path):
    if not out_path:
        return
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write("surface\tfield\tvalue\n")
        for surface, field, value in rows:
            fh.write("%s\t%s\t%s\n" % (surface, field, value))


def classify_u3_environ(path):
    """U3: /proc/<pid>/environ is NUL-separated KEY=VALUE entries."""
    if not os.path.isfile(path):
        return None, "missing file: %s" % path
    raw = open(path, "rb").read()
    if len(raw) == 0:
        return None, "empty environ file"
    entries = [e for e in raw.decode("utf-8", "replace").split("\0") if e != ""]
    if not entries:
        return None, "no NUL-separated entries"
    kv = [e for e in entries if "=" in e]
    if not kv:
        return None, "no KEY=VALUE entries (not an environ sample)"
    if len(kv) * 2 < len(entries):
        return None, "malformed environ: %d/%d entries lack '='" % (len(entries) - len(kv), len(entries))
    token_hits = []
    ld_preload = []
    cell_env = []
    for e in kv:
        if TOKEN_RE.search(e):
            token_hits.append(e)
        if e.startswith("LD_PRELOAD="):
            ld_preload.append(e.split("=", 1)[1])
        if ENV_EXTRA_RE.search(e.split("=", 1)[0]):
            cell_env.append(e.split("=", 1)[0])
    verdict = "HIT" if (token_hits or cell_env) else "CLEAN"
    rows = [
        ("u3-environ", "entries", len(kv)),
        ("u3-environ", "token_hit_entries", len(token_hits)),
        ("u3-environ", "ld_preload_values", len(ld_preload)),
        ("u3-environ", "cell_env_keys", ",".join(sorted(set(cell_env))) or "-"),
        ("u3-environ", "verdict", verdict),
    ]
    if token_hits:
        rows.append(("u3-environ", "token_hit_sample", ";".join(token_hits[:5])))
    return rows, None


def classify_u4_kernel(modules_path, kallsyms_path, sysmodule_path=None):
    """U4: /proc/modules + /proc/kallsyms (+ optional `ls /sys/module`)."""
    if not os.path.isfile(modules_path):
        return None, "missing modules file: %s" % modules_path
    if not os.path.isfile(kallsyms_path):
        return None, "missing kallsyms file: %s" % kallsyms_path
    mod_lines = [l for l in read_text(modules_path).splitlines() if l.strip() != ""]
    if not mod_lines:
        return None, "empty /proc/modules"
    mod_bad = 0
    mod_addr_zero = 0
    mod_hits = []
    for line in mod_lines:
        f = line.split()
        if len(f) < 6:
            mod_bad += 1
            continue
        if f[5] in ("0x0", "0x0000000000000000"):
            mod_addr_zero += 1
        if TOKEN_RE.search(line):
            mod_hits.append(f[0])
    if mod_bad * 2 >= len(mod_lines):
        return None, "malformed /proc/modules: %d/%d lines lack 6 fields" % (mod_bad, len(mod_lines))

    kall_lines = [l for l in read_text(kallsyms_path).splitlines() if l.strip() != ""]
    if not kall_lines:
        return None, "empty /proc/kallsyms"
    kall_bad = 0
    kall_addr_zero = 0
    kall_hits = []
    for line in kall_lines:
        f = line.split(None, 2)
        if len(f) < 3:
            kall_bad += 1
            continue
        if f[0] in ("0x0", "0000000000000000"):
            kall_addr_zero += 1
        if TOKEN_RE.search(f[2]):
            kall_hits.append(f[2])
    if kall_bad * 2 >= len(kall_lines):
        return None, "malformed /proc/kallsyms: %d/%d lines lack 3 fields" % (kall_bad, len(kall_lines))

    sys_names = []
    sys_hits = []
    if sysmodule_path:
        if not os.path.isfile(sysmodule_path):
            return None, "missing sysmodule list: %s" % sysmodule_path
        sys_names = [l.strip() for l in read_text(sysmodule_path).splitlines() if l.strip() != ""]
        sys_hits = [n for n in sys_names if TOKEN_RE.search(n)]

    hits = len(mod_hits) + len(kall_hits) + len(sys_hits)
    verdict = "HIT" if hits else "CLEAN"
    rows = [
        ("u4-kernel", "modules_lines", len(mod_lines)),
        ("u4-kernel", "modules_addr_zero", mod_addr_zero),
        ("u4-kernel", "modules_token_hits", len(mod_hits)),
        ("u4-kernel", "kallsyms_lines", len(kall_lines)),
        ("u4-kernel", "kallsyms_token_hits", len(kall_hits)),
        ("u4-kernel", "kallsyms_addr_zero", kall_addr_zero),
        ("u4-kernel", "sysmodule_entries", len(sys_names) if sysmodule_path else "not-sampled"),
        ("u4-kernel", "sysmodule_token_hits", len(sys_hits) if sysmodule_path else "not-sampled"),
        ("u4-kernel", "verdict", verdict),
    ]
    sample = mod_hits[:3] + kall_hits[:3] + sys_hits[:3]
    if sample:
        rows.append(("u4-kernel", "token_hit_sample", ";".join(sample)))
    return rows, None


MOUNTSTATS_DEV_RE = re.compile(r"^device\s+(\S+)\s+mounted on\s+(\S+)\s+with fstype\s+(\S+)")


def classify_u5_mountstats(path):
    """U5: /proc/<pid>/mountstats (one `device ... mounted on ...` header per mount)."""
    if not os.path.isfile(path):
        return None, "missing file: %s" % path
    lines = read_text(path).splitlines()
    if not lines or all(l.strip() == "" for l in lines):
        return None, "empty mountstats file"
    devices = []
    hits = []
    for line in lines:
        m = MOUNTSTATS_DEV_RE.match(line)
        if not m:
            continue
        dev, mnt, fstype = m.group(1), m.group(2), m.group(3)
        devices.append((dev, mnt, fstype))
        if TOKEN_RE.search(line):
            hits.append("%s|%s|%s" % (dev, mnt, fstype))
    if not devices:
        return None, "no `device ... mounted on ...` header lines (not a mountstats sample)"
    verdict = "HIT" if hits else "CLEAN"
    rows = [
        ("u5-mountstats", "device_headers", len(devices)),
        ("u5-mountstats", "token_hits", len(hits)),
        ("u5-mountstats", "verdict", verdict),
    ]
    if hits:
        rows.append(("u5-mountstats", "token_hit_sample", ";".join(hits[:5])))
    return rows, None


def run_mode(argv):
    out_path = None
    args = []
    i = 0
    while i < len(argv):
        if argv[i] == "--out":
            if i + 1 >= len(argv):
                return red("--out needs FILE")
            out_path = argv[i + 1]
            i += 2
            continue
        args.append(argv[i])
        i += 1
    if not args:
        return red("missing mode (u3-environ|u4-kernel|u5-mountstats|--self-test)")
    mode = args[0]
    if mode == "u3-environ":
        if len(args) != 2:
            return red("u3-environ needs exactly one FILE")
        rows, err = classify_u3_environ(args[1])
    elif mode == "u4-kernel":
        if len(args) not in (3, 4):
            return red("u4-kernel needs MODULES KALLSYMS [SYSMODULE_LIST]")
        rows, err = classify_u4_kernel(args[1], args[2], args[3] if len(args) == 4 else None)
    elif mode == "u5-mountstats":
        if len(args) != 2:
            return red("u5-mountstats needs exactly one FILE")
        rows, err = classify_u5_mountstats(args[1])
    else:
        return red("unknown mode: %s" % mode)
    if err:
        return red(err)
    for surface, field, value in rows:
        print("%s\t%s=%s" % (surface, field, value))
    write_out(rows, out_path)
    return 0


# ---------------------------------------------------------------------------
# self-test: positive fixtures pass, bad values must be RED (exit 2)
# ---------------------------------------------------------------------------
def fields(rows):
    return {r[1]: r[2] for r in rows}


def self_test():
    tmp = tempfile.mkdtemp(prefix="u345-selftest-")
    checks = []

    def check(name, cond):
        checks.append((name, bool(cond)))
        print(("PASS " if cond else "FAIL ") + name)

    def p(name, content_bytes):
        path = os.path.join(tmp, name)
        with open(path, "wb") as fh:
            fh.write(content_bytes)
        return path

    # --- U3 ---
    good_env = p("env-clean", b"PATH=/system/bin\0HOME=/\0ANDROID_DATA=/data\0")
    rows, err = classify_u3_environ(good_env)
    check("u3 clean environ -> CLEAN", err is None and fields(rows)["verdict"] == "CLEAN")
    hit_env = p("env-hit", b"PATH=/system/bin\0DROIDLOOM_CELL=1\0LD_PRELOAD=/system/lib64/bootstrap/x.so\0")
    rows, err = classify_u3_environ(hit_env)
    check("u3 droidloom token -> HIT", err is None and fields(rows)["verdict"] == "HIT")
    hit_env2 = p("env-hit2", b"PATH=/system/bin\0SU_PATH=/system/xbin/su\0")
    rows, err = classify_u3_environ(hit_env2)
    check("u3 no brand token -> CLEAN", err is None and fields(rows)["verdict"] == "CLEAN")
    bad_env_empty = p("env-empty", b"")
    _, err = classify_u3_environ(bad_env_empty)
    check("u3 empty environ must be RED", err is not None)
    bad_env_noeq = p("env-noeq", b"garbage-without-equals\0more-garbage\0")
    _, err = classify_u3_environ(bad_env_noeq)
    check("u3 no KEY=VALUE must be RED", err is not None)
    _, err = classify_u3_environ(os.path.join(tmp, "does-not-exist"))
    check("u3 missing file must be RED", err is not None)
    bad_env_half = p("env-half", b"A=1\0junk\0junk2\0")
    _, err = classify_u3_environ(bad_env_half)
    check("u3 majority non-KV must be RED", err is not None)

    # --- U4 ---
    good_mod = p("mod-clean", b"binder_linux 123456 0 - Live 0x0000000000000000\nrust_binder 5 1 - Live 0x0000000000000000\n")
    good_kall = p("kall-clean", b"0000000000000000 T _text\n0000000000000000 t rust_helper_atomic_read\n")
    good_sys = p("sysmod-clean", b"kernel\nbinder_linux\n")
    rows, err = classify_u4_kernel(good_mod, good_kall, good_sys)
    d = fields(rows) if rows else {}
    check("u4 clean modules/kallsyms/sysmodule -> CLEAN",
          err is None and d["verdict"] == "CLEAN" and d["modules_addr_zero"] == 2 and d["kallsyms_addr_zero"] == 2)
    rows, err = classify_u4_kernel(good_mod, good_kall)
    check("u4 without sysmodule list still CLEAN",
          err is None and fields(rows)["sysmodule_entries"] == "not-sampled")
    hit_mod = p("mod-hit", b"kernelsu 123456 0 - Live 0x0\n")
    rows, err = classify_u4_kernel(hit_mod, good_kall)
    check("u4 kernelsu module -> HIT", err is None and fields(rows)["verdict"] == "HIT")
    hit_kall = p("kall-hit", b"0000000000000000 T sukisu_commit_creds\n")
    rows, err = classify_u4_kernel(good_mod, hit_kall)
    check("u4 sukisu kallsyms symbol -> HIT", err is None and fields(rows)["verdict"] == "HIT")
    hit_sys = p("sysmod-hit", b"kernel\ndroidloom_selinux\n")
    rows, err = classify_u4_kernel(good_mod, good_kall, hit_sys)
    check("u4 droidloom sysmodule -> HIT", err is None and fields(rows)["verdict"] == "HIT")
    empty_mod = p("mod-empty", b"")
    _, err = classify_u4_kernel(empty_mod, good_kall)
    check("u4 empty modules must be RED", err is not None)
    bad_mod = p("mod-bad", b"only two fields\nanother two fields\n")
    _, err = classify_u4_kernel(bad_mod, good_kall)
    check("u4 malformed modules must be RED", err is not None)
    empty_kall = p("kall-empty", b"")
    _, err = classify_u4_kernel(good_mod, empty_kall)
    check("u4 empty kallsyms must be RED", err is not None)
    bad_kall = p("kall-bad", b"garbage\nmoregarbage\n")
    _, err = classify_u4_kernel(good_mod, bad_kall)
    check("u4 malformed kallsyms must be RED", err is not None)
    _, err = classify_u4_kernel(good_mod, good_kall, os.path.join(tmp, "nope"))
    check("u4 missing sysmodule list must be RED", err is not None)

    # --- U5 ---
    good_ms = p("mountstats-clean",
                b"device /dev/block/dm-1 mounted on / with fstype ext4 statvers=1.1\n"
                b"  opts: rw,seclabel\n"
                b"device /dev/block/dm-2 mounted on /data with fstype f2fs statvers=1.1\n")
    rows, err = classify_u5_mountstats(good_ms)
    check("u5 clean mountstats -> CLEAN",
          err is None and fields(rows)["verdict"] == "CLEAN" and fields(rows)["device_headers"] == 2)
    hit_ms = p("mountstats-hit",
               b"device /dev/block/dm-1 mounted on / with fstype ext4 statvers=1.1\n"
               b"device droidloom_cell mounted on /system/xbin with fstype tmpfs statvers=1.1\n")
    rows, err = classify_u5_mountstats(hit_ms)
    check("u5 droidloom device -> HIT", err is None and fields(rows)["verdict"] == "HIT")
    empty_ms = p("mountstats-empty", b"")
    _, err = classify_u5_mountstats(empty_ms)
    check("u5 empty mountstats must be RED", err is not None)
    bad_ms = p("mountstats-bad", b"just some text\nno device header here\n")
    _, err = classify_u5_mountstats(bad_ms)
    check("u5 non-mountstats text must be RED", err is not None)
    _, err = classify_u5_mountstats(os.path.join(tmp, "nope"))
    check("u5 missing file must be RED", err is not None)

    failed = [n for n, ok in checks if not ok]
    print("SELFTEST result=%s total=%d pass=%d fail=%d" %
          ("PASS" if not failed else "FAIL", len(checks), len(checks) - len(failed), len(failed)))
    return 0 if not failed else 2


def main(argv):
    if len(argv) >= 1 and argv[0] == "--self-test":
        if len(argv) != 1:
            return red("--self-test takes no extra arguments")
        return self_test()
    return run_mode(argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
