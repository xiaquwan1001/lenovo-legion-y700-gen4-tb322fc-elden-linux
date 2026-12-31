#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Replay one A1 device control and the guest matrix. A timeout alone fails."""
import hashlib
import os
from pathlib import Path
import re
import runpy
import sys


def need(condition, why):
    if not condition:
        raise ValueError(why)


ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / 'kernel/usb/reports/artifacts'
BASE_PACK = ART / 'dwc3-v19-h2-c1-20261229/pack.txt'
A2_PACK = ART / 'dwc3-v19-h2-c1-a2-20261231/pack.txt'
ARMS = {'plymouth.ignore-serial-consoles': 'ignore-serial', 'nosplash': 'nosplash'}


def c1_pack():
    """An external pack can select a known bundle, never supply its own hashes."""
    requested = os.environ.get('H2_PACK')
    if not requested:
        return BASE_PACK
    data = Path(requested).read_bytes()
    for trusted in (BASE_PACK, A2_PACK):
        if data == trusted.read_bytes():
            return trusted
    raise ValueError('unknown or mixed C1 pack')


def ram_image(reference, candidate, actual=None):
    """Pinned v2 C1 boot: allow one exact header edit, not arbitrary user-supplied hashes."""
    expected, = [s.split()[0] for s in BASE_PACK.read_text().splitlines() if s.endswith('  boot-h2.img')]
    parse = runpy.run_path(str(ROOT / 'device/scripts/boot-img-cmdline.py'))['parse']
    baseline = parse(reference)
    need(hashlib.sha256(baseline['raw']).hexdigest() == expected and baseline['header_version'] == 2,
         'wrong C1 baseline')
    check_cmdline(baseline, candidate.read_bytes(), actual)


def check_cmdline(baseline, data, actual):
    token = os.environ.get('H2_CMD_TOKEN', 'plymouth.ignore-serial-consoles')
    need(token in ARMS, 'unknown C1 cmdline arm')
    start, size = baseline['cmdline_off'], baseline['cmdline_len']
    need(data[:start] == baseline['raw'][:start] and data[start + size:] == baseline['raw'][start + size:],
         'modified non-cmdline bytes')
    cmdline = baseline['cmdline']
    variant = data != baseline['raw']
    if variant:
        cmdline += ' ' + token
    else:
        need('H2_CMD_TOKEN' not in os.environ, 'requested arm missing from C1 boot')
    need(data[start:start + size] == cmdline.encode().ljust(size, b'\0'), 'unexpected C1 cmdline delta')
    if actual is not None:
        line, = actual.read_text().splitlines()
        words, prefix = line.split(), cmdline.split()
        # ABL appends platform metadata, never a second console or Plymouth option.
        need(words[:len(prefix)] == prefix and
             all(s.startswith(('androidboot.', 'msm_drm.', 'hqsysfs.', 'ufsffu.')) and '=' in s
                 for s in words[len(prefix):]), 'unexpected effective RAM cmdline')
    arm = ARMS[token] if variant else 'original'
    print('PASS C1 boot cmdline', arm, 'sha256=' + hashlib.sha256(data).hexdigest())


def rows(file):
    return [s.split() for s in file.read_text().splitlines() if re.match(r'^\d+ ', s) and len(s.split()) == 11]


