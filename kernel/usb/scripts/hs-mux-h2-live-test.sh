#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# No real ssh, scp, tracefs, reboot or wall-clock sleeps. Exercise the actual
# if/|| call context: it disables errexit even inside a shell function.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=hs-mux-h2-live.sh
source "$here/hs-mux-h2-live.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
ram=11111111-1111-1111-1111-111111111111
old=22222222-2222-2222-2222-222222222222
ram_gate=/run/h2b.abcdefgh
peer=fixture; opts=(); idcmd=uuid
# shellcheck disable=SC2329 # called by sourced helpers
sleep() { SECONDS=$((SECONDS+$1)); }
# shellcheck disable=SC2329
live_io() {
    shift
    if [[ $1 = scp ]]; then
        [[ $fault != scp ]] || return 1
        cp copy "$4"
        if [[ $fault = corrupt ]]; then echo extra >>"$4"; fi
        return 0
    fi
    [[ $1 = ssh && $2 = -n && $3 = fixture ]] || return 2
    case $4 in
        uuid)
            [[ $fault != offline ]] || return 1
            if [[ $fault = restored ]]; then echo "$old"; else echo "$ram"; fi ;;
        *'cp -- '*)
            [[ $4 = *"test \"\$(uuid)\" = $ram && cp -- "* ]] || return 2
            [[ $fault != changed ]] || return 1
            local path=${4##*sha256sum } current=$ram clock=MONOTONIC_us
            [[ $4 != *elden-h2-trace-* ]] || clock=mono
            [[ $fault != header ]] || current=$old
            printf 'boot=%s clock=%s format=1\nelapsed=%d\n' "$current" "$clock" "$SECONDS" >copy
            printf '%s  %s\n' "$(sha256sum copy | cut -d' ' -f1)" "$path"
            [[ $fault != sha_rc ]] || return 1 ;;
        *'rm -f '*) echo cleanup >>"$out/ops" ;;
        *history.sh*) echo "boot=$ram" ;;
        *dmesg) echo messages ;;
        *) echo "unexpected remote operation" >&2; return 2 ;;
    esac
}
# Assigned here for the functions in hs-mux-h2-live.sh.
# shellcheck disable=SC2034
live_until=$((SECONDS+188))
for fault in changed scp corrupt header sha_rc; do
    out=$fault; mkdir "$out"
    if read_sample_live live sample; then echo "unexpected success: $fault"; exit 1; fi
    [[ ! -e $out/sample-live-readback.txt && ! -e $out/samples-live.txt && ! -e $out/ops ]]
done
echo 'PASS UUID change, scp failure, SHA mismatch, wrong file boot, failed sha command: no receipt or cleanup'
for fault in restored offline good; do
    out=$fault; mkdir "$out"; SECONDS=0
    watch_sample_live 0 >"$out/window"
    if [[ $fault != good ]]; then
        [[ ! -e $out/ops && ! -e $out/samples-live.txt && ! -e $out/trace-live.txt ]]
        continue
    fi
    [[ $(wc -l <"$out/ops") = 4 && $SECONDS -ge 155 && $SECONDS -lt 165 ]]
    for stage in live live-final; do
        for kind in sample trace; do
            src=$out/trace-$stage.txt
            if [[ $kind = sample ]]; then src=$out/samples-$stage.txt; fi
            grep -Fxq "live boot=$ram bytes=$(stat -c %s "$src") sha256=$(sha256sum "$src" | cut -d' ' -f1)" "$out/$kind-$stage-readback.txt"
        done
        grep -Fxq "boot=$ram" "$out/history-$stage.txt"
    done
    if cmp -s "$out/samples-live.txt" "$out/samples-live-final.txt"; then exit 1; fi
done
echo 'PASS old/new/offline identities, early and late sample + trace, receipts and history'
