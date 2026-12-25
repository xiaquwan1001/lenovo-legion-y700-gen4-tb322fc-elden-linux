#!/usr/bin/env python3
"""limbus-probe-analyze.py — turn limbus-rootcap ftrace dumps into a detection-surface map.

Input: ftrace text captured by device-ftrace-rootcap.sh (kprobe/uprobe lines containing
`rcap_*`), in the raw ftrace format:
    <comm>-<pid> [<cpu>] <flags> <ts>: <probe>: (...) path="..."
    <comm>-<pid> [<cpu>] <flags> <ts>: <probe>: (...) key="..."

The script is host-side and read-only. It:
  1. parses both raw (comm may contain spaces) and already-normalized traces;
  2. splits rows into app-family vs non-app by `--app-match` and/or `--app-pid`;
  3. classifies file paths / property keys into risk-control surfaces relevant to
     Limbus AppSealing + Google/Firebase App Check (Play Integrity);
  4. writes events.tsv / paths.tsv / props.tsv / risk-hits.tsv / summary.json.

Exit: 0 usable, 2 RED (no app rows / malformed input / bad params).
`--self-test` is offline and includes positive + negative fixtures.
"""
import argparse
import json
import os
import re
import sys
import tempfile
from collections import Counter, defaultdict

# Raw ftrace task names may contain spaces and hyphens; pid is the last -<digits> before " [cpu]".
LINE_RE = re.compile(
    r"^\s*(?P<task>.+?)-(?P<pid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+"
    r"(?P<ts>\d+\.\d+):\s+(?P<probe>rcap_\w+):\s*(?P<arg>.*)$"
)
FIELD_RE = re.compile(r'(?:path|key|rel|name)="([^"]*)"')

ROOT_PATH_RE = re.compile(
    r"(?:^|/)(?:su|sugote|sugote-mksh|daemonsu|supersu|magisk(?:d|init|su|hide|policy)?|"
    r"ksu|ksud|kernelsu|resetprop|busybox_su|frida(?:-server)?|xposed|xposedbridge|"
    r"99-magisk\.sh|\.disable_magisk|\.boot_count|suhide|Superuser\.apk|SuperUser\.apk|"
    r"\.supersu|\.magisk|\.tmpsu|we-need-root)(?:$|/|\.)",
    re.I,
)
ROOT_TOKEN_RE = re.compile(r"(?:magisk|supersu|superuser|daemonsu|suhide|xposed|frida|ksu|kernelsu|sukisu|we-need-root)", re.I)
PROC_SENSITIVE = re.compile(
    r"^/proc/(?:\d+|self|thread-self)/(?:maps|smaps|mounts|mountinfo|mountstats|modules|kallsyms|"
    r"status|environ|cmdline|fd|task|net/|syscall|wchan|mem)"
)
PROC_ANY = re.compile(r"^/proc/")
PROP_RISK_RE = re.compile(
    r"(verity|verifiedboot|flash\.locked|vbmeta|device_state|debuggable|ro\.secure|"
    r"ro\.build\.tags|ro\.build\.type|init\.svc\.|supolicy|sukernel|sys\.usb|service\.adb|"
    r"ro\.kernel\.qemu|ro\.hardware|goldfish|ranchu|emulator|magisk|ksu|kernelsu|frida|xposed|"
    r"ro\.debug\.|persist\.sys\.lenovo\.is_test_mode|ro\.product\.model_for_attestation)",
    re.I,
)
CATEGORY_RULES = [
    ("root-path", ROOT_PATH_RE),
    ("proc-sensitive", PROC_SENSITIVE),
    ("proc-other", PROC_ANY),
    ("property-store", re.compile(r"^/dev/__properties__|^/system/build\.prop$")),
    ("hosts", re.compile(r"^/system/etc/hosts$")),
    ("app-data", re.compile(r"^/(?:data/(?:user|data|app|media)|storage)/")),
    ("device-file", re.compile(r"^/dev/")),
    ("system-file", re.compile(r"^/(?:system|system_ext|vendor|odm|product|apex|linkerconfig)/")),
]


