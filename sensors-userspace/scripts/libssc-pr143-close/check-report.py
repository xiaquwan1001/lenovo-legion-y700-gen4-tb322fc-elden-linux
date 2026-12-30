#!/usr/bin/env python3
"""Verify the archived PR #143 observations without touching a device or network.

The expected numbers describe this capture only, not a firmware contract.
"""
import argparse
import csv
import hashlib
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ARCHIVE = HERE.parents[1] / 'reports/artifacts/libssc-pr143-close-20261228'
PHASES = {
    'control': ['open', 'control', 'close', 'repeat'],
    'idle': ['close', 'unknown-uid'],
    'extra514': ['open', 'extra514', 'close'],
    'payload': ['open', 'payload', 'close'],
}
CASES = [f'{n}-{mode}' for n in range(1, 4) for mode in PHASES]


def check(ok, context):
    if not ok:
        raise SystemExit(f'FAIL: {context}')


def evidence(root, raw):
    dev = root / 'on-device'
    check((dev / 'pre.txt').read_bytes() == (dev / 'post.txt').read_bytes(), 'device state changed')
    check((dev / 'cleanup.txt').read_text().strip() == 'TMP_CLEAN=1', 'tmpfs cleanup')
    manifest = {line.split()[1]: line.split()[0] for line in (dev / 'traces.sha256').read_text().splitlines()}
    check(set(manifest) == {c + '.log' for c in CASES}, 'trace inventory')
    if raw:
        for name, digest in manifest.items():
            check(hashlib.sha256((dev / name).read_bytes()).hexdigest() == digest, name)
        wire = subprocess.check_output([sys.executable, HERE / 'verify-device.py', dev])
        check(wire == (dev / 'wire.tsv').read_bytes(), 'trace vs wire.tsv')
        print('Raw: 12 hashes verified; wire.tsv reproduced from traces')

    # In the first report a total sample count was mistaken for a post-error count.
    old = (root / 'device-timeline.txt').read_text().split('Disable controls:')[0]
    before, after = old.split('SSC_TEST sending 514')
    check(before.count('Message 1025 for') == 12 and 'Message 1025 for' not in after,
          'original 12 samples must all precede 514')
    check(after.split('Disabling sensor')[0].count('Message 130 for') == 2, 'original 130 sequence')

    with (dev / 'wire.tsv').open() as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    windows = (dev / 'windows.txt').read_text().split('CASE ')[1:]
    check([w.splitlines()[0] for w in windows] == CASES, 'case order or missing run')
    observed = []
    durations = []
    for case, window in zip(CASES, windows):
        mode = case.split('-', 1)[1]
        check(window.splitlines()[1] == 'EXIT 0', case)
        blocks = window.split('BEGIN ')[1:]
        check([b.split()[0] for b in blocks] == PHASES[mode], f'{case}: phases')
        for block in blocks:
            phase = block.split()[0]
            key = f'{case}/{phase}'
            start = int(block.split('us=')[1].split()[0])
            end, samples, errors = re.findall(rf'WINDOW us=(\d+) phase={phase} samples=(\d+) errors=(\d+)', block)[0]
            events = re.findall(rf'EVENT us=(\d+) phase={phase} id=130 target=1 samples=0 bytes=(\w+)', block)
            codes = [code for _, code in events]
            check(int(errors) == len(events) == block.count('EVENT '), key + ': event count/target')
            check(codes == (['0803', '0802'] if phase == 'extra514' else []), key + ': 130 payloads')
            msg = {'control': '-', 'open': '513', 'extra514': '514'}.get(phase, '10')
            responses = re.findall(rf'OBS us=(\d+) phase={phase} result=success response=0$', block, re.M)
            check(len(responses) == block.count('OBS ') == int(msg != '-'), key + ': response')
            anchor = int(responses[0]) if responses else start
            minimum = {'control': 3000000, 'extra514': 3000000, 'open': 500000}.get(phase, 1500000)
            check(start <= anchor <= int(end) - minimum, key + ': short window')
            check(all(anchor <= int(t) < int(end) for t, _ in events), key + ': event timing')
            if phase == 'open':
                check(int(samples) > 0, key + ': no baseline samples')
            elif phase != 'payload':
                check(int(samples) == (75 if phase == 'control' else 0), key + ': samples')
            if phase == 'close':
                check('RETURN ok=1 error=none' in block, key + ': close result')
                durations.append(int(re.search(r'DURATION close_us=(\d+)', block)[1]))
            observed.append((case, phase, msg, '1' if phase == 'close' else '-', samples, ','.join(codes) or '-'))
    fields = ('case', 'phase', 'msg', 'close_ok', 'samples', '130')
    check(observed == [tuple(r[k] for k in fields) for r in rows], 'windows.txt vs wire.tsv')
    check(all((r['qmi'], r['ssc']) == (('success', '0') if r['msg'] != '-' else ('-', '-'))
              for r in rows), 'wire status')
    check([r['samples'] for r in rows if r['phase'] == 'payload'] == ['0', '0', '1'], 'in-flight sample')
    check((min(durations), max(durations)) == (262, 928), 'close duration range')
    print('Device archive: 12 closes; 21 disables SUCCESS/0, no 130; 3 s samples 75/75/75 vs 0/0/0')

    probe = (root / 'device-qemu.txt').read_text().splitlines()
    mock = (root / 'mock-close.txt').read_text().splitlines()
    expected = ['absent', 'success', 'qmi-failure', 'ssc-failure', 'early-130', 'late-130']
    check([line.split(':')[0] for line in probe] == expected, 'mock cases')
    check(mock == [line for n in range(1, 4) for line in [f'run {n}', *probe]], 'mock rounds vs QEMU probe')
    check('RETURN ok=0' in probe[2] and 'Response=1 -> RETURN ok=1' in probe[3], 'mock failure distinction')
    print('Mock archive: 6 cases x 3, consistent with device-probe QEMU run')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--raw', action='store_true', help='also require all local .log files')
    parser.add_argument('archive', nargs='?', type=Path, default=ARCHIVE)
    args = parser.parse_args()
    evidence(args.archive, args.raw)
