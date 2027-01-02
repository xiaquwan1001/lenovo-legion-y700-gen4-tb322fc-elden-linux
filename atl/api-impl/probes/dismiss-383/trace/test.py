#!/usr/bin/env python3
"""Regression tests using archived x86 and arm64 receipts plus synthetic controls."""
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess
import sys
import unittest


HERE = Path(__file__).resolve().parent
ART = HERE.parents[3] / 'reports/artifacts'
TRACE = ART / 'atl-dialog-dismiss-trace-20270102'
HOST = (TRACE / 'host-x86.txt').read_bytes()
ARM = (TRACE / 'arm64.txt').read_bytes()
OLD = (ART / 'atl-dialog-dismiss-device-20270102/events.txt').read_bytes()
CHECK = HERE / 'check.py'
check = runpy.run_path(str(CHECK))['check']


def synthetic(mode):
    """Vary OK only. Cancel is single and hide must still go via GTK."""
    lines = []
    for i, w in enumerate((-1, -2, 0), 1):
        case = mode if i == 1 else 'single'
        events = [f'show {w}', f'act {w} visible=true']
        if w:
            events += [f'button {w}', f'click {w} same=true', f'button-dismiss {w}',
                       'dismiss 1 parent=-1', 'returned=true']
        else:
            events += ['native-enter 0', 'on_close_request', 'dismiss 1 parent=0',
                       'native-leave 0', 'hidden']
        if case == 'direct-repeat':
            events += ['dismiss 2 parent=-1']
        events += ['native-enter 1', 'native-leave 1', 'dispatch 1', 'callback 1 same=true']
        if case == 'callback-repeat':
            events += ['callback 2 same=true']
        events += ['dispatched 1']
        if case == 'dispatch-repeat':
            events += ['dispatch 1', 'callback 2 same=true', 'dispatched 1']
        if case == 'direct-repeat':
            events += ['native-enter 2', 'native-leave 2', 'dispatch 2',
                       'callback 2 same=true', 'dispatched 2']
        events += [f'counts {int(bool(w))} {1 if case == "single" else 2} visible=false']
        if not w:
            events += ['end']
        seq = 0
        for event in events:
            if event == 'on_close_request':
                lines.append(event)
            else:
                seq += 1
                lines.append(f'T383 {i} {seq} {event}')
    calls = 4 if mode == 'direct-repeat' else 3
    lines.append(f'show=3 hide=1 dismiss_call={calls} close_request=1 fatal=0 diagnostics=0')
    return ('\n'.join(lines) + '\n').encode()


class Traces(unittest.TestCase):
    def cli(self, data, status, script=CHECK):
        result = subprocess.run([sys.executable, '-IBO' if sys.flags.optimize else '-IB',
                                 script, '/dev/stdin'], input=data, capture_output=True)
        self.assertEqual(result.returncode, status, result.stderr)
        if status == 1:
            self.assertTrue(result.stderr.startswith(b'inconclusive:'), result.stderr)
        return result.stdout

    def test_observed(self):
        self.cli(OLD, 10, HERE.parent / 'check-events.py')
        self.cli(OLD, 1)
        self.cli(HOST, 10)
        self.assertEqual(check(HOST), [('OK', 2, 2, '1->2'), ('Cancel', 2, 2, '1->2'),
                                       ('hide', 1, 1, '0->1')])

    def test_arm64_window(self):
        # A successful collection and restore are not a successful callback count.
        ledger = (TRACE / 'arm64-window.txt').read_text().splitlines()
        self.assertIn(f'arm64.txt sha256={sha256(ARM).hexdigest()} bytes={len(ARM)} lines=55', ledger)
        self.assertIn('window_rc=0', ledger)
        self.assertIn('check.py rc=10', ledger)
        self.assertEqual(ARM, HOST.replace(b'diagnostics=14', b'diagnostics=9'))
        self.cli(ARM, 10)
        self.assertEqual(check(ARM), check(HOST))

    def test_same_counts_different_paths(self):
        self.cli(synthetic('single'), 0)
        for mode in ('direct-repeat', 'dispatch-repeat', 'callback-repeat'):
            with self.subTest(mode=mode):
                data = synthetic(mode)
                self.cli(data, 10)
                self.assertEqual(check(data)[0][2:], (2, mode))

    def test_omissions_and_identity(self):
        for data, label in ((HOST, 'x86'), (ARM, 'arm64')):
            lines = data.splitlines(keepends=True)
            for i, line in enumerate(lines):
                with self.subTest(receipt=label, line=i + 1):
                    with self.assertRaises(ValueError):
                        check(b''.join(lines[:i] + lines[i+1:]))
                    if line.startswith(b'T383 '):
                        with self.assertRaises(ValueError):
                            check(data.replace(line, b'T383 9 ' + line.split(b' ', 2)[2]))
                    if b'same=true' in line:
                        with self.assertRaises(ValueError):
                            check(data.replace(line, line.replace(b'same=true', b'same=false')))

    def test_collect_after_end(self):
        # Stand in for the unrelated ATL output and its independent counters.
        log = (b'showing the Dialog\n' * 3 + b'hiding the Dialog\n' +
               b'dismissing the Dialog\n' * 5 + HOST.rsplit(b'show=', 1)[0])
        for extra in (b'', b'on_close_request', b'T383 1 20 callback 3 same=true',
                      b'prefix T383 1 20 callback', b'JNI DETECTED', b'SIGSEGV'):
            result = subprocess.run(['awk', '-f', HERE / 'collect.awk'],
                                    input=log + extra + b'\n', env={'LC_ALL': 'C'},
                                    capture_output=True, check=True)
            with self.subTest(extra=extra):
                if extra:
                    with self.assertRaises(ValueError):
                        check(result.stdout)
                else:
                    self.assertEqual(check(result.stdout), check(HOST))

    def test_inconclusive(self):
        for old, new in [(b'parent=1', b'parent=-1'), (b'parent=0', b'parent=1'),
                         (b'button -2', b'button -1'), (b'visible=false', b'visible=true'),
                         (b'callback 1 same=true', b'off-main callback 1 same=true'),
                         (b'dispatch 2', b'dispatch 1'), (b'counts 1 2', b'counts 1 1'),
                         (b'dismiss_call=5', b'dismiss_call=4'), (b'close_request=3', b'close_request=2'),
                         (b'on_close_request\nT383 1 9 dismiss 2 parent=1',
                          b'T383 1 9 dismiss 2 parent=1\non_close_request'),
                         (b'fatal=0', b'fatal=1'), (b' 13 end', b' 13 end\nT383 1 20 callback 3 same=true')]:
            with self.subTest(field=old), self.assertRaises(ValueError):
                check(HOST.replace(old, new, 1))
        self.cli(HOST[:-1], 1)
        self.cli(b'SpiRegistry\n' + HOST, 1)


if __name__ == '__main__':
    unittest.main()
