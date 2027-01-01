#!/usr/bin/env python3
"""Run remapped D02 renderer, GNU timeout and offline verifier without a device."""
from pathlib import Path
import runpy
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
F = runpy.run_path(str(HERE / 'test-g1-22-dpms.py'))
CONSUMER = HERE / 'd02-render.py'
VERIFY = runpy.run_path(str(CONSUMER))['verify']
BOOT = '11111111-2222-4333-8444-555555555555'
WINDOW = ('mock', BOOT, 'card1-DSI-1', 'panel', 'renderD129')
GNU = shutil.which('gnutimeout') or shutil.which('timeout')

# Only the held child's identity is supplied. No real device, process list,
# Wayland, kernel or graphics stack. sleep advances the synthetic uptime.
STUBS = r'''
pwd() { echo /tmp/d02-render.0123456789; }
cd() { [ "$1" = ./run/user/1009 ]; }
stat() { echo 0:700; }
uname() { echo mock; }
qbootctl() {
    echo 'Active slot: _b'
    if [ "$CASE" = slot-rc ]; then return 9; fi
}
dmesg() {
    echo '[    1.000000] old GMU firmware fault'
    echo
    echo '[    2.000000] ready'
    if [ -e render/run.log ] && grep -q '^END ' render/run.log; then
        echo '[  122.000000] marker'
        case "$CASE" in
            late-reset) echo '[  172.000000] msm: hangcheck recover!' ;;
            post-rc|early) return 10 ;;
        esac
    elif [ "$CASE" = pre-rc ]; then return 7; fi
    return 0
}
ps() {
    case "$*" in
        '-eo comm') echo phoc ;;
        '-eo pid=,uid=,gid=,comm=')
            if [ "$CASE" = restart ] && [ -e child.egl ]; then echo '321 1009 1110 phoc'; else echo '234 1009 1110 phoc'; fi ;;
        '-eo pid=,ppid=,uid=') cat "child.$name" ;;
        *) exit 98 ;;
    esac
}
readlink() {
    case "$1" in
        ./proc/*/exe) if [ "$CASE" = wrong-exe ]; then echo /usr/bin/other; else echo "$exe"; fi ;;
        ./proc/*/fd/8) if [ "$CASE" = wrong-node ]; then echo /dev/dri/renderD128; else echo /dev/dri/renderD129; fi ;;
        *) return 1 ;;
    esac
}
clock=42
sleep() {
    turn=0
    while [ ! -s "child.$name" ] && [ "$turn" -lt 100 ]; do
        /bin/sleep .01
        turn=$((turn+1))
    done
    mkdir -p "proc/$watch"
    echo "$watch (timeout) S $$" >"proc/$watch/stat"
    case "$CASE:$i" in
        early:0|zero:0) /bin/sleep .05; return 0 ;;
        deadline:0) /bin/sleep 1.2; return 0 ;;
        cancel:1) kill -TERM "$$"; return 0 ;;
    esac
    read -r p parent user <"child.$name" || return 97
    [ "$parent:$user" = "$watch:1009" ] || return 96
    clock=$((clock+$1))
    echo "$clock 0" >proc/uptime
    mkdir -p "proc/$p/fd" "proc/$p/fdinfo"
    echo "$p (load) S $parent 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 120" >"proc/$p/stat"
    if [ "$CASE" = wrong-wsi ]; then
        printf 'wrong\0' >"proc/$p/cmdline"
    else
        printf '%s\0' $expected >"proc/$p/cmdline"
    fi
    touch "proc/$p/fd/6" "proc/$p/fd/8"
    if [ "$name" = egl ]; then client=42; else client=73; fi
    j=$((i+1))
    case "$CASE:$name:$i" in
        switched:vk:4) client=74 ;;
        stalled:egl:2) j=2 ;;
        idle:egl:0) j=0 ;;
        panel-off:egl:2) echo Off > "$PANEL" ;;
    esac
    printf 'pos:\t0\ndrm-driver:\tmsm\ndrm-client-id:\t%s\ndrm-engine-gpu:\t%s ns\ndrm-cycles-gpu:\t%s\n' \
        "$client" "$((j*24000))" "$((j*1500))" >"proc/$p/fdinfo/8"
}
'''
# This is the sole executable found as setpriv in the test PATH. All claims
# about argument order refer to the actual arguments passed through timeout.
UI = r'''#!/bin/sh
set -eu
[ "$1 $2 $3 $4 $5 $6" = '--reuid=1009 --regid=1110 --init-groups env -i PATH=/usr/bin:/bin' ] || exit 98
shift 6
[ "$1 $2 $3 $4 $5 $6" = 'LC_ALL=C HOME=./run/user/1009 XDG_RUNTIME_DIR=./run/user/1009 DBUS_SESSION_BUS_ADDRESS=unix:path=./run/user/1009/bus WAYLAND_DISPLAY=wayland-0 MESA_SHADER_CACHE_DISABLE=true' ] || exit 98
shift 6
echo "$*" >>argv
case "$*" in
    wlr-randr) printf 'DSI-1 "panel"\n  Enabled: yes\n  Modes:\n    1904x3040 px, 165.000000 Hz (preferred, current)\n'; exit 0 ;;
    'eglinfo -B -p wayland')
        echo 'Wayland platform:'
        if [ "$CASE" = sw-egl ]; then echo 'OpenGL ES profile renderer: llvmpipe'; else echo 'OpenGL ES profile renderer: Adreno (TM) 830v1'; fi
        if [ "$CASE" = eglinfo-rc ]; then exit 2; fi; exit 0 ;;
    'vulkaninfo --summary')
        printf 'Devices:\n========\nGPU0:\n'
        if [ "$CASE" = sw-vk ]; then printf '\tdeviceName = llvmpipe\nGPU1:\n'; fi
        if [ "$CASE" = ambiguous ]; then echo '  deviceName = lavapipe'; fi
        printf '\tdeviceName         = Adreno (TM) 830v1\n\tdriverName         = turnip Mesa driver\nGPU1:\n\tdeviceName = llvmpipe\n'; exit 0 ;;
    'stdbuf -oL es2gears_wayland')
        name=egl
        echo 'EGL_VERSION = 1.5'
        j=0
        while [ "$j" -lt 12 ]; do echo '235 frames in 5.0 seconds = 46.859 FPS'; j=$((j+1)); done ;;
    'stdbuf -oL vkcube --wsi wayland --gpu_number 0 --width 480 --height 320')
        name=vk
        echo 'Selected GPU 0: Adreno (TM) 830v1, type: IntegratedGpu' >&2 ;;
    *) exit 98 ;;
esac
echo "$$ $PPID 1009" >"child.$name"
case "$CASE" in early) exit 17 ;; zero) exit 0 ;; esac
exec /bin/sleep 12
'''


