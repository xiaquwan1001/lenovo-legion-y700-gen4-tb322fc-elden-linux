#!/bin/bash
# 55-lane-scope.sh — §55 lane 写者边界门（versions/lane-scope.tsv ↔ 工作区真实改动）。
#
# 立此节的原因（2026-12-08 仓库重整，reports/reorg-gates-20261208.md §1.2 ⑨；报告 = reports/reorg-lane-scope-20261208.md）：
#   `.pi/CONCURRENCY.md` §1「单写者／文件归属不重叠」是并发地基，但此前只被 10+ 个派发轮各写一份
#   手写正则守着（`grep -rl 'status --porcelain' .pi/plans/*/gate.sh` = 6 个文件，互相不一致），
#   轮次一归档就等于**无人守**；`scripts/lane.sh` 至今 0 处越界检查。2026-12-08 把判据压成一份真值表
#   （`versions/lane-scope.tsv`）+ 一个实现（`scripts/lane-scope-check.py`），本节只做两件事：
#   静态确认「表与判据还在、还没空转」，并用**当前工作区**真跑一次（干净 ⇒ 绿，越界 ⇒ 点名判红）。
#
# 判据（A 静态 / S 真跑）：
#   A1 表在且够用：数据行 ≥8，且 `ssot`（硬禁区）行覆盖 CONCURRENCY §1 的领域层 SSOT 七类
#      （INDEX / TASKS / DEVICE / RESOURCES / PITFALLS / .githooks / versions）
#   A2 表结构：每行 3 列、lane 与 glob 非空、note 非空（note = 「为什么这条这么划」，空了就是拍脑袋）
#      未知 lane 名 → warn（可能是新角色或打字错：打字错会让该角色的行静默失效）
#   A3 判据本体在且可跑（`--help` rc=0）
#   A4 判据 `--selftest` 绿：3 正（干净 / 本 lane 行 / 父会话）3 负（**白名单外文件必红** / ssot 硬禁区
#      即使 --allow 也红 / 同状态换父会话回绿）—— 证明判据不是恒绿也不是恒红
#   S1 对当前工作区真跑 `--lane parent`（总管是 main 唯一写者 ⇒ 只有「表外未登记」路径判红）：
#      rc=0 ⇒ ok 并报改动条数；rc=1 ⇒ FAIL 逐条点名；rc=2 ⇒ warn（判据未核，不是绿）
#   S2 JSON 形状（ok/changed/violations 三键）在位 —— 输出形态变了不能当绿
#
# `.pi/plans` 一类「归档/报告类路径」为什么默认归父会话、又为什么派单能开：
#   计划目录里的 `gate.sh`/`gates/*.sh` 是**一次性轮次件**（轮次结束即归档，丢弃无损失），
#   所以不值得设成硬禁区卡住派工；但它们也不是 lane 的长期产物区（长期结论写 `reports/`，
#   否则 33-reports-orphan 找不到引用）。表里因此标 `parent`（父会话默认、`--allow` 可打开），
#   与 `ssot`（派单也开不了）区分开。理由与三态语义见 `versions/lane-scope.tsv` 头注释。
#
# 分档：A 段 3 次本地短跑（selftest ≈0.3 s）+ S 段 1 次 `--lane parent`（≈0.15 s）⇒ 进 fast 档。
# 反作弊：本节不自己实现越界判据（否则又是第二套正则）；判别力由 A4 的 `--selftest` 证明。
. "$(dirname "$0")/_lib.sh"

section '55. lane 写者边界（versions/lane-scope.tsv ↔ 工作区真实改动）'

TSV="$ROOT/versions/lane-scope.tsv"
CHECKER="$HELPERS/lane-scope-check.py"

# ---- A1 表在且够用 ----
if [ ! -f "$TSV" ]; then
	bad "A1 缺 versions/lane-scope.tsv（写者边界的唯一真值）→ 恢复它再跑"
else
	_rows=$(awk 'BEGIN{n=0} /^#/ || NF==0 {next} $1=="lane" && $2=="path_glob" {next} {n++} END{print n+0}' "$TSV")
	if [ "${_rows:-0}" -ge 8 ]; then
		ok "A1 归属表在，数据行 $_rows 行（≥8）"
	else
		bad "A1 归属表只有 ${_rows:-0} 行数据（期望 ≥8：至少覆盖 SSOT 禁区 + 主要可写区）"
	fi
	_miss=""
	for want in 'INDEX.md' '.githooks/**' 'TASKS/**' 'DEVICE/**' 'RESOURCES/**' 'PITFALLS/**' 'versions/**'; do
		awk -F'\t' -v g="$want" '$1=="ssot" && $2==g {found=1} END{exit(found?0:1)}' "$TSV" || _miss="$_miss $want"
	done
	if [ -z "$_miss" ]; then
		ok "A1 ssot 硬禁区覆盖领域层 SSOT 七类（INDEX/TASKS/DEVICE/RESOURCES/PITFALLS/.githooks/versions）"
	else
		bad "A1 ssot 段缺：${_miss# }（这七类是 CONCURRENCY §1 的父会话专属面，漏了就是可被 lane 偷写）"
	fi
fi

