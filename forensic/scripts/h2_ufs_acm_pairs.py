#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Extract and replay two timed sham/bind pairs. No VM or hardware access."""
import argparse
import json
from pathlib import Path
import re

import h2_ufs_acm as acm
from h2_ufs_acm import digest, need, recovery, sha, ufs

ARMS = ('drop', 'rebind')
SECOND = 10**9


def split(m, name, data):
    n = m[name + '_before']
    need(0 < n <= len(data) and digest(data) == m[name + '_sha256'] and
         digest(data[:n]) == m[name + '_before_sha256'], name + ' capture/prefix')
    return data[:n], data[n:]


def snapshots(data):
    # hvc0 carries the last four rows once per second. Never join rows
    # across snapshots or retain a group cut in half at the host boundary.
    groups = data.decode().replace('\r\n', '\n').split('A1 snapshot\n')
    full = [s.splitlines() for s in groups[1:] if s.endswith('\n') and len(s.splitlines()) == 4]
    # After a host cutoff the last rows repeat until QEMU exits; keep the
    # latest distinct snapshots so old copies are not mistaken for new samples.
    unique = []
    for group in full:
        if group not in unique:
            unique.append(group)
    return unique[-3:]


def waits(groups, min_span, *, polling=False):
    need(groups, 'need complete snapshots')
    pid = None
    rows = []
    seen = set()
    for group in groups:
        have = set()
        for row in group:
            fields = row.split()
            need(len(fields) == 11, 'sample columns')
            kind = fields[4]
            if kind not in ('systemd', 'plymouthd'):
                # The plymouth client also polls an event loop and can occupy
                # one of the four slots; it is not a console writer.
                continue
            stack = fields[-1].split(',')
            if kind == 'systemd' and polling:
                need(fields[2:10] == '1 0 systemd S do_epoll_wait epoll_pwait - -'.split() and
                     stack[0] == 'do_epoll_wait' and '__arm64_sys_epoll_pwait' in stack, 'PID 1 poll')
            elif kind == 'systemd':
                need(stack[:2] == ['wait_woken', 'n_tty_write'] and
                     fields[2:10] == '1 0 systemd S wait_woken writev console -'.split() and
                     'redirected_tty_write' in stack and '__arm64_sys_writev' in stack, 'PID 1 stack')
            else:
                pid = pid or int(fields[2])
                need(stack[:2] == ['wait_woken', 'n_tty_write'] and
                     fields[2:10] == f'{pid} 1 plymouthd S wait_woken write ttyGS0 blocking'.split()
                     and pid > 1 and '__arm64_sys_write' in stack, 'Plymouth stack')
            have.add(kind)
            row = tuple(fields)
            if row not in seen:
                seen.add(row)
                rows.append(row)
        need(have == {'systemd', 'plymouthd'}, 'snapshot missing console waiters')
    rows.sort(key=lambda f: int(f[0]))
    first = last = None
    for fields in rows:
        start, end = int(fields[0]), int(fields[1])
        need(0 < start <= end and (last is None or last < start <= last + 2_000_000), 'sample order/gap')
        first = first or start
        last = end
    need(last - first >= min_span, 'short sampling span')
    return pid, first, last


# Exclude Plymouth's own coloured reprints, including copies of kprobe
# messages. Keep the real printk after a carriage-return status update.
EVENTS = re.compile(r'  sda: sda15|USB disconnect|ttyACM0:|using dummy_hcd|\] (?:up|room|sent|line_result|wl_end):'
                    r'|reboot: Restarting|systemd\[1\]: (?:Starting plymouth|Started plymouth|Reached target '
                    r'(?:final|reboot)|plymouth-reboot.service:)')


def events(data, after, *, extra=None):
    rows = []
    for line in data.splitlines():
        if line.startswith(b'H2-') or line == b'ok':
            rows.append(line.decode())
        elif re.match(rb'^<\d+>\[ *\d+\.\d{6}\]\[ *[CT]\d+\] ', line):
            s = line.decode()
            if EVENTS.search(s) or (after and '] console_done:' in s) or (extra and extra.search(s)):
                rows.append(s)
    return rows


