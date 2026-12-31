#!/bin/bash
# From the repo root, no device. Compare two deliberately sparse local roots.
set -euo pipefail
verify=distro/packaging/elden-userland/tools/verify.sh
bin=device/out/hapticd/elden-hapticd
test -s "$bin"
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/usr/local/bin" "$root/mock"
printf '#!/bin/sh\ntouch "$LOCAL_ROOT/ssh-attempt"\nexit 97\n' >"$root/mock/ssh"
chmod +x "$root/mock/ssh"
printf 'case\trc\tmissing_enabled_elf\tssh_calls\n'
for mode in missing present; do
    rc=0
    if [[ $mode == present ]]; then cp "$bin" "$root/usr/local/bin/"; fi
    ROOT_PROFILE=systemd LOCAL_ROOT="$root" PATH="$root/mock:$PATH" bash "$verify" >"$root/output" 2>&1 || rc=$?
    test ! -e "$root/ssh-attempt"
    count=$(grep -c 'FAIL .*elden-hapticd: 启用服务的 ELF 缺失或不可读：/usr/local/bin/elden-hapticd' "$root/output" || :)
    printf '%s\t%s\t%s\t0\n' "$mode" "$rc" "$count"
    case $mode:$rc:$count in
        missing:1:1) grep -q '==== verify: FAIL=1 ' "$root/output" ;;
        present:0:0) grep -q '==== verify: FAIL=0 ' "$root/output" ;;
        *) grep 'FAIL' "$root/output" >&2; exit 1 ;;
    esac
done
