#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline C1 replay tests. Synthetic restores and timeout exist only in a TemporaryDirectory."""
from collections import Counter
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import hashlib
import os
import re
import runpy
import shutil
import subprocess
import tempfile
import time
import unittest

HERE = Path(__file__).resolve().parent
CAPTURE = HERE.parent / 'reports/artifacts/dwc3-v19-h2-c1-20261229/run-pulse10'
CONTROLS = (HERE.parent / 'reports/artifacts/dwc3-v19-h2-c1-a1-20261230/wlan-control',
            HERE.parent / 'reports/artifacts/dwc3-v19-h2-c1-a1-stacks-20261230/control')
series = runpy.run_path(str(HERE / 'hs-mux-h2-c1-series.py'))
c1 = series['c1']
lab = series['lab']


def replace(path, old, new):
    source = path.read_text()
    if old not in source:
        raise AssertionError(f'missing fixture token {old!r}')
    path.write_text(source.replace(old, new))


def synthetic_timeout(root, polls=2000):
    """Exercise the timeout parser, not the hardware, using the actual probe manifest."""
    path = root / 'timeout1'
    (root / 'pulse1').rename(path)
    held = 'state=held owner=5858 gen=3 error=0 role_lost=0'
    fenced = 'state=fenced owner=5858 gen=3 error=-110 role_lost=0'
    replace(path / 'host.txt', 'mode=pulse ', 'mode=timeout ')
    replace(path / 'device/run.txt', 'mode=pulse ', 'mode=timeout ')
    for file in ('wifi.txt', 'device/witnessed.txt'):
        replace(path / file, held, fenced)
    dev = path / 'device'
    events = []
    for line in (dev / 'trace.txt').read_text().splitlines():
        if line.startswith('#') or not line:
            continue
        event = re.search(r'\d+\.\d+: (.*)', line)[1]
        events.append(event)

    def index(prefix):
        return next(i for i, event in enumerate(events) if event.startswith(prefix))

    # Timeout fails during hold. The sticky check, not prepare, runs quiet once.
    stop = index('dwc3_gadget_run_stop_ret:')
    sample = events[stop - 1]
    if 'offset c70c' not in sample:
        raise AssertionError('fixture stop sample')
    prefix = events[:stop - 1] + [sample] * polls + events[stop:index('dwc3_h2_quiet:')]
    prefix += events[index('dwc3_h2_command_ret:'):index('tracing_mark_write: WLAN confirmed') + 1]
    dst = []
    for event in prefix:
        if event.startswith(('dwc3_gadget_run_stop_ret:', 'dwc3_gadget_pullup_ret:',
                             'usb_gadget_h2_hold_ret:', 'dwc3_h2_command_ret:')):
            event = event.replace('ret=0', 'ret=-110')
        dst.append(event.replace(' prepare ', ' test-timeout ').replace(held, fenced).replace('--> 0', '--> -110')
                   if event.startswith(('tracing_mark_write:', 'usb_gadget_disconnect:')) else event)
    dst += [s.replace('-116', '-110') for s in events[index('tracing_mark_write: BEGIN sticky-check'):]]
    body = ''.join(f'synthetic [000] .... {i}.000000: {s}\n' for i, s in enumerate(dst))
    (dev / 'trace.txt').write_text(f'# SYNTHETIC entries-in-buffer/entries-written: {len(dst)}/{len(dst)}\n' + body)
    stats = dev / 'stats.txt'
    stats.write_text(re.sub(r'cpu(\d+)/stats:entries: \d+', lambda m:
                            f'cpu{m[1]}/stats:entries: {len(dst) if m[1] == "0" else 0}', stats.read_text()))
    counts = Counter(event.split(':', 1)[0] for event in dst)
    profile = dev / 'profile.txt'
    keys = [s.split()[0] for s in profile.read_text().splitlines()]
    profile.write_text(''.join(f'{k} {counts[k]} 0\n' for k in keys))
    return path


