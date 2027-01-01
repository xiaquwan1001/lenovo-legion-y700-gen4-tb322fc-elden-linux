#!/usr/bin/env python3
"""Check fixed Stevia lifecycle runs (run.py --trace-lifecycle; private host only).

Use life-analyse.py's official/ and status.tsv layout. Its historical main()
expects exactly one creation in every case; reuse the parser, not that oracle.
Print one TSV row per run even on regression. Exit nonzero on missing evidence.
"""
import argparse
import csv
from pathlib import Path
import re
import runpy
import sys

life = runpy.run_path(str(Path(__file__).with_name('life-analyse.py')))
# Preserve OSK log order; a recycled Wayland ID is not a lifetime token.
EVENTS = {
    '+': re.compile('Has DBus name: 1'),
    '-': re.compile('Has DBus name: 0'),
    'N': re.compile('Creating new input surface'),
    'G': re.compile(r'\.get_input_method\('),
    'R': re.compile(r'\.get_layer_surface\(.*"osk"'),
    'A': re.compile(r'zwp_input_method_v2#\d+\.activate\('),
    'C': re.compile(r'zwlr_layer_surface_v1#\d+\.closed\('),
    'W': re.compile('Input surface gone'),
    'D': re.compile(r'zwp_input_method_v2#\d+\.destroy\('),
    'U': re.compile(r'zwp_input_method_v2#\d+\.unavailable\('),
    'T': re.compile('Caught signal'),
    '!': re.compile('assertion failed'),
}
# Releasing run.py's helper on ExitStack unwind can return the name before
# SIGTERM. A third role is permitted only after that notification, never on loss.
CASES = {
    'normal-exit': (r'\+NGRATD', 'HEADLESS-1', 'normal'),
    'busname': (r'\+NGRA-DT', 'HEADLESS-1', 'normal'),
    'withdraw': (r'\+NGRACWDNGRATD', 'WL-2', '90'),
    'withdraw-zero': (r'\+NGRACWDNGRACWDT', 'none', '-'),
    'withdraw-name': (r'\+NGRACWDNGRA-D(?:T|\+NGRA?TD)', 'WL-2', 'normal'),
}
# Supplemental fixture: hold name until OSK exits, or cycle name at zero outputs.
EXTRA = {
    'withdraw-name': (r'\+NGRACWDNGRA-DT', 'WL-2', 'normal'),
    'withdraw-zero': (r'\+NGRACWDNGRACWD-\+T', 'none', '-'),
}


def analyse(d, extra=False):
    r, _ = life['parse_run'](d, 'official')
    case = r['case']
    pattern, output, transform = (EXTRA if extra else CASES)[case]
    osk = (d / 'osk.log').read_bytes()
    server = (d / 'phoc.log').read_bytes()
    log = osk.decode(errors='replace')
    seq = ''.join(k for line in log.splitlines() for k, rx in EVENTS.items() if rx.search(line))
    steps = {tag: (o, p) for tag, o, p in life['parse_steps'](d)}
    # Wire IDs can be recycled after destroy. Restrict enter to the second role.
    outputs = dict(re.findall(r'wl_output#(\d+)\.name\("(WL-[12])"\)', log))
    roles = list(re.finditer(r'\.get_layer_surface\(.*?, wl_surface#(\d+), .*"osk"', log))
    entered = '-'
    if len(roles) >= 2:
        second = log[roles[1].end():roles[2].start() if len(roles) > 2 else None]
        ids = re.findall(rf'wl_surface#{roles[1][1]}\.enter\(wl_output#(\d+)\)', second)
        entered = ','.join(sorted({outputs[i] for i in ids if i in outputs})) or '-'
    # Both ends of the transaction have independent byte offsets in steps.tsv.
    sent, forwarded = [], []
    if 'input' in steps and 'input-done' in steps:
        a, b = steps['input'], steps['input-done']
        sent = re.findall(rb'zwp_input_method_v2#\d+\.commit_string\("([^"]*)"\)', osk[a[0]:b[0]])
        forwarded = re.findall(rb'zwp_text_input_v3#\d+\.commit_string\("([^"]*)"\)', server[a[1]:b[1]])
    # busname marks stop twice; the first is the pre-termination boundary.
    stop = next((p for tag, _, p in life['parse_steps'](d) if tag == 'stop'), len(server))
    before_stop = server[:stop]
    unavail = rb'zwp_input_method_v2#\d+\.unavailable\('
    early = len(re.findall(unavail, before_stop))
    checks = {
        'exit': r['run_rc'] == r['osk_rc'] == 0,
        'lifecycle': re.fullmatch(pattern, seq) is not None and len(roles) == r['creation_count'],
        'output': (r['remaining_outputs'], r['remaining_transform']) == (output, transform),
        'second': not case.startswith('withdraw') or entered == 'WL-2',
        'bus': '-' not in seq or 'owned=1' in (d / 'busname.log').read_text(),
        'input': case != 'withdraw' or (r['input_click_cmds'] == r['input_strings'] == 1
                                        and sent == forwarded == [b'v']),
        'logs': ('stop' in steps and not early and not r['phoc_timeouts'] and
                 not r['phoc_assertions'] and not re.search(r'CRITICAL|assertion ', log)),
    }
    keys = ('arm', 'case', 'sample', 'run_rc', 'osk_rc', 'creation_count', 'weak_present',
            'assert_present', 'assert_stage', 'remaining_outputs', 'remaining_transform',
            'input_click_cmds', 'input_strings', 'phoc_timeouts', 'phoc_assertions')
    return dict({k: r[k] for k in keys}, order=seq, roles=len(roles), second_enter=entered,
                text_v3=len(forwarded), server_unavailable_pre_stop=early,
                server_unavailable_total=len(re.findall(unavail, server)),
                failures=','.join(k for k, ok in checks.items() if not ok) or '-')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('raw', type=Path)
    p.add_argument('--samples', type=int, default=3, help='expected runs per case and arm')
    p.add_argument('--extra', action='store_true', help='supplementary bus cases only')
    args = p.parse_args()
    root = args.raw / 'official'
    expected = {f'{arm}-{case}-{i}' for arm in 'AC' for case in (EXTRA if args.extra else CASES)
                for i in range(1, args.samples + 1)}
    dirs = sorted(d for d in root.iterdir() if d.is_dir())
    diff = expected ^ {d.name for d in dirs}
    if diff or not dirs:
        sys.exit(f'incomplete or unexpected matrix: {sorted(diff)}')
    rows = [analyse(d, args.extra) for d in dirs]
    w = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
    bad = [d.name for d, row in zip(dirs, rows) if row['failures'] != '-']
    print(f'runs={len(rows)} failed={len(bad)} {bad}', file=sys.stderr)
    return int(bool(bad))


if __name__ == '__main__':
    sys.exit(main())
