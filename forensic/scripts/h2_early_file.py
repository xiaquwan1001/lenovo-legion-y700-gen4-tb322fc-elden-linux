#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B7: per-round ext4 records across isolated UFS2 QEMU boots. No disk input."""
import argparse
from dataclasses import dataclass
import hashlib
from pathlib import Path
import re
import shutil
import struct
import subprocess as sp
import tempfile
import uuid
import zlib

import h2_early_unit as b5
import h2_early_unit_udevd as b6
from h2_early_unit import A1, HERE, V2, need, sha

UTS = V2['uts'].decode()
PLAN = struct.Struct('<16s16s32s32s')
SLOT = struct.Struct('<4sHH96s16s32s16s8QI16sI')
ZERO = bytes(SLOT.size)
UID = r'[0-9a-f]{32}'
BOOT = r'[0-9a-f-]{36}'


def digest(data):
    return hashlib.sha256(data).digest()


def one(pattern, text):
    matches = re.findall('^' + pattern + '$', text, re.M)
    need(len(matches) == 1, 'expected once: ' + pattern)
    return matches[0]


def uid(value):
    key = uuid.UUID(value)
    need(key.int and value in (str(key), key.hex), 'invalid ID')
    return key.bytes


@dataclass(frozen=True)
class Round:
    challenge: str
    fs: str

    def plan(self):
        need(uid(self.challenge) != uid(self.fs), 'duplicate IDs')
        return PLAN.pack(uid(self.challenge), uid(self.fs), bytes.fromhex(V2['image']),
                         digest((b5.CMDLINE + '\n').encode()))


def record(plan, seq, boot, previous=None, sample=None):
    invocation, *numbers = sample or (bytes(16), *([0] * 9))
    buf = SLOT.pack(b'B7v1', SLOT.size, seq, plan, uid(boot), digest(previous) if previous else bytes(32),
                    invocation, *numbers, bytes(16), 0)
    return buf[:-4] + struct.pack('<I', zlib.crc32(buf[:-4]))


def evidence(hvc, *, late=False):
    """Rebuild the post record from the B6 console stream, not from disk."""
    sample = (r'B6 systemd-udevd\.service sample_us=\[(\d+),(\d+)\] (\S+) ActiveEnterTimestampMonotonic=(\d+) '
              rf'InvocationID=({UID}) end_id=({UID}) NRestarts=0 MainPID=(\d+) ExecMainStartTimestampMonotonic=(\d+)')
    prefix = 'B6 ' + b6.SERVICE + ' sample_us='
    lines = hvc.splitlines()
    rows = [i for i, line in enumerate(lines) if line.startswith(prefix)]
    need((len(rows) == 2 if late else 3 <= len(rows) <= 32) and hvc.count('B6 evidence=') == 1,
         'sample count')
    # Never silently skip a bad pre-sample. B6 labels and discards precisely
    # one torn read if its Get sequence straddles the event.
    crossed = None
    marker = 'B6 discard event-in-sample'
    if marker in hvc:
        need(len(rows) >= 4 and hvc.count(marker) == 1 and lines[rows[-3] + 1] == marker, 'discard position')
        crossed = re.fullmatch(sample, lines[rows.pop(-3)])
        need(crossed, 'bad discarded sample')
    last = [re.fullmatch(sample, lines[i]) for i in rows[-3:]]
    need(all(last), 'incomplete sample')
    first, second = last[-2:]
    identity = uid(first[5])
    need(all(uid(m[5]) == uid(m[6]) == identity for m in last), 'invocation drift')
    need(first[3] == second[3] == 'active/running', 'post state')
    kind = 'readback-only' if late else 'same-invocation-bracket'
    event, pre_end = map(int, one(rf'B6 evidence={kind} event_us=(\d+) pre_end_us=(\d+)', hvc))
    c, d, e, f = (int(m[i]) for m in (first, second) for i in (1, 2))
    pid, start = int(first[7]), int(first[8])
    need(0 < start <= event < c <= d < e <= f and pid > 1, 'post ordering or process')
    need(all((int(m[4]), int(m[7]), int(m[8])) == (event, pid, start) for m in (first, second)), 'post drift')
    if late:
        need(not pre_end and 'B7 claim-only detached' in hvc and 'B7 post_us=' not in hvc, 'not late')
        return None
    pre = last[0]
    a, b = int(pre[1]), int(pre[2])
    need(pre.group(3, 4) == ('activating/start', '0') and 0 < a <= b == pre_end < event, 'pre-sample')
    if crossed:
        need(uid(crossed[5]) == uid(crossed[6]) == identity and int(crossed[4]) == event and
             b < int(crossed[1]) <= event <= int(crossed[2]) < c, 'not a crossing')
    need('B7 claim-only' not in hvc, 'conflicting outcomes')
    before, written, synced = map(int, one(r'B7 post_us=(\d+) written_us=(\d+) fdatasync_ok_us=(\d+) detached', hvc))
    need(f <= before <= written <= synced, 'write timing')
    return identity, start, a, b, event, c, e, d, f, pid


