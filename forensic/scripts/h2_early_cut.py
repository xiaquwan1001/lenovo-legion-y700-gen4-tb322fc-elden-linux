#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B10: stop only a private QEMU writer; compare two views of the same ext4 bytes."""
import argparse
from pathlib import Path
import re
import shlex
import shutil
import signal
import struct
import subprocess as sp
import tempfile
import time
import uuid

import h2_early_file as b7
from h2_early_file import A1, HERE, UTS, b5, b6, need, one, sha, uid
from h2_early_samples import project

INITRD = 'b10.cpio.gz'
RECEIPTS = {
    's': r'B10 cut=s post_us=(\d+) written_us=(\d+) fdatasync_ok_us=(\d+) open',
    'j': r'B10 cut=j post_us=(\d+) written_us=(\d+) dir_fsync_ok_us=(\d+) open',
    'w': r'B10 cut=w post_us=(\d+) written_us=(\d+) fdatasync=skipped open',
}
# (guest action, block device, mount)
PHASES = {
    'prepare': ('prepare', 'rw', 'rw'),
    'writer': (None, 'rw', 'rw'),
    'raw': ('read', 'ro', 'ro,noload'),
    'locked': ('recover', 'ro', 'ro'),
    'recovery': ('recover', 'rw', 'ro'),
    'reopen': ('read', 'ro', 'ro,noload'),
}


def interrupt(work, cut):
    """Kill our own child on the first complete guest receipt, never on a timer as evidence."""
    cmd = b5.qemu_command(work, INITRD, ext4='rw', writeback=True)
    print(shlex.join(cmd), flush=True)
    log = work / 'hvc.log'
    log.unlink(missing_ok=True)
    match = re.compile('^' + RECEIPTS[cut] + '\n', re.M)
    deadline = time.monotonic() + 60
    received = None
    with sp.Popen(cmd, cwd=work, stdin=sp.DEVNULL) as proc:
        try:
            while proc.poll() is None and time.monotonic() < deadline:
                if log.exists() and match.search(log.read_text(errors='replace')):
                    received = time.monotonic_ns()
                    break
                time.sleep(.001)
        finally:
            if proc.poll() is None:
                proc.kill()
            rc = proc.wait()
    print('B10 host_seen_ns=' + str(received), 'reaped_ns=' + str(time.monotonic_ns()))
    tty = (work / 'tty.log').read_text(errors='replace')
    hvc = log.read_text(errors='replace')
    if received is None:
        print(tty[-2000:], hvc, flush=True)
        raise ValueError('no receipt observed before termination')
    return tty, hvc, rc


def expected(plan, setup, tty, hvc, cut):
    # Do not obtain B8's expected boot from the hvc stream it is verifying.
    boot = str(uuid.UUID(one(rf'B10 writer_boot=({b7.UID})', tty)))
    need(one(r'B5 pre-switch /run dev:inode=(\d+:\d+)', tty) ==
         one(r'B5 post-switch /run dev:inode=(\d+:\d+)', hvc), 'switch_root')
    need('systemd[1]: systemd 263-1 running in system mode' in tty and
         f'B5 kernel={UTS} pid1=/usr/lib/systemd/systemd euid=0\n' in hvc and
         hvc.count(': OK\n') == 12 and hvc.count(' match=yes\n') == 2 and
         'B6 /run/udev/io.systemd.Udev=socket\n' in hvc and
         'GetUnit b5-control.service rc=-2 org.freedesktop.systemd1.NoSuchUnit:' in hvc,
         'missing package or observer checks')
    need(one(rf'B7 claim boot=({b7.UID}) fs=({b7.UID})', hvc) == (uid(boot).hex(), plan.fs), 'claim')
    need(hvc.count('B6 evidence=') == 1 and hvc.count('B10 cut=') == 1 and
         re.fullmatch(RECEIPTS[cut], hvc.splitlines()[-1]) and
         hvc.endswith('\n') and not re.search(r'detached|B6 complete|B7 post_us=|B7 claim-only', hvc),
         'missing or conflicting interruption receipt')
    before, written, *synced = map(int, one(RECEIPTS[cut], hvc))
    observation = project(hvc, expected_boot=boot)
    sample = observation.bracket_fields()
    need(one(r'B6 evidence=same-invocation-bracket event_us=(\d+) pre_end_us=(\d+)', hvc) ==
         (str(observation.event_us), str(observation.pre[1])), 'evidence mismatch')
    need(observation.post[-1][1] <= before <= written and (not synced or written <= synced[0]), 'receipt order')
    seed = b7.record(plan.plan(), 0, setup)
    claim = b7.record(plan.plan(), 1, boot, seed)
    return seed + claim + b7.record(plan.plan(), 2, boot, claim, sample)


