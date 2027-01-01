#!/usr/bin/env python3
"""appsealing-static-evidence.py — host-only, read-only static evidence for the
Limbus/AppSealing cell 20059 investigation (2026-12-28).

What it proves (all offline, no device, no network):
  1. APK input hashes vs the 2026-12-28 evidence manifest.
  2. `libcovault-appsec.so` inside split_config.arm64_v8a.apk: sha256/size,
     cross-version diff vs the 1.118.0 baseline copy, ELF sections.
  3. Binary anchors: unique `mov w2, #0x4e5b` (ErrCode 20059) instruction,
     plaintext detection strings (`Root_Detection`, rooting message,
     `hackingDetectedTimeFromLaunch`, `KERNEL_VER`) and their offsets.
  4. Plaintext-vs-runtime-decrypted split: which strings exist in plaintext
     and which known candidate keys/paths do not.
  5. Imported symbols (`getenv`, `environ`, `access`, ...) and, when
     aarch64-linux-gnu-objdump is available, the `getenv("PATH")` ->
     `access("<dir>/su")` check site.
  6. ZUXOS 12-25b ftrace early-window (app family) timeline: the +0.079..+0.081 s
     first batch (props -> emulator/VM sweep -> /proc/modules x9 -> root paths
     -> thread /proc/<tid>/status sweep) and how it compares with the cell
     `.hkr` `hackingDetectedTimeFromLaunch=81`.
  7. Coverage gaps: early-batch paths not checked by the 12-27 read-only probe
     (`device-droidloom-surface-probe.sh`).

Outputs (default `integrity/evidence/appsealing-static-20261228/`):
  summary.json, early-batch.tsv, unprobed-early-paths.tsv

Exit: 0 OK, 2 RED (missing/unreadable input or a required anchor assertion fails).
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from collections import Counter

LINE_RE = re.compile(
    r"^\s*(?P<task>.+?)-(?P<pid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+"
    r"(?P<ts>\d+\.\d+):\s+(?P<probe>rcap_\w+):\s*(?P<arg>.*)$"
)
PATH_RE = re.compile(r'path="([^"]*)"')
KEY_RE = re.compile(r'key="([^"]*)"')


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


def elf_sections(data):
    """Minimal ELF64 little-endian section table parser (enough for .text/.rodata/.dynstr)."""
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise ValueError("not an ELF64 little-endian object")
    e_shoff = struct.unpack_from("<Q", data, 0x28)[0]
    e_shentsize = struct.unpack_from("<H", data, 0x3A)[0]
    e_shnum = struct.unpack_from("<H", data, 0x3C)[0]
    e_shstrndx = struct.unpack_from("<H", data, 0x3E)[0]
    shstr = None
    raw = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        (sh_name, sh_type, sh_flags, sh_addr, sh_offset,
         sh_size, sh_link, sh_info, sh_addralign, sh_entsize) = struct.unpack_from(
            "<IIQQQQIIQQ", data, off)
        raw.append((sh_name, sh_offset, sh_size, sh_addr))
    if e_shstrndx < len(raw):
        _, so, ss, _ = raw[e_shstrndx]
        shstr = data[so:so + ss]
    out = {}
    for sh_name, sh_offset, sh_size, sh_addr in raw:
        if shstr is None:
            name = ""
        else:
            end = shstr.find(b"\0", sh_name)
            name = shstr[sh_name:end].decode("latin1") if end >= 0 else ""
        if name:
            out[name] = {"offset": sh_offset, "size": sh_size, "addr": sh_addr}
    return out


def extract_temp(split_apk, base_apk, workdir):
    """Read-only unpack of the two needed members into a fresh temp dir."""
    lib_rel = "lib/arm64-v8a/libcovault-appsec.so"
    with zipfile.ZipFile(split_apk) as z:
        lib_bytes = z.read(lib_rel)
    lib_path = os.path.join(workdir, "libcovault-appsec.so")
    with open(lib_path, "wb") as fh:
        fh.write(lib_bytes)
    dexes, assets = {}, {}
    with zipfile.ZipFile(base_apk) as z:
        for name in ("classes.dex", "classes2.dex"):
            dexes[name] = z.read(name)
        for name in z.namelist():
            if name.startswith("assets/AppSealing/") and not name.endswith("/"):
                assets[os.path.basename(name)] = z.read(name)
    return lib_path, lib_bytes, dexes, assets


def parse_probe_lists(probe_path):
    text = open(probe_path, encoding="utf-8").read()
    def grab(var):
        m = re.search(var + r'="([^"]+)"', text)
        return set(m.group(1).split()) if m else set()
    return grab("ROOT_PATHS"), grab("EMU_PATHS")


def parse_manifest_expected(manifest_path):
    expected = {}
    if not os.path.exists(manifest_path):
        return expected
    for line in open(manifest_path, encoding="utf-8", errors="replace"):
        m = re.match(r"\s*([0-9a-f]{64})\s+(\S+\.apk)", line)
        if m:
            expected[os.path.basename(m.group(2))] = m.group(1)
    return expected


def parse_hkr_cell(path):
    out = {}
    if not os.path.exists(path):
        return out
    text = open(path, encoding="utf-8", errors="replace").read()
    for part in re.split(r"\|?\*\|?", text):
        if "$%^" in part:
            k, v = part.split("$%^", 1)
            out[k.strip()] = v
    return out


def disasm_path_checks(lib_path):
    """Locate the getenv("PATH") -> access("%s/su") check site with objdump if present."""
    objdump = shutil.which("aarch64-linux-gnu-objdump") or shutil.which("objdump")
    if not objdump:
        return {"available": False, "reason": "no aarch64 objdump on host"}
    try:
        out = subprocess.run(
            [objdump, "-d", "--no-show-raw-insn", lib_path],
            check=True, capture_output=True, text=True, timeout=120).stdout
    except Exception as exc:  # pragma: no cover - tool failure path
        return {"available": False, "reason": str(exc)}
    lines = out.splitlines()
    getenv_plt = None
    for l in lines:
        m = re.match(r"([0-9a-f]+) <getenv@plt>:", l)
        if m:
            getenv_plt = int(m.group(1), 16)
            break
    result = {"available": True, "getenv_plt": hex(getenv_plt) if getenv_plt else None,
              "bl_getenv_calls": [], "PATH_const_sites": [], "su_fmt_const_sites": []}
    insns = []
    for l in lines:
        m = re.match(r"\s*([0-9a-f]+):\s+(.*)$", l)
        if m:
            insns.append((int(m.group(1), 16), m.group(2).strip()))
    for i, (addr, text) in enumerate(insns):
        if getenv_plt is not None:
            m = re.match(r"bl\s+([0-9a-f]+)", text)
            if m and int(m.group(1), 16) == getenv_plt:
                result["bl_getenv_calls"].append(hex(addr))
                # preceding 12 instructions: collect immediate bytes for PATH
                chars = []
                for _, tx in insns[max(0, i - 12):i]:
                    mm = re.search(r"mov\s+w[2-7],\s+#(0x[0-9a-f]+)", tx)
                    if mm:
                        v = int(mm.group(1), 16)
                        if 32 <= v < 127:
                            chars.append(chr(v))
                if "".join(chars) == "PATH":
                    result["PATH_const_sites"].append(hex(addr))
        # detect mov w2='%', w3='s', w4='/', w5='s', w6='u' (the "%s/su" format)
        window = " ".join(tx for _, tx in insns[i:i + 8])
        if all(p in window for p in ("#0x25", "#0x73", "#0x2f", "#0x75")):
            result["su_fmt_const_sites"].append(hex(addr))
    return result


def analyze_early_window(trace_path, summary_path, probe_path):
    summ = json.load(open(summary_path, encoding="utf-8"))
    t0 = float(summ["t0"])
    fam = {int(x) for x in summ.get("app_pids_inferred", [])}
    rows = []
    with open(trace_path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = LINE_RE.match(line.rstrip("\n"))
            if not m:
                continue
            pid = int(m.group("pid"))
            if pid not in fam:
                continue
            rel = float(m.group("ts")) - t0
            if rel < -0.005 or rel > 0.30:
                continue
            arg = m.group("arg")
            pm = PATH_RE.search(arg)
            km = KEY_RE.search(arg)
            rows.append({
                "rel": rel, "task": m.group("task").strip(), "pid": pid,
                "probe": m.group("probe"),
                "path": pm.group(1) if pm else "", "key": km.group(1) if km else "",
            })
    rows.sort(key=lambda r: r["rel"])
    root_probe, emu_probe = parse_probe_lists(probe_path)

    ROOT_RX = re.compile(
        r"(?:magisk|/su$|sugote|daemonsu|superuser|supersu|addonsu|suhide|"
        r"we-need-root|\.tmpsu|\.su\.d|/subin|\.subackup|libsupol|"
        r"init\.d/99SuperSUDaemon|suhide)", re.I)

    early = [r for r in rows if 0.0790 <= r["rel"] <= 0.0812 and
             r["probe"] in ("rcap_faccess", "rcap_openat2")]
    early_paths = {r["path"] for r in early if r["path"]}
    root_paths = sorted(p for p in early_paths if ROOT_RX.search(p))
    # emulator/other sweep: drop root paths and non-health dirs
    emu_paths = sorted(p for p in early_paths
                       if p not in root_paths and not p.startswith("/proc/")
                       and not p.startswith("/dev/__properties__")
                       and p not in ("//sys/module", "//system/priv-app"))
    props = [(r["rel"], r["key"]) for r in rows if r["probe"] == "rcap_pget" and r["key"]]
    first_props = [(round(t, 6), k) for t, k in props if t < 0.0812]
    modules_opens = [r for r in rows if r["probe"] == "rcap_openat2"
                     and r["path"] == "/proc/modules" and r["rel"] < 0.2]
    status_opens = [r for r in rows if r["probe"] == "rcap_openat2"
                    and re.match(r"^/proc/\d+/status$", r["path"]) and r["rel"] < 0.2]
    root_events = [r for r in early if r["path"] in root_paths]
    last_root = max((r["rel"] for r in root_events), default=None)
    last_status = max((r["rel"] for r in status_opens), default=None)
    probed_all = root_probe | emu_probe
    # paths the 12-27 probe never checked (either list)
    unprobed = sorted(p for p in early_paths if p not in probed_all)
    return {
        "source_trace": trace_path,
        "t0": t0,
        "app_family_pids": len(fam),
        "first_app_event_rel_s": round(min([r["rel"] for r in rows if r["rel"] >= 0]), 6),
        "early_batch_bounds_rel_s": [round(min(r["rel"] for r in early), 6),
                                     round(max(r["rel"] for r in early), 6)],
        "early_path_events": len(early),
        "early_unique_paths": len(early_paths),
        "props_read_in_batch": first_props,
        "modules_opens_in_batch": len(modules_opens),
        "modules_window_rel_s": [round(min(r["rel"] for r in modules_opens), 6),
                                 round(max(r["rel"] for r in modules_opens), 6)]
        if modules_opens else None,
        "root_paths_in_batch": root_paths,
        "root_path_faccess_last_rel_s": round(last_root, 6) if last_root else None,
        "thread_status_opens_in_batch": len(status_opens),
        "thread_status_last_rel_s": round(last_status, 6) if last_status else None,
        "emulator_other_paths_in_batch": emu_paths,
        "unprobed_early_paths": unprobed,
        "unprobed_early_paths_count": len(unprobed),
        "probe_checked_root_paths": len(root_probe),
        "probe_checked_emu_paths": len(emu_probe),
        "_rows": early,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--apk-dir", default="device/out/limbus-from-vivo-20261225/apk")
    ap.add_argument("--baseline-dir", default="device/out/limbus-howto-20261205")
    ap.add_argument("--trace", default="device/out/limbus-rootcap-20261225b/r3r4/11-trace-rcap-norm.txt")
    ap.add_argument("--zuxos-summary",
                    default="integrity/evidence/zuxos-risk-20261225/probe-20261225b/summary.json")
    ap.add_argument("--probe",
                    default="integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh")
    ap.add_argument("--manifest",
                    default="integrity/evidence/droidloom-limbus-run-20261228/manifest-20261228.txt")
    ap.add_argument("--hkr",
                    default="integrity/evidence/droidloom-limbus-run-20261228/com_ProjectMoon_LimbusCompany/2026-12-28AM031127.hkr")
    ap.add_argument("--out-dir", default="integrity/evidence/appsealing-static-20261228")
    args = ap.parse_args()

    repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    def R(p):
        return p if os.path.isabs(p) else os.path.join(repo, p)

    apk_dir = R(args.apk_dir)
    base_apk = os.path.join(apk_dir, "base.apk")
    split_apk = os.path.join(apk_dir, "split_config.arm64_v8a.apk")
    for p in (base_apk, split_apk, R(args.trace), R(args.zuxos_summary), R(args.probe)):
        if not os.path.exists(p):
            print(f"RED missing input: {p}", file=sys.stderr)
            return 2

    out_dir = R(args.out_dir)
    os.makedirs(out_dir, exist_ok=True)
    manifest = parse_manifest_expected(R(args.manifest))
    apk_hashes = {
        "base.apk": {"sha256": sha256_file(base_apk), "size": os.path.getsize(base_apk)},
        "split_config.arm64_v8a.apk": {"sha256": sha256_file(split_apk),
                                        "size": os.path.getsize(split_apk)},
    }
    for name, entry in apk_hashes.items():
        entry["manifest_match"] = (manifest.get(name) == entry["sha256"]) if manifest else None

    with tempfile.TemporaryDirectory(prefix="limbus-static-") as td:
        lib_path, lib_bytes, dexes, assets = extract_temp(split_apk, base_apk, td)
        secs = elf_sections(lib_bytes)
        text = secs[".text"]
        rodata = secs[".rodata"]
        so_sha = sha256_bytes(lib_bytes)
        so_info = {
            "sha256": so_sha,
            "size": len(lib_bytes),
            "text_offset": hex(text["offset"]),
            "text_size": text["size"],
            "rodata_offset": hex(rodata["offset"]),
            "rodata_size": rodata["size"],
        }

        # Cross-version diff (1.118.0 baseline)
        base_split = os.path.join(R(args.baseline_dir), "split.arm64_v8a.apk")
        if os.path.exists(base_split):
            with zipfile.ZipFile(base_split) as z:
                old = z.read("lib/arm64-v8a/libcovault-appsec.so")
            old_secs = elf_sections(old)
            ot, orr = old_secs[".text"], old_secs[".rodata"]
            ta = old[ot["offset"]:ot["offset"] + ot["size"]]
            tb = lib_bytes[text["offset"]:text["offset"] + text["size"]]
            ra = old[orr["offset"]:orr["offset"] + orr["size"]]
            rb = lib_bytes[rodata["offset"]:rodata["offset"] + rodata["size"]]
            so_info["baseline"] = {
                "sha256": sha256_bytes(old),
                "size": len(old),
                "same_layout": (ot["size"] == text["size"] and orr["size"] == rodata["size"]),
                "text_diff_bytes": sum(1 for a, b in zip(ta, tb) if a != b),
                "rodata_diff_bytes": sum(1 for a, b in zip(ra, rb) if a != b),
            }
        else:
            so_info["baseline"] = {"present": False, "expected_path": base_split}

        # 20059 constant: mov w2, #0x4e5b
        pat = (0x52800000 | (0x4e5b << 5) | 2).to_bytes(4, "little")
        offs, i = [], 0
        while True:
            j = lib_bytes.find(pat, i)
            if j < 0:
                break
            offs.append(hex(j))
            i = j + 1
        so_info["const_20059"] = {"pattern_le_hex": pat.hex(), "offsets": offs,
                                  "count": len(offs)}
        anchors = {
            "rooting_msg_0x14d7f8": b"Launching the App on rooting device is not allowed",
            "root_detection_key_0x157848": b"Root_Detection",
            "hack_time_key_0x157b50": b"hackingDetectedTimeFromLaunch",
            "kernel_ver_key_0x1578d8": b"KERNEL_VER",
            "emulator_msg_0x14da18": b"Launching the APP on Android emulator is not allowed",
        }
        so_info["rodata_anchors"] = {}
        for name, needle in anchors.items():
            pos = lib_bytes.find(needle)
            so_info["rodata_anchors"][name] = {
                "offset": hex(pos) if pos >= 0 else None, "present": pos >= 0}
        # plaintext absence/presence of candidate strings in the whole .so
        probe_strings = ["/proc/self/environ", "LD_PRELOAD", "DROIDLOOM_CELL",
                         "ro.build.fingerprint", "ro.build.product", "ro.build.flavor",
                         "ro.product.name", "ro.bootimage.build.fingerprint",
                         "/proc/modules", "/sys/module", "/proc/self/mounts",
                         "/proc/self/mountstats", "seccomp", "SELinux", "getenforce",
                         "/proc/self/maps", "/system/build.prop", "/proc/self/status"]
        so_info["plaintext_string_hits"] = {s: lib_bytes.count(s.encode()) for s in probe_strings}
        # imports (dynstr)
        dynstr = secs.get(".dynstr")
        dyn_blob = lib_bytes[dynstr["offset"]:dynstr["offset"] + dynstr["size"]] if dynstr else b""
        so_info["imports_present"] = {
            s: (b"\0" + s.encode() + b"\0") in (b"\0" + dyn_blob)
            for s in ("getenv", "environ", "access", "dlopen", "dlsym", "uname",
                      "__system_property_get", "__system_property_find")
        }
        so_info["path_check_disasm"] = disasm_path_checks(lib_path)

        # dex literal scan
        dex_lits = {}
        for dname, ddata in dexes.items():
            for lit in (b"/system/xbin/su", b"/system/app/Superuser.apk"):
                pos = ddata.find(lit)
                dex_lits[f"{dname}:{lit.decode()}"] = hex(pos) if pos >= 0 else None
        so_info["dex_literals"] = dex_lits

        so_info["appsealing_assets"] = {
            name: {"size": len(data), "sha256": sha256_bytes(data)}
            for name, data in sorted(assets.items())
        }

    early = analyze_early_window(R(args.trace), R(args.zuxos_summary), R(args.probe))
    early_rows = early.pop("_rows")
    hkr = parse_hkr_cell(R(args.hkr))

    # Assertions that make the evidence script "red" on drift
    failures = []
    if so_info["const_20059"]["count"] != 1:
        failures.append(f"expected exactly one mov w2,#0x4e5b; got {so_info['const_20059']}")
    if not all(v["present"] for v in so_info["rodata_anchors"].values()):
        failures.append(f"missing rodata anchors: {so_info['rodata_anchors']}")
    if not so_info["imports_present"]["getenv"]:
        failures.append("getenv import missing")
    if early["root_path_faccess_last_rel_s"] is None:
        failures.append("early root-path batch not found in ZUXOS trace")
    if hkr:
        if hkr.get("Root_Detection") != "1" or hkr.get("ErrCode") != "20059":
            failures.append(f"unexpected cell hkr values: {hkr.get('Root_Detection')}/{hkr.get('ErrCode')}")

    summary = {
        "apk_hashes": apk_hashes,
        "static_so": so_info,
        "zuxos_early_window": early,
        "cell_hkr": {
            "path": args.hkr,
            "Root_Detection": hkr.get("Root_Detection"),
            "ErrCode": hkr.get("ErrCode"),
            "hackingDetectedTimeFromLaunch": hkr.get("hackingDetectedTimeFromLaunch"),
            "KERNEL_VER": hkr.get("KERNEL_VER"),
            "Emulator_Detection": hkr.get("Emulator_Detection"),
        },
        "assertions_failed": failures,
    }
    with open(os.path.join(out_dir, "summary.json"), "w", encoding="utf-8") as fh:
        json.dump(summary, fh, indent=2, ensure_ascii=False)
    with open(os.path.join(out_dir, "early-batch.tsv"), "w", encoding="utf-8") as fh:
        fh.write("rel_s\ttask\tpid\tprobe\tpath_or_key\n")
        for r in early_rows:
            fh.write(f"{r['rel']:.6f}\t{r['task']}\t{r['pid']}\t{r['probe']}\t"
                     f"{r['path'] or r['key']}\n")
    with open(os.path.join(out_dir, "unprobed-early-paths.tsv"), "w", encoding="utf-8") as fh:
        fh.write("path\n")
        for p in early["unprobed_early_paths"]:
            fh.write(p + "\n")

    print(f"so_sha256={so_info['sha256']} size={so_info['size']}")
    print(f"const_20059={so_info['const_20059']}")
    print(f"early_batch={early['early_batch_bounds_rel_s']} "
          f"root_last={early['root_path_faccess_last_rel_s']} "
          f"status_last={early['thread_status_last_rel_s']}")
    print(f"early_paths={early['early_unique_paths']} "
          f"root_paths={len(early['root_paths_in_batch'])} "
          f"unprobed={early['unprobed_early_paths_count']} "
          f"hkr_hacktime={hkr.get('hackingDetectedTimeFromLaunch')}")
    print(f"out_dir={out_dir}")
    if failures:
        for f in failures:
            print("RED:", f, file=sys.stderr)
        return 2
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
