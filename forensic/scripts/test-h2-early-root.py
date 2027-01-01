"""Offline archive inventory and separate synthetic B14 controls."""

import csv
from hashlib import sha256
from pathlib import Path
import re
import unittest
from uuid import UUID

from h2_early_root import check, lun_digest, Refused

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'forensic/reports/artifacts'
A4 = ROOT / 'kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a4-boot-evidence-20270101'


def table(name):
    with (A4 / name).open(encoding='utf-8') as f:
        return list(csv.DictReader(f, delimiter='\t'))


class Archive(unittest.TestCase):
    def test_selections(self):
        cov, events = table('coverage.tsv'), table('events.tsv')
        self.assertEqual((len(cov), len(events)), (7, 167))
        self.assertEqual([int(r['list_index']) for r in cov], [-11, -10, -9, -8, -4, -3, -2])
        self.assertEqual([r['UTS_key'] for r in cov],
                         ['UFS2', 'vk189', 'UFS2', 'vk189', 'vk189', 'UFS2', 'vk189'])
        disk = (ART / 'h2-c1-early-handoff-20270101/disk.txt').read_text()
        for row in cov:
            key = row['boot8']
            self.assertRegex(key, '^[0-9a-f]{8}$')
            items = [r for r in events if r['boot8'] == key and r['transport'] == 'kernel']
            names = [r['event_redacted'] for r in items]
            self.assertEqual(sum(x.startswith('kernel args: _b;') for x in names), 1)
            if row['UTS_key'] == 'UFS2':
                self.assertEqual(names.count('sda17 re-mounted'), 1)
                switch, = [r for r in items if r['event_redacted'] == 'switch root sda17']
                if row['ignore_count'] == '1':
                    self.assertIn(key + '.jsonl sha256=' + row['sha256_jsonl'] + '\n', disk)
                    section = disk.split(key + '.jsonl ')[1].splitlines()
                    self.assertEqual(section[2], switch['json_row'] +
                                     ' [init] switching root to /dev/sda17 (/init)')
            else:
                self.assertEqual(names.count('sda17 mounted rw'), 1)
        self.assertEqual(disk.count('switching root to /dev/sda17'), 2)

    def test_other_dmesg_is_not_a_transcript(self):
        other = ART / 'pstore-mu-uefi-repro-20261231'
        inputs = []
        ids = set()
        for name in ('07-dmesg-full', '16-dmesg-bootonly', '27-dmesg-guard-full'):
            raw = (other / (name + '.txt')).read_text()
            inputs.append(raw)
            cmd, = re.findall(r'Kernel command line: (.*)', raw)
            self.assertEqual(cmd.split().count('elden_root=LABEL=linux'), 1)
            fs, = re.findall(r'EXT4-fs \(sda17\): mounted filesystem (\S+) r/w', raw)
            ids.add(UUID(fs))
            chain = ['resolved LABEL=linux -> /dev/sda17', 'dev=/dev/sda17 fstype=ext4 '
                     'target=/newroot cmdline_elden_root=LABEL=linux', 'mounted filesystem ' + fs,
                     'switching root to /dev/sda17 (/init)', 're-mounted ' + fs]
            pos = [raw.index(x) for x in chain]
            self.assertEqual(pos, sorted(pos))
            self.assertIsNone(re.search(r'(?m)^\d+ \d+ \d+:\d+ / / ', raw))
        self.assertEqual(len(ids), 1)
        with self.assertRaises(Refused):
            check(fixture()[0], inputs)


CH = '1' * 32
BOARD, UNIT = '2' * 64, '3' * 64
CTRL = '/sys/devices/platform/example.ufs'
DISK = lun_digest(CTRL, UNIT, '0', '73728', '4096')
PART, FS, OLD = [str(UUID(int=i)) for i in (4, 5, 6)]
CMD = 'elden_root=LABEL=linux androidboot.slot_suffix=_b'


