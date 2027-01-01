#!/usr/bin/env python3
"""Check the archived 2027-01-01 replug excerpts only; never run the fixture."""
import argparse
import csv
from datetime import datetime
from hashlib import sha256
from pathlib import Path
import re
import sys

ARCHIVE = Path(__file__).resolve().parents[2] / 'reports/artifacts/stevia-replug-20270101'
PINS = {
    'inputs.txt': 'e0a9063ee909f53ea7021df77d5ed12f79a84d9a620c34f683b3899d22746a11',
    'runs.tsv': '39cf4f003662eaac0b8dadb0751ed6a6a1a7bf8a0c24a07d3ed01b105b5de6eb',
    'events.txt': '17c0fcdddbf13612f843e03ad8192d61209a28ae0ae8ffae0a01ea4e6ce45143',
}
GET = r'\.get_input_method\(.*new id zwp_input_method_v2#(\d+)\)'
ROLE = r'\.get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"\)'
CURRENT = r"layer-surface ack'ed serial (\d+)$"
TIMEOUT = 'Timeout (3000ms) expired with 1 configures pending'


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def one(lines, token):
    hits = [n for n, line in lines.items() if token in line]
    require(len(hits) == 1, f'{token}: {len(hits)} hits')
    return hits[0]


def generations(block, side, ims):
    # Keep action marks separate: P1704 | close-WL-2 is NOT another raw line.
    lines, marks = {}, {}
    for n, body in re.findall(rf'^{side}(\d+) (.+)$', block, re.M):
        n = int(n)
        if body.startswith('| '):
            marks.update(dict.fromkeys(body[2:].split(','), n))
        else:
            require(not lines or n > next(reversed(lines)), side + ' line order')
            lines[n] = body
    gets = [(n, m[1]) for n, line in lines.items() if (m := re.search(GET, line))]
    roles = [(n, *m.groups()) for n, line in lines.items() if (m := re.search(ROLE, line))]
    require([im for _, im in gets] == ims and len(roles) == len(ims), side + ' generation count')
    for i, (start, im) in enumerate(gets):
        end = gets[i+1][0] if i+1 < len(gets) else max(lines)+1
        require(start < roles[i][0] < end, side + ' role order')
        if side == 'O' or i+1 < len(gets):  # last server destroy can be missing at exit
            life = {n: line for n, line in lines.items() if start < n < end}
            require(roles[i][0] < one(life, f'zwp_input_method_v2#{im}.destroy()'), 'IM order')
    return lines, marks, roles


def stamp(line):
    return datetime.strptime(re.search(r'\d\d:\d\d:\d\d\.\d+', line)[0], '%H:%M:%S.%f')


def pending(p, marks, roles, ims, timeout, row):
    start, rid, sid = roles[1]
    end = roles[2][0] if len(roles) == 3 else max(p)+1
    life = {n: line for n, line in p.items() if start < n < end}
    role, surface = f'zwlr_layer_surface_v1#{rid}.', f'wl_surface#{sid}.'

    def serials(pattern):
        return [(n, m[1]) for n, line in life.items() if (m := re.search(pattern, line))]

    cfg = serials(re.escape(role) + r'configure\((\d+),')
    acks = serials(re.escape(role) + r'ack_configure\((\d+)\)')
    expected = ['29', '32'] if len(roles) == 2 else ['29']
    require([s for _, s in cfg] == [s for _, s in acks] == expected, 'G2 serial chain')
    ack, serial = acks[-1]
    destroy = one(life, role+'destroy()')
    last = one(life, surface+'destroy()')
    im_end = one(life, f'zwp_input_method_v2#{ims[1]}.destroy()')
    require(cfg[-1][0] < ack < destroy < last < im_end < timeout < marks['stop'], 'G2 order')
    require([n for n in life if ack <= n <= last] == list(range(ack, last+1)), 'G2 gap')
    commits = sum(surface+'commit()' in life[n] for n in range(ack+1, last))
    require(commits == 0 and row['ack_commits'] == f'{serial}:{commits}', 'G2 commit')
    require(not any(line.endswith("ack'ed serial "+serial) for line in p.values()), 'G2 late current')
    current = serials(CURRENT)
    require([s for _, s in current] == expected[:-1], 'G2 current')
    tail = 'G3=none'
    if len(roles) == 2:
        require(cfg[0][0] < acks[0][0] < current[0][0] < cfg[1][0], 'G2 initial current')
        require(ack <= marks['close-WL-2'] < one(life, role+'closed()') < destroy, 'G2 closed')
    else:
        require(roles[2][1:] == (rid, sid) and end < timeout, 'G3 reuse')
        later = {n: line for n, line in p.items() if n > end}
        # A debug confirmation is not a raw wl_surface.commit line.
        prev = end
        for s in (39, 42, 44):
            c = one(later, role+f'configure({s},')
            a = one(later, role+f'ack_configure({s})')
            k = one(later, f"layer-surface ack'ed serial {s}")
            require(prev < c < a < k, 'G3 serial order')
            if s != 44:
                require(k < timeout and 'adding 2th pending configure' in later.get(c-1, '')
                        and 'Layout transaction has 1 configures pending' in later.get(k+1, ''), 'G3 count')
            else:
                require(timeout < c, 'G3 after timeout')
            prev = k
        im = f'zwp_input_method_v2#{ims[-1]}.'
        sent = one(later, im+'commit_string("v")')
        commit = one(later, im+'commit(')
        forward = one(later, 'zwp_text_input_v3#21.commit_string("v")')
        require(prev < marks['input'] < sent < commit < forward <= marks['input-done'], 'G3 input')
        tail = f'G3=39,42:2->1 each; after=44,IM.commit P{commit},v P{forward}'
    elapsed = (stamp(p[timeout]) - stamp(p[cfg[-1][0]])).total_seconds()*1000
    gap = (stamp(p[last]) - stamp(p[ack])).total_seconds()*1000
    return (f'G2={rid}/{sid} serial={serial} P{ack}..P{last} ({last-ack+1} lines, {gap:.3f}ms) '
            f'role.destroy=P{destroy} commits={commits} timeout=P{timeout} cfg->timeout={elapsed:.3f}ms {tail}')


