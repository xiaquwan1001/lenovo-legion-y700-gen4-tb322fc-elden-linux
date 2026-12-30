#!/bin/bash
# Host only. Verify the exact !353 A/C pair; boot an independent QEMU control.
# No device calls, no installation and no implicit approval of a device run.
set -euo pipefail
export LC_ALL=C
here=$(dirname "$(realpath "$0")")
root=$(realpath "$here/../../../..")
ref=$here/../../reports/artifacts/stevia-353-host-20261229
if [[ $# != 4 ]]; then
    echo 'usage: preflight.sh WORKDIR NEW_OUT BOOT.manifest INITRD' >&2
    exit 2
fi
w=$(realpath -e "$1")
out=$(realpath -m "$2")
manifest=$(realpath -e "$3")
initrd=$(realpath -e "$4")
mkdir "$out"
exec > >(tee "$out/preflight.txt") 2>&1
date -u +%FT%TZ
(
    cd "$w"
    # Select only known relative names, never paths from the scratch build log.
    awk '$2 ~ /^(build-[AC]\/src\/phosh-osk-stevia|[AC]\/src\/contrib\/layersurface.c|root\/usr\/bin\/phoc)$/ && length($1)==64 {print $1"  "$2}' \
        "$ref/build.txt" > "$out/inputs.sha256"
    [[ $(wc -l < "$out/inputs.sha256") == 5 ]]
    sha256sum --strict -c "$out/inputs.sha256"
    diff -r A C > "$out/C.diff" || [[ $? == 1 ]]
    cmp "$ref/C.diff" "$out/C.diff"
    cmp build-{A,C}/data/gschemas.compiled
    sha256sum build-{A,C}/data/gschemas.compiled
    for arm in A C; do
        bin=build-$arm/src/phosh-osk-stevia
        readelf -h "$bin" | grep 'Machine:.*AArch64'
        readelf -d "$bin" | awk '/NEEDED/{print $NF}' | sort > "$out/$arm.needed"
        qemu-aarch64 -L "${SYSROOT:-/opt/elden/arm64-sid}" "$bin" --version
    done
    cmp "$out/"{A,C}.needed
    echo "common_needed=$(wc -l < "$out/A.needed")"
)
# Extract to a new path. Never source a manifest or write back to the boot image.
PYTHONPATH="$root/device/scripts" python3 -B - "$manifest" "$out/Image" <<'PY'
import gzip, hashlib, sys
from pathlib import Path
import mkbootimg, pyfatfs  # require pyfatfs before smoke.sh (no implicit pip)

manifest, dest = map(Path, sys.argv[1:])
meta = dict(line.split('=', 1) for line in manifest.read_text().splitlines()
            if '=' in line and not line.startswith('#'))
image, parts, _ = mkbootimg.read_image(manifest.with_suffix('.img'))
print('boot_control=' + meta['version'], meta['kernel_release'])

def check(key, data):
    digest = hashlib.sha256(data).hexdigest()
    if digest != meta[key + '_sha256']:
        sys.exit('manifest mismatch: ' + key)
    print(key, len(data), digest)

check('image', image)
check('kernel_packed', parts['kernel'])
payload = gzip.decompress(parts['kernel'])
check('kernel_payload', payload)
dest.write_bytes(payload)
PY
sha256sum "$initrd" | awk '{print "initrd",$1}'
# The default smoke path clears /tmp/qfc, which may belong to a peer.
bash "$root/device/scripts/qemu-full-chain-smoke.sh" --menu-qmp --arm positive \
    --artifacts "$out/qmp" "$out/Image" "$initrd"
grep -Fx 'j1_linux_version=1 j2_efi=1 j3_init=1 j4_fbcon=1' "$out/qmp/serial-assert.txt"
echo 'host_control=PASS device=NOT_TESTED'
