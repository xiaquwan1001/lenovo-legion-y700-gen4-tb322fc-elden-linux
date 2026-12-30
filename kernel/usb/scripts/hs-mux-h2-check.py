#!/usr/bin/env python3
"""Replay elden H2 single-port traces. No device access. Pass one or more run dirs."""
from collections import Counter
from datetime import datetime
from pathlib import Path
import re
import sys


def check(ok, what):
    if not ok:
        raise ValueError(what)


def peer(path, boot):
    host = (path / 'host.txt').read_text()
    wifi = (path / 'wifi.txt').read_text()
    for token in (f'boot={boot}', 'target_dev=wlan0', 'NCM SSH boot_match=yes',
                  '/state:configured', '/current_speed:high-speed', '/UDC:a600000.usb',
                  '/control:on', '/runtime_status:active'):
        check(token in host, f'host: missing {token}')
    check('target_dev=wlan0' in host and host.count('boot_match=yes') == 2 and
          boot in wifi and '/state:not attached' in wifi, 'WLAN during disconnect')
    port = (path / 'port.txt').read_text().splitlines()
    gap, = [i for i, line in enumerate(port) if line.endswith(' absent')]
    check(0 < gap < len(port) - 1, 'missing port transition')
    old, new = (re.search(r'devnum=(\d+) speed=480 carrier=1$', line)[1]
                for line in (port[0], port[-1]))
    check(old != new and f'devnum={new} ' in port[gap + 1], 'no new enumeration')
    off, back = (datetime.fromisoformat(line.split()[0]) for line in port[gap:gap + 2])
    return f'{old}->{new}', f'{(back-off).total_seconds()*1000:.3f}'


