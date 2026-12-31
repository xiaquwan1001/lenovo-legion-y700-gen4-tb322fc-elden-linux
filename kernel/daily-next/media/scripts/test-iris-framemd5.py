#!/usr/bin/env python3
"""Mutate the vk212 text records; never open media devices or use SSH."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import iris_framemd5 as iris

SAMPLE = iris.HERE.parent / 'reports/artifacts/iris-vk212-20270101'


class Iris(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.run_dir = shutil.copytree(SAMPLE, Path(tmp.name) / 'run')

    def reject(self, name, old, new):
        path = self.run_dir / name
        text = path.read_text()
        self.assertIn(old, text)
        path.write_text(text.replace(old, new, 1))
        with self.assertRaises(ValueError, msg=f'{name}: {old} -> {new}'):
            iris.replay(self.run_dir)
        path.write_text(text)

    def test_replay(self):
        self.assertEqual(iris.replay(SAMPLE), (SAMPLE / 'decode.tsv').read_text())

    def test_silent_iris(self):
        # Same boot after both decodes: no positive dmesg match is required.
        rows = (SAMPLE / 'readback.txt').read_text().splitlines()
        self.assertEqual(rows[0], (SAMPLE / 'info.txt').read_text().splitlines()[3])
        self.assertRegex(rows[1], r'^dmesg_lines=[1-9]\d* iris_lines=0$')
        self.assertIn('module=qcom_iris refs=0 state=Live', rows)
        self.assertIn('video17=qcom-iris-decoder', rows)

    def test_scope(self):
        with patch.dict('os.environ', {}, clear=True), patch.object(iris, 'ctl') as ctl:
            with self.assertRaisesRegex(ValueError, 'lease'):
                iris.live(self.run_dir / 'invalid')
            ctl.assert_not_called()
        self.reject('info.txt', 'Active slot: _b', 'Active slot: _a')
        self.reject('info.txt', iris.UTS, iris.UTS + '-dirty')
        self.reject('info.txt', 'firmware-name=absent', 'firmware-name=board')
        self.reject('info.txt', iris.firmware_hash(), '0' * 64)
        boot = (SAMPLE / 'info.txt').read_text().splitlines()[3][:64]
        self.reject('hevc.txt', boot, '1' * 64)
        self.reject('restore.txt', 'scratch=absent', 'scratch=present')
        self.reject('h264.txt', 'prefix=intact', 'prefix=lost')
        self.reject('hevc.txt', 'errors=0', 'errors=1')

    def test_capture(self):
        for old, new in [('Q08C', 'NV12'), ('Iris Decoder', 'Iris Encoder'),
                         ('Video Capture', 'Video Output'), ('iris_driver', 'other')]:
            self.reject('info.txt', old, new)
        info = (SAMPLE / 'info.txt').read_text()
        only_two = '\n'.join(s for s in info.splitlines() if 'Q08C' not in s and 'Q10C' not in s)
        with self.assertRaisesRegex(ValueError, 'capture'):
            iris.check_info(only_two)

    def test_decoder(self):
        for old, new in [('/dev/video17', '/dev/video170'), ('iris_driver', 'other'),
                         ('(hevc_v4l2m2m)', '(native)'), ('capture=NV12', 'capture=P010'),
                         ("from 'hevc.mp4'", "from 'another.mp4'"), ('#tb 0: 1/30', '#tb 0: 1/25'),
                         ('hw rc=0', 'hw rc=1'), ('sw rc=0', 'sw rc=124')]:
            self.reject('hevc.txt', old, new)
        for mode in ('sw', 'hw'):
            for msg in ('driver decode error', 'corrupt decoded frame', 'software fallback'):
                marker = f'--- {mode} stderr ---\n'
                self.reject('h264.txt', marker, marker + msg + '\n')

    def test_frames(self):
        text = (SAMPLE / 'h264.txt').read_text()
        rows = [line for line in text.splitlines() if line.startswith('0,')]
        self.assertEqual(len(rows), 180)
        self.reject('h264.txt', rows[89] + '\n', '')
        self.reject('h264.txt', rows[1], rows[0])
        self.reject('h264.txt', '460800', '460799')
        mismatch = text.replace(rows[0][-32:], 'a' * 32, 1)
        state = iris.check_info((SAMPLE / 'info.txt').read_text())
        with self.assertRaisesRegex(ValueError, 'A3 mismatched frames'):
            iris.check_pair(mismatch, 'h264', state, text.splitlines()[6][:64])
        self.reject('h264.txt', rows[0][-32:], rows[1][-32:])
        self.reject('h264.txt', rows[0][-32:], 'x' * 32)
        self.reject('inputs.txt', text.splitlines()[6][:64], '0' * 64)

    def test_device_dmesg_filter(self):
        path = self.run_dir / 'ring'

        def scan(msg):
            path.write_text(msg)
            return subprocess.run(['sh', iris.HERE / 'iris-probe.sh', 'check-log', path],
                                  capture_output=True, text=True).returncode

        self.assertEqual(scan('iommu: Default domain type: Translated\n'), 0)
        for msg in ('', 'unsupported content, bit depth', 'start called before receiving last_flag',
                    'session error received', 'cpu watchdog error received', "Couldn't find UBWC config",
                    'unknown property id', 'qcom-iris: firmware download failed', 'core init failed',
                    'synchronous external abort', 'failed to shutdown PAS', 'arm-smmu: context fault'):
            self.assertNotEqual(scan(msg), 0, msg)


if __name__ == '__main__':
    unittest.main()
