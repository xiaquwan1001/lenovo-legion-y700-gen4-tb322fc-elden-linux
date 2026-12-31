#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Synthetic A4 control receipts. No lab files, hardware or kernel binaries needed."""
from importlib.util import module_from_spec, spec_from_file_location
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from uuid import UUID
import zlib

from h2_ufs_late_frame import FRAME, ARM, LINE

spec = spec_from_file_location('review', Path(__file__).with_name('hs-mux-h2-a4-preflight.py'))
a = module_from_spec(spec)
spec.loader.exec_module(a)
sha = a.sha
DELTA = sha(b'synthetic UFS C1')


def ident(i):
    return str(UUID(int=i))


def frame(kind, boot, challenge, floor=20, end=21):
    line = b'<0>[   14.000000][    T1] reboot: Restarting system\n' if kind == LINE else b''
    fields = (floor, end - 1, end, 456) if line else (20, 20, 20, 0)
    raw = FRAME.pack(1, kind, len(line), UUID(boot).bytes, UUID(challenge).bytes, *fields, line, 0)[:-4]
    return (raw + zlib.crc32(raw).to_bytes(4, 'little')).ljust(512, b'\0').hex()


def fixture(d, n, label):
    d.mkdir()
    pre, ram, prod, token = map(ident, (n, n + 1, n + 2, n + 10))
    backup = {k: sha(k.encode()) for k in ('device', 'geometry', 'primary', 'secondary', 'full', 'sector')}
    plan = sha(token.encode())
    backup.update(pre=pre, challenge=token, plan=plan, target='sda:pstoredump:0:125829120:4096')
    arm, line = [frame(k, ram, token) for k in (ARM, LINE)]
    row = dict(label=label, uts=a.UTS, manifest=a.MANIFEST, image=a.IMAGE,
               boot=a.BOOT if label == 'C0' else DELTA, pre=pre, ram=ram, prod=prod, challenge=token,
               wiring='port0:device:sink:480 port1:absent gpio29:low wlan0', host_port='1-2',
               backup=backup, restore=dict(prod=prod, plan=plan, bytes=125829120,
                                           readback=backup['full'], method='sector-fsync'),
               sampler=sha(b'sampler'), drain=sha(b'drain'), arm=arm, line=line,
               events=[f'BACKUP {pre} {token} {plan}', f'ARM {ram} {token} {sha(bytes.fromhex(arm))}',
                       f'GO {ram} {token} wlan0', f'AUTO {prod}', f'LINE {ram} {token} {sha(bytes.fromhex(line))}',
                       f"RESTORE {prod} {backup['full']}"])
    (d / 'control.json').write_text(json.dumps(row))
    cmd = a.CMD + (' ' + a.IGNORE if label == 'C1' else '')
    (d / 'ram-cmdline.txt').write_text(cmd + ' androidboot.bootdevice=fake\n')
    (d / 'reboot-request.txt').write_text(f'request=t boot={ram} via=wlan0 challenge={token}\n')
    (d / 'window.txt').write_text(f'NCM SSH boot={ram} after 30 s\nnormal reboot SSH rc=0\n'
                                  f'NCM SSH boot={prod} after 190 s\n')
    (d / 'sample-history.txt').write_text(
        f'listed boot={UUID(ram).hex} index=-1\nlisted boot={UUID(prod).hex} index=0 intervening_listed=0\n'
        f'boot={ram}\n10.000000 plymouth-starting\n10.200000 plymouth-started\n11.000000 final-target\n'
        '11.020000 reboot-service-finished\n11.030000 reboot-target\n11.200000 journal-stopped\n'
        'after_final_s=0.200000 kernel=1 other=3\nreader_rc=0 lines=70 last_monotonic=11.200000\n'
        f'boot={prod}\nreader_rc=0 lines=300 last_monotonic=19.000000\n')
    for kind, name, signature, ready, data in [
        ('sample', 'samples', f"uts={a.UTS} sampler={row['sampler']}", 'sampler',
         'clock=MONOTONIC_us format=1\n11001100 11001120 1 1 systemd S poll - - - poll,syscall\n'
         '11002100 11002120 2 2 plymouthd S poll - - - poll,syscall\n'),
        ('trace', 'trace', f"collector={row['drain']} functions=ksys_sync", 'trace',
         'clock=mono format=1\n7.000000 H2-armed\n8.000000 H2-reboot\n9.000000 ksys_sync\n'
         'end_us=11100000 reason=signal signal=15 invalid=0 partial=0\n')]:
        (d / (kind + '-arm.txt')).write_text(
            f'boot={ram} {signature}\nBefore=\nConflicts=\nDefaultDependencies=no\nStandardOutput=null\n'
            f'StandardError=null\nActiveState=active\nPASS {ready} armed\n')
        raw = (f'boot={ram} ' + data).encode()
        (d / (name + '.txt')).write_bytes(raw)
        (d / (kind + '-readback.txt')).write_text(
            f'boot={ram} current={prod} unit=absent bytes={len(raw)} sha256={sha(raw)}\n'
            f'PASS cleanup boot={ram} current={prod} sha256={sha(raw)}\n')
    return row


