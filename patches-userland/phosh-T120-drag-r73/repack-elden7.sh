#!/bin/bash
# repack-elden7.sh — 把 out/phosh-t120-r73/phosh（T115 + T120-drag）打进
#                    phosh{,-common} 0.59.0-1+b1+elden7
# 配方与 patches-userland/phosh-T115-mru-r72/repack-elden3.sh 相同（r72 口径）：
# 基线 = elden2 两枚 deb 解包，只替换 usr/libexec/phosh + 版本号递增。
# 用法：bash patches-userland/phosh-T120-drag-r73/repack-elden7.sh
set -euo pipefail
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
BASE=${BASE:-$REPO/out/phosh-abi21-r72}
NEWBIN=$REPO/out/phosh-t120-r73/phosh
D=$REPO/out/phosh-t120-r73/pkg-elden7
VER=0.59.0-1+b1+elden7

[ -x "$NEWBIN" ] || { echo "缺 $NEWBIN（先从 chroot 构建产物拷出）" >&2; exit 2; }
rm -rf "$D"; mkdir -p "$D/pkg" "$D/common"
dpkg-deb -R "$BASE/phosh_0.59.0-1+b1+elden2_arm64.deb"      "$D/pkg"
dpkg-deb -R "$BASE/phosh-common_0.59.0-1+b1+elden2_all.deb" "$D/common"
install -m 0755 "$NEWBIN" "$D/pkg/usr/libexec/phosh"

sed -i "s/^Version: 0\.59\.0-1+b1+elden2$/Version: $VER/;
        s/phosh-common (= 0\.59\.0-1+b1+elden2)/phosh-common (= $VER)/" "$D/pkg/DEBIAN/control"
sed -i "s/^Version: 0\.59\.0-1+b1+elden2$/Version: $VER/;
        s/phosh (<< 0\.59\.0-1+b1+elden2)/phosh (<< $VER)/g" "$D/common/DEBIAN/control"

dpkg-deb --root-owner-group -b "$D/pkg"    "$D/phosh_${VER}_arm64.deb"
dpkg-deb --root-owner-group -b "$D/common" "$D/phosh-common_${VER}_all.deb"
( cd "$D" && sha256sum phosh_*_arm64.deb phosh-common_*_all.deb > SHA256SUMS )

echo "== 产物 =="; ls -l "$D"/*.deb; cat "$D/SHA256SUMS"
echo "== 差异自证（应与 elden2 只差 usr/libexec/phosh 与版本号）=="
diff <(dpkg-deb -c "$BASE/phosh_0.59.0-1+b1+elden2_arm64.deb"      | awk '{print $1,$6}') \
     <(dpkg-deb -c "$D/phosh_${VER}_arm64.deb"                      | awk '{print $1,$6}') || true
dpkg-deb -f "$D/phosh_${VER}_arm64.deb" Version Depends | head -2
