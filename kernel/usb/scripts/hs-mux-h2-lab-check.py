#!/usr/bin/env python3
"""Replay H2-B single-port evidence. Only accept the captured lab protocol."""
import re
import sys
from collections import Counter
from pathlib import Path


def require(cond, what):
    if not cond:
        raise ValueError(what)


def capture(root, *, fenced=False):
    def read(name):
        return (root / name).read_text()

    trace = read('device/trace.txt')
    log = read('device/run.txt')
    klog = read('device/kernel.txt')
    host = read('host.txt')
    port = read('port.txt').splitlines()
    mode, boot = re.search(r'^mode=(\w+) boot=([a-f0-9-]{36}) ', log, re.M).groups()
    observe = mode == 'observe' and not fenced
    require(root.name == 'observe' if observe else re.fullmatch(mode + r'\d+', root.name), 'directory/mode')
    wifi = '' if observe else read('wifi.txt')
    exit_marker = 'rollback still armed\nactive' if fenced else 'rollback disarmed'
    if observe:
        exit_marker = 'state=idle owner=0 gen=0 error=0 role_lost=0'
    # Export the zero-byte rollback sentinel as .txt so archived replays retain it.
    armed = [root / 'device' / name for name in ('armed', 'armed.txt')]
    require(log.endswith(exit_marker + '\nexit=0\n') and any(p.exists() for p in armed) == fenced and
            all(not p.exists() or (p.is_file() and p.stat().st_size == 0) for p in armed),
            'target exit')
    # Only the two exact vblank signatures already present before prepare
    # are classified separately. Other warnings and timeouts remain fatal.
    for line in klog.splitlines():
        if re.search(r'WARNING:|BUG:|Oops|panic|timed out|SError', line):
            require(re.search(r'\] (?:msm_dpu ae01000\.display-controller: \[drm\] vblank wait timed out on crtc 0$|WARNING: drivers/(?:clk/clk\.c:\d+ at clk_core_(?:unprepare|disable)\+0x[0-9a-f]+/0x[0-9a-f]+|gpu/drm/drm_vblank\.c:1329 at drm_crtc_wait_one_vblank\+0x(?:1b0/0x240|1b8/0x248)), CPU#\d+: \S+$)', line), 'kernel fault: ' + line)
    require(f'mode={mode} boot={boot} lock=1 ' in host and
            sum(x.endswith(' absent') for x in port) == (0 if observe else 1), 'host disappearance')
    nums = [re.search(r'devnum=(\d+) speed=480 carrier=1$', port[0])[1]]
    if observe:
        require(len(port) == 1 and f'NCM SSH same boot={boot}' in host and
                not (root / 'wifi.txt').exists() and 'rollback armed' not in log, 'observe continuity')
    elif fenced:
        require(f'WLAN SSH fenced boot={boot} USB absent' in host and port[-1].endswith(' absent'),
                'expected terminal USB loss')
    else:
        require(f'NCM SSH same boot={boot}' in host and len(port) >= 3, 'NCM return')
        nums.append(re.search(r'devnum=(\d+) speed=480 carrier=1$', port[-1])[1])
        require(nums[0] != nums[1], 'no new device number')
    lines = [line for line in trace.splitlines() if line and not line.startswith('#')]
    entries = re.search(r'entries-in-buffer/entries-written: (\d+)/(\d+)', trace)
    require(entries and int(entries[1]) == int(entries[2]) == len(lines), 'lost trace')
    stats = read('device/stats.txt')
    for field in ['entries', 'overrun', 'commit overrun', 'dropped events']:
        vals = re.findall(rf'stats:{field}:\s*(\d+)', stats)
        require(len(vals) == 8 and sum(map(int, vals)) == (len(lines) if field == 'entries' else 0), field)
    events = [re.search(r'\d+\.\d+: (\w+): (.*)', line).groups() for line in lines]
    counts = Counter(e for e, _ in events)
    probes = {line.split()[0].split('/')[1] for line in read('device/probes.txt').splitlines()}
    prof = [line.split() for line in read('device/profile.txt').splitlines()]
    require(len(probes) >= 30 and probes == {p[0] for p in prof}, 'probe list')
    for key, n, missed in prof:
        require(int(n) == counts[key] and int(missed) == 0, 'profile ' + key)

    return mode, boot, nums, events, counts, trace, wifi