def device(d):
    boot, prod = [(d / f).read_text().split('boot_id=')[1].splitlines()[0] for f in ('ram.txt', 'restored.txt')]
    readback = (d / 'sample-readback.txt').read_text()
    path = d / 'samples.txt'
    h = hashlib.sha256(path.read_bytes()).hexdigest()
    need(f'PASS cleanup boot={boot} current={prod} sha256={h}' in readback and
         path.read_text().startswith(f'boot={boot} clock=MONOTONIC_us format=1\n'), 'sample identity')
    arm = (d / 'sample-arm.txt').read_text().splitlines()
    need({'Conflicts=', 'Before=', 'DefaultDependencies=no', 'PASS sampler armed'} <= set(arm), 'unit ordering')
    history = (d / 'sample-history.txt').read_text().split('\nboot=')
    need(history[1].startswith(boot + '\n') and history[2].startswith(prod + '\n'), 'journal boot')
    times = [int(re.search(r'^(\d+\.\d{6}) ' + k + '$', history[1], re.M)[1].replace('.', ''))
             for k in ('plymouth-starting', 'plymouth-started', 'final-target', 'reboot-service-finished', 'journal-stopped')]
    need(times == sorted(times), 'shutdown order')
    start, started, final, _, end = times
    data = rows(path)
    need(len(data) == len(path.read_text().splitlines()) - 1 and
         all(int(a[0]) <= int(a[1]) <= int(b[0]) for a, b in zip(data, data[1:])), 'sample format/order')
    for who in ('1', 'plymouthd', 'plymouth'):
        hits = [r for r in data if (r[2] == who or r[4] == who)]
        stacks = [r for r in hits if ',' in r[10]]
        late = [r for r in stacks if final < int(r[0]) <= int(r[1]) < end]
        need(any(start < int(r[0]) < started for r in stacks) and (late or who == 'plymouth'), who)
        print(who, 'samples', len(hits), 'symbolic', len(stacks), 'post-final symbolic', len(late),
              'D:console_lock', sum(r[5:7] == ['D', 'console_lock'] for r in hits), 'last_us', hits[-1][1])
    need(any(r[4] == 'systemd-shutdow' and int(r[0]) > final for r in data), 'PID 1 exec')
    print('PASS observer', boot, 'final_us', final, 'read back on', prod)


def shutdown_trace(path, boot):
    """Verify the overlapping DCTL capture, not coverage beyond process exit."""
    lines = path.read_text().splitlines()
    need(lines and lines[0] == f'boot={boot} clock=mono format=1', 'shutdown trace identity')
    need(not any(re.search(r'invalid=[1-9]|partial=[1-9]|reason=(limit|read-error|poll-error)', s)
                 for s in lines), 'shutdown trace gaps')
    events = [s.split(maxsplit=1)[1] for s in lines if re.match(r'^\d+\.\d+ ', s)]
    need(events.count('H2-armed') == events.count('H2-reboot') == 1, 'trace marks')
    arm, reboot = events.index('H2-armed'), events.index('H2-reboot')
    need(arm < reboot and 'dwc3_h2_command' in events[arm:reboot] and
         'ksys_sync' in events[reboot+1:], 'trace overlap')
    dctl = [s for s in events if s.startswith('DCTL=')]
    need(dctl and events.index(dctl[0]) in range(arm+1, reboot) and
         all(re.fullmatch(r'DCTL=[0-7][0-9a-f]{7} RS=0', s) for s in dctl), 'trace DCTL')
    boundary = [s for s in lines if s.startswith(('alive_us=', 'end_us='))]
    need(boundary, 'no coverage boundary')
    print('shutdown trace: DCTL writes', len(dctl), 'last observer record:', boundary[-1],
          '(later kernel execution unknown)')


def fault_files(d, boot, restored=None):
    """File integrity only. Do not infer recovery or causality from this check."""
    suffix = '' if restored else '-live-final'
    for kind, name, clock in [('trace', 'trace', 'mono'), ('sample', 'samples', 'MONOTONIC_us')]:
        path = d / (name + suffix + '.txt')
        arm = (d / (kind + '-arm.txt')).read_text().splitlines()
        need(any(s.startswith('boot=' + boot + ' ') for s in arm) and
             {'Before=', 'Conflicts=', 'DefaultDependencies=no', 'StandardOutput=null', 'StandardError=null',
              'ActiveState=active', 'PASS trace armed' if kind == 'trace' else 'PASS sampler armed'} <= set(arm),
             kind + ' observer ordering/identity')
        data = path.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        receipt = (d / (kind + suffix + '-readback.txt')).read_text().splitlines()
        prefix = f'boot={boot} current={restored} unit=absent' if restored else f'live boot={boot}'
        need(f'{prefix} bytes={len(data)} sha256={digest}' in receipt and
             data.startswith(f'boot={boot} clock={clock} format=1\n'.encode()), kind + ' receipt')
        if kind == 'trace':
            shutdown_trace(path, boot)
        else:
            samples = rows(path)
            need(len(samples) == len(data.splitlines()) - 1 and any(r[2] == '1' and ',' in r[10] for r in samples),
                 'PID 1 samples')
    print('PASS fault observer file integrity only', boot)


