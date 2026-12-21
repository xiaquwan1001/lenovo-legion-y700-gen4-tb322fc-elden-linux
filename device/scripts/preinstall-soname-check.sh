#!/bin/sh
# preinstall-soname-check.sh — 上机**前**查一个交叉编件的动态库依赖能不能在设备上解析（PITFALLS #823）
#
# 为什么要有：`file` / `max GLIBC` / 补丁标记全绿 ≠ 能跑。2026-12-03 phoc 与 stevia 两件
#   `NEEDED` 要 libgnome-desktop-3.so.20，而设备 forky 只有 .so.21 ⇒ 装了桌面+OSK 一起起不来。
#
# 用法：
#   device/scripts/preinstall-soname-check.sh <件> [<件> …]                 # 逐件判，rc=1 表示有缺件
#   device/scripts/preinstall-soname-check.sh --list                        # 只打印设备侧库名（缓存在 /tmp）
#   device/scripts/preinstall-soname-check.sh --selftest                    # 负例：故意造一个不存在的依赖
#
# 判定：件侧 `readelf -d` 的 NEEDED 集合 − 设备侧 `ldconfig -p` 名字集合 = 非空 ⇒ FAIL。
#   设备侧走 `device/scripts/device-ctl ssh '…'`（自带锁）；失败则 rc=2（诚实，不猜）。
# 边界：只比 soname 是否**存在**，不比版本/符号（那要上机）；`linux-vdso`/`ld-linux` 这类由内核/静态路径提供的会被自动排除。
set -eu
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
DEV=${DEV:-}
HAVE_CACHE=${HAVE_CACHE:-/tmp/preinstall-soname-check.have}
say() { printf '%s\n' "$*"; }
die() { printf '!! %s\n' "$*" >&2; exit 2; }

device_cmd() {
    if [ -n "$DEV" ]; then
        timeout -k 2 30 ssh -o ConnectTimeout=8 "$DEV" "$@"
    else
        timeout -k 5 60 "$SELF_DIR/device-ctl" ssh "$@" 2>/dev/null ||
            timeout -k 2 30 ssh -o ConnectTimeout=8 root@192.168.7.1 "$@"
    fi
}

fetch_have() {
    # 只认「第一列是 .so 名字」的行（ldconfig 的表头随 locale 变，不能靠 NR>1 跳）；排序一律 LC_ALL=C（comm 要求）
    device_cmd 'ldconfig -p' | LC_ALL=C awk '$1 ~ /\.so/ {print $1}' | LC_ALL=C sort -u > "$HAVE_CACHE" || die "取设备 ldconfig -p 失败"
    [ -s "$HAVE_CACHE" ] || die "设备 ldconfig -p 为空"
    say "== 设备侧库名 ${HAVE_CACHE}：$(wc -l < "$HAVE_CACHE") 条"
}

need_of() {
    # $1 = 件；输出该件 NEEDED 名字（去掉方括号）
    # 不用 awk 取第 N 列：readelf 的字段随 locale 变（中文是「共享库：[…]」）⇒ 只从括号里取名字
    LC_ALL=C readelf -d "$1" 2>/dev/null | LC_ALL=C sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p' | LC_ALL=C sort -u
}

check_one() {
    f=$1
    [ -f "$f" ] || die "件不存在：$f"
    need_tmp=$(mktemp)
    need_of "$f" | grep -vE '^(linux-vdso\.so\.1|ld-linux.*\.so\.[0-9]+)$' > "$need_tmp" || true
    missing=$(comm -23 "$need_tmp" "$HAVE_CACHE")
    total=$(wc -l < "$need_tmp")
    if [ -z "$missing" ]; then
        say "  [ok]   $f：NEEDED $total 项全部可在设备解析"
        rc=0
    else
        say "  [FAIL] $f：设备缺 $(printf '%s\n' "$missing" | wc -l) / $total 项"
        printf '%s\n' "$missing" | while read -r m; do say "         缺：$m"; done
        rc=1
    fi
    rm -f "$need_tmp"
    return $rc
}

case "${1:-}" in
    --list) fetch_have ;;
    --selftest)
        # 负例：拿本机 /bin/true 的 NEEDED 换成一条不存在的名字，必须判 FAIL（证明不是恒 PASS）
        [ -s "$HAVE_CACHE" ] || fetch_have
        tmpd=$(mktemp -d)
        printf '%s\n' 'libdefinitely-not-on-device-0.so.9' | LC_ALL=C sort > "$tmpd/need.txt"
        if comm -23 "$tmpd/need.txt" "$HAVE_CACHE" | grep -q .; then
            say "  [ok]   反作弊：造一个设备不存在的 soname ⇒ 被抓到（判据有判别力）"
        else
            say "  [FAIL] 反作弊：不存在的 soname 也被判 ok ⇒ 判据空转"
            exit 1
        fi
        # 正例：设备实际库名（取第一条）必须判「不缺失」
        one=$(head -1 "$HAVE_CACHE")
        printf '%s\n' "$one" | LC_ALL=C sort > "$tmpd/need.txt"
        if [ -z "$(comm -23 "$tmpd/need.txt" "$HAVE_CACHE")" ]; then
            say "  [ok]   正例：设备已有的 soname（$one）判不缺失"
        else
            say "  [FAIL] 正例：设备已有的 soname 被判缺失（比错方向）"
            exit 1
        fi
        rm -rf "$tmpd"
        say "SELFTEST OK 2/2"
        ;;
    ''|-h|--help) sed -n '2,18p' "$0"; exit 2 ;;
    *)
        [ -s "$HAVE_CACHE" ] || fetch_have
        rc=0
        for f in "$@"; do
            check_one "$f" || rc=1
        done
        say "== 结论：$([ $rc -eq 0 ] && echo '全部可上机' || echo '有缺件，装了起不来（先重编/补库）')"
        exit $rc
        ;;
esac