def slots(text):
    rows = [s for s in text.splitlines() if s.startswith('B7 slot')]
    need(len(rows) == 3, 'slot count')
    return b''.join(bytes.fromhex(one(rf'B7 slot{i}=([0-9a-f]{{512}})', row)) for i, row in enumerate(rows))


def validate(round_, setup, hvc, reader, raw, *, late=False):
    """Compare all 768 bytes with independently generated records; never scan for a usable suffix."""
    boot = one('B5 guest_boot_id=(' + BOOT + ')', hvc)
    need(len({uid(i) for i in (round_.challenge, round_.fs, setup, boot, reader)}) == 5, 'boot reuse')
    need(one(rf'B7 claim boot=({UID}) fs=({UID})', hvc) == (uid(boot).hex(), uid(round_.fs).hex()), 'claim identity')
    need('B6 complete public=absent' in hvc and 'B6 incomplete' not in hvc, 'incomplete')
    plan = round_.plan()
    seed = record(plan, 0, setup)
    claim = record(plan, 1, boot, seed)
    sample = evidence(hvc, late=late)
    post = ZERO if late else record(plan, 2, boot, claim, sample)
    need(raw == seed + claim + post, 'record mismatch')
    return 'claim-only' if late else 'same-invocation-bracket'


def build(work, late, *flags):
    base, stage = b6.prepare(work)
    libs = stage / b6.LIB
    b5.compile_query(work, '-DB6', '-DB7', f'-DB7_UTS="{UTS}"', *flags, *(['-DB6_LATE'] if late else []),
                     '-Wl,--no-as-needed', f'-Wl,-rpath-link,{libs}', libs / 'libcrypto.so.3', libs / 'libz.so.1')
    (work / 'b5-query').rename(stage / 'b5-query')
    return base, stage


def check_super(sb, fs, *, pending=False):
    # Primary ext4 superblock, offset 1024. See Documentation/filesystems/ext4/super.rst.
    need(len(sb) == 1024 and sb[0x68:0x78] == uid(fs), 'superblock identity')
    magic, state = struct.unpack_from('<HH', sb, 0x38)
    compat, incompat, ro = struct.unpack_from('<III', sb, 0x5c)
    need(magic == 0xef53 and struct.unpack_from('<I', sb, 0x18)[0] == 2 and compat & 4,
         'expected journaled ext4 with 4 KiB blocks')
    # A live journaled mount can set both RECOVER and ORPHAN_PRESENT. Never
    # accept that state for a normal B7 boot, or after B10 recovery.
    need(state == 1 and bool(incompat & 4) == pending and (pending or not ro & 0x10000)
         and not any(sb[0xe8:0xec]) and not any(sb[0x194:0x198]),
         'unexpected state, recovery, orphan or error indication')
    return f'state={state} compat={compat:#x} incompat={incompat:#x} ro_compat={ro:#x} last_orphan=0 errors=0'


