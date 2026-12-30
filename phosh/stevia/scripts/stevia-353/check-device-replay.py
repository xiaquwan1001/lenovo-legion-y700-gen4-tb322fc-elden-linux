#!/usr/bin/env python3
"""Offline check of the two 2026-12-30 Stevia !353 windows, not a general trace parser.

Regenerate the original tables without analysis caches. Independently follow the
950x268 echo, including the previous frame callback and wl_buffer lifetime.
Only normalised echo rows go to stdout. Raw logs stay inside the private window.
"""
import csv
import hashlib
import re
import subprocess
import sys
import tarfile
import tempfile
from datetime import datetime, timedelta
from pathlib import Path

HERE = Path(__file__).resolve().parent
REF = HERE.parents[1] / 'reports/artifacts/stevia-353-device-20261230'
FORWARD = '90 270 normal 90 normal 180 normal 270 90 180 normal'.split()
REVERSE = list(reversed(['normal', *FORWARD[:-1]]))
TIMEOUT = 'Timeout (3000ms) expired with 1 configures pending'
ASSERTION = 'phoc_layout_transaction_notify_layer_configured: assertion'


def elapsed(first, last):
    def clock(line):
        return datetime.strptime(line[1:16], '%H:%M:%S.%f')
    return ((clock(last) - clock(first)) % timedelta(days=1)) // timedelta(microseconds=1)


def echo_rows(d, actions, raw):
    marks = [(s, int(n)) for s, n in (line.split() for line in (d/'steps.tsv').read_text().splitlines())]
    assert [s for s, _ in marks] == ['start', *[a['step'] for a in actions], 'stop']
    log = raw[:marks[-1][1]].decode()
    # IDs are local to this process. In this fixture each OSK map has a distinct pair.
    maps = re.findall(r'get_layer_surface\(new id zwlr_layer_surface_v1#(\d+), wl_surface#(\d+), .*"osk"', log)
    remap = 'life' in d.name
    assert len(maps) == len(set(maps)) == (2 if remap else 1)
    role, surface = maps[-1]
    layer = f'zwlr_layer_surface_v1#{role}.'
    wl = f'wl_surface#{surface}.'
    assert 'damage_buffer(' not in log and 'set_buffer_transform(' not in log
    for action, (step, start), (_, end) in zip(actions, marks[1:-1], marks[2:], strict=True):
        lines = raw[start:end].decode().splitlines()
        hits = [i for i, line in enumerate(lines) if layer+'configure(' in line and ', 950, 268)' in line]
        if not hits:
            continue
        i, = hits
        serial = lines[i].split(layer+'configure(')[1].split(',')[0]
        ack = lines[i+1]
        assert ack.endswith(layer+f'ack_configure({serial})')
        # The previous commit already carried the dimensions of this configure.
        prev = max(k for k in range(i) if wl+'commit()' in lines[k])
        attach = max(k for k in range(prev) if wl+'attach(' in lines[k])
        buf = lines[attach].split('attach(')[1].split(',')[0]
        create = max(k for k in range(attach) if 'create_buffer(new id '+buf+',' in lines[k])
        assert ', 3800, 1072,' in lines[create]
        assert any(wl+'set_buffer_scale(4)' in l for l in lines[attach:prev])
        assert not any(wl+'commit()' in l for l in lines[attach:prev])
        frame, = [l for l in lines[attach:prev] if wl+'frame(' in l]
        callback = frame.split('new id ')[1].split(')')[0]
        assert not any(callback+'.done(' in l or 'new id '+callback+')' in l
                       for l in lines[prev:i+2])
        assert not any(buf+'.destroy()' in l or 'new id '+buf+',' in l
                       for l in lines[create+1:i+2])
        tail = raw[start:marks[-1][1]].decode().splitlines()[i+2:]
        j = next(k for k, l in enumerate(tail) if wl+'commit()' in l or layer+'ack_configure(' in l)
        done, = [l for l in tail[:j] if callback+'.done(' in l]
        release, = [l for l in tail[:j] if buf+'.release()' in l]
        assert tail.index(release) < tail.index(done) < j
        assert not any('new id '+callback+')' in l for l in tail[:tail.index(done)])
        superseded = layer+'ack_configure(' in tail[j]
        assert superseded == (not remap and d.name.startswith('A-'))
        if remap:
            assert any(layer+'set_margin(' in l for l in tail[:j])
        attached = any(wl+'attach(' in l for l in tail[:j])
        assert attached == (not remap and not superseded)
        redraw = '-'
        if d.name.startswith('C-'):
            # Check the *same object*, not just a recycled numeric ID. In remap
            # the full damage belongs to a later, untagged commit.
            segment = tail[:len(lines)-i-2]
            a, = [k for k, l in enumerate(segment) if wl+'attach('+buf+',' in l]
            assert segment.index(release) < a and (a > j) == remap
            assert not any(buf+'.destroy()' in l or 'new id '+buf+',' in l for l in segment[:a])
            c = next(k for k in range(a, len(segment)) if wl+'commit()' in segment[k])
            assert any(wl+'damage(0, 0, 950, 268)' in l for l in segment[a:c])
            assert not any(layer+'ack_configure(' in l for l in segment[:c])
            redraw = elapsed(ack, segment[c])
        yield (d.name.removesuffix('-run'), step, serial, surface, buf.split('#')[1],
               elapsed('['+action['utc']+']', ack), elapsed(ack, release), elapsed(ack, done),
               'next_ack' if superseded else 'commit', elapsed(ack, tail[j]),
               '-' if superseded else int(attached), redraw)