def check(ok, *details):
    if not ok:
        raise AssertionError(details)


def mutations(root):
    # Keep all other evidence valid and vary a single independent source.
    cases = [
        ('capture.rc', '0', '124', 'capture.rc'), ('run.log', BOOT, 'other', 'WINDOW'),
        ('run.log', '--wsi wayland', '--wsi xlib', 'PROCESS'),
        ('run.log', '/dev/dri/renderD129', '/dev/dri/renderD128', 'SAMPLE'),
        ('run.log', 'QUERY vkinfo 0', 'QUERY vkinfo 124', 'QUERY'),
        ('run.log', 'STOP vk 7 0 143', 'STOP vk 7 0 124', 'STOP'),
        ('run.log', 'STOP egl 7 0 143', 'STOP egl 7 1 143', 'STOP'),
        ('run.log', 'SAMPLE egl 6 107 107', 'SAMPLE egl 6 106 106', 'gap'),
        ('run.log', 'SAMPLE vk 2', 'SAMPLE vk 3', 'SAMPLE'),
        ('run.log', ' 120 8 42 48000', ' 121 8 42 48000', 'task/client'),
        ('run.log', 'END 172', 'END 171', 'capture end'), ('run.log', 'DONE', 'DONE\nDONE', 'capture end'),
        ('session.log', 'PHOC_PID=234', 'PHOC_PID=999', 'session'),
        ('panel.log', 'DSI-1', 'DP-1', 'mode'), ('panel.log', '1904x3040', '800x600', 'mode'),
        ('eglinfo.log', 'Wayland', 'Surfaceless', 'Wayland'),
        ('eglinfo.log', 'Adreno (TM) 830v1', 'llvmpipe', 'EGL renderer'),
        ('eglinfo.log', '830v1', '8300', 'EGL renderer'),
        ('vkinfo.log', 'GPU0:', 'GPU2:', 'GPU0'), ('vkinfo.log', 'turnip Mesa driver', 'llvmpipe', 'driverName'),
        ('vkinfo.log', '830v1', '830', 'deviceName'),
        ('egl.log', '235 frames', '0 frames', 'FPS'), ('egl.log', '1.5', '1.4', 'EGL version'),
        ('vk.log', 'GPU 0:', 'GPU 1:', 'vkcube selected'),
        ('vk.log', 'Adreno (TM) 830v1', 'lavapipe', 'vkcube selected'),
        ('vk.log', 'Selected GPU', 'Selected WSI platform: xcb\nSelected GPU', 'WSI'),
        ('vk.log', 'Selected GPU', 'VK_ERROR_DEVICE_LOST\nSelected GPU', 'diagnostic'),
        ('egl-3.fdinfo', 'msm', 'msm-kms', 'not msm'),
        ('egl-4.fdinfo', '120000 ns', '120001 ns', 'fdinfo'),
        ('vk-1.fdinfo', '73', '73\ndrm-client-id:\t73', 'drm-client-id'),
        ('vk-6.fdinfo', '10500', '0', 'malformed'),
        ('before.log', 'uptime=42', 'uptime=43', 'coverage'),
        ('after.log', 'uptime=172', 'uptime=171', 'coverage'),
        ('after.log', 'ready', 'new', 'prefix'), ('after.log', BOOT, BOOT.replace('1', '2'), 'coverage'),
    ]
    for reason, text in [('GPU', 'GPU reset'), ('GPU', 'reset of Adreno'), ('GPU', 'GMU watchdog expired'),
                         ('GPU', 'GMU firmware initialization timed out'), ('GPU', 'a830: hangcheck recover!'),
                         ('GPU', 'Message foo id 1 timed out waiting for response'), ('PLL', 'DSI PLL failed'),
                         ('PIXEL', 'pixel clock -22'), ('VBLANK', 'vblank timeout')]:
        cases.append(('after.log', 'marker', text, reason + ' review after.log:5'))
    for filename, old, new, reason in cases:
        path = root / filename
        original = path.read_text()
        check(old in original, filename, old)
        path.write_text(original.replace(old, new, 1))
        try:
            VERIFY(root, *WINDOW)
        except ValueError as exc:
            check(reason in str(exc), filename, new, reason, str(exc))
        else:
            raise AssertionError((filename, new, 'accepted'))
        finally:
            path.write_text(original)
    print(f'consumer mutations rejected as expected: {len(cases)}/{len(cases)}')


