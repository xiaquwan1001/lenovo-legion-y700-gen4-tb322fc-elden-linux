#!/usr/bin/env python3
"""make-stock-guarded-xml.py — 生成「护栏版」原厂 LUN0 刷写 XML（不写 GPT、不 patch DISK）。

背景（2026-12-18）：
  12-18 事故 = 原厂全量线刷 `rawprogram_save_persist_unsparse0.xml` + `patch0.xml` 把
  LUN0 GPT 换回原厂 16 项（`gpt_main0.bin`/`gpt_backup0.bin` + `patch0` 把第 15 项
  userdata 的 last_lba 改成 `NUM_DISK_SECTORS-6`），吞掉当时 `linux17`。
  现布局（device/docs/DEVICE/gpt-denial-limbus64/）在 LUN0 保留最小安卓集 + `denial`(386.11 GiB)
  + 尾部 `pstoreblk`；原厂 rawprogram 的数据写入点（super/vbmeta_system/metadata/userdata）
  全在保留区内，**不碰 denial/pstoreblk**。所以：
    * 去掉 `gpt_main0.bin`/`gpt_backup0.bin`（label PrimaryGPT/BackupGPT）两条 program；
    * 去掉 `patch0.xml`（它全是 GPT/DISK 头 patch；不写 GPT 就不需要，留着反而会改坏我们的表）；
    * 剩余每条 program 的范围必须完全落在 canonical 表中「非 denial、非 pstoreblk」的某个分区内。
  ⇒ 原厂数据照刷、GPT 不动、denial 区间永不触碰。

用法：
  device/scripts/make-stock-guarded-xml.py --stock-xml <rawprogram0.xml> --patch-xml <patch0.xml> \
      --out-dir DIR [--canonical DIR]
  产出：DIR/rawprogram0.guarded.xml、DIR/patch0.guarded.xml
  --self-test：内置正/负夹具（好样本必过；越界 program 必拒；非 GPT patch 必拒）
退出码：0 生成成功；2 校验失败/参数错；1 自测失败。
"""
import argparse
import os
import re
import sys
import importlib.util

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CANON_DIR = os.path.join(ROOT, "device", "docs", "DEVICE", "gpt-denial-limbus64")
SECTOR = 4096

PROG_RE = re.compile(r"<program\b([^>]*)/?>")
ATTR_RE = re.compile(r'([A-Za-z0-9_]+)="([^"]*)"')
PATCH_RE = re.compile(r"<patch\b([^>]*)/?>")
GPT_FILES = {"gpt_main0.bin", "gpt_backup0.bin"}
GPT_LABELS = {"PrimaryGPT", "BackupGPT"}


def load_gptsurg():
    p = os.path.join(HERE, "gpt-surgery-tb322fc.py")
    spec = importlib.util.spec_from_file_location("gptsurg", p)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def load_allowed(cdir=CANON_DIR):
    """返回 (all_partitions, protected) ; all = [(name, first, last)]。"""
    g = load_gptsurg()
    mp = os.path.join(cdir, "gpt0_main0.bin")
    main = open(mp, "rb").read()
    hdr = g.parse_header(main, SECTOR)
    if not g.check_header_crc(hdr):
        sys.exit(f"✗ canonical 主表头 CRC 坏：{mp}")
    ents = [e for e in g.parse_entries(main, hdr["ent_lba"], hdr["nents"], hdr["entsz"]) if e]
    parts = [(e["name"], e["first"], e["last"]) for e in ents]
    protected = {"denial", "pstoreblk"}
    return parts, protected


def find_owner(parts, s, e):
    for name, f, l in parts:
        if f <= s and e <= l:
            return name
    return None