def check(root):
    mode, boot, nums, events, counts, trace, wifi = capture(root)
    if mode == 'observe':
        marks = [s for ev, s in events if ev == 'tracing_mark_write']
        require(len(marks) == 2 and marks[0].startswith('SNAP before ') and marks[1] == 'observe' and
                'RS=1 HLT=0 state=idle owner=0 gen=0 error=0 role_lost=0 ' in marks[0] and
                marks[0].endswith(' udc=configured'), 'observe snapshot')
        require(not any(counts[k] for k in ('dwc3_h2_command', 'dwc3_gadget_run_stop',
                                             'usb_gadget_disconnect', 'gadget_unbind_driver')),
                'unexpected operation during observe')
        print(root.name, 0, len(events), nums[0], 'continuous')
        return boot, 0
    require(mode in ('normal', 'connect', 'rebind', 'pm', 'race', 'stale', 'high'), 'unknown mode')

    def one(name, prefix):
        hits = [i for i, (ev, detail) in enumerate(events) if ev == name and detail.startswith(prefix)]
        require(len(hits) == 1, name + ': ' + prefix)
        return hits[0]

    def mark(prefix):
        return one('tracing_mark_write', prefix)

    def returns(key):
        return [int(s.split('ret=')[-1]) for e, s in events if e == key + '_ret']

    prep = mark('BEGIN prepare ')
    _, _, owner, old = events[prep][1].split()
    gen = int(old) + 1
    token = f'{owner} {gen}'
    held = f'state=held owner={owner} gen={gen} error=0 role_lost=0'
    require(f'{boot}\n{held}\nnot attached\n' in wifi and (root / 'device/witnessed.txt').read_text().strip() == held, 'independent WLAN witness')
    stopped, quiet = mark('SNAP stopped '), mark('SNAP quiet ')
    drop = mode in ('stale', 'rebind')
    op = 'drop' if drop else 'release'
    end = mark(f'BEGIN {op} {token}')
    done = mark(f'END {op} {token}')
    allow = mark('BEGIN restore') if drop else end
    require(prep < mark('END prepare ') < stopped < mark('WLAN confirmed') < mark('TEST ' + mode) < mark('DONE ' + mode) < quiet < end < done, 'order')
    if drop:
        require(done < mark('SNAP dropped ') < allow, 'drop order')
    for label in ['before', 'stopped', 'quiet', 'restart', 'final'] + (['dropped'] if drop else []):
        snap = events[mark('SNAP ' + label + ' ')][1]
        fields = dict(re.findall(r'(\w+)=([^ ]+)', snap))
        off = label in ('stopped', 'quiet', 'dropped')
        require((int(fields['DCTL'], 16) >> 30, (int(fields['DSTS'], 16) >> 22) & 1) == ((0, 1) if off else (2, 0)), 'snapshot ' + label)
        if off:
            require(int(fields['DEVTEN'], 16) == int(fields['DALEPENA'], 16) == (int(fields['COUNT'], 16) & 0xfffc) == 0, 'drain')
        if label in ('stopped', 'quiet'):
            require(held in snap and 'udc=not attached' in snap, 'held token')
        else:
            g = old if label == 'before' else gen
            require(f'state=idle owner=0 gen={g} error=0 role_lost=0' in snap, 'idle token')
    writes = [(i, int(s.split('value ')[-1], 16)) for i, (e, s) in enumerate(events) if e == 'dwc3_writel' and 'offset c704 ' in s]
    down = [i for i, val in writes if prep < i < stopped and not val & 0xc0000000]
    up = [i for i, val in writes if i > prep and val & 0x80000000]
    # Bus reset and enumeration IRQs can preserve RS in later DCTL RMWs.
    # No RS=1 write is permitted before authorization, even if later undone.
    require(len(down) == 1 and up and allow < up[0] < mark('SNAP restart '), 'early/missing RS write')
    require(all(val & 0x80000000 for i, val in writes if i >= up[0]), 'unexpected stop after restart')
    require(not any(down[0] < i < allow for i, _ in writes), 'DCTL changed while stopped')
    for i, hlt in [(down[0], 1), (up[0], 0)]:
        sample = next(s for e, s in events[i+1:] if e == 'dwc3_readl' and 'offset c70c ' in s)
        require((int(sample.split('value ')[-1], 16) >> 22) & 1 == hlt, 'first HLT sample')
    require(returns('dwc3_gadget_run_stop') == [0, 0] and
            returns('dwc3_h2_quiet') == [0] * (5 if mode == 'high' else 4), 'run/quiet')
    require(returns('dwc3_h2_arm') == [0] and returns('dwc3_h2_finish') == [0], 'arm/finish')
    require(returns('usb_gadget_h2_hold') == returns('usb_gadget_h2_release') == [0], 'UDC hold/release')
    extra = {'stale': [-16, -116, -116], 'high': [0]}
    require(returns('dwc3_h2_command') == [0, 0] + extra.get(mode, []) + [0, 0], 'commands')
    require(returns('soft_connect_store') == {'connect': [-16], 'race': [-16]*8, 'stale': [7]}.get(mode, []), 'connect results')
    require(returns('gadget_bind_driver') == ([-16, 0] if mode == 'rebind' else []), 'bind results')
    for key in ['dwc3_interrupt', 'dwc3_thread_interrupt', 'dwc3_event', 'dwc3_prepare_trb', 'dwc3_complete_trb', 'dwc3_ep_queue', 'dwc3_gadget_giveback', 'dwc3_gadget_start', 'dwc3_runtime_suspend', 'dwc3_runtime_resume', 'dwc3_gadget_resume', 'dwc3_err_recovery_work', '__dwc3_set_mode']:
        require(not any(e == key for e, _ in events[stopped:allow]), 'activity ' + key)
    if mode == 'high':
        notify = [(i, s) for i, (e, s) in enumerate(events) if e == 'usb_gadget_h2_notify']
        require(len(notify) == 1 and notify[0][1].endswith('pulse=0') and
                mark('TEST high') < notify[0][0] < mark('DONE high'), 'high notification')
        connects = [(i, int(s.rsplit('--> ', 1)[1]))
                    for i, (e, s) in enumerate(events) if e == 'usb_gadget_connect']
        require(len(connects) == 2 and connects[0][1] == -16 and connects[1][1] == 0 and
                notify[0][0] < connects[0][0] < mark('DONE high') and connects[1][0] > end and
                returns('usb_gadget_h2_notify') == [0] and counts.get('vbus_event_work', 0) == 1,
                'queued high blocked, only release connects')
    if mode == 'pm':
        require(len(re.findall(r'AUTO [1-8] status=active usage=[1-9]\d*', trace)) == 8 and 'RPM_SUSPENDED' not in trace, 'PM pin')
    ep = [(i, s) for i, (e, s) in enumerate(events) if e == 'usb_ep_dequeue' and 'ep3in:' in s and s.endswith('--> -22')]
    status, prior = '-', '-'
    if ep:
        i, detail = ep[0]
        req, status = re.search(r'req (R\d+) .*status (-?\d+) -->', detail).groups()
        require('gs_console_disconnect' in events[i+1][1] and events[i+1][0] == 'usb_ep_dequeue_ret', 'console caller')
        prior = ','.join(e for e, s in events[:i] if e != 'dwc3_ep_dequeue' and 'ep3in:' in s and f'req {req} ' in s) or '-'
    print(root.name, gen, len(events), '->'.join(nums), counts['dwc3_interrupt'], counts['dwc3_event'], counts['dwc3_prepare_trb'], counts['dwc3_complete_trb'], len(ep), status, prior)
    return boot, gen


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit('usage: hs-mux-h2-lab-check.py ROUND_DIR [...]')
    print('round gen events host_devnum irq dwc_events trb_prep trb_done ep3in_EINVAL status same_req_prior')
    seen = set()
    for arg in sys.argv[1:]:
        try:
            key = check(Path(arg))
            require(key not in seen, 'duplicate boot/generation')
            seen.add(key)
        except (OSError, ValueError, TypeError, AttributeError, IndexError, KeyError, StopIteration) as exc:
            sys.exit(f'{arg}: FAIL: {exc}')
    print(f'PASS {len(seen)} rounds')
