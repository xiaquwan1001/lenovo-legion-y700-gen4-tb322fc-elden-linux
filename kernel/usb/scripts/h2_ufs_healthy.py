#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""A4.7: read-only rehearsal of two UFS2 healthy-control exports. Always veto hardware."""
import argparse
import contextlib
import csv
import io
from pathlib import Path
import re
import runpy
import sys

from h2_ufs_bundle import ROOT, VARIANTS, checksums, pinned, sha, need

HERE = Path(__file__).resolve().parent
A4 = runpy.run_path(str(HERE / 'hs-mux-h2-a4-preflight.py'))
A3 = A4['A3']
C1 = A3['C1']
ART = ROOT / 'kernel/reliability-next/usb-recovery/reports/artifacts'
V2 = VARIANTS['v2']
UTS = V2['uts'].decode()
FILTERS = ('dwc3_qcom_remove dwc3_core_remove dwc3_h2_debug_exit dwc3_gadget_exit '
           'usb_del_gadget gadget_unbind_driver dwc3_gadget_stop dwc3_gadget_run_stop '
           'dwc3_h2_command pm_runtime_barrier kernel_restart kernel_restart_prepare '
           'device_shutdown syscore_shutdown machine_restart ksys_sync')


def inputs():
    """Use reviewed manifests in Git, not files supplied with an export."""
    v1 = ART / 'h2-c1-a42-20270101/bundle.sha256'
    old = checksums(pinned(v1, VARIANTS['v1']['manifest']))
    excluded = A4['historical_ids'](old['h2_blk_late.ko'])
    for d in (A3['ART'] / 'dwc3-v19-h2-c1-a1-20261230/wlan-control',
              A3['ART'] / 'dwc3-v19-h2-c1-a1-stacks-20261230/control'):
        excluded.add(C1['gate'](d, 'ram'))
    for directory in ('h2-c1-a43-deferred-shutdown-20270101', 'h2-c1-a45-ufs-pci-20270101',
                      'h2-c1-a46-ufs-recovery-20270101'):
        for path in (ART / directory).glob('*/run.json'):
            row = A4['load'](path)
            excluded.update((row['boot'], row['challenge']))
            if 'rescue' in row:
                excluded.add(row['rescue']['boot'])
        for path in (ART / directory).glob('*.tsv'):
            with path.open() as stream:
                for row in csv.DictReader(stream, delimiter='\t'):
                    excluded.update(row[k] for k in ('boot', 'challenge', 'writer_boot', 'rescue_boot') if k in row)
    # Include earlier stand-alone UFS guests and the interrupted hardware
    # window, not just successful controls or JSON records with a rescue.
    forensic = A4['FORENSIC']
    late = forensic / 'h2-c1-ufs-late-20261231'
    for path in (A3['ART'] / 'dwc3-v19-h2-c1-a4-c-20270101/inspection-qemu.txt',
                 forensic / 'h2-c1-ufs-acm-20270101/pilot.txt',
                 forensic / 'h2-c1-ufs-late-20270101/late-qemu.txt',
                 *late.glob('qemu/*/run.json'), *late.glob('device*/window.txt')):
        excluded.update(re.findall(r'\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b', path.read_text()))
    # An absent archive must not silently shrink the exclusion set.
    need(sha('\n'.join(sorted(excluded)).encode()) ==
         '89cec2487882d797453387a0237646afba6b884d7c8164f94e29ead93d029595', 'historical ID set')
    d = ART / 'h2-c1-a44-ufs2-20270101'
    files = checksums(pinned(d / 'bundle.sha256', V2['manifest']))
    pinned(d / 'h2.sha256', files['h2.sha256'])
    need(files[V2['boot']] != V2['candidate'], 'no C1 delta')
    return files, excluded