# ---- A2 表结构 ----
if [ -f "$TSV" ]; then
	_struct=$(awk -F'\t' '
		/^#/ || NF==0 {next}
		$1=="lane" && $2=="path_glob" {next}
		{ if (NF<3 || $1=="" || $2=="" || $3=="") { bad[++nb]=NR } 
		  if ($1!="ssot" && $1!="parent" && $1!~/^(physical-exec|doc-audit-lead|mail-io|code-boundary|impl-worker|verify-worker)$/) unk[$1]=1 }
		END {
		  printf "%d\n", nb+0
		  for (l in unk) printf "UNK %s\n", l
		}' "$TSV")
	_nbad=$(printf '%s\n' "$_struct" | head -1)
	if [ "${_nbad:-0}" -eq 0 ]; then
		ok "A2 表结构合法（每行 lane<TAB>path_glob<TAB>note 三列且非空）"
	else
		bad "A2 表有 ${_nbad} 行不是「三列且非空」（note 空 = 没写为什么这么划）"
	fi
	_unk=$(printf '%s\n' "$_struct" | sed -n 's/^UNK //p' | tr '\n' ' ')
	if [ -z "$_unk" ]; then
		ok "A2 lane 列取值都在已知族内（ssot/parent/6 个角色）"
	else
		warnf "A2 表里出现未知 lane 名：${_unk%（ ）}——若是新角色请同步本节与 .pi/ORCHESTRATION.md §2；若是打字错，该段的行会静默失效"
	fi
fi

# ---- A3/A4 判据本体 ----
if [ ! -f "$CHECKER" ]; then
	bad "A3 缺 scripts/lane-scope-check.py（判据本体）→ 本节退回「只有一张表、没有判据」"
elif ! command -v python3 >/dev/null 2>&1; then
	warnf "A3/A4/S 环境缺 python3：判据未核（不是绿）"
else
	if timeout -k 2 20 python3 "$CHECKER" --help >/dev/null 2>&1; then
		ok "A3 判据本体可跑（--help rc=0）"
	else
		bad "A3 scripts/lane-scope-check.py 跑不起来（--help 非 0）⇒ 判据失效"
	fi
	_rc=0
	_out=$(timeout -k 2 60 python3 "$CHECKER" --selftest 2>&1) || _rc=$?
	_nok=$(printf '%s\n' "$_out" | grep -c '^ok(S): ')
	_nfail=$(printf '%s\n' "$_out" | grep -c '^FAIL(S): ')
	if [ "$_rc" -eq 0 ] && [ "${_nfail:-0}" -eq 0 ] && [ "${_nok:-0}" -ge 5 ]; then
		ok "A4 判据 --selftest 绿（$_nok 条样本：干净 / 本 lane 行 / 父会话 / 白名单外必红 / ssot 硬禁区 / 父会话回绿）"
	else
		bad "A4 判据 --selftest 红（rc=$_rc，失败 ${_nfail:-0} 条，通过 ${_nok:-0} 条）⇒ 越界判据本身失效，别当绿：$(printf '%s\n' "$_out" | grep '^FAIL(S)' | head -2 | tr '\n' ' ')"
	fi

	# ---- S1/S2 对当前工作区真跑 ----
	_rc=0
	_js=$(timeout -k 2 60 python3 "$CHECKER" --tsv "$TSV" --repo "$ROOT" --lane parent --json 2>&1) || _rc=$?
	case "$_rc" in
	0 | 1)
		_shape=$(printf '%s\n' "$_js" | timeout -k 2 20 python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("unparsable||"); raise SystemExit(0)
vs = d.get("violations") or []
print("%s|%s|%s" % (d.get("ok"), d.get("changed"), len(vs)))
for v in vs:
    print("V|%s|%s|%s" % (v.get("path"), v.get("rule"), v.get("hint")))' 2>/dev/null)
		_cn=$(printf '%s\n' "$_shape" | sed -n '1s/^[^|]*|\([^|]*\)|.*$/\1/p')
		_vn=$(printf '%s\n' "$_shape" | sed -n '1s/^[^|]*|[^|]*|\(.*\)$/\1/p')
		if [ -z "${_cn:-}" ]; then
			bad "S2 判据输出不是可解析 JSON（判据形态变了，别当绿）：$(printf '%s\n' "$_js" | head -2 | tr '\n' ' ')"
		elif [ "$_rc" -eq 0 ] && [ "${_vn:-1}" = 0 ]; then
			ok "S2 JSON 形状在位；S1 当前工作区 $_cn 条改动全在登记面内（--lane parent）"
		elif [ "$_rc" -eq 1 ]; then
			bad "S1 当前工作区有 ${_vn:-?} 条改动落在归属表之外（父会话也判红 = 该路径没登记）："
			printf '%s\n' "$_shape" | sed -n 's/^V|\([^|]*\)|\([^|]*\)|\(.*\)$/         · \1（\2）：\3/p'
			echo "         （修法：父会话在 versions/lane-scope.tsv 登记该路径的 lane 与 glob，或撤掉该改动）"
		else
			bad "S1/S2 rc=0 但 JSON 里仍有 ${_vn:-?} 条越界（输出自相矛盾，别当绿）"
		fi
		;;
	*)
		warnf "S1 判据异常退出（rc=$_rc，124=超时，2=表/环境坏）⇒ 当前工作区未核，不是绿：$(printf '%s\n' "$_js" | tail -2 | tr '\n' ' ')"
		;;
	esac
fi
