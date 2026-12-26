#!/bin/sh
# r96：把自编 phosh-mobile-settings 装到设备（divert 原件 + hold + 校验；PITFALLS #654）
# 用法：sh /tmp/r96-install.sh <新二进制的 sha256>
set -e
NEW=/tmp/phosh-mobile-settings.new
BIN=/usr/bin/phosh-mobile-settings
WANT="$1"

[ -f "$NEW" ] || { echo "缺 $NEW"; exit 1; }
GOT=$(sha256sum "$NEW" | cut -d' ' -f1)
[ "$GOT" = "$WANT" ] || { echo "sha 不符：$GOT != $WANT"; exit 1; }

if ! dpkg-divert --list "$BIN" | grep -q "$BIN"; then
  dpkg-divert --divert "$BIN.dpkg-dist" --rename "$BIN"
else
  echo "divert 已存在"
fi

install -o root -g root -m 0755 "$NEW" "$BIN"
apt-mark hold phosh-mobile-settings >/dev/null

echo "--- 现态"
ls -l "$BIN" "$BIN.dpkg-dist"
dpkg-divert --list "$BIN"
apt-mark showhold | grep phosh-mobile-settings
sha256sum "$BIN" "$BIN.dpkg-dist"
