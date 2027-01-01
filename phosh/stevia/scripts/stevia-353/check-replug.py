#!/usr/bin/env python3
"""Extract numbered text evidence from the 10 private replug.py runs.

Exit 1 for timing misses, OSK failures or compositor timeouts (even if input
recovered). Never promote an attempted trigger to an observed ordering.
"""
import csv
from pathlib import Path
import re
import runpy
import sys

here = Path(__file__).resolve().parent
events = runpy.run_path(str(here / 'check-input-surface.py'))['EVENTS']
ts = runpy.run_path(str(here / 'life-analyse.py'))['ts_us']
expected = {
    'base-burst': '+NGRACWDT!!', 'fix-burst': '+NGRACWDT',
    'fix-mapped': '+NGRACWDNGRACWDT',
    'base-closed': '+NGRACWD-!!', 'fix-closed': '+NGRACWD-+NGRATD',
    'fix-newim': '+NGRACWDNGR-D+NGRATD',
    'base-healthy': '+NGRA-D+NGRATD', 'fix-healthy': '+NGRA-D+NGRATD',
}
get = r'\.get_input_method\(.*new id zwp_input_method_v2#(\d+)'
role = r'\.get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"'
im = r'zwp_input_method_v2#(\d+)\.'
wire = re.compile(r'\.get_input_method\(|get_layer_surface\(.*"osk"|zwp_input_method_v2#\d+\.(?:destroy|activate|unavailable|commit)|zwp_text_input_v3#\d+\.commit_string|zwlr_layer_surface_v1#\d+\.closed|Timeout \(3000ms\)|assertion |CRITICAL')


