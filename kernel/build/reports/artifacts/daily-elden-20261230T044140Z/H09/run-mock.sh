#!/bin/bash
# Run from repository root. Never execute any child outside the private namespace.
set -euo pipefail
umask 077
: "${RUN:?} ${TASK:?}"
[[ "$TASK" == H09 && "$RUN" =~ ^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$ ]] || exit 64
here=$(dirname "$(readlink -f "$0")")
base="$PWD/device/out/daily-$RUN/H09"
[[ -d $base && $(readlink -f "$base") == "$base" ]] || exit 64
out=$(mktemp -d "$base/isolated.XXXXXXXX")
lease=$(dirname "$(readlink -f "$(command -v dev-lease)")")
# Only the reviewed, purely local scheduler, never the real config/lease board.
check() { [[ $(sha256sum "$1" | cut -d' ' -f1) == "$2" ]] || exit 65; }
check "$lease/dev-lease" 475041c1b920c6cdf35073826f2a8cdd7925a41d1cbf3cbcfc3aa3cded07f0a2
check "$lease/lib/dev_lease.py" 5d38e2efc231536614b49d5f28e6dc510f7dd359bc0c0a5592065ddb5742156a
check device/scripts/lib-device-lock.sh cb5f43152c4eae50a8aafff4be384ae49b2026028c397caabd418eaf7d20c39c
check kernel/build/scripts/daily-acceptance.py fc44b4b85c1184398c660fb386d8e1246af541599fdcd21d4f9f6fff99251786
printf 'artifacts=%s\n' "$out"
bash -n "$here/window.sh"
args=(--unshare-all --die-with-parent --new-session --clearenv --cap-drop ALL
      --tmpfs /tmp --proc /proc --dev /dev --dir /work --chdir /work
      --ro-bind /usr/lib/x86_64-linux-gnu /usr/lib/x86_64-linux-gnu --ro-bind /usr/lib64 /usr/lib64
      --ro-bind /usr/lib/python3.14 /usr/lib/python3.14
      --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin
      --setenv PATH /mock:/usr/bin --setenv LANG C.UTF-8 --setenv HOME /tmp/fixture
      --ro-bind "$lease/dev-lease" /mock/dev-lease --ro-bind "$lease/lib/dev_lease.py" /mock/lib/dev_lease.py
      --ro-bind device/scripts/lib-device-lock.sh /in/lock.sh
      --ro-bind kernel/build/scripts/daily-acceptance.py /in/plan.py
      --ro-bind kernel/build/drafts/vk214-daily-acceptance.md /in/plan.md
      --ro-bind "$here/window.sh" /in/window.sh --ro-bind "$here/mock.py.txt" /in/mock.py
      --bind "$out" /out)
for exe in bash sh python3 env dirname readlink tr; do
    args+=(--ro-bind "$(readlink -f "/usr/bin/$exe")" "/usr/bin/$exe")
done
exec bwrap "${args[@]}" /usr/bin/python3 -IB /in/mock.py
