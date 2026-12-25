#!/usr/bin/env python3
"""elden-gpt-guard.py — LUN0 分区表护栏（Denial + Limbus 最小安卓布局）。

为什么存在（2026-12-18）：
  * 12-18 安卓恢复会话全量线刷把 LUN0 GPT 换回原厂 16 项（userdata 扩到盘尾）并覆盖
    了当时的 linux17 根（device/reports/android-linux-destroyed-20261218.md）。
  * 现布局（droidloom/archive/20261219-denial-line/denial-layout-20261218.md）在 LUN0 保留最小安卓集 + `denial`(386.11 GiB)
    + 尾部 `pstoreblk`，共 16 项；canonical 表在 device/assets/gpt-denial-limbus64/（SHA256SUMS 固定）。
  * 本脚本 = 机检护栏：把设备读回的 LUN0 主/备表与 canonical 逐字节比对；不一致就非零退出，
    并列出「缺了谁/多了谁/几何变了」；`--restore` 用 linux-gpt-apply.sh 写回 canonical。

判据（三态）：
  0 = PASS      主/备表与 canonical 逐字节一致（SHA256 同）
  1 = DRIFT     可解析，但与 canonical 有差异（列出 missing/added/changed）
  2 = ERROR     读不到/长度不对/CRC 坏/参数错（不当作 PASS）

用法：
  Android/scripts/elden-gpt-guard.py --self-test
  Android/scripts/elden-gpt-guard.py check --main F --backup F
  Android/scripts/elden-gpt-guard.py check --edl [--enter-edl] [--serial SN]
  Android/scripts/elden-gpt-guard.py list --main F
  Android/scripts/elden-gpt-guard.py restore --enter-edl --apply
"""
import argparse
import hashlib
import importlib.util
import os
import shutil
import subprocess
import sys
import shutil
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CANON_DIR = os.path.join(ROOT, "device", "assets", "gpt-denial-limbus64")
SECTOR = 4096
LOADER_DEFAULT = os.environ.get("LOADER") or os.path.join(ROOT, "device", "backup", "fw", "tb322fc-edl", "xbl_s_devprg_ns.melf")
QDL_DEFAULT = os.environ.get("QDL") or shutil.which("qdl") or ""


def load_gptsurg():
    p = os.path.join(HERE, "gpt-surgery-tb322fc.py")
    spec = importlib.util.spec_from_file_location("gptsurg", p)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def sha(b):
    return hashlib.sha256(b).hexdigest()


def canon_paths(cdir):
    return (os.path.join(cdir, "gpt0_main0.bin"),
            os.path.join(cdir, "gpt0_backup0.bin"))


def load_canonical(cdir):
    mp, bp = canon_paths(cdir)
    if not (os.path.isfile(mp) and os.path.isfile(bp)):
        raise FileNotFoundError(f"canonical GPT 缺失：{mp} / {bp}")
    main = open(mp, "rb").read()
    back = open(bp, "rb").read()
    sums = {}
    sp = os.path.join(cdir, "SHA256SUMS")
    if os.path.isfile(sp):
        for line in open(sp):
            parts = line.split()
            if len(parts) == 2:
                sums[os.path.basename(parts[1])] = parts[0]
        for name, data in (("gpt0_main0.bin", main), ("gpt0_backup0.bin", back)):
            if name in sums and sums[name] != sha(data):
                raise ValueError(f"canonical SHA256SUMS 不匹配：{name}")
    return main, back