def classify_path(path):
    for name, rx in CATEGORY_RULES:
        if rx.search(path):
            return name
    return "other"


def extract_arg(arg):
    m = FIELD_RE.search(arg)
    if m:
        return m.group(1), True
    s = arg.strip()
    # Some traces print bare key after probe stack, e.g. `pget: key`.
    if s.startswith("(") and ")" in s:
        s = s.split(")", 1)[1].strip()
    return s, False


def parse_trace(path, app_match, app_pids, t0=None, in_end=0.2, dump_end=2.8,
                infer_pids=True):
    if not (0 < in_end <= dump_end):
        raise ValueError(f"invalid in_end={in_end} (0 < in_end <= {dump_end})")
    app_re = re.compile(app_match) if app_match else None
    pid_set = {int(x) for x in app_pids if str(x).strip()}
    rows = []
    malformed = 0
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            m = LINE_RE.match(line)
            if not m:
                malformed += 1
                continue
            arg, quoted = extract_arg(m.group("arg"))
            task = m.group("task").strip()
            pid = int(m.group("pid"))
            app = (app_re.search(task) is not None) if app_re else False
            if pid in pid_set:
                app = True
            rows.append({
                "task": task, "pid": pid, "cpu": int(m.group("cpu")),
                "ts": float(m.group("ts")), "probe": m.group("probe"),
                "arg": arg, "quoted": quoted, "app": app,
            })
    # App threads often switch comm to generic names (Thread-3, Thread-4, Firebase_Backgr).
    # The app process itself enumerates its own threads via /proc/<tid>/*; use those pids as family.
    inferred = set(pid_set)
    if infer_pids:
        all_pids = {r["pid"] for r in rows}
        for _ in range(3):
            new = set(inferred)
            for r in rows:
                if r["pid"] not in inferred and not (app_re and app_re.search(r["task"])):
                    continue
                if r["probe"] in ("rcap_openat2", "rcap_faccess", "rcap_pread"):
                    for m in re.finditer(r"^/proc/(\d+)(?:/|$)", r["arg"]):
                        tp = int(m.group(1))
                        if tp in all_pids:
                            new.add(tp)
            if new == inferred:
                break
            inferred = new
        for r in rows:
            if r["pid"] in inferred:
                r["app"] = True
    if not rows:
        return [], {"trace": path, "parsed_rows": 0, "malformed_rows": malformed,
                    "app_rows": 0, "verdict": "RED", "reason": "no parseable rcap rows"}
    app_rows = [r for r in rows if r["app"]]
    if t0 is None:
        t0 = min(r["ts"] for r in app_rows) if app_rows else None
    for r in rows:
        r["rel"] = None if t0 is None else r["ts"] - t0
        if not r["app"]:
            r["bucket"] = "non_app"
        elif r["rel"] < 0:
            r["bucket"] = "pre_window"
        elif r["rel"] <= in_end:
            r["bucket"] = "in_window"
        elif r["rel"] <= dump_end:
            r["bucket"] = "dump_window"
        else:
            r["bucket"] = "out_of_window"
    counts = Counter(r["bucket"] for r in rows)
    summary = {
        "trace": path,
        "parsed_rows": len(rows),
        "malformed_rows": malformed,
        "app_rows": len(app_rows),
        "non_app_rows": len(rows) - len(app_rows),
        "t0": t0,
        "in_end": in_end,
        "dump_end": dump_end,
        "in_window": counts["in_window"],
        "dump_window": counts["dump_window"],
        "out_of_window": counts["out_of_window"],
        "pre_window": counts["pre_window"],
        "non_app": counts["non_app"],
        "app_pids_inferred": sorted(inferred) if infer_pids else sorted(pid_set),
        "verdict": "OK" if app_rows and malformed == 0 else "RED",
    }
    if malformed:
        summary["reason"] = f"malformed_rows={malformed}"
    elif not app_rows:
        summary["reason"] = "no app-family rows matched"
    return rows, summary


