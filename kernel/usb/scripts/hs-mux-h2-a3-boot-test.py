#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""C1 host-only arm and pack checks. No device, large image, or staging tree needed."""
from contextlib import redirect_stdout
from io import StringIO
import os
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch

A1 = runpy.run_path(str(Path(__file__).with_name('hs-mux-h2-a1-check.py')))
ACTUAL = A1['A2_PACK'].parent / 'nosplash1/ram-cmdline.txt'
IGNORE = 'plymouth.ignore-serial-consoles'


class Boot(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / 'input'
        self.enterContext(patch.dict(os.environ))
        os.environ.pop('H2_CMD_TOKEN', None)
        os.environ.pop('H2_PACK', None)
        # The header stub exercises the same byte-window check as a pinned v2 image.
        self.base, self.tail = ACTUAL.read_text().split(' nosplash ')
        self.header = dict(cmdline=self.base, raw=self.image(), cmdline_off=4, cmdline_len=512)

    def image(self, token=''):
        cmd = self.base + (' ' + token if token else '')
        return b'head' + cmd.encode().ljust(512, b'\0') + b'payload'

    def check(self, data, actual=None):
        with redirect_stdout(StringIO()) as out:
            A1['check_cmdline'](self.header, data, actual)
        return out.getvalue().split()[4]

    def test_three_arms(self):
        self.assertEqual(self.check(self.image()), 'original')
        self.assertEqual(self.check(self.image(IGNORE)), 'ignore-serial')
        os.environ['H2_CMD_TOKEN'] = 'nosplash'
        self.assertEqual(self.check(self.image('nosplash'), ACTUAL), 'nosplash')

    def test_request_and_bytes(self):
        with self.assertRaises(ValueError):
            self.check(self.image('nosplash'))
        os.environ['H2_CMD_TOKEN'] = 'nosplash'
        for data in (self.image(), self.image(IGNORE), self.image('nosplash nosplash'),
                     self.image('nosplash ' + IGNORE), self.image('nosplash') + b'x'):
            with self.assertRaises(ValueError):
                self.check(data)
        for token in ('', 'other', 'nosplash ' + IGNORE):
            os.environ['H2_CMD_TOKEN'] = token
            with self.assertRaises(ValueError):
                self.check(self.image(token))

    def test_effective_cmdline(self):
        for token in ('', IGNORE, 'nosplash'):
            if token:
                os.environ['H2_CMD_TOKEN'] = token
            prefix = self.base + (' ' + token if token else '') + ' ' + self.tail.rstrip()
            self.path.write_text(prefix + '\n')
            self.check(self.image(token), self.path)
            for extra in (IGNORE, 'nosplash', 'nosplash=1', 'console=tty0', 'plymouth.nolog'):
                self.path.write_text(prefix + ' ' + extra + '\n')
                with self.assertRaises(ValueError):
                    self.check(self.image(token), self.path)

    def test_pack_pairing(self):
        select = A1['c1_pack']
        base, a2 = A1['BASE_PACK'], A1['A2_PACK']
        self.assertEqual(select(), base)
        os.environ['H2_PACK'] = str(self.path)
        for trusted in (base, a2):
            self.path.write_bytes(trusted.read_bytes())
            self.assertEqual(select(), trusted)
        mixed = [next(row for row in base.read_text().splitlines() if row.endswith('  h2.sha256'))
                 if s.endswith('  h2.sha256') else s for s in a2.read_text().splitlines()]
        for bad in ('', '\n'.join(mixed) + '\n', a2.read_text() + 'extra\n'):
            self.path.write_text(bad)
            with self.assertRaises(ValueError):
                select()


if __name__ == '__main__':
    unittest.main(verbosity=2)
