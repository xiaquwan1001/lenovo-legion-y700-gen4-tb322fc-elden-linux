#!/usr/bin/env python3
"""Validate a terminal C1 fault, including the stop-timeout HLT poll and VBUS revoke."""
import argparse
import hashlib
import re
import runpy
import sys
from pathlib import Path

lab = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-lab-check.py')))
require = lab['require']
RAM = '7.4.0-rc7-h2-c1-1229+'
PROD = '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb'


def gate(root, label):
    lines = (root / (label + '.txt')).read_text().splitlines()
    ids = [line[8:] for line in lines if line.startswith('boot_id=')]
    uts = RAM if label == 'ram' else PROD
    require(len(ids) == 1 and re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', ids[0]) and
            lines[-1] == 'PASS ' + label and {'uts=' + uts, 'pstore=0', 'Active slot: _b',
            'udc=a600000.usb state=configured speed=high-speed function=g1', 'g1=a600000.usb'} <= set(lines),
            'gate ' + label)
    if label == 'ram':
        require(any(re.fullmatch(r' *debug_locks: +1', line) for line in lines) and
                'CONFIG_USB_DWC3_H2_LAB=y' in lines and 'CONFIG_PROVE_LOCKING=y' in lines,
                'RAM lockdep')
    return ids[0]


def lockdep(path):
    lock = (path / 'device/lockdep.txt').read_text().strip()
    require(re.fullmatch(r'debug_locks:\s+1', lock), 'lockdep disabled or absent: ' + path.name)


def recovery(root, ram, *, control=False):
    # The production gate verifies absence of h2_hold; it does not run lockdep.
    pre = gate(root, 'reuse' if (root / 'reuse.txt').exists() else 'post')
    restored = gate(root, 'restored')
    require(len({pre, ram, restored}) == 3, 'boot transitions')
    screen = (root / 'restore/screen-teardown-h2.txt').read_text().splitlines()
    require({'boot_id=' + restored, 'uname_r=' + PROD, 'drm_dpms=Off', 'bl_power=4'} <= set(screen),
            'restored screen identity/state')
    # The final PASS line is emitted only after this post-restore check returns.
    window = (root / 'window.txt').read_text()
    witness = f'control NCM online boot={ram} reboot_via=wlan0\n' if control else ''
    auto = re.search(r'restore experiment_rc=0\n' + re.escape(witness) +
                     r'normal reboot SSH rc=0\nNCM SSH boot=' +
                     re.escape(restored) + r' after (\d+) s$', window, re.M)
    require(window.count('restore experiment_rc=') == 1 and window.count('normal reboot SSH rc=') == 1
            and auto and int(auto[1]) <= 190 and not re.search(r'\bmanual\b', window, re.I),
            'automatic restore witness')
    return restored


# Canonical 34-probe definitions from both A1 controls. Only the per-run group varies.
PROBES = '0a61998d6c23f0d14e0865cab4b2670b9b5182e9baa446eea6e1b471c4df274c'
ROUNDS = ('observe', 'normal1', 'high1')


