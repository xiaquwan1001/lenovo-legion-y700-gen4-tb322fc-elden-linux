#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B13: one diskless initrd, two sequential boots. No board init is executed."""
import gzip
import os
from pathlib import Path
import re
import shlex
import subprocess as sp
import tempfile

import h2_early_unit as b5
import h2_early_unit_udevd as b6
from h2_early_unit import A1, BUNDLE, HERE, ROOT, V2, need, sha

INIT = ROOT / 'distro/initramfs/init'
SOURCE = '09357417fbd3b677899416c72882a04dad88464366d1b24635668086e0acd9bc'
PACKED = '47af5f7d5400f52b944ffd8d5517e38dfa99531667a5cc2f18919209f6e7a539'
INITRD = 'b13.cpio.gz'
UNIT = '''[Unit]
DefaultDependencies=no
Before=b13-audit.service
[Service]
Type=oneshot
ExecStart=/run/b13-payload
RemainAfterExit=yes
StandardOutput=null
StandardError=null
'''
PAYLOAD = '''#!/bin/sh
set -eu
[ -n "$INVOCATION_ID" ]
grep -qw b13_guest /proc/cmdline
boot=$(cat /proc/sys/kernel/random/boot_id)
[ "$(cat /run/b13-marker)" = "marker=$boot" ]
echo "seen=$boot" >/run/b13-seen
'''


def mount_script(source):
    need(BUNDLE['sha'](source) == SOURCE, 'init drift')
    src = source.decode().splitlines(keepends=True)
    need(src[211].startswith('mnt() {') and src[214].strip() == 'grep -qs " $_m_tgt " /proc/mounts && return 0'
         and src[234].startswith('mnt tmpfs tmpfs /run ') and 'mount --move /run' in src[487], 'init anchors')
    return ''.join(src[211:227]) + 'pseudo() {\n' + ''.join(src[229:235]) + '}\n'


def mounts(source, packed):
    snippet = mount_script(source)
    need(BUNDLE['sha'](packed) == PACKED, 'ramdisk init drift')
    src, ram = (data.splitlines(keepends=True) for data in (source, packed))
    for start, end in [(69, 70), (212, 227), (230, 235), (355, 356), (466, 474), (483, 500)]:
        need(src[start-1:end] == ram[start-1:end], 'source/ramdisk mismatch')
    need(src[680:686] == ram[669:675], 'native init handoff drift')
    return snippet


def build(work):
    bundle = ROOT / 'device/out' / V2['bundle_dir'] / 'bundle'
    sums = BUNDLE['checksums'](BUNDLE['pinned'](bundle / 'SHA256SUMS', V2['manifest']))
    compressed = BUNDLE['pinned'](bundle / 'readback/ramdisk', sums['readback/ramdisk'])
    packed = sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'init'], input=gzip.decompress(compressed))
    source = INIT.read_bytes()
    need(source == (ROOT / 'distro/packaging/elden-userland/files/init').read_bytes(), 'packaging drift')
    snippet = mounts(source, packed)
    print(V2['manifest'], 'UFS2 SHA256SUMS')
    print(sums['readback/ramdisk'], 'readback/ramdisk')
    print(PACKED, 'ramdisk/init', len(packed))
    print(SOURCE, 'distro/initramfs/init = elden-userland/files/init', len(source))
    print(BUNDLE['sha'](snippet.encode()), 'b13-mounts (212:227,230:235)')
    base, stage = b6.prepare(work)
    put = A1['put']
    put(stage / 'etc/b13-mounts', snippet)
    put(stage / 'b13-ram', 'first stage only\n')
    put(stage / 'b13-unit', UNIT)
    put(stage / 'b13-payload', PAYLOAD, 0o755)
    init = (HERE / 'h2_early_handoff.sh').read_text()
    put(stage / 'init', init, 0o755)
    put(stage / 'usr/bin/b13-audit', init, 0o755)
    put(stage / b6.SYSTEM / 'b13.target', '''[Unit]
DefaultDependencies=no
Wants=sysinit.target sockets.target b13-audit.service
''')
    put(stage / b6.SYSTEM / 'b13-audit.service', '''[Unit]
DefaultDependencies=no
[Service]
Type=oneshot
TimeoutStartSec=20s
ExecStart=/usr/bin/b13-audit
StandardOutput=null
StandardError=null
''')
    sp.run(['aarch64-linux-gnu-gcc', '-O2', '-Wall', '-Wextra', '-Werror', '-I',
            A1['SID'] / 'usr/include/systemd', HERE / 'h2_early_handoff.c', './libsystemd.so.0',
            '-o', stage / 'usr/bin/b13-query'], cwd=work, check=True)
    for name in ['init', 'usr/bin/b13-query', 'b13-unit', 'b13-payload']:
        print(sha(stage / name), name)
    b6.pack(work, base, stage, INITRD)


def command(work, arm):
    need(arm in ('keep', 'cover'), 'unknown arm')
    cmd = b5.qemu_command(work, INITRD)
    # Freeze the reviewed diskless B5 command before reducing its vCPU budget.
    need(BUNDLE['sha'](shlex.join(cmd).encode()) ==
         'e510f41f50dbb2d7353435e051cbe03207e58f653f4b48f527a59fe21184f953', 'changed B5 argv')
    cmd[cmd.index('-smp') + 1] = '2'
    cmd[-1] = b5.CMDLINE.replace('b5_guest', 'b13_guest b13=' + arm)
    return cmd


