#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Host helpers for hs-mux-h2-lab.sh; no reboot, no production readback/cleanup.
# shellcheck disable=SC2154 # connection and boot identities belong to the lab
live_io() {
    local limit=$1 remaining=$((live_until-SECONDS))
    shift
    ((remaining > 0)) || return 124
    timeout -k 1 "$((remaining < limit ? remaining : limit))" "$@"
}
live_ssh() { live_io 4 ssh -n "${opts[@]}" "$peer" "$@"; }

read_sample_live() (
    # This is called under `if`: even set -e inside this subshell is ignored.
    # Guard every operation explicitly. The target snapshot is on tmpfs, NOT
    # beside the persistent source (which must survive a failed transfer).
    local label=$1 kind=$2 src file header
    local copy=/run/elden-shutdown-$ram-$label-$kind.capture
    local receipt=$out/$kind-$label-readback.txt hash digest size
    case $kind in
        sample) src=/var/tmp/elden-shutdown-$ram/samples; file=$out/samples-$label.txt; header=MONOTONIC_us ;;
        trace) src=/var/tmp/elden-h2-trace-$ram; file=$out/trace-$label.txt; header=mono ;;
        *) return 1 ;;
    esac
    [[ $label = live || $label = live-final ]] || return 1
    [[ $ram =~ ^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$ ]] || return 1
    # Check UUID in the very same SSH invocation that takes the copy.
    hash=$(live_ssh "umask 077; test \"\$($idcmd)\" = $ram && cp -- $src $copy && sha256sum $copy") || return 1
    digest=${hash%% *}
    [[ $digest =~ ^[a-f0-9]{64}$ && $hash = "$digest  $copy" ]] || return 1
    live_io 6 scp -q "${opts[@]}" "$peer:$copy" "$file.part" || return 1
    [[ $(head -1 "$file.part") = "boot=$ram clock=$header format=1" ]] || return 1
    hash=$(sha256sum "$file.part") || return 1
    [[ ${hash%% *} = "$digest" ]] || return 1
    size=$(stat -c %s "$file.part") || return 1
    mv -- "$file.part" "$file" || return 1
    printf 'live boot=%s bytes=%s sha256=%s\n' "$ram" "$size" "$digest" >"$receipt.part" || return 1
    mv -- "$receipt.part" "$receipt" || return 1
    # Losing SSH after a verified copy doesn't invalidate the host bytes.
    live_ssh "test \"\$($idcmd)\" = $ram && rm -f -- $copy" || echo 'tmpfs cleanup unconfirmed'
)

watch_sample_live() {
    # In parallel with wait_new. Stop on a changed UUID, not on a guess
    # about shutdown order. A 12 s snapshot alone misses the ~95 s PID 1
    # transition in the disconnected guest. Keep both files if available.
    local start=$1 id misses=0 label=live due=12 rc=0 kind
    local live_until=$((start+188))
    while ((SECONDS-start < 165)); do
        if id=$(live_ssh "$idcmd"); then
            echo "elapsed=$((SECONDS-start)) boot=$id"
            [[ $id = "$ram" ]] || return "$rc"
            misses=0
            if ((SECONDS-start >= due && SECONDS-start < 165)); then
                for kind in sample trace; do
                    if read_sample_live "$label" "$kind"; then
                        echo "verified=$label kind=$kind elapsed=$((SECONDS-start))"
                    else
                        echo "unverified=$label kind=$kind elapsed=$((SECONDS-start))"; rc=1
                    fi
                done
                # Failure after /tmp is unmounted or journald stops means
                # insufficient evidence. Do not consult an unrelated new boot.
                if live_ssh "test \"\$($idcmd)\" = $ram && sh $ram_gate/history.sh $old $ram" >"$out/history-$label.part"; then
                    mv "$out/history-$label.part" "$out/history-$label.txt"
                else
                    echo "history=$label unavailable"
                fi
                if live_ssh "test \"\$($idcmd)\" = $ram && dmesg" >"$out/dmesg-$label.part"; then
                    mv "$out/dmesg-$label.part" "$out/dmesg-$label.log"
                else
                    echo "dmesg=$label unavailable"
                fi
                [[ $label != live-final ]] || return "$rc"
                label=live-final; due=155
            fi
        else
            misses=$((misses+1))
            echo "elapsed=$((SECONDS-start)) WLAN unavailable count=$misses"
            ((misses < 3)) || return "$rc"
        fi
        sleep 2
    done
    return 1
}
