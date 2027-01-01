#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B3: replay archived observations only. No transport, no simulated resets."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import re
import uuid

from h2_ufs_late_frame import ARM, LINE, decode

USB = Path(__file__).resolve().parents[1]
ART = USB / 'reports/artifacts'
B1 = ART / 'dwc3-v19-h2-c1-a4-boot-evidence-20270101'
LOGS = USB.parents[1] / 'device/logs'
FAIL, DIAG, C0 = 'df67ec67', 'bcf466a1', '4a860e6c'
PROD = '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb'
RAM = '7.4.0-rc7-h2-c1-ufs2+'
STEPS = ('journal-flush finished', 'udevd started', 'ssh.service started',
         'sshd: first accepted public key', 'PID1: reboot.target', 'Journal stopped')


def check(ok, label):
    if not ok:
        raise ValueError(label)


def table(path):
    with path.open(encoding='utf-8') as f:
        return list(csv.DictReader(f, delimiter='\t'))


def cuts(events, coverage):
    print('boot8 cut_row J_us remaining_rows same_J_next step_rows(full) CLEAN-STOP_s')
    for key in (FAIL, DIAG, C0):
        boot = [e for e in events if e['boot8'] == key]
        cut, = [e for e in boot if e['event_redacted'].startswith('journald flush timing ')]
        n = int(cut['json_row'])
        left = int(coverage[key]['json_rows']) - n
        # Cut by record, NOT timestamp: the next record may have exactly the same J.
        prefix = [e['event_redacted'] for e in boot if int(e['json_row']) <= n]
        check(not set(STEPS).intersection(prefix), 'later event in prefix')
        idx = {e['event_redacted']: int(e['json_row']) for e in boot}
        same = any(int(e['json_row']) == n + 1 and e['journal_us'] == cut['journal_us']
                   and int(e['seq']) == int(cut['seq']) + 1 and e['event_redacted'] == 'System Journal size'
                   for e in boot)
        mark = coverage[key]['clean_stop_uptime_s']
        if key == FAIL:
            check(left == 0 and not same and mark == '-', 'wrong retained tail')
        else:
            check(left > 0 and same and int(mark) > 0 and all(idx[s] > n for s in STEPS),
                  'missing counterexample')
        print(key, n, cut['journal_us'], left, int(same), ','.join(str(idx.get(s, '-')) for s in STEPS), mark)


def check_events(key, rows, events):
    for event in events:
        if event['boot8'] != key:
            continue
        row = rows[int(event['json_row']) - 1]
        check((event['seq'], event['journal_us'], event['source_us'], event['transport']) ==
              (row['__SEQNUM'], row['__MONOTONIC_TIMESTAMP'],
               row.get('_SOURCE_MONOTONIC_TIMESTAMP', '-'), row['_TRANSPORT']), 'B1 locator')
        if event['event_redacted'].startswith('journald flush timing '):
            check(row.get('SYSLOG_IDENTIFIER') == 'systemd-journald' and
                  row['MESSAGE'].startswith('Time spent on flushing to '), 'cut event')


