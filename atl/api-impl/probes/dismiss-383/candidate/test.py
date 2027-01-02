#!/usr/bin/env python3
"""Rejections are regression evidence, not a successful candidate run."""
from hashlib import sha256
from pathlib import Path
import runpy
import unittest


HERE = Path(__file__).resolve().parent
ART = HERE.parents[3] / 'reports/artifacts/atl-dialog-dismiss-candidate-20270102'
A, B = [(ART / name).read_bytes() for name in ('A.txt', 'B.txt')]
gate = runpy.run_path(str(HERE / 'check.py'))
check = gate['check']
# Synthetic contract, never a runtime receipt.
CONTROL = gate['EXPECTED'] + b'show=4 hide=1 dismiss_call=7 close_request=4 fatal=0 diagnostics=0\n'


class Candidate(unittest.TestCase):
    def test_baseline(self):
        self.assertEqual(sha256(A).hexdigest(), '00a40fdc9f292fc718a0806c85dfbaa31d28fc91c6ffd40898b1d6ddfefcddb2')
        with self.assertRaisesRegex(ValueError, 'line 7:'):
            check(A)
        events = A.splitlines()
        self.assertEqual([s.split(b' counts ')[1] for s in events if b' counts ' in s], [
            b'1 2 visible=false', b'1 150 visible=true', b'1 2 visible=false', b'0 1 visible=false'])
        self.assertEqual([sum(s.startswith(b'T383 ' + i + b' ') and b' callback ' in s
                              for s in events) for i in (b'1', b'2', b'3')], [647, 2, 1])
        self.assertEqual(A.partition(b'T383 3 6 end\n')[2].count(b' callback '), 105)
        self.assertTrue(A.endswith(b'close_request=647 fatal=1 diagnostics=15\n'))

    def test_candidate(self):
        self.assertEqual(sha256(B).hexdigest(), 'f5e18ce673c5aeb219fed14e84bfd3c8a88499aca3b8157f5fcae7732a178487')
        with self.assertRaisesRegex(ValueError, 'line 13:'):
            check(B)
        # Check the rest too: Cancel and hide follow the first failed expectation.
        actual = B.splitlines()[:-1]
        expected = gate['EXPECTED'].splitlines()
        self.assertEqual(len(actual), len(expected))
        self.assertEqual([s for s, want in zip(actual, expected) if s != want],
                         [b'T383 1 11 counts 1 2 visible=true'])
        self.assertEqual(B.splitlines()[-1],
                         b'show=4 hide=1 dismiss_call=7 close_request=4 fatal=0 diagnostics=14')

    def test_omitted_duplicate_or_wrong_instance(self):
        check(CONTROL)
        lines = CONTROL.splitlines(keepends=True)
        for i, line in enumerate(lines):
            variants = [b'', line + line]
            if line.startswith(b'T383 '):
                variants.append(b'T383 9 ' + line.split(b' ', 2)[2])
            if b'same=true' in line:
                variants.append(line.replace(b'same=true', b'same=false'))
            for bad in variants:
                with self.subTest(line=i+1, value=bad), self.assertRaises(ValueError):
                    check(b''.join(lines[:i] + [bad] + lines[i+1:]))

    def test_order_visibility_and_tail(self):
        for before, after in [(b'visible=true', b'visible=false'), (b'visible=false', b'visible=true'),
                              (b'counts 1 2', b'counts 1 1'), (b'fatal=0', b'fatal=1'),
                              (b' end\n', b' end\nT383 1 12 callback 3 same=true\n'),
                              (b'on_close_request\nT383 3 3 hide-return',
                               b'T383 3 3 hide-return\non_close_request')]:
            with self.subTest(field=before), self.assertRaises(ValueError):
                check(CONTROL.replace(before, after, 1))
        with self.assertRaises(ValueError):
            check(CONTROL[:-1])


if __name__ == '__main__':
    unittest.main()
