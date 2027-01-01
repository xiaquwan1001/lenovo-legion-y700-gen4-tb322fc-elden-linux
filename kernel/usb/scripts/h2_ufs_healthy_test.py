#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Synthetic receipt tests only. Never produce a persistent or deployable export."""
import json
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

import h2_ufs_healthy as h

fixture = runpy.run_path(str(h.HERE / 'hs-mux-h2-a4-preflight-test.py'))['fixture']
CONTROLS = (h.A3['ART'] / 'dwc3-v19-h2-c1-a1-20261230/wlan-control',
            h.A3['ART'] / 'dwc3-v19-h2-c1-a1-stacks-20261230/control')


def synthetic(d, label, source, n):
    # Reuse real trace shapes ONLY as parser test vectors. All four IDs,
    # the UTS, witness, timebase, service output and transcript are synthetic.
    row = fixture(d, n, label)
    files, _ = h.inputs()
    boot = files['boot-h2-ufs2.img'] if label == 'C0' else h.V2['candidate']
    row.update(uts=h.UTS, image=h.V2['image'], manifest=h.V2['manifest'], boot=boot, host_port='1-7')
    (d / 'control.json').write_text(json.dumps(row))
    pre, ram, prod = [row[k] for k in ('pre', 'ram', 'prod')]
    substitutions = {h.C1['gate'](source, 'reuse'): pre, h.C1['gate'](source, 'ram'): ram,
                     h.C1['gate'](source, 'restored'): prod, h.C1['RAM']: h.UTS}
    for name in (*h.C1['ROUNDS'], 'restore'):
        shutil.copytree(source / name, d / name)
    for name in ('reuse', 'ram', 'restored'):
        shutil.copyfile(source / (name + '.txt'), d / ('pre.txt' if name == 'reuse' else name + '.txt'))
    for path in d.rglob('*.txt'):
        text = path.read_text()
        for old, new in substitutions.items():
            text = text.replace(old, new)
        path.write_text(text.replace('PASS reuse', 'PASS pre'))
    for name in ('arm', 'line'):
        (d / (name + '.bin')).write_bytes(bytes.fromhex(row[name]))
    # Shift the synthetic monotonic clock by 100 s so tracing starts after high1.
    hist = d / 'sample-history.txt'
    hist.write_text(re.sub(r'^(1[01])\.|(?<=last_monotonic=)(11)\.', lambda m: '1' + m[0],
                           hist.read_text(), flags=re.M))
    for kind, log in (('trace', 'trace'), ('sample', 'samples')):
        path = d / (log + '.txt')
        data = re.sub(r'^([789])\.', r'10\1.', path.read_text(), flags=re.M)
        data = data.replace('end_us=11100000', 'end_us=111100000')
        # Mirror the actual sampler's PID/parent pairs, not A4.1's placeholders.
        data = data.replace(' 1 1 systemd ', ' 1 0 systemd ').replace(' 2 2 plymouthd ', ' 2 1 plymouthd ')
        data = re.sub(r'\b1100\d{4}\b', lambda m: '1' + m[0], data)
        path.write_text(data)
        digest = h.sha(path.read_bytes())
        (d / (kind + '-readback.txt')).write_text(
            f'boot={ram} current={prod} unit=absent bytes={path.stat().st_size} sha256={digest}\n'
            f'PASS cleanup boot={ram} current={prod} sha256={digest}\n')
    for kind, old, new in [('sample', h.A4['UTS'], h.UTS), ('trace', 'functions=ksys_sync', 'functions=' + h.FILTERS)]:
        path = d / (kind + '-arm.txt')
        path.write_text(path.read_text().replace(old, new))
    backup, arm, go, auto, line, restore = row['events']
    (d / 'go.txt').write_text(go + '\n')
    (d / 'timing.txt').write_text(f"ram={ram} challenge={row['challenge']} prod={prod} "
                                  'request_ns=1000000000 go_ns=1030000000 return_ns=191000000000\n')
    route = f'OOB host=fixture target=wlan0 boot={ram} NCM=cdc_ncm port=1-7'
    window = [f'LEASE critical bridge=held boot={pre}', route.replace(ram, pre), backup,
              f"MODULES {h.UTS} 1516/1516 {files['h2.sha256']}", f'BOOT {label} {boot}',
              f'NCM SSH boot={ram} after 31 s', route]
    for name in ('observe', 'normal1', 'high1'):
        window.extend(s for s in (d / name / 'host.txt').read_text().splitlines()
                      if any(k in s for k in (' mode=', ' SNAP final ', ' NCM SSH same boot=')))
    window.extend([f"WITNESS {files['h2_blk_late.ko']}", arm, 'PASS trace armed', 'PASS sampler armed',
                   route, f'control NCM online boot={ram} reboot_via=wlan0', (d / 'reboot-request.txt').read_text().strip(),
                   go, 'normal reboot SSH rc=0', f'NCM SSH boot={prod} after 190 s', auto, line, restore])
    for kind in ('sample', 'trace'):
        window.extend((d / (kind + '-readback.txt')).read_text().splitlines())
    window.extend([route.replace(ram, prod), f'CLEAN boot={prod} modules=absent staging=absent timers=absent probes=absent',
                   f'SCREEN boot={prod} Off/4', f'RELEASE boot={prod} bridge=free lease=free'])
    (d / 'window.txt').write_text('\n'.join(window) + '\n')
    return row


