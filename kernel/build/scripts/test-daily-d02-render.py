"""Render substep in the isolated H09 fixture. No real device commands."""
from pathlib import Path
import hashlib
import runpy

HERE = Path('/in/dpms')
# name, expected H09 rc, ordinary return count. Every row enters one RAM boot.
CASES = [('render-' + name, rc, 1, reboot) for name, rc, reboot in [
    ('short', 124, 1), ('put', 11, 1), ('nodes', 65, 1), ('boot', 65, 0),
    ('timeout', 124, 0), ('lost', 255, 0), ('busy', 124, 0), ('both', 17, 0),
    ('early', 17, 1), ('pid', 65, 0), ('reset', 1, 1), ('readback', 65, 0),
    ('receipt', 74, 1), ('get', 12, 1), ('truncated', 74, 1), ('consumer', 65, 1),
    ('replay', 74, 1), ('duplicate', 74, 1), ('missing', 74, 1), ('wrong', 74, 1),
    ('frame', 74, 1), ('hash', 74, 1), ('link', 74, 1), ('size', 74, 1),
    ('part', 74, 1), ('gap', 1, 1), ('clock', 1, 1),
]]
FAKE = {'render-early': 'early', 'render-both': 'early', 'render-pid': 'leftover',
        'render-reset': 'late-reset'}


def setup(tmp, uts, case, fake):
    test = runpy.run_path(str(HERE / 'test-d02-render.py'))
    stub = tmp / 'bin/setpriv'
    stub.parent.mkdir()
    stub.write_text(test['UI'])
    stub.chmod(0o700)
    source = test['collector'](fake, guarded=True).replace('echo mock;', 'echo ' + uts + ';')
    if case == 'render-part':
        # Simulate a broken copy after the header, not a dmesg error.
        source = source.replace('cat "render/$2.raw"', '[ "$2" != after ] && cat "render/$2.raw"')
    if case == 'render-boot':
        source += '\necho other >proc/sys/kernel/random/boot_id\n'
    if case == 'render-link':
        # A plain filename with two hard links is not a regular single-owner member.
        source += '\nln render/egl.log render/replacement && mv render/replacement render/vk.log\n'
    if case == 'render-size':
        source += '\ntruncate -s 16777217 render/vk.log\n'
    (tmp / 'd02-render-capture.sh').write_text(source)


def alter(tmp, receipt, case):
    """Recompute the outer digest so these reach the independent frame parser."""
    if case == 'render-receipt':
        return receipt.replace(str(tmp), str(tmp) + 'x')
    if case not in ('render-replay', 'render-duplicate', 'render-missing', 'render-wrong',
                    'render-frame', 'render-hash'):
        return receipt
    packet = tmp / 'render.pack'
    data = packet.read_bytes()
    header, rest = data.split(b'\n', 1)
    frame, body = rest.split(b'\n', 1)
    assert frame.startswith(b'F after.log ')
    length = int(frame.split()[2])
    first = frame + b'\n' + body[:length]
    if case == 'render-replay':
        data = data.replace(str(tmp).encode(), b'/tmp/d02-dpms.oldcapture', 1)
    if case == 'render-duplicate':
        data = data.replace(first, first + first, 1).replace(b'END 23\n', b'END 24\n')
    if case == 'render-missing':
        data = data.replace(first, b'', 1).replace(b'END 23\n', b'END 22\n')
    if case == 'render-wrong':
        data = data.replace(b'F after.log ', b'F capture.rc ', 1)
    if case == 'render-frame':
        data = data.replace(b'F after.log ', b'L after.log ', 1)
    if case == 'render-hash':
        data = data.replace(b'AFTER ', b'after ', 1)
    packet.write_bytes(data)
    return f'{header.decode()} {len(data)} {hashlib.sha256(data).hexdigest()}'


