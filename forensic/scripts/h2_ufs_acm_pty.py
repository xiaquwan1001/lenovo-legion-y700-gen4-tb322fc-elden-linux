#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Extract and replay timed ACM disconnect PTY-probe controls. No VM or device."""
import argparse
import json
from pathlib import Path
import re

import h2_ufs_acm as acm
from h2_ufs_acm import need, ufs
import h2_ufs_acm_pairs as pairs

ARMS = ('drop', 'rebind', 'drop-nolog')
SECOND = 10**9
PID1 = pairs.PID1
TIMEOUT = PID1 + 'plymouth-reboot.service: start-post operation timed out'

# Keep probe events and service milestones, not the coloured status UI.
PRINTK = re.compile(rb'(<\d+>\[\s*\d+\.\d{6}\]\[\s*[TC]\d+\] [^\r\n]*)')
KEEP = re.compile(
    rb'\]\s+(?:sda: sda15|up: |room: |sent: |line_result: |wl_end: |'
    rb'console_done: |cons: |space: |pty_room: |insert: |pty_out: )|'
    rb'new high-speed USB device|USB disconnect,|ttyACM0: USB ACM device|'
    rb'reboot: Restarting system|'
    rb'\] systemd\[1\]: (?:Starting plymouth|Started plymouth|'
    rb'Reached target (?:final|reboot)|plymouth-reboot\.service:|Shutting down|'
    rb'systemd-reboot\.service:|Failed to start plymouth)')
HEAD = r'^<4>\[\s*\d+\.\d{6}\]\[\s*T(\d+)\] '
PID1_HEAD = r'^<4>\[\s*\d+\.\d{6}\]\[\s*T1\] '
CONS = re.compile(HEAD + r'cons: \(__arm64_sys_ioctl\+\S+ <- tty_ioctl\) cmd=21533 ret=0$')
SPACE = re.compile(PID1_HEAD + r'space: \(pty_write_room\+\S+ <- tty_buffer_space_avail\) ret=0$')
ROOM = re.compile(PID1_HEAD + r'pty_room: \(tty_write_room\+\S+ <- pty_write_room\) ret=0$')
OUT = re.compile(PID1_HEAD + r'pty_out: \((n_tty_write|do_output_char)\+\S+ <- pty_write\) '
                 r'size=([1-9]\d*) ret=([1-9]\d*)$')
DONE = re.compile(PID1_HEAD + r'console_done: \(\S+ <- redirected_tty_write\) ret=([1-9]\d*)$')


def selected(blob):
    """Return canonical marker lines and selected printks in capture order."""
    text = blob.replace(b'\r\n', b'\n')
    found = []
    for m in re.finditer(rb'(?m)^(H2-[^\r\n]*|ok)$', text):
        found.append((m.start(), m.group(1).decode()))
    for m in PRINTK.finditer(text):
        line = m.group(1)
        if KEEP.search(line):
            found.append((m.start(), line.decode()))
    found.sort()
    return [line for _, line in found]


def probe(line):
    if '] insert:' in line:
        raise ValueError('PID 1 inserted zero bytes into the PTY')
    for kind, rx in (('cons', CONS), ('space', SPACE), ('pty_room', ROOM),
                     ('pty_out', OUT), ('console_done', DONE)):
        m = rx.match(line)
        if m:
            return kind, m.groups()
    if re.search(r'\] (?:cons|space|pty_room|pty_out|console_done):', line):
        raise ValueError('unrecognised probe row: ' + line)
    return None, None


def probes(rows):
    result = []
    for index, line in enumerate(rows):
        kind, groups = probe(line)
        if kind:
            result.append((index, kind, groups))
    return result


def at_index(rows, pattern):
    hits = [i for i, row in enumerate(rows) if re.search(pattern, row)]
    need(len(hits) == 1, 'missing/duplicate: ' + pattern)
    return hits[0]


def extract(d):
    """Validate the unabridged local capture before exporting selected rows."""
    m, serial, hvc, scsi = pairs.capture(d)
    need(m['scenario'] in ARMS and m['at'] in acm.AT and 'pty' in m, 'wrong arm')
    need(m['fixture'] == acm.GUEST_SHA and m['pty'] == acm.PTY_SHA and
         ufs.variant(m) == 'v2' and (m['root'], m['acm'], m['dummy']) ==
         (acm.ROOT_SHA, acm.ACM_SHA, acm.DUMMY_SHA), 'guest input identity')
    if m['scenario'] == 'drop-nolog':
        need(not any(k in m for k in ('serial_before', 'hvc_before', 'step_ns', 'cut_ns')),
             'unexpected intervention on finished nolog')
        return dict(meta=m, header=hvc.decode().splitlines()[:6],
                    before=pairs.snapshots(hvc), cutoff=[], after=[],
                    pre=selected(serial), post=[], scsi=scsi.decode())
    pre, post = pairs.split(m, 'serial', serial)
    a, b = pairs.split(m, 'hvc', hvc)
    need(post.startswith(b'H2-STEP '), 'missing intervention')
    return dict(meta=m, header=a.decode().splitlines()[:6],
                before=pairs.snapshots(a),
                cutoff=pairs.snapshots(b) if m['scenario'] == 'drop' else [], after=[],
                pre=selected(pre), post=selected(post), scsi=scsi.decode())


