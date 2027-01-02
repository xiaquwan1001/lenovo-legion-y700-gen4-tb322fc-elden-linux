#!/usr/bin/env python3
"""Run the H09 seat broker under vk218 with two real guest uids, not a desktop.

Diskless -kernel boot, no NIC, no pass-through, no deployment. Only the
candidate Image and the busybox in SLIM come from the pinned daily package.
"""
import gzip
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
B01 = ROOT / 'kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv'
SID = Path(os.environ.get('SYSROOT', '/opt/elden/arm64-sid'))
INIT = '''#!/bin/sh
set -eu
/bin/busybox mount -t devtmpfs devtmpfs /dev
exec </dev/null >/dev/ttyAMA0 2>&1
/bin/busybox mount -t proc proc /proc
# Outside the serial stdio inherited from init, expose only a null sink.
/bin/busybox mount -t tmpfs -o mode=755 tmpfs /dev
/bin/busybox mknod -m 666 /dev/null c 1 3
export NO_COLOR=1
/bin/busybox mount -t tmpfs -o mode=1777 tmpfs /tmp
rc=0
/usr/bin/python3 -IB /test/uid.py || rc=$?
echo D02_UID_GUEST_EXIT=$rc
/bin/busybox poweroff -f
'''


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build(work, *, wire=False):
    identity = dict(s.split('\t', 1) for s in B01.read_text().splitlines())
    for key in ('IMAGE', 'SLIM'):
        path = ROOT / identity[key]
        if sha(path) != identity[key + '_SHA256']:
            raise ValueError('B01 ' + key)
        print(key, identity[key + '_SHA256'])
    root = work / 'root'
    for name in ('dev', 'proc', 'tmp', 'usr/bin', 'usr/lib', 'test', 'in'):
        (root / name).mkdir(parents=True)
    for name in ('bin', 'lib'):
        (root / name).symlink_to('usr/' + name)
    raw = gzip.decompress((ROOT / identity['SLIM']).read_bytes())
    bb = root / 'bin/busybox'
    bb.write_bytes(sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'bin/busybox'], input=raw))
    bb.chmod(0o755)
    (root / 'bin/sh').symlink_to('busybox')
    init = INIT
    if wire:
        # Open one port per request before covering /dev; neither desktop
        # child inherits these descriptors.
        init = init.replace('# Outside', '''exec 3<>/dev/vport0p1 4<>/dev/vport0p2 5<>/dev/vport0p3 6<>/dev/vport0p4
# Outside''').replace('/test/uid.py', '/test/wire.py')
        shutil.copyfile(HERE / 'test-d02-seat-wire-guest.py', root / 'test/wire.py')
    (root / 'init').write_text(init)
    (root / 'init').chmod(0o755)
    (root / 'in/suite').write_text('seat-uid\n')
    (root / 'in/uts').write_text(identity['UTS'])
    for name in ('d02-seat.py', 'd02-touch.py', 'test-d02-touch.py', 'test-d02-seat-exit.py'):
        shutil.copyfile(HERE / name, root / 'test' / name)
    shutil.copyfile(HERE / 'test-d02-seat-guest.py', root / 'test/uid.py')
    (root / 'test/d02-surface.py').symlink_to('uid.py')  # no GTK in this test

    # Private interpreter and its selected imports, not a copy of a target root.
    py = (SID / 'usr/bin/python3').resolve(strict=True)
    if py.parent != SID.resolve() / 'usr/bin' or not re.fullmatch(r'python3\.\d+', py.name):
        raise ValueError('arm64 python')
    print(py.name, sha(py))
    shutil.copy(py, root / 'usr/bin/python3')
    std = Path('usr/lib') / py.name
    for source in (SID / std).rglob('*.py'):
        rel = source.relative_to(SID)
        if any(n in rel.parts for n in ('test', 'tests', 'idlelib', 'ensurepip')):
            continue
        (root / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, root / rel)
    for name in ('_decimal', '_hashlib'):
        src, = (SID / std / 'lib-dynload').glob(name + '.cpython-*-aarch64-linux-gnu.so')
        (root / std / 'lib-dynload').mkdir(exist_ok=True)
        shutil.copy(src, root / std / 'lib-dynload')
    for name in ('ld-linux-aarch64.so.1', 'libm.so.6', 'libc.so.6', 'libz.so.1', 'libexpat.so.1', 'libcrypto.so.3'):
        shutil.copy(SID / 'usr/lib/aarch64-linux-gnu' / name, root / 'lib' / name)
    # Restrictive host umask must not make guest runtime files root-only.
    names = []
    for path in sorted(root.rglob('*')):
        if not path.is_symlink():
            path.chmod(0o755 if path.is_dir() or path.stat().st_mode & 0o100 else 0o644)
        os.utime(path, (0, 0), follow_symlinks=False)
        names.append(str(path.relative_to(root)))
    packed = sp.check_output(['cpio', '--quiet', '-o', '--format=newc', '--owner=0:0', '--reproducible'],
                             input=('\n'.join(names) + '\n').encode(), cwd=root)
    initrd = work / 'uid.cpio.gz'
    initrd.write_bytes(gzip.compress(packed, compresslevel=2, mtime=0))
    print('initrd', sha(initrd), flush=True)
    return ROOT / identity['IMAGE'], initrd


def main():
    if len(sys.argv) == 3 and sys.argv[1] == '--wire-initrd':
        work = Path(sys.argv[2])
        work.mkdir(mode=0o700)
        image, _ = build(work, wire=True)
        shutil.copyfile(image, work / 'Image')
        if sha(work / 'Image') != sha(image):
            raise ValueError('Image changed')
        return
    if len(sys.argv) != 1:
        raise SystemExit(64)
    with tempfile.TemporaryDirectory(prefix='d02-uid-') as directory:
        work = Path(directory)
        image, initrd = build(work)
        cmd = ['qemu-system-aarch64', '-nodefaults', '-machine', 'virt,acpi=off', '-cpu', 'cortex-a72',
               '-m', '1536', '-smp', '4', '-kernel', image, '-initrd', initrd, '-no-reboot', '-nic', 'none',
               '-display', 'none', '-monitor', 'none', '-serial', 'file:tty.log', '-device', 'virtio-rng-device',
               '-append', 'console=ttyAMA0,115200 loglevel=4 panic=-1 d02_uid_guest']
        try:
            sp.run(cmd, cwd=work, check=True, stdin=sp.DEVNULL, timeout=150)
        finally:
            path = work / 'tty.log'
            trace = path.read_text(errors='replace') if path.exists() else ''
            print(trace[-6500:], flush=True)
        totals = re.findall(r'^D02_UID .* cases= (\d+)$', trace, re.M)
        cases = re.findall(r'^D02_UID ([a-z-]+) rc=\d+ denied=\d entry=[01] final=[01] .+$', trace, re.M)
        if (not cases or totals != [str(len(cases))] or len(set(cases)) != len(cases) or
                trace.splitlines().count('D02_UID_GUEST_EXIT=0') != 1 or
                trace.splitlines().count('OFFLINE_ONLY seat-uid complete') != 1 or
                re.search('panic|Oops:|BUG:|WARNING:|Traceback', trace)):
            raise SystemExit('incomplete seat-uid guest')


if __name__ == '__main__':
    main()
