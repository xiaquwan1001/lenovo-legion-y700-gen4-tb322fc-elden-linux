#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B11: compare PID 1 activation to the journal in the same diskless QEMU boot."""
import argparse
import io
from pathlib import Path
import re
import subprocess as sp
import tarfile
import tempfile

import h2_early_unit as b5
import h2_early_unit_udevd as b6
from h2_early_clock_check import check, decode, match, replay, sha as digest
from h2_early_unit import A1, BASE, HERE, need, sha


def build(work, late):
    base, stage = b6.prepare(work)
    b5.compile_query(work, '-DB6', *(['-DB6_LATE'] if late else []))
    (work / 'b5-query').rename(stage / 'b5-query')
    sp.run(['aarch64-linux-gnu-gcc', '-O2', '-Wall', '-Wextra', '-Werror', '-I',
            A1['SID'] / 'usr/include/systemd', HERE / 'h2_early_clock.c', './libsystemd.so.0',
            '-o', stage / 'usr/bin/b11-clock'], cwd=work, check=True)
    # Add just the matching vendor journald/flush units and wants, not all of Debian.
    tar = sp.check_output(['dpkg-deb', '--fsys-tarfile', BASE / 'systemd_263-1_arm64.deb'])
    units = ['systemd-journald.service', 'systemd-journal-flush.service',
             'systemd-journald.socket', 'systemd-journald-dev-log.socket']
    manifest = ''
    with tarfile.open(fileobj=io.BytesIO(tar)) as archive:
        for path in ['usr/bin/journalctl', 'usr/lib/systemd/systemd-journald',
                     *(b6.SYSTEM + unit for unit in units)]:
            member = archive.getmember('./' + path)
            need(member.isfile(), path)
            dest = stage / path
            dest.write_bytes(archive.extractfile(member).read())
            dest.chmod(member.mode)
            manifest += f'{sha(dest)}  /{path}\n'
        for unit in units:
            target = 'sysinit' if unit.endswith('.service') else 'sockets'
            rel = b6.SYSTEM + target + '.target.wants/' + unit
            member = archive.getmember('./' + rel)
            need(member.issym() and member.linkname == '../' + unit, rel)
            (stage / rel).symlink_to(member.linkname)
    print(manifest, end='')
    A1['put'](stage / 'etc/b11-hashes', manifest)
    A1['put'](stage / 'usr/bin/b11-check', (HERE / 'h2_early_clock.sh').read_text(), 0o755)
    init = (HERE / 'h2_early_unit.sh').read_text()
    before = '''echo 'B6 private=socket public=absent'
    /usr/bin/b11-check before
    /usr/bin/b11-check early >/run/b11.early 2>&1 &
    reader=$!'''
    after = '''echo 'B6 complete public=absent'
        wait "$reader"
        cat /run/b11.early
        /usr/bin/b11-check after'''
    for anchor, replacement in [('/newroot/var/log\n', '/newroot/var/log/journal\n'),
                                ('--log-target=kmsg', '--log-target=journal-or-kmsg'),
                                ('for d in dev proc sys run;',
                                 'echo "B11 initial=$(cat /proc/sys/kernel/random/boot_id)"\nfor d in dev proc sys run;'),
                                ("echo 'B6 private=socket public=absent'", before),
                                ("echo 'B6 complete public=absent'", after)]:
        need(init.count(anchor) == 1, 'unexpected B5 wrapper')
        init = init.replace(anchor, replacement)
    A1['put'](stage / 'init', init, 0o755)
    b6.pack(work, base, stage, 'b11.cpio.gz')


def report(tty, hvc, rc, late):
    # Store the contiguous JSONL window, not another copy of all early kernel lines.
    control = ''.join(m[0] + '\n' for m in re.finditer(
        r'B5 pre-switch .*|B11 initial=.*|systemd\[1\]: systemd 263-1 running in system mode|reboot: Power down', tty))
    need(rc == 0 and hvc.endswith('B11 end\n') and
         not re.search(r'Kernel panic|BUG:|\bOops:|WARNING:|B5 (?:reject|error)|B6 incomplete', tty + hvc),
         'guest failure')
    boot = match(r'B11 initial=(\S+)', control)
    head, raw = hvc.removesuffix('B11 end\n').split('B11 journal\n')
    need(match(r'([0-9a-f]{64})  /run/b11\.jsonl', head) == digest(raw), 'journal transfer')
    rows = decode(raw)
    need(rows and rows[0].get('__SEQNUM') == '1', 'missing journal start in fresh guest')
    begin, result = check(control, head, rows, expected_boot=boot, late=late)
    window = ''.join(raw.splitlines(keepends=True)[begin:])
    record = (control + 'B11 hvc\n' + head + 'B11 window=' + digest(window) + '\n' +
              window + 'B11 end\nB11 rc=0\n' + result + '\n')
    need(replay(record, expected_boot=boot, late=late) == result, 'projection mismatch')
    print(record, end='')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--late', action='store_true')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='b11-', dir='/tmp') as tmp:
        work = Path(tmp)
        build(work, args.late)
        tty, hvc, rc = b5.launch(work, 'b11.cpio.gz')
        try:
            report(tty, hvc, rc, args.late)
        except ValueError:
            print(tty[-1500:], hvc.partition('B11 journal')[0], rc)
            raise