def shutdown_trace(d, row):
    # All three probes finish before the independent observer starts. Compare
    # only guest CLOCK_MONOTONIC records, never printk time or the host RTC.
    end = 0
    for name in C1['ROUNDS']:
        data = (d / name / 'device/trace.txt').read_text()
        marks = [A3['us'](t) for t in re.findall(r'(\d+\.\d{6}): tracing_mark_write: ', data)]
        need(marks and end < marks[0] and marks == sorted(marks), 'probe clock order')
        end = marks[-1]
    header = (d / 'trace-arm.txt').read_text().splitlines()[0]
    need(header == f"boot={row['ram']} collector={row['drain']} functions={FILTERS}", 'trace filters')
    trace = (d / 'trace.txt').read_text().splitlines()
    need(trace[-1].startswith('end_us='), 'trace tail')
    stop = int(trace[-1].split()[0].split('=')[1])
    events = []
    allowed = {*FILTERS.split(), 'H2-armed', 'H2-reboot'}
    for line in trace[1:-1]:
        if re.fullmatch(r'alive_us=\d+ invalid=0', line):
            continue
        match = re.fullmatch(r'(\d+\.\d{6}) (.+)', line)
        need(match, 'unparsed trace event')
        t, event = A3['us'](match[1]), match[2]
        value = re.fullmatch(r'DCTL=([a-f0-9]{8}) RS=([01])', event)
        need(event in allowed or
             (value and int(value[1], 16) >> 31 == int(value[2])), 'trace event')
        need(end < t <= stop and (not events or t >= events[-1][0]), 'observer clock order')
        events.append((t, event))
    names = [name for _, name in events]
    # The A4.1 parser already requires unique markers and post-request sync.
    need('dwc3_h2_command' not in names and names.index('H2-armed') < names.index('H2-reboot'),
         'late H2 command or reversed reboot marker')


def snapshot(d, stage):
    lines = (d / (stage + '.txt')).read_text().splitlines()
    slots = [s for s in lines if s.startswith('androidboot.slot_suffix=')]
    batteries = [s for s in lines if s.startswith('battery=')]
    gpio = [s.lstrip() for s in lines if s.lstrip().startswith('gpio29 ')]
    need(slots == ['androidboot.slot_suffix=_b'] and len(batteries) == 1 and
         re.fullmatch(r'battery=(?:[4-9][0-9]|100)', batteries[0]) and gpio and
         all(re.match(r'gpio29 +: out low ', s) for s in gpio), 'slot, battery or GPIO29')
    return lines


def healthy_observers(d):
    # The history producer reports these even when final.target, shutdown
    # and a fresh boot are all present. Neither boot may carry a fault.
    history = (d / 'sample-history.txt').read_text()
    need(not re.search(r' (?:kernel-fault|stop-timeout|usb-role-failed|plymouth-failure)$', history, re.M),
         'fault in shutdown history')
    # Match shutdown-sample.c: PID 1 and a Plymouth task are disjoint.
    # A3.waits checks the post-final interval, not task identity or symbols.
    for row in A3['A1_CHECK']['rows'](d / 'samples.txt'):
        pid, parent, name = row[2:5]
        if pid == '1':
            need(parent == '0' and name in ('systemd', 'systemd-shutdow') and row[9] == '-', 'PID 1 sample')
        else:
            need(re.fullmatch('[1-9][0-9]*', pid) and name in ('plymouthd', 'plymouth'), 'Plymouth sample')
        need(re.fullmatch(r'[-?]|[a-zA-Z_][\w.$]*(?:,[a-zA-Z_][\w.$]*)*', row[10]), 'symbolic stack')


def production(d, stage, boot):
    need(C1['gate'](d, stage) == boot, 'production identity')
    gate = snapshot(d, stage)
    for prefix in ('uts=', 'Active slot:', 'pstore=', 'udc=', 'g1=', 'port0 ', 'port1 '):
        need(sum(s.startswith(prefix) for s in gate) == 1, 'conflicting production gate')
    need('port0 partner=1 data=host [device] power=source [sink]' in gate and
         any(s.startswith('port1 partner=0 ') for s in gate), 'production wiring')


def review(d, label, files):
    return _review(d, label, files, released=True)


