"""Offline OL-CPR histories: real vk216 H04 functions, synthetic CAP entries."""

import csv
import errno
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BASE = runpy.run_path(str(HERE / 'check-wcn7861.py'))


def header():
    with (BASE['B01'] / 'series.tsv').open() as stream:
        series = {r['order']: r for r in csv.DictReader(stream, delimiter='\t')}

    def patch(n, digest):
        row = series[n]
        assert row['sha256'] == digest
        data = BASE['verified'](BASE['ROOT'] / row['path'], digest)
        print(f"#{n} {row['card']} sha256={digest}")
        return BASE['added'](data)

    src = patch('8', '279d52307c0e34086ddb8c2a2c0a2fc7977ad17978f61967a4af252fc463dbeb')
    board = patch('24', 'f3bfecb2a30e212716192463ce798e0d7d7025e2bebcd5b56291328cb4df101a')
    # The original fixture also emits a BT guard; keep its input pinned, do not run it.
    v6 = BASE['verified'](BASE['V6'], 'de060aa31c110df0abf2176216334a4f14d843e20cb9b14b4b1c3af350de792a')
    yield from BASE['header'](src, board, v6)
    yield '#define U32_MAX UINT32_MAX'
    limit, = (line for line in src.splitlines() if line.startswith('#define PWRSEQ_QCOM_WCN_PMU_MAX_PARAMS'))
    yield limit
    start = 'static int pwrseq_qcom_wcn_validate_maps('
    assert src.count(start) == 1
    pos = src.index(start)
    yield src[pos:src.index('\n}', pos) + 2]


# Independent oracle, not read from the generated C tables. Slots are 1-based.
RAILS = [('s5f', 'rf'), ('s4d', 'bb'), ('s3g', 'rf'), ('s7i', 'rf')]
# name, raw wake/sleep, first slot, expected upval/dwnval. Deliberately shuffled.
CASES = [
    ('VDDA_PCIE_0P9', 1321, 1253, 7, 1338, 1250),
    ('VDDA_RFA_1P9', 1901, 1821, 5, 1918, 1818),
    ('VDDD_WLMX_0P9', 901, 881, 3, 918, 878),
    ('VDDD_WLCX_0P9', 867, 821, 1, 882, 818),
    ('VDDA_RFA_1P3', 1301, 1281, 7, 1318, 1278),
    ('VDDD_AON_0P9', 861, 833, 1, 878, 830),
    ('VDDD_BTCX_0P9', 853, 805, 1, 870, 802),
    ('VDDA_PCIE_1P2', 1297, 1261, 7, 1314, 1258),
    ('VDDD_BTCMX_0P9', 855, 817, 1, 870, 814),
    ('VDDA_RFA_0P9', 851, 801, 1, 866, 798),
]
FULL = [(name, 1, w, 1, s) for name, w, s, *_ in CASES]
ALL = [882, 830, 918, 878, 1918, 1818, 1338, 1278]
VOTES = list(enumerate(ALL, 1))
REDUCED = [('VDDD_WLCX_0P9', 0, 867, 1, 821), ('VDDA_RFA_1P3', 1, 1301, 0, 1281)]
FEW = [(2, 818), (7, 1318)]