def parse_table(main, back):
    """返回 (entries_main, entries_back, note) 或抛 ValueError（不可信读回）。"""
    g = load_gptsurg()
    if len(main) < 6 * SECTOR:
        raise ValueError(f"主表长度不足（{len(main)} B < {6*SECTOR}）")
    hdr = g.parse_header(main, SECTOR)
    if not g.check_header_crc(hdr):
        raise ValueError("主表头 CRC 无效")
    if len(back) < 4 * SECTOR + 92:
        raise ValueError(f"备表长度不足（{len(back)} B）")
    bh = g.parse_header(back, 4 * SECTOR)
    if not g.check_header_crc(bh):
        raise ValueError("备表头 CRC 无效")
    import binascii
    # 主表镜像里条目在 LBA ent_lba；备表镜像（20 KiB）里条目固定从偏移 0 开始、头在 4*SECTOR
    for tag, buf, base, h in (("主表", main, hdr["ent_lba"] * SECTOR, hdr),
                              ("备表", back, 0, bh)):
        blk = buf[base: base + h["nents"] * h["entsz"]]
        if len(blk) != h["nents"] * h["entsz"]:
            raise ValueError(f"{tag} 条目区不完整")
        if (binascii.crc32(blk) & 0xFFFFFFFF) != h["entries_crc"]:
            raise ValueError(f"{tag} 条目 CRC 无效")
    em = g.parse_entries(main, hdr["ent_lba"], hdr["nents"], hdr["entsz"])
    eb = g.parse_entries(back, 0, bh["nents"], bh["entsz"])
    return [e for e in em if e], [e for e in eb if e], hdr, bh


def fmt_entries(ents):
    return {e["name"]: (e["first"], e["last"], str(e["type"]), str(e["part_guid"]),
                         e["flags"]) for e in ents}


def check_bytes(main, back, cdir=CANON_DIR):
    """返回 (rc, lines)。0 PASS / 1 DRIFT / 2 ERROR。"""
    lines = []
    try:
        cmain, cback = load_canonical(cdir)
    except Exception as e:
        return 2, [f"ERROR canonical: {e}"]
    if main is None or back is None:
        return 2, ["ERROR 缺主表或备表读回"]
    try:
        me, be, hdr, bh = parse_table(main, back)
        cme, cbe, chdr, cbh = parse_table(cmain, cback)
    except Exception as e:
        return 2, [f"ERROR 读回不可信：{e}"]

    lines.append(f"主表 sha={sha(main)}" + ("  == canonical" if sha(main) == sha(cmain) else "  != canonical"))
    lines.append(f"备表 sha={sha(back)}" + ("  == canonical" if sha(back) == sha(cback) else "  != canonical"))
    if sha(main) == sha(cmain) and sha(back) == sha(cback):
        lines.append(f"PASS：LUN0 主/备表与 canonical 逐字节一致（{len(me)} 项）")
        return 0, lines

    # 允许「主表对但备表旧」这类：按条目 diff 报告
    cm, cb = fmt_entries(cme), fmt_entries(cbe)
    m, b = fmt_entries(me), fmt_entries(be)
    for tag, cand, want in (("主表", m, cm), ("备表", b, cb)):
        miss = sorted(set(want) - set(cand))
        add = sorted(set(cand) - set(want))
        chg = []
        for n in sorted(set(cand) & set(want)):
            if cand[n] != want[n]:
                if cand[n][:2] != want[n][:2]:
                    chg.append(f"{n}: {cand[n][0]}..{cand[n][1]} -> {want[n][0]}..{want[n][1]}")
                else:
                    chg.append(f"{n}: type/guid/flags 不同")
        if miss:
            lines.append(f"{tag} missing({len(miss)}): {', '.join(miss)}")
        if add:
            lines.append(f"{tag} extra({len(add)}): {', '.join(add)}")
        if chg:
            lines.append(f"{tag} changed({len(chg)}): " + "; ".join(chg))
        if not (miss or add or chg):
            lines.append(f"{tag} 条目集合一致，但字节/头元数据不同（可能 CRC/头字段/条目顺序差异）")
    lines.append("DRIFT：LUN0 分区表已偏离 canonical（Denial 护栏报警）")
    return 1, lines


def find_loader():
    if os.path.isfile(LOADER_DEFAULT):
        return LOADER_DEFAULT
    alt = os.path.join(ROOT, "device", "backup", "official-rom-15.10.259", "xbl_s_devprg_ns.melf")
    return alt