def review(row):
    m, pre, post = row['meta'], row['pre'], row['post']
    boot, at, case = m['boot'], m['at'], m['scenario']
    req, stop = m['request_ns'], m['stop_ns']
    need(case in ARMS and at in acm.AT and m['start_ns'] < m['arm_ns'] < req < stop,
         'host schedule')
    need(m['fixture'] == acm.GUEST_SHA and m['pty'] == acm.PTY_SHA, 'PTY probe identity')
    disposition = pairs.guest(row)
    markers = re.findall(r'^H2-(\w+) ', '\n'.join(pre + post), re.M)
    before_probes, after_probes = probes(pre), probes(post)

    if case == 'drop-nolog':
        need(m.get('step_ns') is None and m.get('cut_ns') is None and
             'serial_before' not in m and 'hvc_before' not in m, 'unexpected host step')
        need(stop < req + at * SECOND, 'nolog did not finish before intervention')
        need(m['shutdown'] == ['guest-reset'] and m['rc'] == 0 and m['qmp'] ==
             [{'guest': True, 'reason': 'guest-reset'}] and disposition == 'LINE and guest reset',
             'nolog did not complete reboot')
        need(markers == ['ACM', 'LINK', 'UFS', 'PTY', 'ARM', 'GO'], 'nolog markers')
        pid, wait_start, wait_end = pairs.waits(row['before'], 1_500_000, polling=True)
        need(not any(kind in ('cons', 'space', 'pty_room', 'pty_out')
                     for _, kind, _ in before_probes) and not after_probes,
             'unexpected PTY events in nolog')
        pairs.disconnect(m, pre, pid)
        done = [(i, g) for i, kind, g in before_probes if kind == 'console_done']
        need(len(done) > 100, 'too few PID 1 writes')
        ply_start = at_index(pre, PID1 + 'Starting plymouth-reboot.service')
        final = at_index(pre, PID1 + r'Reached target final\.target')
        timeout = at_index(pre, TIMEOUT)
        state_timeout = at_index(pre, PID1 + r"plymouth-reboot.service: State 'stop-sigterm' timed out")
        kill = at_index(pre, PID1 + rf'plymouth-reboot\.service: Killing process {pid} \(plymouthd\) with signal SIGKILL\.')
        failed = at_index(pre, PID1 + r"plymouth-reboot\.service: Failed with result 'timeout'")
        reboot = at_index(pre, PID1 + r'Reached target reboot\.target')
        restart = at_index(pre, r'^<0>.*reboot: Restarting system$')
        line_end = at_index(pre, r'\] line_result: .* <- put_frame\) ret=0$')
        wl_end = at_index(pre, r'\] wl_end: .* <- ufshcd_wl_shutdown\) locks=1$')
        need(ply_start < final < timeout < state_timeout < kill < failed < reboot <
             restart < line_end < wl_end, 'nolog order')
        need(any(timeout < i < kill for i, _ in done), 'no console writes after timeout')
        need(not any('Started plymouth-reboot.service' in s for s in pre), 'unexpected service start')
        return (f'{at} {case} nolog-timeout-restart pid={pid} waits_us={wait_start}-{wait_end} '
                f'pty_out={sum(k == "pty_out" for _, k, _ in before_probes)} '
                f'console_done={len(done)} stop_from_request_ms={(stop-req)/1e6:.3f} {disposition}')

    # Default cmdline: both timed sham/bind arms and the same UFS Image.
    step = m['step_ns']
    need(at * SECOND <= step - req < (at + 1) * SECOND, 'host intervention timing')
    pid, start, end = pairs.waits(row['before'], 1_500_000)
    pairs.disconnect(m, pre, pid)
    action = 'bind' if case == 'rebind' else 'sham'
    need(markers == ['ACM', 'LINK', 'UFS', 'PTY', 'ARM', 'GO', 'STEP'] +
         (['BIND', 'BACK'] if case == 'rebind' else ['SHAM']) and
         post[0] == f'H2-STEP {boot} {action}', 'intervention identity')
    cons = [(i, g) for i, kind, g in before_probes if kind == 'cons']
    need(len(cons) == 1 and int(cons[0][1][0]) == pid, 'TIOCCONS not from Plymouth daemon')
    cons_index = cons[0][0]
    done_pre = [(i, g) for i, kind, g in before_probes if kind == 'console_done']
    out_pre = [(i, g) for i, kind, g in before_probes if kind == 'pty_out']
    need(len(out_pre) > 200 and len(done_pre) > 100, 'too few PTY writes')
    need(all(g[0] in ('n_tty_write', 'do_output_char') and g[1] == g[2]
             for _, g in out_pre), 'non-positive PTY write completion')
    zero = [(i, kind) for i, kind, _ in before_probes if kind in ('space', 'pty_room')]
    need([k for _, k in zero] == ['space', 'pty_room'], 'zero room count/order')
    zero_at = zero[0][0]
    go = at_index(pre, '^H2-GO ')
    final = at_index(pre, PID1 + r'Reached target final\.target')
    timeout_before = at_index(pre, TIMEOUT)
    need(go < cons_index < out_pre[0][0] and out_pre[-1][0] < zero_at and
         done_pre[-1][0] < zero_at and final < timeout_before < zero_at,
         'PTY progress did not stop at zero room')
    need(not any(kind in ('space', 'pty_room', 'insert') for _, kind, _ in after_probes),
         'unexpected zero room after intervention')

    if case == 'drop':
        need('cut_ns' in m and m['shutdown'] == [] and m['rc'] == -9 and
             not m['qmp'] and req + m['cutoff'] * SECOND <= m['cut_ns'] <= stop <
             req + (m['cutoff'] + 1) * SECOND and post ==
             [f'H2-STEP {boot} sham', f'H2-SHAM {boot} unbound'],
             'not a sham cutoff')
        need(not after_probes, 'PTY events resumed without a binding')
        later, first, last = pairs.waits(row['cutoff'], 100_000)
        need(later == pid and first - end > 10_000_000, 'no later sham waits')
        outcome = 'sham-cutoff'
    else:
        need('cut_ns' not in m and m['shutdown'] == ['guest-reset'] and m['rc'] == 0 and
             m['qmp'] == [{'guest': True, 'reason': 'guest-reset'}] and
             0 < stop - step < 30 * SECOND and not row['cutoff'], 'not a prompt rebound reset')
        bind = at_index(post, f'^H2-BIND {boot}$')
        new = at_index(post, r'new high-speed USB device number 3 using dummy_hcd$')
        up = at_index(post, pairs.UP)
        enum = at_index(post, pairs.ENUM)
        back = at_index(post, f'^H2-BACK {boot} configured high-speed$')
        need(bind < new < up < enum < back, 'rebind enumeration order')
        sends = [i for i, s in enumerate(post)
                 if re.search(rf'\[ +T{pid}\] sent: \(n_tty_write\+\S+ <- gs_write\) ret=[1-9]\d*$', s)]
        outs = [(i, g) for i, kind, g in after_probes if kind == 'pty_out']
        dones = [(i, g) for i, kind, g in after_probes if kind == 'console_done']
        need(len(sends) > 0 and len(outs) > 0 and len(dones) > 0 and
             outs[0][0] > bind and dones[0][0] > bind and
             not any(kind == 'cons' for _, kind, _ in after_probes), 'PTY did not resume after bind')
        kill = at_index(post, PID1 + rf'plymouth-reboot\.service: Killing process {pid} \(plymouthd\) with signal SIGKILL\.')
        failed = at_index(post, PID1 + r"plymouth-reboot\.service: Failed with result 'timeout'")
        reboot = at_index(post, PID1 + r'Reached target reboot\.target')
        restart = at_index(post, r'^<0>.*reboot: Restarting system$')
        line_end = at_index(post, r'\] line_result: .* <- put_frame\) ret=0$')
        wl_end = at_index(post, r'\] wl_end: .* <- ufshcd_wl_shutdown\) locks=1$')
        need(any(i < kill for i, _ in outs) and back < restart and
             kill < failed < reboot < restart < line_end < wl_end and
             not any('Started plymouth-reboot.service' in s for s in post), 'rebind outcome drift')
        outcome = 'rebind-timeout-reset'
    return (f'{at} {case} {outcome} pid={pid} waits_us={start}-{end} '
            f'pty_out={len(out_pre)} console_done={len(done_pre)} '
            f'zero_room_index={zero_at} step_to_exit_ms={(stop-step)/1e6:.3f} {disposition}')


def matrix(rows):
    keys = [(r['meta']['at'], r['meta']['scenario']) for r in rows]
    need(keys == [(at, case) for at in acm.AT for case in ARMS], 'incomplete or mixed pairs')
    ids = [r['meta'][field] for r in rows for field in ('boot', 'challenge')]
    need(len(set(ids)) == len(ids) and len({r['meta']['fixture'] for r in rows}) == 1 and
         len({r['meta']['pty'] for r in rows}) == 1, 'mixed guests or reused IDs')
    return [review(r) for r in rows]


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('archive', type=Path)
    p.add_argument('--extract', type=Path,
                   help='directory with 112/130 x drop,rebind,drop-nolog')
    args = p.parse_args()
    if args.extract:
        # Keep each local unabridged capture private; only selected rows go to Git.
        rows = [extract(args.extract / f'{at}-{case}') for at in acm.AT for case in ARMS]
    else:
        rows = json.loads(args.archive.read_text())
    print(*matrix(rows), sep='\n')
    if args.extract:
        with args.archive.open('x') as f:
            json.dump(rows, f, indent=2)
            f.write('\n')
