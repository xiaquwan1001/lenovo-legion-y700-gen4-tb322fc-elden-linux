#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""H2-C1 A4.2/A4.4: read-only byte audit of the frozen UFS pairs. Never a boot gate."""
import argparse
import gzip
import hashlib
import io
from pathlib import Path, PurePosixPath
import re
import runpy
import struct
import sys
import tarfile
import zlib

ROOT = Path(__file__).resolve().parents[3]
MKBOOT = runpy.run_path(str(ROOT / 'device/scripts/mkbootimg.py'))
CMD = (b'console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on '
       b'panic=15 clk_ignore_unused pd_ignore_unused arm-smmu.disable_bypass=0 '
       b'elden_root=LABEL=linux androidboot.slot_suffix=_b systemd.mask=gpu-devfreq-tune.service')
DELTA = b' plymouth.ignore-serial-consoles'
REQUIRED = ('USB_DWC3_H2_LAB', 'PROVE_LOCKING', 'LOCKDEP', 'DEBUG_ATOMIC_SLEEP',
            'ATH12K', 'POWER_SEQUENCING_QCOM_WCN', 'PCI_PWRCTRL_PWRSEQ', 'FUNCTION_TRACER')
LIST, WITNESS = 'h2.sha256', 'h2_blk_late.ko'
PARTS = ('kernel', 'ramdisk', 'dtb')
INDEX = {'modules.order', 'modules.builtin', 'modules.builtin.modinfo'}
# depmod outputs covered by the tar digest, NOT by the 1516-row h2.sha256.
GENERATED = {'modules.' + s for s in ('alias', 'alias.bin', 'builtin.alias.bin', 'builtin.bin',
             'dep', 'dep.bin', 'devname', 'softdep', 'symbols', 'symbols.bin', 'weakdep')}
MODULES = 1513
# C1 digests are computed independently on C0 by replacing the 32-byte CMD tail
# [301,333) with DELTA; never learned from a candidate.
VARIANTS = {
    'v1': dict(
        manifest='fb2d80637de9f655dd8098d8d95bc4aa3e31957b34ff1d36cdb793147407a331',
        image='2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525',
        config='02f6e3f2010e6ac8d993e3e22a41e60cfb4d5875f075497f9d5bc0c68a158808',
        candidate='2b47867338b428d51c099ac25048e8ba3d49c0b32abdad16b3fb827bb871bb3b',
        uts=b'7.4.0-rc7-h2-c1-ufs1+',
        boot='boot-h2-ufs1.img', tar='modules-h2-ufs1.tar.gz',
        bundle_dir='h2-ufs-late', image_tree='h2-ufs-late/k',
        symbols=(b'h2_late_commit\0', b'h2_defer_ufs_shutdown\0')),
    'v2': dict(
        manifest='f58982765aaa5447548f281edd8a32b8d6293bb8fad9239fb22767b541318865',
        image='0d62a2a8761a03c460975f0c9856c467be5e9b45734670e451359f43a6d8a547',
        config='b8674b829df63057d33c32bd27d8774f40f79f1b1f37ce3166049d8e9d679641',
        candidate='3d9261e47ef82ff2449e152bb1e9c3f845237ce325d8e94d82d261cd21e04ed4',
        uts=b'7.4.0-rc7-h2-c1-ufs2+',
        boot='boot-h2-ufs2.img', tar='modules-h2-ufs2.tar.gz',
        bundle_dir='h2-ufs-late-v2', image_tree='h2-ufs-late-v2-k',
        symbols=(b'h2_late_commit\0', b'h2_defer_ufs_shutdown\0',
                 b'h2_deferred_shutdown_replay\0')),
}


def need(ok, why):
    if not ok:
        raise ValueError(why)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def regular(path):
    need(not path.is_symlink() and path.is_file() and 0 < path.stat().st_size <= (96 << 20),
         'missing, non-regular or oversized input')
    return path


def pinned(path, digest):
    raw = regular(path).read_bytes()
    need(sha(raw) == digest, 'digest mismatch: ' + path.name)
    return raw


def checksums(raw):
    rows = {}
    for line in raw.decode('ascii').splitlines():
        m = re.fullmatch(r'([0-9a-f]{64})  ([A-Za-z0-9_+./-]+)', line)
        need(m and m[2] not in rows and not {'', '.', '..'}.intersection(m[2].split('/')),
             'invalid or duplicate checksum row')
        rows[m[2]] = m[1]
    return rows


def boot_delta(base, candidate, pins):
    # v2 id[8] and extra_cmdline are OUTSIDE this window, as is all padding.
    need(base[64:576] == CMD.ljust(512, b'\0') and not any(base[608:1632]), 'C0 parameters')
    need(base[:64] == candidate[:64] and memoryview(base)[576:] == memoryview(candidate)[576:],
         'non-cmdline bytes differ')
    need(candidate[64:576] == (CMD + DELTA).ljust(512, b'\0'), 'not the single C1 token')
    need(sha(candidate) == pins['candidate'], 'unreviewed C1 digest')


def kernel_config(payload, image_path, pins):
    image = pinned(image_path, pins['image'])
    need(gzip.decompress(payload) == image, 'boot kernel differs from Image')
    need(image[56:60] == b'ARMd' and b'Linux version ' + pins['uts'] + b' ' in image and
         all(s in image for s in pins['symbols']), 'wrong kernel variant')
    need(image.count(b'IKCFG_ST') == image.count(b'IKCFG_ED') == 1, 'ambiguous IKCONFIG')
    config = gzip.decompress(image[image.index(b'IKCFG_ST') + 8:image.index(b'IKCFG_ED')])
    need(sha(config) == pins['config'], 'IKCONFIG digest')
    lines = config.decode().splitlines()
    for symbol in REQUIRED:
        need(lines.count('CONFIG_' + symbol + '=y') == 1, 'missing built-in: ' + symbol)


