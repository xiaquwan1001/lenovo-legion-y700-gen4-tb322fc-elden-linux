#!/usr/bin/env python3
"""Cross-check archived APSS results and the board override on in-memory DT fixtures."""
import csv
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess
import unittest

import libfdt

ROOT = Path(__file__).resolve().parents[4]
BUILD = ROOT / 'kernel/build/reports/artifacts'
OLD = BUILD / 'vk215-nowdt-ondevice-20261230'
REG = BUILD / 'vk215-regressions-20261230'
B01 = BUILD / 'daily-elden-20261230T152154Z/B01'
ALIGN = ROOT / 'kernel/upstream/reports/artifacts/vk216-align-20261231'


def rows(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter='\t'))


def fields(path):
    return dict(line.split('\t', 1) for line in path.read_text().splitlines())


class APSS(unittest.TestCase):
    def test_boot_identity(self):
        events = (OLD / 'd01-failed-first-boot-events.tsv').read_text().splitlines()
        self.assertEqual([e.split('\t')[3] for e in events if '\tend\t021-ram\t' in e], ['0'])
        self.assertEqual(sum('\terror\t65\tUTS/boot_id drift' in e for e in events), 1)
        uts, boot = (OLD / 'd01-failed-first-boot-identity.txt').read_text().splitlines()
        self.assertTrue(uts.endswith('g0c176e8fd5eb'))
        production = [e.split('\t') for e in events if '\tproduction\t' in e]
        self.assertEqual({e[2] for e in production}, {uts})
        self.assertNotIn(boot, {e[3] for e in production})

        trials = rows(REG / 'rounds.tsv')
        full = [r for r in trials if r['observed_boot_id'] != '-']
        self.assertCountEqual([r['trial'] for r in full], ['attempt1', 'attempt2', 'last'])
        image = {r['image_sha256_at_boot'] for r in full}
        self.assertEqual(len(image), 1)
        self.assertIn('Full boot image SHA-256: ' + image.pop(), (OLD / 'watchdog-fix.txt').read_text())
        ids = [r['observed_boot_id'].replace('-', '') for r in full]
        self.assertEqual(len(set(ids)), 3)
        candidates = [r for r in rows(REG / 'journal.tsv') if r['uts_suffix'] == 'ge0b91505a034']
        self.assertCountEqual(ids, [r['boot_id'] for r in candidates])
        for r in candidates:
            self.assertEqual((r['opp0_384M'], r['opp0_1017.6M']), ('6', '2'))
        self.assertEqual(sum(r['production_b_hashes_ok'] == '1' for r in full), 3)
        self.assertEqual(sum(r['safe_end'] == '1' for r in full), 2)
        self.assertEqual(sum(r['quick_rc'] == '0' for r in full), 0)
        diag = {r['trial']: r['log_bytes'] for r in trials if r['observed_boot_id'] == '-'}
        self.assertEqual((diag['k215d215'], diag['nowdt']), ('0', '71063'))

    def test_cpu_control(self):
        # Same #26 setting, opposite watchdog state in each host pair.
        host = (REG / 'host.txt').read_text().splitlines()
        for arm, disabled, tables in [('orig', False, True), ('wdt', True, True),
                                      ('cpu', False, False), ('both', True, False)]:
            prefix = f'{arm} disabled {disabled} cpu_opp_icc {tables} SCMI 6+2,'
            self.assertEqual(sum(line.startswith(prefix) for line in host), 1)
        window = rows(BUILD / 'window-75-f69035c/dt.tsv')
        counts = {r['DTB']: (r['upstream_only'], r['window_port']) for r in window}
        self.assertEqual(counts['qcom,apss-wdt-sm8750'], ('1', '0'))
        self.assertEqual(counts['cpus.perf'], ('8', '8'))
        for key in ('cpus.interconnects', 'cpus.operating-points-v2'):
            self.assertEqual(counts[key], ('8', '0'))

    def test_archived_variants(self):
        lines = (ALIGN / 'picks.txt').read_text().splitlines()
        raw = {pair[1]: pair[0] for pair in map(str.split, lines)
               if len(pair) == 2 and len(pair[0]) == 64 and pair[1].endswith('.dtb')}
        checks = [s.split(':', 1)[0].split() for s in lines
                  if s.startswith(('PASS reserved ', 'FAIL reserved '))]
        self.assertEqual(len(checks), 9)
        table = rows(ALIGN / 'dt-check.tsv')
        variants = ('baseline', 'masked', 'reserved')
        for board in ('lenovo-elden', 'mtp', 'qrd'):
            name = f'sm8750-{board}.dtb'
            entries = [r for r in table if r['dtb'] == name and r['variant'] in variants]
            self.assertCountEqual([r['variant'] for r in entries], variants)
            index = {r['variant']: r for r in entries}
            elden = board == 'lenovo-elden'
            states = ('disabled', 'disabled', 'reserved') if elden else ('implicit', 'reserved', 'reserved')
            for variant, expected in zip(variants, states):
                self.assertEqual(index[variant]['apss_watchdog_status'], expected)
                result = 'PASS' if expected == 'reserved' else 'FAIL'
                self.assertIn([result, 'reserved', f'{variant}/{name}'], checks)
            dtb = [raw[f'{v}/{name}'] for v in variants]
            dts = [index[v]['dtc_sorted_dts_sha256'] for v in variants]
            for base, masked, reserved in (dtb, dts):
                self.assertNotEqual(base, reserved)
                self.assertEqual(masked, base if elden else reserved)
            if elden:
                self.assertEqual(dtb[0], fields(B01 / 'identity.tsv')['DT_SHA256'])

    def test_board_override(self):
        series = {r['order']: r for r in rows(B01 / 'series.tsv')}
        before = fields(BUILD / 'daily-elden-20261230T044140Z/B01/identity.tsv')
        self.assertEqual(series['24']['tree_after'], before['TREE'])
        self.assertEqual(series['26']['tree_after'], fields(B01 / 'identity.tsv')['TREE'])
        for order in ('25', '26'):
            data = (ROOT / series[order]['path']).read_bytes()
            self.assertEqual(sha256(data).hexdigest(), series[order]['sha256'])
        patch = (ROOT / series['25']['path']).read_text().splitlines()
        override = '\n'.join(s[1:] for s in patch if s.startswith('+') and not s.startswith('+++'))
        enabled = runpy.run_path(str(ROOT / 'kernel/build/scripts/check-elden-daily-image.py'))['enabled']
        reserved = runpy.run_path(str(ROOT / 'kernel/upstream/scripts/check-sm8750-picks.py'))['reserved']
        path = '/soc@0/watchdog@16410000'
        # Synthetic SoC context, not the upstream diff or an SM8750 DTB.
        for soc, board, expected in [(None, False, None), (None, True, 'disabled'),
                                     ('reserved', True, 'disabled'), ('reserved', False, 'reserved')]:
            with self.subTest(soc=soc, board=board):
                status = f'status = "{soc}";' if soc else ''
                source = '''/dts-v1/;
/ {
    #address-cells = <1>; #size-cells = <1>;
    soc@0 {
        reg = <0 0x20000000>; #address-cells = <1>; #size-cells = <1>;
        watchdog@16410000 {
            compatible = "qcom,apss-wdt-sm8750", "qcom,kpss-wdt";
            reg = <0x16410000 0x1000>;
            %s
        };
    };
};
%s
''' % (status, override if board else '')
                blob = subprocess.check_output(['dtc', '-I', 'dts', '-O', 'dtb'], input=source.encode())
                dt = libfdt.Fdt(blob)
                node = dt.path_offset(path)
                value = dt.getprop(node, 'status').as_str() if dt.hasprop(node, 'status') else None
                self.assertEqual(value, expected)
                self.assertEqual(node in dict(enabled(dt)), expected is None)
                if expected == 'reserved':
                    reserved(dt)
                else:
                    with self.assertRaisesRegex(ValueError, 'status is not reserved'):
                        reserved(dt)


if __name__ == '__main__':
    unittest.main()
