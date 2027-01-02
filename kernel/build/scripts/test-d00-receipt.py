#!/usr/bin/env python3
"""D00: corrupt only the reply after the real sandboxed sensor has returned 0."""
import contextlib
import hashlib
import io
import json
import os
from pathlib import Path as P
import re
import runpy
import subprocess as sp
import sys
from types import SimpleNamespace

HERE = P(__file__).resolve()
GUEST = HERE == P('/in/receipt')
TRANSPORT = P('/in/transport') if GUEST else HERE.with_name('test-daily-d00-transport.py')
T = SimpleNamespace(**runpy.run_path(str(TRANSPORT)))
D, check = T.D, T.check
VALID = {'stage': b'staged\n', 'remove': b'removed 22\n'}
CASES = ['ok'] + [f'{op}-{fault}' for op in VALID for fault in ('empty', 'cut', 'extra', 'crlf')]
E = D.E / 'round-1'
MARKER = D.SENSOR.parent / '.window'


def reply(case, op):
    raw = VALID[op]
    target, _, fault = case.partition('-')
    if target != op:
        return raw
    return {'empty': b'', 'cut': raw[:-1], 'extra': raw + b'\0', 'crlf': raw[:-1] + b'\r\n'}[fault]


def installed():
    helper = P('/') / D.READY
    if not os.path.lexists(D.SENSOR.parent):
        check(not os.path.lexists(helper), 'orphan helper')
        return False
    check(set(D.SENSOR.parent.iterdir()) == {D.SENSOR, MARKER} and all(
        D.h(p) == D.h(T.GUARD[name]) for p, name in
        ((MARKER, 'seal'), (helper, 'ready'), (D.SENSOR, 'condition'))), 'wrong installed bytes or round')
    return True


def adapter(tool, argv):
    if tool != 'ssh' or not argv[-1].startswith('sh /tmp/d00-guard.'):
        return T.adapter(tool, argv)
    # T checks the complete argv, identity and seal, then runs sh (no eval).
    # Its wire log is *before* injection. Observe both sides of the write.
    op = argv[-1].split()[2]
    check(installed() == (op == 'remove'), 'before sensor')
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        code = T.adapter(tool, argv)
    check(code == 0 and buf.getvalue().encode('ascii') == VALID[op] and installed() == (op == 'stage'),
          'writer failed or did not change fixture')
    sys.stdout.buffer.write(reply(D.CASE.read_text(), op))
    return code


