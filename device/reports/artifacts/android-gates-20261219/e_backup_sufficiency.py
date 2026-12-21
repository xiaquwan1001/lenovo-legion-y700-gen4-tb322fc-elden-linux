#!/usr/bin/env python3
"""e_backup_sufficiency.py — E-BACKUP-SUFFICIENCY 最小草案（只读、纯主机）。

目的：写盘前核对「将被覆盖的分区」是否都有**本体**备份（路径存在 + 字节数 ≥ 分区大小
+ sha256 匹配），或有人工 waiver（必须写理由 + 批准人）。只备份 GPT 表不算充分。
防的是 2026-12-18 只备份 6 LUN GPT（12 件/约 270 KiB）、未备份 `linux17` 本体，
193 GiB 被 mke2fs 覆盖后只能重建（reports/android-linux-destroyed-20261218.md:13,98-103；
RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:313-314）。

口径（夹具语法）：
  --current-gpt FILE          当前 LUN0 GPT 主表 dump（同 e_gpt_coverage.py）
  --write-range LUN:S:E       计划写入区间（可重复）；与当前 GPT 求交得到受影响分区
  --manifest TSV              partition<TAB>path<TAB>bytes<TAB>sha256（每分区一行）
  --waiver TSV                partition<TAB>reason<TAB>approver（每行必须三段非空）
  rc 0 = PASS（每个受影响分区都有充分备份或有效 waiver）
  rc 1 = FAIL（缺备份 / 字节不足 / sha 不符 / 覆盖性分区无备份 / waiver 缺字段）
  rc 3 = SKIP（空夹具：当前 GPT 缺失或 0 字节、或无写入区间/无受影响分区）
  rc 2 = 用法/解析错误

草案壳未完成（TODO）：
  - 未实现自动挑选备份路径/可用空间核对（调用方给 manifest；193 GiB 放不下本身就该 FAIL/停手）；
  - 大文件 sha256 未走 O_DIRECT（正式接线应调 scripts/odirect-sha.py，PITFALLS #513）；
  - 未接 check-doctor / .githooks / 任何刷写脚本。
"""
import argparse
import hashlib
import os
import struct
import sys
import tempfile

SECTOR = 4096
SIG = b"EFI PART"


def parse_gpt(path):
    with open(path, "rb") as f:
        d = f.read()
    if len(d) < SECTOR + 92:
        raise ValueError("文件太短，读不到 GPT 头")
    h = d[SECTOR:SECTOR + 92]
    if h[:8] != SIG:
        raise ValueError("LBA1 不是 EFI PART")
    ent_lba = struct.unpack_from("<Q", h, 72)[0]
    nent = struct.unpack_from("<I", h, 80)[0]
    esz = struct.unpack_from("<I", h, 84)[0]
    if esz < 128 or nent == 0 or nent > 4096:
        raise ValueError("entries 几何非法")
    base = ent_lba * SECTOR
    out = []
    for i in range(nent):
        e = d[base + i * esz: base + (i + 1) * esz]
        if len(e) < esz:
            break
        if e[:16] == b"\0" * 16:
            continue
        name = e[56:128].decode("utf-16-le", "replace").rstrip("\0")
        first, last = struct.unpack_from("<QQ", e, 32)
        out.append((name, first, last))
    return out


def parse_range(spec):
    p = spec.split(":")
    if len(p) != 3:
        raise ValueError("write-range 需要 LUN:START:END")
    return tuple(int(x, 10) for x in p)


