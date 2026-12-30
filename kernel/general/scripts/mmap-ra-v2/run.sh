#!/usr/bin/env bash
# Replay each arm64 Image in a fresh VM; use only one of our scratch builds.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
d=$(realpath "${1:?usage: run.sh WORKDIR [base|v2|current|short ...]}")
shift
if (($# == 0)); then set -- base v2 current short; fi
cc=${MUSL_CC:-$HOME/toolchains/aarch64-linux-musl-cross/bin/aarch64-linux-musl-gcc}
tmp=$(mktemp -d "$d/probe.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
"$cc" -std=gnu11 -Wall -Wextra -Werror -O2 -static "$here/probe.c" -o init
"$d/gen_init_cpio" - > init.cpio <<'EOF'
dir /dev 755 0 0
nod /dev/console 600 0 0 c 5 1
dir /proc 755 0 0
dir /sys 755 0 0
dir /mnt 755 0 0
file /init init 755 0 0
EOF
mkdir files
python3 -c 'from pathlib import Path; Path("files/data").write_bytes(b"x" * (16 << 20))'
mkfs.ext4 -q -b 4096 -O ^encrypt -d files fs.raw 48M
for variant; do
    case $variant in base|v2|current|short) ;; *) exit 2;; esac
    log=$d/$variant.log
    echo "[$variant]"
    timeout 120 qemu-system-aarch64 -M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 2 \
        -nodefaults -display none -serial stdio -no-reboot -nic none \
        -kernel "$d/Image.$variant" -initrd init.cpio \
        -append 'console=ttyAMA0,115200 earlycon=pl011,0x09000000 panic=-1 loglevel=4' \
        -drive if=none,id=disk,file=fs.raw,format=raw,readonly=on \
        -device virtio-blk-device,drive=disk | tr -d '\r' | tee "$log"
    grep -qx 'RA done' "$log"
    if grep -Eq 'FAIL |Oops:|BUG:|Kernel panic' "$log"; then exit 1; fi
    python3 -I - "$variant" "$log" <<'PY'
from pathlib import Path
import sys

variant = sys.argv[1]
v2 = variant == 'v2'
rows = [line.split()[1:] for line in Path(sys.argv[2]).read_text().splitlines()
        if line.startswith(('RA seq ', 'RA huge ', 'RA gate '))]
expected = {}
for kb in [128, 8192]:
    for warm in [0, kb // 4 - 1]:
        expected['seq', 'first', kb, warm] = (kb // 4 - 1, 1) if warm and v2 else (0, kb // 4 - warm)
for warm in [0, 1, 512]:
    expected['huge', 'first', 8192, warm] = (512, 512) if warm and v2 else (0, 1024 - warm)
expected['seq', 'middle', 128, 32] = (31, 1) if v2 else (0, 1)
expected['seq', 'walk', 128, 0] = (int(v2), 2048)
expected['huge', 'cutoff', 128, 0] = (0, 2048)
for misses, hit, reopen in [(99, 0, 0), (100, 0, 0), (100, 1, 0), (100, 1, 1), (101, 1, 0)]:
    debit = int(v2 and hit and not reopen)
    expected['gate', misses, hit, reopen] = 1024 if misses - debit < 100 else 1
assert len(rows) == 3 * len(expected), len(rows)
for start in range(0, len(rows), len(expected)):
    cases = set()
    for advice, *fields in rows[start:start+len(expected)]:
        if advice != 'gate':
            access = fields.pop(0)
        r = {key:int(value) for key,value in (s.split('=') for s in fields)}
        if advice == 'gate':
            key = advice, r['misses'], r['child_pmd'], r['reopen']
            actual = r['pages']
        else:
            key = advice, access, r['kb'], r['warm']
            actual = r['below'], r['rest']
            walk = {'base': 2048, 'v2': 65, 'current': 2048, 'short': 95}
            major = {'walk': walk[variant], 'cutoff': 188 if variant == 'short' else 2048}
            assert r['major'] == major.get(access, 1), (key, r)
        assert actual == expected[key], (key, actual, expected[key])
        cases.add(key)
    assert cases == expected.keys(), cases
print(f'PASS: {len(expected)} cases x 3')
PY
done