def fixture(root, timeout=False):
    shutil.copytree(CAPTURE, root, ignore=shutil.ignore_patterns('*.log', 'wait.err', 'continue'))
    plan = 'timeout' if timeout else 'pulse'
    ram = c1['gate'](root, 'ram')
    if timeout:
        for file in root.rglob('*.txt'):
            if ram in file.read_text():
                replace(file, ram, '11111111-1111-1111-1111-111111111111')
        synthetic_timeout(root)
    restored = '22222222-2222-2222-2222-222222222222' if timeout else '33333333-3333-3333-3333-333333333333'
    pre = c1['gate'](root, 'reuse')
    prod = (root / 'reuse.txt').read_text().replace(pre, restored).replace('PASS reuse', 'PASS restored')
    (root / 'restored.txt').write_text(prod)
    (root / 'restore').mkdir()
    (root / 'restore/screen-teardown-h2.txt').write_text(
        f"boot_id={restored}\nuname_r={c1['PROD']}\ndrm_dpms=Off\nbl_power=4\n")
    (root / 'window.txt').write_text(
        f'# SYNTHETIC\ndevice lock=1 fd=9 pid=1 variant=c1 plan={plan}\nrestore experiment_rc=0\n'
        f'normal reboot SSH rc=0\nNCM SSH boot={restored} after 30 s\n'
        'screen_teardown=PASS\ndrm_dpms=Off\nbl_power=4\nPASS restored production _b experiment_rc=0\n')
    return root