def private(coverage, events):
    data = LOGS / 'h2-a4-b1-20270101-ddc295'
    marks = re.findall(r'^CLEAN-STOP .+ uptime=([0-9]+) boot_id=([0-9a-f-]{36})$',
                       (data / 'markers').read_text(), re.M)
    ids, roots, args = {}, set(), {}
    print('private: boot8 backend row:J_us (first matching record; - = not in export)')
    for key, cov in coverage.items():
        raw = (data / (key + '.jsonl')).read_bytes()
        check(hashlib.sha256(raw).hexdigest() == cov['sha256_jsonl'], 'B1 digest')
        rows = [json.loads(line) for line in raw.splitlines()]
        bid, = {e['_BOOT_ID'] for e in rows}
        ids[key] = str(uuid.UUID(bid))
        check(bid.startswith(key) and len(rows) == int(cov['json_rows']), 'boot identity')
        check_events(key, rows, events)
        times = [t for t, b in marks if b == ids[key]]
        check(times == ([] if key == FAIL else [cov['clean_stop_uptime_s']]), 'powerlog')
        msgs = [str(e['MESSAGE']) for e in rows]
        uts, = [s.split()[2] for s in msgs if s.startswith('Linux version ')]
        args[key], = [s for s in msgs if s.startswith('Kernel command line: ')]
        fs, = [s.split()[4] for s in msgs if s.startswith('EXT4-fs (sda17): mounted filesystem ')]
        roots.add(uuid.UUID(fs))
        backend, = [s.split()[2] for s in msgs if s.startswith('pstore: Registered ')]
        ram = key in (FAIL, DIAG, C0)
        check((uts, backend) == ((RAM, 'ramoops') if ram else (PROD, 'pstore_blk')), 'backend/UTS')
        reservation = [s for s in args[key].split() if s.startswith('crashkernel=')]
        check(reservation == ([] if ram else ['crashkernel=640M']), 'crash reservation')
        check(not any('reboot: Restarting system' in m for m in msgs), 'unexpected journal LINE')
        fields = {
            'backend': 'pstore: Registered ', 'move_old': 'PStore ',
            'udev_start': 'Starting systemd-udevd.service ',
            'udev_ready': 'Started systemd-udevd.service ',
            'flush_done': 'Finished systemd-journal-flush.service ',
            'abl_copy': 'elden-abl-dump: wrote ', 'bootlog': 'Finished elden-bootlog.service ',
            'blk_fail': 'pstore_blk modprobe failed', 'archive': 'archived console-pstore_blk-0',
            'kd_skip': '[elden-kdump-load] skip: kexec_crash_size=0', 'kd_load': '[elden-kdump-load] loaded:',
        }
        found = []
        for label, prefix in fields.items():
            hit = next((f"{i}:{e['__MONOTONIC_TIMESTAMP']}" for i, e in enumerate(rows, 1)
                        if str(e['MESSAGE']).startswith(prefix)), '-')
            found.append(label + '=' + hit)
        print(key, backend, *found)
    check(len(ids) == 7 and len(roots) == 1 and len(marks) == 6 and args[FAIL] == args[DIAG],
          'coverage, root or C1 args')
    print(f'B1 digests + full IDs=7/7 locators={len(events)} shared sda17 fs UUID=1',
          'CLEAN-STOP=6/7 journal LINE=0/7')
    frames(ids)


def frames(ids):
    logs = LOGS / 'h2-a4-c-20270101-c0'
    d = logs / 'parent2/C0'
    receipt = json.loads((d / 'control.json').read_bytes())
    token = (d / 'challenge.txt').read_text().strip()
    check((receipt['ram'], receipt['prod'], receipt['uts'], receipt['challenge']) ==
          (ids[C0], ids['363323d8'], RAM, token), 'control identity')
    arm, line = [(d / name).read_bytes() for name in ('arm.bin', 'line.bin')]
    expected, = [r for r in table(ART / 'dwc3-v19-h2-c1-a4-c-20270101/controls-1645.tsv')
                 if r['attempt'] == 'C0-2']
    check(hashlib.sha256(line).hexdigest() == expected['line_bin_sha256'] and
          (arm.hex(), line.hex()) == (receipt['arm'], receipt['line']), 'control bytes')
    start = decode(arm, ARM, ids[C0], token).end
    frame = decode(line, LINE, ids[C0], token, arm_end=start)
    print('C0-2 ARM_end', start, 'LINE_seq', frame.seq, frame.line.decode('ascii').rstrip())
    other = (logs / 'failed-C1-boot-1/challenge.txt').read_text().strip()
    for label, raw, boot, nonce in [('wrong_boot', line, ids[FAIL], token),
                                     ('wrong_challenge', line, ids[C0], other),
                                     ('short', line[:-1], ids[C0], token),
                                     ('ARM_only', arm, ids[C0], token)]:
        try:
            decode(raw, LINE, boot, nonce, arm_end=start)
        except ValueError as exc:
            print(label, 'rejected:', exc)
        else:
            raise ValueError('accepted ' + label)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--private', action='store_true', help='also require local B1 and C0 originals')
    options = parser.parse_args()
    coverage = {r['boot8']: r for r in table(B1 / 'coverage.tsv')}
    events = table(B1 / 'events.tsv')
    cuts(events, coverage)
    if options.private:
        private(coverage, events)
