#!/usr/bin/env python3
"""Reconstruct one B6 udevd observation from guest samples only (not a file verifier)."""

import argparse
from dataclasses import asdict, dataclass
import json
from pathlib import Path
import re
from uuid import UUID


class Reject(ValueError):
    """No usable two-read observation for this boot."""


Interval = tuple[int, int]


@dataclass(frozen=True)
class Projection:
    boot: str
    invocation: str
    pid: int
    exec_us: int
    pre: Interval | None
    event_us: int
    post: tuple[Interval, Interval]

    @property
    def kind(self) -> str:
        return 'readback' if self.pre is None else 'bracket'

    def bracket_fields(self) -> tuple:
        """Sample fields in B7 comparison order. No claim, slot or integrity data."""
        if self.pre is None:
            raise Reject('readback has no bracket')
        (a, b), (c, d) = self.post
        return (bytes.fromhex(self.invocation), self.exec_us, *self.pre, self.event_us,
                a, c, b, d, self.pid)


ZERO = '0' * 32
UNIT = 'systemd-udevd.service'
PEER = 'B5 address=unix:path=/run/systemd/private peer_pid=1 peer_uid=0 method_timeout_us=1000000'
HEADERS = ['boot', 'kernel', 'private', 'peer', 'unit']
MIXED = 'activating/running'
DISCARD = 'B6 discard event-in-sample'
TARGET = f'B5 GetUnit {UNIT} FragmentPath=/usr/lib/systemd/system/{UNIT}'
ROW = re.compile(
    rf'B6 {re.escape(UNIT)} sample_us=\[([0-9]+),([0-9]+)\] (inactive/dead|activating/start|{MIXED}|active/running) '
    r'ActiveEnterTimestampMonotonic=([0-9]+) InvocationID=([0-9a-f]{32}) end_id=([0-9a-f]{32}) '
    r'NRestarts=([0-9]+) MainPID=([0-9]+) ExecMainStartTimestampMonotonic=([0-9]+)')


def _number(s: str) -> int:
    if len(s) > 20 or str(int(s)) != s or int(s) >= 1 << 64:
        raise Reject('noncanonical or out-of-range number')
    return int(s)


