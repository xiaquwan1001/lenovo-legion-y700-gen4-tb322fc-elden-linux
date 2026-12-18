#!/usr/bin/env python3
"""构造 a 槽 Android debug 补丁（只改现有文件字节，不改 ext4 元数据），
并给出需要写回设备的 super 物理扇区列表（qdl write 命令）。

补丁内容：
  system_a  /system/build.prop: ro.adb.secure=1->0, ro.debuggable=0->1, ro.force.debuggable=0->1
  vendor_a  /build.prop:       ro.adb.secure=1->0, vendor.usb.use_gadget_hal=1->0
  vendor_a  /etc/init/hw/init.qcom.usb.rc: `on boot` 里 setprop sys.usb.config ${persist.vendor.usb.config}
            -> setprop sys.usb.config adb（等长空格填充）
产物：out/android-aslot-invest-20261218/debug-patch/
  blocks/blk_*.bin（每块 4096 B，写完用 qdl 写回设备）
  qdl_commands.txt（qdl 参数序列：write ... read ...）
  manifest.tsv
"""
import os, struct, subprocess, sys, json, hashlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'out/android-aslot-invest-20261218')
EX = os.path.join(OUT, 'stock-extract')
DP = os.path.join(OUT, 'debug-patch')
SUPER = os.path.join(OUT, 'super_stock_contig.img')
LBA_SUPER = 90504
BLK = 4096

os.makedirs(os.path.join(DP, 'blocks'), exist_ok=True)

# --- parse extents from android-super.py list ---
lst = subprocess.check_output([sys.executable, os.path.join(ROOT, 'scripts/android-super.py'), 'list', SUPER], text=True)
extents = {}
cur = None
for line in lst.splitlines():
    if line.startswith('  ') and line.rstrip().endswith(':') and not line.startswith('    '):
        cur = line.strip().rstrip(':')
        extents.setdefault(cur, [])
    elif cur and 'linear' in line and 'phys_sector=' in line:
        # logical   23191544 +340168     linear  phys_sector=29555392     byte_off=15132360704 ...
        parts = line.split()
        # parts: ['logical', '0', '+23191544', 'linear', 'phys_sector=...', 'byte_off=...']
        logical_sec = int(parts[1]); length_sec = int(parts[2][1:])
        kv = dict(p.split('=',1) for p in parts if '=' in p)
        phys_sec = int(kv['phys_sector']); byte_off = int(kv['byte_off'])
        assert phys_sec * 512 == byte_off, (phys_sec, byte_off)
        extents[cur].append((logical_sec*512, length_sec*512, byte_off))

def map_offset(part, off):
    for lo, ln, bo in extents[part]:
        if lo <= off < lo+ln:
            return bo + (off-lo)
    raise KeyError((part, off))

def patch_region(img_path, part, patches):
    """patches: list of (old_bytes, new_bytes, label); each must occur exactly once in image.
    Patches bytes in place in img_path; returns list of (logical_block_off, old_block, new_block)."""
    assert all(len(o)==len(n) for o,n,_ in patches), 'length-preserving only'
    with open(img_path, 'r+b') as f:
        data = f.read()  # 12GB/1.5GB memory is large; use mmap instead of read for system
    raise RuntimeError('use patch_region_mmap')

import mmap
def patch_region_mmap(img_path, part, patches):
    changed = {}
    with open(img_path, 'r+b') as f:
        mm = mmap.mmap(f.fileno(), 0)
        for old, new, label in patches:
            assert len(old)==len(new), label
            off = mm.find(old)
            if off < 0 or mm.find(old, off+1) >= 0:
                raise SystemExit(f'FAIL {part} {label}: not unique')
            cnt = 1
            blk = off // BLK
            # capture old block bytes (may span blocks? patches small; handle per touched block)
            first_blk = off // BLK; last_blk = (off + len(old) - 1) // BLK
            for b in range(first_blk, last_blk+1):
                if b not in changed:
                    s = b*BLK
                    changed[b] = [mm[s:s+BLK], mm[s:s+BLK]]  # [old, new]
            # apply in memory copy
            for b in range(first_blk, last_blk+1):
                pass
            mm[off:off+len(old)] = new
            # update new block snapshots from mmap after patch
            for b in range(first_blk, last_blk+1):
                s = b*BLK
                changed[b][1] = mm[s:s+BLK]
            print(f'  {part} {label}: off={off} blocks={first_blk}..{last_blk}')
        mm.flush(); mm.close()
    return changed

# --- image paths ---
sys_img = os.path.join(EX, 'system_a.img')
ven_img = os.path.join(EX, 'vendor_a.img')
print('extents:', {k: len(v) for k,v in extents.items() if k in ('system_a','vendor_a')})

