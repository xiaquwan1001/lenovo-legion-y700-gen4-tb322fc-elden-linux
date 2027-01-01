#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Cross-check B8's full-stream projection against both B7 guest readbacks."""
from pathlib import Path
import re
import struct
import unittest
from uuid import UUID

import h2_early_file as b7
from h2_early_samples import Reject, project


DATA = Path(__file__).resolve().parents[1] / 'reports/artifacts/h2-c1-early-file-20270101'
# Pinned expectations for this regression corpus, not a live freshness ledger.
WRITERS = {
    'run1': '1fb6e3d2-763c-48ee-802a-6f8488d8ba9b',
    'run2': '09a1cb2e-8dbf-4c4f-b20a-e03d466d71d2',
    'late': 'ac4f67f2-b7ef-4acc-bb26-30c21d2b116b',
}


def capture(name):
    phases = (DATA / (name + '.txt')).read_text().split('B7 phase=')[1:]
    return phases[1], (b7.slots(phases[2]), b7.slots(phases[4]))


class CrossTest(unittest.TestCase):
    def test_project_against_both_readers(self):
        for name, boot in WRITERS.items():
            with self.subTest(name=name):
                writer, reads = capture(name)
                obs = project(writer, expected_boot=boot)
                self.assertEqual(reads[0], reads[1])
                for raw in reads:
                    # B7v1 claim boot, then event boot and the 84-byte sample payload.
                    claim, event = raw[256:512], raw[512:]
                    self.assertEqual(claim[104:120], UUID(boot).bytes)
                    if name == 'late':
                        self.assertEqual(obs.kind, 'readback')
                        self.assertEqual(event, bytes(256))
                        continue
                    self.assertEqual(event[104:120], UUID(boot).bytes)
                    self.assertEqual(struct.unpack_from('<16s8QI', event, 152), obs.bracket_fields())

    def test_mixed_get_is_neither_bound(self):
        writer, _ = capture('run1')
        boot = WRITERS['run1']
        marker = 'B6 discard event-in-sample'
        row = writer.split(marker)[0].splitlines()[-1]
        self.assertIn(' activating/running ', row)
        obs = project(writer, expected_boot=boot)
        self.assertEqual((obs.pre[1], obs.event_us, obs.post[0][0]), (10761892, 11021792, 11287082))
        # Keep the original success lines. The mixed row is allowed only as a
        # discarded read enclosing this event, with its own two later reads.
        malformed = [writer.replace(marker, ''), writer.replace(marker, marker + '\n' + marker),
                     writer.replace(marker, 'other line\n' + marker)]
        for src, dst in (('11012559', '11021793'), ('11035718', '11021791'),
                         ('=11021792', '=11021793'), ('=11021792', '=0'),
                         ('MainPID=130', 'MainPID=131'), ('=9962530', '=9962531'),
                         ('end_id=' + obs.invocation, 'end_id=' + '1' * 32)):
            self.assertIn(src, row)
            malformed.append(writer.replace(row, row.replace(src, dst)))
        malformed.append(re.sub(r'^B6 .* active/running .*\n', '', writer, count=1, flags=re.M))
        for i, bad in enumerate(malformed):
            with self.subTest(case=i), self.assertRaises(Reject):
                project(bad, expected_boot=boot)

    def test_no_bracket_without_pre(self):
        writer, _ = capture('run1')
        no_pre = re.sub(r'^B6 .* activating/start .*\n', '', writer, flags=re.M)
        self.assertEqual(project(no_pre, expected_boot=WRITERS['run1']).kind, 'readback')


if __name__ == '__main__':
    unittest.main()
