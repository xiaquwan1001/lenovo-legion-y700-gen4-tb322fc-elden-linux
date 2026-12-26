#!/bin/bash
# rollback-d5.sh — 把设备在役 phosh-osk-stevia 回滚到 r117 D5 实验前件（v3，sha fc67b798…a439）。
# 使用（宿主侧，整轮持锁或经由 device-ctl 自带锁）：
#   device/scripts/device-lock.sh -w 3600 bash phosh/stevia/stevia-350/patches/stevia-split-kbd-r117-20261216/rollback-d5.sh
# 依据：device/out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798
#       设备侧备份 /root/bak-stevia-pre-d5-r117-20261216（同 sha）
set -eu
ROOT=${ROOT:-$(cd "$(dirname "$0")/../../../.." && pwd)}
BAK=$ROOT/device/out/stevia-d5d6-device-r117-20261216/backup/phosh-osk-stevia.v3-fc67b798
WANT=fc67b798cdf5edee56f0d1e2aac4ee8f95d0d46c6d1cf75286b2cf50e738a439
[ -f "$BAK" ] || { echo "缺回滚件 $BAK" >&2; exit 1; }
[ "$(sha256sum "$BAK" | cut -d' ' -f1)" = "$WANT" ] || { echo "回滚件 sha 不符" >&2; exit 1; }
cd "$ROOT"
device/scripts/device-ctl put "$BAK" /tmp/stevia-rollback-v3 --mode 755
device/scripts/device-ctl ssh 'install -m755 /tmp/stevia-rollback-v3 /usr/bin/phosh-osk-stevia; rm -f /tmp/stevia-rollback-v3; sha256sum /usr/bin/phosh-osk-stevia'
device/scripts/device-ctl ssh 'systemctl --user -M xuqianhui1001@.host restart mobi.phosh.OSK; sleep 1; systemctl --user -M xuqianhui1001@.host is-active mobi.phosh.OSK; systemctl --failed --no-legend | wc -l'