def extract(d, rc, out):
    tag = d.name
    key, _ = tag.rsplit('-', 1)
    mode = key.split('-')[1]
    double = mode in ('burst', 'mapped')
    click = key in ('fix-closed', 'fix-newim')
    client, server = [(d / (n + '.log')).read_bytes() for n in ('osk', 'phoc')]
    o, p = (x.decode(errors='replace') for x in (client, server))
    steps = {t: (int(a), int(b)) for t, a, b in map(str.split, (d / 'steps.tsv').read_text().splitlines())}
    exits = dict(map(str.split, (d / 'exit.txt').read_text().splitlines()))
    seq = ''.join(k for line in o.splitlines() for k, rx in events.items() if rx.search(line))
    gets = re.findall(get, o)
    destroys = re.findall(im + 'destroy', o)
    binds = re.findall(r'wl_registry#(\d+)\.bind\((\d+), "wl_output", 4, new id .*?#(\d+)\)', o)
    names = dict(re.findall(r'wl_output#(\d+)\.name\("(WL-[12])"', o))
    registry = binds[0][0]
    heads = {g: names[s] for r, g, s in binds if r == registry and s in names}
    removes = re.findall(rf'wl_registry#{registry}\.global_remove\((\d+)\)', o)
    lost = [heads[g] for g in removes if g in heads]
    roles = list(re.finditer(role, o))
    enters = []
    for j, m in enumerate(roles):
        lifetime = o[m.end():roles[j+1].start() if j+1 < len(roles) else None]
        ids = re.findall(rf'wl_surface#{m[2]}\.enter\(wl_output#(\d+)\)', lifetime)
        enters.append(next((names[i] for i in ids if i in names), '-'))
    times = [ts(line) for line in o.splitlines() if any(f'wl_registry#{registry}.global_remove({g})' in line for g in heads)]
    gap = (times[1] - times[0]) / 1000 if len(times) == 2 else None
    def before(t):
        return client[:steps.get(t, (0, 0))[0]].decode(errors='replace')
    control = (d / 'control.txt').read_text()
    runner = d.with_suffix('.log').read_text(errors='replace')
    hit = lost == (['WL-1', 'WL-2'] if double else [] if mode == 'healthy' else ['WL-1'])
    hit &= bool(enters) and enters[0] == 'WL-1' and len(heads) == 2
    if double:
        pre = before('close-WL-2')
        hit &= gap is not None and 0 < gap < (250 if mode == 'burst' else 2000)
        hit &= bool(events['C'].search(pre)) and len(re.findall(role, pre)) == (1 if mode == 'burst' else 2)
        if mode == 'mapped':
            hit &= len(roles) >= 2 and enters[1] == 'WL-2' and f'wl_surface#{roles[1][2]}.enter(' in pre
        else:
            hit &= not events['W'].search(pre)
        hit &= not re.search(rf'wl_registry#{registry}\.global\(\d+, "wl_output"', o[len(before('zero')):])
        hit &= ('still-zero' in steps and 'on-rc1' in steps and 'unknown output WL-2' in runner
                and control.splitlines().count('wlr-randr ') == 2)
    else:
        pre = before('request')
        hit &= 'owned=1' in (d / 'busname.log').read_text() and 'Has DBus name: 0' in o
        if key != 'base-closed':
            hit &= ('Has DBus name: 0' in before('release') and before('release').count('Has DBus name: 1') == 1
                    and before('reactivated').count('Has DBus name: 1') == 2)
        if mode != 'healthy':
            hit &= bool(events['C'].search(pre)) and not events['-'].search(pre)
            if mode == 'closed':
                hit &= not events['W'].search(pre) and 'CWD-' in seq
            else:
                hit &= len(re.findall(get, pre)) == 2 and len(re.findall(role, pre)) == 1 and 'CWDNGR-' in seq
                hit &= len(enters) > 1 and enters[1] == '-'
    input_ok = False
    sent = received = forwarded = []
    if 'input' in steps and 'input-done' in steps:
        a, b = steps['input'], steps['input-done']
        x, y = (data[a[i]:b[i]].decode(errors='replace') for i, data in enumerate((client, server)))
        tx = im + r'commit_string\("([^"]*)"\)'
        sent, received = re.findall(tx, x), re.findall(tx, y)
        forwarded = re.findall(r'zwp_text_input_v3#\d+\.commit_string\("([^"]*)"\)', y)
        input_ok = (re.findall(r'\.button\(.*?, 272, (\d)\)', x) == ['1', '0'] and 'Transform: 90' in control
                    and all(re.findall(im + r'commit\(', data) == [gets[-1]] for data in (x, y)))
    # A final destroy can be lost on exit; require receipt before each re-get.
    server_order = re.findall(get + '|' + im + 'destroy', p)
    chain = [(i, '') if op == 'G' else ('', i) for i in gets for op in 'GD']
    before_stop = server[:steps.get('stop', (0, len(server)))[1]].decode(errors='replace')
    timeouts = p.count('Timeout (3000ms)')
    errors = []
    if not hit:
        errors.append('timing')
    if seq != expected[key] or len(roles) != len(gets) or gets != destroys or server_order not in (chain, chain[:-1]):
        errors.append('order')
    if not enters or enters[0] != 'WL-1' or ((click or mode == 'mapped') and enters[-1] != 'WL-2'):
        errors.append('enter')
    if click and not (input_ok and sent == received == [(gets[-1], 'v')] and forwarded == ['v']):
        errors.append('input')
    if rc or exits['osk'] != '0' or '!' in seq or 'stop' not in steps:
        errors.append('exit')
    if timeouts:
        errors.append('timeout')
    if 'CRITICAL' in o+p or 'assertion ' in p or 'U' in seq or ('stop' in steps and '.unavailable(' in before_stop):
        errors.append('wire/log')
    print(f'\n[{tag}] run={rc} exits={exits}', file=out)
    print('marks (osk,phoc bytes):', steps, file=out)
    for n, line in enumerate(control.splitlines(), 1):
        if line.startswith(('wlrctl toplevel close', 'wlr-randr', 'WL-', '  Transform:')) or '/click ' in line:
            print(f'C{n}', line.replace(str(d.parent), '$tmp').rstrip(), file=out)
    if double:
        print('\n'.join(l for l in runner.splitlines() if 'unknown output' in l), file=out)
    else:
        print((d / 'busname.log').read_text().strip(), file=out)
    # For pending transactions retain configure/ack/destruction, and count
    # same-surface commits after the last ack, before that generation dies.
    ack_gap = '-'
    full_span = range(0)
    sr = list(re.finditer(role, p))
    if timeouts and len(sr) >= 2:
        m = sr[1]
        life = p[m.end():sr[2].start() if len(sr) > 2 else None]
        acks = list(re.finditer(rf'zwlr_layer_surface_v1#{m[1]}\.ack_configure\((\d+)\)', life))
        end = life.find(f'wl_surface#{m[2]}.destroy()')
        if acks and end > acks[-1].end():
            commits = life[acks[-1].end():end].count(f'wl_surface#{m[2]}.commit()')
            ack_gap = f'{acks[-1][1]}:{commits}'
            full_span = range(p.count('\n', 0, m.end() + acks[-1].start()) + 1,
                              p.count('\n', 0, m.end() + end) + 2)
    for prefix, data, raw, index in [('O', o, client, 0), ('P', p, server, 1)]:
        boundaries = {}
        for name, offsets in steps.items():
            after = raw.count(b'\n', 0, offsets[index])
            boundaries.setdefault(after, []).append(name)
        for n, line in enumerate(data.splitlines(), 1):
            keep = wire.search(line)
            if prefix == 'O':
                keep = keep or any(rx.search(line) for rx in events.values()) or re.search(
                    rf'wl_registry#{registry}\.(?:(?:global|bind)\(.*wl_output|global_remove)|wl_output#\d+\.name|\.enter\(wl_output|DBus name yet|\.button\(', line)
            elif timeouts and len(sr) >= 2:
                keep = keep or n in full_span or "layer-surface ack'ed serial" in line or re.search(
                    rf'zwlr_layer_surface_v1#{sr[1][1]}\.(?:ack_configure|configure|destroy)|pending configure|configures pending', line)
            if keep:
                print(f'{prefix}{n}', re.sub(r'^\([^)]*:\d+\): ', '', line).rstrip(), file=out)
            if n in boundaries:
                print(f'{prefix}{n} |', ','.join(boundaries[n]), file=out)
    return dict(sample=tag, hit=int(hit), run=rc, osk=exits['osk'], order=seq, IM=','.join(gets),
                enter=','.join(enters), removed=','.join(lost) or '-', remove_gap_ms=gap or '-',
                sent=len(sent), received=len(received), text_v3=len(forwarded), timeout=timeouts,
                anim_warn=o.count('Animation did not finish in time'),
                ack_commits=ack_gap, server_U_before_stop=before_stop.count('.unavailable(') if 'stop' in steps else '-',
                server_U_all=p.count('.unavailable('), flags=','.join(errors) or '-')


if __name__ == '__main__':
    root = Path(sys.argv[1]).resolve()
    runs = [line.split() for line in (root / 'status.tsv').read_text().splitlines()]
    matrix = {k+'-1' for k in expected} | {'fix-newim-2', 'fix-closed-2'}
    if len(runs) != len(matrix) or {t for t, rc in runs} != matrix:
        sys.exit('incomplete or duplicate runs')
    with open(sys.argv[2], 'w') as out:
        rows = [extract(root / t, int(rc), out) for t, rc in sorted(runs)]
    writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)
    sys.exit(int(any(row['flags'] != '-' for row in rows)))
