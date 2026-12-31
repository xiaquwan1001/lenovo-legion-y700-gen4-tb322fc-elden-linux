#!/usr/bin/env python3
"""Build a private, serial-bound input for elden-bt-provision.sh; never print it."""
import argparse
import hashlib
import os
from pathlib import Path
import re


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def extract(dump, serial):
    def prop(name):
        values = re.findall(r'^\[' + re.escape(name) + r'\]: \[([^\]\n]+)\]$', dump, re.M)
        require(len(values) == 1, 'missing or duplicate ' + name)
        return values[0]

    require(re.fullmatch('[A-Za-z0-9_-]+', serial) and prop('ro.boot.serialno') == serial
            and prop('ro.serialno') == serial, 'different target')
    require(prop('ro.product.device') == 'TB322FC' and prop('ro.boot.flash.locked') == '1'
            and prop('ro.boot.vbmeta.device_state') == 'locked'
            and prop('ro.boot.verifiedbootstate') == 'green', 'not a locked elden dump')
    addr = prop('ro.odm.lenovo.btaddr').upper()
    require(re.fullmatch(r'(?:[0-9A-F]{2}:){5}[0-9A-F]{2}', addr) and not int(addr[:2], 16) & 3
            and len(set(addr.split(':'))) > 2 and addr != prop('ro.odm.lenovo.wifiaddr').upper(),
            'invalid manufacturer address')
    return serial + '\n' + addr + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('private_output', type=Path)
    args = parser.parse_args()
    try:
        serial = os.environ.get('DEV_LEASE_SERIAL', '')
        require(re.fullmatch('[A-Za-z0-9_-]+', serial), 'need a leased target')
        backup = Path(__file__).resolve().parents[3] / 'device/backup'
        matches = list(backup.glob(serial + '-*/pre-unlock/getprop-locked.txt'))
        require(len(matches) == 1, 'need one same-device pre-unlock dump')
        path = matches[0]
        data = path.read_bytes()
        sums = (path.parent / 'SHA256SUMS').read_text().splitlines()
        hashes = [row.split()[0] for row in sums if row.endswith('/pre-unlock/' + path.name)]
        require(hashes == [hashlib.sha256(data).hexdigest()], 'changed input')
        content = extract(data.decode(), serial)
        fd = os.open(args.private_output, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, 'w') as out:
            out.write(content)
    except (OSError, UnicodeError):
        parser.error('cannot read evidence or create new private file')
    except ValueError as exc:
        parser.error(str(exc))


if __name__ == '__main__':
    main()