def classify(data, target):
    # An intact seed with two empty slots is NOT a retained claim. An isolated
    # event or a damaged slot cannot be promoted to a shorter valid experiment.
    need(len(data) == len(target) == 3 * b7.SLOT.size, 'wrong size')
    for n, kind in enumerate(('seed', 'claim', 'event'), 1):
        if data == target[:n * b7.SLOT.size] + b7.ZERO * (3 - n):
            return kind
    raise ValueError('damaged, foreign or discontinuous record')


def observation(phase, fs, tty, hvc, rc, *, journal=False):
    action, block, mount = PHASES[phase]
    if journal and phase == 'writer':
        # The pinned 7.4 build always emits both messages for this control.
        for notice in ('The data=journal mount option is deprecated and support will be removed in January 2028',
                       'Warning: mounting with data=journal disables delayed allocation, '
                       'dioread_nolock, O_DIRECT and fast_commit support!'):
            need(tty.count('EXT4-fs: ' + notice) == 1, 'missing data=journal warning')
            tty = tty.replace('EXT4-fs: ' + notice, '')
    need(not re.search(r'Kernel panic|BUG:|WARNING:|Oops:|EXT4-fs (?:error|warning)|I/O error|JBD2:.*error|'
                       r'barriers disabled|B5 (?:reject|error)|B7 refuse|B6 incomplete', tty + hvc, re.I), 'fault')
    need(one(r'B10 BLKROGET=(\d) mount=(\S+) cache=(.+)', hvc) ==
         (str(int(block == 'ro')), mount, 'write back'), 'cache, block or mount mode')
    want_log = phase in ('locked', 'recovery')
    for marker, count in [('recovery required on readonly filesystem', int(want_log)),
                          ('write access will be enabled during recovery', int(phase == 'recovery')),
                          ('recovery complete', int(phase == 'recovery')),
                          ('write access unavailable, cannot proceed', int(phase == 'locked'))]:
        need(tty.count(marker) == count, marker)
    if phase == 'writer':
        need(rc == -signal.SIGKILL and 'reboot:' not in tty and 'unmounting filesystem' not in tty,
             'not a killed writer')
        key = one(rf'B5 guest_boot_id=({b7.BOOT})', hvc)
    else:
        need(rc == 0 and 'reboot: Power down' in tty, 'control boot')
        key = one(rf'B7 boot=({b7.BOOT}) kernel=' + re.escape(UTS), hvc)
        if phase == 'locked':
            need(hvc.endswith('B10 mount refused EROFS\nB7 incomplete\n') and
                 'B7 slot' not in hvc and 'B7 complete' not in hvc and 'mounted filesystem' not in tty,
                 'not an EROFS control')
            return key
        need(hvc.endswith(f'B7 {action} fs={fs} mode={mount[:2]} detached\nB7 complete\n') and
             'B7 incomplete' not in hvc and 'unmounting filesystem' in tty, 'control readback')
    mode = {'rw': 'r/w with ordered data mode', 'ro,noload': 'ro without journal',
            'ro': 'ro with ordered data mode'}[mount]
    if journal and phase == 'writer':
        mode = 'r/w with journalled data mode'
    need(tty.count(f'EXT4-fs (vda): mounted filesystem {uuid.UUID(fs)} {mode}.') == 1, 'mount evidence')
    return key