def launch(work, arm):
    cmd = command(work, arm)
    print(shlex.join(cmd), flush=True)
    for log in ['tty.log', 'hvc.log']:
        (work / log).unlink(missing_ok=True)
    try:
        rc = sp.run(cmd, cwd=work, stdin=sp.DEVNULL, timeout=60).returncode
    except sp.TimeoutExpired:
        rc = 'timeout'
    tty, hvc = ((work / log).read_text(errors='replace') for log in ['tty.log', 'hvc.log'])
    control = '\n'.join(re.findall(r'systemd\[1\]: systemd 263-1 running in system mode|reboot: Power down', tty))
    record = f'{control}\nB13 hvc\n{hvc}B13 rc={rc}\n'
    print(record, end='', flush=True)
    if rc != 0 or 'B13 complete' not in hvc or re.search(r'Kernel panic|BUG:|Oops:|WARNING:', tty):
        print(tty[-2000:])
        raise ValueError('guest failure')
    return check(record, arm)


def check(record, arm):
    """Consume the complete two-channel projection. No fallback from missing evidence."""
    lines = iter(record.split('\n'))

    def expect(value):
        need(next(lines, None) == value, 'expected ' + value)

    def fields(pattern):
        row = next(lines, '')
        m = re.fullmatch(pattern, row)
        need(m, 'unexpected row: ' + row)
        return m.groups()

    need(arm in ('keep', 'cover'), 'unknown arm')
    expect('systemd[1]: systemd 263-1 running in system mode')
    expect('reboot: Power down')
    expect('B13 hvc')
    unit = '/run/systemd/system/b13-observe.service'
    want = '/run/systemd/system/b13.target.wants/b13-observe.service'
    paths = ['/run/b13-marker', unit, '/run/b13-payload']
    roots, runs, objects = [], [], []
    boot = None
    for stage in ['ram', 'switched', 'checked', 'handoff', 'audit']:
        pid, uuid, root, run = fields(
            rf'B13 {stage} pid=([1-9]\d*) boot=([0-9a-f]{{8}}-(?:[0-9a-f]{{4}}-){{3}}[0-9a-f]{{12}}) '
            rf'arm={arm} root=(\d+:\d+) run=(\d+:\d+)')
        boot = boot or uuid
        need(uuid == boot and uuid.replace('-', '').strip('0') and
             (pid != '1') == (stage == 'audit'), 'boot/PID mismatch')
        roots.append(root)
        runs.append(run)
        hidden = arm == 'cover' and stage in ('handoff', 'audit')
        for _ in range(2 if hidden else 1):
            expect('tmpfs /run tmpfs rw,relatime 0 0')
        dev = run.split(':')[0]
        if hidden:
            for path in [*paths, want]:
                expect(path + ' absent')
        else:
            ids = []
            for path, mode, body in zip(paths, ['644', '644', '755'], [None, UNIT, PAYLOAD], strict=True):
                inode, = fields(rf'{re.escape(path)} {dev}:([1-9]\d*) {mode}')
                ids.append(inode)
                expect(f'marker={boot}' if body is None else BUNDLE['sha'](body.encode()) + '  ' + path)
            need(len(set(ids)) == 3 and (not objects or objects == ids), 'changed runtime objects')
            objects = ids
            expect(want + ' -> ../b13-observe.service')
        if not hidden and stage == 'audit':
            seen, = fields(rf'/run/b13-seen {dev}:([1-9]\d*) 644')
            need(seen not in objects, 'receipt aliases input')
            expect('seen=' + boot)
        else:
            expect('/run/b13-seen absent')
    need(roots[0].split(':')[0] != roots[1].split(':')[0] and len(set(roots[1:])) == 1,
         'missing root transition')
    changed_dev = runs[2].split(':')[0] != runs[3].split(':')[0]
    need(len(set(runs[:3])) == 1 and runs[3] == runs[4] and
         (changed_dev if arm == 'cover' else runs[2] == runs[3]), 'unexpected /run transition')
    expect(f"B13 kernel={V2['uts'].decode()} pid1=/usr/lib/systemd/systemd euid=0")
    expect('B13 private peer_pid=1 peer_uid=0')
    for name in ['b13-audit.service', 'b13.target', b6.SERVICE]:
        expect(f'B13 GetUnit {name} FragmentPath=/{b6.SYSTEM}{name} LoadState=loaded')
    if arm == 'keep':
        expect(f'B13 GetUnit b13-observe.service FragmentPath={unit} LoadState=loaded')
    else:
        expect('B13 GetUnit b13-observe.service rc=-2 org.freedesktop.systemd1.NoSuchUnit: '
               'Unit b13-observe.service not loaded.')
    expect('B13 complete public=absent')
    expect('B13 rc=0')
    need(list(lines) == [''], 'trailing or incomplete record')
    return boot


if __name__ == '__main__':
    os.sched_setaffinity(0, sorted(os.sched_getaffinity(0))[:2])
    with tempfile.TemporaryDirectory(prefix='b13-', dir='/tmp') as tmp:
        root = Path(tmp)
        os.environ['TMPDIR'] = tmp
        build(root)
        keep = launch(root, 'keep')
        cover = launch(root, 'cover')
        need(keep != cover, 'repeated guest boot')
        print('B13 pair keep=visible cover=hidden')
