#!/usr/bin/env python3
"""host-scan-memory-strings.py — limbus-rootcap: scan a memory dump (or strings list) for known keywords.

Keywords (from r108 plan §3.2 / r49 static diff / external Appsealing-Reversal E1–E7) grouped by category:
  prop      : property keys the decision thread reads (ro.* identities)
  root      : root/hooking surface strings (su, magisk, kernelsu, apatch, shamiko, zygisk, frida, droidloom, ...)
  detection : AppSealing detection surface strings (mountstats, environ, maps, build.prop, TracerPid, 20059, ...)

Input: raw bytes of a memory-dump region (or an already-extracted strings text); strings >= --min-len printable ASCII.
Exit codes: 0 = scan completed on non-empty input with >=1 extracted string (HITS or CLEAN);
            2 = RED (empty file / no extractable strings / unreadable) — empty or junk fixture must never PASS.
--self-test runs synthetic fixtures + negative controls.
"""
import argparse
import os
import re
import sys

FIX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixtures")

KEYWORDS = [
    # (category, keyword literal, case_sensitive)
    ("prop", "ro.build.fingerprint", False),
    ("prop", "ro.build.product", False),
    ("prop", "ro.product.name", False),
    ("prop", "ro.product.device", False),
    ("prop", "ro.build.flavor", False),
    ("prop", "ro.build.version.incremental", False),
    ("prop", "ro.bootimage.build.fingerprint", False),
    ("prop", "ro.boot.verifiedbootstate", False),
    ("prop", "ro.boot.veritymode", False),
    ("prop", "ro.debuggable", False),
    ("prop", "ro.secure", False),
    ("root", "magisk", False),
    ("root", "kernelsu", False),
    ("root", "sukisu", False),
    ("root", "apatch", False),
    ("root", "shamiko", False),
    ("root", "zygisk", False),
    ("root", "frida", False),
    ("root", "droidloom", False),
    ("root", "resetprop", False),
    ("root", "/system/xbin/su", False),
    ("root", "su -c", False),
    ("detection", "root_detection", False),
    ("detection", "kill process", False),
    ("detection", "appsealing", False),
    ("detection", "mountstats", False),
    ("detection", "/proc/self/environ", False),
    ("detection", "/proc/self/maps", False),
    ("detection", "/system/build.prop", False),
    ("detection", "tracerpid", False),
    ("detection", "ptrace", False),
    ("detection", "20059", False),
    ("detection", "sealing_reports", False),
    ("detection", "hackingdetectedtimefromlaunch", False),
]


def extract_strings(data, min_len):
    pattern = re.compile(rb"[\x20-\x7e]{" + str(int(min_len)).encode() + rb",}")
    out = []
    for m in pattern.finditer(data):
        out.append((m.start(), m.group(0).decode("ascii", errors="replace")))
    return out


def scan(data, min_len=4):
    strings = extract_strings(data, min_len)
    if not strings:
        return {"verdict": "RED", "reason": "no printable strings", "strings": 0, "hits": []}
    hits = []
    # For each string, record every keyword that matches (first occurrence offset in dump).
    for off, s in strings:
        low = s.lower()
        for cat, kw, cs in KEYWORDS:
            hay = s if cs else low
            needle = kw if cs else kw.lower()
            if needle in hay:
                hits.append({"offset": off, "category": cat, "keyword": kw,
                             "string": s[:120]})
    verdict = "HITS" if hits else "CLEAN"
    return {"verdict": verdict, "strings": len(strings), "hits": hits}


def write_tsv(path, hits):
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("offset\tcategory\tkeyword\tstring\n")
        for h in hits:
            fh.write(f"{h['offset']}\t{h['category']}\t{h['keyword']}\t{h['string'].replace(chr(9), ' ')}\n")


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
            r = fn()
            rc = 0 if r.get("verdict") in ("HITS", "CLEAN") else 2
        except Exception as e:  # noqa: BLE001
            rc = 2
            r = {"reason": str(e)}
        if rc != 0:
            passed += 1
            print(f"PASS {desc} (red as expected: {r.get('reason', r.get('verdict'))})")
        else:
            failed += 1
            print(f"FAIL {desc} expected RED got {r}")

    good = open(os.path.join(FIX, "memory-strings-good.txt"), "rb").read()
    r = scan(good)
    found = {h["keyword"] for h in r["hits"]}
    check("good fixture verdict=HITS", r["verdict"] == "HITS", str(r["verdict"]))
    expected = {"ro.build.fingerprint", "kernelsu", "mountstats", "/proc/self/environ",
                "/system/build.prop", "tracerpid", "appsealing", "droidloom",
                "/proc/self/maps"}
    check("good fixture hits all 9 expected keywords",
          expected.issubset(found), f"missing={sorted(expected - found)}")
    cats = {h["category"] for h in r["hits"]}
    check("good fixture hits all 3 categories", cats == {"prop", "root", "detection"}, str(cats))

    clean = open(os.path.join(FIX, "memory-strings-clean.txt"), "rb").read()
    res_clean = scan(clean)
    check("clean fixture verdict=CLEAN with zero hits",
          res_clean["verdict"] == "CLEAN" and len(res_clean["hits"]) == 0, str(res_clean))

    expect_red("empty file must be RED", lambda: scan(b""))
    expect_red("binary junk (no printable strings) must be RED",
               lambda: scan(bytes(range(0, 32)) * 8))
    expect_red("short strings below min_len must be RED",
               lambda: scan(b"ab\ncd\nef\n", min_len=8))

    print(f"SELFTEST result={'PASS' if failed == 0 else 'FAIL'} total={passed + failed} pass={passed} fail={failed}")
    return 0 if failed == 0 else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--self-test", "--selftest", action="store_true")
    ap.add_argument("file", nargs="?")
    ap.add_argument("--min-len", type=int, default=4)
    ap.add_argument("--out", default=None)
    args = ap.parse_args(argv)

    if args.self_test:
        return selftest()
    if not args.file:
        print("RED no input file given", file=sys.stderr)
        return 2
    if args.min_len < 3:
        print("RED --min-len must be >= 3", file=sys.stderr)
        return 2
    try:
        data = open(args.file, "rb").read()
    except OSError as e:
        print(f"RED {e}", file=sys.stderr)
        return 2
    if not data:
        print("RED empty input file (empty fixture must not pass)", file=sys.stderr)
        return 2
    res = scan(data, args.min_len)
    if res["verdict"] == "RED":
        print(f"RED {res['reason']} (no extractable strings)", file=sys.stderr)
        return 2
    if args.out:
        write_tsv(args.out, res["hits"])
    kw = sorted({h["keyword"] for h in res["hits"]})
    print(f"strings={res['strings']}")
    print(f"hits={len(res['hits'])}")
    print(f"keywords={len(kw)}")
    print("keyword_list=" + ",".join(kw))
    print(f"verdict={res['verdict']}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
