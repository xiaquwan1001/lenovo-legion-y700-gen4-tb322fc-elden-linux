#!/usr/bin/env python3
"""No device needed: check task boundaries, error attribution and bad captures."""
import contextlib
import gzip
import io
import runpy
import tempfile
import unittest
from pathlib import Path

analyze = runpy.run_path(str(Path(__file__).resolve().parents[1] / 'dpu-boot-flush.py'))['analyze']


def trigger(index=2, bits='4208c0'):
    return (f'dpu_enc_trigger_flush: id=35, intf_mode=INTF_MODE_VIDEO, intf_idx={index}, wb_idx=-1, '
            f'pending_kickoff_cnt=1 ctl_idx=1 extra_flush_bits=0x0 pending_flush_ret=0x{bits}')


def fixture(path, triggers, dsc=(1, 2), lost=0, bad_pid=False, result=0):
    events = ['tracing_mark_write: start', 'msm_atomic_commit_tail_start: async=0 crtc_mask=1',
              'msm_atomic_wait_flush_start: crtc_mask=1', 'dpu_kms_wait_for_commit_done: id=106',
              'vid_wait: (wait) ret=0', 'msm_atomic_wait_flush_finish: crtc_mask=1',
              'msm_atomic_flush_commit: crtc_mask=1', *[f'dsc_set: (ctl) idx={i}' for i in dsc], *triggers,
              'msm_atomic_wait_flush_start: crtc_mask=1', 'dpu_kms_wait_for_commit_done: id=106',
              'dpu_crtc_vblank_cb: id=106', f'vid_wait: (wait) ret={result}',
              'msm_atomic_wait_flush_finish: crtc_mask=1', 'msm_atomic_commit_tail_finish: async=0 crtc_mask=1',
              'tracing_mark_write: finish']
    with gzip.open(path, 'wt') as out:
        print('# arm=boot boot=test uts=example', f'# lost={lost}', '# hits vid_wait 2 0',
              f'# hits dsc_set {len(dsc)} 0', f'# entries-in-buffer/entries-written: {len(events)}/{len(events)}',
              sep='\n', file=out)
        for n, event in enumerate(events):
            pid = 5 if bad_pid and event.startswith('dpu_enc_trigger') else 4
            print(f'worker-{pid} [001] d..1. 10.{n:06}: {event}', file=out)
        print('# cleanup=0 final=On/0', file=out)


class TestFlush(unittest.TestCase):
    def run_arm(self, *args, **kw):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'trace.gz'
            fixture(p, *args, **kw)
            return analyze(p, 'example', 'test')

    def test_counts(self):
        row = self.run_arm([trigger()])
        self.assertEqual((row['single'], row['double'], row['dsc_sets'], row['no_bit22']), (1, 0, 2, 0))
        self.assertEqual(self.run_arm([trigger(), trigger(3)])['double'], 1)
        self.assertEqual(self.run_arm([trigger(bits='208c0')])['no_bit22'], 1)

    def test_no_cross_task_or_wrong_dsc_pairing(self):
        with self.assertRaisesRegex(ValueError, 'not a single video encoder'):
            self.run_arm([trigger()], bad_pid=True)
        self.assertEqual(self.run_arm([trigger()], dsc=(2, 1))['other'], 1)
        self.assertEqual(self.run_arm([trigger(), trigger(3, '804208c0')])['other'], 1)

    def test_timeout(self):
        stream = io.StringIO()
        with contextlib.redirect_stderr(stream):
            row = self.run_arm([trigger()], result=-110)
        self.assertEqual((row['errors'], row['wait_pre'], row['wait_post']), (1, 1, 1))
        self.assertIn('post same_commit_flush=', stream.getvalue())
        self.assertIn('ret=-110 vsync=1', stream.getvalue())

    def test_lost(self):
        with self.assertRaisesRegex(ValueError, 'loss'):
            self.run_arm([trigger()], lost=1)


if __name__ == '__main__':
    unittest.main()
