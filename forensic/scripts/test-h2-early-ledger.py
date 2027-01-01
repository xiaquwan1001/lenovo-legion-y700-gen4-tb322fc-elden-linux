#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""B12: real local files and forked Python workers; no commands or VM."""
from dataclasses import asdict, replace
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import stat
import tempfile
import time
import unittest
from unittest.mock import patch
from uuid import UUID

from h2_early_ledger import Plan, Refused, consume


DATA = Path(__file__).resolve().parents[1] / 'reports/artifacts'
LEDGER = '8f8e27e1945a41569206129f95a35b17'
# Freeze host-side expected headers independently of reads. Last column is
# the complete transcript hash. Views are in original recording order.
CAPTURES = (
    ('run1', 'f6965e4b8a864459b5ecef121bed4a9e', '04efc6e1d56b491186e91def14c246aa', 'EE',
     '4184d829de2f5a2902de7382b13a297c2db9bfdf74ab1a32d673f54b94071c9f'),
    ('late', '84c93600a9b64248a63e3ca53c048a59', 'cf299aa5c27a48b98a9ab488b1193cfa', 'CC',
     '21372297a489d7616a063cf9eb7ad2801725fffb508763cdec654b29246ff6cc'),
    ('w1', '7ea1525fbb12433fa09e4f37966d2012', 'dd8f57eef963492085904f701a620c83', 'SSS',
     '64f1b835407287921ac885bc1615ed557c79af5ad79a505cb6873567bdd9134b'),
    ('w2', '15c34f1449df4d27ac65bd6b50bd2d60', '401cbcd392f04978944ea60553e2f149', 'SSS',
     'd04844d47b3f12a44da7d7ea2ac86b088fb5d760749b516a2610a880fd0f34f7'),
    ('s1', 'c7b616851156423f9bd37a0a47be3705', 'b81f961892a340768b8065955e43e50c', 'EEE',
     '78ad9a222fe269f05ccf8bf8a4d92993627dc83a207092ecade0b95d43b07e1d'),
    ('j1', 'dee96d90138e4d0cb718ccbf818c19ec', 'cd79f8c960b7442baa49eaea2daef270', 'SEE',
     '62e479f7c7b36cffe50af02eefa2f33e897baac80fed384b4cba17912762ff80'),
)


def plan(challenge=CAPTURES[0][1], root=CAPTURES[0][2]):
    return Plan(challenge=challenge, device_sha256=sha256(b'offline fixture').hexdigest(),
                root_uuid=str(UUID(root)), slot='_b', pre_boot='5469347a-bf31-4cde-bc31-49ea01519619',
                uts='7.4.0-rc7-h2-c1-ufs2+', arm='write', expires_ns=time.time_ns() + 300_000_000_000,
                image_sha256='0d62a2a8761a03c460975f0c9856c467be5e9b45734670e451359f43a6d8a547',
                cmdline_sha256=sha256(b'console=ttyAMA0,115200 loglevel=7 panic=-1 b5_guest\n').hexdigest())


def attempt(directory, expected, proposed=None, ledger_id=LEDGER):
    return consume(directory, ledger_id=ledger_id, expected=expected,
                   proposed=expected if proposed is None else proposed)


def kind(fd):
    return 'dir' if stat.S_ISDIR(os.fstat(fd).st_mode) else 'file'


def interrupt(directory, p, point):
    """Child exits without Python cleanup; no hook in the ledger implementation."""
    write, sync = os.write, os.fsync

    def interrupted_write(fd, data):
        if point == 'created':
            os._exit(42)
        if point == 'partial':
            write(fd, data[:17])
            os._exit(42)
        return write(fd, data)

    def interrupted_sync(fd):
        sync(fd)
        if point == kind(fd):
            os._exit(42)

    with patch('os.write', interrupted_write), patch('os.fsync', interrupted_sync):
        if attempt(directory, p) is True and point == 'no-receipt':
            os._exit(42)
    os._exit(43)


class LedgerTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix='b12-')
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve() / 'ledger'
        self.root.mkdir(mode=0o700)
        self.marker = self.root / 'ledger.id'
        self.marker.write_text(LEDGER + '\n', encoding='ascii')
        self.marker.chmod(0o600)
        self.p = plan()

    def record(self, p):
        return self.root / (p.challenge + '.spent')

    def check_record(self, p):
        path = self.record(p)
        self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
        self.assertEqual(json.loads(path.read_bytes()), {'ledger_id': LEDGER, 'plan': asdict(p)})

    def occupied(self, p):
        with self.assertRaises(Refused) as caught:
            attempt(self.root, p)
        self.assertIsInstance(caught.exception.__cause__, FileExistsError)

    def test_first_return_after_sync_and_close_only(self):
        events = []
        sync, close = os.fsync, os.close

        def tracked_sync(fd):
            sync(fd)
            events.append('sync-' + kind(fd))

        def tracked_close(fd):
            what = kind(fd)
            close(fd)
            events.append('close-' + what)

        with patch('os.fsync', tracked_sync), patch('os.close', tracked_close):
            self.assertIs(attempt(self.root, self.p, replace(self.p)), True)
            events.append('returned')
        self.assertEqual(events, ['close-file', 'sync-file', 'close-file', 'sync-dir', 'close-dir', 'returned'])
        self.check_record(self.p)
        self.occupied(self.p)

    def test_binding_mismatch_and_reissued_plan(self):
        p = self.p
        changes = dict(challenge='a' * 32, device_sha256='1' * 64, root_uuid=str(UUID(int=1)),
                       pre_boot=str(UUID(int=2)), slot='_a', uts=p.uts + 'x', image_sha256='2' * 64,
                       cmdline_sha256='3' * 64, arm='observe', expires_ns=p.expires_ns + 1)
        for field, value in changes.items():
            with self.subTest(field=field), self.assertRaises(Refused):
                attempt(self.root, p, replace(p, **{field: value}))
        self.assertEqual(list(self.root.iterdir()), [self.marker])
        self.assertIs(attempt(self.root, p), True)
        for field, value in changes.items():
            other = replace(p, **{field: value})
            if field == 'challenge':
                self.assertIs(attempt(self.root, other), True)
            elif field == 'slot':
                with self.assertRaises(Refused):
                    attempt(self.root, other)
            else:
                self.occupied(other)
        self.occupied(replace(p, arm='control'))
        self.check_record(p)

    def test_canonical_inputs_only(self):
        bad = dict(challenge=['0' * 32, self.p.challenge.upper(), str(UUID(self.p.challenge)), '../x', None],
                   device_sha256=['0' * 64], root_uuid=['x', str(UUID(int=0)), self.p.pre_boot],
                   pre_boot=[self.p.pre_boot.replace('-', ''), str(UUID(self.p.challenge))],
                   slot=['b', '_a'], uts=['', 'x\n', 'x' * 65], arm=[''], cmdline_sha256=['a' * 63],
                   image_sha256=['Z' * 64], expires_ns=[True, 0, 1.5, 2**63])
        for field, values in bad.items():
            for value in values:
                with self.subTest(field=field, value=value), self.assertRaises(Refused):
                    attempt(self.root, replace(self.p, **{field: value}))
        self.assertEqual(list(self.root.iterdir()), [self.marker])

    def test_missing_recreated_or_foreign_directory(self):
        self.assertIs(attempt(self.root, self.p), True)
        old = self.root.rename(self.root.with_name('old'))
        with self.assertRaises(Refused):
            attempt(self.root, self.p)
        self.assertFalse(self.root.exists())
        self.root.symlink_to(old)
        with self.assertRaises(Refused):
            attempt(self.root, self.p)
        self.root.unlink()
        self.root.mkdir(mode=0o700)
        with self.assertRaises(Refused):
            attempt(self.root, self.p)
        self.marker.write_text('a' * 32 + '\n')
        self.marker.chmod(0o600)
        with self.assertRaises(Refused):
            attempt(self.root, self.p)
        self.marker.unlink()
        self.marker.symlink_to(old / 'ledger.id')
        with self.assertRaises(Refused):
            attempt(self.root, self.p)
        old.chmod(0o755)
        with self.assertRaises(Refused):
            attempt(old, replace(self.p, challenge='c' * 32))
        self.assertFalse(self.record(self.p).exists())

    def test_old_malformed_and_truncated_never_repaired(self):
        p = self.p
        self.assertIs(attempt(self.root, p), True)
        path = self.record(p)
        original = path.read_bytes()
        os.utime(path, (1, 1))
        self.occupied(p)
        for end in range(len(original)):
            path.write_bytes(original[:end])
            self.occupied(p)
            self.assertEqual(path.read_bytes(), original[:end])
        path.write_bytes(b'bad ledger\n')
        self.occupied(p)
        path.unlink()
        path.symlink_to(self.marker)
        self.occupied(p)
        self.assertEqual(self.marker.read_text(), LEDGER + '\n')

    def test_cutoff_never_releases_a_name(self):
        p = self.p
        end = p.expires_ns
        expired = replace(p, challenge='a' * 32, expires_ns=time.time_ns() - 1)
        with self.assertRaises(Refused):
            attempt(self.root, expired)
        self.assertFalse(self.record(expired).exists())
        self.assertIs(attempt(self.root, p), True)
        with patch('time.time_ns', return_value=end):
            self.occupied(replace(p, expires_ns=end + 1))
        for n, finish in enumerate((end, end - 2), 1):
            q = replace(p, challenge=f'{n:032x}')
            with patch('time.time_ns', side_effect=[end - 1, finish]), self.assertRaises(Refused):
                attempt(self.root, q)
            self.check_record(q)
            self.occupied(replace(q, expires_ns=end + 1))

    def test_short_write_and_io_errors(self):
        write, sync, close = os.write, os.fsync, os.close
        for i, fault in enumerate(('short', 'write', 'sync-file', 'sync-dir', 'close-file', 'close-dir'), 1):
            p = replace(self.p, challenge=f'{i:032x}')
            path = self.record(p)

            def fail_write(fd, data):
                if fault == 'short':
                    return write(fd, data[:17])
                if fault == 'write':
                    raise OSError('simulated write failure')
                return write(fd, data)

            def fail_sync(fd):
                if fault == 'sync-' + kind(fd):
                    raise OSError('simulated sync failure')
                sync(fd)

            def fail_close(fd):
                target = 'close-' + kind(fd)
                close(fd)
                if fault == target and path.exists():
                    raise OSError('simulated close failure')

            with self.subTest(fault=fault), patch('os.write', fail_write), patch('os.fsync', fail_sync), \
                    patch('os.close', fail_close), self.assertRaises(Refused):
                attempt(self.root, p)
            if fault in ('write', 'short'):
                self.assertEqual(path.stat().st_size, 0 if fault == 'write' else 17)
            else:
                self.check_record(p)
            self.occupied(p)

    def test_unexpected_exception_never_returns_or_frees_name(self):
        with patch('os.fsync', side_effect=KeyboardInterrupt), self.assertRaises(KeyboardInterrupt):
            attempt(self.root, self.p)
        self.occupied(self.p)

    def test_process_exit_and_no_receipt(self):
        for n, point in enumerate(('created', 'partial', 'file', 'dir', 'no-receipt'), 1):
            p = replace(self.p, challenge=f'{n:032x}')
            pid = os.fork()
            if not pid:
                try:
                    interrupt(self.root, p, point)
                finally:
                    os._exit(44)
            with self.subTest(point=point):
                self.assertEqual(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), 42)
                if point in ('created', 'partial'):
                    self.assertEqual(self.record(p).stat().st_size, 0 if point == 'created' else 17)
                else:
                    self.check_record(p)
                self.occupied(p)

    def test_eight_process_races(self):
        sync = os.fsync
        failure = OSError('simulated concurrent directory sync failure')

        def fail_directory_sync(fd):
            if kind(fd) == 'dir':
                raise failure
            sync(fd)

        for ncase, mode in enumerate(('same', 'conflict', 'failure'), 1):
            challenge = f'{ncase:032x}'
            plans = [replace(self.p, challenge=challenge, arm='observe' if mode == 'conflict' and n % 2 else 'write')
                     for n in range(8)]
            # EOF releases all competitors only once all children have forked
            # and closed their own copies of the write end.
            rd, wr = os.pipe()
            children = []
            try:
                for p in plans:
                    pid = os.fork()
                    if not pid:
                        try:
                            os.close(wr)
                            os.read(rd, 1)
                            os.close(rd)
                            if mode == 'failure':
                                os.fsync = fail_directory_sync  # child only
                            if attempt(self.root, p) is True:
                                os._exit(0)
                        except Refused as exc:
                            if isinstance(exc.__cause__, FileExistsError):
                                os._exit(1)
                            if exc.__cause__ is failure:
                                os._exit(3)
                        finally:
                            os._exit(2)
                    children.append(pid)
            finally:
                os.close(rd)
                os.close(wr)
                codes = [os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]) for pid in children]
            creator = 3 if mode == 'failure' else 0
            self.assertEqual(sorted(codes), sorted([creator] + [1] * 7))
            self.check_record(plans[codes.index(creator)])
            self.occupied(plans[0])

    def test_archived_views_cannot_reissue(self):
        for name, challenge, fs, views, digest in CAPTURES:
            with self.subTest(name=name):
                p = plan(challenge, fs)
                self.assertIs(attempt(self.root, p), True)
                self.occupied(p)  # No transcript or receipt yet.
                topic = 'file' if name in ('run1', 'late') else 'cut'
                raw = (DATA / f'h2-c1-early-{topic}-20270101' / (name + '.txt')).read_bytes()
                self.assertEqual(sha256(raw).hexdigest(), digest)
                text = raw.decode()
                header = 'B7 expected' if topic == 'file' else 'B10 expected cut=' + name[0]
                binding = challenge + fs + p.image_sha256 + p.cmdline_sha256
                self.assertEqual(text.splitlines()[0], f'{header} challenge={challenge} fs={fs} plan={binding}')
                slots = re.findall(r'^B7 slot(\d)=([0-9a-f]{512})$', text, re.M)
                self.assertEqual([n for n, _ in slots], list('012' * len(views)))
                for i, view in enumerate(views):
                    for seq, (_, data) in enumerate(slots[i*3:i*3+3]):
                        slot = bytes.fromhex(data)
                        if seq <= 'SCE'.index(view):
                            self.assertEqual(slot[8:104].hex(), binding)
                        else:
                            self.assertEqual(slot, bytes(256))
                    self.occupied(p)
                self.check_record(p)


if __name__ == '__main__':
    unittest.main()
