#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Strict verification of one 512-byte h2_blk_late frame (ARM or LINE)."""
import argparse
from pathlib import Path

from h2_ufs_late_frame import ARM, LINE, decode


def fail(msg):
    raise SystemExit('FAIL: ' + msg)


def verify(path, kind, boot, challenge, arm_frame=None):
    if kind not in ('arm', 'line') or (arm_frame is not None and kind != 'line'):
        fail('expected arm or line; --arm-frame is for line only')
    try:
        arm_end = None
        if arm_frame is not None:
            arm_end = decode(Path(arm_frame).read_bytes(), ARM, boot, challenge).end
        floor, seq, end, ns, line = decode(Path(path).read_bytes(),
                                           ARM if kind == 'arm' else LINE,
                                           boot, challenge, arm_end=arm_end)
    except (OSError, ValueError) as exc:
        fail(str(exc))
    if kind == 'arm':
        print(f'PASS ARM boot={boot} next_seq={end}')
        return
    print(f'PASS LINE boot={boot} floor={floor} seq={seq} end={end} scan_ns={ns} len={len(line)}')
    print('line=' + line.decode().rstrip('\n'))


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('--frame', type=Path, required=True)
    p.add_argument('--kind', choices=('arm', 'line'), required=True)
    p.add_argument('--boot', required=True)
    p.add_argument('--challenge', required=True)
    p.add_argument('--arm-frame', type=Path, help='also check LINE against this run’s ARM')
    a = p.parse_args()
    verify(a.frame, a.kind, a.boot, a.challenge, a.arm_frame)