def guard_rawprogram(raw_text, parts, protected):
    """返回 (out_text, kept, stripped, errors)。"""
    out_lines, kept, stripped, errors = [], 0, 0, []
    for ln in raw_text.splitlines(keepends=True):
        if "<program" not in ln:
            out_lines.append(ln)
            continue
        m = PROG_RE.search(ln)
        if not m:
            errors.append(f"无法解析 program 行：{ln.strip()[:120]}")
            continue
        attrs = dict(ATTR_RE.findall(m.group(1)))
        fn = attrs.get("filename", "")
        label = attrs.get("label", "")
        if fn in GPT_FILES or label in GPT_LABELS:
            stripped += 1
            continue
        if not fn:
            # 原厂 rawprogram 里 filename="" = 不写的占位条目（rawdump/pstoredump/proinfo 等），qdl 跳过
            kept += 1
            out_lines.append(ln)
            continue
        try:
            start = int(attrs["start_sector"])
            num = int(attrs["num_partition_sectors"])
        except Exception as ex:
            errors.append(f"program 缺 start_sector/num_partition_sectors（{label or fn}）：{ex}")
            continue
        end = start + num - 1
        owner = find_owner(parts, start, end)
        if owner is None:
            errors.append(f"program {label or fn} [{start}..{end}] 不在任何 canonical 分区内（越界/未知）")
            continue
        if owner in protected:
            errors.append(f"program {label or fn} [{start}..{end}] 落入受保护分区 {owner}！拒绝")
            continue
        if label and label in [p[0] for p in parts] and label != owner:
            errors.append(f"program label={label} 与几何归属 {owner} 不一致（[{start}..{end}]）")
            continue
        kept += 1
        out_lines.append(ln)
    return "".join(out_lines), kept, stripped, errors


def guard_patch(patch_text):
    """patch0.xml 只允许 GPT/DISK 相关 patch；全部丢弃。返回 (empty_patch_xml, dropped, errors)。"""
    dropped, errors = 0, []
    for ln in patch_text.splitlines():
        m = PATCH_RE.search(ln)
        if not m:
            if re.search(r"<patch\b", ln):
                errors.append(f"无法解析 patch 行：{ln.strip()[:120]}")
            continue
        if not m:
            errors.append(f"无法解析 patch 行：{ln.strip()[:120]}")
            continue
        attrs = dict(ATTR_RE.findall(m.group(1)))
        fn = attrs.get("filename", "")
        # 原厂 patch0 只应针对 gpt_main0/gpt_backup0/DISK（GPT 头/条目）；出现别的文件名说明包变了，拒绝盲删
        if fn not in GPT_FILES | {"DISK"}:
            errors.append(f"patch0 出现非 GPT 目标 filename={fn!r}，不确定语义，拒绝生成")
        dropped += 1
    return '<?xml version="1.0" ?>\n<patches>\n</patches>\n', dropped, errors


def generate(stock_xml, patch_xml, out_dir, cdir=CANON_DIR):
    parts, protected = load_allowed(cdir)
    raw = open(stock_xml, encoding="utf-8").read()
    pat = open(patch_xml, encoding="utf-8").read()
    out_raw, kept, stripped, errs = guard_rawprogram(raw, parts, protected)
    out_pat, dropped, perrs = guard_patch(pat)
    errs += perrs
    if errs:
        print("✗ 护栏 XML 生成被拒：", file=sys.stderr)
        for e in errs:
            print("  - " + e, file=sys.stderr)
        return 2, None
    os.makedirs(out_dir, exist_ok=True)
    rp = os.path.join(out_dir, "rawprogram0.guarded.xml")
    pp = os.path.join(out_dir, "patch0.guarded.xml")
    open(rp, "w", encoding="utf-8").write(out_raw)
    open(pp, "w", encoding="utf-8").write(out_pat)
    allowed_names = [n for n, _, _ in parts if n not in protected]
    print(f"OK：生成 {rp}（保留 program {kept} 条、剥除 GPT program {stripped} 条）")
    print(f"OK：生成 {pp}（丢弃 GPT/DISK patch {dropped} 条，输出空 <patches>）")
    print(f"护栏允许的数据区（canonical 非受保护分区）：{', '.join(allowed_names)}")
    print("受保护区（永不允许原厂 XML 触碰）：", ", ".join(sorted(protected)))
    print("注意：使用本 XML 时不要再传原厂 patch0.xml；写后跑 device/scripts/elden-gpt-guard.py check --edl 验证表未变。")
    return 0, (rp, pp)