def probe_receipts(path, gen, ram, uts, port):
    """Join independent probe, trace, WLAN and host records, not just their exit codes."""
    lockdep(path)
    require(lab['check'](path) == (ram, gen), 'control RAM identity/generation')
    mode = path.name.removesuffix('1')
    dev = path / 'device'
    log = (dev / 'run.txt').read_text().splitlines()
    host = (path / 'host.txt').read_text().splitlines()
    ident = re.fullmatch(f'mode={mode} boot={ram} group=h2b_([a-zA-Z0-9]{{8}})', log[0])
    require(ident and log[1] == uts and re.fullmatch(r' *debug_locks: +1', log[2]) and
            sum('debug_locks:' in s for s in log) == 1 and 'CONFIG_USB_DWC3_H2_LAB=y' in log and
            any(re.match(r' *gpio29 +: out low ', s) for s in log), 'probe start identity or lockdep')
    group = 'h2b_' + ident[1]
    probes = (dev / 'probes.txt').read_text()
    require(probes.count(group + '/') == 34 and
            hashlib.sha256(probes.replace(group, 'GROUP').encode()).hexdigest() == PROBES,
            'probe group or definition')
    stats = (dev / 'stats.txt').read_text().splitlines()
    expected = {f'/sys/kernel/tracing/instances/{group}/per_cpu/cpu{i}/stats:{field}'
                for i in range(8) for field in ('entries', 'overrun', 'commit overrun', 'dropped events')}
    require(len(stats) == len(expected) and {s.rsplit(':', 1)[0] for s in stats} == expected,
            'probe per-CPU accounting')
    trace = (dev / 'trace.txt').read_text()
    marks = re.findall(r': tracing_mark_write: (.*)$', trace, re.M)
    require([s.split(' ', 1)[1] for s in log if re.match(r'^\d{4}-\d\d-\d\dT\S+ ', s)] == marks,
            'run/trace marker mismatch')
    idle = f'state=idle owner=0 gen={gen} error=0 role_lost=0'
    require(log[-3 if gen else -2] == idle and marks[0].endswith(' udc=configured'), 'idle return')
    if gen:
        wifi = (path / 'wifi.txt').read_text().splitlines()
        require(len(wifi) == 4 and wifi[1] == ram and wifi[3] == 'not attached' and
                re.fullmatch(r'state=held owner=[1-9]\d* gen=' + str(gen) + ' error=0 role_lost=0', wifi[2]),
                'single WLAN witness')
        require(marks[1] == 'rollback armed' and marks[-1].startswith('SNAP final ') and
                marks[-1].endswith(' udc=configured') and log[-2] == 'rollback disarmed', 'healthy release')
    # A read-only link check may have waited for the previous SSH session to close.
    require(host[0].endswith(f' mode={mode} boot={ram} lock=1 port={port}') and
            [s for s in host if s.startswith('target=')] == ['target=/tmp/h2b.' + ident[1]] and
            host[-1] == 'PASS 1 rounds', 'probe host identity')
    scripts = [s for s in host if re.fullmatch('[0-9a-f]{64}', s)]
    require(len(scripts) == 1, 'probe script receipt')
    i = host.index(scripts[0])
    require(host[i+1:i+7] == log[-6:] and len(host) > i+7 and host[i+7].endswith(' NCM SSH same boot=' + ram),
            'host/target exit mismatch')
    port_log = [s.split(' ', 1)[1] for s in (path / 'port.txt').read_text().splitlines()]
    ends = [re.fullmatch(r'devnum=([1-9]\d*) speed=480 carrier=1', s) for s in (port_log[0], port_log[-1])]
    require(all(ends), 'control speed/carrier')
    first, last = [m[1] for m in ends]
    if gen:
        cut = port_log.index('absent')
        for entries, num in ((port_log[:cut], first), (port_log[cut+1:], last)):
            require(all(re.fullmatch(f'devnum={num} speed=480 carrier=[01]?', x) for x in entries),
                    'unexpected enumeration')
    return first, last, scripts[0], [host[0], *([log[-4]] if gen else []), host[i+7]]


def healthy_ram(root, ram, uts):
    gate_log = (root / 'ram.txt').read_text().splitlines()
    required = {'uts=' + uts, 'boot_id=' + ram, 'Active slot: _b', 'pstore=0',
                'port0 partner=1 data=host [device] power=source [sink]',
                'udc=a600000.usb state=configured speed=high-speed function=g1', 'g1=a600000.usb',
                'state=idle owner=0 gen=0 error=0 role_lost=0', 'CONFIG_USB_DWC3_H2_LAB=y',
                'CONFIG_PROVE_LOCKING=y', 'CONFIG_LOCKDEP=y', 'CONFIG_DEBUG_ATOMIC_SLEEP=y'}
    for key in ('uts=', 'boot_id=', 'Active slot:', 'pstore=', 'port0 ', 'port1 ', 'udc=', 'g1=',
                'state=', 'debug_locks:', 'devfreq_state='):
        require(sum(s.lstrip().startswith(key) for s in gate_log) == 1, 'ambiguous RAM gate ' + key)
    gpio = [s for s in gate_log if s.lstrip().startswith('gpio29 ')]
    require(required <= set(gate_log) and gate_log[-1] == 'PASS ram' and
            any(s.startswith('port1 partner=0 ') for s in gate_log) and
            gpio and all(re.match(r' *gpio29 +: out low ', s) for s in gpio) and
            any(re.fullmatch(r' *debug_locks: +1', s) for s in gate_log) and
            any(re.fullmatch(r'devfreq_state=masked(?:-runtime)? devfreq_proc=0', s) for s in gate_log),
            'healthy single-port RAM gate')


