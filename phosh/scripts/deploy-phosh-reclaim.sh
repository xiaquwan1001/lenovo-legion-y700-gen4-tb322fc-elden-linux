#!/bin/sh
# deploy-phosh-reclaim.sh — 把带「SensorProxy 重启后重新 claim 加速度计」补丁的 phosh
# 装到设备并钉住（防 apt 覆盖），可回滚到 Debian 原包。
#
# 背景（kernel/sensors/archive/20261219-reports-old/sensors-t52-deploy-20261128.md §6.1 / phosh/archive/20261219-reports-old/phosh-reclaim-patch-20261128.md）：
#   phosh 0.46 只监听 net.hadess.SensorProxy 的 notify::has-accelerometer 与
#   notify::accelerometer-orientation；iio-sensor-proxy 重启后 name owner 变了而这两个
#   属性值不变 ⇒ 不重新 ClaimAccelerometer ⇒ 会话内自动旋转永久消失（只能重启 greetd）。
#   本件（elden2 / 0002）用 g_bus_watch_name 监听总线名 net.hadess.SensorProxy 的出现，
#   出现后每秒重试一次（≤5 次）重读 HasAccelerometer 再 claim（新代理发现传感器有延时）；
#   0001 的 notify::g-name-owner 实测收不到，已被 0002 取代。
#
# 形态：/usr/libexec/phosh 单文件替换（Debian phosh 包只装 libexec 二进制 + 插件 +
#   session 数据，libphosh 静态链进 phosh，故只换这一个文件即可；插件仍用 Debian 件）。
#
# 两层钉住（与 phosh/scripts/phoc-install.sh 同一口径，缺一不可）：
#   1. dpkg-divert --divert /usr/libexec/phosh.dpkg-dist：apt 重装/升级把发行版件落到
#      .dpkg-dist，/usr/libexec/phosh 永远留给我们的件。
#   2. apt-mark hold phosh：连版本升级都不做，保证 .dpkg-dist 始终是原始 Debian 件。
#
# 用法（在设备上跑；本轮只允许 --check）：
#   sh deploy-phosh-reclaim.sh --check [<deb>]        # 只读体检
#   CONFIRM=yes sh deploy-phosh-reclaim.sh --apply [<deb>]   # 需 root；安装 + 钉住
#   sh deploy-phosh-reclaim.sh --rollback            # 撤钉住、恢复 Debian 原件
#
# 参数 <deb> 缺省 = 本脚本同目录（或 $1 目录）下的
#   phosh_0.46.0-3+deb13u1+elden1_arm64.deb
#
# 判据（装后，见报告 §4）：
#   1. /usr/libexec/phosh 含标记串 "appeared (owner"（只有我们的件有）
#   2. 重启代理后 60 s 内 iio-sensor-proxy journal 出现**新的**
#      "Handling driver refcounting method 'ClaimAccelerometer'"，且**没有**重启 greetd
#   3. 快捷设置里「方向锁定」关闭时旋转跟随手机姿态
set -eu

BIN=/usr/libexec/phosh
DIST=$BIN.dpkg-dist
DIVERT_PKG=elden-phosh-override
DEBVER=0.46.0-3+deb13u1
OURVER=$DEBVER+elden3
MARKER="appeared (owner"
SELF_DIR=$(cd -- "$(dirname -- "$0")" && pwd)
DEB=${2:-${PHOSH_DEB:-$SELF_DIR/phosh_${OURVER}_arm64.deb}}

say() { printf '%s\n' "$*"; }
die() { printf '!! %s\n' "$*" >&2; exit 1; }

need_root() { [ "$(id -u)" = 0 ] || die "需要 root（sudo sh $0 ...）"; }

deb_bin_sha() {
    # 从 .deb 里取 /usr/libexec/phosh 的 sha256（不落盘：解到临时目录）
    [ -f "$DEB" ] || die "找不到 .deb：$DEB"
    t=$(mktemp -d)
    dpkg-deb -x "$DEB" "$t" || { rm -rf "$t"; die "解包失败：$DEB"; }
    sha256sum "$t/usr/libexec/phosh" | cut -d' ' -f1
    rm -rf "$t"
}