def negative_controls(tmp):
    """Use only copies in the scratch tree, including a plausible stale cache."""
    data = tmp/'data'
    cache = tmp/'analysis/C-forward'
    cache.mkdir(parents=True)
    traced = data/'C-forward-run'
    for name in ('runs', 'serials', 'commits'):
        with (tmp/'tables'/f'{name}.tsv').open() as f, (cache/f'{name}.tsv').open('w') as out:
            out.write(next(f))
            out.writelines(l for l in f if l.split('\t')[0] in ('C-forward', 'C-forward-run'))
    (traced/'analyse.rc').write_text('0')
    for file, replacement, error in (
            (data/'A-forward-run/phoc.log', None, 'phoc.log'),
            (data/'A-forward-run/phoc.log', b'', 'empty Phoc journal'),
            (data/'phoc.log', b'', 'differ between runs'),
            (traced/'osk.log', b'', 'invalid client trace')):
        original = file.read_bytes()
        if replacement is None:
            file.unlink()
        else:
            file.write_bytes(replacement)
        cp = subprocess.run([sys.executable, '-B', HERE/'device-summary.py', data, tmp/'negative'],
                            text=True, capture_output=True)
        assert cp.returncode == 2 and error in cp.stderr, (file.name, cp.returncode, cp.stderr)
        assert not (tmp/'negative/runs.tsv').exists()
        file.write_bytes(original)
    print('rejected: missing/empty rotation journal, window mismatch, stale cache', file=sys.stderr)