def module(raw, pins):
    # All files are independently pinned; check the actual embedded tag, not just UTS.
    need(raw[:7] == b'\x7fELF\x02\x01\x01' and raw[16:20] == struct.pack('<HH', 1, 183),
         'not an AArch64 ELF64 relocatable')
    vermagic = pins['uts'] + b' SMP preempt mod_unload aarch64'
    need(re.findall(rb'\0vermagic=([^\0]*)(?=\0)', raw) == [vermagic], 'wrong vermagic')


def module_tree(archive, listing, pins):
    expected = checksums(listing)
    count = pins.get('modules', MODULES)
    modules = {n for n in expected if n.startswith('kernel/') and n.endswith('.ko')}
    need(len(modules) == count and expected.keys() == modules | INDEX, 'module inventory')
    files = expected.keys() | GENERATED
    # Do not unpack to disk. Reject links, aliases, duplicates and unlisted files.
    remaining = {'./' + name for name in files}
    dirs = {'.'} | {'./' + str(p) for n in files for p in PurePosixPath(n).parents if p.parts}
    tables = {}
    with tarfile.open(fileobj=io.BytesIO(archive), mode='r|gz') as tar:
        for entry in tar:
            if entry.isdir():
                need(entry.name in dirs, 'unexpected archive directory')
                dirs.remove(entry.name)
                continue
            need(entry.type == tarfile.REGTYPE and entry.name in remaining, 'unexpected archive member')
            remaining.remove(entry.name)
            name = entry.name[2:]
            raw = tar.extractfile(entry).read()
            if name in expected:
                need(sha(raw) == expected[name], 'module checksum mismatch')
            if name in modules:
                module(raw, pins)
            elif name in ('modules.order', 'modules.dep'):
                tables[name] = raw.decode('ascii').splitlines()
    need(not remaining and not dirs, 'incomplete archive')
    order, deps = tables['modules.order'], tables['modules.dep']
    need(len(order) == count and set(order) == modules, 'modules.order mismatch')
    seen = set()
    edges = 0
    for row in deps:
        name, sep, tail = row.partition(':')
        targets = tail.split()
        need(sep and name in modules and name not in seen and name not in targets and
             len(set(targets)) == len(targets) and set(targets) <= modules, 'invalid modules.dep row')
        seen.add(name)
        edges += len(targets)
    need(seen == modules, 'incomplete modules.dep')
    return edges


def audit(bundle, image, candidate, pins=None):
    pins = dict(pins or VARIANTS['v1'])
    manifest = checksums(pinned(bundle / 'SHA256SUMS', pins['manifest']))
    need(manifest.keys() == {pins['boot'], pins['tar'], WITNESS, LIST} |
         {'readback/' + n for n in PARTS}, 'manifest names')
    base, parts, header = MKBOOT['parse_image'](pinned(bundle / pins['boot'], manifest[pins['boot']]))
    need(header['header_version'] == 2 and header['page'] == 4096 and
         not parts['second'] and not parts['recovery'], 'not the frozen v2 boot')
    boot_delta(base, regular(candidate).read_bytes(), pins)
    del base
    for name in PARTS:
        key = 'readback/' + name
        need(parts[name] == pinned(bundle / key, manifest[key]), 'boot/readback mismatch: ' + name)
    kernel = parts.pop('kernel')
    del parts
    kernel_config(kernel, image, pins)
    witness = pinned(bundle / WITNESS, manifest[WITNESS])
    module(witness, pins)
    need(b'\0name=h2_blk_late\0' in witness, 'wrong witness module')
    return module_tree(pinned(bundle / pins['tar'], manifest[pins['tar']]),
                       pinned(bundle / LIST, manifest[LIST]), pins)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('candidate', type=Path, help='independently generated UFS C1 boot image')
    parser.add_argument('--variant', choices=sorted(VARIANTS), default='v1')
    parser.add_argument('--bundle', type=Path)
    parser.add_argument('--image', type=Path, help='raw Image (default: ../k/arch/arm64/boot/Image relative to bundle)')
    args = parser.parse_args()
    pins = VARIANTS[args.variant]
    bundle = args.bundle or ROOT / 'device/out' / pins['bundle_dir'] / 'bundle'
    image = args.image or ROOT / 'device/out' / pins['image_tree'] / 'arch/arm64/boot/Image'
    try:
        edges = audit(bundle, image, args.candidate, pins)
    except (ValueError, OSError, EOFError, tarfile.TarError, struct.error, ZeroDivisionError, zlib.error) as exc:
        reason = str(exc) if type(exc) is ValueError else type(exc).__name__
        sys.exit('VETO: ' + reason)
    print(f'OFFLINE ONLY: bundle 7/7, Image + IKCONFIG {len(REQUIRED)}/{len(REQUIRED)}, '
          f'{MODULES} modules + {len(INDEX)} indices, {len(GENERATED)} depmod files, {edges} edges, witness 1')
    print(f'{args.variant} C1 sha256={pins["candidate"]}; only {len(DELTA)} cmdline bytes differ; '
          'NO DEVICE AUTHORIZATION')


if __name__ == '__main__':
    main()
