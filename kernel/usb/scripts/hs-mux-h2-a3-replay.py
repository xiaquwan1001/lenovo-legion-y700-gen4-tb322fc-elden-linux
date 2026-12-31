#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline, text-only replay of the five archived C1 pulse boots, not a cause gate."""
import contextlib
from dataclasses import dataclass
import hashlib
import io
from pathlib import Path
import re
import runpy
import sys

HERE = Path(__file__).resolve().parent
ART = HERE.parent / 'reports/artifacts'
A1 = ART / 'dwc3-v19-h2-c1-a1-causal-20261230'
A2 = ART / 'dwc3-v19-h2-c1-a2-20261231'
CONTROL = HERE.parents[2] / 'forensic/reports/artifacts/h2-c1-ufs-late-20261231/device'
C1 = runpy.run_path(str(HERE / 'hs-mux-h2-c1-check.py'))
A1_CHECK = runpy.run_path(str(HERE / 'hs-mux-h2-a1-check.py'))
need = C1['require']
# Image identities, NOT the digests of effective cmdlines. No image access.
IMAGES = {
    'F0': '23cbf666b2bf4b63ee2ffe36ccb9c7f1e323d5639de70ec3bc40f7bc07346506',
    'F1': 'adb16780b52c1491bc520c2a865aa7d94ff5948acbf79d027182a7b11df031fa',
    'nosplash': '2559695e1001d663e6af7421a14bf35fc772b8c84d404f5e7e1ef68a8d44e10a',
}
IGNORE = b'plymouth.ignore-serial-consoles'


def one(pattern, text, why):
    hits = re.findall(pattern, text, re.M)
    need(len(hits) == 1, why)
    return hits[0]


def us(value):
    return int(value.replace('.', ''))


def cmdlines(a2):
    # A1 archived only hashes. Preserve even the double space in the bootloader tail.
    actual = (a2 / 'nosplash1/ram-cmdline.txt').read_bytes()
    words = actual.split()
    need(actual.count(b'\n') == 1 and actual.endswith(b'\n') and
         [w for w in words if w.split(b'=')[0] in (IGNORE, b'nosplash')] == [b'nosplash'] and
         actual.count(b' nosplash ') == 1, 'nosplash effective token')
    inputs = (a2 / 'inputs.sha256').read_text().splitlines()
    for group, name in [('F0', 'boot-h2.img'), ('nosplash', 'boot-h2-nosplash.img')]:
        need({s for s in inputs if s.endswith('  ' + name)} == {IMAGES[group] + '  ' + name},
             'A2 image manifest')
    variants = {'F0': b' ', 'F1': b' ' + IGNORE + b' ', 'nosplash': b' nosplash '}
    return {hashlib.sha256(actual.replace(b' nosplash ', token)).hexdigest(): group
            for group, token in variants.items()}


def group_for(d, window, digests):
    digest = (d / 'ram-cmdline.sha256').read_text().strip()
    need(digest in digests, 'unknown effective cmdline')
    group = digests[digest]
    if group == 'nosplash':
        need(hashlib.sha256((d / 'ram-cmdline.txt').read_bytes()).hexdigest() == digest,
             'nosplash cmdline digest')
    else:
        need(one(r'^(\S+)  ram-cmdline\.txt$', (d / 'raw.sha256').read_text(), 'raw manifest') == digest,
             'cmdline manifest mismatch')
    # A2 printed the old ignore-serial label. Bind the two actual image digests instead.
    images = re.findall(r'^PASS C1 boot cmdline \S+ sha256=(\S+)$', window, re.M)
    need(images == [IMAGES[group]] * 2, 'image / effective cmdline mismatch')
    return group