def check(part, window, tmp):
    ref = REF / part
    receipt = (window/'window.log').read_text()
    archive = window/'raw.tgz'
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    assert f'/raw.tgz sha={digest} ' in receipt and 'window_rc=0 cleanup=1' in receipt
    assert 'restore_bad=0 experiment_rc=0' in receipt and 'screen_teardown=PASS' in receipt
    assert all(flag in receipt.splitlines() for flag in ('drm_dpms=Off', 'bl_power=4'))
    assert (window/'files.sha256').read_bytes() == (ref/'files.sha256').read_bytes()
    assert 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' in (window/'serial-assert.txt').read_text()
    with tarfile.open(archive) as tar:
        assert all(m.isfile() or m.isdir() for m in tar)
        tar.extractall(tmp, filter='data')
    data = tmp/'data'
    assert (data/'before').read_bytes() == (data/'after').read_bytes()
    assert (data/'core-count').read_text().strip() == '0'
    for f in ('pre.txt', 'post.txt'):
        assert (data/f).read_bytes() == (ref/'restore'/f).read_bytes()
    assert not (tmp/'analysis').exists()
    subprocess.run([sys.executable, '-B', HERE/'device-summary.py', data, tmp/'tables'],
                   check=True, stdout=sys.stderr)
    for name in ('runs', 'serials', 'commits', 'events', 'keys'):
        f = name+'.tsv'
        assert (tmp/'tables'/f).read_bytes() == (ref/f).read_bytes(), (part, f)
    sha = {n: h for h, n in (l.split() for l in (ref/'files.sha256').read_text().splitlines())}
    cases = ('base1', 'base2', 'forward', 'reverse', 'fast') if part == 'matrix' else ('life1', 'life2', 'keys1', 'keys2')
    runs = sorted(data.glob('*-run'))
    assert {d.name for d in runs} == {f'{a}-{c}-run' for a in 'AC' for c in cases}
    events, rows = [], []
    for d in runs:
        arm, case, _ = d.name.split('-')
        pid, exe, restarts, size = (d/'identity').read_text().split()
        assert (d/'done').exists() and (exe, restarts, size) == (sha[arm], '0', '595x244')
        with (d/'actions.tsv').open() as f:
            actions = list(csv.DictReader(f, delimiter='\t'))
        assert all((a['rc'], a['scale'], a['pid']) == ('0', '3.199219', pid) for a in actions)
        journal = (d/'phoc.log').read_text()
        n = (2 if case == 'fast' else 3) if arm == 'A' and part == 'matrix' else 0
        assert journal.count(TIMEOUT) == journal.count(ASSERTION) == n
        events.extend(l for l in journal.splitlines() if TIMEOUT in l or ASSERTION in l)
        raw = (d/'osk.log').read_bytes()
        if part == 'matrix':
            seq = REVERSE if case in ('fast', 'reverse') else FORWARD
            assert [a['actual'] for a in actions if a['visible'] == 'true'] == seq
            assert len(actions) == journal.count('Modesetting with 1904x3040 @ 165.000 Hz') == 11
            assert (d/'layout.log').read_text().count('Configured osk') == 14
        if case.startswith('base'):
            assert b'ack_configure(' not in raw
            continue
        if b'ack_configure(' not in raw or b'"wp_presentation"' not in raw or b'wp_presentation#' in raw:
            raise ValueError(f'unexpected trace coverage: {d.name}')
        echoes = list(echo_rows(d, actions, raw))
        assert len(echoes) == (3 if part == 'matrix' else int(case.startswith('life')))
        rows.extend(echoes)
        if case.startswith('keys'):
            assert len(actions) == len(re.findall(rb'zwp_input_method_v2#\d+\.commit_string\("e"\)', raw)) == 8
            assert (d/'keys').read_text().splitlines() == [f'{i} {i} {i}' for i in range(1, 9)]
    whole = (data/'phoc.log').read_text().splitlines()
    assert sorted(events) == sorted(l for l in whole if 'Timeout (' in l or 'assertion ' in l)
    if part == 'life':
        assert len(re.findall(rb'zwp_text_input_v3#\d+\.commit_string\("e"\)', (data/'foot.log').read_bytes())) == 32
    assert not (tmp/'tables/restore/foot.log').exists()
    if part == 'matrix':
        negative_controls(tmp)
    print(f'{part}: 5 tables match; raw sha256={digest}', file=sys.stderr)
    return rows


if __name__ == '__main__':
    if not __debug__ or len(sys.argv) != 3:
        sys.exit('usage: python3 -B check-device-replay.py MATRIX_WINDOW LIFE_WINDOW (without -O)')
    result = []
    for part, path in zip(('matrix', 'life'), sys.argv[1:]):
        with tempfile.TemporaryDirectory(dir=path) as tmp:
            result.extend(check(part, Path(path), Path(tmp)))
    writer = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    writer.writerow('run step serial surface previous_buffer action_ack_us ack_release_us '
                    'ack_previous_done_us next ack_next_us first_attach ack_full_reattach_commit_us'.split())
    writer.writerows(result)
