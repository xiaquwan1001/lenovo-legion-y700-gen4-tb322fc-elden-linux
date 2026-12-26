#!/usr/bin/env python3
"""uefi-r76r77-static-check.py — 2026-12-26R76/R77 两个补丁的**主机侧静态核对**（不碰设备、不需要 Mu 源树）。

为什么有这个脚本（2026-12-26）：Mu 源树 `7-mu-lenovo` 当时不在盘 ⇒ R76/R77 无法编译验证。
能在这台机器上硬核实证的只有两件事，本脚本就把它们做成可重复跑的检查：

  1) R76 用的 **logfs 分区类型 GUID**（硬编码进补丁里的那个常量）是不是真的和本机盘一致；
  2) R77 用的 **FAT 卷标判据**（签名 0x55AA、FAT32 卷标在 0x47 / FAT12/16 在 0x2B、卷标 11 字节右补空格）
     是不是真的能和现盘 ESP 镜像对上；
  3) 两份补丁里该有的关键串/常量在不在；`p70-recipe.txt` 是否按序收了两份补丁。

用法：
  uefi/mu-silicium/scripts/uefi-r76r77-static-check.py            # 用默认路径，全查
  uefi/mu-silicium/scripts/uefi-r76r77-static-check.py --verbose
退出码：0 = 全过；1 = 有 FAIL。
"""
import argparse
import glob
import os
import struct
import sys
import uuid

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LOGFS_TYPE = uuid.UUID("bc0330eb-3410-4951-a617-03898dbe3372")
PATCH_R76 = "uefi/mu-silicium/patches/20261226R76-logfs-gpt/0001-bdsdxe-logfs-by-gpt-partition.patch"
PATCH_R77 = "uefi/mu-silicium/patches/20261226R77-esp-fatlabel/0001-bdsdxe-esp-by-fat-volume-label.patch"
RECIPE_P70 = "uefi/mu-silicium/patches/p70-recipe.txt"
ESP_DEFAULT = "device/out/uefi-bslot-20261121/esp4k.img"
GPT_GLOBS = [
    "device/backup/official-rom-15.10.259/gpt_main4.bin",
    "device/backup/HA2EXB0E-16+512/activeb-gpt-20261226/gpt4-primary.bin",
    "device/backup/HA2EXB0E-16+512/edl-20261226-v2-pre/gpt4-primary.bin",
    "device/backup/android-root-wechat-20261221/pre/lun4-gpt-primary.bin",
]

fails = []
oks = []


def ok(msg):
    oks.append(msg)
    print("  [ok]   " + msg)


def bad(msg):
    fails.append(msg)
    print("  [FAIL] " + msg)


def check(cond, good_msg, bad_msg):
    (ok if cond else bad)(good_msg if cond else bad_msg)
    return cond


def gpt_logfs_type(path):
    """在一块 GPT 镜像里找名为 logfs 的分区项，返回它的 type GUID（找不到返回 None）。"""
    d = open(path, "rb").read()
    pat = "logfs".encode("utf-16-le")
    off = d.find(pat)
    while off >= 0:
        start = off - 56  # GPT 分区项：name 在偏移 56（16 字节 type + 16 unique + 8 first + 8 last + 8 attr）
        if start >= 0:
            e = d[start:start + 128]
            if len(e) == 128 and e[56:128].decode("utf-16-le", "replace").rstrip("\x00") == "logfs":
                return uuid.UUID(bytes_le=e[:16])
        off = d.find(pat, off + 1)
    return None


def check_r76(verbose):
    print("== R76：logfs 分区类型 GUID 与现盘一致")
    pat = os.path.join(ROOT, PATCH_R76)
    if not check(os.path.isfile(pat), f"补丁在：{PATCH_R76}", f"缺补丁 {PATCH_R76}"):
        return
    txt = open(pat, "rb").read().decode("utf-8", "replace")
    check("m_R76LogfsType" in txt, "补丁含 m_R76LogfsType 常量",
          "补丁缺 m_R76LogfsType 常量")
    check("0xbc0330eb, 0x3410, 0x4951" in txt, "补丁常量字节与 LOGFS_TYPE 同值",
          "补丁里 GUID 字节与 LOGFS_TYPE 不一致")
    check('"logfs"' in txt and "R76IsLogfs" in txt, "按分区名 logfs 认（R76IsLogfs 在）",
          "缺按分区名 logfs 的判据 / R76IsLogfs")
    check("[K] tr how=" in txt, "命中方式打屏 [K] tr how=", "缺 [K] tr how= 判据行")
    check("SBLOG0" in txt and "sb0" in txt, "旧 SBLOG0 指纹降为第三级兜底（sb0）",
          "缺 sb0 兜底说明")

    seen = 0
    for rel in GPT_GLOBS:
        p = os.path.join(ROOT, rel)
        if not os.path.isfile(p):
            print(f"  [skip] 不在盘：{rel}")
            continue
        t = gpt_logfs_type(p)
        if t is None:
            bad(f"{rel} 里找不到 logfs 分区项")
            continue
        seen += 1
        check(t == LOGFS_TYPE,
              f"{rel}: logfs type = {t}（= 常量）",
              f"{rel}: logfs type = {t} ≠ 常量 {LOGFS_TYPE}")
    check(seen >= 1, f"至少核对 1 份 GPT dump（实际 {seen} 份）", "一份 GPT dump 都没核对到")