def pulse(d, window, ram):
    need(re.search(r'^device lock=1 fd=9 pid=\d+ variant=c1 plan=pulse$', window, re.M) and
         window.count('SHA-256 1516/1516:') == 1 and 'FAIL' not in window, 'pulse plan / modules')
    gate = (d / 'ram.txt').read_text()
    need('port0 partner=1 data=host [device] power=source [sink]' in gate and
         'port1 partner=0 ' in gate and 'gpio29  : out low ' in gate, 'single port')
    for gen, name in enumerate(('observe', 'normal1', 'high1')):
        C1['lockdep'](d / name)
        need(C1['lab']['check'](d / name) == (ram, gen), 'baseline boot/generation')
    path = d / 'pulse1'
    need(C1['check'](path, trace_only=True) == (ram, 3), 'pulse boot/generation')
    owner = one(r'^state=held owner=([1-9]\d*) gen=3 error=0 role_lost=0$',
                (path / 'wifi.txt').read_text(), 'held owner')
    state = one(r'^state=fenced owner=\d+ gen=3 error=(-?\d+) role_lost=0$',
                (path / 'device/run.txt').read_text(), 'terminal state')
    token = f'state=fenced owner={owner} gen=3 error={state} role_lost=0'
    run = (path / 'device/run.txt').read_text()
    snap = one(r'^\S+ SNAP final .*$', run, 'terminal snapshot')
    host = (path / 'host.txt').read_text()
    need(state == '-116' and token in run.splitlines() and f'RS=0 HLT=1 {token} ' in snap and
         snap in host.splitlines() and window.count(host) == 1, 'pulse token / window')
    return state


def recovery(d, window, pre, ram):
    request = (d / 'reboot-request.txt').read_text()
    need(re.fullmatch(r'request=\S+ boot=' + ram + r' via=wlan0\n', request) and
         (d / 'sample-live-window.txt').read_text().splitlines()[0] == f'elapsed=0 boot={ram}',
         'single WLAN request / live boot')
    need(window.count('restore experiment_rc=') == window.count('normal reboot SSH rc=') == 1 and
         'restore experiment_rc=0\nnormal reboot SSH rc=0\n' in window, 'reboot request result')
    before, after = window.split('normal reboot SSH rc=0\n')
    need(f'WLAN SSH fenced boot={ram} USB absent' in before and
         re.findall(r'^NCM SSH boot=(\S+)', before, re.M) == [ram], 'pre-reboot window')
    timeout = 'No new NCM boot ID within 190 s'
    manual = (d / 'manual').exists()
    need(manual == (timeout in window) and not (d / 'manual.txt').exists(), 'manual / deadline conflict')
    p = d / 'manual' if manual else d
    post = C1['gate'](p, 'restored')
    need(len({pre, ram, post}) == 3 and re.findall(r'^boot_id=(\S+)$', window, re.M) ==
         ([pre, ram] if manual else [pre, ram, post]), 'window boot sequence')
    if manual:
        record = (p / 'manual.txt').read_text().splitlines()
        need(after.splitlines() == [timeout] and not (d / 'restored.txt').exists() and
             [s for s in record if s.startswith('manual ')] == [f'manual ram={ram} production={post}'] and
             record[-1] == 'PASS manual readback only; NOT automatic recovery', 'manual readback')
        screen = (p / 'restore/screen-teardown-h2.txt').read_text().splitlines()
        need({'boot_id=' + post, 'uname_r=' + C1['PROD'], 'drm_dpms=Off', 'bl_power=4'} <= set(screen),
             'manual production screen')
        seconds = None
    else:
        need(C1['recovery'](d, ram) == post and after.splitlines()[-1] ==
             'PASS restored production _b experiment_rc=0', 'automatic production return')
        boot, elapsed = one(r'^NCM SSH boot=(\S+) after (\d+) s$', after, 'return time')
        need(boot == post, 'return boot')
        seconds = int(elapsed)
    A1_CHECK['fault_files'](p, ram, post)
    for kind in ('sample', 'trace'):
        arm = (p / (kind + '-arm.txt')).read_text()
        receipt = (p / (kind + '-readback.txt')).read_text()
        need(arm == (d / (kind + '-arm.txt')).read_text() and window.count(arm) == 1,
             kind + ' observer window')
        first, cleanup = receipt.splitlines()
        need(cleanup == f'PASS cleanup boot={ram} current={post} sha256=' + first.split('sha256=')[-1]
             and (manual or receipt in after), kind + ' cleanup')
    return p, post, seconds