def exercise(work, late, negatives):
    base, stage = build(work, late)
    round_ = Round(uuid.uuid4().hex, uuid.uuid4().hex)
    disk = work / 'b7.raw'
    with disk.open('xb') as f:
        f.truncate(32 << 20)
    sp.run(['mkfs.ext4', '-q', '-U', str(uuid.UUID(round_.fs)), '-b', '4096', disk], check=True)
    etc = stage / 'etc'
    etc.mkdir(exist_ok=True)
    (etc / 'b7.plan').write_bytes(round_.plan())
    print('B7 expected challenge=' + round_.challenge, 'fs=' + round_.fs, 'plan=' + round_.plan().hex())
    seen, initrds = set(), {}
    disk_hash = sha(disk)

    def boot(action, refusal=None):
        nonlocal disk_hash
        readonly = action == 'read' or refusal is not None
        control = action == 'prepare' or readonly
        init = 'h2_early_file.sh' if control else 'h2_early_unit.sh'
        A1['put'](stage / 'init', (HERE / init).read_text(), 0o755)
        if control:
            A1['put'](etc / 'b7.action', 'read' if readonly else 'prepare')
        else:
            (etc / 'b7.action').unlink(missing_ok=True)
        need(sha(disk) == disk_hash, 'disk changed between boots')
        print('B7 phase=' + action, 'disk_before=' + disk_hash)
        b6.pack(work, base, stage, 'b7.cpio.gz')
        role = action if control else 'observer'
        initrd = sha(work / 'b7.cpio.gz')
        need(initrds.setdefault(role, initrd) == initrd, 'initrd changed')
        tty, hvc, rc = b5.launch(work, 'b7.cpio.gz', ext4='ro' if readonly else 'rw')
        for line in tty.splitlines():
            m = re.search(r'B5 pre-switch .*|\[ +[\d.]+\]\[ +T\d+\] (?:systemd\[1\]: (?:systemd 263-1 running'
                          r' in system mode|Started systemd-udevd.*)|EXT4-fs .*|reboot: Power down|Kernel panic.*)', line)
            if m:
                print(m[0])
        print(hvc, end='')
        after = sha(disk)
        print('B7 rc=' + str(rc), 'disk_after=' + after)
        need(not readonly or after == disk_hash, 'read-only image changed')
        disk_hash = after
        faults = r'Kernel panic|BUG:|WARNING:|Oops:|EXT4-fs (?:error|warning)|I/O error|JBD2:.*error'
        need(rc == 0 and 'reboot: Power down' in tty and not re.search(faults, tty, re.I), 'guest fault')
        if not readonly:
            with disk.open('rb') as f:
                f.seek(1024)
                sb = f.read(1024)
            print('B7 super after=' + action, check_super(sb, round_.fs), 'sha256=' + digest(sb).hex())
        if control:
            key = one(rf'B7 boot=({BOOT}) kernel=' + re.escape(UTS), hvc)
            mode = 'ro' if readonly else 'rw'
            if refusal:
                need(f'B7 refuse {refusal}\nB7 incomplete\n' in hvc and 'B7 slot' not in hvc and
                     'B7 complete' not in hvc, 'wrong refusal')
            else:
                need(f'B7 {action} fs={round_.fs} mode={mode} detached\nB7 complete\n' in hvc, 'control boot')
        else:
            key = one('B5 guest_boot_id=(' + BOOT + ')', hvc)
            if action == 'reuse':
                need('B7 refuse occupied detached\nB6 incomplete\n' in hvc and 'B7 claim ' not in hvc
                     and 'B7 post_us=' not in hvc and 'B6 complete' not in hvc, 'reclaimed')
            else:
                b6.check(tty, hvc, rc, late)
        need(uid(key) not in seen, 'duplicate guest')
        seen.add(uid(key))
        return key, hvc

    def readback():
        reader, text = boot('read')
        raw = slots(text)
        result = validate(round_, setup, hvc, reader, raw, late=late)
        print('B7 verified=' + result, 'file_sha256=' + digest(raw).hex())
        return raw

    setup, _ = boot('prepare')
    (etc / 'b7.setup').write_bytes(uid(setup))
    _, hvc = boot('late' if late else 'write')
    original = readback()
    boot('reuse')
    need(readback() == original, 'file changed on reuse')
    if negatives:
        wrong = Round(round_.challenge, uuid.uuid4().hex)
        (etc / 'b7.plan').write_bytes(wrong.plan())
        boot('wrong-fs', 'fs expected=' + wrong.fs)
        (etc / 'b7.plan').write_bytes(round_.plan())
        # Damage only a copy after both readbacks. Do not truncate the block device.
        saved = disk.rename(work / 'original.raw')
        shutil.copyfile(saved, disk)
        sp.run(['debugfs', '-w', '-R', 'set_inode_field /b7/round size 767', disk], check=True)
        need(sha(saved) == disk_hash and sha(disk) != disk_hash, 'truncation fixture')
        disk_hash = sha(disk)
        boot('truncated', 'size=767')
    print(f'B7 guests={len(seen)} reuse=refused record=unchanged')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--late', action='store_true', help='expect a claimed file without a post record')
    parser.add_argument('--negatives', action='store_true', help='two more read-only boots: wrong FS and short file')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='b7-', dir='/tmp') as tmp:
        exercise(Path(tmp), args.late, args.negatives)