class Review(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.c0, self.c1 = self.root / 'C0', self.root / 'C1'
        self.old = fixture(self.c0, 1, 'C0')
        self.row = fixture(self.c1, 3, 'C1')
        self.json = self.c1 / 'control.json'

    def check(self, excluded=()):
        with patch.object(a, 'IGNORE_BOOT', DELTA):
            a.pair(self.root, excluded)

    def reject(self, **changes):
        with self.subTest(keys=list(changes)):
            self.json.write_text(json.dumps(self.row | changes))
            with self.assertRaises(ValueError):
                self.check()

    def test_missing_review_pin_and_synthetic_pair(self):
        with self.assertRaises(ValueError):
            a.pair(self.root, set())
        self.check()
        with self.assertRaises(ValueError):
            self.check({self.old['ram']})
        self.json.write_text('{"label":"C0",' + self.json.read_text()[1:])
        with self.assertRaisesRegex(ValueError, 'duplicate key'):
            self.check()

    def test_immutable(self):
        for key, value in [('uts', a.A3['C1']['RAM']), ('image', sha(b'old')), ('boot', a.BOOT),
                           ('boot', a.A3['IMAGES']['F1']), ('manifest', sha(b'mixed')),
                           ('host_port', '1-7'), ('wiring', ''), ('sampler', sha(b'other')),
                           ('drain', sha(b'other')), ('label', 'F1')]:
            self.reject(**{key: value})

    def test_manifests(self):
        listing = b''.join(sha(str(i).encode()).encode() + b'  ' + str(i).encode() +
                           (b'.ko\n' if i < 1513 else b'\n') for i in range(1516))
        data = (a.BOOT + '  boot-h2-ufs1.img\n' + sha(listing) + '  h2.sha256\n' +
                ''.join(sha(bytes(i)) + '  file%d\n' % i for i in range(5))).encode()
        (self.root / 'SHA256SUMS').write_bytes(data)
        (self.root / 'h2.sha256').write_bytes(listing)
        with patch.object(a, 'MANIFEST', sha(data)):
            a.manifest(self.root)
            (self.root / 'h2.sha256').write_bytes(listing[::-1])
            with self.assertRaisesRegex(ValueError, 'mixed module'):
                a.manifest(self.root)
            (self.root / 'SHA256SUMS').write_bytes(data.replace(sha(listing).encode(), sha(listing[::-1]).encode()))
            with self.assertRaisesRegex(ValueError, 'frozen'):
                a.manifest(self.root)

    def test_cmdline(self):
        f = self.c1 / 'ram-cmdline.txt'
        cmd = f.read_text()
        for delta in ['', 'nosplash', a.IGNORE + ' ' + a.IGNORE, a.IGNORE + ' console=tty1',
                      a.IGNORE + ' androidboot.extra=1']:
            f.write_text(cmd.replace(a.IGNORE, delta))
            with self.subTest(delta=delta), self.assertRaises(ValueError):
                self.check()

    def test_frames_go_and_chain(self):
        r = self.row
        self.reject(arm=self.old['arm'])
        self.reject(challenge=self.old['challenge'])
        self.reject(prod=r['ram'])
        for line in [self.old['line'], r['arm'], frame(LINE, r['ram'], r['challenge'], 19, 20),
                     frame(LINE, r['ram'], r['challenge'], 20, 37), r['line'][:-2] + '01']:
            events = r['events'].copy()
            events[4] = f"LINE {r['ram']} {r['challenge']} {sha(bytes.fromhex(line))}"
            self.reject(events=events, line=line)
        events = r['events']
        for modified in [events[:2] + events[3:], events[:3] + events[2:], events[::-1],
                         events[:2] + [self.old['events'][2]] + events[3:]]:
            self.reject(events=modified)

    def test_backup_restore(self):
        for k in self.row['backup']:
            self.reject(backup=self.row['backup'] | {k: ''})
        for k in self.row['restore']:
            self.reject(restore=self.row['restore'] | {k: ''})

    def test_missing_text(self):
        for f in self.c1.glob('*.txt'):
            saved = f.read_text()
            f.unlink()
            with self.subTest(name=f.name), self.assertRaises(FileNotFoundError):
                self.check()
            f.write_text(saved)

    def test_recovery_coverage(self):
        for name, before, after in [('window', '190 s', '191 s'), ('window', '190 s', '35 s\nmanual'),
                                    ('window', 'rc=0', 'rc=255'), ('sample-history', 'journal-stopped', 'gap'),
                                    ('samples', 'systemd', 'unknown'), ('trace', 'invalid=0', 'invalid=1'),
                                    ('trace-arm', 'Before=', 'Before=shutdown.target'),
                                    ('reboot-request', self.row['challenge'], self.old['challenge'])]:
            path = self.c1 / (name + '.txt')
            data = path.read_text()
            path.write_text(data.replace(before, after))
            with self.subTest(name=name, after=after), self.assertRaises(ValueError):
                self.check()
            path.write_text(data)
        (self.c1 / 'manual').mkdir()
        with self.assertRaises(ValueError):
            self.check()


if __name__ == '__main__':
    unittest.main()
