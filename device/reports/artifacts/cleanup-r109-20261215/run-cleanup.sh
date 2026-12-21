#!/bin/bash
# run-cleanup.sh — r109 lane D CLEANUP-ARCHIVE：可重建大件的清单→归档账→删除（可复算）
#
# 用法：bash reports/artifacts/cleanup-r109-20261215/run-cleanup.sh [--apply]
#   默认 dry-run（只出清单/账，不删）；--apply 才 rm -rf 白名单路径。
# 账：backup/cleanup-r109-20261215/{MANIFEST.md,SHA256SUMS,ROLLBACK.sh,inventories/,pre-state/,post-state/}
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
BK="$REPO/backup/cleanup-r109-20261215"
LOG="$REPO/reports/artifacts/cleanup-r109-20261215"
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1
cd "$REPO" || exit 2
mkdir -p "$BK/inventories" "$BK/pre-state" "$BK/post-state" "$LOG"

# ---- 删除白名单（13 项，逐条有裁定见 ../reports/cleanup-r109-20261215.md §3）----
REL_ITEMS=(
  "out/droidloom-supervisor-repro/target-origpath|DROIDLOOM-TARGET"
  "out/droidloom-supervisor-repro/target-gnuld|DROIDLOOM-TARGET"
  "out/droidloom-supervisor-repro/target-pathcheck|DROIDLOOM-TARGET"
  "out/limbus-bootimage-r30-20261206/target-origpath|R30-TARGET"
  "out/limbus-localversion-ab-20261206/modstage/lib/modules/7.3.6-generic-ga6726a2def8f/kernel|AB-KERNEL-MODULES"
  "out/limbus-howto-20261205/ex|HOWTO-EX"
  "out/limbus-t57-20261205/props|T57-PROPS"
  "out/phoc-p2-trixie-r72/b-v1|R72-BUILD"
  "out/phoc-p2-trixie-r72/b-v2|R72-BUILD"
  "out/phoc-p2-trixie-r72/b-v12|R72-BUILD"
  "out/phoc-stack-r65/_b-stack|R65-BUILD"
  "out/sensors-r94/tree64|R94-TREE64"
  "$HOME/elden-cache/out/fastrpc1-20261126/boot-elden-fastrpc1.img|CACHE-FASTRPC1-DUP"
)

# ---- 清理前读数（df / du -sb）----
{
  echo "== pre-state $(date -Iseconds)"
  echo "-- df -B1 /"; df -B1 / | tail -1
  echo "-- du -sb"; for d in out reports .pi backup archive "$HOME/elden-cache" /tmp; do
    [ -e "$d" ] && du -sb "$d" 2>/dev/null
  done
  echo "-- per-item du -sb"
  for it in "${REL_ITEMS[@]}"; do
    p=${it%%|*}; du -sb "$p" 2>/dev/null
  done
} | tee "$BK/pre-state/readings.txt"

# ---- 逐件清单（路径 / 类型 / 字节 [ / sha256 for 小件 ]）----
slug_of() { # path -> 文件名 slug
  local p=${1#"$HOME"/}
  p=${p#"$REPO"/}
  echo "$p" | tr '/' '_' | sed 's/[^A-Za-z0-9_.-]/_/g'
}
for it in "${REL_ITEMS[@]}"; do
  p=${it%%|*}; kind=${it##*|}; slug=$(slug_of "$p")
  inv="$BK/inventories/$slug.tsv"
  {
    echo "# path=$p kind=$kind captured=$(date -Iseconds)"
    echo -e "type\trelpath\tbytes"
    if [ -d "$p" ]; then
      find "$p" -mindepth 1 \( -type f -o -type l \) -printf '%y\t%P\t%s\n' | LC_ALL=C sort
    elif [ -L "$p" ]; then
      printf 'l\t%s\t%s\n' "$(basename "$p")" "$(stat -c %s "$p")"
    elif [ -f "$p" ]; then
      printf 'f\t%s\t%s\n' "$(basename "$p")" "$(stat -c %s "$p")"
    else
      echo "MISSING"
    fi
  } > "$inv"
  case "$kind" in HOWTO-EX|T57-PROPS|CACHE-FASTRPC1-DUP)
    if [ -d "$p" ]; then
      ( cd "$p" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum )
    else
      sha256sum "$p" | sed "s#$p#./$(basename "$p")#"
    fi > "$BK/inventories/$slug.sha256"
    ;;
  esac
done

# ---- 删除（仅 --apply）----
if [ "$APPLY" = 1 ]; then
  for it in "${REL_ITEMS[@]}"; do
    p=${it%%|*}
    if [ -e "$p" ]; then
      timeout -k 30 300 rm -rf -- "$p" && echo "DELETED $p" || echo "FAIL-DEL $p"
    else
      echo "ALREADY-ABSENT $p"
    fi
  done | tee "$LOG/apply.log"
fi

# ---- 清理后读数（仅 --apply）----
[ "$APPLY" = 1 ] || { echo "dry-run done (未删任何件；--apply 才删)"; exit 0; }
{
  echo "== post-state $(date -Iseconds)"
  echo "-- df -B1 /"; df -B1 / | tail -1
  echo "-- du -sb"; for d in out reports .pi backup archive "$HOME/elden-cache" /tmp; do
    [ -e "$d" ] && du -sb "$d" 2>/dev/null
  done
  echo "-- per-item exists check"
  for it in "${REL_ITEMS[@]}"; do
    p=${it%%|*}; if [ -e "$p" ]; then echo "STILL-PRESENT $p"; else echo "ABSENT $p"; fi
  done
} | tee "$BK/post-state/readings.txt"
exit 0