def capture(d):
    """Validate the unabridged local capture *before* exporting selected rows."""
    m = json.loads((d / 'run.json').read_bytes())
    serial, hvc, scsi = ((d / f).read_bytes() for f in ('serial.log', 'hvc0.log', 'stderr'))
    need(hvc.count(b'boot=') == 1 and digest(serial) == m['serial_sha256'] and
         digest(hvc) == m['hvc_sha256'], 'capture/boot')
    need(sha(d / 'guest.cpio.gz') == m['initrd'] and sha(acm.GUEST) == m['fixture'], 'guest input')
    disk = recovery.synthetic(m['challenge'])
    need(recovery.fingerprints(disk) == m['backup'] and digest(disk) == m['original'], 'synthetic LU')
    pos = recovery.OFFSET
    disk[pos:pos+512] = bytes.fromhex(m['arm_hex'])
    need(digest(disk) == m['arm_disk'], 'ARM disk')
    slot = recovery.match_slot(d / 'blk.raw', disk)
    need(slot.hex() == m['final_hex'] and digest(disk) == m['writer_disk'], 'final disk')
    acm.check_capture(m, serial, scsi, slot)
    return m, serial, hvc, scsi


def extract(d):
    m, serial, hvc, scsi = capture(d)
    pre, post = split(m, 'serial', serial)
    a, b = split(m, 'hvc', hvc)
    need(post.startswith(b'H2-STEP ') and 'pty' not in m, 'cut point or wrong experiment')
    return dict(meta=m, header=a.decode().splitlines()[:6], before=snapshots(a),
                cutoff=snapshots(b) if m['scenario'] == 'drop' else [], pre=events(pre, False),
                post=events(post, True), scsi=scsi.decode())


def ordered(rows, *patterns):
    """First hits must be in order. The same call can return many times."""
    indexes = []
    for pattern in patterns:
        i = next((i for i, row in enumerate(rows) if re.search(pattern, row)), -1)
        need(i >= 0 and (not indexes or i > indexes[-1]), 'missing/out of order: ' + pattern)
        indexes.append(i)
    return [rows[i] for i in indexes]


UP = r'\] up: \(acm_set_alt\+\S+ <- gserial_connect\) ret=0$'
ENUM = r'\] cdc_acm .* ttyACM0: USB ACM device$'
PID1 = r'\[ +T1\] systemd\[1\]: '


def guest(row):
    m = row['meta']
    boot = m['boot']
    need(ufs.variant(m) == 'v2' and (m['root'], m['acm'], m['dummy']) ==
         (acm.ROOT_SHA, acm.ACM_SHA, acm.DUMMY_SHA), 'guest identity')
    need(row['header'] == ['A1 consoles=ttyAMA0 ttyGS0 tty0', 'Before=systemd-reboot.service',
                           'TimeoutStartUSec=1min 30s', 'TimeoutStopUSec=15s',
                           f'boot={boot} clock=MONOTONIC_us format=1', ' debug_locks:                             1'],
         'wrong sampler/service')
    serial = ('\n'.join(row['pre'] + row['post']) + '\n').encode()
    return acm.check_capture(m, serial, row['scsi'].encode(), bytes.fromhex(m['final_hex']))


def disconnect(m, pre, pid):
    boot = m['boot']
    ordered(pre, UP, ENUM, '^H2-ACM ', r'\] usb 1-1: USB disconnect, device number 2$',
            f'^H2-LINK {boot} drop ', f"^H2-UFS {m['pci']} sda 4096 0:0:0:49488$", '^H2-ARM ', '^ok$',
            '^H2-GO ', PID1 + 'Starting plymouth-reboot.service',
            rf'\[ +T{pid}\] room: \(tty_write_room\+\S+ <- gs_write_room\) ret=0$',
            PID1 + 'Reached target final.target')
    need(sum('] up:' in s for s in pre) == 1 and sum('USB disconnect' in s for s in pre) == 1,
         'initial link drift')