def control_route(line, pre):
    route = re.fullmatch(r'OOB host=(\S+) target=wlan0 boot=(\S+) NCM=cdc_ncm port=(\d+-\d+(?:\.\d+)*)', line)
    require(route and route[2] == pre, 'control production route')
    return route[1], route[3]


def healthy_baseline(root, pre, ram, prod, uts, *, final_link=False):
    """Shared evidence checks. Callers pin UTS/IDs; no device commands or retry path."""
    healthy_ram(root, ram, uts)
    window = (root / 'window.txt').read_text().splitlines()
    routes = [s for s in window if s.startswith('OOB ')]
    nic, port = control_route(routes[0] if routes else '', pre)
    sequence = [ram, ram] + ([prod] if final_link else [])
    require(routes[1:] == [routes[0].replace('boot=' + pre, 'boot=' + boot) for boot in sequence],
            'control route or port')
    boots = [s for s in window if s.startswith('NCM SSH boot=')]
    require(len(boots) == 2 and all(re.fullmatch(f'NCM SSH boot={boot} after [0-9]+ s', s)
                                    for s, boot in zip(boots, (ram, prod))), 'NCM boot transitions')
    ordered = [routes[0], boots[0], routes[1]]
    numbers, scripts = [], set()
    for gen, name in enumerate(ROUNDS):
        first, last, script, records = probe_receipts(root / name, gen, ram, uts, port)
        require(not gen or first == numbers[-1], 'devnum discontinuity')
        numbers.append(last)
        scripts.add(script)
        ordered.extend(records)
    require(len(set(numbers)) == 3 and len(scripts) == 1, 'probe script or reused devnum')
    ordered.extend([routes[2], f'control NCM online boot={ram} reboot_via=wlan0', 'normal reboot SSH rc=0', boots[1]])
    if final_link:
        ordered.append(routes[3])
    actual = [s for s in window if re.search(r'^OOB |^NCM SSH boot=|^\S+ (?:mode=|SNAP final |NCM SSH same boot=)'
                                             r'|^control NCM |^normal reboot SSH ', s)]
    require(actual == ordered, 'control window order or identity')
    return (nic, port, scripts.pop()), ordered


def wlan_control(root):
    window = (root / 'window.txt').read_text()
    require(re.search(r'^device lock=1 fd=9 pid=\d+ variant=c1 plan=control$', window, re.M) and
            window.count('device lock=') == 1 and not re.search(r'FAIL|STOP|No new NCM boot', window) and
            (root / 'reuse.txt').is_file(), 'control plan/lock')
    dirs = {p.name for p in root.iterdir() if p.is_dir()}
    require(dirs - {'logs'} == {*ROUNDS, 'restore'}, 'control rounds')
    ram = gate(root, 'ram')
    restored = recovery(root, ram, control=True)
    healthy_baseline(root, gate(root, 'reuse'), ram, restored, RAM)
    print('PASS C1 WLAN control: no terminal fault; RAM', ram, 'restored', restored)


