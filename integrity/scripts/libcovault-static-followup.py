#!/usr/bin/env python3
"""Host-only static evidence helper for libcovault-appsec.so 20063 follow-up.

Read-only: only reads the existing .so and runs objdump/readelf; writes nothing.
Usage: python3 integrity/scripts/libcovault-static-followup.py [--so PATH]
"""
import argparse, hashlib, os, re, struct, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_SO = os.path.join(ROOT, "integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so")
EXPECT_SHA = "ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4"

KEYS = [
    ("0x193158->0x194024", 0x193158, 0x194024),
    ("0x193da0->0x194020", 0x193da0, 0x194020),
    ("0x193820->0x194034", 0x194034, 0x194034),
]

def run(cmd):
    return subprocess.run(cmd, check=False, capture_output=True, text=True).stdout

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--so", default=DEFAULT_SO)
    ap.add_argument("--objdump", default="aarch64-linux-gnu-objdump")
    args = ap.parse_args()
    so = args.so
    data = open(so, "rb").read()
    sha = hashlib.sha256(data).hexdigest()
    print(f"so={so}\nsize={len(data)} sha256={sha} match={sha == EXPECT_SHA}")

    print("\n[1] relocation targets of 0x193158/0x193da0/0x193820 (readelf -rW)")
    rel = run(["readelf", "-rW", so])
    for line in rel.splitlines():
        if any(a in line for a in ("0000000000193158", "0000000000193da0", "0000000000193820")):
            print("  " + line.strip())

    print("\n[2] .data initial dwords (file offset == vaddr for .data @0x194000)")
    for a in (0x194020, 0x194024, 0x194034, 0x194038, 0x19403c):
        v = struct.unpack_from("<I", data, a)[0]
        print(f"  {a:#x} = {v:#010x} (s32 {v - (1<<32) if v & 0x80000000 else v})")

    print("\n[3] key disassembly slices (objdump -d --no-show-raw-insn)")
    lo, hi = 0x17130, 0x14cdc0
    out = run([args.objdump, "-d", "--no-show-raw-insn", so])
    ins = {}
    for line in out.splitlines():
        m = re.match(r"^\s*([0-9a-f]+):\s+(.*)$", line)
        if m:
            a = int(m.group(1), 16)
            if lo <= a < hi:
                ins[a] = m.group(2).strip()
    order = sorted(ins)
    slices = [
        ("0x988c4 gate entry", 0x988c4, 0x988ec),
        ("0x988d8/0x988dc global2", 0x988d8, 0x988ec),
        ("0x98b74 ALL_DEVICE compare", 0x98b74, 0x98b98),
        ("0x94f98 v34 gate", 0x94f98, 0x94fb0),
        ("0x475c4 v34 writer", 0x475b8, 0x475d4),
        ("0x93cd8 cfg+629 gate", 0x93cd8, 0x93d20),
        ("0x98c98 cfg+628 gate", 0x98c98, 0x98cac),
        ("0x98060 latch test", 0x98060, 0x9807c),
        ("0x98640 latch-branch cfg+628/report", 0x98628, 0x98654),
        ("0x9871c latch-branch alarm", 0x9871c, 0x9874c),
        ("0x9885c cleanup->988c4", 0x9885c, 0x9888c),
        ("0xd9328 ctx getter", 0xd9328, 0xd9334),
        ("0x90f18 JNI_OnLoad head", 0x90f18, 0x91000),
    ]
    for title, a, b in slices:
        print(f"\n--- {title} [{a:#x}..{b:#x}) ---")
        for x in order:
            if a <= x < b:
                print(f"  {x:x}: {ins[x]}")

    print("\n[4] instruction scan: stores/reads of cfg offsets 628/629/640/641/642")
    pat = re.compile(r"\[x(?!29|30)\d+,\s*#(628|629|640|641|642)\]")
    for x in order:
        t = ins[x]
        m = pat.search(t)
        if m and re.search(r"^(ldrb|strb)\b", t):
            kind = "WRITE" if t.startswith("str") else "read "
            print(f"  {x:x}: {kind} {t}")

    print("\n[5] instruction scan: direct page-0x194000 refs and GOT-pointer stores")
    for x in order:
        t = ins[x]
        if "194000" in t and t.startswith("adrp"):
            print(f"  adrp @{x:x}: {t} next={ins.get(x+4,'?')}")

    print("\n[6] obfuscation/invalid-instruction census (objdump .inst/undefined)")
    bad = 0
    for line in out.splitlines():
        m = re.match(r"^\s*([0-9a-f]+):\s+(.*)$", line)
        if m and lo <= int(m.group(1), 16) < hi and (".inst" in line or "undefined" in line):
            bad += 1
    print(f"  .text decoded-word invalid/.inst count = {bad}")

if __name__ == "__main__":
    main()
