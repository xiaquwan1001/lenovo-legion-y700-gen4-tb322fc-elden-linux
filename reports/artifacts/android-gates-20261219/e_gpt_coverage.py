#!/usr/bin/env python3
"""e_gpt_coverage.py — E-GPT-COVERAGE 最小草案（只读、纯主机、无设备）。

目的：任何会写盘的动作（qdl rawprogram/patch、fastboot flash/-w/--set-active、
linux-gpt-apply 写 GPT、t2-stock-lun45.sh）之前，拿「当前设备 GPT」与「目标写入 LBA
区间 / 目标分区表」逐 LBA 求交；触及 allowlist 之外的分区、或会让现有分区块消失
⇒ FAIL（拒绝执行）。防的是 2026-12-18 `patch0.xml` 把 `userdata` 扩到盘尾吞并 `linux17`
（reports/android-linux-destroyed-20261218.md:44-57,91-97）与 11-17/11-18 同类（L3 §2.1 T2）。

口径：
  rc 0 = PASS  写入区间只落在 allowlist 分区内，且（若给目标表）不删除非 allowlist 分区
  rc 1 = FAIL  覆盖了 allowlist 之外的分区 / 删分区 / 越界
  rc 3 = SKIP  空夹具（GPF 文件缺失或 0 字节，或既无 --write-range 也无 --target-gpt）
               —— SKIP 不等于允许写：接线方必须把非 0/SKIP 都当「不放行」处理
  rc 2 = 用法/解析错误（坏表不当作空表）

本文件是草案壳：未接入 scripts/check-doctor.sh / .githooks，不读写设备。
已知未完成（TODO，见 reports/android-line-gate-drafts-20261219.md）：
  - 不直接解析 rawprogram*.xml / patch0.xml（由接线方把行展开成 --write-range）；
  - 仅对 LUN0 当前 GPT 建模（--write-range 的 lun≠0 目前记 FAIL-未建模，需接线前补齐）；
  - 不自己读设备（live GPT 由 scripts/gpt-dump.sh 之类先落盘）。
"""
import argparse
import hashlib
import os
import random
import struct
import sys
import tempfile
import zlib

SECTOR = 4096
SIG = b"EFI PART"


def parse_gpt(path):
    """返回 (entries, last_usable)。entries = [(name, first, last, type_guid)]。"""
    with open(path, "rb") as f:
        d = f.read()
    if len(d) < SECTOR + 92:
        raise ValueError("文件太短，读不到 GPT 头")
    h = d[SECTOR:SECTOR + 92]
    if h[:8] != SIG:
        raise ValueError("LBA1 不是 EFI PART")
    last_usable = struct.unpack_from("<Q", h, 48)[0]
    ent_lba = struct.unpack_from("<Q", h, 72)[0]
    nent, esz = struct.unpack_from("<II", h, 80)[0], struct.unpack_from("<I", h, 84)[0]
    if esz < 128 or nent == 0 or nent > 4096:
        raise ValueError("entries 几何非法")
    base = ent_lba * SECTOR
    entries = []
    for i in range(nent):
        e = d[base + i * esz: base + (i + 1) * esz]
        if len(e) < esz:
            break
        if e[:16] == b"\0" * 16:
            continue
        name = e[56:128].decode("utf-16-le", "replace").rstrip("\0")
        first, last = struct.unpack_from("<QQ", e, 32)
        entries.append((name, first, last, e[:16].hex()[:8]))
    return entries, last_usable


def parse_range(spec):
    parts = spec.split(":")
    if len(parts) != 3:
        raise ValueError("write-range 需要 LUN:START:END（十进制 LBA）")
    lun, start, end = (int(x, 10) for x in parts)
    if start < 0 or end < start:
        raise ValueError("write-range 区间非法")
    return lun, start, end


