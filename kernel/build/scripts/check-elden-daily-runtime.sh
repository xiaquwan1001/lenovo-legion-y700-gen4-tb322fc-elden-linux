#!/bin/sh
# Run on elden after services settle. Do not log addresses, aliases or peers.
set -eu
export LC_ALL=C
rc=0
for i in 0 6; do
    p=/sys/devices/system/cpu/cpufreq/policy$i
    driver=$(cat "$p/scaling_driver" 2>/dev/null) || driver=missing
    cpus=$(cat "$p/related_cpus" 2>/dev/null) || cpus=missing
    printf 'policy%s	%s	%s\n' "$i" "$driver" "$cpus"
    case "$i:$driver:$cpus" in
        '0:scmi:0 1 2 3 4 5'|'6:scmi:6 7') ;;
        *) rc=1 ;;
    esac
done

# The QCA setup banner and an hci0 symlink alone do not mean BlueZ can use it.
show=$(timeout 5 bluetoothctl show 2>/dev/null) || show=
if printf '%s\n' "$show" | grep -q '^Controller ' &&
   printf '%s\n' "$show" | grep -q '^[[:space:]]*Powered: yes$'; then
    printf 'bt	controller-powered\n'
else
    rc=1
    printf 'bt	no-powered-controller\n'
    # Only report the missing option, never the misleading btmgmt banner.
    config=$(timeout 5 btmgmt --index 0 config 2>/dev/null) || config=
    if printf '%s\n' "$config" | grep -q 'missing options:.*public-address'; then
        printf 'bt	missing-public-address\n'
    fi
fi
exit "$rc"
