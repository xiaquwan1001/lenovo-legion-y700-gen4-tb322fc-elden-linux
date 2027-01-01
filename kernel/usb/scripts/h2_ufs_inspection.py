# SPDX-License-Identifier: GPL-2.0-only
"""Read-only A4.C inspection after an interrupted arm. No transport or restore."""
import uuid
import zlib

from h2_ufs_bundle import need, sha
from h2_ufs_late_frame import ARM, FRAME, LINE, SLOT_BYTES, decode


def script(guard, production):
    """Reuse the pinned identity/sysfs probe, not the arm or restore commands."""
    start = guard.index('[ "$(uname -r)" = "$uts" ]')
    checks = guard[start:guard.index('if [ "$op" = probe ]', start)]
    return '''#!/bin/sh
set -eu
export LC_ALL=C
[ "$#" = 3 ]
serial=$1 boot=$2 token=$3 op=probe
uts=''' + production + r'''
scan() {
''' + checks + r'''[ ! -e /sys/kernel/debug/usb/a600000.usb/h2_hold ]
[ "$(grep -oE 'androidboot.slot_suffix=[^ ]+' /proc/cmdline)" = androidboot.slot_suffix=_b ]
unit=$(printf %s "$serial" | sha256sum)
current=$(sha256sum <"$p")
printf 'inspect-v2/%s %s %s %.64s %.64s\n# %s\n' "$1" "$boot" "$token" "$unit" "$current" "$geometry"
dd if=/dev/sda bs=4096 count=6 status=none
dd if=/dev/sda bs=4096 skip=$((disk / 4096 - 5)) count=5 status=none
dd if="$p" bs=512 count=1 status=none
}
scan 1
scan 2
'''


def capture(path, prod, saved):
    """Require two ordered, matching scans; never open a block device."""
    need(not path.is_symlink() and path.is_file() and path.stat().st_size < 100_000, 'inspection file')
    raw = path.read_bytes()
    half = len(raw) // 2
    # A repeated first packet (e.g. an append after a short transfer) is not
    # a second observation. The ordinal detects duplication, not fabrication.
    first, second = raw[:half], raw[half:]
    prefix = b'inspect-v2/1 '
    need(first.startswith(prefix) and second.startswith(b'inspect-v2/2 ') and
         first[len(prefix):] == second[len(prefix):], 'inconsistent scans')
    header, geometry, data = first[len(prefix):].split(b'\n', 2)
    boot, token, device, current = header.decode('ascii').split(' ')
    need((boot, token, device) == (prod, saved['challenge'], saved['device']),
         'inspection identity')
    need(sha(geometry) == saved['geometry'] and len(data) == 11 * 4096 + SLOT_BYTES and
         sha(data[:6*4096]) == saved['primary'] and sha(data[6*4096:-SLOT_BYTES]) == saved['secondary'],
         'inspection layout')
    return current, data[-SLOT_BYTES:]


def classify(slot, arm, ram, token):
    # Follow A4.0's attribution criteria, separately from the strict LINE gate.
    armed = decode(arm, ARM, ram, token)
    if slot == arm:
        return 'ARM'
    need(len(slot) == SLOT_BYTES, 'inspection slot')
    v, kind, n, boot, challenge, *_, data, crc = FRAME.unpack_from(slot)
    need(v == 1 and kind in (LINE, 3) and n <= len(data) and not any(data[n:]) and
         not any(slot[FRAME.size:]) and zlib.crc32(slot[:FRAME.size-4]) == crc and
         boot == uuid.UUID(ram).bytes and challenge == uuid.UUID(token).bytes, 'unknown frame')
    if kind == 3:
        return 'DIAGNOSTIC'
    try:
        decode(slot, LINE, ram, token, arm_end=armed.end)
    except ValueError:
        return 'NONSTRICT-LINE'
    return 'STRICT-LINE'
