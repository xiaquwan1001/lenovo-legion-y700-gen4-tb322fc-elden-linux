# SPDX-License-Identifier: GPL-2.0-only
"""Shared v1 h2_blk_late wire checks and strict evidence gate (no I/O)."""
import re
import struct
from typing import NamedTuple
import uuid
import zlib

SLOT_BYTES = 512
FRAME = struct.Struct('<BBH16s16sQQQQ88sI')
ARM, LINE = 1, 2
# h2_blk_late.c: MAX_RECORDS is inclusive, BUDGET_NS is exclusive.
PRODUCER_RECORDS, PRODUCER_NS = 256, 50_000_000
STRICT_RECORDS, STRICT_NS = 16, 5_000_000
RECORD = rb'<0>\[( *[0-9]{1,5})\.[0-9]{6}\]\[    T1\] reboot: Restarting system\n'


class Frame(NamedTuple):
    floor: int
    seq: int
    end: int
    scan_ns: int
    line: bytes


class ProducerOnly(ValueError):
    """Encodable by the module, but not admissible as strict evidence."""


def decode(slot, kind, boot, challenge, expected_line=None, *, arm_end=None):
    """Return only strict frames. Optional witnesses must come from outside slot."""
    if len(slot) != SLOT_BYTES:
        raise ValueError('frame size != 512')
    version, typ, n, b, c, floor, seq, end, ns, data, crc = FRAME.unpack_from(slot)
    if zlib.crc32(slot[:FRAME.size - 4]) != crc:
        raise ValueError('CRC mismatch')
    # The CRC covers neither its own field nor the zero-filled rest of the sector.
    if any(slot[FRAME.size:]) or n > len(data) or any(data[n:]):
        raise ValueError('length/padding mismatch')
    if kind not in (ARM, LINE) or (version, typ) != (1, kind):
        raise ValueError('version/kind mismatch')
    if (bytes(16) in (b, c) or b != uuid.UUID(boot).bytes or
            c != uuid.UUID(challenge).bytes):
        raise ValueError('boot/challenge mismatch')
    frame = Frame(floor, seq, end, ns, data[:n])
    if kind == ARM:
        if not (floor == seq == end and n == ns == 0):
            raise ValueError('ARM fields invalid')
        if expected_line is not None or (arm_end is not None and end != arm_end):
            raise ValueError('ARM changed or LINE expected')
        return frame

    count = end - floor
    if not (0 < count <= PRODUCER_RECORDS and seq == end - 1 and ns < PRODUCER_NS):
        raise ValueError('invalid producer window/sequence/budget')
    if arm_end is not None and floor < arm_end:
        raise ValueError('LINE precedes ARM')
    match = re.fullmatch(RECORD, frame.line)
    if not match or match[1] != b'%5d' % int(match[1]):
        raise ValueError('not the exact canonical C1 PID 1 emergency record')
    if expected_line is not None and frame.line != expected_line:
        raise ValueError('LINE differs from PL011 truth')
    # match() in C can encode second zero; both original strict readers excluded it.
    if count > STRICT_RECORDS or ns >= STRICT_NS or int(match[1]) == 0:
        raise ProducerOnly(f'producer-only, not strict: records={count} scan_ns={ns} '
                           f'seconds={int(match[1])}')
    return frame