def fixture(drift=False, cmd=CMD):
    plan = [f'B14 {CH} {BOARD} {DISK} 17 2048 65536 {PART} {FS}']
    samples = []
    for i, role in enumerate(('pre', 'ram', 'post')):
        boot = str(UUID(int=10+i))
        uts, image = ('UFS2', '4' * 64) if i == 1 else ('prod', '5' * 64)
        digest = sha256((cmd + '\n').encode()).hexdigest()
        plan.append(f'{role} {boot} {uts} {image} {digest}')
        name, minor, mid = ('sdb17', 3, 41) if drift and i == 1 else ('sda17', 0, 32)
        dev = f'259:{minor}'
        host, seq = (2, 15) if drift and i == 1 else (0, 10)
        scsi = f'{CTRL}/host{host}/target{host}:0:0/{host}:0:0:0'
        unique, ns = (2147483690, 4026531833) if drift and i == 1 else (2147483680, 4026531832)
        body = [f'host {BOARD} {uts} {image}', f'cmd {cmd}',
                f'origin mount /newroot {mid} {dev} /dev/{name} {unique} {ns}',
                f'view pid1 2 {mid} {ns}',
                f'mi {mid} 1 {dev} / / rw,noatime shared:1 - ext4 /dev/{name} rw',
                f'mi 83 {mid} 0:21 / /run rw - tmpfs tmpfs rw',
                f'root / {mid} {dev} {FS} {unique} {ns}',
                f'file /var/lib/b14-example/round {mid} {dev} {FS} {unique} {ns}',
                f'node /dev/{name} block {dev} {seq}',
                f'sys {name} 259 {minor} partition 17 2048 65536 {PART} {seq}',
                f'parent {scsi}/block/{name[:-2]}/{name} {scsi} {seq} 73728 4096 {UNIT}',
                f'probe {dev} ext4 linux {FS} {PART}']
        samples.append(''.join(f'{role} {CH} {boot} {row}\n' for row in body))
    return '\n'.join(plan) + '\n', samples