def review(row):
    m, pre, post = row['meta'], row['pre'], row['post']
    boot, at, case = m['boot'], m['at'], m['scenario']
    req, step, stop = m['request_ns'], m['step_ns'], m['stop_ns']
    need(case in ARMS and at in acm.AT and m['start_ns'] < m['arm_ns'] < req < step < stop and
         at * SECOND <= step - req < (at + 1) * SECOND, 'host schedule')
    pid, start, end = waits(row['before'], 1_500_000)
    disposition = guest(row)
    disconnect(m, pre, pid)
    action = 'bind' if case == 'rebind' else 'sham'
    markers = ['ACM', 'LINK', 'UFS'] + (['PTY'] if 'pty' in m else []) + ['ARM', 'GO', 'STEP']
    markers += ['BIND', 'BACK'] if case == 'rebind' else ['SHAM']
    need(re.findall(r'^H2-(\w+) ', '\n'.join(pre + post), re.M) == markers and
         len(post) >= 2 and post[0] == f'H2-STEP {boot} {action}', 'intervention identity')
    timed_out = PID1 + 'plymouth-reboot.service: start-post operation timed out'
    need(not re.search(r'sent:|reboot.target|Restarting system|Killing process|Failed with result', '\n'.join(pre))
         and not any('Started plymouth-reboot.service' in s for s in pre)
         and not any('USB disconnect' in s for s in post), 'early progress/link drift')
    if case == 'drop':
        ordered(pre, PID1 + 'Reached target final.target', timed_out)
        need(post == [post[0], f'H2-SHAM {boot} unbound'] and 'cut_ns' in m and not m['shutdown'] and
             req + m['cutoff'] * SECOND <= m['cut_ns'] <= stop < req + (m['cutoff'] + 1) * SECOND,
             'not a sham cutoff')
        later, first, last = waits(row['cutoff'], 100_000)
        need(later == pid and first - end > 10_000_000, 'no later sham waits')
        outcome = 'sham-cutoff'
    else:
        need('cut_ns' not in m and not row['cutoff'] and m['shutdown'] == ['guest-reset'] and
             m['rc'] == 0 and 0 < stop - step < 30 * SECOND and post[1] == f'H2-BIND {boot}' and
             f'H2-BACK {boot} configured high-speed' in post, 'not a prompt rebind/reset')
        ordered(post, r'new high-speed USB device number 3 using dummy_hcd$', UP, ENUM, '^H2-BACK ')
        writes = (UP, rf'\[ +T{pid}\] sent: \(n_tty_write\+\S+ <- gs_write\) ret=[1-9]\d*$',
                  r'\[ +T1\] console_done: \(do_iter_readv_writev\+\S+ <- redirected_tty_write\) ret=[1-9]\d*$')
        ordered(post, *writes)
        if any(re.search(timed_out, s) for s in pre):
            # Job already timed out before the host command; the rebound
            # writes let PID 1 finish the pending stop and kill the client.
            outcome = 'rebind-after-timeout'
            service = [PID1 + rf'plymouth-reboot.service: Killing process {pid} \(plymouthd\) with signal SIGKILL\.',
                       PID1 + "plymouth-reboot.service: Failed with result 'timeout'"]
        else:
            # Without a pending timeout, the first successful console writes
            # let the start job complete; no kill is expected.
            outcome = 'rebind-started'
            service = [PID1 + 'Started plymouth-reboot.service']
        ordered(post, *writes, *service, PID1 + 'Reached target reboot.target',
                '^<0>.*reboot: Restarting system$', r'\[ +T1\] line_result: .* <- put_frame\) ret=0$',
                r'\[ +T1\] wl_end: .* <- ufshcd_wl_shutdown\) locks=1$')
    return (f'{at} {action} {outcome} pid={pid} waits_us={start}-{end} '
            f'step_to_exit_ms={(stop-step)/1e6:.3f} {disposition}')


def matrix(rows):
    keys = [(r['meta']['at'], r['meta']['scenario']) for r in rows]
    need(all('pty' not in r['meta'] for r in rows), 'use the PTY matrix for instrumented guests')
    need(keys == [(at, case) for at in acm.AT for case in ARMS], 'incomplete or mixed pairs')
    ids = [r['meta'][field] for r in rows for field in ('boot', 'challenge')]
    need(len(set(ids)) == len(ids) and len({r['meta']['fixture'] for r in rows}) == 1, 'mixed guests or reused IDs')
    return [review(row) for row in rows]


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('archive', type=Path)
    p.add_argument('--extract', type=Path, help='directory with 112-drop, 112-rebind, 130-drop, 130-rebind')
    args = p.parse_args()
    if args.extract:
        rows = [extract(args.extract / f'{at}-{case}') for at in acm.AT for case in ARMS]
    else:
        rows = json.loads(args.archive.read_text())
    print(*matrix(rows), sep='\n')
    if args.extract:
        with args.archive.open('x') as f:
            json.dump(rows, f, indent=2)
            f.write('\n')
