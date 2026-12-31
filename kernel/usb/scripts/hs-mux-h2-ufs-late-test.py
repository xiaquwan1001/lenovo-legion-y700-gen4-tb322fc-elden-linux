#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Run the normal control's storage/recovery code with regular files only."""
import os
from pathlib import Path
import re
import shlex
import shutil
import struct
import subprocess
import tempfile
import uuid
import zlib

HERE = Path(__file__).resolve().parent
RUNNER = (HERE / 'hs-mux-h2-ufs-late.sh').read_text()
BLOCK = 4096
START = 64
CONFIGS = 'USB_DWC3_H2_LAB PROVE_LOCKING LOCKDEP DEBUG_ATOMIC_SLEEP'.split()
OLD, RAM, PROD, TOKEN = [str(uuid.UUID(int=n)) for n in range(1, 5)]


def require(ok, detail):
    if not ok:
        raise AssertionError(detail)


def put(path, data=''):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data if isinstance(data, bytes) else data.encode())


def frame(kind, case):
    line = b'<0>[   11.222222][    T1] reboot: Restarting system\n'
    boot, token = RAM, TOKEN
    floor = seq = end = 42
    ns = 0
    if kind == 1:
        line = b''
    else:
        if case == 'wrong-uuid':
            boot = OLD
        if case == 'wrong-token':
            token = PROD
        if case == 'bad-line':
            line = line.replace(b'T1', b'T2')
        if case == 'diagnostic':
            kind = 3
        floor = seq = 41 if case == 'before-arm' else 43
        end = seq + 1
        ns = 5_000_000 if case == 'wide' else 200
    body = struct.pack('<BBH16s16sQQQQ88s', 1, kind, len(line), uuid.UUID(boot).bytes,
                       uuid.UUID(token).bytes, floor, seq, end, ns, line)
    corrupt = case == ('bad-arm' if kind == 1 else 'bad-crc')
    return (body + struct.pack('<I', zlib.crc32(body) ^ corrupt)).ljust(512, b'\0')