def verify(key, env, ops, events, must):
    w = Path(env['W']) / 'round-1/candidate'
    e = Path(env['E']) / 'round-1/candidate'
    tmp = Path((w / 'remote').read_text().split()[1])
    case = key.removeprefix('render-')
    early = case in ('short', 'put', 'nodes')
    fetched = not early and case not in ('lost', 'timeout', 'busy', 'boot', 'link', 'size', 'receipt')
    isolated = case in ('lost', 'timeout', 'busy', 'boot', 'both', 'pid', 'readback')
    dpms = case in ('ok', 'clock', 'gap', 'readback')
    actions = [a[1].split('guard.sh ')[1].split()[0] for a in ops if a[0] == 'ssh' and 'guard.sh ' in a[1]]
    expected = ['inventory'] + ['render'] * (not early) + ['brightness', 'touch', 'capture'] * dpms + ['restore'] * (case != 'lost')
    must(actions == expected, 'render-order')
    gets = [a for a in ops if a[0] == 'get']
    must(len(gets) == int(fetched) + 4 * dpms and (not fetched or gets[0][1] == str(tmp / 'render.pack')),
         'one-render-get')
    must(tmp.exists() == isolated, 'render-cleanup')
    if isolated and case != 'lost':
        must('D02 cleanup unconfirmed; quarantine' in events, 'render-quarantine')
    if case in ('busy', 'both'):
        first = 124 if case == 'busy' else 17
        must(f'exit\t{first}\trestore\t75' in events, 'render-lock-and-first-error')
    if case == 'pid':
        must((tmp / 'render.active').exists() and not (tmp / 'render.done').exists(), 'lingering-load')
    if early:
        must(not (w / 'started').exists(), 'no-producer')
        return
    if not isolated and not dpms:
        must((w / 'restore.log').read_text() == 'restore=card1-DSI-1 aw99706-backlight On 0 renderD129 913 913\nremoved\n',
             'render-on-readback')
    must((e / 'renderer.txt').exists() == dpms, 'no-false-render-verdict')
    if dpms:
        report = (e / 'renderer.txt').read_text()
        must(report.startswith('OFFLINE_ONLY ') and report.count('span=60s') == 2 and
             report == (w / 'render.verdict').read_text(), 'render-verdict')
        must(len(list((w / 'render').iterdir())) == 24 and (w / 'render/capture.rc').read_text() == '0\n',
             '23-plus-external-rc')
        must(hashlib.sha256((w / 'render.pack').read_bytes()).hexdigest() ==
             (w / 'render.receipt').read_text().split()[-1], 'render-sha')
        if case in ('clock', 'gap'):
            reason = 'GPU review' if case == 'gap' else 'discontinuity'
            must(reason in (w / 'verdict').read_text(), 'render-dpms-continuity')
        return
    reasons = {'replay': 'packet window', 'duplicate': 'duplicate member', 'missing': 'incomplete packet',
               'wrong': 'unexpected member', 'frame': 'packet end', 'hash': 'member digest',
               'truncated': 'packet receipt', 'reset': 'GPU review after.log:6'}
    if case in reasons:
        must(reasons[case] in (w / 'render.verdict').read_text(), 'reject-reason')
    if case in ('early', 'both'):
        must((w / 'render/capture.rc').read_text() == '17\n' and (w / 'render/after.raw').exists() and
             'rc=10' in (w / 'render/after.log').read_text(), 'render-first-error')
    if case == 'part':
        must((w / 'render/after.part').exists() and (w / 'render/after.raw').exists() and
             not (w / 'render/after.log').exists(), 'render-unfinished-read')
    if case in ('get', 'consumer'):
        must(not (w / 'render.verdict').exists(), 'skip-consumer')
    if case not in ('early', 'both', 'part', 'reset', 'pid'):
        must([p.name for p in (w / 'render').iterdir()] == ['capture.rc'] and
             (w / 'render.pack.download').exists() == fetched and not (w / 'render.pack').exists(),
             'no-unpack')