def evaluate(current_gpt, ranges, allow, target_gpt=None):
    """返回 (verdict, lines)。verdict ∈ PASS/FAIL/SKIP。"""
    lines = []
    if not current_gpt or not os.path.exists(current_gpt) or os.path.getsize(current_gpt) == 0:
        return "SKIP", ["SKIP 当前 GPT 缺失或为空（空夹具）"]
    entries, last_usable = parse_gpt(current_gpt)
    if not entries:
        return "SKIP", ["SKIP 当前 GPT 无分区条目（空夹具）"]
    if not ranges and not target_gpt:
        return "SKIP", ["SKIP 没有声明任何写入区间/目标表（空计划）"]
    allowset = set(x for x in allow if x)
    fails = []

    for lun, start, end in ranges:
        if lun != 0:
            # 草案未建模 LUN4 等其他 LUN 的当前表 ⇒ fail-closed
            fails.append("write-range LUN=%d 未建模（本草案只核 LUN0 当前表）" % lun)
            continue
        if end > last_usable:
            fails.append("write-range %d..%d 越过 last_usable=%d" % (start, end, last_usable))
        for name, first, last, _ in entries:
            if start <= last and first <= end:
                if name in allowset:
                    lines.append("OK   覆盖 %s %d..%d（在 allowlist）" % (name, first, last))
                else:
                    ov = min(end, last) - max(start, first) + 1
                    fails.append("覆盖冲突：写入 %d..%d 与 %s %d..%d 相交 %d 扇区（不在 allowlist）"
                                 % (start, end, name, first, last, ov))
    if target_gpt:
        if not os.path.exists(target_gpt) or os.path.getsize(target_gpt) == 0:
            fails.append("目标表缺失/为空（--target-gpt）")
        else:
            t_entries, _ = parse_gpt(target_gpt)
            tnames = set(n for n, _, _, _ in t_entries)
            for name, first, last, _ in entries:
                if name not in tnames and name not in allowset:
                    fails.append("目标表会删除现有分区 %s（%d..%d，不在 allowlist）" % (name, first, last))
    if fails:
        return "FAIL", ["FAIL " + x for x in fails] + lines
    return "PASS", lines + ["PASS 写入区间与目标表均未触及 allowlist 之外的分区"]


# ───────────────────────── selftest（合成 GPT，绝不碰设备） ─────────────────────────
def build_gpt(path, parts, last_usable=100000):
    """parts = [(name, first, last)] -> 6 扇区主表件（LBA0..5）。"""
    buf = bytearray(6 * SECTOR)
    entries = bytearray(32 * 128)
    for i, (name, first, last) in enumerate(parts):
        e = bytearray(128)
        e[0:16] = hashlib.sha256(("type-" + name).encode()).digest()[:16]
        e[16:32] = hashlib.sha256(("uniq-" + name).encode()).digest()[:16]
        struct.pack_into("<QQQ", e, 32, first, last, 0)
        nb = name.encode("utf-16-le")
        e[56:56 + len(nb)] = nb
        entries[i * 128:(i + 1) * 128] = e
    buf[2 * SECTOR:2 * SECTOR + 4096] = entries
    hdr = bytearray(92)
    hdr[0:8] = SIG
    struct.pack_into("<I", hdr, 8, 0x00010000)      # revision
    struct.pack_into("<I", hdr, 12, 92)             # header size
    struct.pack_into("<Q", hdr, 24, 1)              # current_lba
    struct.pack_into("<Q", hdr, 32, 200000)         # backup_lba
    struct.pack_into("<Q", hdr, 40, 6)              # first_usable
    struct.pack_into("<Q", hdr, 48, last_usable)    # last_usable
    hdr[56:72] = b"\x11" * 16                       # disk guid
    struct.pack_into("<Q", hdr, 72, 2)              # entry lba
    struct.pack_into("<I", hdr, 80, 32)             # n entries
    struct.pack_into("<I", hdr, 84, 128)            # entry size
    struct.pack_into("<I", hdr, 88, zlib.crc32(bytes(entries)) & 0xFFFFFFFF)
    crc = zlib.crc32(bytes(hdr)) & 0xFFFFFFFF
    struct.pack_into("<I", hdr, 16, crc)
    buf[SECTOR:SECTOR + 92] = hdr
    with open(path, "wb") as f:
        f.write(buf)
    return path


