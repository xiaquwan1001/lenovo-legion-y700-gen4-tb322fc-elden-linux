#!/bin/bash
# Optional negative control, x86-64 only. No host session, network, DRM or
# input devices. wtype keeps a keyboard capability alive; it sends no keys.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
[[ $(uname -m) == x86_64 && $EUID != 0 ]]
timer=$(command -v gnutimeout || command -v timeout)
[[ $($timer --version) == 'timeout (GNU coreutils) '* ]]
exec "$timer" -k 5 170 bwrap --unshare-all --die-with-parent --clearenv \
    --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
    --ro-bind /etc/fonts /etc/fonts --ro-bind /etc/passwd /etc/passwd --ro-bind /etc/group /etc/group \
    --ro-bind "$timer" /timer --ro-bind "$here/d02-render.py" /test/d02-render.py \
    --ro-bind "$here/d02-dpms.py" /test/d02-dpms.py \
    --dev /dev --proc /proc --tmpfs /tmp --chdir /tmp \
    --setenv PATH /usr/bin:/bin --setenv HOME /tmp --setenv XDG_RUNTIME_DIR /tmp/run \
    --setenv WLR_BACKENDS headless --setenv WLR_RENDERER pixman --setenv WLR_LIBINPUT_NO_DEVICES 1 \
    --setenv VK_DRIVER_FILES /usr/share/vulkan/icd.d/lvp_icd.json --setenv LIBGL_ALWAYS_SOFTWARE 1 \
    --setenv MESA_SHADER_CACHE_DISABLE true --setenv LC_ALL C bash -seu <<'SANDBOX'
set -o pipefail
ulimit -c 0
mkdir -m 700 /tmp/run /dev/dri
echo 'xwayland disable' >sway.conf
sway -c /tmp/sway.conf >sway.log 2>&1 &
sleep 1
set -- /tmp/run/wayland-?
[[ $# == 1 && -S $1 ]]
export WAYLAND_DISPLAY=${1##*/}
wtype -s 160000 &
sleep .3
/timer -k 2 8 eglinfo -B -p wayland >eglinfo.log 2>&1
/timer -k 2 8 vulkaninfo --summary >vkinfo.log 2>&1
grep '^OpenGL ES profile renderer: llvmpipe' eglinfo.log
grep 'deviceName .* = llvmpipe' vkinfo.log
load() {
    local app=$1 exe=$2 watch pid rc=0
    shift 2
    /timer -k 3 90 stdbuf -oL "$@" >"$app.log" 2>&1 &
    watch=$!
    sleep 5
    pid=$(ps -o pid= --ppid "$watch" | tr -d ' ')
    [[ $pid =~ ^[0-9]+$ && $(readlink "/proc/$pid/exe") == "$exe" ]]
    local birth
    birth=$(cut -d' ' -f22 "/proc/$pid/stat")
    echo "$app: $exe"
    for i in {1..6}; do
        sleep 10
        [[ $(readlink "/proc/$pid/exe") == "$exe" && $(cut -d' ' -f22 "/proc/$pid/stat") == "$birth" ]]
    done
    kill -TERM "$watch"
    wait "$watch" || rc=$?
    echo "$app: TERM=$rc"
    [[ $rc == 143 ]]
}
load egl /usr/bin/es2gears_wayland.x86_64-linux-gnu es2gears_wayland
load vk /usr/bin/vkcube vkcube --wsi wayland --gpu_number 0 --width 480 --height 320
[[ $(grep -c 'frames in .* FPS$' egl.log) -ge 10 ]]
grep -c 'frames in .* FPS$' egl.log
grep '^Selected GPU 0: llvmpipe .*type: Cpu$' vk.log
# Only the panel line is synthetic: exercise the real software renderer rejection.
printf 'DSI-1\n  1904x3040 px, 165.000000 Hz (current)\n' >panel.log
python3 -IB - <<'PY'
from pathlib import Path
import runpy
try:
    runpy.run_path('/test/d02-render.py')['renderer'](Path.cwd(), 'DSI-1')
except ValueError as exc:
    if not str(exc).startswith('EGL renderer: llvmpipe'):
        raise
    print('negative control rejected:', exc)
else:
    raise SystemExit('accepted software rendering')
PY
SANDBOX
