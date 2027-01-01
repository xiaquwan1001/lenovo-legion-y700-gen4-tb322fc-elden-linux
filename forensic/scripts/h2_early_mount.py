#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B15: move a read-only ext4 into /; compare two self-binds and a replacement."""
from dataclasses import dataclass
import gzip
import os
from pathlib import Path
import re
import shlex
import subprocess as sp
import tempfile
import uuid

import h2_early_unit as b5
import h2_early_unit_udevd as b6
from h2_early_file import check_super
from h2_early_root import FILE, lines, mount_unique, number, uid
from h2_early_unit import A1, BUNDLE, HERE, V2, need, sha

ARMS = ('direct', 'bind-root', 'bind-file', 'replace')
INITRD = 'b15.cpio.gz'


def prepare(work, init, challenge):
    (work / 'Image').write_bytes(BUNDLE['pinned'](b5.IMAGE, V2['image']))
    base = BUNDLE['pinned'](b5.BASE / 'a1.cpio.gz', b5.CPIO_SHA)
    stage = work / 'stage'
    for name in ('bin', 'dev', 'proc', 'sys'):
        (stage / name).mkdir(parents=True)
    bb = stage / 'bin/busybox'
    bb.write_bytes(sp.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'usr/bin/busybox'],
                                   input=gzip.decompress(base)))
    bb.chmod(0o755)
    (stage / 'bin/sh').symlink_to('busybox')
    A1['put'](stage / 'init', (HERE / init).read_text(), 0o755)
    src = HERE / 'h2_early_mount.c'
    sp.run(['aarch64-linux-gnu-gcc', '-static', '-O2', '-Wall', '-Wextra', '-Werror',
            src, '-o', stage / 'b15-probe'], check=True)
    print(V2['image'], 'Image')
    print(b5.CPIO_SHA, 'a1.cpio.gz')
    print(sha(src), src.name)
    for path in ('b15-probe', 'init', 'bin/busybox'):
        print(sha(stage / path), path)
    # Only the disk has the marker. Only the initramfs has /b15-initrd.
    marker = stage / FILE.lstrip('/')
    marker.parent.mkdir(parents=True)
    marker.write_bytes(challenge.bytes)
    return stage


def make_ext4(work, stage, fs, *, label=None):
    disk = work / 'b7.raw'
    with disk.open('xb') as f:
        f.truncate(32 << 20)
    options = ['-L', label] if label else []
    sp.run(['mkfs.ext4', '-q', '-b', '4096', '-U', str(fs), '-d', stage, *options, disk], check=True)
    with disk.open('rb') as f:
        f.seek(1024)
        print(check_super(f.read(1024), fs.hex))
    (stage / FILE.lstrip('/')).unlink()
    (stage / 'newroot').mkdir()
    (stage / 'b15-initrd').touch()
    return disk


def build(work, fs, challenge):
    stage = prepare(work, 'h2_early_mount.sh', challenge)
    disk = make_ext4(work, stage, fs)
    b6.pack(work, b'', stage, INITRD)
    return sha(disk)


def command(work, arm):
    need(arm in ARMS, 'unknown arm')
    cmd = b5.qemu_command(work, INITRD, ext4='ro')
    need(BUNDLE['sha'](shlex.join(cmd).encode()) ==
         '6772e826f71e286a41922438809e10d8deb2bf3acc63d9d6576facd2a929ea17', 'changed B5 argv')
    cmd[cmd.index('-smp') + 1] = '2'
    cmd[cmd.index('-append') + 1] = b5.CMDLINE.replace('b5_guest', 'b15_guest b15=' + arm)
    return cmd


@dataclass(frozen=True)
class Snapshot:
    boot: str
    namespace: str
    root: tuple
    file: tuple
    # The three pseudo mounts are moved, not created anew.
    pseudo: dict
    initrd: str


