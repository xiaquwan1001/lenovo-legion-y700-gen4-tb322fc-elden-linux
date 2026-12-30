#!/bin/bash
# Keep failures, complete the independent arms and report the aggregate status.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
w=$(realpath "${1:?usage: matrix.sh WORKDIR RESULTDIR}")
out=$(realpath -m "${2:?missing (new) result directory}")
mkdir "$out"
manifest="$here/../../reports/artifacts/stevia-353-host-20261229/foot.sha256"
(cd "$w/deb" && sha256sum -c "$manifest")
while read -r _ file; do dpkg-deb -x "$w/deb/$file" "$w/foot"; done < "$manifest"
xml="${POINTER_XML:?point to wlroots protocol/wlr-virtual-pointer-unstable-v1.xml}"
wayland-scanner client-header "$xml" "$w/pointer.h"
wayland-scanner private-code "$xml" "$w/pointer.c"
cc -Wall -Werror -I"$w" "$here/click.c" "$w/pointer.c" -o "$w/click" -lwayland-client
status=0
for test in rot rot2 reverse 1050 1171 life cross keys cover2 cross2 nresume n1050 n1171 nlife nrot; do
    args=("$test")
    case $test in
        rot2|cover2|cross2) args=("${test%2}") ;;
        n*) args=("${test#n}" --nested) ;;
        reverse) args+=(--gap 1.5) ;;
    esac
    pids=()
    arms=(A B C)
    if [[ $test == cover2 || $test == cross2 ]]; then arms=(A C); fi
    for arm in "${arms[@]}"; do
        name=$arm-$test
        timeout -k 8 100 python3 "$here/run.py" "$w" "$out/$name" "$arm" "${args[@]}" > "$out/$name.log" 2>&1 &
        pids+=("$!")
    done
    for i in "${!pids[@]}"; do
        rc=0; wait "${pids[i]}" || rc=$?
        if ((rc)); then status=1; fi
        printf '%s %s %s\n' "$test" "$i" "$rc" | tee -a "$out/status.txt"
    done
done
python3 "$here/analyse.py" "$out" "$out-summary" || status=1
exit "$status"