def history(p, ram, post):
    data = (p / 'sample-history.txt').read_text()
    listing, old, new = data.split('\nboot=')
    need(listing.splitlines() == [f'listed boot={ram.replace("-", "")} index=-1',
         f'listed boot={post.replace("-", "")} index=0 intervening_listed=0'] and
         old.startswith(ram + '\n') and new.startswith(post + '\n') and 'insufficient' not in data,
         'journal boot pair')
    for section in (old, new):
        need(section.count('reader_rc=') == 1 and re.fullmatch(
            r'reader_rc=0 lines=[1-9]\d* last_monotonic=\d+\.\d{6}', section.splitlines()[-1]),
            'journal reader / truncation')
    final = us(one(r'^(\d+\.\d{6}) final-target$', old, 'final-target'))
    last = us(old.split('last_monotonic=')[1].strip())
    tail = us(one(r'^after_final_s=(\d+\.\d{6}) ', old, 'journal tail'))
    need(last - final == tail > 0, 'journal time range')
    milestones = ['reboot-service-finished', 'reboot-target', 'journal-stopped']
    events = re.findall(r'^(\d+\.\d{6}) (\S+)$', old, re.M)
    times = [us(t) for t, _ in events]
    need(times == sorted(times) and times[-1] <= last, 'journal ordering')
    seen = [(us(t), k) for t, k in events if k in milestones]
    if seen:
        need([k for _, k in seen] == milestones and final < seen[0][0] and seen[-1][0] == last,
             'incomplete shutdown milestones')
    else:
        need(re.search(r'^after_final_s=\S+ kernel=[1-9]\d* other=0 ', old, re.M) and times[-1] == final,
             'unknown post-final history')
    return final, last, bool(seen)


def intersection(gs, pid, observed):
    """Span of interleaved sample starts, never simultaneous execution or continuous blockage."""
    if not gs or not pid:
        return 0
    start, end = max(gs[0], pid[0]), min(gs[-1], pid[-1])
    if end <= start:
        return 0
    for hits, all_times in zip((gs, pid), observed):
        inside = [t for t in hits if start <= t <= end]
        need(len(inside) >= 2 and inside == [t for t in all_times if start <= t <= end] and
             max(b - a for a, b in zip([start] + inside, inside + [end])) <= 1_000_000,
             'sparse or interrupted wait samples')
    return end - start


def waits(p, final, last, group):
    rows = A1_CHECK['rows'](p / 'samples.txt')
    gs, pid, daemon, init = [], [], [], []
    symbolic = set()
    previous = 0
    for r in rows:
        t, stop = map(int, r[:2])
        need(previous <= t <= stop, 'sample order')
        previous = stop
        if t <= final or stop > last:
            continue
        stack = r[10].split(',')
        writing = 'n_tty_write' in stack and 'wait_woken' in stack
        if r[4] == 'plymouthd':
            daemon.append(t)
            if len(stack) > 1:
                symbolic.add('daemon')
            if writing and r[5:10] == ['S', 'wait_woken', 'write', 'ttyGS0', 'blocking']:
                gs.append(t)
        if r[2] == '1':
            init.append(t)
            if len(stack) > 1:
                symbolic.add('init')
            if writing and 'redirected_tty_write' in stack and r[5:9] == ['S', 'wait_woken', 'writev', 'console']:
                pid.append(t)
    need('init' in symbolic and (group == 'nosplash' or 'daemon' in symbolic), 'missing post-final stacks')
    if gs and pid:
        need(gs[0] < pid[0], 'unexpected wait onset order')
    return len(gs), len(pid), intersection(gs, pid, (daemon, init))


def trace_end(p, final, last):
    trace = (p / 'trace.txt').read_text()
    stop = us(one(r'^(\d+\.\d{6}) DCTL=[0-7][0-9a-f]{7} RS=0$', trace, 'trace stop write'))
    reboot = us(one(r'^(\d+\.\d{6}) H2-reboot$', trace, 'trace reboot'))
    end, reason, sig = one(r'^end_us=(\d+) reason=(\w+) signal=(\d+) invalid=0 partial=0$', trace, 'trace end')
    need(stop < reboot < final < int(end) <= last and (reason, sig) in [('timeout', '0'), ('signal', '15')],
         'trace / history coverage')
    return reason