def _rows(hvc: str, expected_boot: str) -> list[re.Match]:
    """Require one ordered header, scan the entire text, never search for a good suffix."""
    if not isinstance(expected_boot, str) or not re.fullmatch(
            r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', expected_boot):
        raise Reject('invalid expected boot')
    boot = UUID(expected_boot)
    if not boot.int:
        raise Reject('invalid expected boot')

    headers = []
    rows = []
    claimed = False
    lines = hvc.splitlines()
    for n, line in enumerate(lines, 1):
        if 'guest_boot_id' in line or line.startswith('B7 boot='):
            if line != 'B5 guest_boot_id=' + expected_boot or headers:
                raise Reject(f'wrong or duplicate boot at {n}')
            headers.append('boot')
        elif line.startswith('B5 kernel='):
            if not re.fullmatch(r'B5 kernel=\S+ pid1=/usr/lib/systemd/systemd euid=0', line):
                raise Reject(f'bad PID 1 at {n}')
            headers.append('kernel')
        elif 'private=' in line:
            if line != 'B6 private=socket public=absent':
                raise Reject(f'bad private socket at {n}')
            headers.append('private')
        elif line.startswith('B7 claim '):
            if claimed or headers != HEADERS[:3] or not re.fullmatch(
                    rf'B7 claim boot={boot.hex} fs=[0-9a-f]{{32}}', line):
                raise Reject(f'wrong or duplicate claim at {n}')
            claimed = True
        elif 'peer_pid' in line or 'peer_uid' in line or line.startswith('B5 address='):
            if line != PEER:
                raise Reject(f'bad peer at {n}')
            headers.append('peer')
        elif line.startswith(f'B5 GetUnit {UNIT}'):
            if line != TARGET:
                raise Reject(f'bad target at {n}')
            headers.append('unit')
        elif any(key in line for key in ('sample_us', 'InvocationID=', 'NRestarts=', 'ActiveEnterTimestampMonotonic=')):
            row = ROW.fullmatch(line)
            if not row or headers != HEADERS:
                raise Reject(f'bad sample or framing at {n}')
            # Non-atomic Gets may return the old ActiveState and new SubState.
            # Accept that combination only as a marked discard; project() must
            # independently prove the sample encloses the two later reads' event.
            if row[3] == MIXED and (n == len(lines) or lines[n] != DISCARD or lines.count(DISCARD) != 1):
                raise Reject(f'unmarked or ambiguous mixed state at {n}')
            rows.append(row)
            if len(rows) > 32:
                raise Reject('sample limit exceeded')
    if headers != HEADERS:
        raise Reject('missing, duplicated or unordered header')
    return rows


def project(hvc: str, *, expected_boot: str) -> Projection:
    """One writer's hvc (or archived B6 text); expected_boot must come from outside it."""
    rows = _rows(hvc, expected_boot)
    invocation = None
    pid = start = event = previous_end = last_idle = 0
    pre, post = [], []
    assignment = crossing = False
    for row in rows:
        begin, end, t, restarts, main, launched = map(_number, row.group(1, 2, 4, 7, 8, 9))
        state, a, b = row.group(3, 5, 6)
        if not previous_end < begin <= end or len(post) == 2:
            raise Reject('sample replay, overlap or order')
        previous_end = end
        if restarts:
            raise Reject('nonzero NRestarts')
        if a == b == ZERO:
            if invocation or state != 'inactive/dead' or any((main, launched, t)):
                raise Reject('invalid idle sample')
            last_idle = begin
            continue

        # Multiple property Gets are not atomic. Only the first empty -> ID may
        # straddle allocation. Bind its tail (and any known fields), never count it.
        assigning = a == ZERO and b != ZERO and not invocation
        if not assigning and (a != b or a == ZERO or (invocation and a != invocation)):
            raise Reject('invocation changed')
        invocation = b
        if (main and not 1 < main < 1 << 32) or (launched and not last_idle <= launched <= end):
            raise Reject('invalid PID or exec time')
        if (pid and pid != main) or (start and start != launched):
            raise Reject('PID or exec changed')
        pid, start = main, launched
        if assigning:
            if t or state in (MIXED, 'active/running'):
                raise Reject('inconsistent first ID')
            assignment = True
            continue
        if not pid or not start or state == 'inactive/dead':
            raise Reject('missing process identity')
        if not t:
            if event or state != 'activating/start':
                raise Reject('invalid pre state or event regression')
            pre.append((begin, end))
            continue
        if not start <= t <= end or (event and event != t):
            raise Reject('invalid or changed event')
        event = t
        if begin <= event:
            crossing = True
            continue
        if state != 'active/running':
            raise Reject('invalid post state')
        post.append((begin, end))

    # Even a zero event property can have been read before activation in a
    # request that ended after it. Do not use that interval as the pre bound.
    if event and pre and pre[-1][1] >= event:
        if pre[-1][0] > event:
            raise Reject('activation predates activating sample')
        pre.pop()
        crossing = True
    omitted = 'samples omitted]' in hvc
    if omitted or len(post) != 2:
        raise Reject(f'rows={len(rows)} omitted={int(omitted)} first_id={int(assignment)} '
                     f'crossing={int(crossing)} post={len(post)}')
    return Projection(expected_boot, invocation, pid, start, pre[-1] if pre else None,
                      event, (post[0], post[1]))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--expected-boot', required=True)
    parser.add_argument('log', type=Path)
    args = parser.parse_args()
    try:
        result = project(args.log.read_text(encoding='utf-8'), expected_boot=args.expected_boot)
    except Reject as exc:
        print(json.dumps({'kind': 'reject', 'reason': str(exc)}))
        return 1
    print(json.dumps({'kind': result.kind, **asdict(result)}))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
