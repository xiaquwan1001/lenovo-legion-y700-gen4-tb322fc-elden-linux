#!/usr/bin/env python3
"""Iris 90-frame regression. Offline replay by default; --live requires a leased vk212."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
CTL = ROOT / 'device/scripts/device-ctl'
UTS = '7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb'
FW = 'qcom/vpu/vpu35_p4.mbn'
CODECS = ('h264', 'hevc')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def firmware_hash():
    rows = (ROOT / 'device/versions/firmware-manifest.tsv').read_text().splitlines()
    digest, = [row.split('\t')[1] for row in rows if row.startswith(FW + '\t')]
    require(re.fullmatch('[0-9a-f]{64}', digest), 'bad firmware manifest')
    return digest


def check_stage(text, stage, initial=None):
    state = text.splitlines()[:6]
    require(len(state) == 6 and state[:3] == [UTS, 'forky/sid', 'Active slot: _b'] and
            re.fullmatch(r'[0-9a-f]{64}  /proc/sys/kernel/random/boot_id', state[3]) and
            state[4] == f'{firmware_hash()}  /lib/firmware/{FW}' and
            re.fullmatch(r'desktop_uid=[1-9]\d* iris_refs=0 pstore=empty', state[5]),
            f'{stage}: unexpected kernel/root/slot/firmware/desktop')
    require(initial is None or state == initial, f'{stage}: state changed')
    require(re.fullmatch(fr'stage={stage} dmesg_lines=[1-9]\d* errors=0 prefix=intact state=unchanged',
                         text.splitlines()[-1]), f'{stage}: missing clean dmesg + restore')
    return state


def check_info(text):
    state = check_stage(text, 'info')
    require(text.splitlines()[6] == 'aa00000.video-codec driver=qcom-iris compatible=qcom,sm8750-iris '
                                    'status=okay firmware-name=absent', 'unexpected vk212 DT/driver')
    for key, value in [('Driver name', 'iris_driver'), ('Card type', 'Iris Decoder'),
                       ('Type', 'Video Capture Multiplanar')]:
        require(re.findall(fr'^\s*{key}\s*:\s*(.+)$', text, re.M) == [value], f'A0: {key}')
    formats = re.findall(r"^\s*\[\d+\]:\s*'([^']+)'", text, re.M)
    require(sorted(formats) == ['NV12', 'P010', 'Q08C', 'Q10C'], f'A0: capture {formats}')
    return state


def frames(text, codec, mode):
    header, data = text.split(f'--- {mode} framemd5 ---\n')
    _, log = header.split(f'--- {mode} stderr ---\n')
    data, _ = data.split(f'--- {mode} rc=0 ---\n')
    tag = f'{codec}/{mode}'
    require(not re.search(r'decode error|corrupt decoded frame|fallback|falling back|'
                          r"can't configure decoder|failed to configure", log, re.I), f'{tag}: A2')
    require(re.findall(r"Input #0, .+?, from '([^']+)':", log) == [codec + '.mp4'],
            f'{tag}: wrong input file')
    decoder = codec + '_v4l2m2m'
    if mode == 'hw':
        require(re.findall(r'Using device (\S+)', log) == ['/dev/video17'] and
                f"[{decoder}] driver 'iris_driver' on card 'Iris Decoder'" in log and
                f'[{decoder}] Using device /dev/video17\n' in log and
                f'[{decoder}] requesting formats: output={codec.upper()}/none capture=NV12/yuv420p' in log,
                f'{tag}: no matching Iris device')
    else:
        require('v4l2m2m' not in log and 'Using device' not in log, f'{tag}: not software')
    source = decoder if mode == 'hw' else 'native'
    mapping = f'({codec} ({source}) -> rawvideo (native))'
    require(re.findall(r'^ +Stream #0:0 -> #0:0 (.*)$', log, re.M) == [mapping] and
            re.search(r'Video: rawvideo .*yuv420p\b.*640x480', log), f'{tag}: stream mapping')
    for field in ('#hash: MD5', '#dimensions 0: 640x480', '#tb 0: 1/30'):
        require(data.splitlines().count(field) == 1, f'{tag}: {field}')
    hashes = []
    for row in data.splitlines():
        if row.startswith('#'):
            continue
        fields = [s.strip() for s in row.split(',')]
        n = str(len(hashes))
        require(fields[:-1] == ['0', n, n, '1', '460800'] and
                re.fullmatch('[0-9a-f]{32}', fields[-1]), f'{tag}: invalid frame {n}: {row}')
        hashes.append(fields[-1])
    require(len(hashes) == 90, f'{tag}: A1: got {len(hashes)} frames')
    return hashes


def check_pair(text, codec, initial, digest):
    check_stage(text, codec, initial)
    require(text.splitlines()[6] == f'{digest}  {codec}.mp4', f'{codec}: wrong input')
    sw, hw = (frames(text, codec, mode) for mode in ('sw', 'hw'))
    require(len(set(sw)) == 90, f'{codec}: repeated frames in moving testsrc')
    diff = [i for i in range(90) if sw[i] != hw[i]]
    require(not diff, f'{codec}: A3 mismatched frames {diff}')
    return f'{codec}\t/dev/video17\t90\t90\t0\t{digest}'


def ctl(*args, save=None):
    p = subprocess.run([CTL, *args], stdout=subprocess.PIPE, text=True, env=dict(os.environ, S_TIMEOUT='85'))
    if save:
        # FFmpeg prefixes include process pointers, not decoder identity.
        p.stdout = re.sub(r' @ 0x[0-9a-f]+\]', ']', p.stdout)
        p.stdout = re.sub(r'[ \t]+$', '', p.stdout, flags=re.M)
        save.write_text(p.stdout)
    p.check_returncode()
    return p.stdout


def who():
    status = ctl('who')
    require(f'在线（Linux）  内核={UTS}  host=elden\n' in status and
            'active槽 : _b ' in status, 'device-ctl who: expected production Linux _b')


def encode(codec, path):
    opts = (['libx264', '-profile:v', 'high'] if codec == 'h264' else
            ['libx265', '-x265-params', 'pools=none:frame-threads=1:log-level=error'])
    subprocess.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-f', 'lavfi', '-i',
                    'testsrc=size=640x480:rate=30', '-frames:v', '90', '-pix_fmt', 'yuv420p',
                    '-threads', '2', '-c:v', *opts, path], check=True, timeout=45)
    return hashlib.sha256(path.read_bytes()).hexdigest()


def live(out):
    env = os.environ
    require(env.get('DEV_LEASE_MODE') == 'exclusive' and env.get('DEVICE_LOCK_HELD') == '1' and
            env.get('DEV_LEASE_SERIAL') == subprocess.check_output(
                ['dev-lease', 'serial', 'elden'], text=True).strip(), 'need exclusive elden lease + bridge')
    require(os.path.samefile('/proc/self/fd/9', env['DEVICE_LOCK']), 'bridge fd mismatch')
    require(not env.get('TAB') and not env.get('TABLET'), 'use default device-ctl NCM target')
    out.mkdir(parents=True)
    with tempfile.TemporaryDirectory() as work:
        clips = {c: Path(work) / f'{c}.mp4' for c in CODECS}
        sums = {c: encode(c, clip) for c, clip in clips.items()}
        (out / 'inputs.txt').write_text(''.join(f'{sums[c]}  {c}.mp4\n' for c in CODECS))
        who()
        boot = ctl('ssh', 'sha256sum /proc/sys/kernel/random/boot_id')
        require(re.fullmatch(r'[a-f0-9]{64}  /proc/sys/kernel/random/boot_id\n', boot), 'boot_id')
        remote = ctl('ssh', 'mktemp -d /tmp/elden-iris.XXXXXXXX').strip()
        require(re.fullmatch(r'/tmp/elden-iris\.[A-Za-z0-9]{8}', remote), 'unsafe scratch path')
        # Keep the probe's output even when a stage fails. Device-side writes
        # are confined to this run's private tmpfs directory.
        print(f'Iris scratch: {remote}', file=sys.stderr)
        probe = f'{remote}/iris-probe.sh'
        try:
            ctl('put', HERE / 'iris-probe.sh', probe, '--mode', '600')
            info = ctl('ssh', shlex.join(['sh', probe, 'info', UTS, firmware_hash()]), save=out / 'info.txt')
            initial = check_info(info)
            require(initial[3] == boot.strip(), 'boot changed')
            for c in CODECS:
                ctl('put', clips[c], f'{remote}/{c}.mp4', '--mode', '644')
                text = ctl('ssh', f'sh {probe} {c}', save=out / f'{c}.txt')
                check_pair(text, c, initial, sums[c])  # stop before the next codec on failure
        finally:
            who()
            require(ctl('ssh', 'sha256sum /proc/sys/kernel/random/boot_id') == boot, 'boot changed; stop')
            ctl('ssh', f'if test -f {probe}; then sh {probe} clean; else rmdir {remote}; fi && test ! -e {remote}')
            who()
            require(ctl('ssh', 'sha256sum /proc/sys/kernel/random/boot_id') == boot, 'boot changed at exit')
        (out / 'restore.txt').write_text('who=linux_b same_boot=yes scratch=absent\n')


def replay(out):
    initial = check_info((out / 'info.txt').read_text())
    sums = (out / 'inputs.txt').read_text().splitlines()
    require(len(sums) == 2, 'need both source digests')
    rows = ['codec\tdevice\tsw\thw\tmismatch\tinput_sha256']
    for c, line in zip(CODECS, sums):
        require(re.fullmatch(fr'[a-f0-9]{{64}}  {c}\.mp4', line), 'input digest')
        rows.append(check_pair((out / f'{c}.txt').read_text(), c, initial, line[:64]))
    require((out / 'restore.txt').read_text() == 'who=linux_b same_boot=yes scratch=absent\n', 'restore')
    return '\n'.join(rows) + '\n'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--live', action='store_true', help='new directory only; run QEMU first')
    args = parser.parse_args()
    try:
        if args.live:
            live(args.directory)
        sys.stdout.write(replay(args.directory))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f'FAIL: {error}')
