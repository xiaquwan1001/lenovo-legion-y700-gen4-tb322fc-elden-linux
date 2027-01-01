#!/bin/sh
# Fixed tail of the private D02 packet. The decoded scripts run with fd 8 held.
set -eu
[ "$#" = 4 ] && [ "$4" = 1 ] && [ "$(cat /proc/sys/kernel/random/boot_id)" = "$2" ] &&
    [ "$(uname -r)" = "$3" ] && [ "$(qbootctl -a | head -1)" = 'Active slot: _b' ] || exit 65
trace_ready() {
    [ ! -e /etc/elden-dpu-trace/armed ] && cmp -s seal /run/elden-dpu-trace/seal &&
        [ -s /run/elden-dpu-trace/trace ] || return 76
    # Reject the earlier trace fault before apply can replace it with a
    # secondary service failure. Independently verify the downloaded stream.
    awk -v arm="# arm=boot boot=$2 uts=$3" '
        /^# arm=/ {arms++; if ($0==arm) ok++}
        /^# lost=/ {loss++; if ($0=="# lost=0") clean++}
        /^# cleanup=/ {ends++; if (/^# cleanup=0 final=/) done++}
        /dpu_enc_trigger_flush:/ {n++}
        END {if (arms!=1 || ok!=1 || loss!=1 || clean!=1 || ends!=1 || done!=1 || !n) exit 76}
    ' /run/elden-dpu-trace/trace || return 76
    unit=$(systemctl show -p ActiveState -p Result -p ExecMainStatus -p ExecMainStartTimestampMonotonic elden-dpu-trace.service) || return 76
    printf '%s\n' "$unit" | grep -Fxq 'Result=success' && printf '%s\n' "$unit" | grep -Fxq 'ActiveState=inactive' || return 76
    printf '%s\n' "$unit"
    journalctl -b --no-pager -o short-monotonic _COMM=phoc -g 'DSI-1: Modesetting' | head -4
    instances=$(ls -A /sys/kernel/tracing/instances) && [ -z "$instances" ] &&
        [ "$(wc -l </sys/kernel/tracing/kprobe_events)" = 0 ] || return 76
}
rc=0
case $1 in
    stage) sh ./apply "$@" && sh ./boot-stage.sh stage || rc=$? ;;
    health) trace_ready "$@" && sh ./apply "$@" || rc=$? ;;
    unstage) sh ./boot-stage.sh drop && sh ./apply "$@" || rc=$? ;;
    *) exit 64 ;;
esac
[ "$(cat /proc/sys/kernel/random/boot_id)" = "$2" ] && [ "$(uname -r)" = "$3" ] || exit 65
printf 'D02A1 %s %s %s %s %s\n' "$PWD" "$1" "$2" "$3" "$rc"
exit "$rc"
