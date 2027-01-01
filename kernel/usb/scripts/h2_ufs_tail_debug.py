#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline v1 reason-9 decoder. Never accepts a LINE or prints private text."""
import argparse
from dataclasses import dataclass, field
from pathlib import Path
import re
import struct
import zlib

from h2_ufs_late_frame import ARM, FRAME, PRODUCER_RECORDS, RECORD, SLOT_BYTES, decode

TAIL = struct.Struct('<BBH32s')
HIT_LEN = 52
STATUS = {1: 'observed', 2: 'timeout', 3: 'measure', 4: 'read', 5: 'gap'}
MATCH, TRUNCATED = 0x10, 0x20


@dataclass(frozen=True)
class Diagnostic:
    floor: int
    end: int
    offset: int
    status: str
    next_length: int | None = None
    next_match: bool | None = None
    truncated: bool | None = None
    prefix: bytes = field(default=b'', repr=False)


def _hit(text):
    # Like the producer, allow a canonical zero-second timestamp here only.
    m = re.fullmatch(RECORD, text)
    return bool(m and m[1] == b'%5d' % int(m[1]))


def decode_tail(slot, arm, boot, challenge):
    """Require external identities and matching ARM. Return diagnostic data only."""
    armed = decode(arm, ARM, boot, challenge)
    if len(slot) != SLOT_BYTES or any(slot[FRAME.size:]):
        raise ValueError('sector size/padding')
    v, kind, n, b, c, floor, reason, end, need, data, crc = FRAME.unpack_from(slot)
    if crc != zlib.crc32(slot[:FRAME.size - 4]):
        raise ValueError('CRC mismatch')
    if (b, c) != FRAME.unpack_from(arm)[3:5]:
        raise ValueError('diagnostic identity differs from ARM')
    if (v, kind, reason, n, need) != (1, 3, 9, HIT_LEN + TAIL.size, HIT_LEN):
        raise ValueError('not a v1 tail diagnostic')
    hit = data[:HIT_LEN]
    if not _hit(hit):
        raise ValueError('not an exact producer hit')
    offset, flags, length, prefix = TAIL.unpack_from(data, HIT_LEN)
    if (floor < armed.end or not 2 <= end - floor <= PRODUCER_RECORDS
            or offset + 1 >= end - floor):
        raise ValueError('impossible non-final hit position')
    code = flags & 0x0f
    if code not in STATUS or flags & 0xc0:
        raise ValueError('unknown tail status or flags')
    if code != 1:
        if flags != code or length or any(prefix):
            raise ValueError('failed observation retains successor fields')
        return Diagnostic(floor, end, offset, STATUS[code])

    matched, truncated = bool(flags & MATCH), bool(flags & TRUNCATED)
    if (not 0 < length < 2048 or truncated != (length > len(prefix))
            or any(prefix[length:])):
        raise ValueError('inconsistent successor size/truncation/padding')
    # Only check compatibility with a hit. The suffix beyond 32 is fixed in
    # the grammar, not in the observation. Equal prefixes do NOT imply a hit.
    if matched and (length != HIT_LEN or not _hit(prefix + hit[len(prefix):])):
        raise ValueError('impossible full-match flag')
    return Diagnostic(floor, end, offset, STATUS[code], length, matched,
                      truncated, prefix[:length])


def _sector(path):
    if not path.is_file() or path.stat().st_size != SLOT_BYTES:
        raise ValueError('expected a regular 512-byte file')
    return path.read_bytes()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--frame', type=Path, required=True)
    p.add_argument('--arm-frame', type=Path, required=True)
    p.add_argument('--boot', required=True)
    p.add_argument('--challenge', required=True)
    a = p.parse_args()
    try:
        d = decode_tail(_sector(a.frame), _sector(a.arm_frame), a.boot, a.challenge)
    except OSError:
        raise SystemExit('REJECT: cannot read offline sector')
    except ValueError as exc:
        raise SystemExit('REJECT: ' + str(exc))
    print(f'DIAGNOSTIC ONLY reason=9 floor={d.floor} end={d.end} offset={d.offset} '
          f'hit_seq={d.floor + d.offset} status={d.status} next_length={d.next_length} '
          f'next_match={d.next_match} truncated={d.truncated}')
    return 3  # Never a successful evidence check, even when well formed.


if __name__ == '__main__':
    raise SystemExit(main())
