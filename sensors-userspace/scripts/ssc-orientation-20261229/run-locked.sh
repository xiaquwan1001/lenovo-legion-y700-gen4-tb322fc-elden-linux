#!/bin/bash
# 持锁真机只读查询入口（经 device/scripts/device-lock.sh 调用，或外层已持锁）。
# 用法：bash run-locked.sh <prepare.sh 输出目录> <新证据目录(必须不存在)>
# 步骤：device-ctl who 确认 elden Linux → 上传到新的 tmpfs 子目录 → 运行 device-run.sh
#       → 取回日志 → 清理远端临时件 → 前后快照（服务/屏态）对比。无安装/无重启/无 enable。
set -euo pipefail
[[ ${DEVICE_LOCK_HELD:-} == 1 ]] || { echo "invoke via device/scripts/device-lock.sh" >&2; exit 125; }
sc=$(cd "$(dirname "$0")" && pwd)
ctl=$(realpath "$sc/../../../device/scripts/device-ctl")
bundle=$(realpath "${1:?prepare.sh output dir}")
out=$(realpath -m "${2:?new evidence dir}")
[[ ! -e $out ]]
mkdir -p "$out"
grep -q '^PREPARE_OK=' <(echo "PREPARE_OK=$bundle")
(cd "$bundle" && sha256sum -c SHA256SUMS >/dev/null && sha256sum libssc.so.2 probe-orient device-run.sh) > "$out/upload-sums.txt"
cmp "$bundle/device-run.sh" "$sc/device-run.sh"

"$ctl" who | awk 'NR<=4' > "$out/who.txt"
grep -q '在线（Linux）.*host=elden' "$out/who.txt"
grep -q 'active槽.*_b' "$out/who.txt"

remote=$("$ctl" ssh 'umask 077; mktemp -d /tmp/ssc-orient-20261229.XXXXXXXX')
[[ $remote =~ ^/tmp/ssc-orient-20261229\.[[:alnum:]]{8}$ ]]
echo "remote=$remote" > "$out/remote.txt"

snapshot() {
    # shellcheck disable=SC2016 # variables expanded on tablet
    "$ctl" ssh 'export LC_ALL=C; set -e; test "$(hostname)" = elden; test "$(findmnt -n -T /tmp -o FSTYPE)" = tmpfs; uname -r; sha256sum /proc/sys/kernel/random/boot_id; for svc in iio-sensor-proxy.service ssc-udp-relay.service; do printf "%s=" "$svc"; systemctl is-active "$svc" || :; done; printf "dpms="; head -n1 /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | tr "\n" " "; echo; printf "probe-orient="; ps -eo comm | grep -cx probe-orient || :'
}
rc=0
cleanup() {
    local r=$?
    trap - EXIT
    "$ctl" ssh "rm -rf -- '$remote' && test ! -e '$remote' && echo TMP_CLEAN=1" > "$out/cleanup.txt" || r=1
    snapshot > "$out/post.txt" || r=1
    diff -u "$out/pre.txt" "$out/post.txt" > "$out/pre-post.diff" || r=1
    exit "$r"
}
trap cleanup EXIT
snapshot > "$out/pre.txt"
[[ $(grep -cx 'ActiveState' "$out/pre.txt" || true) -ge 0 ]]
grep -qx 'probe-orient=0' "$out/pre.txt"
[[ $(grep -c '=active' "$out/pre.txt") == 2 ]]

for f in libssc.so.2 probe-orient device-run.sh; do
    "$ctl" put "$bundle/$f" "$remote/$f" --mode 700
done
"$ctl" ssh "export LC_ALL=C; cd '$remote' && sha256sum libssc.so.2 probe-orient device-run.sh" > "$out/device-sha.txt"
grep -Fxf "$out/upload-sums.txt" "$out/device-sha.txt" | wc -l | grep -qx 3

S_TIMEOUT=180 "$ctl" ssh "timeout -k 3 160 sh '$remote/device-run.sh'" > "$out/device-run.log" || rc=$?
echo "run_rc=$rc" >> "$out/device-run.log"
grep -q '^DEVICE_RUN_DONE=1$' "$out/device-run.log" || rc=1
exit "$rc"
