#!/bin/bash
# 64-human-ledger.sh — §64 「人工待办」多入口一致性门（A 格式 / B 归档律 / C 跨入口）。
#
# 立此节的原因（2026-12-12 r90，reports/human-entries-audit-20261212.md）：
# `TASKS/HUMAN.md` 声称是人工项唯一真源，实测写入面 = **8 个物理文件 + 1 个 ledger**（H/B/T 三套编号、
# 3 种行格式、1 处编号复用），而**没有任何门**校验它们之间的一致性 —— 唯一读 HUMAN.md 的
# `scripts/no-send-claim-check.py` 只查「文中自述已发 vs SENT/台账」。后果已实测：
# 已办 21 行长期留在 §A/§B 当月待办（本轮才归档），INDEX §0 各轮段「待你 = H43、H41」被当现状读。
#
# 判据（本体 = scripts/human-ledger-check.py，本节只是外壳）：
#   ① `--selftest` 必须 **6/6 PASS**（绿样本含「✅ 部分裁定」反例 / 格式漂移必红 / 已办未归档必红 /
#      跨入口过期必 WARN / **有口径声明则降级为计数** / 缺 HUMAN.md 必 rc=2 不当绿）。
#   ② `--check` 若 rc=1 ⇒ [FAIL] 逐条（A 格式 / B 归档律）。
#   ③ `--check` 若 rc=2 ⇒ [warn] SKIP（不可判：缺件/不可读），**不当 PASS**。
#   ④ C 类跨入口 ⇒ [warn] 聚合一行；该文件若已写「口径声明」（说明 Hxx 是当日快照、现状只读 HUMAN.md）
#      则降级为 [ok] 计数行（条数照打，不静默消失）。
# 分档：纯文本扫描（HUMAN 129 行 + 4 个入口文件）⇒ 秒级，进 fast 档。
. "$(dirname "$0")/_lib.sh"

TOOL="$HELPERS/human-ledger-check.py"

section '64. 人工待办多入口一致性（HUMAN.md 格式/归档律/跨入口）'

if [ ! -f "$TOOL" ]; then
	bad "缺少 scripts/human-ledger-check.py（判据本体）"
	exit 0
fi

# ---------------------------------------------------------------- ① 判据自证
st="$(timeout -k 5 60 python3 "$TOOL" --selftest 2>&1)"
if printf '%s' "$st" | grep -q '== selftest 6/6 PASS =='; then
	ok "判据自证 6/6 PASS（格式漂移/已办未归档必红、部分裁定不误红、跨入口过期必 WARN、有口径声明则降级、缺件 rc=2）"
else
	bad "判据自证未过（期望 6/6）：$(printf '%s' "$st" | tail -1)"
fi

# ---------------------------------------------------------------- ② 真跑
out="$(timeout -k 5 60 python3 "$TOOL" --check --root "$ROOT" 2>&1)"
rc=$?
fails=$(printf '%s\n' "$out" | grep -c '^  \[FAIL\]' || true)
warns=$(printf '%s\n' "$out" | grep -c '^  \[warn\] C 跨入口' || true)
printf '%s\n' "$out" | grep '^  \[info\]' | while IFS= read -r l; do ok "${l#  \[info\] }"; done

if [ "$rc" -eq 0 ]; then
	ok "A 格式 0 违例 / B 归档律 0 违例（在办段无已办泄漏）"
elif [ "$rc" -eq 2 ]; then
	warnf "SKIP：不可判（缺 TASKS/HUMAN.md 或三段缺失）—— 不是绿"
else
	printf '%s\n' "$out" | grep '^  \[FAIL\]' | sed 's/^  \[FAIL\] /bad:/' | while IFS= read -r l; do
		bad "${l#bad:}"
	done
fi

# ---------------------------------------------------------------- ④ C 类
if [ "$warns" -gt 0 ]; then
	# 聚合成一行：历史轮段允许有现在时措辞，但把「哪几处」压进一行，避免每轮刷 5 条噪声
	locs=$(printf '%s\n' "$out" | grep '^  \[warn\] C 跨入口' \
		| sed -e 's/^  \[warn\] C 跨入口：//' -e 's/ 用现在时措辞提到/:/' -e 's/（不在在办集合）.*//' \
		| paste -sd ';' -)
	warnf "C 跨入口 ${warns} 处过期的现在时引用（历史轮段快照，非缺陷；要清零就改指针或加口径行）：${locs}"
else
	ok "C 跨入口：无过期现在时引用"
fi

# 判据本体若整体炸掉（既没 info 也没任何行）⇒ 不许静默通过
if ! printf '%s' "$out" | grep -qE '^  \[(info|FAIL|warn|ok)\]'; then
	bad "判据本体无任何输出（脚本异常）⇒ 本节未核，不当绿"
fi