def check_r77(verbose):
    print("== R77：FAT 卷标判据与现盘 ESP 镜像一致")
    pat = os.path.join(ROOT, PATCH_R77)
    if not check(os.path.isfile(pat), f"补丁在：{PATCH_R77}", f"缺补丁 {PATCH_R77}"):
        return
    txt = open(pat, "rb").read().decode("utf-8", "replace")
    for needle, label in [
        ("R77EspByLabel", "R77EspByLabel 在"),
        ("R77LblEq", "R77LblEq 在"),
        ('"ELDENESP"', "卷标判据 ELDENESP 在"),
        ("0x47", "FAT32 卷标偏移 0x47 在"),
        ("0x2B", "FAT12/16 卷标偏移 0x2B 在"),
        ("0x55", "FAT 引导扇区签名 0x55 判据在"),
        ("[K] espf", "屏上判据行 [K] espf 在"),
        ('R68Trace (6, "espf-try")', "磁盘信标 stage 6 在"),
    ]:
        check(needle in txt, label, "缺：" + label)

    img = os.path.join(ROOT, ESP_DEFAULT)
    if not os.path.isfile(img):
        print(f"  [skip] ESP 镜像不在盘：{ESP_DEFAULT}（跳过分区头实测）")
        return
    with open(img, "rb") as f:
        bs_hdr = f.read(512)
    bytes_per_sector = struct.unpack_from("<H", bs_hdr, 11)[0]
    root_entries = struct.unpack_from("<H", bs_hdr, 17)[0]
    check(bytes_per_sector == 4096, f"ESP 扇区 = {bytes_per_sector} B（R54/R77 的 BlockSize=4096 前提成立）",
          f"ESP 扇区 = {bytes_per_sector} B（不是 4096，判据前提变了）")
    check((bs_hdr[510], bs_hdr[511]) == (0x55, 0xAA), "首扇区签名 0x55AA 在",
          f"首扇区签名不是 0x55AA（实测 {bs_hdr[510]:#x} {bs_hdr[511]:#x}）")
    is_fat32 = (root_entries == 0)
    check(is_fat32, "root_entries==0 ⇒ FAT32（补丁走 0x47 分支）",
          f"root_entries={root_entries} ⇒ 不是 FAT32（补丁会走 0x2B 分支）")
    off = 0x47 if is_fat32 else 0x2B
    raw_lbl = bs_hdr[off:off + 11]
    check(raw_lbl.rstrip(b" \x00").upper() == b"ELDENESP",
          f"卷标@{off:#x} = {raw_lbl!r}（R77LblEq 的判据成立）",
          f"卷标@{off:#x} = {raw_lbl!r} ≠ 'ELDENESP'")
    other = bs_hdr[(0x2B if is_fat32 else 0x47):(0x2B if is_fat32 else 0x47) + 11]
    check(other.rstrip(b" \x00").upper() != b"ELDENESP",
          f"另一偏移处的字节（{other!r}）不会误命中（取错分支也安全）",
          "另一偏移处也像 ELDENESP（取错分支会误判）")


def check_recipe():
    print("== p70 配方：R76 / R77 按序收进")
    p = os.path.join(ROOT, RECIPE_P70)
    if not check(os.path.isfile(p), f"配方在：{RECIPE_P70}", f"缺配方 {RECIPE_P70}"):
        return
    lines = [l.split("\t", 1)[1].strip() for l in open(p, encoding="utf-8")
             if l.startswith("patch\t")]
    check(any("20261226R76-logfs-gpt" in x for x in lines), "p70 收 R76", "p70 没收 R76")
    check(any("20261226R77-esp-fatlabel" in x for x in lines), "p70 收 R77", "p70 没收 R77")
    idx76 = next((i for i, x in enumerate(lines) if "20261226R76" in x), -1)
    idx68 = next((i for i, x in enumerate(lines) if "20261110R68-trace" in x), -1)
    idx77 = next((i for i, x in enumerate(lines) if "20261226R77" in x), -1)
    check(0 <= idx68 < idx76 < idx77,
          f"顺序正确：R68({idx68}) < R76({idx76}) < R77({idx77})（两个补丁都改在 R68 之上）",
          f"顺序不对：R68={idx68} R76={idx76} R77={idx77}")
    print(f"  [info] p70 配方 patch 行数 = {len(lines)}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args()
    check_r76(args.verbose)
    check_r77(args.verbose)
    check_recipe()
    print(f"\n结果：ok={len(oks)} fail={len(fails)}")
    if fails:
        for f in fails:
            print("  FAIL: " + f)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