def make_disk(d, case, size):
    last = max(4095, START + size // BLOCK + 20)
    table = bytearray(4 * BLOCK)
    label = 'other' if case == 'wrong-gpt-name' else 'pstoredump'
    struct.pack_into('<16s16sQQQ72s', table, 14*128, b'T'*16, b'P'*16, START,
                     START + size//BLOCK - 1, 0, label.encode('utf-16le'))
    with (d / 'dev/sda').open('wb') as f:
        f.truncate((last+1)*BLOCK)
        for pos, alt, lba in [(1, last, 2), (last, 1, last-4)]:
            if case == 'missing-gpt' and pos == last:
                continue
            if case == 'split-gpt' and pos == last:
                table[14*128+16] ^= 1
            hdr = bytearray(struct.pack('<8sIIIIQQQQ16sQIII', b'EFI PART', 65536, 92,
                                        0, 0, pos, alt, 6, last-5, b'G'*16, lba,
                                        128, 128, zlib.crc32(table)))
            struct.pack_into('<I', hdr, 16, zlib.crc32(hdr) ^ (case == 'gpt-crc'))
            f.seek(pos*BLOCK)
            f.write(hdr)
            f.seek(lba*BLOCK)
            f.write(table)
    part = d / 'dev/sda15'
    with part.open('wb') as f:
        f.write(b'original' * 512)
        f.truncate(size)
    link = d / 'dev/disk/by-partlabel/pstoredump'
    link.parent.mkdir(parents=True)
    link.symlink_to(part)
    sys = d / 'sys/class/block/sda'
    put(sys / 'dev', '8:0\n')
    put(sys / 'size', str((last+1)*8))
    (sys / 'sda15/holders').mkdir(parents=True)
    (sys.parent / 'sda15').symlink_to(sys / 'sda15')
    for name, value in {'partition': 15, 'dev': '8:15', 'start': START*8,
                        'size': size//512, 'uevent': 'PARTNAME=' + (
                            'other' if case == 'wrong-label' else 'pstoredump')}.items():
        put(sys / 'sda15' / name, str(value) + '\n')


def fixtures(d, case, size):
    for path in ('sys/fs/pstore', 'sys/kernel/tracing/instances', 'sys/module',
                 'sys/class/typec/port0-partner', 'dev', 'tmp', 'bin'):
        (d / path).mkdir(parents=True, exist_ok=True)
    for name, data in {
        'proc/cmdline': 'androidboot.serialno=TESTONLY', 'proc/self/mountinfo': '',
        'proc/swaps': '', 'proc/device-tree/compatible': b'lenovo,elden\0qcom,sm8750\0',
        'proc/lockdep_stats': 'debug_locks: 1', 'proc/sys/kernel/random/uuid': TOKEN,
        'proc/sys/kernel/random/boot_id': OLD,
        'proc/config.gz': ''.join(f'CONFIG_{key}=y\n' for key in CONFIGS if key != case),
        'sys/class/typec/port0/data_role': '[device]',
        'sys/class/typec/port0/power_role': '[sink]',
        'sys/class/udc/a600000.usb/state': 'configured',
        'sys/class/udc/a600000.usb/current_speed': 'high-speed',
        'sys/class/power_supply/qcom-battmgr-bat/capacity': '90',
        'sys/kernel/tracing/kprobe_events': '', 'events': '', 'module': 'stub',
        'arm': frame(1, case), 'line': frame(2, case),
    }.items():
        put(d / name, data)
    make_disk(d, case, size)
    # No fallback to the host PATH; no transport, boot, deployment or module tools.
    for name in ('bash sh awk basename cat cmp cp cut date dirname grep head ls mkdir '
                 'python3 readlink rm rmdir sha256sum tail tee tr').split():
        (d / 'bin' / name).symlink_to(shutil.which(name))
    aliases = {alias: 'exec ' + shlex.quote(shutil.which(name)) + ' "$@"'
               for alias, name in [('stat-real', 'stat'), ('dd-real', 'dd'), ('zgrep', 'grep')]}
    for name, body in {**aliases, **STUBS}.items():
        path = d / 'bin' / name
        put(path, '#!/bin/sh\nset -eu\n' + body + '\n')
        path.chmod(0o700)


STUBS = {
    'uname': 'cat "$D/uts"', 'qbootctl': 'echo "Active slot: _b"',
    'lsmod': ':', 'ps': ':', 'systemctl': 'test "$1" != reboot', 'sync': ':',
    'stat': '''case "$2" in
        0x*) case "$3" in */sda15) echo '0x8 0xf';; */sda) echo '0x8 0x0';; *) exit 91;; esac;;
        *) exec stat-real "$@";; esac''',
    'blockdev': '''case "$1" in
        --getss) echo 4096;;
        --getsize64) if [ "$CASE" = wrong-size ] && [ "$2" = "$P" ]; then echo 8192
                     else stat-real -c %s "$2"; fi;;
        *) exit 92;; esac''',
    'insmod': '''[ "$4" = "blkdev=$P" ]
        [ -s "$D/out/rollback.txt" ] && [ -s "$D/out/gpt0-backup.bin" ] || exit 93
        echo A >>"$D/events"
        dd-real if="$D/arm" of="$P" conv=notrunc status=none
        [ "$CASE" != insmod-error ] || exit 9
        mkdir "$D/sys/module/h2_blk_late"''',
    'dd': '''for arg do
        case "$arg" in
            if="$P"|if="$D/dev/sda"|if=sector) ;;
            of="$P")
                [ "$1" = if=sector ] && [ -s "$D/out/result.txt" ] &&
                    [ -s "$D/out/line.bin" ] && [ -s "$D/out/line.txt" ] || exit 94
                echo D >>"$D/events"
                [ "$CASE" != dd-error ] || exit 8
                dd-real "$@"
                if [ "$CASE" = readback ]; then
                    printf X | dd-real of="$P" bs=1 seek=8000 conv=notrunc status=none
                fi
                exit 0;;
            if=*|of=*) exit 95;;
        esac
        done
        exec dd-real "$@"''',
}

# Only the transport and steps outside the storage transaction are stubbed.
# The actual POSIX guard runs via sh; mutations happen at hand-off boundaries.
TRANSPORT = r'''
TAB=fixture peer=fixture idcmd=fixture
P=$D/dev/sda15; export P
SER=TESTONLY
old=$OLD
MODULE=$D/module
echo "$PROD" >"$D/uts"
state() { :; }
link() { :; }
wait_wlan() { :; }
put() {
    cp "$1" "$3"
    case $CASE:${3##*/} in
        bad-staging:sector) printf X >>"$3" ;;
        drift-serial:sector) echo androidboot.serialno=DIFFERENT >"$D/proc/cmdline" ;;
        drift-size:sector) printf X >>"$P" ;;
        drift-part:sector) echo PARTNAME=other >"$D/sys/class/block/sda15/uevent" ;;
        drift-disk:sector) printf X >>"$D/dev/sda" ;;
        drift-gpt:sector) printf X | dd-real of="$D/dev/sda" conv=notrunc status=none ;;
        drift-tail:sector) printf X | dd-real of="$P" bs=1 seek=20000 conv=notrunc status=none ;;
        drift-boot:sector) echo "$OLD" >"$D/proc/sys/kernel/random/boot_id" ;;
        bad-backup:h2_blk_late.ko|late-backup:sector) printf X >>"$OUT/part.backup.img" ;;
        changed-backup:h2_blk_late.ko) printf X | dd-real of="$OUT/part.backup.img" bs=1 seek=8000 conv=notrunc status=none ;;
        changed-plan:h2_blk_late.ko) printf X >>"$OUT/rollback.txt" ;;
        remove-gpt:h2_blk_late.ko) rm "$OUT/gpt0-primary.bin" ;;
        stale-part:h2_blk_late.ko) printf X | dd-real of="$P" conv=notrunc status=none ;;
    esac
}
usb() { sh -c "$*"; }
run() {
    [[ $2 == *'systemctl reboot' ]] || return 96
    echo R >>"$D/events"
    if [[ $CASE != arm-only && $CASE != offline ]]; then
        echo L >>"$D/events"
        dd-real if="$D/line" of="$P" conv=notrunc status=none
    fi
    [[ $CASE != request-error ]] || return 255
}
wait_new() {
    [[ $CASE != offline ]] || return 1
    now=$NEW
    echo "$now" >"$D/proc/sys/kernel/random/boot_id"
    echo "$PROD" >"$D/uts"
    rmdir "$D/sys/module/h2_blk_late"
}
'''


def harness(d, size):
    def section(start, end):
        a = RUNNER.index(start)
        return RUNNER[a:RUNNER.index(end, a)]

    script = (section('set -euo pipefail', 'OUT=$(realpath') +
              'OUT=$D/out; BUNDLE=$D; here=$VERIFY\n' +
              section('mkdir "$OUT"', 'opts=(') +
              section('# One POSIX helper', '# Verify local inputs') +
              section('prod_gate "$PROD" "$old" pre', '# Deploy variant') +
              'ram=$RAM; echo "$UTS" >"$D/uts"; echo "$ram" >"$D/proc/sys/kernel/random/boot_id"\n' +
              section('ram_gate "$UTS" "$ram"', 'device/scripts/fixture-screen-teardown.sh') +
              RUNNER[RUNNER.index('phase=evidence\n'):])
    # Redirect *every* absolute device path, even those in the generated script.
    require(re.fullmatch(r'/[\w./-]+', str(d)), 'unsupported temporary directory')
    script = re.sub(r'(?<![\w/])/(?:tmp|dev|sys|proc)/', lambda m: str(d) + m[0], script)
    require(script.count('[ -b ') == 2 and '125829120' in script, 'fixture guard mismatch')
    script = script.replace('[ -b ', '[ -f ').replace('125829120', str(size))
    script = script.replace('prod_gate "$PROD" "$old" pre', TRANSPORT + '\nprod_gate "$PROD" "$old" pre')
    require(not any(s in script for s in ('device/scripts/', 'ssh ', 'scp ', 'fastboot ',
                                           'deploy-modules', 'device-ctl')), 'unmocked transport')
    put(d / 'run', script)


def exercise(case, rc, events):
    with tempfile.TemporaryDirectory(prefix='h2-offline-') as tmp:
        d = Path(tmp)
        size = (120 if case == 'normal' else 1) << 20
        fixtures(d, case, size)
        harness(d, size)
        env = dict(D=tmp, VERIFY=str(HERE), PATH=str(d / 'bin'), CASE=case, OLD=OLD,
                   RAM=RAM, NEW=PROD, LC_ALL='C', PYTHONDONTWRITEBYTECODE='1')
        if case == 'override':
            env['H2_BLOCK_PART'] = 'other'
        proc = subprocess.run(['bash', 'run'], cwd=d, env=env, timeout=60, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        actual = ''.join((d / 'events').read_text().split())
        out = d / 'out'
        detail = f'{case}: rc={proc.returncode} events={actual}\n{proc.stdout}'
        require((proc.returncode, actual) == (rc, events), detail)
        require(('PASS UFS-defer' in proc.stdout) == (rc == 0), detail)
        if rc and case != 'override':
            require((out / 'STOP.txt').is_file(), detail)
        if 'A' in events:
            for name in ['rollback.txt', 'gpt0-primary.bin', 'gpt0-backup.bin',
                         'part.backup.img', 'arm.bin']:
                require((out / name).stat().st_size > 0, detail)
        if 'R' in events and case != 'offline':
            expected = frame(1 if case == 'arm-only' else 2, case)
            require((out / 'line.bin').read_bytes() == expected, detail)
            if case == 'before-arm':
                require('LINE precedes ARM' in (out / 'line.txt').read_text(), detail)
        if case == 'readback':
            report = (out / 'restore.txt').read_text().splitlines()[-1].split()
            require(len(report) == 2 and report[0].split('=')[1] != report[1].split('=')[1], detail)
        if 'D' in events and case not in ('dd-error', 'readback'):
            require('PASS pstoredump restored' in proc.stdout, detail)
            require((d / 'dev/sda15').read_bytes() == (out / 'part.backup.img').read_bytes(), detail)
        else:
            require('PASS pstoredump restored' not in proc.stdout, detail)
        print(f'{case:22} rc={rc} ARM={events.count("A")} late={events.count("L")} '
              f'restore={events.count("D")} reboot={events.count("R")}', flush=True)


if __name__ == '__main__':
    tests = [
        (0, 'ARLD', ['normal']), (2, '', ['override']),
        (1, '', ['wrong-label', 'wrong-size', 'wrong-gpt-name', 'missing-gpt', 'split-gpt',
                 'gpt-crc', 'bad-backup', 'changed-backup', 'changed-plan', 'remove-gpt',
                 'stale-part', *CONFIGS]),
        (1, 'A', ['bad-arm', 'insmod-error']), (1, 'AR', ['offline']),
        (4, 'ARD', ['arm-only']), (4, 'ARLD', ['bad-line', 'diagnostic', 'before-arm', 'wide']),
        (1, 'ARL', ['bad-crc', 'wrong-uuid', 'wrong-token', 'drift-serial', 'drift-boot',
                    'drift-gpt', 'drift-size', 'drift-disk', 'drift-part', 'drift-tail',
                    'bad-staging', 'late-backup']),
        (8, 'ARLD', ['dd-error']), (1, 'ARLD', ['readback']), (5, 'ARLD', ['request-error']),
    ]
    for code, trace, cases in tests:
        for name in cases:
            exercise(name, code, trace)
    print(f'PASS {sum(len(row[2]) for row in tests)} isolated cases')