def analyze(rows, summary):
    app_rows = [r for r in rows if r["app"]]
    probe_counts = Counter((r["bucket"], r["probe"]) for r in app_rows)
    paths = Counter()
    path_meta = {}
    props = Counter()
    risk_hits = Counter()
    for r in app_rows:
        arg = r["arg"]
        probe = r["probe"]
        if probe in ("rcap_openat2", "rcap_faccess", "rcap_pread"):
            if arg:
                paths[arg] += 1
                cat = classify_path(arg)
                path_meta.setdefault(arg, {"category": cat, "first_rel": r["rel"], "probe": probe})
                if cat == "root-path":
                    risk_hits[(r["bucket"], "root-path", arg)] += 1
                elif cat == "proc-sensitive":
                    risk_hits[(r["bucket"], "proc-sensitive", arg)] += 1
        elif probe in ("rcap_pget", "rcap_pfind", "rcap_pfindnth", "rcap_preadcb", "rcap_pforeach"):
            if arg:
                props[arg] += 1
                if PROP_RISK_RE.search(arg):
                    risk_hits[(r["bucket"], "risky-prop", arg)] += 1
        elif probe == "rcap_openat2" and arg:
            pass
    # Property probes may also carry boot/build/integrity keys in the plain arg.
    summary = dict(summary)
    summary["app_probe_counts"] = {f"{b}/{p}": n for (b, p), n in sorted(probe_counts.items())}
    summary["unique_paths"] = len(paths)
    summary["unique_props"] = len(props)
    summary["root_path_hits"] = sum(n for (b, c, _), n in risk_hits.items() if c == "root-path")
    summary["risky_prop_hits"] = sum(n for (b, c, _), n in risk_hits.items() if c == "risky-prop")
    summary["proc_sensitive_hits"] = sum(n for (b, c, _), n in risk_hits.items() if c == "proc-sensitive")
    return {
        "paths": paths, "path_meta": path_meta, "props": props,
        "risk_hits": risk_hits, "probe_counts": probe_counts, "summary": summary,
    }