def check(data):
    inputs = data['inputs.txt'].decode().splitlines()
    phoc, = [line.split()[0] for line in inputs if line.endswith('  root/usr/bin/phoc')]
    rows = list(csv.DictReader(data['runs.tsv'].decode().splitlines(), delimiter='\t'))
    parts = re.split(r'^\[([\w-]+)\] run=', data['events.txt'].decode(), flags=re.M)
    names = [r['sample'] for r in rows]
    require(len(names) == len(set(names)) == 10 and names == parts[1::2], 'sample matrix')
    output, failures = [], []
    for row, block in zip(rows, parts[2::2]):
        name, ims = row['sample'], row['IM'].split(',')
        _, _, client = generations(block, 'O', ims)
        p, marks, roles = generations(block, 'P', ims)
        require([r[1:] for r in client] == [r[1:] for r in roles], 'O/P roles')
        times = [n for n, line in p.items() if 'Timeout (' in line]
        require(len(times) == int(row['timeout']) <= 1 and row['hit'] == '1', name+' timeout count')
        result = 'timeout=0 ack/window=unknown flags='+row['flags']
        if times:
            failures.append(name)
            require(p[times[0]].endswith(TIMEOUT) and row['flags'] == 'timeout', 'timeout shape')
            result = pending(p, marks, roles, ims, times[0], row)
        else:
            require(row['ack_commits'] == '-', 'control scope')
        output.append(f'{name} IM={row["IM"]} {result}')
    require(failures == ['fix-mapped-1', 'fix-newim-1', 'fix-newim-2'], 'timeout samples')
    # Sparse portions have no line continuity guarantee. Pin those too, AFTER semantic checks.
    for file, digest in PINS.items():
        require(sha256(data[file]).hexdigest() == digest, 'archive drift: '+file)
    return output + [f'phoc={phoc} timeout={len(failures)}/{len(rows)} controls={len(rows)-len(failures)}']


def negatives(data):
    cases = [
        ('same surface', r'wl_surface#53\.set_buffer_scale\(1\)', 'wl_surface#53.commit()', 'G2 commit'),
        ('wrong destroy', r'wl_surface#56\.destroy\(\)', 'wl_surface#57.destroy()', 'wl_surface#56.destroy'),
        ('borrow G3 ack', r'ack_configure\(29\)\nP1653', 'ack_configure(39)\nP1653', 'G2 serial'),
        ('remove G3', r'^P1703 .*\n', '', 'P generation'),
        ('wrong current', r"ack'ed serial 42", "ack'ed serial 29", 'G2 late'),
        ('delete pending', r'^P1747 .*\n', '', 'G3 count'),
        ('wrong IM', r'#57\.commit\(3\)\nP2650', '#58.commit(3)\nP2650', '#57.commit('),
        ('delete timeout', r'^P1876 .*\n', '', 'timeout count'),
        ('sparse control', r'^P561 .*\n', '', 'archive drift'),
    ]
    # Remove each raw line once (not the duplicated P1704 action mark).
    windows = [('fix-mapped-1', 1704, 1716, 1724), ('fix-newim-1', 1652, 1653, 1661),
               ('fix-newim-2', 1481, 1482, 1490)]
    for sample, first, role_end, last in windows:
        reasons = {first: 'G2 serial', role_end: 'zwlr_layer_surface_v1#62.destroy', last: 'wl_surface#'}
        for n in range(first, last+1):
            pattern = rf'(^\[{sample}\] run=[\s\S]*?)^P{n} \[.*\n'
            cases.append((f'{sample} delete P{n}', pattern, r'\1', reasons.get(n, 'G2 gap')))
    for label, pattern, replacement, reason in cases:
        edited, count = re.subn(pattern, replacement, data['events.txt'].decode(), count=1, flags=re.M)
        require(count == 1, 'negative not applied: '+label)
        try:
            check({**data, 'events.txt': edited.encode()})
        except ValueError as e:
            require(reason in str(e), f'{label}: unexpected rejection: {e}')
        else:
            raise ValueError('accepted: '+label)
    print(f'negatives rejected={len(cases)}/{len(cases)}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true', help='also check in-memory corruptions')
    args = parser.parse_args()
    try:
        files = {f: (ARCHIVE/f).read_bytes() for f in PINS}
        print(*check(files), sep='\n')
        if args.self_test:
            negatives(files)
    except (ValueError, KeyError, IndexError, OSError, AttributeError) as exc:
        sys.exit(f'pending: {exc}')
