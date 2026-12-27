#!/usr/bin/env python3
"""host-parse-trace.py — limbus-rootcap: ftrace trace -> in-window / dump-window / out-of-window.

Splits a captured ftrace text (kprobe/uprobe/syscall) by app-family task/pid and by time relative to t0
(default = first app-family event, or --t0). Window definitions (r108 plan §3.2 / r109 lane C):
  in_window    : 0.0 <= rel <= --in-end   (default 0.2 s; decision happens at +47..132 ms)
  dump_window  : --in-end < rel <= 2.8 s  (memory-dump live window +0.2..+2.8 s)
  out_of_window: rel > 2.8 s
  pre_window   : rel < 0 (before t0)
  non_app      : rows from other tasks/pids (negative control channel)

Exit codes: 0 = produced a usable summary (app-family rows > 0); 2 = RED (empty/unparseable/no app rows/bad params).
--self-test runs synthetic fixtures with positive expectations + negative controls (bad/empty fixtures must be RED).
"""
import argparse
import json
import os
import re
import sys

FIX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures")
LINE_RE = re.compile(
    # task names may contain spaces (e.g. kernel worker "BckgrndExec HP-2342"), so the
    # task is non-greedy up to the last "-<pid>" token before the [cpu] column.
    r"^\s*(?P<task>.+?)-(?P<pid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+"
    r"(?P<ts>\d+\.\d+):\s+(?P<ev>\w+):\s*(?P<arg>.*)$"
)
FIELD_RE = re.compile(r'(path|key|rel)="([^"]*)"')
DUMP_END = 2.8


def parse_trace(path, app_match="LimbusCompany", app_pids=(), t0=None,
                in_end=0.2, dump_end=DUMP_END):
    if not (in_end > 0 and in_end <= dump_end):
        raise ValueError(f"invalid in_end={in_end} (need 0 < in_end <= {dump_end})")
    app_re = re.compile(app_match)
    app_pid_set = {int(p) for p in app_pids if str(p).strip()}
    rows = []
    malformed = 0
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            s = raw.rstrip("\n")
            if not s.strip() or s.lstrip().startswith("#"):
                continue
            m = LINE_RE.match(s)
            if not m:
                malformed += 1
                continue
            fm = FIELD_RE.search(m.group("arg"))
            field = fm.group(2) if fm else m.group("arg").strip()
            rows.append({
                "task": m.group("task"),
                "pid": int(m.group("pid")),
                "cpu": int(m.group("cpu")),
                "ts": float(m.group("ts")),
                "ev": m.group("ev"),
                "field": field,
            })
    for r in rows:
        r["app"] = bool(app_re.search(r["task"])) or (r["pid"] in app_pid_set)
    app_rows = [r for r in rows if r["app"]]
    if t0 is None:
        t0 = min(r["ts"] for r in app_rows) if app_rows else None
    if t0 is not None:
        for r in rows:
            rel = r["ts"] - t0
            r["rel"] = rel
            if not r["app"]:
                r["bucket"] = "non_app"
            elif rel < 0:
                r["bucket"] = "pre_window"
            elif rel <= in_end:
                r["bucket"] = "in_window"
            elif rel <= dump_end:
                r["bucket"] = "dump_window"
            else:
                r["bucket"] = "out_of_window"
    counts = {}
    for b in ("in_window", "dump_window", "out_of_window", "pre_window", "non_app"):
        counts[b] = sum(1 for r in rows if r.get("bucket") == b)
    summary = {
        "trace": path,
        "parsed_rows": len(rows),
        "malformed_rows": malformed,
        "app_rows": len(app_rows),
        "non_app_rows": len(rows) - len(app_rows),
        "t0": t0,
        "in_end": in_end,
        "dump_end": dump_end,
        **counts,
        "verdict": "OK" if app_rows and malformed == 0 else "RED",
    }
    return rows, summary


def run_tsv(rows, out_path):
    order = {"pre_window": 0, "in_window": 1, "dump_window": 2, "out_of_window": 3, "non_app": 4}
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write("bucket\ttask\tpid\tcpu\trel_s\tev\tfield\n")
        for r in sorted(rows, key=lambda x: (x["ts"], x["pid"])):
            fh.write("{}\t{}\t{}\t{}\t{:.6f}\t{}\t{}\n".format(
                r.get("bucket", "unclassified"), r["task"], r["pid"], r["cpu"],
                r["rel"], r["ev"], r["field"].replace("\t", " ")))


