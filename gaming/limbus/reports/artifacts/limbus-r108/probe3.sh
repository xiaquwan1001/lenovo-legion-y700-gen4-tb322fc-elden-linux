#!/usr/bin/env bash
# r108 lane D 补读（第三锁窗）：U4 品牌串按 token 精算 + cell/host /proc/modules 全文比对
set -uo pipefail
cd /home/xuqianhui/y700-elden || exit 2
OUT=/home/xuqianhui/y700-elden/out/limbus-r108
ADB=10.177.0.2:5555
say(){ printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*"; }
r(){ timeout -k 5 90 ssh elden-root "$@"; }
acell(){
  local b64
  b64=$(printf '%s\n' "$1" | base64 -w0)
  timeout -k 5 120 ssh elden "ADB_GUARD_TIMEOUT=80 adb -s $ADB shell 'echo $b64 | base64 -d | sh'" 2>&1
}

say "P3-1. cell /proc/modules + /proc/kallsyms brand tokens (refined)"
CELL_KALL=$(
acell 'echo "=== perms ==="; ls -l /proc/modules /proc/kallsyms /sys/module 2>&1
echo "=== /proc/modules full ==="; cat /proc/modules
echo "=== /proc/modules sha256 ==="; sha256sum /proc/modules 2>&1
echo "=== brand token counts in kallsyms ==="
for t in droidloom elden kernelsu sukisu rust; do
  echo "$t raw=$(grep -ic "$t" /proc/kallsyms 2>/dev/null)"
done
echo "droidloom_lines=$(grep -i droidloom /proc/kallsyms 2>/dev/null | head -5)"
echo "elden_lines=$(grep -i elden /proc/kallsyms 2>/dev/null | head -5)"
echo "kernelsu_lines=$(grep -i kernelsu /proc/kallsyms 2>/dev/null | head -5)"
echo "sukisu_lines=$(grep -i sukisu /proc/kallsyms 2>/dev/null | head -5)"
echo "rust_excl_trust=$(grep -iE "rust" /proc/kallsyms 2>/dev/null | grep -ivE "trust" | wc -l)"
echo "rust_excl_trust_sample=$(grep -iE "rust" /proc/kallsyms 2>/dev/null | grep -ivE "trust" | grep -cE "rust_binder|rust_helper|_R")"
echo "=== cell /sys top ==="; ls /sys 2>&1 | tr "\n" " "; echo
echo "=== cell /sys/class count ==="; ls /sys/class 2>&1 | wc -l
echo "=== cell /proc/modules brand token counts ==="
for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/modules 2>/dev/null)"; done'
)
printf '%s\n' "$CELL_KALL" | tee "$OUT/step4b-U4-cell-tokens.log"

say "P3-2. host /proc/modules + /proc/kallsyms brand tokens (refined)"
HOST_KALL=$(
r 'echo "=== perms ==="; ls -l /proc/modules /proc/kallsyms /sys/module 2>&1
echo "=== /proc/modules full ==="; cat /proc/modules
echo "=== /proc/modules sha256 ==="; sha256sum /proc/modules 2>&1
echo "=== brand token counts in kallsyms ==="
for t in droidloom elden kernelsu sukisu rust; do echo "$t raw=$(grep -ic "$t" /proc/kallsyms 2>/dev/null)"; done
echo "droidloom_lines=$(grep -i droidloom /proc/kallsyms 2>/dev/null | head -5)"
echo "elden_lines=$(grep -i elden /proc/kallsyms 2>/dev/null | head -5)"
echo "kernelsu_lines=$(grep -i kernelsu /proc/kallsyms 2>/dev/null | head -5)"
echo "sukisu_lines=$(grep -i sukisu /proc/kallsyms 2>/dev/null | head -5)"
echo "rust_excl_trust=$(grep -iE "rust" /proc/kallsyms 2>/dev/null | grep -ivE "trust" | wc -l)"
echo "rust_excl_trust_sample=$(grep -iE "rust" /proc/kallsyms 2>/dev/null | grep -ivE "trust" | grep -cE "rust_binder|rust_helper|_R")"
echo "=== host /sys/module brand token counts ==="
for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(ls /sys/module 2>/dev/null | grep -ic "$t")"; done
echo "=== host /proc/modules brand token counts ==="
for t in droidloom elden kernelsu sukisu rust; do echo "$t=$(grep -ic "$t" /proc/modules 2>/dev/null)"; done'
)
printf '%s\n' "$HOST_KALL" | tee "$OUT/step4b-U4-host-tokens.log"

say "DONE3 (read-only; no launch, no cell restart)"
