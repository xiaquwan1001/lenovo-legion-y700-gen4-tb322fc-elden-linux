#!/usr/bin/env bash
# narrow-decl.sh — 把 cell 镜像里 app_compatibility.xml 的 5 条 sensor feature 收窄成 3 条（T131 收尾，r95）
#
# 为什么：HAL 只提供 accelerometer / light / proximity 三台，但声明面还留着
#   android.hardware.sensor.gyroscope 与 ...compass（r87 B1/B2：宿主机无陀螺/罗盘数据源）
#   ⇒ Play 会据此给应用「能拿到陀螺/罗盘」的假承诺。
#
# 手段：debugfs -w 原地替换一个既有文件（rm + write + 属主/权限），不挂载、不 root。
#   与 repack.sh 的「只增不改」不同：本脚本**故意**改 1 个既有件，所以断言写的是
#   「恰好 1 删 1 增（同一路径）、内容 sha 等于 payload、e2fsck clean」。
#
# 用法：narrow-decl.sh <入镜像> <出镜像>      （入镜像必须先含 sensors HAL 探针；本脚本不动 HAL）
# 退出码：0=成功；2=前置不满足；3=断言失败
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
IN_IMG="${1:?用法: $0 <入镜像> <出镜像>}"
OUT_IMG="${2:?用法: $0 <入镜像> <出镜像>}"
PAYLOAD="${PAYLOAD:-$HERE/payload/app-compatibility.xml}"
TARGET=/etc/permissions/android.hardware.droidloom_app_compatibility.xml
LSWALK="$REPO/Android/scripts/android-img-lswalk.py"
LOG="$HERE/narrow-decl.log"
t() { timeout -k 5 900 "$@"; }

[ -f "$IN_IMG" ] || { echo "FATAL: 缺入镜像 $IN_IMG" >&2; exit 2; }
[ -f "$PAYLOAD" ] || { echo "FATAL: 缺 payload $PAYLOAD" >&2; exit 2; }
[ -f "$LSWALK" ] || { echo "FATAL: 缺 $LSWALK" >&2; exit 2; }
: > "$LOG"
say() { printf '%s\n' "$*" | tee -a "$LOG"; }

say "== 入镜像 =="
t sha256sum "$IN_IMG" | tee -a "$LOG"

# 前置：目标文件必须已存在（「只在已注入 HAL 的镜像上做声明面收窄」）
BEFORE=$(t debugfs -R "cat $TARGET" "$IN_IMG" 2>/dev/null | sha256sum | cut -d' ' -f1)
if [ -z "$BEFORE" ] || [ "$BEFORE" = "$(printf '' | sha256sum | cut -d' ' -f1)" ]; then
  say "FATAL: 入镜像里没有 $TARGET（先在基础镜像上跑 repack.sh）"; exit 2
fi
say "before_sha=$BEFORE  payload_sha=$(sha256sum "$PAYLOAD" | cut -d' ' -f1)"
grep -c 'android.hardware.sensor\.' <(t debugfs -R "cat $TARGET" "$IN_IMG" 2>/dev/null) | sed 's/^/before_sensor_feature_lines=/'

t cp --reflink=auto "$IN_IMG" "$OUT_IMG" || { echo "FATAL: cp 失败" >&2; exit 2; }
t chmod 0644 "$OUT_IMG"

say "== 替换 $TARGET =="
t debugfs -w -R "rm $TARGET" "$OUT_IMG" 2>&1 | tee -a "$LOG"
t debugfs -w -R "write $PAYLOAD $TARGET" "$OUT_IMG" 2>&1 | tee -a "$LOG"
for spec in "mode 0100644" "uid 0" "gid 0"; do
  t debugfs -w -R "sif $TARGET $spec" "$OUT_IMG" 2>&1 | tee -a "$LOG"
done

AFTER=$(t debugfs -R "cat $TARGET" "$OUT_IMG" 2>/dev/null | sha256sum | cut -d' ' -f1)
say "after_sha=$AFTER"
say "after_sensor_feature_lines=$(t debugfs -R "cat $TARGET" "$OUT_IMG" 2>/dev/null | grep -c 'android.hardware.sensor\.')"

say "== e2fsck -fn =="
t e2fsck -fn "$OUT_IMG" 2>&1 | tail -8 | tee -a "$LOG"
FSOK=${PIPESTATUS[0]}

say "== 全树对账（元数据）=="
t python3 "$LSWALK" --img "$IN_IMG"  --root / --out "$HERE/narrow-tree-in.tsv"  --max-depth 12 --jobs 8
t python3 "$LSWALK" --img "$OUT_IMG" --root / --out "$HERE/narrow-tree-out.tsv" --max-depth 12 --jobs 8
diff -u "$HERE/narrow-tree-in.tsv" "$HERE/narrow-tree-out.tsv" > "$HERE/narrow-tree-diff.txt" || true
ADD=$(grep -c '^+[^+]' "$HERE/narrow-tree-diff.txt" || true)
REM=$(grep -c '^-[^-]' "$HERE/narrow-tree-diff.txt" || true)
say "added=$ADD removed=$REM"
grep -E '^[+-][^+-]' "$HERE/narrow-tree-diff.txt" | tee -a "$LOG"

say "== 结果 =="
t sha256sum "$OUT_IMG" | tee -a "$LOG"
if [ "$FSOK" != 0 ] || [ "$ADD" != 1 ] || [ "$REM" != 1 ] || [ "$AFTER" != "$(sha256sum "$PAYLOAD" | cut -d' ' -f1)" ]; then
  say "ASSERT_FAIL"; exit 3
fi
say "OK"