def selftest():
    d = tempfile.mkdtemp(prefix="egptcov-")
    cases = []

    cur = build_gpt(os.path.join(d, "cur.bin"),
                    [("super", 100, 199), ("userdata", 200, 599), ("linux17", 600, 999)],
                    last_usable=1200)

    cases.append(("正例-覆盖在 allowlist", "PASS",
                  evaluate(cur, [(0, 100, 199)], ["super"])))

    # 12-18 模型：userdata 扩到盘尾 200..999，只 allow userdata ⇒ 必撞 linux17
    cases.append(("反例-12-18 patch0 扩 userdata 吞 linux17", "FAIL",
                  evaluate(cur, [(0, 200, 999)], ["userdata"])))

    # 11-17/11-18 模型：目标表 = 原厂表（无 linux17）
    stock = build_gpt(os.path.join(d, "stock.bin"),
                      [("super", 100, 199), ("userdata", 200, 999)], last_usable=1200)
    cases.append(("反例-目标原厂表删 linux17", "FAIL",
                  evaluate(cur, [(0, 100, 199)], ["super"], target_gpt=stock)))

    cases.append(("正例-显式 allow linux17 才放行", "PASS",
                  evaluate(cur, [(0, 200, 999)], ["userdata", "linux17"])))

    cases.append(("反例-越界写", "FAIL",
                  evaluate(cur, [(0, 1100, 1300)], ["super"])))

    cases.append(("反例-LUN4 未建模 fail-closed", "FAIL",
                  evaluate(cur, [(4, 0, 5)], ["boot_a"])))

    empty = os.path.join(d, "empty.bin")
    open(empty, "wb").close()
    cases.append(("空夹具-空 GPT", "SKIP", evaluate(empty, [(0, 100, 199)], ["super"])))
    cases.append(("空夹具-缺文件", "SKIP", evaluate(os.path.join(d, "nope.bin"), [(0, 100, 199)], [])))
    cases.append(("空夹具-空写入计划", "SKIP", evaluate(cur, [], [])))

    bad = os.path.join(d, "bad.bin")
    with open(bad, "wb") as f:
        f.write(b"\0" * 8192)
    try:
        evaluate(bad, [(0, 0, 10)], [])
        cases.append(("坏表-非 GPT 必须报错", "ERROR", ("ok", ["未抛错"])))
    except ValueError:
        cases.append(("坏表-非 GPT 必须报错", "error", ("error", ["raised ValueError"])))

    failed = 0
    for name, want, (got, lines) in cases:
        ok = (got == want)
        print("  [%s] %-38s expect=%-4s got=%-4s" % ("ok" if ok else "FAIL", name, want, got))
        for l in lines[:3]:
            print("         %s" % l)
        if not ok:
            failed += 1
    if failed:
        print("SELFTEST FAIL: %d case(s)" % failed)
        return 1
    print("SELFTEST OK: %d cases (good=PASS bad=FAIL empty=SKIP)" % len(cases))
    return 0


def main():
    ap = argparse.ArgumentParser(description="E-GPT-COVERAGE 草案：写前 LBA 覆盖比对")
    ap.add_argument("--current-gpt", help="当前 LUN0 GPT 主表 dump（LBA0..5）")
    ap.add_argument("--write-range", action="append", default=[],
                    metavar="LUN:START:END", help="目标写入 LBA 区间（可重复）")
    ap.add_argument("--allow", default="", help="允许被覆盖/删除的分区 label，逗号分隔")
    ap.add_argument("--target-gpt", help="目标分区表（可选）：用于检出「删现有分区」")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if not a.current_gpt:
        print("用法：--current-gpt FILE --write-range LUN:S:E [--allow L1,L2] [--target-gpt FILE] | --selftest")
        return 2
    try:
        ranges = [parse_range(x) for x in a.write_range]
        verdict, lines = evaluate(a.current_gpt, ranges, a.allow.split(","), a.target_gpt)
    except Exception as ex:
        print("ERROR %s" % ex)
        return 2
    for l in lines:
        print(l)
    return {"PASS": 0, "FAIL": 1, "SKIP": 3}[verdict]


if __name__ == "__main__":
    sys.exit(main())
