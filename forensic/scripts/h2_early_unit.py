#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Diskless B5 API control. No A1 build/download, no host service commands."""
import gzip
import os
from pathlib import Path
import re
import runpy
import shlex
import subprocess as sp
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
USB = ROOT / 'kernel/usb/scripts'
A1 = runpy.run_path(str(USB / 'hs-mux-h2-qemu.py'))
BUNDLE = runpy.run_path(str(USB / 'h2_ufs_bundle.py'))
V2 = BUNDLE['VARIANTS']['v2']
IMAGE = ROOT / 'device/out' / V2['image_tree'] / 'arch/arm64/boot/Image'
BASE = ROOT / 'device/out' / V2['bundle_dir'] / 'acm-check-keep-ignore/base'
CPIO_SHA = '03e8173cdf91efc1fa54492c6c9d21b70037c01058ae482afdfc6b9709eb7eaa'
sha, need = A1['sha'], BUNDLE['need']


def prepare(work):
    # Bind to the offline A1 input and the UFS2 image, not a fresh mirror or unpinned sysroot rootfs.
    for name, expected in A1['DEBS'].items():
        pkg = BASE / (Path(name).name + '_arm64.deb')
        BUNDLE['pinned'](pkg, expected)
        print(expected, pkg.name)
    (work / 'Image').write_bytes(BUNDLE['pinned'](IMAGE, V2['image']))
    base = BUNDLE['pinned'](BASE / 'a1.cpio.gz', CPIO_SHA)
    print(V2['image'], 'Image')
    print(CPIO_SHA, 'a1.cpio.gz')
    raw = gzip.decompress(base)
    names = sp.check_output(['cpio', '--quiet', '-it'], input=raw).decode().splitlines()
    need(not any(re.search('udevadm|systemd-udevd|dbus-daemon|dbus-broker', p) for p in names),
         'not the expected API-only control')
    # Check the actual guest ELF bytes against the pinned debs. Never run maintainer scripts.
    libs = 'usr/lib/aarch64-linux-gnu/'
    for pkg, rel in [('systemd', 'usr/lib/systemd/systemd'),
                     ('libsystemd-shared', libs + 'systemd/libsystemd-core-263.so'),
                     ('libsystemd-shared', libs + 'systemd/libsystemd-shared-263.so'),
                     ('libsystemd0', libs + 'libsystemd.so.0')]:
        archive = sp.check_output(['dpkg-deb', '--fsys-tarfile', BASE / (pkg + '_263-1_arm64.deb')])
        member = rel + ('.46.0' if pkg == 'libsystemd0' else '')
        elf = sp.check_output(['tar', '-xOf', '-', './' + member], input=archive)
        need(elf and elf == sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', rel], input=raw), rel)
        print(BUNDLE['sha'](elf), rel)
        if pkg == 'libsystemd0':
            (work / 'libsystemd.so.0').write_bytes(elf)
    return base


def compile_query(work, *flags):
    sp.run(['aarch64-linux-gnu-gcc', '-O2', '-Wall', '-Wextra', '-Werror', *flags, '-I',
            A1['SID'] / 'usr/include/systemd', HERE / 'h2_early_unit.c', './libsystemd.so.0',
            '-o', 'b5-query'], cwd=work, check=True)


def build(work):
    base = prepare(work)
    compile_query(work)
    A1['put'](work / 'init', (HERE / 'h2_early_unit.sh').read_text(), 0o755)
    for name in ('b5-query', 'init'):
        os.utime(work / name, (0, 0))
    overlay = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                              cwd=work, input=b'init\nb5-query\n')
    (work / 'b5.cpio.gz').write_bytes(base + gzip.compress(overlay, mtime=0))
    print(sha(work / 'b5.cpio.gz'), 'b5.cpio.gz')


CMDLINE = 'console=ttyAMA0,115200 loglevel=7 panic=-1 b5_guest'


def qemu_command(work, initrd, *, ext4=None, writeback=False):
    cmd = ['qemu-system-aarch64', '-nodefaults', '-M', 'virt,acpi=off', '-cpu', 'cortex-a72',
           '-m', '1536', '-smp', '4', '-kernel', 'Image', '-initrd', initrd,
           '-no-reboot', '-nic', 'none', '-display', 'none', '-monitor', 'none', '-serial', 'file:tty.log',
           '-device', 'virtio-rng-device', '-device', 'virtio-serial-device',
           '-chardev', 'file,id=obs,path=hvc.log', '-device', 'virtconsole,chardev=obs',
           '-append', CMDLINE]
    if ext4 is not None:
        # B7/B10 only: a new regular file in a private temp dir.
        disk = work / 'b7.raw'
        need(ext4 in ('ro', 'rw') and not disk.is_symlink() and disk.is_file()
             and disk.stat().st_size == (32 << 20), 'B7 scratch image')
        cmd += ['-drive', 'if=none,id=scratch,file=b7.raw,format=raw,readonly=' +
                ('on' if ext4 == 'ro' else 'off') + (',cache=writeback' if writeback else ''),
                '-device', 'virtio-blk-device,drive=scratch']
    return cmd


def launch(work, initrd, *, ext4=None, writeback=False):
    cmd = qemu_command(work, initrd, ext4=ext4, writeback=writeback)
    print(shlex.join(cmd), flush=True)
    try:
        result = sp.run(cmd, cwd=work, timeout=60, stdin=sp.DEVNULL)
        rc = result.returncode
    except sp.TimeoutExpired:
        rc = 'timeout'
    tty = (work / 'tty.log').read_text(errors='replace')
    hvc = (work / 'hvc.log').read_text(errors='replace')
    return tty, hvc, rc


def run(work):
    tty, hvc, rc = launch(work, 'b5.cpio.gz')
    # Two channels in blocks, not a merged event timeline. Strip terminal setup and status lines.
    for line in tty.splitlines():
        m = re.search(r'B5 pre-switch .*|\[ +[\d.]+\]\[ +T\d+\] (?:systemd\[1\]: (?:systemd 263-1 running'
                      r' in system mode|(?:Starting|Finished) b5-[a-z]+\.service\.+)|reboot: Power down)', line)
        if m:
            print(m[0])
    print(hvc, end='')
    print('qemu_rc=', rc)
    before = re.findall(r'B5 pre-switch /run dev:inode=(\d+:\d+)', tty)
    after = re.findall(r'B5 post-switch /run dev:inode=(\d+:\d+)', hvc)
    need(rc == 0 and len(before) == 1 and before == after and
         'systemd[1]: systemd 263-1 running in system mode' in tty and
         hvc.count('B5 b5-control.service sample_us=') == 3 and
         'GetUnit systemd-udevd.service rc=-2 org.freedesktop.systemd1.NoSuchUnit:' in hvc and
         f"kernel={V2['uts'].decode()} pid1=/usr/lib/systemd/systemd euid=0" in hvc and
         'B5 API-only complete public=absent' in hvc, 'incomplete guest observation')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='b5-', dir='/tmp') as tmp:
        build(Path(tmp))
        run(Path(tmp))