def snapshot(rows, path, arm, fs, challenge, *, partition=None):
    def take():
        return next(rows, [])

    def field(key, value):
        need([key + '=' + value] == take(), key)

    header = take()
    tag = 'B15' if partition is None else 'B16'
    need(len(header) == 5 and header[:3] == [tag, 'path=' + path, 'arm=' + arm] and
         header[3].startswith('boot=') and header[4] == 'kernel=' + V2['uts'].decode(), 'header')
    boot = header[3][5:]
    uid(boot)
    initial = path == '/newroot'
    covered = not initial and arm == 'bind-file'
    mounts, ids = {}, set()
    for _ in range(4 + int(initial or covered)):
        row = take()
        need(len(row) == 10 and row[6] == '-' and row[4] not in mounts and row[0] not in ids,
             'mountinfo framing')
        need(max(number(row[0]), number(row[1])) < 2**31, 'mountinfo ID range')
        ids.add(row[0])
        mounts[row[4]] = row
    targets = {'/', '/proc', '/sys', '/dev', path}
    if covered:
        targets.add(FILE)
    need(targets == mounts.keys(), 'mount set')
    base = mounts['/']
    need(base[1] not in ids, 'root parent')
    if initial:
        need(base[3:9] == ['/', '/', 'rw', '-', 'rootfs', 'rootfs'] and
             mounts[path][1] == base[0], 'initial root')
    pseudo = {}
    for name, kind in (('/dev', 'devtmpfs'), ('/proc', 'proc'), ('/sys', 'sysfs')):
        mid, parent, dev, subtree, _, opts, _, typ, src, flags = mounts[name]
        need(re.fullmatch('0:[1-9][0-9]{0,6}', dev) and parent == base[0] and subtree == '/'
             and typ == src == kind and opts == 'rw,relatime' and flags.split(',')[0] == 'rw',
             'pseudo mount')
        pseudo[name] = mid, dev, flags
    ns = take()
    need(len(ns) == 1 and ns[0].startswith('pid1_mnt='), 'namespace')
    namespace = ns[0].split('=', 1)[1]
    number(namespace)
    dev = mounts[path][2]
    if partition is None:
        node = '/dev/vda'
        need(re.fullmatch('[1-9][0-9]{0,3}:0', dev) and int(dev[:-2]) < 4096, 'virtio dev_t')
    else:
        node, expected = partition
        need(dev == expected, 'mounted partition dev_t')

    def descriptor(kind, target, subtree):
        mount = mounts[target]
        need(mount[2:] == [dev, subtree, target, 'ro,relatime', '-', 'ext4', node,
                           'ro,norecovery'], 'read-only ext4')
        row = take()
        need(len(row) == 6 and row[0] == kind and row[1] == 'mid=' + mount[0] and
             row[2].startswith('unique=') and row[3] == 'dev=' + dev and
             row[4].startswith('ino=') and row[5] == 'ro_ext4=' + fs.hex, 'fd view')
        unique, ino = row[2][7:], row[4][4:]
        mount_unique(unique)
        number(ino)
        return mount[0], unique, dev, ino

    root = descriptor('root', path, '/')
    file = descriptor('file', FILE if covered else path, FILE if covered else '/')
    need(root[3] == '2' and file[3] != '2', 'inode')
    if covered:
        need(mounts[FILE][1] == root[0] and int(file[1]) > int(root[1]), 'file bind')
    else:
        need(root[:2] == file[:2], 'unexpected file mount')
    field('challenge', challenge.hex)
    field('no_xdev', 'EXDEV' if covered else 'same')
    return Snapshot(boot, namespace, root, file, pseudo, base[0] if initial else base[1])


def check(record, arm, fs, challenge, disk_hash):
    """Require the expected control outcome, not just a successful guest exit."""
    need(arm in ARMS and fs.int and challenge.int and fs != challenge and
         re.fullmatch('[0-9a-f]{64}', disk_hash), 'host plan')
    rows = iter(lines(record))
    a, b = (snapshot(rows, path, arm, fs, challenge) for path in ('/newroot', '/'))
    need(list(rows) == [['B15', 'complete'], ['B15', 'poweroff', 'rc=0', 'disk=' + disk_hash]],
         'completion')
    need(uuid.UUID(a.boot) not in (fs, challenge) and a.boot == b.boot and
         a.namespace == b.namespace and a.pseudo == b.pseudo and a.initrd == b.initrd,
         'boot, namespace or moved mount drift')
    need(a.root[2:] == b.root[2:] and a.file[2:] == b.file[2:], 'different object')
    if arm in ('direct', 'bind-file'):
        need(a.root == b.root, 'root changed')
    else:
        need(int(b.root[1]) > int(a.root[1]), 'missing root replacement')
        if arm == 'bind-root':
            need(a.root[0] != b.root[0], 'simultaneous mounts reused a legacy ID')
    return a, b


def run_guest(work, cmd):
    print(shlex.join(cmd), flush=True)
    for path in ('tty.log', 'hvc.log'):
        (work / path).unlink(missing_ok=True)
    try:
        rc = sp.run(cmd, cwd=work, stdin=sp.DEVNULL, timeout=60).returncode
    except sp.TimeoutExpired:
        rc = 'timeout'
    tty, hvc = ((work / path).read_text(errors='replace') for path in ('tty.log', 'hvc.log'))
    faults = r'Kernel panic|BUG:|WARNING:|Oops:|EXT4-fs (?:error|warning)|I/O error|JBD2:.*error'
    if rc != 0 or re.search(faults, tty, re.I) or tty.count('reboot: Power down') != 1:
        print(hvc, tty[-2500:])
        raise ValueError(f'guest failure rc={rc}')
    return hvc


def launch(work, arm, disk_hash):
    cmd = command(work, arm)
    need(sha(work / 'b7.raw') == disk_hash, 'disk changed before boot')
    hvc = run_guest(work, cmd)
    after = sha(work / 'b7.raw')
    record = hvc + f'B15 poweroff rc=0 disk={after}\n'
    print(record, end='', flush=True)
    return record


if __name__ == '__main__':
    os.sched_setaffinity(0, sorted(os.sched_getaffinity(0))[:2])
    with tempfile.TemporaryDirectory(prefix='b15-', dir='/tmp') as tmp:
        root = Path(tmp)
        volume, tag = uuid.uuid4(), uuid.uuid4()
        original = build(root, volume, tag)
        print(f'B15 fs={volume.hex} challenge={tag.hex} disk={original}')
        seen = set()
        for mode in ARMS:
            before, after = check(launch(root, mode, original), mode, volume, tag, original)
            need(before.boot not in seen, 'boot reuse')
            seen.add(before.boot)
        print('B15 direct=continuous bind-root=changed bind-file=covered replace=changed')