def _review(d, label, files, *, released):
    # Inside a critical lease, verify everything *except* release before exit.
    # Only review()/pair() consume completed exports, including the final line.
    need(d.is_dir() and not d.is_symlink() and
         all(not p.is_symlink() and (p.is_file() or p.is_dir()) for p in d.rglob('*')), 'non-file input')
    row = A4['load'](d / 'control.json')
    boot = files[V2['boot']] if label == 'C0' else V2['candidate']
    ids, invariant, _, _ = A4['review'](d, row, label, boot, UTS, V2['manifest'], V2['image'])
    pre, ram, prod, token = ids
    need({p.name for p in d.iterdir() if p.is_dir()} == {*C1['ROUNDS'], 'restore'}, 'non-control directory')
    production(d, 'pre', pre)
    snapshot(d, 'ram')
    production(d, 'restored', prod)
    healthy_observers(d)
    screen = (d / 'restore/screen-teardown-h2.txt').read_text().splitlines()
    need(screen.count('# screen-teardown') == 1, 'screen sections')
    split = screen.index('# screen-teardown')
    for section, fields in [(screen[:split], dict(boot_id=prod, uname_r=C1['PROD'])),
                            (screen[split:], dict(screen_off='1', blanked='1'))]:
        for key, expected in dict(fields, drm_dpms='Off', bl_power='4').items():
            need([s for s in section if s.startswith(key + '=')] == [key + '=' + expected], 'production screen')
    # The legacy CLI prints lab details. Never copy private identifiers to stdout here.
    with contextlib.redirect_stdout(io.StringIO()):
        links, sequence = C1['healthy_baseline'](d, pre, ram, prod, UTS, final_link=True)
    need(links[1] == row['host_port'], 'host port')
    shutdown_trace(d, row)
    for name in ('arm', 'line'):
        need((d / (name + '.bin')).read_bytes() == bytes.fromhex(row[name]), 'raw frame mismatch')
    backup, arm, go, auto, line, restore = row['events']
    request = (d / 'reboot-request.txt').read_text().splitlines()[0]
    need((d / 'go.txt').read_text() == go + '\n', 'missing device GO')
    timing = (d / 'timing.txt').read_text()
    clock = re.fullmatch(f'ram={ram} challenge={token} prod={prod} '
                         r'request_ns=(\d+) go_ns=(\d+) return_ns=(\d+)\n', timing)
    need(clock, 'request timing')
    start, ack, returned = map(int, clock.groups())
    elapsed = returned - start
    initial, *probes, relink, online, rc, ncm, final = sequence
    need(0 < start < ack < returned and elapsed <= 190_000_000_000 and
         ncm == f'NCM SSH boot={prod} after {elapsed // 1_000_000_000} s', 'request deadline')
    # Normalized transcript, not arbitrary grep hits. Ordering comes from one
    # stream and is checked against the independent files before comparison.
    expected = [f'LEASE critical bridge=held boot={pre}', initial, backup,
                f"MODULES {UTS} 1516/1516 {files['h2.sha256']}", f'BOOT {label} {boot}',
                *probes, f"WITNESS {files['h2_blk_late.ko']}", arm,
                'PASS trace armed', 'PASS sampler armed', relink, online, request, go,
                rc, ncm, auto, line, restore]
    for kind in ('sample', 'trace'):
        expected.extend((d / (kind + '-readback.txt')).read_text().splitlines())
    expected += [final, f'CLEAN boot={prod} modules=absent staging=absent timers=absent probes=absent',
                 f'SCREEN boot={prod} Off/4']
    if released:
        expected.append(f'RELEASE boot={prod} bridge=free lease=free')
    need((d / 'window.txt').read_text().splitlines() == expected, 'healthy transcript order or identity')
    return ids, invariant + links, row['backup']['plan']


def pair(root):
    files, excluded = inputs()
    a, b = [review(root / name, name, files) for name in ('C0', 'C1')]
    A4['compare'](a, b, excluded)
    need(a[2] != b[2], 'reused rollback plan')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path, help='proposed C0/ and C1/ exports, not a live run')
    args = parser.parse_args()
    try:
        pair(args.root)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError, StopIteration) as exc:
        sys.exit('VETO: inconsistent or incomplete UFS2 exports (' + type(exc).__name__ + ')')
    sys.exit('VETO: exports consistent only; no hardware admission or same-device recovery rehearsal')


if __name__ == '__main__':
    main()