def collector(case, *, guarded=False):
    """Remap only device inputs. Keep the inherited lock fd real in bwrap."""
    source = F['remap']((HERE / 'd02-render-capture.sh').read_text())
    # Simulate disappearance on wait. No lookup in host /proc.
    source = source.replace('wait "$watch"; status=$?', '''wait "$watch"; status=$?
    if [ "$CASE" != leftover ] && [ -n "${pid:-}" ] && [ -d "proc/$pid" ]; then
        mv "proc/$pid" "gone-$pid"
    fi''')
    source = source.replace(' /dev/dri/renderD*', ' ./dev/dri/renderD*').replace(
        '[ "$2" = "/dev/dri/', '[ "$2" = "./dev/dri/').replace('[ -c "$2" ]', '[ -f "$2" ]')
    if case == 'deadline':
        source = source.replace('ui 90 stdbuf', 'ui 1 stdbuf')
    if guarded:
        source = source.replace('./proc/self/fd/8', '/proc/self/fd/8')
        return STUBS[STUBS.index('cd()'):] + source
    return STUBS + source


def run(case, expected, loads):
    with F['sandbox'](case, ('mkdir', 'rm', 'mv', 'sh', 'flock', 'touch', 'tr')) as (root, env):
        (root / 'bin/timeout').symlink_to(GNU)
        stub = root / 'bin/setpriv'
        stub.write_text(UI)
        stub.chmod(0o700)
        node = root / 'dev/dri/renderD129'
        node.parent.mkdir(parents=True)
        node.touch()
        (root / F['PROBE'].name).write_text(F['STUBS'] + F['remap'](F['PROBE'].read_text()))
        (root / 'capture.sh').write_text(collector(case))
        bundle = root / 'render'
        if case == 'reused':
            bundle.mkdir()
            (bundle / 'run.log').write_text('original')
        result = subprocess.run(['/bin/sh', 'capture.sh', '--capture', *WINDOW], cwd=root, env=env,
                                capture_output=True, text=True, timeout=7)
        argv = (root / 'argv').read_text().splitlines() if (root / 'argv').exists() else []
        started = [p.name for p in root.glob('child.*')]
        check(result.returncode == expected and len(started) == loads and not result.stdout,
              case, result.returncode, argv, result.stderr, (bundle / 'run.log').read_text() if bundle.exists() else '')
        check(not (root / 'calls').exists(), case, 'session probe changed DPMS')
        check((root / 'render.active').exists() == (case in ('leftover', 'deadline')), case, 'load marker')
        if loads < 2:
            check('child.vk' not in started, case, started)
        if case == 'reused':
            check((bundle / 'run.log').read_text() == 'original', case)
        elif bundle.exists():
            (bundle / 'capture.rc').write_text(f'{result.returncode}\n')
            cmd = [sys.executable, '-IB', CONSUMER, bundle, '--uts', WINDOW[0], '--boot-id', WINDOW[1],
                   '--connector', WINDOW[2], '--backlight', WINDOW[3], '--render', WINDOW[4]]
            verify = subprocess.run(cmd, text=True, capture_output=True, timeout=3)
            report = bundle / 'renderer.txt'
            if case == 'normal':
                check(verify.returncode == 0 and verify.stdout == report.read_text() and
                      verify.stdout.count('span=60s engine_delta=144000ns cycles_delta=9000') == 2 and
                      'OFFLINE_ONLY' in verify.stdout and len(argv) == 5, verify)
                mutations(bundle)
                repeat = subprocess.run(cmd, text=True, capture_output=True, timeout=3)
                check(repeat.returncode == 2 and report.read_text() == verify.stdout, repeat)
            else:
                check(verify.returncode == 1 and not report.exists(), case, verify)
                if case == 'late-reset':
                    check('GPU review after.log:6' in verify.stderr, case, verify)
                if case == 'early':
                    check('rc=10' in (bundle / 'after.log').read_text(), case)
        print(f'{case}: capture={result.returncode}, loads={loads}')


