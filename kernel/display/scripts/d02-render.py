#!/usr/bin/env python3
"""Offline D02 rendering evidence. Never launch a workload or sign off a card."""
import argparse
from decimal import Decimal
import hashlib
from pathlib import Path
import re
import runpy
import sys

# Same literal LF and kernel-ring rules as the adjacent DPMS step. Both
# consumers must be pinned by the window, not supplied by the evidence bundle.
DPMS = runpy.run_path(str(Path(__file__).resolve().with_name('d02-dpms.py')))
require, lines = DPMS['require'], DPMS['lines']
TIME = DPMS['TIME']
INT = r'[1-9][0-9]*'
ADRENO = r'Adreno \(TM\) 830(?:v1)?'
WATCH = {**DPMS['WATCH'], 'GPU': DPMS['GPU_WATCH']}


def unique(records, pattern, label):
    matches = [m for line in records if (m := re.fullmatch(pattern, line))]
    require(len(matches) == 1, f'{label}: expected one, got {len(matches)}')
    return matches[0][1]


def renderer(root, output):
    panel = []
    selected = False
    for line in lines(root / 'panel.log'):
        if line and not line[0].isspace():
            selected = line.split()[0] == output
        if selected:
            panel.append(line)
    current = [s.strip() for s in panel if 'current' in s]
    require(len(current) == 1 and re.fullmatch(r'1904x3040 px, [1-9]\d*(?:\.\d+)? Hz '
            r'\((?:preferred, )?current\)', current[0]), 'unexpected current DSI mode')
    egl = lines(root / 'eglinfo.log')
    require([s for s in egl if s.endswith(' platform:')] == ['Wayland platform:'],
            'expected only the Wayland platform')
    name = unique(egl[egl.index('Wayland platform:') + 1:], r'OpenGL ES profile renderer: (.*)', 'EGL')
    require(re.fullmatch(ADRENO, name), f'EGL renderer: {name}')
    vk = lines(root / 'vkinfo.log')
    require(vk.count('GPU0:') == 1, 'missing or duplicate GPU0')
    start = vk.index('GPU0:') + 1
    end = next((i for i in range(start, len(vk)) if re.fullmatch(r'GPU\d+:', vk[i])), len(vk))
    for key, want in [('deviceName', name), ('driverName', 'turnip Mesa driver')]:
        got = unique(vk[start:end], rf'\s*{key}\s*=\s*(.*)', f'GPU0 {key}')
        require(got == want, f'GPU0 {key}: {got}')
    gear = lines(root / 'egl.log')
    require(unique(gear, 'EGL_VERSION = (.*)', 'gears EGL') == '1.5', 'gears EGL version')
    stats = [re.fullmatch(rf'({INT}) frames in +({TIME}) seconds = +({TIME}) FPS', s)
             for s in gear if 'frames in' in s]
    require(len(stats) >= 10 and all(m and Decimal(m[2]) > 0 and Decimal(m[3]) > 0 for m in stats),
            'gears: insufficient FPS evidence')
    cube = lines(root / 'vk.log')
    choice = unique(cube, 'Selected GPU (.*)', 'vkcube')
    require(choice == f'0: {name}, type: IntegratedGpu', f'vkcube selected {choice}')
    require(all(s == 'Selected WSI platform: wayland' for s in cube if s.startswith('Selected WSI')),
            'vkcube WSI')
    for s in gear + cube:
        require(not re.search(r'llvmpipe|lavapipe|swrast|error|failed|device.lost|timed out', s, re.I),
                f'workload diagnostic: {s}')
    return f'Wayland {output}: {current[0]}\nEGL ES / Vulkan GPU0 (Turnip): {name}'


def fdinfo(path):
    raw = lines(path)

    def field(key):
        return unique(raw, key + r':\s*(.*)', f'{path.name} {key}')

    require(field('drm-driver') == 'msm', f'{path.name} not msm')
    client, ns, cycles = field('drm-client-id'), field('drm-engine-gpu'), field('drm-cycles-gpu')
    require(re.fullmatch(INT, client) and re.fullmatch(INT + ' ns', ns) and re.fullmatch(INT, cycles),
            f'{path.name} malformed or idle')
    return client, int(ns[:-3]), int(cycles)


