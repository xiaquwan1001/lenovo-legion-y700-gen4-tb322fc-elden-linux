"""Cross-check the device probe's windows against the unfiltered libqmi trace.

Run: python3 verify-device.py <trace-dir> > wire.tsv
Checks trace consistency, not whether firmware must behave like a previous run.
"""
from pathlib import Path
import re
import sys


def require(condition, what):
    if not condition:
        raise ValueError(what)


def tlv(block, label):
    match = re.search(r'type += "' + label + r'" .*?value += ([0-9A-F:]+)', block, re.S)
    return bytes.fromhex(match[1].replace(':', '')) if match else None


def check(path):
    log = path.read_text()
    require(log.count('RETURN ok=') == 1, path)
    sections = re.split(r'^BEGIN ', log, flags=re.M)[1:]
    for section in sections:
        phase = section.split()[0]
        key = f'{path.stem}/{phase}'
        detail = re.search(r'^WINDOW us=(\d+) phase=(\S+) samples=(\d+) errors=(\d+)', section, re.M)
        require(detail and detail[2] == phase, key)
        samples, errors = int(detail[3]), int(detail[4])
        require(section.count('Message 1025 for sensor') == samples, key)
        events = re.findall(r'^EVENT .* id=130 target=\d samples=\d+ bytes=(\S+)', section, re.M)
        require(section.count('Message 130 for sensor') == errors == len(events), key)
        blocks = re.split(r'<<<<<< QMI:\n', section)[1:]
        controls = [b for b in blocks if '"Control" (0x0020)' in b]
        tx = req_id = qmi = response = '-'
        if phase != 'control':
            require(len(controls) == 2, key)
            request, reply = controls
            require('"none"' in request and '"response"' in reply, key)
            tx = re.search(r'transaction = (\d+)', request)[1]
            require(re.search(r'transaction = (\d+)', reply)[1] == tx, key)
            data = tlv(request, 'Data')
            # Two-byte length, SUID submessage (20 bytes), fixed32 field 2.
            require(data and data[2:4] == b'\x0a\x12' and data[22] == 0x15, key)
            req_id = int.from_bytes(data[23:27], 'little')
            require(req_id == {'open': 513, 'extra514': 514}.get(phase, 10), key)
            result = tlv(reply, 'Result')
            require(result is not None and len(result) == 4, key)
            qmi = 'success' if result[:2] == bytes(2) else 'failure'
            value = tlv(reply, 'Response')
            response = 'absent' if value is None else str(int.from_bytes(value, 'little'))
            require(f'phase={phase} result={qmi} response={response}\n' in section, key)
        else:
            require(not controls, key)
        api = re.search(r'^RETURN ok=(\d+)', section, re.M)
        print(path.stem, phase, tx, req_id, qmi, response, api[1] if api else '-',
              samples, ','.join(events) or '-', sep='\t')


directory = Path(sys.argv[1])
print('case', 'phase', 'tx', 'msg', 'qmi', 'ssc', 'close_ok', 'samples', '130', sep='\t')
for i in range(1, 4):
    for mode in ('control', 'idle', 'extra514', 'payload'):
        check(directory / f'{i}-{mode}.log')
