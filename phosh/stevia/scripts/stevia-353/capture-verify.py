#!/usr/bin/env python3
"""Host-only verification of the streaming capture tool's rotation metadata.

Starts an isolated headless Phoc (same workdir binaries used by the !353
fixture), runs phosh/scripts/tools/jitter-capture against its private socket,
rotates the single output through normal/90/180/270/normal and checks that
frames.tsv records per-frame transform, size and monotonic timestamps.  No
device access, no installation, no system files outside OUT.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
import time


def read_randr(qemu, wlr_randr, env):
    out = sp.check_output([*qemu, wlr_randr], env=env, text=True)
    vals = {}
    for line in out.splitlines():
        line = line.strip()
        if line.startswith('Transform:'):
            vals['transform'] = line.split(':', 1)[1].strip()
        elif line.startswith('Scale:'):
            vals['scale'] = line.split(':', 1)[1].strip()
        elif '(current)' in line:
            vals['mode'] = line.split()[0]
    return vals


def main():
    here = Path(__file__).resolve()
    root = here.parents[4]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path, help='stevia-353 workdir (phoc, wlr-randr, foot)')
    parser.add_argument('out', type=Path, help='new output directory')
    parser.add_argument('--capture', type=Path,
                        default=root / 'phosh/scripts/tools/jitter-capture')
    parser.add_argument('--duration', type=float, default=8.0)
    args = parser.parse_args()

    w = args.work.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    capture = args.capture.resolve()
    sysroot = os.environ.get('SYSROOT', '/opt/elden/arm64-sid')
    qemu = ['qemu-aarch64', '-L', sysroot]
    bindir = w / 'root/usr/bin'
    phoc = str(bindir / 'phoc')
    wlr_randr = str(bindir / 'wlr-randr')
    priv = Path(tempfile.mkdtemp(prefix='jcap-verify-'))
    try:
        (priv / 'phoc.ini').write_text(
            '[output:HEADLESS-1]\nmode=1904x3040\nscale=3.2\nphys_width=118\nphys_height=190\n')
        env = dict(PATH='/usr/bin:/bin', LANG='C.UTF-8', HOME=str(priv),
                   XDG_RUNTIME_DIR=str(priv), DBUS_SYSTEM_BUS_ADDRESS='unix:path=' + str(priv) + '/no-system',
                   GSETTINGS_BACKEND='keyfile', GIO_USE_VFS='local', NO_AT_BRIDGE='1',
                   WLR_RENDERER='pixman', XDG_DATA_DIRS=f'{w}/root/usr/share:{sysroot}/usr/share:/usr/share')
        phoc_env = dict(env, WLR_BACKENDS='headless', WLR_HEADLESS_OUTPUTS='1')
        phoc_log = open(out / 'phoc.log', 'wb')
        p = sp.Popen([*qemu, phoc, '--no-xwayland', '-v', '-C', str(priv / 'phoc.ini'),
                      '--socket', 'inner'], env=phoc_env, stdout=phoc_log, stderr=sp.STDOUT)
        try:
            for _ in range(150):
                if (priv / 'inner').is_socket():
                    break
                if p.poll() is not None:
                    raise RuntimeError('phoc exited before socket')
                time.sleep(.1)
            else:
                raise RuntimeError('no wayland socket')
            time.sleep(.5)
            renv = dict(env, WAYLAND_DISPLAY='inner')
            initial = read_randr(qemu, wlr_randr, renv)
            (out / 'initial.txt').write_text(repr(initial) + '\n')

            cap_dir = out / 'capture'
            cap_log = open(out / 'capture.log', 'wb')
            t0 = time.monotonic()
            cap = sp.Popen([str(capture), '--out-dir', str(cap_dir),
                            '--duration', str(args.duration), '--roi', '100,200,300,400',
                            '--sha', 'roi', '--dump', 'none'],
                           env=renv, stdout=cap_log, stderr=sp.STDOUT)
            time.sleep(1.2)
            with open(out / 'actions.tsv', 'w') as f:
                print('mono\trequest_realized\ttransform\tscale\tmode', file=f)
                for t in ('90', '180', '270', 'normal'):
                    r = sp.run([*qemu, wlr_randr, '--output', 'HEADLESS-1', '--transform', t],
                               env=renv, capture_output=True, text=True)
                    if r.returncode != 0:
                        raise RuntimeError(f'wlr-randr {t} failed: {r.stderr}')
                    now = time.monotonic()
                    rb = read_randr(qemu, wlr_randr, renv)
                    print(f'{now:.6f}\t{t}\t{rb.get("transform")}\t{rb.get("scale")}\t{rb.get("mode")}',
                          file=f, flush=True)
                    time.sleep(1.0)
            rc = cap.wait(timeout=args.duration + 15)
            cap_log.close()
            if rc != 0:
                raise RuntimeError(f'capture rc={rc}')

            # Negative: depth>1 must be rejected before connecting (protocol has one frame/session).
            neg = sp.run([str(capture), '--out-dir', str(out / 'negative-depth2'),
                          '--depth', '2', '--duration', '1'],
                         env=renv, capture_output=True, text=True)
            (out / 'negative-depth2.txt').write_text(
                f'rc={neg.returncode}\nstdout:\n{neg.stdout}\nstderr:\n{neg.stderr}\n')

            # Offline selftest output.
            st = sp.run([str(capture), '--selftest'], capture_output=True, text=True)
            (out / 'selftest.txt').write_text(st.stdout + st.stderr)
            if st.returncode != 0:
                raise RuntimeError('selftest failed')
        finally:
            if p.poll() is None:
                p.terminate()
                try:
                    p.wait(timeout=5)
                except sp.TimeoutExpired:
                    p.kill()
                    p.wait()
            phoc_log.close()
    finally:
        shutil.rmtree(priv, ignore_errors=True)

    lines = (out / 'capture' / 'frames.tsv').read_text().splitlines()
    header = lines[0].split('\t')
    rows = []
    for line in lines[1:]:
        if line.startswith('FAILED'):
            raise RuntimeError('capture failure: ' + line)
        rows.append(dict(zip(header, line.split('\t'))))
    if not rows:
        raise RuntimeError('no frames captured')
    transforms = [int(r['transform']) for r in rows]
    expect = [0, 1, 2, 3, 0]
    checks = {
        'header_has_transform': 'transform' in header,
        'transform_sequence': transforms == expect,
        'all_size_1904x3040': all(r['w'] == '1904' and r['h'] == '3040' for r in rows),
        'all_roi_raw_fixed': all(r['roi_xywh'] == '100,200,300,400' for r in rows),
        'monotonic_present': all(float(rows[i]['t_present']) <= float(rows[i + 1]['t_present'])
                                 for i in range(len(rows) - 1)),
        'present_within_req_ready': all(
            float(r['t_req']) - 0.05 <= float(r['t_present']) <= float(r['t_ready']) + 0.05
            for r in rows),
        'negative_depth2_rejected': neg.returncode == 2 and '只支持 1' in neg.stderr,
    }
    meta = (out / 'capture' / 'capture-meta.tsv').read_text()
    (out / 'summary.txt').write_text('\n'.join(f'{k}={int(v)}' for k, v in checks.items()) + '\n')
    print('\n'.join(f'{k}={int(v)}' for k, v in checks.items()))
    print(f'frames={len(rows)} transforms={transforms} t_start={meta.splitlines()[0]}')
    return 0 if all(checks.values()) else 1


if __name__ == '__main__':
    sys.exit(main())