class Replay(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.tmp = Path(temp.name)
        self.enterContext(redirect_stdout(StringIO()))

    def test_real_fault_remains_incomplete(self):
        ram = c1['gate'](CAPTURE, 'ram')
        for gen, name in enumerate(('observe', 'normal1', 'high1')):
            self.assertEqual(lab['check'](CAPTURE / name), (ram, gen))
        self.assertEqual(c1['check'](CAPTURE / 'pulse1', trace_only=True), (ram, 3))
        with self.assertRaisesRegex(FileNotFoundError, 'restored.txt'):
            c1['check'](CAPTURE / 'pulse1')
        with self.assertRaisesRegex(ValueError, 'window'):
            series['series']([CAPTURE, CAPTURE])

    def test_synthetic_series_and_no_mixed_boot(self):
        roots = [fixture(self.tmp / 'p'), fixture(self.tmp / 't', timeout=True)]
        series['series'](roots)
        c1['check'](roots[1] / 'timeout1')
        shutil.copyfile(roots[0] / 'restored.txt', roots[1] / 'restored.txt')
        with self.assertRaisesRegex(ValueError, 'screen identity'):
            series['series'](roots)

    def test_archived_wlan_controls(self):
        for root in CONTROLS:
            c1['wlan_control'](root)
        self.assertEqual(c1['gate'](CONTROLS[0], 'restored'), c1['gate'](CONTROLS[1], 'reuse'))
        root = self.tmp / 'control'
        shutil.copytree(CONTROLS[1], root)
        (root / 'logs').mkdir()
        (root / 'pulse1').mkdir()
        with self.assertRaisesRegex(ValueError, 'control rounds'):
            c1['wlan_control'](root)
        (root / 'pulse1').rmdir()
        c1['wlan_control'](root)
        replace(root / 'window.txt', 'reboot_via=wlan0', 'reboot_via=usb0')
        with self.assertRaisesRegex(ValueError, 'automatic restore witness'):
            c1['wlan_control'](root)

    def test_inconsistent_control_channels(self):
        root = self.tmp / 'control'
        shutil.copytree(CONTROLS[1], root)
        for name, old, new, reason in [
                ('high1/host.txt', 'lock=1 port=1-7', 'lock=1 port=1-9', 'host identity'),
                ('normal1/device/run.txt', 'debug_locks:                             1',
                 'debug_locks:                             0', 'start identity or lockdep'),
                ('high1/port.txt', 'devnum=43 ', 'devnum=99 ', 'devnum discontinuity'),
                ('ram.txt', 'devfreq_proc=0', 'devfreq_proc=1', 'single-port RAM'),
                ('high1/device/run.txt', 'WLAN confirmed', 'WLAN failed', 'marker mismatch'),
                ('normal1/device/probes.txt', '/dwc3_h2_command dwc3_h2_command',
                 '/dwc3_h2_command other_symbol', 'probe group or definition'),
                ('window.txt', 'NCM=cdc_ncm port=1-7', 'NCM=cdc_ncm port=1-9', 'route or port'),
                ('window.txt', 'device lock=', 'control NCM online boot=other reboot_via=wlan0\ndevice lock=',
                 'window order'),
                ('ram.txt', 'pstore=0', 'pstore=0\npstore=1', 'ambiguous RAM'),
                ('high1/device/stats.txt', '/cpu1/stats:', '/cpu0/stats:', 'per-CPU'),
                ('normal1/device/run.txt', c1['RAM'], 'other-uts', 'start identity'),
                ('normal1/port.txt', 'devnum=43 speed=480 carrier=0', 'devnum=44 speed=480 carrier=0',
                 'unexpected enumeration'),
                ('high1/wifi.txt', 'not attached', 'not attached\nwrong-boot', 'single WLAN'),
                ('observe/host.txt', '267d06c957e01de1', '267d06c957e01de2', 'probe script'),
                ('normal1/host.txt', 'rollback disarmed', 'rollback still armed', 'host/target'),
                ('window.txt', 'mode=observe', 'mode=high', 'window order')]:
            with self.subTest(path=name, edit=new):
                path = root / name
                original = path.read_text()
                self.assertIn(old, original)
                path.write_text(original.replace(old, new, 1))
                with self.assertRaisesRegex(ValueError, reason):
                    c1['wlan_control'](root)
                path.write_text(original)

    def test_synthetic_timeout_short(self):
        root = fixture(self.tmp / 't')
        with self.assertRaisesRegex(ValueError, '2000 raw halted reads'):
            c1['check'](synthetic_timeout(root, 1999), trace_only=True)

    def test_synthetic_bad_restore(self):
        for i, (old, new, reason) in enumerate([
                ('pstore=0', 'pstore=1', 'gate restored'), ('Active slot: _b', 'Active slot: _a', 'gate restored'),
                (c1['PROD'], c1['RAM'], 'gate restored'), ('PASS restored', 'FAIL restored', 'gate restored'),
                ('33333333-3333-3333-3333-333333333333', c1['gate'](CAPTURE, 'reuse'), 'boot transitions')]):
            with self.subTest(reason=reason):
                root = fixture(self.tmp / str(i))
                replace(root / 'restored.txt', old, new)
                with self.assertRaisesRegex(ValueError, reason):
                    c1['check'](root / 'pulse1')

    def test_manual_return_not_automatic(self):
        root = fixture(self.tmp / 'p')
        log = root / 'window.txt'
        original = log.read_text()
        for old, new in [('normal reboot SSH rc=0', 'manual fastboot reboot'),
                         ('after 30 s', 'after 191 s'),
                         ('screen_teardown=PASS', 'manual rescue'),
                         ('screen_teardown=PASS', 'normal reboot SSH rc=0')]:
            with self.subTest(change=new):
                log.write_text(original.replace(old, new))
                with self.assertRaisesRegex(ValueError, 'automatic restore witness'):
                    c1['check'](root / 'pulse1')

    def test_trace_pipe_parser(self):
        # Raw tracefs includes an addr field absent from the redacted archive.
        fifo, log, exe = (self.tmp / f for f in ('pipe', 'log', 'drain'))
        subprocess.run(['cc', '-O2', '-Wall', '-Wextra', '-Werror', '-o', exe,
                        HERE / 'hs-mux-h2-shutdown-trace.c'], check=True)
        os.mkfifo(fifo)
        boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
        with fifo.open('r+b', buffering=0) as stream:
            proc = subprocess.Popen([exe, boot, fifo, log, 'dwc3_h2_command', 'ksys_sync'])
            try:
                for event in ('tracing_mark_write: H2-armed', 'dwc3_h2_command <-caller',
                              'dwc3_writel: 0x000000000a600000: addr deadbeef12345678 offset c704 value 00f00000',
                              'dwc3_writel: 0x000000000a600000: offset c704 value 80f00000',
                              'tracing_mark_write: H2-reboot', 'ksys_sync <-caller'):
                    stream.write(f'sh-1234 [000] ..... 1.234567: {event}\n'.encode())
                for _ in range(100):
                    if log.exists() and 'ksys_sync' in log.read_text():
                        break
                    time.sleep(.02)
            finally:
                proc.terminate()
                self.assertEqual(proc.wait(timeout=3), 0)
        data = log.read_text()
        self.assertIn('DCTL=00f00000 RS=0', data)
        self.assertIn('DCTL=80f00000 RS=1', data)
        self.assertIn('signal=15 invalid=0 partial=0', data)
        self.assertNotRegex(data, 'deadbeef|caller|sh-1234')

    def test_shutdown_observer_integrity(self):
        a1 = runpy.run_path(str(HERE / 'hs-mux-h2-a1-check.py'))
        root = fixture(self.tmp / 'recorded')
        ram = c1['gate'](root, 'ram')
        prod = c1['gate'](root, 'restored')
        props = (f'boot={ram} fixture=yes\nDefaultDependencies=no\nBefore=\nConflicts=\n'
                 'StandardOutput=null\nStandardError=null\nActiveState=active\n')
        (root / 'trace-arm.txt').write_text(props + 'PASS trace armed\n')
        (root / 'sample-arm.txt').write_text(props + 'PASS sampler armed\n')
        (root / 'reboot-request.txt').write_text(f'request=fixture boot={ram} via=wlan0\n')
        trace = (f'boot={ram} clock=mono format=1\nalive_us=1 invalid=0\n1.000001 H2-armed\n'
                 '1.000002 dwc3_h2_command\n1.000003 DCTL=00f00000 RS=0\n1.000004 H2-reboot\n'
                 '1.000005 ksys_sync\nend_us=2000000 reason=signal signal=15 invalid=0 partial=0\n')
        sample = (f'boot={ram} clock=MONOTONIC_us format=1\n'
                  '2 3 1 0 systemd S wait_woken writev console - wait_woken,n_tty_write,redirected_tty_write\n')
        for suffix in ('', '-live-final'):
            for kind, file, data in [('trace', 'trace', trace), ('sample', 'samples', sample)]:
                (root / (file + suffix + '.txt')).write_text(data)
                prefix = f'live boot={ram}' if suffix else f'boot={ram} current={prod} unit=absent'
                digest = hashlib.sha256(data.encode()).hexdigest()
                (root / (kind + suffix + '-readback.txt')).write_text(f'{prefix} bytes={len(data)} sha256={digest}\n')
        a1['fault_files'](root, ram)
        c1['check'](root / 'pulse1')
        replace(root / 'samples-live-final.txt', '2 3', '3 4')
        with self.assertRaisesRegex(ValueError, 'sample receipt'):
            a1['fault_files'](root, ram)
        replace(root / 'reboot-request.txt', 'wlan0', 'usb0')
        with self.assertRaisesRegex(ValueError, 'fault reboot route'):
            c1['check'](root / 'pulse1')
        for old, new in [('00f00000 RS=0', '80f00000 RS=1'), ('invalid=0', 'invalid=1'),
                         ('ksys_sync', 'other'), ('H2-reboot', 'other'), (ram, prod)]:
            with self.subTest(change=new):
                path = root / 'trace.txt'
                path.write_text(trace.replace(old, new))
                with self.assertRaises(ValueError):
                    a1['shutdown_trace'](path, ram)

    def test_synthetic_bad_trace(self):
        for i, (name, old, new, reason) in enumerate([
                ('trace.txt', 'offset c704 value 00f00000', 'offset c704 value 80f00000', 'DCTL stop'),
                ('trace.txt', 'offset c70c value 00d200fc', 'offset c70c value 009200fc', 'quiet bits'),
                ('trace.txt', 'pulse=1', 'pulse=0', 'arg pulse'),
                ('lockdep.txt', '1', '0', 'lockdep disabled'), ('stats.txt', 'overrun: 0', 'overrun: 1', 'overrun')]):
            with self.subTest(reason=reason):
                path = fixture(self.tmp / str(i)) / 'pulse1'
                replace(path / 'device' / name, old, new)
                with self.assertRaisesRegex(ValueError, reason):
                    c1['check'](path, trace_only=True)

    def test_synthetic_observe_disappeared(self):
        root = fixture(self.tmp / 'p')
        with (root / 'observe/port.txt').open('a') as f:
            f.write('synthetic absent\n')
        with self.assertRaisesRegex(ValueError, 'host disappearance'):
            lab['check'](root / 'observe')


if __name__ == '__main__':
    unittest.main(verbosity=2)