def read_tsv(path):
    rows = []
    if not path or not os.path.exists(path) or os.path.getsize(path) == 0:
        return rows
    for ln, line in enumerate(open(path, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        rows.append((ln, line.split("\t")))
    return rows


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def evaluate(current_gpt, ranges, manifest_path, waiver_path):
    lines, fails = [], []
    if not current_gpt or not os.path.exists(current_gpt) or os.path.getsize(current_gpt) == 0:
        return "SKIP", ["SKIP 当前 GPT 缺失或为空（空夹具）"]
    if not ranges:
        return "SKIP", ["SKIP 没有声明写入区间（空计划）"]
    entries = parse_gpt(current_gpt)
    if not entries:
        return "SKIP", ["SKIP 当前 GPT 无分区条目（空夹具）"]

    affected = {}
    for lun, start, end in ranges:
        if lun != 0:
            fails.append("write-range LUN=%d 未建模（只核 LUN0）" % lun)
            continue
        for name, first, last in entries:
            if start <= last and first <= end:
                affected[name] = (first, last)
    if not affected and not fails:
        return "SKIP", ["SKIP 写入区间不落在任何现有分区内（无需本体备份）"]

    manifest = {}
    for ln, cols in read_tsv(manifest_path):
        if len(cols) < 4:
            fails.append("manifest 第 %d 行字段 <4" % ln)
            continue
        manifest[cols[0]] = {"path": cols[1], "bytes": cols[2], "sha": cols[3].strip(),
                             "line": ln}
    waivers = {}
    for ln, cols in read_tsv(waiver_path):
        if len(cols) < 3 or not cols[1].strip() or not cols[2].strip():
            fails.append("waiver 第 %d 行缺 reason/approver（不允许空字段豁免）" % ln)
            continue
        waivers[cols[0]] = {"reason": cols[1], "approver": cols[2], "line": ln}

    for name in sorted(affected):
        first, last = affected[name]
        need = (last - first + 1) * SECTOR
        if name in waivers:
            lines.append("OK   %s：waiver（%s / approver=%s）"
                         % (name, waivers[name]["reason"], waivers[name]["approver"]))
            continue
        if name not in manifest:
            fails.append("缺本体备份：%s（%d..%d，%d B）既无 manifest 也无 waiver"
                         % (name, first, last, need))
            continue
        m = manifest[name]
        p = m["path"]
        if not os.path.isfile(p):
            fails.append("备份件不存在：%s → %s" % (name, p))
            continue
        got_sz = os.path.getsize(p)
        try:
            want_sz = int(m["bytes"])
        except ValueError:
            fails.append("manifest 第 %d 行 bytes 非整数：%r" % (m["line"], m["bytes"]))
            continue
        before = len(fails)
        if got_sz != want_sz:
            fails.append("备份件字节数与 manifest 不符：%s file=%d manifest=%d" % (name, got_sz, want_sz))
        if got_sz < need:
            fails.append("备份容量不足：%s 备份 %d B < 分区 %d B" % (name, got_sz, need))
        real = ""
        if len(m["sha"]) != 64:
            fails.append("manifest 第 %d 行 sha256 非 64 位：%r" % (m["line"], m["sha"]))
        else:
            real = sha256_file(p)
            if real != m["sha"].lower():
                fails.append("备份件 sha256 不符：%s manifest=%s actual=%s"
                             % (name, m["sha"][:12], real[:12]))
        if len(fails) == before:
            lines.append("OK   %s 本体备份 %d B ≥ 分区 %d B，sha=%s…"
                         % (name, got_sz, need, real[:12]))
    if fails:
        return "FAIL", ["FAIL " + x for x in fails] + lines
    return "PASS", lines + ["PASS 所有将被覆盖的分区均有充分备份或带理由 waiver"]


# ───────────────────────── selftest ─────────────────────────
def build_gpt(path, parts):
    buf = bytearray(6 * SECTOR)
    entries = bytearray(32 * 128)
    for i, (name, first, last) in enumerate(parts):
        e = bytearray(128)
        e[0:16] = hashlib.sha256(("t-" + name).encode()).digest()[:16]
        e[16:32] = hashlib.sha256(("u-" + name).encode()).digest()[:16]
        struct.pack_into("<QQQ", e, 32, first, last, 0)
        nb = name.encode("utf-16-le")
        e[56:56 + len(nb)] = nb
        entries[i * 128:(i + 1) * 128] = e
    buf[2 * SECTOR:2 * SECTOR + 4096] = entries
    hdr = bytearray(92)
    hdr[0:8] = SIG
    struct.pack_into("<I", hdr, 8, 0x00010000)
    struct.pack_into("<I", hdr, 12, 92)
    struct.pack_into("<Q", hdr, 24, 1)
    struct.pack_into("<Q", hdr, 32, 300000)
    struct.pack_into("<Q", hdr, 40, 6)
    struct.pack_into("<Q", hdr, 48, 100000)
    hdr[56:72] = b"\x22" * 16
    struct.pack_into("<Q", hdr, 72, 2)
    struct.pack_into("<I", hdr, 80, 32)
    struct.pack_into("<I", hdr, 84, 128)
    import zlib
    struct.pack_into("<I", hdr, 88, zlib.crc32(bytes(entries)) & 0xFFFFFFFF)
    struct.pack_into("<I", hdr, 16, zlib.crc32(bytes(hdr)) & 0xFFFFFFFF)
    buf[SECTOR:SECTOR + 92] = hdr
    with open(path, "wb") as f:
        f.write(buf)
    return path


def selftest():
    d = tempfile.mkdtemp(prefix="ebackup-")
    cur = build_gpt(os.path.join(d, "cur.bin"),
                    [("super", 100, 109), ("userdata", 200, 299), ("linux17", 300, 399)])
    # 分区大小：10 扇区=40960 B；linux17 100 扇区=409600 B
    sup = os.path.join(d, "super.bak")
    with open(sup, "wb") as f:
        f.write(b"S" * (10 * SECTOR))
    sh = hashlib.sha256(b"S" * (10 * SECTOR)).hexdigest()
    man_ok = os.path.join(d, "manifest.tsv")
    with open(man_ok, "w") as f:
        f.write("super\t%s\t%d\t%s\n" % (sup, 10 * SECTOR, sh))

    lin = os.path.join(d, "linux17.bak")
    with open(lin, "wb") as f:
        f.write(b"L" * (100 * SECTOR))
    lh = hashlib.sha256(b"L" * (100 * SECTOR)).hexdigest()
    man_lin = os.path.join(d, "manifest_lin.tsv")
    with open(man_lin, "w") as f:
        f.write("super\t%s\t%d\t%s\n" % (sup, 10 * SECTOR, sh))
        f.write("linux17\t%s\t%d\t%s\n" % (lin, 100 * SECTOR, lh))

    short = os.path.join(d, "short.bak")
    with open(short, "wb") as f:
        f.write(b"S" * 100)
    man_short = os.path.join(d, "manifest_short.tsv")
    with open(man_short, "w") as f:
        f.write("super\t%s\t100\t%s\n" % (short, hashlib.sha256(b"S" * 100).hexdigest()))

    man_badsha = os.path.join(d, "manifest_badsha.tsv")
    with open(man_badsha, "w") as f:
        f.write("super\t%s\t%d\t%s\n" % (sup, 10 * SECTOR, "0" * 64))

    waive_ok = os.path.join(d, "waive_ok.tsv")
    with open(waive_ok, "w") as f:
        f.write("linux17\t用户批准不备份（重建）\txuqianhui\n")
    waive_bad = os.path.join(d, "waive_bad.tsv")
    with open(waive_bad, "w") as f:
        f.write("linux17\t\t\n")

    empty = os.path.join(d, "empty.bin")
    open(empty, "wb").close()
    man_empty = os.path.join(d, "empty.tsv")
    open(man_empty, "w").close()

    cases = [
        ("正例-super 覆盖有本体备份", "PASS",
         evaluate(cur, [(0, 100, 109)], man_ok, None)),
        ("反例-12-18 只备份 GPT 无 linux17 本体", "FAIL",
         evaluate(cur, [(0, 200, 399)], man_ok, None)),
        ("正例-linux17 有本体备份 + super 有备份", "PASS",
         evaluate(cur, [(0, 100, 109), (0, 300, 399)], man_lin, None)),
        ("反例-备份字节不足", "FAIL",
         evaluate(cur, [(0, 100, 109)], man_short, None)),
        ("反例-sha256 不符", "FAIL",
         evaluate(cur, [(0, 100, 109)], man_badsha, None)),
        ("正例-带理由 waiver", "PASS",
         evaluate(cur, [(0, 300, 399)], man_ok, waive_ok)),
        ("反例-空字段 waiver 不算豁免", "FAIL",
         evaluate(cur, [(0, 300, 399)], man_ok, waive_bad)),
        ("空夹具-空 GPT", "SKIP", evaluate(empty, [(0, 100, 109)], man_ok, None)),
        ("空夹具-空计划", "SKIP", evaluate(cur, [], man_empty, None)),
        ("SKIP-写入区间不落任何分区", "SKIP", evaluate(cur, [(0, 50, 60)], man_empty, None)),
    ]
    failed = 0
    for name, want, (got, lines) in cases:
        ok = got == want
        print("  [%s] %-40s expect=%-4s got=%-4s" % ("ok" if ok else "FAIL", name, want, got))
        for l in lines[:2]:
            print("         %s" % l)
        if not ok:
            failed += 1
    if failed:
        print("SELFTEST FAIL: %d case(s)" % failed)
        return 1
    print("SELFTEST OK: %d cases (good=PASS bad=FAIL empty=SKIP)" % len(cases))
    return 0


def main():
    ap = argparse.ArgumentParser(description="E-BACKUP-SUFFICIENCY 草案")
    ap.add_argument("--current-gpt")
    ap.add_argument("--write-range", action="append", default=[])
    ap.add_argument("--manifest")
    ap.add_argument("--waiver")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.current_gpt:
        print("用法：--current-gpt FILE --write-range LUN:S:E [--manifest TSV] [--waiver TSV] | --selftest")
        return 2
    try:
        ranges = [parse_range(x) for x in a.write_range]
        verdict, lines = evaluate(a.current_gpt, ranges, a.manifest, a.waiver)
    except Exception as ex:
        print("ERROR %s" % ex)
        return 2
    for l in lines:
        print(l)
    return {"PASS": 0, "FAIL": 1, "SKIP": 3}[verdict]


if __name__ == "__main__":
    sys.exit(main())