def selftest():
    passed = 0
    failed = 0

    def check(desc, cond, detail=""):
        nonlocal passed, failed
        if cond:
            passed += 1
            print(f"PASS {desc}")
        else:
            failed += 1
            print(f"FAIL {desc} {detail}")

    def expect_red(desc, fn):
        nonlocal passed, failed
        try:
            _rows, summ = fn()
        except Exception as e:  # noqa: BLE001 - selftest expects rejection
            passed += 1
            print(f"PASS {desc} (red as expected: {e})")
            return
        if summ.get("verdict") == "RED":
            passed += 1
            print(f"PASS {desc} (red as expected: verdict=RED)")
        else:
            failed += 1
            print(f"FAIL {desc} expected RED got {summ}")

    good = os.path.join(FIX, "trace-good.txt")
    rows, s = parse_trace(good)
    check("good fixture parsed=6 malformed=0", s["parsed_rows"] == 6 and s["malformed_rows"] == 0, str(s))
    check("good fixture app_rows=5 non_app_rows=1", s["app_rows"] == 5 and s["non_app_rows"] == 1, str(s))
    check("good fixture in_window=3 dump_window=1 out_of_window=1",
          s["in_window"] == 3 and s["dump_window"] == 1 and s["out_of_window"] == 1, str(s))
    check("good fixture t0=first app row=1000.05", abs(s["t0"] - 1000.05) < 1e-9, str(s["t0"]))
    check("good fixture verdict=OK", s["verdict"] == "OK", str(s))
    in_rows = sorted(r["rel"] for r in rows if r.get("bucket") == "in_window")
    check("in_window rels = 0.0,0.07,0.149",
          [round(x, 3) for x in in_rows] == [0.0, 0.07, 0.149], str(in_rows))
    fields = [r["field"] for r in rows if r["ev"].startswith("rcap_pfind")]
    check("property keys extracted from key=\"...\"",
          fields == ["ro.build.fingerprint", "ro.product.name"], str(fields))
    non_app = [r for r in rows if r.get("bucket") == "non_app"]
    check("phoc non-app row classified as non_app control",
          len(non_app) == 1 and non_app[0]["task"] == "phoc", str(non_app))

    _r2, s3 = parse_trace(good, t0=1000.0)
    s3_in = sorted(round(r["rel"], 3) for r in _r2 if r.get("bucket") == "in_window")
    check("explicit t0=1000.0 in_window rels = 0.05,0.12,0.199",
          s3_in == [0.05, 0.12, 0.199], str(s3_in))
    _r, s2 = parse_trace(good, t0=1000.0, in_end=0.1)
    check("in_end=0.1 shifts 2 rows to dump_window",
          s2["in_window"] == 1 and s2["dump_window"] == 3 and s2["out_of_window"] == 1, str(s2))

    expect_red("empty trace fixture must be RED",
               lambda: parse_trace(os.path.join(FIX, "trace-empty.txt")))
    expect_red("no app-family rows fixture must be RED",
               lambda: parse_trace(os.path.join(FIX, "trace-no-app.txt")))
    expect_red("invalid in_end=0 must be RED",
               lambda: parse_trace(good, in_end=0.0))
    expect_red("invalid in_end>2.8 must be RED",
               lambda: parse_trace(good, in_end=3.5))

    # malformed-only trace: zero parsed rows + malformed > 0 -> RED
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        mal = os.path.join(td, "trace-malformed.txt")
        with open(mal, "w", encoding="utf-8") as fh:
            fh.write("this is not an ftrace line\nanother bad line\n")
        expect_red("malformed-only trace must be RED", lambda: parse_trace(mal))
        # task names with spaces (kernel worker "BckgrndExec HP-2342") must parse, not count as malformed
        sp = os.path.join(td, "trace-task-space.txt")
        with open(sp, "w", encoding="utf-8") as fh:
            fh.write("  BckgrndExec HP-2342    [002] DNZff  1000.000000: rcap_pget: (0x1) key=\"a.b\"\n")
            fh.write("  com.ProjectMoon.LimbusCompany-4321 [001] DNZff 1000.050000: rcap_pfind: (0x2) key=\"ro.build.x\"\n")
        rows_sp, s_sp = parse_trace(sp)
        check("task-with-space row parsed (malformed=0, 2 rows)",
              s_sp["parsed_rows"] == 2 and s_sp["malformed_rows"] == 0 and s_sp["verdict"] == "OK", str(s_sp))
        check("task-with-space task name kept intact",
              any(r["task"] == "BckgrndExec HP" and r["pid"] == 2342 for r in rows_sp), str(rows_sp))
        # good rows plus one malformed -> RED (corrupt capture must not PASS)
        mix = os.path.join(td, "trace-mixed.txt")
        with open(good, encoding="utf-8") as src, open(mix, "w", encoding="utf-8") as dst:
            dst.write(src.read())
            dst.write("garbage-not-ftrace\n")
        expect_red("good+malformed trace must be RED", lambda: parse_trace(mix))

    print(f"SELFTEST result={'PASS' if failed == 0 else 'FAIL'} total={passed + failed} pass={passed} fail={failed}")
    return 0 if failed == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--self-test", "--selftest", action="store_true")
    ap.add_argument("trace", nargs="?")
    ap.add_argument("--t0", type=float, default=None)
    ap.add_argument("--in-end", type=float, default=0.2)
    ap.add_argument("--app-match", default="LimbusCompany")
    ap.add_argument("--app-pid", default="")
    ap.add_argument("--out", default=None)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    if args.self_test:
        return selftest()
    if not args.trace:
        print("RED no trace file given", file=sys.stderr)
        return 2
    try:
        rows, summary = parse_trace(
            args.trace, app_match=args.app_match,
            app_pids=args.app_pid.split(",") if args.app_pid else (), t0=args.t0,
            in_end=args.in_end)
    except (OSError, ValueError) as e:
        print(f"RED {e}", file=sys.stderr)
        return 2
    if args.out:
        run_tsv(rows, args.out)
    if args.json:
        print(json.dumps(summary, sort_keys=True))
    else:
        for k in ("trace", "parsed_rows", "malformed_rows", "app_rows", "non_app_rows", "t0",
                  "in_end", "dump_end", "in_window", "dump_window", "out_of_window",
                  "pre_window", "non_app", "verdict"):
            print(f"{k}={summary[k]}")
    return 0 if summary["verdict"] == "OK" else 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