def samples(root, take, api, earliest, used, uid, render):
    exe, command = {
        'egl': ('es2gears_wayland.aarch64-linux-gnu', 'es2gears_wayland'),
        'vk': ('vkcube', 'vkcube --wsi wayland --gpu_number 0 --width 480 --height 320'),
    }[api]
    take(f'START {api} /usr/bin/' + re.escape(exe))
    pid, = take(fr'PROCESS {api} {INT} ({INT}) {uid} /usr/bin/{re.escape(exe)} {command}')
    for i in range(7):
        row = take(fr'SAMPLE {api} {i} ({TIME}) ({TIME}) ' + ' '.join([f'({INT})'] * 6) +
                   f' /dev/dri/{render}')
        begin, end = map(Decimal, row[:2])
        task = row[2:6]  # pid, start ticks, fd number, DRM client id
        require(task[0] == pid, f'{api} process mismatch')
        ns, cycles = map(int, row[6:])
        label = f'{api} sample {i}'
        require(earliest <= begin <= end <= begin + 1, f'{label} sample time')
        require(fdinfo(root / f'{api}-{i}.fdinfo') == (task[3], ns, cycles), f'{label} fdinfo')
        if i == 0:
            require(task[:2] not in used and task[3] not in used, 'reused renderer or DRM client')
            used.update((task[:2], task[3]))
            first, first_ns, first_cycles, pinned = end, ns, cycles, task
        else:
            require(task == pinned, f'{label} task/client changed')
            require(10 <= begin - previous <= 13, f'{label} gap')
            require(ns > prev_ns and cycles > prev_cycles, f'{label} GPU stalled')
        previous, prev_ns, prev_cycles = end, ns, cycles
    take(f'STOP {api} 7 0 143')
    duration = begin - first
    require(duration >= 60, f'{api} short interval')
    return end, (f'{api} pid={task[0]} fd={task[2]} msm_client={task[3]} samples=7 '
                 f'span={duration}s engine_delta={ns-first_ns}ns cycles_delta={cycles-first_cycles} '
                 'TERM=143')


def verify(root, uts, boot, connector, backlight, render):
    require(re.fullmatch(DPMS['BOOT'], boot) and int(boot.replace('-', ''), 16), 'invalid boot')
    require(re.fullmatch(r'card[0-9]+-DSI-[0-9]+', connector) and re.fullmatch(r'renderD[0-9]+', render)
            and re.fullmatch(r'[\w.:-]+', backlight) and re.fullmatch(r'\S+', uts), 'invalid identity')
    require(lines(root / 'capture.rc') == ['0'], 'capture.rc')
    stream = iter(enumerate(lines(root / 'run.log'), 1))

    def take(pattern):
        number, s = next(stream, ('EOF', ''))
        match = re.fullmatch(pattern, s)
        require(match, f'run.log:{number} expected {pattern.split()[0]}')
        return match.groups()

    expected = ' '.join((uts, boot, connector, backlight, render))
    owner, uid = take('WINDOW ' + re.escape(expected) + fr' ({INT}) ({INT}) {INT}')
    start = Decimal(take(fr'BEGIN ({TIME})')[0])
    output = connector.split('-', 1)[1]
    session = lines(root / 'session.log')
    require(session[:2] == [f'UNAME={uts}', f'BOOT_ID={boot}'] and len(session) == 11 and
            re.fullmatch(fr'UPTIME_BEFORE={TIME}', session[2]) and
            session[3:] == [f'CONN={output}', f'DRM_CONNECTOR={connector}', f'BACKLIGHT={backlight}',
                            'DPMS_BEFORE=On', 'BL_POWER_BEFORE=0', f'PHOC_PID={owner}',
                            'WAYLAND_DISPLAY=wayland-0', 'GET_ACTIVE=(false,)'], 'wrong session')
    when = Decimal(session[2].split('=')[1])
    require(start <= when, 'session precedes capture')
    for name in ('panel', 'eglinfo', 'vkinfo'):
        take(f'QUERY {name} 0')
    used = set()
    when, egl = samples(root, take, 'egl', when, used, uid, render)
    when, vk = samples(root, take, 'vk', when, used, uid, render)
    end = Decimal(take(fr'END ({TIME}) 0')[0])
    take('DONE')
    require(next(stream, None) is None and when <= end, 'bad capture end')
    before_id, left, before = DPMS['snapshot'](root / 'before.log', 'BEFORE')
    after_id, right, after = DPMS['snapshot'](root / 'after.log', 'AFTER')
    require(before_id == boot == after_id and left <= start and end <= right, 'boot or coverage mismatch')
    require(after[:len(before)] == before, 'kernel prefix lost or changed')
    delta = after[len(before):]
    for number, line in enumerate(delta, len(before) + 2):
        for key, pattern in WATCH.items():
            require(not re.search(pattern, line, re.I), f'{key} review after.log:{number}')
    return (f'OFFLINE_ONLY {uts} {render}\n{renderer(root, output)}\n{egl}\n{vk}\n'
            f'dmesg delta_lines={len(delta)} new_watch_hits=0\n')


