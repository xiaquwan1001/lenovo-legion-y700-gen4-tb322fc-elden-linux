#!/usr/bin/env bash
# repack.sh — 在 64 代 vendor.raw.img 上注入 sensors HAL 探针（r94 / T131 路 B）
#
# 注入 5 件（全部为新增，零改动既有件）：
#   /bin/hw/android.hardware.sensors-service   ← 自编 AIDL Sensors HAL (V3)
#   /etc/init/droidloom-sensors.rc
#   /etc/vintf/manifest/droidloom-sensors.xml
#   /lib64/libfmq.so / /lib64/liblog.so        ← 从在役 cell /system/lib64 取的同代件
#
# 手段：debugfs -w 直接改 ext4 镜像（不挂载、不 root）
# 用法：out/sensors-r94/repack.sh [BASE_IMG] [OUT_IMG]
# 退出码：0=成功且差异恰为 5 added；2=前置不满足；3=断言失败
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
BASE="${1:-$HERE/dl64/usr/lib/droidloom/images/images/vendor.raw.img}"
OUT="${2:-$HERE/vendor-r94-sensors.img}"
PAYLOAD="${PAYLOAD:-$HERE/payload}"
LOG="$HERE/repack.log"
LSWALK="$REPO/Android/scripts/android-img-lswalk.py"
t() { timeout -k 5 600 "$@"; }

[ -f "$BASE" ] || { echo "FATAL: 缺基础镜像 $BASE" >&2; exit 2; }
for f in android.hardware.sensors-service droidloom-sensors.rc droidloom-sensors.xml libfmq.so liblog.so; do
  [ -f "$PAYLOAD/$f" ] || { echo "FATAL: 缺 payload/$f" >&2; exit 2; }
done
[ -f "$LSWALK" ] || { echo "FATAL: 缺 $LSWALK" >&2; exit 2; }
: > "$LOG"
say() { printf '%s\n' "$*" | tee -a "$LOG"; }

say "== 基础镜像 =="
t sha256sum "$BASE" | tee -a "$LOG"
t stat -c 'size=%s mtime=%y' "$BASE" | tee -a "$LOG"

t cp --reflink=auto "$BASE" "$OUT" || { echo "FATAL: cp 失败" >&2; exit 2; }
t chmod 0644 "$OUT"

inject() { # <hostfile> <imgpath> <mode>
  say "debugfs -w -R 'write $1 $2'"
  t debugfs -w -R "write $1 $2" "$OUT" 2>&1 | tee -a "$LOG"
  for spec in "mode 0$3" "uid 0" "gid 0"; do
    t debugfs -w -R "sif $2 $spec" "$OUT" 2>&1 | tee -a "$LOG"
  done
}

inject "$PAYLOAD/android.hardware.sensors-service" /bin/hw/android.hardware.sensors-service 100755
inject "$PAYLOAD/droidloom-sensors.rc"             /etc/init/droidloom-sensors.rc            100644
inject "$PAYLOAD/droidloom-sensors.xml"            /etc/vintf/manifest/droidloom-sensors.xml 100644
inject "$PAYLOAD/libfmq.so"                        /lib64/libfmq.so                          100644
inject "$PAYLOAD/liblog.so"                        /lib64/liblog.so                          100644

say "== e2fsck -fn =="
t e2fsck -fn "$OUT" 2>&1 | tail -8 | tee -a "$LOG"
FSOK=${PIPESTATUS[0]}

say "== 全树对账（元数据）=="
t python3 "$LSWALK" --img "$BASE" --root / --out "$HERE/tree-base.tsv" --max-depth 12 --jobs 8
t python3 "$LSWALK" --img "$OUT"  --root / --out "$HERE/tree-r94.tsv"  --max-depth 12 --jobs 8
diff -u "$HERE/tree-base.tsv" "$HERE/tree-r94.tsv" > "$HERE/tree-diff.txt" || true
say "diff 行数=$(grep -c '^[+-]' "$HERE/tree-diff.txt" || true) added=$(grep -c '^+[^+]' "$HERE/tree-diff.txt" || true) removed=$(grep -c '^-[^-]' "$HERE/tree-diff.txt" || true)"
grep -E '^\+[^+]' "$HERE/tree-diff.txt" | tee -a "$LOG"

say "== 内容 sha（新增件）=="
for p in /bin/hw/android.hardware.sensors-service /etc/init/droidloom-sensors.rc \
         /etc/vintf/manifest/droidloom-sensors.xml /lib64/libfmq.so /lib64/liblog.so; do
  t debugfs -R "cat $p" "$OUT" 2>/dev/null | sha256sum | sed "s@-@$p@"
done | tee -a "$LOG"

say "== 结果 =="
ADD=$(grep -c '^+[^+]' "$HERE/tree-diff.txt" || true)
REM=$(grep -c '^-[^-]' "$HERE/tree-diff.txt" || true)
say "fsck_rc=$FSOK added=$ADD removed=$REM out=$OUT"
t sha256sum "$OUT" | tee -a "$LOG"
if [ "$FSOK" != 0 ] || [ "$ADD" != 5 ] || [ "$REM" != 0 ]; then
  say "ASSERT_FAIL"
  exit 3
fi
say "OK"