def packet_boundaries():
    """No prefix may silently count as a complete transfer, even at a frame boundary."""
    import hashlib
    consumer = runpy.run_path(str(CONSUMER))
    frames = consumer['frames']
    header = b'D02R1 /tmp/d02-dpms.1234567890 7.mock 11111111-2222-4333-8444-555555555555 card1-DSI-1 panel renderD129 0'
    names = sorted(consumer['MEMBERS'])
    body = b'\0END 0\nF run.log 1\n'
    sha = hashlib.sha256(body).hexdigest()
    data = header + b'\n' + b''.join(f'F {name} {len(body)} {sha}\n'.encode() + body for name in names) + b'END 23\n'
    check(frames(data, header, False) == dict.fromkeys(names, body), 'frame body')

    def reject(packet):
        check(packet != data, 'ineffective variant')
        try:
            frames(packet, header, False)
        except ValueError:
            return
        raise AssertionError(('accepted packet', len(packet)))

    for i in range(len(data)):
        reject(data[:i])
    variants = [data + b'\0', data + data, data.replace(b'F after.log', b'F ../target'),
                data.replace(b'F after.log', b'F /tmp/test'), data.replace(b'F after.log', b'F before.raw'),
                data.replace(b'END 23', b'END 22'), data.replace(b'F after.log 19 ', b'F after.log 16777217 '),
                data.replace(b'D02R1', b'D02R2')]
    for packet in variants:
        reject(packet)
    print(f'packet rejected as expected: {len(data)} prefixes, {len(variants)} variants')


if __name__ == '__main__':
    packet_boundaries()
    cases = [('normal', 0, 2), ('reused', 65, 0), ('slot-rc', 65, 0), ('two-connected', 65, 0),
             ('two-lights', 65, 0), ('check-off', 65, 0), ('no-owner', 3, 0), ('active-on', 65, 0),
             ('pre-rc', 7, 0), ('eglinfo-rc', 2, 0), ('sw-egl', 65, 0), ('sw-vk', 65, 0),
             ('ambiguous', 65, 0), ('leftover', 65, 1), ('restart', 65, 1), ('wrong-wsi', 65, 1),
             ('wrong-exe', 65, 1), ('wrong-node', 65, 1), ('idle', 65, 1),
             ('panel-off', 65, 1), ('stalled', 65, 1), ('switched', 65, 2), ('cancel', 143, 1),
             ('early', 17, 1), ('zero', 65, 1), ('deadline', 124, 1), ('post-rc', 10, 2),
             ('late-reset', 0, 2)]
    for args in cases:
        run(*args)
    print(f'capture + consumer as expected: {len(cases)}/{len(cases)}')