def message(slot, value):
    rail, ss = RAILS[(slot - 1) // 2]
    field = 'upval' if slot % 2 else 'dwnval'
    return f'{{class: wlan_pdc, ss: {ss}, res: {rail}.v, {field}: {value}}}'


def request(entries, fail=0, pins=10):
    return f'{pins} {len(entries)} {fail}\n' + ''.join(
        ' '.join(map(str, entry)) + '\n' for entry in entries)


def run(data):
    out = subprocess.check_output(['./probe'], input=data, text=True, cwd=TMP)
    lines = iter(out.splitlines())
    valid, dangling = map(int, next(lines).split())
    assert (valid, dangling) == (0, -errno.EINVAL), (valid, dangling)
    return lines


def check(lines, label, expected, rc=0, warnings=0, *, verbose=True):
    result, warns, calls = map(int, next(lines).split())
    actual = [next(lines) for _ in range(calls)]
    want = [message(*vote) for vote in expected]
    assert (result, warns, actual) == (rc, warnings, want), (label, result, warns, actual, want)
    if verbose:
        print(f'{label} rc={result} warn={warns} calls={calls}',
              ','.join(f'{k}:{v}' for k, v in expected) or '-')
    return actual


def controls():
    def case(label, entries, expected, rc=0, warnings=0, pins=10):
        lines = run(request(entries, pins=pins))
        check(lines, label, expected, rc, warnings)
        assert not list(lines)

    for entry, (name, _, _, k, up, down) in zip(FULL, CASES):
        case(name, [entry], [(k, up), (k + 1, down)])
    case('full', FULL, VOTES)
    case('reversed', FULL[::-1], VOTES)
    for k in (1, 3, 5, 7):
        entries = [p for p, c in zip(FULL, CASES) if c[3] != k]
        case('omit-' + RAILS[k // 2][0], entries, VOTES[:k - 1] + VOTES[k + 1:])
    # No PCIE_0P9 request vs no PCIE_0P9 mapping (last key in H08).
    lower = VOTES[:6] + [(7, 1318), (8, 1278)]
    case('omit-alias', FULL[1:], lower)
    case('unmapped-alias', FULL, lower, warnings=1, pins=9)
    case('unmapped-alias-only', FULL[:1], [], -errno.ENODATA, 1, pins=9)
    dup = [('VDDD_AON_0P9', 1, 867, 1, 821), ('VDDD_AON_0P9', 1, 861, 1, 833)]
    case('duplicate', dup, VOTES[:2])
    case('duplicate-reversed', dup[::-1], VOTES[:2])
    case('split-shared', [('VDDD_AON_0P9', 0, 999, 1, 833),
                          ('VDDD_WLCX_0P9', 2, 867, 0, 999)], VOTES[:2])
    case('no-valid', [('UNKNOWN', 0, 0, 0, 0)], [])
    case('empty-name-late', FULL + [('-', 0, 0, 0, 0)], [], -errno.EINVAL)
    case('invalid-sleep-late', FULL + [('VDDD_AON_0P9', 0, 0, 1, 12)], [], -errno.ERANGE)


def subsets():
    # Exhaust only presence/absence at these fixed inputs, not the voltage space.
    masks = range(1, 1 << len(FULL))
    groups = [[i for i in range(len(FULL)) if mask & (1 << i)] for mask in masks]
    lines = run(''.join(request([FULL[i] for i in group]) for group in groups))
    complete = identical = attempts = 0
    baseline = [message(*vote) for vote in VOTES]
    for mask, group in zip(masks, groups):
        expected = {}
        for i in group:
            _, _, _, k, up, down = CASES[i]
            expected[k] = max(expected.get(k, 0), up)
            expected[k + 1] = max(expected.get(k + 1, 0), down)
        actual = check(lines, f'mask={mask}', sorted(expected.items()), verbose=False)
        attempts += len(actual)
        complete += len(actual) == 8
        identical += actual == baseline
    assert not list(lines)
    assert (len(groups), complete, identical) == (1023, 217, 16)
    print(f'subsets={len(groups)} rc=0 warn=0 calls={attempts} eight={complete} identical={identical}')


def histories():
    # Illustrative ledger only: overwrite on zero, ignore the injected error.
    decode = {message(k, v): (k, v) for k, v in VOTES + FEW}
    for fail in range(1, 9):
        for label, entries, votes in [('same', FULL, VOTES), ('less', REDUCED, FEW)]:
            lines = run(request(FULL, fail) + request(entries))
            first = check(lines, f'fail={fail}/{label}', VOTES[:fail], -errno.EIO)
            ledger = dict.fromkeys(range(1, 9), '-')
            ledger.update(decode[msg] for msg in first[:-1])
            prefix = ALL[:fail - 1] + ['-'] * (9 - fail)
            assert list(ledger.values()) == prefix
            retry = check(lines, '  retry', votes)
            assert not list(lines)
            touched = {decode[msg][0] for msg in retry}
            untouched = sorted(ledger.keys() - touched)
            assert untouched == ([] if label == 'same' else [1, 3, 4, 5, 6, 8])
            ledger.update(decode[msg] for msg in retry)
            after = ALL if label == 'same' else [prefix[0], 818, *prefix[2:6], 1318, prefix[7]]
            assert list(ledger.values()) == after
            print('  untouched=' + (','.join(map(str, untouched)) or '-'),
                  'model=' + ','.join(map(str, prefix)), '->', ','.join(map(str, ledger.values())))


if __name__ == '__main__':
    if not __debug__:
        raise RuntimeError('run without -O')
    with tempfile.TemporaryDirectory(prefix='wcn7861-reentry-') as TMP:
        (Path(TMP) / 'h04.h').write_text('\n'.join(header()) + '\n')
        subprocess.run(['cc', '-std=c11', '-Wall', '-Werror', '-I', TMP,
                        str(HERE / 'wcn7861-reentry.c'), '-o', 'probe'],
                       cwd=TMP, env={**os.environ, 'TMPDIR': TMP}, check=True)
        print('slots 1..8 (upval,dwnval): ' + ' '.join(f'{r}/{ss}' for r, ss in RAILS))
        controls()
        print('validate_maps: H08=0 dangling-s7i=-EINVAL')
        subsets()
        histories()
        print('PASS: host requests and simulated ledger only; no AOSS readback')