def read_edl(enter_edl=False, serial=None, main_out=None, back_out=None):
    serial = serial or os.environ.get("ELDEN_SERIAL") or ""
    qdl = os.environ.get("QDL", QDL_DEFAULT)
    loader = os.environ.get("LOADER", find_loader())
    if not qdl or not os.access(qdl, os.X_OK):
        raise RuntimeError(f"qdl 不可执行：{qdl or '（设 QDL= 或放进 PATH）'}")
    if not os.path.isfile(loader):
        raise RuntimeError(f"loader 不存在：{loader}")
    if enter_edl:
        fb = ["fastboot"] + (["-s", serial] if serial else []) + ["oem", "edl"]
        r = subprocess.run(["timeout", "-k", "5", "20"] + fb, capture_output=True, text=True)
        if r.returncode != 0:
            raise RuntimeError(f"fastboot oem edl 失败 rc={r.returncode}: {r.stderr.strip()}")
        import time
        for _ in range(12):
            time.sleep(1)
            l = subprocess.run(["lsusb"], capture_output=True, text=True)
            if "05c6:9008" in l.stdout:
                break
        else:
            raise RuntimeError("等不到 EDL 9008")
    # canonical backup_lba 123871231 -> 备表 entries 起点 123871227，读 5 扇区（entries 4 + header 1）
    main_f = main_out or tempfile.mktemp(suffix=".main0.bin")
    back_f = back_out or tempfile.mktemp(suffix=".backup0.bin")
    cmd = ["timeout", "-k", "10", "120", qdl, "-s", "ufs", "-R", loader,
           "read", "0/0+6", main_f, "read", "0/123871227+5", back_f]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"qdl read 失败 rc={r.returncode}: {r.stdout[-300:]} {r.stderr[-300:]}")
    return open(main_f, "rb").read(), open(back_f, "rb").read()


def cmd_check(a):
    if a.edl:
        try:
            main, back = read_edl(enter_edl=a.enter_edl, serial=a.serial)
        except Exception as e:
            print(f"ERROR EDL 读回失败：{e}", file=sys.stderr)
            return 2
    else:
        if not (a.main and a.backup):
            print("ERROR 需要 --main/--backup 或 --edl", file=sys.stderr)
            return 2
        try:
            main = open(a.main, "rb").read()
            back = open(a.backup, "rb").read()
        except Exception as e:
            print(f"ERROR 读文件失败：{e}", file=sys.stderr)
            return 2
    rc, lines = check_bytes(main, back, a.canonical)
    for l in lines:
        print(l)
    return rc


def cmd_list(a):
    g = load_gptsurg()
    main = open(a.main, "rb").read()
    hdr = g.parse_header(main, SECTOR)
    ents = g.parse_entries(main, hdr["ent_lba"], hdr["nents"], hdr["entsz"])
    print(f"nents={hdr['nents']} first_usable={hdr['first_usable']} last_usable={hdr['last_usable']} sha={sha(main)}")
    for e in ents:
        if e:
            print(f"  [{e['idx']:2d}] {e['name']:18s} {e['first']:>10d}..{e['last']:<10d} "
                  f"({(e['last']-e['first']+1)*SECTOR/2**30:.3f} GiB) flags={e['flags']:#x}")
    return 0


def cmd_restore(a):
    mp, bp = canon_paths(a.canonical)
    cmd = [os.path.join(HERE, "linux-gpt-apply.sh"), "--lun", "0", "--gpt", mp, "--backup", bp]
    if a.enter_edl:
        cmd.append("--enter-edl")
    cmd.append("--apply" if a.apply else "--dry-run")
    print("+", " ".join(cmd))
    return subprocess.run(cmd).returncode