def analyse(path):
    dev = path / 'device'
    run = (dev / 'run.txt').read_text()
    mode = re.search(r'mode=(\w+) group=', run)[1]
    check('rescue armed' in run and 'rescue disarmed' in run and run.endswith('exit=0\n'),
          'incomplete experiment')
    devnums, gap = peer(path, run.splitlines()[2])
    trace = (dev / 'trace.txt').read_text()
    entries, written = map(int, re.search(r'entries-written: (\d+)/(\d+)', trace).groups())
    rows = re.findall(r' (\d+\.\d{6}): (\w+): (.*)', trace)
    us = [int(t.replace('.', '')) for t, _, _ in rows]
    lines = [f'{name}: {data}' for _, name, data in rows]
    stats = (dev / 'stats.txt').read_text()
    loss = re.findall(r'(?:overrun|dropped events): (\d+)', stats)
    check(entries == written == len(rows) == sum(map(int, re.findall(r'entries: (\d+)', stats)))
          and loss and not any(map(int, loss)), 'trace incomplete')
    counts = Counter(name for _, name, _ in rows)
    profile = (dev / 'profile.txt').read_text().splitlines()
    probes = [line.split()[0].split('/')[1] for line in (dev / 'probes.txt').read_text().splitlines()]
    check(len(probes) in (30, 34) and sorted(probes) == sorted(line.split()[0] for line in profile),
          'probe/profile mismatch')
    for line in profile:
        name, hits, misses = line.split()
        check(int(hits) == counts[name] and misses == '0', f'probe loss: {name}')
    for name in ('dwc3_qcom_set_role_notifier', 'dwc3_err_recovery_work', '__dwc3_set_mode',
                 'vbus_event_work', 'usb_gadget_activate', 'usb_gadget_deactivate'):
        check(not counts[name], f'unexpected {name}')

    def find(prefix):
        return [i for i, line in enumerate(lines) if line.startswith(prefix)]

    def one(prefix):
        hits = find(prefix)
        check(len(hits) == 1, f'{len(hits)} events: {prefix}')
        return hits[0]

    def marker(text):
        return one('tracing_mark_write: ' + text)

    extra = {'soft': ['retry', 'quiet'], 'pm': ['resumed', 'quiet'],
             'pmconnect': [], 'rebind': ['unbound']}[mode]
    stages = ['before', 'stopped', 'dwell', *extra, 'restart', 'final']
    check(find('tracing_mark_write: SNAP ') == [marker('SNAP ' + s + ' ') for s in stages],
          'snapshot sequence')
    for stage in stages:
        line = lines[marker('SNAP ' + stage + ' ')]
        ctl, sts = (int(v, 16) for v in re.search(r'DCTL=(\w+) DSTS=(\w+)', line).groups())
        on = stage in ('before', 'restart', 'final')
        check(ctl >> 31 == on and (sts >> 22) & 1 == (not on), f'RS/HLT: {stage}')
        state = 'configured' if stage in ('before', 'final') else 'not attached'
        check('HS=0x10100000 SS=0x01000000' in line and f'state={state} ' in line, stage)
    for i, (_, name, data) in enumerate(rows):
        if name.endswith('_ret') and name not in ('soft_connect_store_ret', 'usb_ep_dequeue_ret'):
            check(data.endswith('ret=0'), lines[i])
        if name in ('dwc3_writel', 'dwc3_readl'):
            check(int(data.split(':')[0], 16) == 0xa600000, 'unexpected controller')
    begin, *retry = find('tracing_mark_write: BEGIN disconnect')
    end, *retry_end = find('tracing_mark_write: END disconnect')
    args = find('dwc3_gadget_run_stop:')
    notify = find('dwc3_qcom_run_stop_notifier:')
    returns = find('dwc3_gadget_run_stop_ret:')
    check(len(args) == len(notify) == len(returns) == 2, 'run_stop counts')
    writes, reads = [], []
    for on, (call, hook, ret) in enumerate(zip(args, notify, returns)):
        check(all(lines[i].endswith(f'arg2={on}') for i in (call, hook)) and
              lines[ret].endswith('ret=0'), 'run_stop or notifier')
        write, = [i for i in find('dwc3_writel:') if call < i < ret]
        read, = [i for i in find('dwc3_readl:') if write < i < ret and 'offset c70c ' in lines[i]]
        check(hook < write and lines[write].endswith(f'offset c704 value {0x00f00000 | on << 31:08x}'),
              'DCTL write')
        check((int(lines[read].split()[-1], 16) >> 22) & 1 == 1 - on, 'first HLT read')
        writes.append(write)
        reads.append(read)
    stop, start = writes
    check(begin < stop < reads[0] < returns[0] < one('dwc3_gadget_stop:') < end < start and
          not any(int(lines[i].split()[-1], 16) >> 31 for i in find('dwc3_writel:')
                  if stop < i < start), 'stop sequence or early restart')
    stores = [int(lines[i].split('ret=')[-1]) for i in find('soft_connect_store_ret:')]
    check(stores == {'soft': [10, 10, 7], 'rebind': [10]}.get(mode, [10, 7]), 'sysfs returns')
    check(lines[one('usb_gadget_connect:')].endswith(':connected] --> 0') and
          any(lines[i].endswith(':disconnected] --> 0') and begin < i < end
              for i in find('usb_gadget_disconnect:')), 'gadget state')
    trigger = {'rebind': 'bind', 'pmconnect': 'connect-suspended'}.get(mode, 'connect')
    check(marker('BEGIN ' + trigger) < start < returns[1] < marker('END ' + trigger), 'start path')
    if mode == 'soft':
        a, = retry
        b, = retry_end
        check(end < a < b < start and any(a < i < b for i in find('usb_gadget_disconnect:'))
              and not any(lines[i].startswith('dwc3_') for i in range(a, b)), 'retry path')
    if mode == 'rebind':
        check(one('gadget_unbind_driver:') < marker('SNAP unbound') < one('gadget_bind_driver:')
              < start < one('gadget_bind_driver_ret:') and 'bind= ' in lines[marker('SNAP unbound')],
              'rebind path')
    auto = '-'
    if mode in ('pm', 'pmconnect'):
        rpm = [one('rpm_status: a600000.usb status=RPM_' + s)
               for s in ('SUSPENDING', 'SUSPENDED', 'RESUMING', 'ACTIVE')]
        check(marker('BEGIN auto') < rpm[0] < one('dwc3_gadget_suspend_ret:')
              < one('dwc3_runtime_suspend_ret:') < rpm[1] < marker('END auto status=suspended')
              < rpm[2] < one('dwc3_runtime_resume:') < one('dwc3_gadget_resume:')
              < one('dwc3_gadget_resume_ret:') < one('dwc3_runtime_resume_ret:') < rpm[3],
              'PM sequence')
        if mode == 'pm':
            check(marker('BEGIN on') < rpm[2] < rpm[3] < marker('SNAP resumed') < start, 'PM on')
        else:
            check(marker('BEGIN connect-suspended') < rpm[2] < start < rpm[3] < marker('BEGIN on')
                  and '(dwc3_gadget_resume+' in lines[returns[1]], 'resume caller')
        auto = us[rpm[1]] - us[marker('BEGIN auto')]
    ep = '-'
    if 'usb_ep_dequeue_ret' in probes:
        ep_ret = one('usb_ep_dequeue_ret: (gs_console_disconnect+')
        check(returns[0] < one('usb_ep_dequeue: ep3in:') <= ep_ret < end, 'console dequeue')
        ep = lines[ep_ret].split('ret=')[-1]
    return (path.name, entries, len(stages), lines[reads[0]].split()[-1], us[reads[0]]-us[stop],
            us[reads[1]]-us[start], us[start]-us[stop], auto, devnums, gap, ep)


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(f'usage: {sys.argv[0]} RUN_DIR... (excluding observe)')
    print('run events snaps stop_DSTS stop_poll_us start_poll_us RS_write_gap_us auto_us devnum absent_ms ep_ret')
    for arg in sys.argv[1:]:
        try:
            print(*analyse(Path(arg)))
        except (OSError, ValueError, IndexError, TypeError, KeyError) as exc:
            sys.exit(f'{arg}: {exc}')