LOGS = 'run session panel eglinfo vkinfo egl vk before after'.split()
MEMBERS = {f'{name}.log' for name in LOGS} | {
    f'{api}-{n}.fdinfo' for api in ('egl', 'vk') for n in range(7)}
PARTIAL = {f'{name}.{ext}' for name in ('before', 'after') for ext in ('raw', 'part')}
MAX_BODY = 32 << 20
MAX_PACKET = MAX_BODY + 4096


def frames(data, header, failed):
    """D02R1: only length-framed plain files; no links, paths or compression."""
    require(data.startswith(header + b'\n'), 'packet window')
    offset = len(header) + 1
    result = {}
    total = 0
    while data.startswith(b'F ', offset):
        end = data.find(b'\n', offset, offset + 128)
        require(end >= 0, 'packet frame')
        m = re.fullmatch(rb'F ([a-z0-9.-]+) (0|[1-9][0-9]{0,7}) ([0-9a-f]{64})', data[offset:end])
        require(m, 'packet frame')
        name, size = m[1].decode('ascii'), int(m[2])
        require(name in MEMBERS or failed and name in PARTIAL, 'unexpected member')
        require(name not in result, 'duplicate member')
        total += size
        offset = end + 1 + size
        require(size <= 16 << 20 and total <= MAX_BODY and offset <= len(data), 'member size')
        body = data[end + 1:offset]
        require(hashlib.sha256(body).hexdigest().encode() == m[3], 'member digest')
        result[name] = body
    require(data[offset:] == f'END {len(result)}\n'.encode(), 'packet end or count')
    require(failed or result.keys() == MEMBERS, 'incomplete packet')
    return result


def receive(root, remote, window):
    # Neither the per-run nonce (remote mktemp) nor capture.rc comes from the
    # packet. Keep invalid downloads intact and never unpack a partial stream.
    require(re.fullmatch(r'/tmp/d02-dpms\.[a-zA-Z0-9]{10}', remote), 'invalid packet source')
    published = root.parent / 'render.pack'
    require(not published.exists() and not published.is_symlink() and not root.is_symlink() and
            {p.name for p in root.iterdir()} == {'capture.rc'}, 'not a fresh destination')
    status = (root / 'capture.rc').read_bytes()
    require(re.fullmatch(rb'(0|[1-9][0-9]{0,2})\n', status) and int(status) <= 255, 'capture.rc')
    header = ' '.join(('D02R1', remote, *window, str(int(status)))).encode()
    packet = root.parent / 'render.pack.download'
    require(not packet.is_symlink() and packet.is_file() and packet.stat().st_size <= MAX_PACKET,
            'packet size or type')
    data = packet.read_bytes()
    receipt = header + f' {len(data)} {hashlib.sha256(data).hexdigest()}\n'.encode()
    require((root.parent / 'render.receipt').read_bytes() == receipt, 'packet receipt')
    members = frames(data, header, int(status) != 0)
    for name, body in members.items():
        with (root / name).open('xb') as out:
            out.write(body)
    packet.rename(published)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('bundle', type=Path)
    parser.add_argument('--packet-from', help='unpack one download bound to this remote directory')
    parser.add_argument('--out', type=Path, help='new renderer.txt, default BUNDLE/renderer.txt')
    for key in ('uts', 'boot-id', 'connector', 'backlight', 'render'):
        parser.add_argument('--' + key, required=True, help='expected from independent window inventory')
    args = parser.parse_args()
    window = (args.uts, args.boot_id, args.connector, args.backlight, args.render)
    if args.packet_from is not None:
        try:
            receive(args.bundle, args.packet_from, window)
        except (OSError, ValueError) as exc:
            print('REJECT', exc, file=sys.stderr)
            return 74
    try:
        report = verify(args.bundle, *window)
    except ValueError as exc:
        print('REJECT', exc, file=sys.stderr)
        return 1
    try:
        with (args.out or args.bundle / 'renderer.txt').open('x', encoding='utf-8') as out:
            out.write(report)
    except OSError as exc:
        print('renderer.txt:', exc, file=sys.stderr)
        return 2
    print(report, end='')
    return 0


if __name__ == '__main__':
    sys.exit(main())