def verify(case, entry):
    ok = case == 'ok'
    target = 'remove' if ok else case.split('-')[0]
    post = target == 'remove'
    rows = [json.loads(line) for line in T.WIRE.read_text().splitlines()]
    check(T.ATTEMPTS.read_text().splitlines() == [r[1][4] for r in rows] and all(r[3] == 0 for r in rows),
          'rejected or failed transport')
    calls = [json.loads(line)[0] for line in D.TRACE.read_text().splitlines()]
    events = [s.split('\t')[1:] for s in (D.R / 'events.tsv').read_text().splitlines()]
    starts = [e[1] for e in events if e[0] == 'start']
    ends = [e for e in events if e[0] == 'end']
    check(starts == [e[1] for e in ends] and all(e[2] == '0' for e in ends), 'command failure')
    errors = [e for e in events if e[0] in ('error', 'cleanup-error')]
    tags = [k.split('-', 1)[1] for k in starts]
    commands = [r[0][2:] for r in rows]
    writers = [(i, cmd[1].split()[2]) for i, cmd in enumerate(commands)
               if cmd[0] == 'ssh' and cmd[1].startswith('sh /tmp/d00-guard.')]
    actions = [op for _, op in writers]
    check(actions in (['stage'], ['stage', 'remove']) and target in actions, 'writer order')
    received = {}
    for i, op in writers:
        end, = [e for e in ends if e[1].endswith('-' + op)]
        raw = (D.R / (end[1] + '.out')).read_bytes()
        check(rows[i][2].encode('ascii') == VALID[op] and raw == reply(case, op)
              and end[3] == hashlib.sha256(raw).hexdigest(), 'wrong writer or delivered bytes')
        received[op] = raw.hex()
    check(ok or bytes.fromhex(received[target]) != VALID[target], 'fault not injected')
    seal = D.R / 'seal'
    check(re.fullmatch(rb'[a-f0-9]{64}\n', seal.read_bytes()), 'missing round seal')
    fields = runpy.run_path(str(D.ENTRY))['fields']
    boots = commands.count(['ssh', 'sync && systemctl reboot'])
    check(boots == int(D.POSTED.exists()) == int((E / 'post.tsv').exists()), 'boot record')
    for name, boot in [('pre', D.PRE)] + ([('post', D.POST)] if boots else []):
        check(fields((E / (name + '.tsv')).resolve()) == dict(
            UTS=D.UTS, BOOT_ID=boot, SLOT='b', ROOT='/dev/test', BOOT_SHA=D.PROD, GRUB_SHA='a'*64,
            CMD_SHA=hashlib.sha256((D.CMD+'\n').encode()).hexdigest()), 'identity')
    markers = [r[2] for r in rows if r[0][2:] == ['ssh', 'sha256sum ' + str(MARKER)]]
    check(markers == [f'{D.h(seal)}  {MARKER}\n'] * boots, 'wrong marker before remove')
    roots = {op: P(T.folder(op).read_text()) for op in ['probe', *actions]}
    check(len(set(roots.values())) == len(roots), 'shared upload')
    drops = [next(k for k, root in roots.items() if str(root) == cmd[1].split()[-1])
             for cmd in commands if cmd[0] == 'ssh' and cmd[1].startswith('rm -f -- ')]
    left = {k: sorted(f.name for f in root.iterdir()) for k, root in roots.items() if root.exists()}
    check(set(P('/tmp').glob('d00-*')) == {roots[k] for k in left} and all(
        sorted(T.GUARD) == left[k] and all(D.h(roots[k] / n) == D.h(src) and
        (roots[k] / n).stat().st_mode & 0o777 == 0o600 for n, src in T.GUARD.items()) for k in left), 'upload bytes')
    check((E / 'baseline/cleanup.tsv').read_bytes() == b'remote_tmp\tabsent\n' and
          not (D.R / 'baseline/tmpdir').exists() and 'probe' not in left, 'probe residue')
    state = json.loads((D.W / 'critical-after.json').read_text())
    pins = list(D.BOARD.glob('*.lease'))
    quarantine = P('/work/quarantine')
    if pins:
        pin, = pins
        row, = state['leases']
        check(row['state'] == 'recovery' and row['mode'] == 'critical' and row['serial'] == D.SER and
              row['id'] == pin.stem == quarantine.read_text() and row['owner'] == 'elden:' + D.RUN + '-D00', 'pin')
    baselines = [p.exists() for p in (D.E / 'baseline.tsv', D.E / 'window-baseline.tsv', D.W / 'target.sha256')]
    handoff = (D.R / 'handoff.json').exists()
    blank = calls.count('fixture-screen-teardown.sh')
    tail = tags[tags.index(target)+1:]
    evidence = [name for name in ('stage.txt', 'post.tsv', 'remove.txt', 'cleanup.tsv', 'screen.txt', 'restored.tsv')
                if (E / name).exists()]
    print(json.dumps(dict(case=case, sensor_hex=[rows[i][2].encode().hex() for i, _ in writers],
                          received_hex=received, cmd_rc=[ends[tags.index(op)][2] for op in actions],
                          entry=entry[0], errors=errors, exit=events[-1][1:], reboot=boots, markers=len(markers),
                          installed=installed(), uploads=left, drops=drops, tail=tail, blank=blank, evidence=evidence,
                          pins=len(pins), free=state['free'], handoff=handoff, baseline=baselines)), flush=True)
    # Print the observations first so the old failure is independently inspectable.
    rc = 0 if ok else 65
    check(entry[:2] == (rc, f'D00 critical rc={rc} free={int(ok)}\n') and
          events[-1] == ['exit', str(rc), str(rc), '-'] and errors == ([] if ok else [
              ['cleanup-error', '65', 'no guard completion; retain private upload'],
              ['error', '65', target + ' receipt']]), 'receipt verdict')
    check(actions == (['stage', 'remove'] if post else ['stage']) and boots == int(post) and
          installed() == (not post) and left == ({} if ok else {target: sorted(T.GUARD)}), 'write or replay')
    check(drops == (['stage', 'probe', 'remove'] if ok else ['stage', 'probe'] if post else ['probe']) and
          calls == ['python3', 'dev-lease', 'device-regression.sh'] + ['fixture-screen-teardown.sh'] * int(ok),
          'extra cleanup or recovery')
    if not ok:
        check(tail == ([] if post else ['who', 'identity', 'restore']) and
              commands[writers[-1][0]+1:] == ([] if post else [['who']] * 4 + [
                  ['ssh', runpy.run_path(str(D.ENTRY))['IDENTIFY']], ['ssh', 'uname -r; cat /proc/sys/kernel/random/boot_id'],
                  next(c for c in commands if c[0] == 'ssh' and c[1].startswith('rm -f -- ' + str(roots['probe']) + '/'))]),
              'only the independent probe may finish')
    check(not handoff and not state['queue'] and state['free'] == int(ok) and
          len(pins) == len(state['leases']) == int(quarantine.exists()) == int(not ok) and
          baselines == [ok] * 3, 'isolation or baseline')
    check(evidence == (['stage.txt', 'post.tsv'] if post else []) +
          (['remove.txt', 'cleanup.tsv', 'screen.txt', 'restored.tsv'] if ok else []), 'published evidence')
    for op in actions:
        if op != target or ok:
            check((E / (op + '.txt')).read_bytes() == VALID[op], 'published receipt')


