#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B6: real Debian udevd on the offline diskless B5 fixture."""
import argparse
import gzip
import os
from pathlib import Path
import re
import subprocess as sp
import tempfile

import h2_early_unit as b5
from h2_early_unit import A1, BASE, BUNDLE, HERE, ROOT, V2, need, sha

EXTRA = ROOT / 'device/out/h2-b6-inputs'
DEBS = {
    'udev_263-1_arm64.deb': 'c70b52c92f07475ddc183c493b86727b32cf2479ff735ab07a93c755f91fed3d',
    'libkmod2_34.4-1_arm64.deb': '5827a565e01722548fa9fa8493c3bb46900a11c913d4773297b7ffed8605034f',
}
LIB = 'usr/lib/aarch64-linux-gnu/'
SID_LIBS = {
    'libcrypto.so.3': 'df5cc8b827185be2626b729a2d5e75fb260a0e37d99c7729032090c92adf3b0d',
    'libz.so.1': '6a3ddd5ca54f2a3fc9d442e82bd5f32d40c12cb41a1fd24d58d1470edd2f2fbc',
    'libzstd.so.1': '3c5c9ef0812fa7994e5153c8fddab302bbcf69d37d89c11a32ef04787e49a2db',
}
SYSTEM = 'usr/lib/systemd/system/'
DAEMON = 'usr/lib/systemd/systemd-udevd'
SERVICE = 'systemd-udevd.service'
SOCKETS = ['systemd-udevd-' + name + '.socket' for name in ('kernel', 'varlink')]


def prepare(work):
    base = b5.prepare(work)
    stage = work / 'overlay'
    for name, expected in DEBS.items():
        pkg = EXTRA / name
        BUNDLE['pinned'](pkg, expected)
        print(expected, name)
        sp.run(['dpkg-deb', '-x', pkg, stage], check=True)
    for lib, expected in SID_LIBS.items():
        src = (A1['SID'] / LIB / lib).resolve(strict=True)
        (stage / LIB / lib).write_bytes(BUNDLE['pinned'](src, expected))
    raw = gzip.decompress(base)
    for name, members in [('systemd', [SYSTEM + 'sysinit.target', SYSTEM + 'sockets.target',
                                      'usr/lib/systemd/systemd-executor']),
                          ('libudev1', [LIB + 'libudev.so.1.7.16'])]:
        tar = sp.check_output(['dpkg-deb', '--fsys-tarfile', BASE / (name + '_263-1_arm64.deb')])
        for member in members:
            data = sp.check_output(['tar', '-xOf', '-', './' + member], input=tar)
            if member.endswith('.target'):
                (stage / member).write_bytes(data)
            else:
                rel = member.removesuffix('.7.16')
                need(data and data == sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', rel], input=raw), rel)
                print(BUNDLE['sha'](data), rel)
    links = {DAEMON: '../../bin/udevadm', SYSTEM + 'sysinit.target.wants/' + SERVICE: '../' + SERVICE}
    for sock in SOCKETS:
        links[SYSTEM + 'sockets.target.wants/' + sock] = '../' + sock
    for path, target in links.items():
        need(os.readlink(stage / path) == target, path)
        print(path, '->', target)
    # Use vendor wants and socket wiring. No service job, ordering edge or hook from the observer.
    A1['put'](stage / 'b6-target', '''[Unit]
DefaultDependencies=no
Wants=sysinit.target sockets.target b5-observe.service
''')
    manifest = ''
    for rel in ['usr/bin/udevadm', DAEMON, LIB + 'libkmod.so.2', *(LIB + s for s in SID_LIBS),
                *(SYSTEM + unit for unit in [SERVICE, SERVICE + '.d/syscall-architecture.conf',
                                              *SOCKETS, 'sysinit.target', 'sockets.target'])]:
        digest = sha(stage / rel)
        print(digest, rel)
        manifest += f'{digest}  /{rel}\n'
    A1['put'](stage / 'b6-hashes', manifest)
    return base, stage


def build(work, late):
    base, stage = prepare(work)
    flags = ['-DB6_LATE'] if late else []
    b5.compile_query(work, '-DB6', *flags)
    (work / 'b5-query').rename(stage / 'b5-query')
    A1['put'](stage / 'init', (HERE / 'h2_early_unit.sh').read_text(), 0o755)
    pack(work, base, stage, 'b6.cpio.gz')


def pack(work, base, stage, name):
    files = sorted(p.relative_to(stage) for p in stage.rglob('*'))
    for p in files:
        os.utime(stage / p, (0, 0), follow_symlinks=False)
    overlay = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                              cwd=stage, input=''.join(f'{p}\n' for p in files).encode())
    (work / name).write_bytes(base + gzip.compress(overlay, mtime=0))
    print(sha(work / name), name)


def run(work, late):
    tty, hvc, rc = b5.launch(work, 'b6.cpio.gz')
    for line in tty.splitlines():
        m = re.search(r'B5 pre-switch .*|\[ +[\d.]+\]\[ +T\d+\] (?:systemd\[1\]: (?:systemd 263-1 running'
                      r' in system mode|.*?(?:udev|b5-observe|[Ff]ail).*)|systemd-udevd\[.*|reboot: Power down|Kernel panic.*)', line)
        if m:
            print(m[0])
    print(hvc, end='')
    print('qemu_rc=', rc)
    check(tty, hvc, rc, late)


def check(tty, hvc, rc, late):
    before = re.findall(r'B5 pre-switch /run dev:inode=(\d+:\d+)', tty)
    after = re.findall(r'B5 post-switch /run dev:inode=(\d+:\d+)', hvc)
    need(rc == 0 and len(before) == 1 and before == after and
         'systemd[1]: systemd 263-1 running in system mode' in tty and
         f"kernel={V2['uts'].decode()} pid1=/usr/lib/systemd/systemd euid=0" in hvc and
         'GetUnit b5-control.service rc=-2 org.freedesktop.systemd1.NoSuchUnit:' in hvc and
         'B6 evidence=' in hvc and hvc.count(' match=yes') == 2 and
         'B6 complete public=absent' in hvc, 'incomplete guest observation')
    samples = [s for s in hvc.splitlines() if s.startswith('B6 ' + SERVICE + ' sample_us=')]
    need(len(re.findall(r'^B5 guest_boot_id=[0-9a-f-]{36}$', hvc, re.M)) == 1 and
         hvc.count(': OK\n') == 12 and len(samples) >= 2 and
         all(' active/running ' in s for s in samples[-2:]), 'missing guest identity or post-samples')
    if late:
        need(len(samples) == 2 and 'B6 evidence=readback-only' in hvc,
             'not a first-sample-active control')
    else:
        need('B6 evidence=same-invocation-bracket' in hvc,
             'no same-invocation pre-sample; at most readback')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--late', action='store_true', help='delay only the observer; require active on first sample')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='b6-', dir='/tmp') as tmp:
        build(Path(tmp), args.late)
        run(Path(tmp), args.late)