def matrix(root):
    q = root / 'guest'
    local = set((q / 'root.sha256').read_text().splitlines())
    target = {h + '  usr/' + f for h, f in re.findall(r'^([a-f0-9]{64})  (.+)$', (root / 'device-userspace.txt').read_text(), re.M)}
    need(len(target) == 12 and target <= local, 'device vs guest files')
    print('PASS 12/12 userspace hashes')
    identities = set()
    for arm in ('disconnected', 'nolog', 'ignore-serial', 'no-gs', 'nosplash'):
        for i in range(1, 5 if arm == 'disconnected' else 3):
            label = f'{arm}-{i}'
            def file(ext):
                return q / (label + '.' + ext + '.txt')
            out = file('out').read_text()
            need(out.startswith('arm= ' + arm + ' image= '), label + ' arm')
            identities.add(out.split(' args=')[0].split(' image= ')[1])
            log = file('log').read_text()
            data = rows(file('samples'))
            head = file('samples').read_text().splitlines()
            need({'TimeoutStartUSec=1min 30s', 'TimeoutStopUSec=15s', 'Before=systemd-reboot.service',
                  'A1 udc_count=0', 'A1 consoles=ttyAMA0 ' + ('' if arm == 'no-gs' else 'ttyGS0 ') + 'tty0'} <= set(head), label + ' gates')
            need('Reached target final.target' in log and 'Kernel panic' not in log, label + ' final')
            gs = [int(r[0]) for r in data if r[4:10] == ['plymouthd', 'S', 'wait_woken', 'write', 'ttyGS0', 'blocking'] and 'n_tty_write,' in r[10]]
            pid = [int(r[0]) for r in data if r[2] == '1' and r[5:9] == ['S', 'wait_woken', 'writev', 'console'] and 'n_tty_write,' in r[10] and 'redirected_tty_write,' in r[10]]
            restart = 'reboot: Restarting system' in log
            timeout = 'start-post operation timed out' in log
            if arm in ('disconnected', 'nolog'):
                need(gs and gs[-1] - gs[0] > 90000000 and 'Started plymouth-reboot.service' not in log, label + ' GS')
            if arm == 'disconnected':
                need(not restart and 'qemu_timeout_s=' in out and pid and gs[0] < pid[0] and
                     min(gs[-1], pid[-1]) - pid[0] > 20000000 and 'Finished systemd-reboot.service' not in log, label + ' backpressure')
            else:
                need(restart and 'qemu_rc= 0' in out and 'Finished systemd-reboot.service' in log, label + ' restart')
                if arm == 'nolog':
                    need(timeout and not pid and 'with signal SIGKILL' in log, label + ' stop escalation')
                elif arm == 'nosplash':
                    need('skipped, unmet condition' in log and 'Starting plymouth-reboot.service' not in log, label + ' skipped')
                else:
                    need('Started plymouth-reboot.service' in log and not timeout, label + ' Plymouth')
            def span(v):
                return f'{v[0]}..{v[-1]}/{len(v)}' if v else '-'
            print(label, 'GS_us', span(gs), 'PID1_us', span(pid), 'start_post_timeout', timeout, 'restart', restart)
    need(len(identities) == 1, 'mixed images')
    print('PASS guest matrix 12/12 (includes expected stalls)', identities.pop())


if __name__ == '__main__':
    if sys.argv[1:] == ['--c1-pack']:
        print(c1_pack())
    elif sys.argv[1] == '--ram-image':
        ram_image(*map(Path, sys.argv[2:]))
    elif sys.argv[1] == '--fault-live':
        d = Path(sys.argv[2])
        check = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-c1-check.py')))
        boot, _ = check['check'](d / 'pulse1', trace_only=True)
        fault_files(d, boot)
    else:
        root = Path(sys.argv[1])
        device(root / 'control')
        matrix(root)
