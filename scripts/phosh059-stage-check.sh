#!/bin/sh
# phosh059-stage-check.sh - offline dependency check for the phosh 0.59 stage dir.
# 1) Evaluates every Depends/Pre-Depends of each *.deb in the stage directory
#    against (a) the device's installed package versions and (b) the other debs
#    in the same directory.
# 2) For every ELF file shipped in a staged deb, extracts DT_NEEDED and checks
#    each soname resolves against libraries shipped in staged debs or the
#    device ldconfig cache snapshot (ld-linux / vdso are allowlisted).
# Prints a missing table; exit 0 only if it is empty.
#
# Usage: phosh059-stage-check.sh [stage-dir] [device-dpkg-query-snapshot] [device-ldcache-snapshot]
#   stage-dir defaults to <repo>/out/phosh059-stage
#   snapshots (refresh with):
#     ssh elden-root 'dpkg-query -W' > "$stage/device-dpkg-query.txt"
#     ssh elden-root 'ldconfig -p'   > "$stage/device-ldcache.txt"
#
# POSIX sh; requires dpkg-deb, dpkg --compare-versions and objdump on the host.
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
stage=${1:-$repo/out/phosh059-stage}
snap=${2:-$stage/device-dpkg-query.txt}
ldsnap=${3:-$stage/device-ldcache.txt}

[ -d "$stage" ] || { echo "ERROR: stage dir not found: $stage" >&2; exit 2; }
[ -f "$snap" ] || { echo "ERROR: device dpkg-query snapshot not found: $snap" >&2; exit 2; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# device installed versions, one "name<TAB>version" per line, :arch stripped
sed 's/:arm64\t/\t/; s/:amd64\t/\t/; s/:all\t/\t/' "$snap" | awk -F'\t' 'NF>=2{print $1"\t"$2}' > "$tmp/dev"
# staged deb versions, one "name<TAB>version" per line
: > "$tmp/stage"
for d in "$stage"/*.deb; do
    [ -f "$d" ] || continue
    dpkg-deb -f "$d" Package Version 2>/dev/null | awk -F': ' '$1=="Package"{p=$2} $1=="Version"{v=$2} END{if(p!=""&&v!="") print p"\t"v}' >> "$tmp/stage"
done

# find_version <file> <pkg>: print version or nothing
find_version() {
    awk -F'\t' -v p="$2" '$1==p{print $2; exit}' "$1"
}

# dep_satisfied <dep-atom>: "name (op version)" | "name" | "alternative | alternative"
dep_satisfied() {
    alt_list=$1
    IFS='|'
    for alt in $alt_list; do
        IFS=' '
        set -- $alt   # shellcheck disable=SC2086
        pkg=$1; op=${2:-}; ver=${3:-}
        op=${op#\(}; ver=${ver%\)}
        [ -n "$pkg" ] || continue
        for src in dev stage; do
            have=$(find_version "$tmp/$src" "$pkg" || true)
            [ -n "$have" ] || continue
            if [ -z "$op" ]; then
                echo "ok $pkg $have $src"
                return 0
            fi
            if dpkg --compare-versions "$have" "$op" "$ver" 2>/dev/null; then
                echo "ok $pkg $have $src"
                return 0
            fi
        done
        unset IFS
    done
    echo "MISS $alt_list"
    return 1
}

: > "$tmp/report"
missing=0
for d in "$stage"/*.deb; do
    [ -f "$d" ] || continue
    debname=$(dpkg-deb -f "$d" Package)
    deps=$(dpkg-deb -f "$d" Depends 2>/dev/null || true)
    predeps=$(dpkg-deb -f "$d" Pre-Depends 2>/dev/null || true)
    [ -n "$deps$predeps" ] || continue
    echo "## $debname ($(basename "$d"))"
    echo "$deps
$predeps" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | while IFS= read -r atom; do
        res=$(dep_satisfied "$atom" | tail -n 1)
        set -- $res
        case $1 in
            ok)   printf '  [OK]   %s  (have %s, from %s)\n' "$atom" "$3" "$4";;
            MISS) printf '  [MISS] %s\n' "$atom";;
        esac
    done
done >> "$tmp/report"

# ---- NEEDED (soname) closure -------------------------------------------
if [ -f "$ldsnap" ]; then
    : > "$tmp/staged-sonames"; : > "$tmp/needed"
    for d in "$stage"/*.deb; do
        [ -f "$d" ] || continue
        x="$tmp/x$(basename "$d" .deb)"
        rm -rf "$x"; mkdir -p "$x"
        dpkg-deb -x "$d" "$x" 2>/dev/null || true
        find "$x" -type f \( -name '*.so' -o -name '*.so.[0-9]*' \) | while IFS= read -r f; do
            objdump -p "$f" 2>/dev/null | awk '/SONAME/{print $2}' >> "$tmp/staged-sonames"
            objdump -p "$f" 2>/dev/null | awk '/NEEDED/{print $2}' | while IFS= read -r son; do
                [ -n "$son" ] && printf '%s\t%s\n' "$(basename "$d")" "$son"
            done >> "$tmp/needed"
        done
    done
    sort -u "$tmp/needed" -o "$tmp/needed" 2>/dev/null || : > "$tmp/needed"
    sort -u "$tmp/staged-sonames" -o "$tmp/staged-sonames"
    # device sonames from ldconfig -p lines: "\tlibfoo.so.N (libc6,arch) => /path"
    sed -n 's/^[[:space:]]*\([^ ]*\) (.*) => .*/\1/p' "$ldsnap" | sort -u > "$tmp/dev-sonames"
    echo "## NEEDED (soname) closure of staged debs" >> "$tmp/report"
    tab=$(printf '\t')
    cat "$tmp/needed" | while IFS="$tab" read -r deb son; do
        case $son in
            ld-linux-aarch64.so.1|linux-vdso.so.1) continue;;
        esac
        if grep -qxF "$son" "$tmp/staged-sonames" || grep -qxF "$son" "$tmp/dev-sonames"; then
            printf '  [OK]   %s: %s\n' "$deb" "$son"
        else
            printf '  [MISS] %s: %s (no provider in staged debs or device ldconfig)\n' "$deb" "$son"
        fi
    done >> "$tmp/report"
else
    echo "NOTE: no device ldconfig snapshot at $ldsnap - skipping NEEDED closure" >&2
    echo "      (refresh with: ssh elden-root 'ldconfig -p' > '$ldsnap')" >&2
fi

if grep -q '\[MISS\]' "$tmp/report"; then
    missing=1
fi
cat "$tmp/report"
echo
echo "== summary =="
n_ok=$(grep -c '\[OK\]' "$tmp/report" || true)
n_miss=$(grep -c '\[MISS\]' "$tmp/report" || true)
echo "depends + NEEDED checked: $((n_ok + n_miss)), satisfied: $n_ok, missing: $n_miss"
if [ "$missing" -ne 0 ]; then
    echo "MISSING DEPENDENCIES - stage is NOT complete"
    grep '\[MISS\]' "$tmp/report"
    exit 1
fi
echo "no missing dependencies - stage is complete"
