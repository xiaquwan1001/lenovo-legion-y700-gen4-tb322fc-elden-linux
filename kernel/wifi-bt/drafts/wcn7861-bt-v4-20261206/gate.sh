#!/bin/bash
# gate.sh —— wcn7861-bt-v4 的机检门（可重跑）。用法：
#   ./gate.sh <干净内核树>            # 正跑：apply → dt_binding_check(按诊断文本判) → reverse
#   ./gate.sh <干净内核树> --selftest # 判别力自检：把例子里的 firmware-name 换成空行，门必须红
# 约定树 = 基线 worktree（本次用 /tmp/wt-wcn4 @ fe6ff8d5d675c = v7.4-rc5）。
# 为什么按文本判而不是 rc：内核里 cmd_dtb_check 与 CHKDT 都带 `|| true`（#470/#471），
# dt_binding_check 对 schema 诊断恒返回 0，只有 YAML 语法错才非 0。
set -uo pipefail
TREE=${1:?用法: gate.sh <干净内核树> [--selftest]}
MODE=${2:-}
SERIES=$(cd "$(dirname "$0")" && pwd)
P=$(ls -1 "$SERIES"/000[0-9]-*.patch | head -1)
SCHEMA=Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml
WORK=$(mktemp -d)
cleanup() { git -C "$TREE" apply -R --quiet "$WORK/p.patch" 2>/dev/null; rm -rf "$WORK"; }
trap cleanup EXIT

cp "$P" "$WORK/p.patch"
if [ "$MODE" = "--selftest" ]; then
	# 行数不变的突变：例子里的必填项换成空行 ⇒ YAML 合法、schema 必红
	sed -i 's|^+            firmware-name = .*|+|' "$WORK/p.patch"
	echo "== selftest：例子里的 firmware-name 已换成空行（门应判红）"
fi

git -C "$TREE" apply --check "$WORK/p.patch" || { echo "❌ apply --check 失败（树不干净或基线不符）"; exit 2; }
git -C "$TREE" apply "$WORK/p.patch" || { echo "❌ apply 失败"; exit 2; }

LOG="$WORK/dtbc.log"
( cd "$TREE" && make -j4 dt_binding_check DT_SCHEMA_FILES="$SCHEMA" ) > "$LOG" 2>&1
RC=$?
BAD=$(grep -E "'[^']*' (is a required property|was unexpected)|Additional properties are not allowed|qcom,wcn7850-bt\.yaml:[0-9]+:[0-9]+:" "$LOG")
echo "== dt_binding_check rc=$RC  诊断(本文件)=${BAD:-无}"

FAIL=0
[ "$RC" -eq 0 ] || { echo "❌ dt_binding_check 非 0（$RC）"; FAIL=1; }
[ -z "$BAD" ] || { echo "❌ 本 binding 有 schema 诊断"; FAIL=1; }
# 例子 dtb 必须真产出（DTEX 行）——否则是空跑
grep -q 'DTEX.*qcom,wcn7850-bt\.example\.dts' "$LOG" || { echo "❌ 没有 DTEX 该 binding 的例子（门空跑）"; FAIL=1; }

if [ "$MODE" = "--selftest" ]; then
	if [ "$FAIL" -ne 0 ]; then echo "SELFTEST PASS（门能判红）"; exit 0; fi
	echo "SELFTEST FAIL（删掉必填项门仍然绿 ⇒ 门没有判别力）"; exit 1
fi

[ "$FAIL" -eq 0 ] && echo "GATE PASS"
exit "$FAIL"