check() {
    say "== 现状（$BIN）"
    if [ -e "$BIN" ]; then
        say "    sha256 = $(sha256sum "$BIN" | cut -d' ' -f1)"
        say "    size   = $(stat -c%s "$BIN") B"
    else
        say "    *** $BIN 不存在 ***"
    fi
    if grep -qa -- "$MARKER" "$BIN" 2>/dev/null; then
        say "    补丁   = 在位（'$MARKER' 命中）"
    else
        say "    补丁   = 缺失 ⇒ 装的是 Debian 原件"
    fi
    if [ -e "$DIST" ]; then
        say "    $DIST = $(sha256sum "$DIST" | cut -d' ' -f1)"
    fi
    if dpkg-divert --list 2>/dev/null | grep -q "$DIVERT_PKG"; then
        say "    divert: 已在位"
    else
        say "    divert: 缺失 ⇒ apt reinstall phosh 会覆盖我们的件"
    fi
    if apt-mark showhold 2>/dev/null | grep -qx phosh; then
        say "    hold:   已在位"
    else
        say "    hold:   缺失 ⇒ 升级会换掉 .dpkg-dist"
    fi
    say "    dpkg 版本 = $(dpkg-query -W -f='${Version}' phosh 2>/dev/null || echo '?')"
    say "    iio-sensor-proxy = $(systemctl is-active iio-sensor-proxy 2>/dev/null || true)"
    if [ -f "$DEB" ]; then
        say "    待装件 = $DEB"
        say "      sha256 = $(deb_bin_sha)"
    else
        say "    待装件 = 未找到（$DEB）"
    fi
    say "    本 boot ClaimAccelerometer 计数 = $(journalctl -u iio-sensor-proxy -b 2>/dev/null | grep -c ClaimAccelerometer || true)"
}

apply() {
    need_root
    [ "${CONFIRM:-}" = yes ] || die "拒装：需要 CONFIRM=yes（本轮口径：只允许 --check）"
    deb_bin_sha >/dev/null
    want_sha=$(deb_bin_sha)

    # 0) 备份现场（留日志，便于回滚核对）
    if [ -e "$BIN" ]; then
        bk=/root/phosh.prelink.$(date +%Y%m%d-%H%M%S)
        cp -a "$BIN" "$bk"
        say "== 备份 $BIN → $bk（sha256 $(sha256sum "$bk" | cut -d' ' -f1)）"
    fi

    # 1) divert：第一次跑会把现有 $BIN（Debian 原件）rename 到 $DIST
    if ! dpkg-divert --list 2>/dev/null | grep -q "$DIVERT_PKG"; then
        say "== 建立 divert（$BIN → $DIST）"
        dpkg-divert --package "$DIVERT_PKG" --divert "$DIST" --rename "$BIN"
    fi
    [ -e "$DIST" ] || die "divert 后 $DIST 不存在，停止（现场保留）"
    if grep -qa -- "$MARKER" "$DIST" 2>/dev/null; then
        die "$DIST 里也是我们的件（重复安装？）⇒ 先手工从 apt 缓存恢复 Debian 原件，再跑 --apply"
    fi

    # 2) 装我们的件（写新文件再 rename，避免覆盖正在执行的 inode）
    say "== 安装 $DEB 里的 /usr/libexec/phosh"
    t=$(mktemp -d)
    dpkg-deb -x "$DEB" "$t"
    install -m 0755 "$t/usr/libexec/phosh" "$BIN.new"
    rm -rf "$t"
    [ "$(sha256sum "$BIN.new" | cut -d' ' -f1)" = "$want_sha" ] || { rm -f "$BIN.new"; die "sha256 与 .deb 不符"; }
    mv -f "$BIN.new" "$BIN"

    # 3) hold（连升级都挡住）
    apt-mark hold phosh >/dev/null 2>&1 || true

    check
    say ""
    say "== 下一步（让新件生效 + 验判据）"
    say "   systemctl restart greetd          # 会话重启一次，phosh 换新件（本轮之后不再需要）"
    say "   然后验：重启代理 → 60 s 内出现新 ClaimAccelerometer"
    say "     journalctl -u iio-sensor-proxy -b | grep -c ClaimAccelerometer   # 记基线 N"
    say "     systemctl restart iio-sensor-proxy; sleep 60"
    say "     journalctl -u iio-sensor-proxy -b --since '-2 min' | grep ClaimAccelerometer   # 应 ≥ N+1"
}

rollback() {
    need_root
    say "== 撤 hold + divert，恢复 Debian 原件"
    apt-mark unhold phosh >/dev/null 2>&1 || true
    if [ -e "$DIST" ]; then
        install -m 0755 "$DIST" "$BIN.new" && mv -f "$BIN.new" "$BIN"
    else
        say "!! $DIST 不存在 ⇒ 走 apt 重装 Debian 包"
        dpkg-divert --package "$DIVERT_PKG" --divert "$DIST" --rename --remove "$BIN" 2>/dev/null || true
        DEBIAN_FRONTEND=noninteractive apt-get install --reinstall -y "phosh=$DEBVER" \
            || die "apt 重装失败；手工：apt-get install --reinstall phosh=$DEBVER"
    fi
    dpkg-divert --package "$DIVERT_PKG" --divert "$DIST" --rename --remove "$BIN" 2>/dev/null || true
    check
    say ""
    say "== 让原件生效：systemctl restart greetd"
}

case "${1:-}" in
    --check)    check ;;
    --apply)    apply ;;
    --rollback) rollback ;;
    *) printf 'usage: %s --check [<deb>] | CONFIRM=yes %s --apply [<deb>] | %s --rollback\n' \
              "$0" "$0" "$0" >&2; exit 2 ;;
esac