def late_evidence(d, ram):
    # Frozen legacy corpus: no independent late capture channel was installed.
    # Detect unexpected additions instead of granting a pass from an unverified text export.
    for path in d.rglob('*.txt'):
        data = path.read_text()
        if re.search(r'Restarting system|kernel-restart|PASS (?:ARM|LINE) ', data):
            ids = re.findall(r'^PASS LINE boot=(\S+) ', data, re.M)
            need(not ids or ids == [ram], 'foreign LINE boot')
            raise ValueError('unverified late marker, not an independent fault witness')
    return 'absent'


def exclude_controls(rams):
    guest = (A1 / 'ignore-serial.serial.txt').read_text()
    need('reboot: Restarting system' in guest, 'guest control source')
    line = (CONTROL / 'line.txt').read_text()
    boot = one(r'^PASS LINE boot=(\S+) ', line, 'normal control LINE')
    need(boot not in rams and 'reboot: Restarting system' in line and
         one(r'^PASS ARM boot=(\S+) ', (CONTROL / 'arm.txt').read_text(), 'normal control ARM') == boot and
         f' boot={boot} via=wlan0 ' in (CONTROL / 'reboot-request.txt').read_text(), 'normal control isolation')


@dataclass(frozen=True)
class Round:
    name: str
    group: str
    pre: str
    ram: str
    post: str
    error: str
    seconds: int | None
    final: int
    tail: int
    journal_stop: bool
    gs: int
    pid: int
    overlap: int
    trace: str
    late: str


def replay(d, digests):
    window = (d / 'window.txt').read_text()
    group = group_for(d, window, digests)
    pre, ram = (C1['gate'](d, k) for k in ('reuse', 'ram'))
    # The older checkers print UUIDs. Only emit anonymous rows after all joins pass.
    with contextlib.redirect_stdout(io.StringIO()):
        error = pulse(d, window, ram)
        p, post, seconds = recovery(d, window, pre, ram)
    final, last, stopped = history(p, ram, post)
    gs, pid, overlap = waits(p, final, last, group)
    return Round(d.name, group, pre, ram, post, error, seconds, final, last - final, stopped,
                 gs, pid, overlap, trace_end(p, final, last), late_evidence(d, ram))


def validate_chain(rows):
    rams = {r.ram for r in rows}
    production = {b for r in rows for b in (r.pre, r.post)}
    need(len(rams) == len(rows) and not rams & production and len({r.post for r in rows}) == len(rows),
         'reused boot')
    need(all(a.post == b.pre for a, b in zip(rows[:3], rows[1:4])), 'A1 production chain')
    exclude_controls(rams)


def rounds():
    digests = cmdlines(A2)
    paths = [(A1 / f'a1-{g.lower()}-pulse{i}', g) for i in (1, 2) for g in ('F1', 'F0')]
    rows = []
    for d, expected in paths + [(A2 / 'nosplash1', 'nosplash')]:
        row = replay(d, digests)
        need(row.group == expected, 'archive / measured group mismatch')
        rows.append(row)
    validate_chain(rows)
    return rows


def table(rows):
    print('round group fenced recovery final_us tail_us journal_stop GS PID1 overlap_us trace_end late')
    for r in rows:
        recovery_label = 'manual' if r.seconds is None else f'auto:{r.seconds}s'
        print(r.name, r.group, r.error, recovery_label, r.final, r.tail, int(r.journal_stop),
              r.gs, r.pid, r.overlap, r.trace, r.late)
    for group in IMAGES:
        arm = [r for r in rows if r.group == group]
        print(f'{group} automatic={sum(r.seconds is not None for r in arm)}/{len(arm)} '
              f'overlap={sum(r.overlap > 0 for r in arm)}/{len(arm)}')
    print(f'fresh_RAM={len({r.ram for r in rows})} late_absent={sum(r.late == "absent" for r in rows)}/{len(rows)} '
          'excluded=QEMU,UFS-normal cause=UNPROVEN')


if __name__ == '__main__':
    try:
        table(rounds())
    except (OSError, ValueError, IndexError, KeyError, TypeError, AttributeError, StopIteration) as exc:
        # Some older checker exceptions contain raw log excerpts; never echo these.
        reason = str(exc).split(':')[0] if isinstance(exc, ValueError) else ''
        if not re.fullmatch(r'[a-zA-Z0-9 /_-]{1,72}', reason):
            reason = type(exc).__name__
        sys.exit('Insufficient evidence: ' + reason)