def self_test(cdir=CANON_DIR):
    import binascii
    ok = True
    cmain, cback = load_canonical(cdir)
    g = load_gptsurg()
    cases = []
    # 正例
    cases.append(("canonical", 0, cmain, cback))

    # 构造「合法但漂移」的表：删掉 pstoreblk 并重算 CRC（模拟 stock GPT 覆盖后的读回）
    def valid_drop_pstore(buf, is_backup):
        hdr = g.parse_header(buf, 4 * SECTOR if is_backup else SECTOR)
        base = 0 if is_backup else hdr["ent_lba"] * SECTOR
        ents = g.parse_entries(buf, 0 if is_backup else hdr["ent_lba"], hdr["nents"], hdr["entsz"])
        blk = bytearray(hdr["nents"] * hdr["entsz"])
        for e in ents:
            if e and e["name"] != "pstoreblk":
                blk[e["idx"] * hdr["entsz"]:(e["idx"] + 1) * hdr["entsz"]] = e["raw"]
        crc = binascii.crc32(bytes(blk)) & 0xFFFFFFFF
        out = bytearray(buf)
        out[base: base + len(blk)] = blk
        if is_backup:
            out[4 * SECTOR:4 * SECTOR + 92] = g.build_primary_header(
                hdr["cur_lba"], 1, hdr["first_usable"], hdr["last_usable"], hdr["disk_guid"],
                hdr["ent_lba"], hdr["nents"], hdr["entsz"], crc)
        else:
            out[SECTOR:SECTOR + 92] = g.build_primary_header(
                hdr["cur_lba"], hdr["backup_lba"], hdr["first_usable"], hdr["last_usable"],
                hdr["disk_guid"], hdr["ent_lba"], hdr["nents"], hdr["entsz"], crc)
        return bytes(out)

    drift_m = valid_drop_pstore(cmain, False)
    drift_b = valid_drop_pstore(cback, True)
    cases.append(("drop-pstoreblk", 1, drift_m, drift_b))
    cases.append(("main-only-drift", 1, drift_m, cback))

    # 阴性：篡改 entry 但不重算 CRC → ERROR（读回不可信，不判 PASS/DRIFT）
    bad = bytearray(cmain)
    hdr = g.parse_header(bytes(bad), SECTOR)
    ents = g.parse_entries(bytes(bad), hdr["ent_lba"], hdr["nents"], hdr["entsz"])
    di = next(e for e in ents if e and e["name"] == "denial")
    import struct
    off = hdr["ent_lba"] * SECTOR + di["idx"] * 128 + 40
    struct.pack_into("<Q", bad, off, di["last"] - 1)
    cases.append(("bad-entries-crc", 2, bytes(bad), cback))
    # 空/截断 → ERROR
    cases.append(("empty", 2, b"", b""))
    cases.append(("truncated", 2, cmain[:100], cback[:100]))
    for name, want, m, b in cases:
        rc, lines = check_bytes(m, b, cdir)
        good = (rc == want)
        ok &= good
        print(f"[selftest] {name:22s} want={want} got={rc} {'OK' if good else 'FAIL'} :: {lines[-1] if lines else ''}")
    print("selftest:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--canonical", default=CANON_DIR)
    sub = ap.add_subparsers(dest="cmd")

    c = sub.add_parser("check")
    c.add_argument("--main")
    c.add_argument("--backup")
    c.add_argument("--edl", action="store_true")
    c.add_argument("--enter-edl", action="store_true")
    c.add_argument("--serial", default=os.environ.get("ELDEN_SERIAL") or "")
    c.add_argument("--canonical", default=None)

    l = sub.add_parser("list")
    l.add_argument("--main", required=True)

    r = sub.add_parser("restore")
    r.add_argument("--enter-edl", action="store_true")
    r.add_argument("--apply", action="store_true")
    r.add_argument("--canonical", default=None)

    a = ap.parse_args()
    if a.self_test:
        return self_test(a.canonical)
    if a.cmd == "check":
        if a.canonical is None:
            a.canonical = CANON_DIR
        return cmd_check(a)
    if a.cmd == "list":
        return cmd_list(a)
    if a.cmd == "restore":
        if a.canonical is None:
            a.canonical = CANON_DIR
        return cmd_restore(a)
    ap.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())
