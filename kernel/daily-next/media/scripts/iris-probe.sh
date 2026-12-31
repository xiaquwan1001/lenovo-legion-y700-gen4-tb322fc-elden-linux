#!/bin/sh
# device-ctl put to a new root-owned /tmp directory; run via sh, one stage at a time.
set -eu
export LC_ALL=C AV_LOG_FORCE_NOCOLOR=1
umask 077

# Scan the whole retained ring, never clear it. Also test read failures and wrap.
check_log() {
    file=$1
    test -s "$file"
    errors="unsupported content, bit depth|start called before receiving last_flag|session error received|cpu watchdog error received|Couldn't find UBWC config|unknown property id"
    errors="$errors|qcom-iris.*firmware download failed|core init failed|synchronous external abort"
    errors="$errors|(qcom-iris|\bpas\b|smmu|iommu).*\b(error|fault|failed|abort|timeout)\b|failed to (shutdown|authenticate).*PAS"
    if grep -Ein "$errors" "$file"; then return 1; else test "$?" = 1; fi
}

case "$1" in
    check-log) check_log "$2"; exit ;;
    info|h264|hevc|clean) stage=$1 ;;
    *) exit 2 ;;
esac
cd "$(dirname "$0")"
case "$PWD" in /tmp/elden-iris.????????) ;; *) exit 2 ;; esac
test "$(stat -c %u .)" = 0
if test "$stage" = clean; then
    rm -f -- current initial final before after version log frames h264.mp4 hevc.mp4 iris-probe.sh \
        iris-probe.sh.dctl-new h264.mp4.dctl-new hevc.mp4.dctl-new
    rmdir "$PWD"
    exit
fi
test "$(findmnt -n -o FSTYPE -T .)" = tmpfs
if test "$stage" = info; then chmod 711 .; fi
test "$(stat -c %a .)" = 711
# pgrep -x has false negatives on this root (project pitfall #821).
# shellcheck disable=SC2009
test "$(ps -eo comm | grep -cx phoc)" = 1
uid=$(ps -eo uid=,comm= | awk '$2 == "phoc" { print $1 }')
test "$uid" -gt 0
gid=$(id -g "$uid")
desktop() {
    setpriv --reuid="$uid" --regid="$gid" --init-groups timeout -k 5 30 "$@"
}

state() {
    uname -r
    head -1 /etc/debian_version
    qbootctl -a
    sha256sum /proc/sys/kernel/random/boot_id /lib/firmware/qcom/vpu/vpu35_p4.mbn
    test "$(awk '$1 == "qcom_iris" {print $3, $5}' /proc/modules)" = '0 Live'
    test -d /sys/fs/pstore
    files=$(ls -A /sys/fs/pstore)
    test -z "$files"
    echo "desktop_uid=$uid iris_refs=0 pstore=empty"
}

state >current
if test "$stage" = info; then
    grep -Fx "$2" current >/dev/null
    grep -Fx "$3  /lib/firmware/qcom/vpu/vpu35_p4.mbn" current >/dev/null
    grep -Fx 'Active slot: _b' current >/dev/null
    grep -Fx 'forky/sid' current >/dev/null
    cp current initial
    dmesg --color=never >before
    check_log before
else
    cmp initial current
fi
cat current
test -c /dev/video17
test -c /dev/video18
platform=/sys/bus/platform/devices/aa00000.video-codec
test "$(basename "$(readlink "$platform/driver")")" = qcom-iris
rc=0
if test "$stage" = info; then
    node=$platform/of_node
    test "$(tr -d '\000' < "$node/status")" = okay
    test "$(tr -d '\000' < "$node/compatible")" = qcom,sm8750-iris
    test ! -e "$node/firmware-name"
    echo 'aa00000.video-codec driver=qcom-iris compatible=qcom,sm8750-iris status=okay firmware-name=absent'
    desktop ffmpeg -version >version
    head -1 version
    desktop v4l2-ctl -d /dev/video17 --info --list-formats
else
    sha256sum "$stage.mp4"
    for mode in sw hw; do
        decoder=$stage
        if test "$mode" = hw; then decoder=${stage}_v4l2m2m; fi
        rc=0
        desktop ffmpeg -nostdin -hide_banner -nostats -xerror -c:v "$decoder" \
            -i "$stage.mp4" -map 0:v:0 -vf format=yuv420p -fps_mode passthrough \
            -f framemd5 - >frames 2>log || rc=$?
        echo "--- $mode stderr ---"
        cat log
        echo "--- $mode framemd5 ---"
        cat frames
        echo "--- $mode rc=$rc ---"
        test "$rc" = 0 || break
    done
fi
sleep 1
dmesg --color=never >after
cmp -n "$(wc -c <before)" before after
check_log after
state >final
cmp initial final
echo "stage=$stage dmesg_lines=$(wc -l <after) errors=0 prefix=intact state=unchanged"
exit "$rc"