def namespaces():
    return [str(os.stat('/proc/self/ns/' + n).st_ino) for n in ('pid', 'net', 'user', 'mnt')]


def guest(case, host_ns):
    check(all(a != b for a, b in zip(namespaces(), host_ns, strict=True)) and
          T.processes() == {1, os.getpid()}, 'not a new private root')
    approval = T.prepare(case)
    check(D.h(D.W / 'sensor.sh') == D.h(P('/in') / D.S / 'd00-sensor.sh'), 'sensor changed')
    for tool in ('ssh', 'scp'):
        D.put(P('/mock') / tool, f'#!/bin/sh\nexec python3 -IB /in/receipt {tool} "$@"\n', True)
    entry = D.invoke(approval, case)
    check(T.processes() == {1, os.getpid()}, 'live local transport')
    verify(case, entry)


def host(cases):
    check(os.geteuid() != 0 and all(c in CASES for c in cases), 'unprivileged only: ' + ' '.join(CASES))
    root = HERE.parents[3]
    os.chdir(root)
    cmd = D.sandbox(root, originals=T.CLIENT, binaries='basename date timeout wc cut sed flock'.split())
    cmd.extend(['--ro-bind', str(TRANSPORT), '/in/transport', '--ro-bind', str(HERE), '/in/receipt',
                'python3', '-IB', '/in/receipt', 'guest'])
    for case in cases:
        code = sp.run([*cmd, case, *namespaces()], stdin=sp.DEVNULL, timeout=160).returncode
        check(code == 0, f'{case}: guest rc={code}')


if __name__ == '__main__':
    if not GUEST:
        host(sys.argv[1:] or CASES)
    else:
        check(D.inside() and not P('/usr/bin/scp').exists(), 'sandbox missing')
        if sys.argv[1] == 'guest':
            guest(sys.argv[2], sys.argv[3:])
        else:
            check(sys.argv[1] in ('ssh', 'scp'), 'not a fixture adapter')
            sys.exit(adapter(sys.argv[1], sys.argv[2:]))
