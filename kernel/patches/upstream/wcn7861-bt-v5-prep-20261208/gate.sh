#!/bin/bash
# gate.sh —— wcn7861-bt-v5 的机检门（可重跑）。用法：
#   ./gate.sh <干净内核树>                  # 正跑：apply → dt_binding_check(按诊断文本判) → reverse
#   ./gate.sh <树> --selftest              # 判别力 NEG①：把例子里的 firmware-name 换成空行 ⇒ 必须红（required）
#   ./gate.sh <树> --selftest-minitems     # 判别力 NEG②（v5 新增）：例子只写 1 条 ⇒ 必须红（minItems: 2）
# 约定树 = /tmp/pf-v4 @ fe6ff8d5d675c = v7.4-rc5（见 BASELINE.tsv）。
# 为什么按文本判而不是 rc：内核里 cmd_dtb_check 与 CHKDT 都带 `|| true`（#470/#471），
# dt_binding_check 对 schema 诊断恒返回 0，只有 YAML 语法错才非 0。
set -uo pipefail
# dtschema（dt-doc-validate/dt-mk-schema）装在用户 pip bin；pi-node 的 PATH 不含 ~/.local/bin（#本轮实测）
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
TREE=${1:?用法: gate.sh <干净内核树> [--selftest|--selftest-minitems]}
MODE=${2:-}
SERIES=$(cd "$(dirname "$0")" && pwd)
P=$(ls -1 "$SERIES"/000[0-9]-*.patch | head -1)
SCHEMA=Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml
WORK=$(mktemp -d)
cleanup() { git -C "$TREE" apply -R --quiet "$WORK/p.patch" 2>/dev/null; rm -rf "$WORK"; }
trap cleanup EXIT

cp "$P" "$WORK/p.patch"
case "$MODE" in
--selftest)
	# 行数不变的突变：例子里的必填项换成空行 ⇒ YAML 合法、schema 必红
	sed -i 's|^+            firmware-name = .*|+|' "$WORK/p.patch"
	echo "== selftest：例子里的 firmware-name 已换成空行（门应判红：required）" ;;
--selftest-minitems)
	# v5 新 NEG（bot 8fe020bd）：只写 1 条 ⇒ qcom,bluetooth-common 的 minItems:1 挡不住，v5 的 then 应判红
	sed -i 's|^+            firmware-name = "nvm.bin", "rampatch.bin";|+            firmware-name = "nvm.bin";|' "$WORK/p.patch"
	grep -q '^+            firmware-name = "nvm.bin";$' "$WORK/p.patch" || { echo "❌ minitems 突变没打上（补丁形态变了？）"; exit 2; }
	echo "== selftest-minitems：例子里的 firmware-name 已只写 1 条（门应判红：minItems: 2）" ;;
esac

git -C "$TREE" apply --check "$WORK/p.patch" || { echo "❌ apply --check 失败（树不干净或基线不符）"; exit 2; }
git -C "$TREE" apply "$WORK/p.patch" || { echo "❌ apply 失败"; exit 2; }

LOG="$WORK/dtbc.log"
BUILD_SLOT=${BUILD_SLOT:-$(command -v build-slot || echo "$HOME/.local/bin/build-slot")}
JOBS=$("$BUILD_SLOT" free 2>/dev/null || echo 4)
[ "$JOBS" -ge 1 ] 2>/dev/null || JOBS=4
( cd "$TREE" && make -j"$JOBS" dt_binding_check DT_SCHEMA_FILES="$SCHEMA" ) > "$LOG" 2>&1
RC=$?
BAD=$(grep -E "'[^']*' (is a required property|was unexpected)|is too short|Additional properties are not allowed|qcom,wcn7850-bt\.yaml:[0-9]+:[0-9]+:" "$LOG")
echo "== dt_binding_check rc=$RC  诊断(本文件)=${BAD:-无}"

FAIL=0
[ "$RC" -eq 0 ] || { echo "❌ dt_binding_check 非 0（$RC）"; FAIL=1; }
[ -z "$BAD" ] || { echo "❌ 本 binding 有 schema 诊断"; FAIL=1; }
# 例子 dtb 必须真产出（DTEX 行）——否则是空跑
grep -q 'DTEX.*qcom,wcn7850-bt\.example\.dts' "$LOG" || { echo "❌ 没有 DTEX 该 binding 的例子（门空跑）"; FAIL=1; }

if [ "$MODE" = "--selftest" ] || [ "$MODE" = "--selftest-minitems" ]; then
	if [ "$FAIL" -ne 0 ]; then echo "SELFTEST PASS（门能判红）"; exit 0; fi
	echo "SELFTEST FAIL（突变后门仍然绿 ⇒ 门没有判别力）"; exit 1
fi

[ "$FAIL" -eq 0 ] && echo "GATE PASS"
exit "$FAIL"
