#!/usr/bin/env python3
"""host-diff-props.py — limbus-rootcap: diff two property read sets (baseline vs captured).

Input format: one key per line, optionally `key=value` (value ignored) or `# comment`.
Used for: T57 droidloom property read set (r108 plan §2 M2: 6 ro + 7 non-ro baseline)
          vs a rooted-Android stock capture (uprobe `key="..."` list).

Output: counts + TSV (side, key) with side in common|only_baseline|only_captured.
Exit codes: 0 = both sets non-empty and well-formed; 2 = RED (empty set / malformed key / unreadable).
--self-test runs synthetic fixtures + negative controls (empty/malformed must be RED).
"""
import argparse
import os
import re
import sys

FIX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures")
KEY_RE = re.compile(r"^[A-Za-z0-9_.\-]+$")


def parse_set(path):
    keys = set()
    malformed = []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        for lineno, raw in enumerate(fh, 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            key = line.split("=", 1)[0].strip()
            if not key or not KEY_RE.match(key):
                malformed.append(f"{lineno}:{line[:60]}")
                continue
            # reject stray text after key when there is no '=' (e.g. "bad line with spaces")
            if "=" not in line and len(line.split()) > 1:
                malformed.append(f"{lineno}:{line[:60]}")
                continue
            keys.add(key)
    return keys, malformed


def diff_sets(base, cap):
    return sorted(base & cap), sorted(base - cap), sorted(cap - base)


def write_tsv(path, common, only_b, only_c):
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("side\tkey\n")
        for k in common:
            fh.write(f"common\t{k}\n")
        for k in only_b:
            fh.write(f"only_baseline\t{k}\n")
        for k in only_c:
            fh.write(f"only_captured\t{k}\n")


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
        rc = 0
        msg = ""
        try:
            res = fn()
            if isinstance(res, str):
                rc = 2 if res == "RED" else 0
                msg = res
            else:
                rc = 0 if res else 2
                msg = str(res)
        except Exception as e:  # noqa: BLE001
            rc = 2
            msg = str(e)
        if rc != 0:
            passed += 1
            print(f"PASS {desc} (red as expected: {msg})")
        else:
            failed += 1
            print(f"FAIL {desc} expected RED got {msg}")

    def run_diff(base_path, cap_path):
        b, bm = parse_set(base_path)
        c, cm = parse_set(cap_path)
        if bm or cm:
            return {"verdict": "RED", "malformed": bm + cm}
        if not b or not c:
            return {"verdict": "RED", "reason": "empty set"}
        common, only_b, only_c = diff_sets(b, c)
        return {"verdict": "OK", "base": len(b), "cap": len(c), "common": len(common),
                "only_baseline": len(only_b), "only_captured": len(only_c),
                "common_keys": common, "only_captured_keys": only_c}

    base = os.path.join(FIX, "props-baseline-droidloom.txt")
    cap = os.path.join(FIX, "props-captured-good.txt")
    r = run_diff(base, cap)
    check("good fixture verdict=OK", r.get("verdict") == "OK", str(r))
    check("baseline has 13 keys", r.get("base") == 13, str(r))
    check("captured has 6 keys", r.get("cap") == 6, str(r))
    check("common=4 only_baseline=9 only_captured=2",
          (r.get("common"), r.get("only_baseline"), r.get("only_captured")) == (4, 9, 2), str(r))
    check("only_captured keys = ro.boot.serialno, ro.build.host",
          r.get("only_captured_keys") == ["ro.boot.serialno", "ro.build.host"], str(r))
    check("common keys expected",
          r.get("common_keys") == ["ro.build.fingerprint", "ro.build.flavor",
                                   "ro.product.device", "ro.product.name"], str(r))

    import tempfile
    with tempfile.TemporaryDirectory() as td:
        empty = os.path.join(td, "empty.txt")
        open(empty, "w").close()
        expect_red("empty baseline must be RED", lambda: run_diff(empty, cap).get("verdict"))
        expect_red("empty captured must be RED", lambda: run_diff(base, empty).get("verdict"))
        expect_red("empty both must be RED", lambda: run_diff(empty, empty).get("verdict"))
        expect_red("malformed captured fixture must be RED",
                   lambda: run_diff(base, os.path.join(FIX, "props-bad-malformed.txt")).get("verdict"))
        bad2 = os.path.join(td, "bad2.txt")
        with open(bad2, "w", encoding="utf-8") as fh:
            fh.write("=no-key-here\nkey with spaces=1\n")
        expect_red("keys with spaces / empty key must be RED",
                   lambda: run_diff(base, bad2).get("verdict"))
        expect_red("missing file must be RED", lambda: run_diff(base, os.path.join(td, "nope")))

    print(f"SELFTEST result={'PASS' if failed == 0 else 'FAIL'} total={passed + failed} pass={passed} fail={failed}")
    return 0 if failed == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--self-test", "--selftest", action="store_true")
    ap.add_argument("baseline", nargs="?")
    ap.add_argument("captured", nargs="?")
    ap.add_argument("--out", default=None)
    args = ap.parse_args(argv)

    if args.self_test:
        return selftest()
    if not args.baseline or not args.captured:
        print("RED baseline and captured files are required", file=sys.stderr)
        return 2
    try:
        b, bm = parse_set(args.baseline)
        c, cm = parse_set(args.captured)
    except OSError as e:
        print(f"RED {e}", file=sys.stderr)
        return 2
    if bm or cm:
        print(f"RED malformed lines: {bm + cm}", file=sys.stderr)
        return 2
    if not b or not c:
        print("RED empty property set (missing or blank input)", file=sys.stderr)
        return 2
    common, only_b, only_c = diff_sets(b, c)
    if args.out:
        write_tsv(args.out, common, only_b, only_c)
    print(f"baseline_keys={len(b)}")
    print(f"captured_keys={len(c)}")
    print(f"common={len(common)}")
    print(f"only_baseline={len(only_b)}")
    print(f"only_captured={len(only_c)}")
    print("only_captured_keys=" + ",".join(only_c))
    print("common_keys=" + ",".join(common))
    print("verdict=OK")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
