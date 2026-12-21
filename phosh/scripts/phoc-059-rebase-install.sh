#!/bin/sh
# phoc-059-rebase-install.sh — phoc 0.59.0-rebase 件安装/回滚（T92 上机，2026-12-03）
#
# 与 device/out/phoc-059-rebase-20261202/phoc-059-rebase-install-draft.sh 的差别（只有一处，必须保留）：
#   私有 libwlroots-0.20.so 落 /opt/elden-phoc-059（**不是** /usr/local/lib）——原因二条：
#   ① /usr/local/lib 在设备 /etc/ld.so.conf.d/*.conf 里 ⇒ `ldconfig` 会把同名 SONAME 全局顶掉 Debian 件；
#   ② §43 门 B7 把 /usr/local 下含 phoc/phosh 的路径一律判 FAIL（登记白名单只对历史遗留件开口）。
#   对应地 phoc 件的 RUNPATH 已 patchelf 成 `$ORIGIN:/opt/elden-phoc-059`（件 sha 与出件时不同，见调用处的 sha）。
#
# 两层防护（PITFALLS #654）：① dpkg-divert --package + --rename ② apt-mark hold phoc。
# 用法（设备上，root）：
#   sh phoc-059-rebase-install.sh --check
#   sh phoc-059-rebase-install.sh --install <phoc 文件> <libwlroots 文件>
#   sh phoc-059-rebase-install.sh --uninstall
set -eu
BIN=/usr/bin/phoc
DIST=$BIN.dpkg-dist
LIBDIR=/opt/elden-phoc-059
DIVERT_PKG=elden-phoc-059-override
say() { printf '%s\n' "$*"; }
die() { printf '!! %s\n' "$*" >&2; exit 1; }

check() {
    say "== 现状"
    for f in "$BIN" "$DIST" "$LIBDIR/libwlroots-0.20.so"; do
        if [ -e "$f" ]; then
            say "    $f = $(sha256sum "$f" | cut -c1-16) ($(stat -c%s "$f") B)"
        else
            say "    $f 不存在"
        fi
    done
    dpkg-divert --list 2>/dev/null | grep -q "$DIVERT_PKG" && say "    divert: 在位" || say "    divert: *** 缺失 ***"
    apt-mark showhold 2>/dev/null | grep -qx phoc && say "    hold: 在位" || say "    hold: *** 缺失 ***"
    say "    RUNPATH: $(patchelf --print-rpath "$BIN" 2>/dev/null || echo '(无 patchelf)')"
    # 行为判据：四枚补丁标记任一缺失即说明被换回上游件
    for m in phoc-gesture-edge-swipe linux_drm_syncobj input_popup edge_swipe; do
        grep -qa -- "$m" "$BIN" 2>/dev/null && say "    补丁标记 $m: 存在" || say "    补丁标记 $m: 缺失"
    done
}

install_all() {
    phoc_src=$1; lib_src=$2
    [ "$(id -u)" = 0 ] || die "需要 root"
    [ -f "$phoc_src" ] && [ -f "$lib_src" ] || die "用法: --install <phoc> <libwlroots-0.20.so>"
    dpkg-divert --list 2>/dev/null | grep -q "$DIVERT_PKG" || \
        dpkg-divert --package "$DIVERT_PKG" --divert "$DIST" --rename "$BIN"
    if grep -qa phoc-gesture-edge-swipe "$DIST" 2>/dev/null; then
        say "== .dpkg-dist 里也是自编件 ⇒ 从 apt 缓存恢复原件"
        cache=$(find /var/cache/apt/archives -name 'phoc_*.deb' 2>/dev/null | head -1)
        [ -n "$cache" ] || die "无 apt 缓存，请手工提供 forky phoc 0.59.0-1 原件"
        t=$(mktemp -d); dpkg-deb -x "$cache" "$t"; cp -a "$t/usr/bin/phoc" "$DIST.new"; mv -f "$DIST.new" "$DIST"; rm -rf "$t"
    fi
    install -d -m 0755 "$LIBDIR"
    install -m 0644 "$lib_src" "$LIBDIR/libwlroots-0.20.so.new" && mv -f "$LIBDIR/libwlroots-0.20.so.new" "$LIBDIR/libwlroots-0.20.so"
    install -m 0755 "$phoc_src" "$BIN.new" && mv -f "$BIN.new" "$BIN"
    apt-mark hold phoc >/dev/null
    check
    say "== 完成。重启会话生效：systemctl restart greetd"
}

uninstall_all() {
    [ "$(id -u)" = 0 ] || die "需要 root"
    say "== 回滚：apt-mark unhold + 撤 divert（--rename 把 .dpkg-dist 改名回 $BIN）+ 删私有 lib"
    apt-mark unhold phoc >/dev/null 2>&1 || true
    # 顺序要紧（2026-12-03 实测）：先撤 divert（dpkg 自己把 .dpkg-dist 改名回 $BIN）；
    # 之前先 install 回页面再 --remove 会报「会覆盖 /usr/bin/phoc」并留下 divert。
    if dpkg-divert --list 2>/dev/null | grep -q "$DIVERT_PKG"; then
        rm -f "$BIN"
        dpkg-divert --package "$DIVERT_PKG" --divert "$DIST" --rename --remove "$BIN"
    elif [ -e "$DIST" ]; then
        install -m 0755 "$DIST" "$BIN.new" && mv -f "$BIN.new" "$BIN"
    fi
    rm -rf "$LIBDIR"
    check
    say "== 记得 systemctl reset-failed greetd && systemctl restart greetd"
}

case "${1:-}" in
    --check)     check ;;
    --install)   [ $# -ge 3 ] || die "用法: $0 --install <phoc> <libwlroots-0.20.so>"; install_all "$2" "$3" ;;
    --uninstall) uninstall_all ;;
    *) printf 'usage: %s --check | --install <phoc> <lib> | --uninstall\n' "$0" >&2; exit 2 ;;
esac