def debugfs(image, command):
    # Only generated 32 MiB files after QEMU exits. Never open for write.
    result = sp.run(['debugfs', '-R', command, image], capture_output=True, check=True, text=True,
                    env={'LC_ALL': 'C', 'PATH': '/usr/sbin:/usr/bin'})
    need(re.fullmatch(r'debugfs [^\n]+\n', result.stderr), 'debugfs: ' + result.stderr)
    return result.stdout


def compare_media(saved, recovered, reads, target, *, positive):
    """Check the actual home block, not just mount messages or the RECOVER bit."""
    def block(data, n):
        part = data[n * 4096:(n + 1) * 4096]
        need(n > 0 and len(part) == 4096, 'block outside fixture')
        return part

    a, b = saved.read_bytes(), recovered.read_bytes()
    need(len(a) == len(b) == 32 << 20, 'image size')
    delta = [i for i in range(len(a) // 4096) if a[i*4096:(i+1)*4096] != b[i*4096:(i+1)*4096]]
    home = int(debugfs(saved, 'bmap /b7/round 0'))
    need(home == int(debugfs(recovered, 'bmap /b7/round 0')) and
         block(a, home)[:768] == reads['raw'] and block(b, home)[:768] == reads['recovery'], 'home bytes')
    print('B10 home=' + str(home), 'changed=' + ','.join(map(str, delta)))
    # Journal inode 8 belongs to these newly formatted images. Cross-check the
    # big-endian header against debugfs; zero start is not a block replay.
    for image, data in [(saved, a), (recovered, b)]:
        jblk = int(debugfs(image, 'bmap <8> 0'))
        magic, kind, _, size, _, _, seq, start, err = struct.unpack_from('>9I', block(data, jblk))
        need((magic, kind, size, err) == (0xc03b3998, 4, 4096, 0), 'journal header')
        log = debugfs(image, 'logdump -a')
        need(log.startswith(f'Journal starts at block {start}, transaction {seq}\n'), 'logdump mismatch')
        print(f'B10 journal={image.name} super={jblk} start={start} seq={seq}')
        print(log, end='')
        if image == recovered:
            need(not start, 'journal still active')
            continue
        matches = []
        for logical in re.findall(rf'^  FS block {home} logged at journal block (\d+) ', log, re.M):
            physical = int(debugfs(image, 'bmap <8> ' + logical))
            buf = block(a, physical)
            need(physical != home, 'journal alias')
            matches.append(buf)
            print(f'B10 journal_data={logical} physical={physical} file_sha256={b7.digest(buf[:768]).hex()}')
        if positive:
            # A tag alone is insufficient. Require a following commit of the
            # same transaction as the final tag in this simple, non-wrapping log.
            tail = log.rpartition(f'  FS block {home} logged at journal block ')
            desc = re.findall(r'^Dumping descriptor block, sequence (\d+),', tail[0], re.M)
            need(start and matches and desc and
                 f'Found expected sequence {desc[-1]}, type 2 (commit block)' in tail[2] and
                 matches[-1] == block(b, home) and matches[-1][:768] == target
                 and home in delta and reads['raw'] != target, 'no differential journal control')


def exercise(work, cut):
    base, stage = b7.build(work, False, '-DB10')
    plan = b7.Round(uuid.uuid4().hex, uuid.uuid4().hex)
    disk = work / 'b7.raw'
    saved = work / 'saved.raw'
    with disk.open('xb') as f:
        f.truncate(32 << 20)
    sp.run(['mkfs.ext4', '-q', '-U', str(uuid.UUID(plan.fs)), '-b', '4096', disk], check=True)
    etc = stage / 'etc'
    etc.mkdir(exist_ok=True)
    (etc / 'b7.plan').write_bytes(plan.plan())
    (etc / 'b10.cut').write_text(cut)
    print('B10 expected cut=' + cut, 'challenge=' + plan.challenge,
          'fs=' + plan.fs, 'plan=' + plan.plan().hex())
    seen = {uid(plan.challenge), uid(plan.fs)}
    previous = sha(disk)
    initrds = {}
    results, reads = {}, {}
    for phase, (action, block, _) in PHASES.items():
        if phase == 'recovery':
            # This is the ONLY recovery mount on writable media. Never pass it
            # the interrupted original, even after the two block-RO controls.
            disk.rename(saved)
            shutil.copyfile(saved, disk)
            need(not saved.samefile(disk) and sha(saved) == previous, 'not an independent copy')
        need(sha(disk) == previous, 'disk changed between VMs')
        print('B10 phase=' + phase, 'disk_before=' + previous)
        init = 'h2_early_file.sh' if action else 'h2_early_unit.sh'
        A1['put'](stage / 'init', (HERE / init).read_text(), 0o755)
        if action:
            A1['put'](etc / 'b7.action', action)
        else:
            (etc / 'b7.action').unlink()
        b6.pack(work, base, stage, INITRD)
        initrd = sha(work / INITRD)
        need(initrds.setdefault(action, initrd) == initrd, 'initrd drift')
        if phase == 'writer':
            tty, hvc, rc = interrupt(work, cut)
        else:
            tty, hvc, rc = b5.launch(work, INITRD, ext4=block, writeback=True)
        for line in tty.splitlines():
            m = re.search(r'B5 pre-switch .*|B10 writer_boot=.*|\[ +[\d.]+\]\[ +T\d+\] (?:systemd\[1\]: (?:systemd 263-1 running'
                          r' in system mode|Started systemd-udevd.*)|EXT4-fs[: ].*|JBD2:.*|reboot:.*|Kernel panic.*)', line)
            if m:
                print(m[0])
        print(hvc, end='')
        after = sha(disk)
        print('B10 rc=' + str(rc), 'disk_after=' + after, flush=True)
        need((after == previous) == (block == 'ro'), 'unexpected disk change or no change')
        previous = after
        with disk.open('rb') as f:
            f.seek(1024)
            sb = f.read(1024)
        pending = phase in ('writer', 'raw', 'locked')
        print('B10 super', b7.check_super(sb, plan.fs, pending=pending), 'sha256=' + b7.digest(sb).hex())
        key = observation(phase, plan.fs, tty, hvc, rc, journal=cut == 'j')
        need(uid(key) not in seen, 'ID reuse')
        seen.add(uid(key))
        if phase == 'prepare':
            setup = key
            (etc / 'b7.setup').write_bytes(uid(setup))
        elif phase == 'writer':
            target = expected(plan, setup, tty, hvc, cut)
            original = after
        elif phase != 'locked':
            data = reads[phase] = b7.slots(hvc)
            results[phase] = classify(data, target)
            print('B10 visible=' + results[phase], 'file_sha256=' + b7.digest(data).hex())
    need(reads['recovery'] == reads['reopen'], 'unstable recovery')
    compare_media(saved, disk, reads, target, positive=cut == 'j')
    need(sha(saved) == original and sha(disk) == previous, 'offline inspection changed media')
    need(cut == 'w' or results['recovery'] == 'event', 'no event after sync and recovery')
    print('B10 original=' + original, 'raw=' + results['raw'], 'recovery=' + results['recovery'], 'guests=6')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    control = parser.add_mutually_exclusive_group()
    control.add_argument('--skip-sync', action='store_true', help='stop on pwrite return; do not call fdatasync')
    control.add_argument('--journal-control', action='store_true', help='data=journal + directory fsync control')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='b10-', dir='/tmp') as tmp:
        exercise(Path(tmp), 'j' if args.journal_control else 'w' if args.skip_sync else 's')