class Synthetic(unittest.TestCase):
    def test_same_and_renumbered(self):
        for drift in (False, True):
            self.assertIsNone(check(*fixture(drift)))

    def test_mount_identity_within_each_boot(self):
        plan, samples = fixture()
        for i, sample in enumerate(samples):
            rows = sample.splitlines(True)
            for field in ('2147483680', '4026531832'):
                for j, row in enumerate(rows):
                    if field not in row:
                        continue
                    for replacement in ('', ' ' + str(int(field) + 1)):
                        trial = samples.copy()
                        trial[i] = ''.join(rows[:j] + [row.replace(' ' + field, replacement)] + rows[j+1:])
                        with self.subTest(stage=i, row=j), self.assertRaises(Refused):
                            check(plan, trial)
            for value in ('0', '32', '2147483648', str(2**64), '02147483680'):
                trial = samples.copy()
                trial[i] = sample.replace('2147483680', value)
                with self.assertRaises(Refused):
                    check(plan, trial)
        with self.assertRaises(Refused):
            check(plan, [s.replace(' 2147483680', '').replace(' 4026531832', '') for s in samples])

    def test_source_omission_duplicate_or_wrong_round(self):
        plan, samples = fixture()
        for i, sample in enumerate(samples):
            rows = sample.splitlines(True)
            for j, row in enumerate(rows):
                for replacement in ('', row * 2, row.replace(CH, '9' * 32),
                                    row.replace(str(UUID(int=10+i)), OLD)):
                    trial = samples.copy()
                    trial[i] = ''.join(rows[:j] + [replacement] + rows[j+1:])
                    with self.subTest(stage=i, row=j), self.assertRaises(Refused):
                        check(plan, trial)

    def test_stage_and_external_binding(self):
        plan, samples = fixture()
        a, b, c = samples
        for bad in ([a, b], [a, b, c, c], [b, a, c], [a, b, a], [c, b, a]):
            with self.assertRaises(Refused):
                check(plan, bad)
        for before, after in [(BOARD, '0'*64), (DISK, BOARD), (FS, PART),
                              (str(UUID(int=11)), '00000000'), (CH, '0'*32),
                              (str(UUID(int=12)), str(UUID(int=10))), ('UFS2', 'prod'),
                              ('4'*64, '5'*64)]:
            with self.subTest(field=before), self.assertRaises(Refused):
                check(plan.replace(before, after), [s.replace(before, after) for s in samples])

    def test_external_anchor_limit(self):
        plan, samples = fixture()
        unit2 = 'b'*64
        for old, new in [(FS, OLD), (PART, OLD), (BOARD, 'a'*64), (UNIT, unit2),
                         (CH, '9'*32), (str(UUID(int=11)), OLD)]:
            changed = [s.replace(old, new) for s in samples]
            with self.subTest(anchor=old), self.assertRaises(Refused):
                check(plan, changed)
            # Wholesale substitution of trusted expectations too is indistinguishable.
            if old == UNIT:
                old, new = DISK, lun_digest(CTRL, unit2, '0', '73728', '4096')
            self.assertIsNone(check(plan.replace(old, new), changed))

    def test_wrong_selector_even_with_matching_digest(self):
        for extra in (' ubuntu_root=LABEL=linux', ' elden_root=LABEL=linux', ' root=/dev/sdb17',
                      ' androidboot.slot_suffix=_a', ' "elden_root=LABEL=other"'):
            with self.assertRaises(Refused):
                check(*fixture(cmd=CMD+extra))

    def test_misbinding(self):
        plan, (a, b, c) = fixture()
        # Keep the same FS UUID even when replacing every mention of the partition or disk.
        for old, new in [(BOARD, 'a'*64), (UNIT, 'a'*64), (PART, OLD), (FS, OLD),
                         ('2048', '2049'), ('65536', '65535'), ('partition 17', 'partition 18'),
                         ('sys sda17', 'sys sdb17'), ('259 0', '259 3'), ('block 259:0', 'block 8:1'),
                         ('node /dev/sda17', 'node /dev/sdb17'), ('probe 259:0', 'probe 8:1'),
                         ('ext4 linux', 'ext4 linux2'), ('ext4 linux '+FS, 'ext4 linux '+OLD),
                         ('root / 32 259:0', 'root / 32 8:1'), ('round 32', 'round 83'),
                         ('view pid1 2', 'view pid1 1'), ('mount /newroot 32', 'mount /newroot 83'),
                         ('origin mount', 'origin bind'), ('cmd elden', 'cmd wrong'),
                         ('UFS2', 'prod'), ('4'*64, '6'*64), ('mi 32 1 259:0', 'mi 32 1 8:1'),
                         ('- ext4 /dev/sda17', '- ext4 /dev/sdb17'), ('- ext4', '- overlay'),
                         ('/ / rw', '/sub / rw'), ('/ / rw', '/ / ro'), ('/ / rw', '/ / rw,bind'),
                         ('/dev/sda17 rw', '/dev/sda17 ro'), ('shared:1 -', 'shared:1'),
                         ('83 32', '83 83'), ('83 32', '32 32'), ('0:21', '259:0'),
                         ('tmpfs tmpfs', 'ext4 /dev/sda17'), ('0:21', '4096:1'),
                         ('/run ', '/var\\040lib '), ('/run ', '/var/../run ')]:
            self.assertIn(old, b)
            with self.subTest(field=old, change=new), self.assertRaises(Refused):
                check(plan, [a, b.replace(old, new), c])

    def test_parent_lun(self):
        plan, (a, b, c) = fixture()
        for old, new in [('block 259:0 10', 'block 259:0'), (f'{PART} 10', f'{PART} 11'),
                         (' 10 73728', ' 11 73728'), ('/host0/', '/host1/'),
                         ('/target0:', '/target2:'), ('/0:0:0:0', '/0:0:0:1'),
                         ('/0:0:0:0', '/0:0:0:8'), ('/0:0:0:0', '/0:0:0:00'),
                         ('/block/sda/', '/block/sdb/'), ('/sda17 /sys', '/sdb17 /sys'),
                         ('example.ufs', 'other.ufs'), ('73728', '73736'), ('4096', '512'),
                         (UNIT, '0'*64)]:
            self.assertIn(old, b)
            with self.subTest(field=old, change=new), self.assertRaises(Refused):
                check(plan, [a, b.replace(old, new), c])
        for old, new in [('2048', '2049'), ('65536', '65537'), ('65536', '73728')]:
            with self.assertRaises(Refused):
                check(plan.replace(old, new), [s.replace(old, new) for s in (a, b, c)])
        same = plan.replace(DISK, lun_digest(CTRL, BOARD, '0', '73728', '4096'))
        with self.assertRaisesRegex(Refused, 'independent storage identity'):
            check(same, [s.replace(UNIT, BOARD) for s in (a, b, c)])
        # The legacy per-stage opaque digest is not a parent observation.
        legacy = [''.join(line.replace('block 259:0 10', 'block 259:0')
                          .replace(f'{PART} 10', f'{PART} {DISK}')
                          for line in s.splitlines(True) if ' parent ' not in line) for s in (a, b, c)]
        with self.assertRaises(Refused):
            check(plan, legacy)

    def test_cover_in_either_order(self):
        plan, (a, b, c) = fixture()
        for target in ('/', '/var', '/var/lib', '/var/lib/b14-example', '/var/lib/b14-example/round'):
            rows = b.replace('/run ', target + ' ').splitlines(True)
            for view in (rows, rows[::-1]):
                with self.assertRaises(Refused):
                    check(plan, [a, ''.join(view), c])


if __name__ == '__main__':
    unittest.main()