def check(root, trace_only=False):
    mode, boot, nums, events, counts, trace, wifi = lab['capture'](root, fenced=True)
    require(mode in ('pulse', 'timeout') and root.name == mode + '1', 'fault directory')
    names = [e for e, _ in events]

    def mark(prefix):
        hits = [i for i, (e, s) in enumerate(events)
                if e == 'tracing_mark_write' and s.startswith(prefix)]
        require(len(hits) == 1, prefix)
        return hits[0]

    def returns(key):
        return [int(detail.split('ret=')[-1]) for e, detail in events if e == key + '_ret']

    def rs(detail):
        return int(detail.split('value ')[-1], 16)

    prep = mark('BEGIN prepare ') if mode == 'pulse' else mark('BEGIN test-timeout ')
    _, _, owner, old = events[prep][1].split()
    gen = int(old) + 1
    token = f'{owner} {gen}'
    error = '-110' if mode == 'timeout' else '-116'
    fenced = f'state=fenced owner={owner} gen={gen} error={error} role_lost=0'
    stopped = mark('SNAP stopped ')
    fault = mark('SNAP fenced ')
    final = mark('SNAP final ')
    sticky = mark('BEGIN sticky-check')
    if mode == 'pulse':
        require(prep < stopped < mark('WLAN confirmed') < mark('TEST pulse') < mark('DONE pulse') <
                mark('SNAP quiet ') < mark('BEGIN release ' + token) < mark('END release ' + token) <
                sticky < fault < final, 'pulse order')
    else:
        # test-timeout fails during prepare. There is no TEST / DONE or second quiet snapshot.
        require(prep < mark(f'END test-timeout {owner} {old}') < stopped < mark('WLAN confirmed') <
                sticky < fault < final and not any(e == 'tracing_mark_write' and
                s.startswith(('TEST ', 'DONE ', 'SNAP quiet ', 'BEGIN release ')) for e, s in events),
                'timeout order')
    witness = (f'state=held owner={owner} gen={gen} error=0 role_lost=0'
               if mode == 'pulse' else fenced)
    require(wifi.splitlines()[-3:] == [boot, witness, 'not attached'],
            'WLAN witness')
    require(witness == (root / 'device/witnessed.txt').read_text().strip(), 'witness token')
    for label, i in (('stopped', stopped), ('fenced', fault), ('final', final)):
        snap = events[i][1]
        fields = dict(re.findall(r'(\w+)=([^ ]+)', snap))
        ctl, sts = int(fields['DCTL'], 16), int(fields['DSTS'], 16)
        require((ctl >> 30, (sts >> 22) & 1) == (0, 1), 'bits ' + label)
        require(int(fields['DEVTEN'], 16) == int(fields['DALEPENA'], 16) ==
                (int(fields['COUNT'], 16) & 0xfffc) == 0 and 'udc=not attached' in snap, 'drain ' + label)
        expected_state = witness if label == 'stopped' else fenced
        require(expected_state in snap, 'state ' + label)
    writes = [(i, rs(d)) for i, (e, d) in enumerate(events)
              if e == 'dwc3_writel' and 'offset c704 ' in d]
    down = [(i, v) for i, v in writes if prep < i < stopped and not v & 0xc0000000]
    require(len(down) == 1 and [(i, v) for i, v in writes if i > prep] == down and
            names.index('dwc3_gadget_run_stop') < down[0][0] < names.index('dwc3_gadget_run_stop_ret'),
            'expected only one DCTL stop write')
    require([s.rsplit(' ', 1)[-1] for e, s in events if e == 'dwc3_gadget_run_stop'] == ['arg2=0'] and
            returns('dwc3_h2_arm') == [0], 'stop direction and arm')
    require(returns('dwc3_h2_command') == {'timeout': [-110]*2,
                                          'pulse': [0, 0, 0, 0, -116, -116]}[mode], 'commands')
    require(returns('usb_gadget_h2_hold') == ([-110] if mode == 'timeout' else [0]) and
            returns('usb_gadget_h2_release') == ([-116] if mode == 'pulse' else []), 'UDC result')
    require(returns('dwc3_h2_finish') == [], 'finish must not run')
    require(returns('dwc3_gadget_run_stop') == ([-110] if mode == 'timeout' else [0]) and
            counts['dwc3_gadget_run_stop'] == 1, 'only stop')
    quiet = [i for i, name in enumerate(names) if name == 'dwc3_h2_quiet']
    require(len(quiet) == (1 if mode == 'timeout' else 6) and
            returns('dwc3_h2_quiet') == [0] * len(quiet) and quiet[-1] > sticky, 'quiet returns')
    for start in quiet:
        end = names.index('dwc3_h2_quiet_ret', start)
        samples = [d.split('offset ')[-1].split(' value ') for e, d in events[start:end] if e == 'dwc3_readl']
        require([k for k, _ in samples] == ['c704', 'c70c', 'c708', 'c720', 'c40c'], 'quiet reads')
        ctl, sts, enable, ep, count = (int(v, 16) for _, v in samples)
        require(not (ctl & 0xc0000000 or enable or ep or count & 0xfffc) and sts & 0x400000, 'quiet bits')
    require(returns('usb_gadget_h2_notify') == ([0] if mode == 'pulse' else []), 'notify')
    require(all(counts[k] == int(mode == 'pulse') for k in
                ('usb_gadget_h2_notify', 'vbus_event_work', 'vbus_event_work_ret')), 'pulse work')
    if mode == 'pulse':
        notify = next(d for e, d in events if e == 'usb_gadget_h2_notify')
        require(notify.endswith('pulse=1') and mark('TEST pulse') < next(
            i for i, (e, _) in enumerate(events) if e == 'usb_gadget_h2_notify') < mark('DONE pulse'),
            'arg pulse')
        connects = [int(s.rsplit('--> ', 1)[1]) for e, s in events if e == 'usb_gadget_connect']
        require(connects == [-16] and mark('TEST pulse') < names.index('vbus_event_work') <
                names.index('usb_gadget_connect') < names.index('vbus_event_work_ret') < mark('DONE pulse'),
                'worker connect blocked')
    else:
        entry = next(i for i in range(prep, stopped) if events[i][0] == 'dwc3_gadget_run_stop')
        retidx = next(i for i in range(entry, stopped) if events[i][0] == 'dwc3_gadget_run_stop_ret')
        polls = [(i, d) for i, (e, d) in enumerate(events[entry:retidx], entry)
                 if e == 'dwc3_readl' and 'offset c70c ' in d]
        require(len(polls) == 2000 and all((rs(d) >> 22) & 1 == 1 for _, d in polls),
                '2000 raw halted reads while stop returns timeout')
        before = [rs(d) for e, d in events[prep:entry] if e == 'dwc3_readl' and 'offset c70c ' in d]
        require(before and not any(v & 0x400000 for v in before) and entry < down[0][0] < polls[0][0],
                'precondition HLT=0 before injected timeout')
        require(returns('dwc3_h2_finish') == [] and counts.get('usb_gadget_connect', 0) == 0, 'no start')
    # capture() already checks host lock, loss counters and the kernel fault allowlist.
    forbidden = {'usb_gadget_disconnect', 'dwc3_gadget_run_stop', 'dwc3_gadget_pullup',
                 'dwc3_gadget_resume', 'dwc3_err_recovery_work', '__dwc3_set_mode',
                 'gadget_unbind_driver', 'dwc3_gadget_start', 'dwc3_gadget_stop'}
    require(not any(n.startswith('dwc3_runtime_') or n in forbidden for n in names[stopped:]),
            'activity after stop')
    require(gate(root.parent, 'ram') == boot and gen == 3, 'fault RAM identity/generation')
    lockdep(root)
    if not trace_only:
        restored = recovery(root.parent, boot)
        request = root.parent / 'reboot-request.txt'
        if request.exists() or (root.parent / 'trace-arm.txt').exists():
            require(re.fullmatch(r'request=\S+ boot=' + re.escape(boot) + r' via=wlan0\n', request.read_text()),
                    'fault reboot route')
            a1 = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-a1-check.py')))
            a1['fault_files'](root.parent, boot, restored)
    print(root.name, mode, boot, 'trace_only=' + str(trace_only), counts['dwc3_gadget_run_stop'],
          counts['dwc3_h2_quiet'], counts.get('usb_gadget_h2_notify', 0), error)
    return boot, gen


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--trace-only', action='store_true', help='pre-reboot check, not a recovery verdict')
    group.add_argument('--wlan-control', action='store_true', help='check non-fault C1 run directories')
    parser.add_argument('rounds', type=Path, nargs='+')
    args = parser.parse_args()
    try:
        for path in args.rounds:
            if args.wlan_control:
                wlan_control(path)
            else:
                check(path, args.trace_only)
    except (OSError, ValueError, TypeError, AttributeError, IndexError, KeyError, StopIteration) as exc:
        sys.exit(f'FAIL: {exc}')
    if not args.wlan_control:
        print('PASS c1 trace only; recovery NOT checked' if args.trace_only else 'PASS c1 fault and recovery',
              len(args.rounds))