class Healthy(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(TemporaryDirectory()))
        self.c0, self.c1 = self.root / 'C0', self.root / 'C1'
        self.first = synthetic(self.c0, 'C0', CONTROLS[0], 1)
        self.row = synthetic(self.c1, 'C1', CONTROLS[1], 3)

    def test_rehearsal_never_authorizes(self):
        h.pair(self.root)
        for root, reason in ((self.root, 'exports consistent only'), (CONTROLS[0], 'inconsistent or incomplete')):
            out = subprocess.run([sys.executable, '-B', h.__file__, root], text=True, capture_output=True)
            self.assertEqual(out.returncode, 1)
            self.assertEqual(out.stdout, '')
            self.assertTrue(out.stderr.startswith('VETO: ' + reason), out.stderr)
            self.assertNotIn(str(root), out.stderr)

    def test_pin_chain_and_sector(self):
        path = self.c1 / 'control.json'
        for changes in (dict(uts=h.A4['UTS']), dict(image=h.A4['IMAGE']), dict(manifest=h.A4['MANIFEST']),
                        dict(boot=self.first['boot']), dict(boot=h.VARIANTS['v1']['candidate']),
                        dict(host_port='1-8'), dict(backup=self.row['backup'] | {'sector': h.sha(b'changed')})):
            path.write_text(json.dumps(self.row | changes))
            with self.subTest(keys=list(changes)), self.assertRaises(ValueError):
                h.pair(self.root)
        files, excluded = h.inputs()
        self.assertIn(h.C1['gate'](CONTROLS[0], 'ram'), excluded)
        self.assertIn(h.A4['load'](h.ART / 'h2-c1-a46-ufs-recovery-20270101/cut/run.json')['boot'], excluded)
        self.assertEqual(len(files), 7)

    def test_raw_and_exported_frames(self):
        for name in ('line.bin', 'arm.bin', 'go.txt', 'timing.txt', 'trace-readback.txt', 'sample-readback.txt',
                     'ram.txt', 'normal1/device/lockdep.txt', 'restore/screen-teardown-h2.txt'):
            path = self.c1 / name
            saved = path.read_bytes()
            path.unlink()
            with self.subTest(missing=name), self.assertRaises(OSError):
                h.pair(self.root)
            if name.endswith('.bin') or name in ('go.txt', 'timing.txt'):
                shutil.copyfile(self.c0 / name, path)
                with self.subTest(mixed=name), self.assertRaises(ValueError):
                    h.pair(self.root)
            path.write_bytes(saved)

    def test_stop_and_extra_round(self):
        for name in ('manual', 'pulse1', 'timeout1', 'high2', 'STOP.txt'):
            p = self.c1 / name
            p.mkdir()
            with self.subTest(name=name), self.assertRaises(ValueError):
                h.pair(self.root)
            p.rmdir()

    def test_symlink_and_conflicting_state(self):
        original = self.c1 / 'line.bin'
        original.rename(self.root / 'sector')
        original.symlink_to(self.root / 'sector')
        with self.assertRaisesRegex(ValueError, 'non-file input'):
            h.pair(self.root)
        original.unlink()
        (self.root / 'sector').rename(original)
        for name, old, new, reason in [
                ('restored.txt', 'pstore=0', 'pstore=0\npstore=1', 'conflicting production gate'),
                ('pre.txt', 'port1 partner=0', 'port1 partner=1', 'production wiring'),
                ('restore/screen-teardown-h2.txt', 'drm_dpms=Off', 'drm_dpms=On', 'production screen')]:
            path = self.c1 / name
            data = path.read_text()
            path.write_text(data.replace(old, new, 1))
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, reason):
                h.pair(self.root)
            path.write_text(data)

    def test_one_request_deadline_and_cleanup(self):
        for name, old, new in [
                ('timing', '191000000000', '191000000001'), ('timing', '1030000000', '1000000000'),
                ('window', 'after 190 s', 'after 35 s'), ('window', 'MODULES ', 'MISSING '),
                ('window', 'bridge=held', 'bridge=free'), ('window', '1516/1516', '1515/1516'),
                ('window', 'WITNESS ', 'WITNESS 9'), ('window', 'PASS trace armed', 'PASS sampler armed'),
                ('window', 'request=t', 'request=t\nrequest=t'), ('window', 'GO ', 'GO other '),
                ('window', 'probes=absent', 'probes=active'), ('window', 'lease=free', 'lease=held'),
                ('window', 'Off/4', 'On/0'), ('window', 'modules=absent', 'modules=present'),
                ('trace-arm', 'ksys_sync', 'unknown'), ('sample-arm', 'Before=', 'Before=\nBefore=shutdown.target'),
                ('ram-cmdline', 'plymouth.ignore-serial-consoles', 'nosplash')]:
            path = self.c1 / (name + '.txt')
            text = path.read_text()
            self.assertIn(old, text)
            path.write_text(text.replace(old, new, 1))
            with self.subTest(name=name, change=new), self.assertRaises(ValueError):
                h.pair(self.root)
            path.write_text(text)

    def test_faults_and_gate_conflicts(self):
        for name, old, new in [
                ('pre', 'androidboot.slot_suffix=_b', 'androidboot.slot_suffix=_b\nandroidboot.slot_suffix=_a'),
                ('ram', 'androidboot.slot_suffix=_b', 'androidboot.slot_suffix=_a'),
                ('pre', 'out low', 'out high'), ('restored', 'battery=', 'battery=0\nbattery=')]:
            path = self.c1 / (name + '.txt')
            original = path.read_text()
            self.assertIn(old, original)
            path.write_text(original.replace(old, new))
            with self.subTest(stage=name, old=old), self.assertRaisesRegex(ValueError, 'slot, battery or GPIO29'):
                h.pair(self.root)
            path.write_text(original)
        path = self.c1 / 'sample-history.txt'
        good = path.read_text()
        for fault in ('kernel-fault', 'stop-timeout', 'usb-role-failed', 'plymouth-failure'):
            for boot, anchor in [('ram', '111.000000 final-target'), ('prod', 'reader_rc=0 lines=300')]:
                self.assertIn(anchor, good)
                stamp = '110.300000' if boot == 'ram' else '12.000000'
                path.write_text(good.replace(anchor, f'{stamp} {fault}\n' + anchor))
                with self.subTest(boot=boot, fault=fault), self.assertRaises(ValueError):
                    h.pair(self.root)
                path.write_text(good)

    def test_pid_and_symbol_provenance(self):
        h.healthy_observers(CONTROLS[1])  # archived real sampler shape, not a new control
        path = self.c1 / 'samples.txt'
        header, pid1, daemon = path.read_text().splitlines()
        for rows in [[daemon.replace(' 2 1 ', ' 1 0 ')], [pid1.replace('systemd', 'unknown'), daemon],
                     [pid1.replace(' 1 0 ', ' 1 1 '), daemon], [pid1, daemon.replace(' 2 1 ', ' 0 1 ')],
                     [pid1, daemon.replace('poll,syscall', '?,-')]]:
            path.write_text('\n'.join([header, *rows]) + '\n')
            # Keep the independent SHA and byte-count receipts consistent.
            receipt = self.c1 / 'sample-readback.txt'
            before = receipt.read_text()
            after = re.sub(r'bytes=\d+', 'bytes=' + str(path.stat().st_size), before)
            after = re.sub(r'sha256=\w+', 'sha256=' + h.sha(path.read_bytes()), after)
            receipt.write_text(after)
            window = self.c1 / 'window.txt'
            window.write_text(window.read_text().replace(before, after))
            with self.subTest(rows=rows), self.assertRaisesRegex(ValueError, 'sample|symbolic stack'):
                h.pair(self.root)

    def test_independent_trace(self):
        path = self.c1 / 'trace.txt'
        good = path.read_text()
        h.shutdown_trace(self.c1, self.row)
        for data in (good.replace('107.', '007.'), good.replace('109.', '107.'), good + 'partial=1\n',
                     good.replace('ksys_sync', 'dwc3_h2_command'), good.replace('ksys_sync', 'DCTL=80000000 RS=0')):
            path.write_text(data)
            with self.assertRaises(ValueError):
                h.shutdown_trace(self.c1, self.row)


if __name__ == '__main__':
    unittest.main(verbosity=2)