def write_outputs(result, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(out_dir, "summary.json"), "w", encoding="utf-8") as fh:
        json.dump(result["summary"], fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    with open(os.path.join(out_dir, "paths.tsv"), "w", encoding="utf-8") as fh:
        fh.write("count\tcategory\tfirst_rel_s\tprobe\tpath\n")
        for p, n in result["paths"].most_common():
            m = result["path_meta"].get(p, {})
            rel = m.get("first_rel")
            fh.write(f"{n}\t{m.get('category','?')}\t{'' if rel is None else f'{rel:.6f}'}\t{m.get('probe','')}\t{p}\n")
    with open(os.path.join(out_dir, "props.tsv"), "w", encoding="utf-8") as fh:
        fh.write("count\trisky\tkey\n")
        for p, n in result["props"].most_common():
            fh.write(f"{n}\t{1 if PROP_RISK_RE.search(p) else 0}\t{p}\n")
    with open(os.path.join(out_dir, "risk-hits.tsv"), "w", encoding="utf-8") as fh:
        fh.write("bucket\tcategory\tcount\ttarget\n")
        for (b, c, t), n in result["risk_hits"].most_common():
            fh.write(f"{b}\t{c}\t{n}\t{t}\n")
    with open(os.path.join(out_dir, "probe-counts.tsv"), "w", encoding="utf-8") as fh:
        fh.write("bucket\tprobe\tcount\n")
        for (b, p), n in sorted(result["probe_counts"].items()):
            fh.write(f"{b}\t{p}\t{n}\n")


def selftest():
    good = """\n         sh-123    [000] d....  1000.010000: rcap_openat2: (do_sys_openat2+0x0/0xf0) path="/system/bin/su"\n  LimbusCompany-200 [001] d....  1000.050000: rcap_faccess: (do_faccessat+0x0/0x2ec) path="/system/xbin/su"\n  LimbusCompany-200 [001] d....  1000.060000: rcap_pget: (0x1) key="ro.boot.veritymode"\n  LimbusCompany-200 [001] d....  1000.300000: rcap_openat2: (do_sys_openat2+0x0/0xf0) path="/proc/self/maps"\n  LimbusCompany-200 [001] d....  1000.400000: rcap_pfind: (0x1) key="persist.log.tag"\n  other-9   [002] d....  1001.000000: rcap_openat2: (do_sys_openat2+0x0/0xf0) path="/etc/passwd"\n"""
    bad = "not an rcap line\n"
    with tempfile.TemporaryDirectory() as d:
        gp = os.path.join(d, "good.txt")
        bp = os.path.join(d, "bad.txt")
        open(gp, "w").write(good)
        open(bp, "w").write(bad)
        rows, summ = parse_trace(gp, r"LimbusCompany", [])
        assert summ["verdict"] == "OK" and summ["app_rows"] == 4 and summ["malformed_rows"] == 0, summ
        assert summ["in_window"] == 2 and summ["dump_window"] == 2 and summ["non_app"] == 2, summ
        res = analyze(rows, summ)
        assert res["paths"]["/system/xbin/su"] == 1
        assert "/system/bin/su" not in res["paths"]  # sh is non-app
        assert res["summary"]["root_path_hits"] == 1, res["summary"]
        assert res["summary"]["risky_prop_hits"] == 1, res["summary"]
        assert res["summary"]["proc_sensitive_hits"] == 1, res["summary"]
        _r, s_bad = parse_trace(bp, r"LimbusCompany", [])
        assert s_bad["verdict"] == "RED" and s_bad["malformed_rows"] == 1, s_bad
        # app_pid can pull in an otherwise non-matching task
        _r2, s_pid = parse_trace(gp, r"LimbusCompany", [9])
        assert s_pid["app_rows"] == 5, s_pid
        # inference: app task opening /proc/77/status pulls pid 77 (Thread-9) into family
        inf = good + '  LimbusCompany-200 [001] d....  1000.070000: rcap_openat2: (do_sys_openat2+0x0/0xf0) path="/proc/77/status"\n  Thread-9-77 [001] d.... 1000.080000: rcap_faccess: (do_faccessat+0x0/0x2ec) path="/sbin/su"\n'
        ip = os.path.join(d, "inf.txt"); open(ip, "w").write(inf)
        _ri, si = parse_trace(ip, r"LimbusCompany", [])
        assert 77 in si["app_pids_inferred"] and si["app_rows"] == 6, si
        resi = analyze(_ri, si)
        assert resi["summary"]["root_path_hits"] == 2, resi["summary"]
    print("PASS limbus-probe-analyze self-test (parsing/classification/negative)")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("trace", nargs="?")
    ap.add_argument("--app-match", default=r"LimbusCompany|ProjectMoon|AppSealing")
    ap.add_argument("--app-pid", action="append", default=[])
    ap.add_argument("--t0", type=float)
    ap.add_argument("--in-end", type=float, default=0.2)
    ap.add_argument("--dump-end", type=float, default=2.8)
    ap.add_argument("--out-dir")
    ap.add_argument("--no-infer-pids", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()
    if args.self_test:
        selftest()
        return 0
    if not args.trace:
        ap.error("trace path required (or --self-test)")
    rows, summary = parse_trace(args.trace, args.app_match, args.app_pid,
                                t0=args.t0, in_end=args.in_end, dump_end=args.dump_end,
                                infer_pids=not args.no_infer_pids)
    if summary["verdict"] != "OK":
        print("RED " + json.dumps(summary, ensure_ascii=False), file=sys.stderr)
        return 2
    res = analyze(rows, summary)
    if args.out_dir:
        write_outputs(res, args.out_dir)
    s = res["summary"]
    print(f"verdict={s['verdict']} parsed_rows={s['parsed_rows']} malformed_rows={s['malformed_rows']} "
          f"app_rows={s['app_rows']} non_app={s['non_app']} in_window={s['in_window']} "
          f"dump_window={s['dump_window']} out_of_window={s['out_of_window']}")
    print(f"unique_paths={s['unique_paths']} unique_props={s['unique_props']} "
          f"root_path_hits={s['root_path_hits']} risky_prop_hits={s['risky_prop_hits']} "
          f"proc_sensitive_hits={s['proc_sensitive_hits']}")
    print("top risk hits:")
    for (b, c, t), n in res["risk_hits"].most_common(30):
        print(f"  {n:5d} {b:14s} {c:16s} {t}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