def self_test(cdir=CANON_DIR):
    parts, protected = load_allowed(cdir)
    # 从 canonical 取一个安全区（super 内）与受保护区（denial 内）坐标
    sup = next(p for p in parts if p[0] == "super")
    den = next(p for p in parts if p[0] == "denial")
    good_raw = f'''<?xml version="1.0" ?>
<data>
  <program start_sector="{sup[1]}" physical_partition_number="0" num_partition_sectors="100" filename="super_1.img" SECTOR_SIZE_IN_BYTES="4096" label="super"/>
  <program start_sector="5857672" physical_partition_number="0" num_partition_sectors="16" filename="vbmeta_system.img" SECTOR_SIZE_IN_BYTES="4096" label="vbmeta_system_a"/>
  <program start_sector="0" physical_partition_number="0" num_partition_sectors="6" filename="gpt_main0.bin" SECTOR_SIZE_IN_BYTES="4096" label="PrimaryGPT"/>
  <program start_sector="NUM_DISK_SECTORS-5." physical_partition_number="0" num_partition_sectors="5" filename="gpt_backup0.bin" SECTOR_SIZE_IN_BYTES="4096" label="BackupGPT"/>
</data>
'''
    good_pat = '''<?xml version="1.0" ?>
<patches>
  <patch start_sector="2" byte_offset="1960" physical_partition_number="0" size_in_bytes="8" value="NUM_DISK_SECTORS-6." filename="DISK" SECTOR_SIZE_IN_BYTES="4096"/>
  <patch start_sector="1" byte_offset="48" physical_partition_number="0" size_in_bytes="8" value="NUM_DISK_SECTORS-6." filename="gpt_main0.bin" SECTOR_SIZE_IN_BYTES="4096"/>
</patches>
'''
    out_raw, kept, stripped, errs = guard_rawprogram(good_raw, parts, protected)
    out_pat, dropped, perrs = guard_patch(good_pat)
    ok = (not errs and kept == 2 and stripped == 2 and "gpt_main0.bin" not in out_raw
          and dropped == 2 and not perrs)
    print(f"[selftest] good-input: kept={kept} stripped={stripped} dropped={dropped} errs={len(errs)} -> {'OK' if ok else 'FAIL'}")

    # 负例 1：program 落在 denial 区间 → 必须拒
    mid = den[1] + 10
    bad_raw = good_raw.replace(f'start_sector="{sup[1]}"', f'start_sector="{mid}"')
    _, _, _, errs2 = guard_rawprogram(bad_raw, parts, protected)
    ok2 = any("denial" in e for e in errs2)
    print(f"[selftest] program-in-denial: rejected={ok2} -> {'OK' if ok2 else 'FAIL'}")

    # 负例 2：patch0 指向非 GPT 目标 → 必须拒
    bad_pat = good_pat.replace('filename="DISK"', 'filename="super_1.img"')
    _, _, perrs2 = guard_patch(bad_pat)
    ok3 = any("非 GPT" in e for e in perrs2)
    print(f"[selftest] non-gpt-patch: rejected={ok3} -> {'OK' if ok3 else 'FAIL'}")

    # 负例 3：越界（跨 super → denial 边界）→ 必须拒
    cross_start = den[1] - 10
    cross_raw = good_raw.replace(f'start_sector="{sup[1]}"',
                                 f'start_sector="{cross_start}"').replace(
        'num_partition_sectors="100"', 'num_partition_sectors="50"')
    _, _, _, errs3 = guard_rawprogram(cross_raw, parts, protected)
    ok4 = any("拒绝" in e or "不在任何" in e for e in errs3)
    print(f"[selftest] straddle-denial: rejected={ok4} -> {'OK' if ok4 else 'FAIL'}")

    good = ok and ok2 and ok3 and ok4
    print("selftest:", "PASS" if good else "FAIL")
    return 0 if good else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--stock-xml")
    ap.add_argument("--patch-xml")
    ap.add_argument("--out-dir")
    ap.add_argument("--canonical", default=CANON_DIR)
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args()
    if a.self_test:
        return self_test(a.canonical)
    if not (a.stock_xml and a.patch_xml and a.out_dir):
        ap.error("需要 --stock-xml/--patch-xml/--out-dir（或 --self-test）")
    rc, _ = generate(a.stock_xml, a.patch_xml, a.out_dir, a.canonical)
    return rc


if __name__ == "__main__":
    sys.exit(main())