# system build.prop patch (use unique surrounding block)
sys_old = b'ro.secure=1\nsecurity.perf_harden=1\nro.adb.secure=1\nro.allow.mock.location=0\nro.debuggable=0\nnet.bt.name=Android\nro.force.debuggable=0'
sys_new = b'ro.secure=1\nsecurity.perf_harden=1\nro.adb.secure=0\nro.allow.mock.location=0\nro.debuggable=1\nnet.bt.name=Android\nro.force.debuggable=1'
sys_changed = patch_region_mmap(sys_img, 'system_a', [(sys_old, sys_new, 'system_build.prop')])

ven_old = b'ro.adb.secure=1\nro.oem_unlock_supported=1'
ven_new = b'ro.adb.secure=0\nro.oem_unlock_supported=1'
ven_usb_old = b'vendor.usb.rndis.func.name=gsi\nvendor.usb.rmnet.func.name=gsi\nvendor.usb.rmnet.inst.name=rmnet\nvendor.usb.dpl.inst.name=dpl\nvendor.usb.controller=a600000.dwc3\nvendor.usb.qdss.inst.name=qdss_sw\nvendor.usb.diag.func.name=ffs\nvendor.usb.use_ffs_mtp=1\nsys.usb.mtp.batchcancel=1\nvendor.usb.use_gadget_hal=1'
ven_usb_new = ven_usb_old.replace(b'vendor.usb.use_gadget_hal=1', b'vendor.usb.use_gadget_hal=0')
assert len(ven_usb_old)==len(ven_usb_new)
qline_old = b'    setprop sys.usb.config ${persist.vendor.usb.config}'
qline_new = b'    setprop sys.usb.config adb'
assert len(qline_new) < len(qline_old)
qline_new = qline_new + b' '*(len(qline_old)-len(qline_new))
qcom_pre = b'on boot\n' + qline_old + b'\n\non boot && property:vendor.usb.use_gadget_hal=1'
qcom_new = b'on boot\n' + qline_new + b'\n\non boot && property:vendor.usb.use_gadget_hal=1'
assert len(qcom_pre)==len(qcom_new)
ven_changed = patch_region_mmap(ven_img, 'vendor_a', [
    (ven_old, ven_new, 'vendor_build.prop_secure'),
    (ven_usb_old, ven_usb_new, 'vendor_build.prop_gadget_hal'),
    (qcom_pre, qcom_new, 'qcom_usb_rc_on_boot'),
])

# --- map changed logical blocks to super physical 4K sectors; emit block files + qdl commands ---
commands = []
manifest = []
for part, changed, img_path in [('system_a', sys_changed, sys_img), ('vendor_a', ven_changed, ven_img)]:
    for lblock in sorted(changed):
        oldb, newb = changed[lblock]
        if oldb == newb:
            continue
        f_off = lblock * BLK
        sup_off = map_offset(part, f_off)
        assert sup_off % BLK == 0, (part, lblock, sup_off)
        # verify original super block content == oldb
        with open(SUPER, 'rb') as sf:
            sf.seek(sup_off); orig_sup = sf.read(BLK)
        if orig_sup != oldb:
            raise SystemExit(f'FAIL {part} lblock {lblock}: super block mismatch at {sup_off}')
        lba = LBA_SUPER + sup_off // BLK
        fn = os.path.join(DP, 'blocks', f'b_{part}_{lblock}.bin')
        open(fn, 'wb').write(newb)
        rb = os.path.join(DP, 'blocks', f'rb_{part}_{lblock}.bin')
        commands.append(('write', lba, fn))
        commands.append(('read', lba, rb))
        manifest.append((part, lblock, f_off, sup_off, lba, fn, rb))
        print(f'  WRITE {part} lblock={lblock} -> super_off={sup_off} device_lba={lba}')

with open(os.path.join(DP, 'qdl_commands.txt'), 'w') as f:
    for op, lba, fn in commands:
        if op == 'write':
            f.write(f'write\t0/{lba}\t{fn}\n')
        else:
            f.write(f'read\t0/{lba}+1\t{fn}\n')
with open(os.path.join(DP, 'manifest.tsv'), 'w') as f:
    f.write('part\tlogical_block\tfile_off\tsuper_off\tdevice_lba\tblk_file\n')
    for r in manifest:
        f.write('\t'.join(map(str, r[:6]))+'\n')
print(f'patched blocks: {len(manifest)}; commands -> {os.path.join(DP,"qdl_commands.txt")}')
for r in manifest:
    print(' ', r[0], 'dev_lba', r[4], os.path.basename(r[5]))
