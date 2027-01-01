# SPDX-License-Identifier: GPL-2.0-only
"""B12: offline, host-local one-shot accounting. No launcher or recovery API."""
from dataclasses import asdict, dataclass
import json
import os
from pathlib import Path
import re
import stat
import time
from uuid import UUID


class Refused(Exception):
    """No permission to proceed. Never retry based on the error or file contents."""


@dataclass(frozen=True, slots=True)
class Plan:
    challenge: str
    device_sha256: str
    root_uuid: str
    slot: str
    pre_boot: str
    uts: str
    image_sha256: str
    cmdline_sha256: str
    arm: str
    expires_ns: int  # External cutoff (Unix ns), never a TTL on a spent name.


def _hex(value, width):
    if type(value) is not str or not re.fullmatch(r'[0-9a-f]{%d}' % width, value) or not int(value, 16):
        raise Refused('invalid identifier or digest')


def _uuid(value):
    try:
        if type(value) is str:
            parsed = UUID(value)
            if parsed.int and str(parsed) == value:
                return parsed.hex
    except ValueError:
        pass
    raise Refused('expected a nonzero canonical UUID')


def _validate(p):
    if type(p) is not Plan:
        raise Refused('missing plan')
    _hex(p.challenge, 32)
    for digest in (p.device_sha256, p.image_sha256, p.cmdline_sha256):
        _hex(digest, 64)
    if len({p.challenge, _uuid(p.root_uuid), _uuid(p.pre_boot)}) != 3:
        raise Refused('reused identity')
    if type(p.slot) is not str or p.slot != '_b':
        raise Refused('not the diagnostic slot')
    if type(p.uts) is not str or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._+-]{0,63}', p.uts):
        raise Refused('invalid UTS')
    if type(p.arm) is not str or p.arm not in ('control', 'observe', 'write'):
        raise Refused('invalid arm')
    if type(p.expires_ns) is not int or not 0 < p.expires_ns < 2**63:
        raise Refused('invalid cutoff')


def _check_directory(dfd, ledger_id):
    info = os.fstat(dfd)
    if info.st_uid != os.geteuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise Refused('not a private ledger directory')
    # Provisioned separately. Do not turn a missing/remounted ledger into a new one.
    fd = os.open('ledger.id', os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=dfd)
    try:
        info = os.fstat(fd)
        if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid() or
                stat.S_IMODE(info.st_mode) != 0o600 or info.st_nlink != 1 or info.st_size != 33 or
                os.read(fd, 34) != (ledger_id + '\n').encode('ascii')):
            raise Refused('wrong ledger marker')
    finally:
        os.close(fd)


def _record(dfd, name, data):
    # The name, not a successfully decoded payload, burns the challenge. No
    # replace, cleanup or read-then-write window, even when a writer dies.
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW
    fd = os.open(name, flags, 0o600, dir_fd=dfd)
    try:
        if os.write(fd, data) != len(data):
            raise Refused('short ledger write')
        os.fsync(fd)
        info = os.fstat(fd)
        if (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_size != len(data) or
                info.st_uid != os.geteuid() or stat.S_IMODE(info.st_mode) != 0o600):
            raise Refused('unexpected record metadata')
    finally:
        os.close(fd)
    os.fsync(dfd)


def consume(directory: Path, *, ledger_id: str, expected: Plan, proposed: Plan) -> bool:
    """Only a fresh True in this invocation counts. Any exception means stop.

    Supply the original approved plan and independently assembled pre-launch
    proposal, never boot results. Requires a stable, trusted, pre-provisioned
    local directory and ancestors. Cannot detect storage loss or rollback.
    """
    _hex(ledger_id, 32)
    _validate(expected)
    _validate(proposed)
    if proposed != expected:
        raise Refused('plan mismatch')
    if not isinstance(directory, Path) or not directory.is_absolute():
        raise Refused('expected absolute ledger path')
    data = json.dumps({'ledger_id': ledger_id, 'plan': asdict(expected)},
                      sort_keys=True, separators=(',', ':')).encode('ascii') + b'\n'
    start = time.time_ns()
    if not 0 < start < expected.expires_ns:
        raise Refused('outside plan deadline')
    try:
        dfd = os.open(directory, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        try:
            _check_directory(dfd, ledger_id)
            _record(dfd, expected.challenge + '.spent', data)
        finally:
            os.close(dfd)
    except OSError as exc:
        raise Refused('occupied or ledger I/O failure') from exc
    if not start <= time.time_ns() < expected.expires_ns:
        raise Refused('clock regression or expired during recording')
    return True
