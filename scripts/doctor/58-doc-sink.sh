#!/bin/bash
# 58-doc-sink.sh — §58 文档下沉「多重集回找」门（真值件 `scripts/doc-sink-verify.py`）。
#
# 立此节的原因（2026-12-08 仓库重整批次 3 lane P2；判据盘点在 reports/reorg-gates-20261208.md §1.2⑦）：
#   「搬走的行一行不少」是文档下沉的唯一硬判据，此前在 4 份 `.pi/plans/*/checks/lines_kept.py`
#   里各写一份（3 份同 md5、1 份口径不同，按 `splitlines()` 切），另有 2 份一次性搬运器
#   `sink_d10.py`。轮次目录一归档 ⇒ 4 个门各跑各的、口径漂了没人知道。本节只搬判据本体：
#   真值件在 `scripts/`，plan-local 副本是**薄壳**，一次性搬运器**退役成指针**。
#
# 判据（A 静态 / S 自测 / X 阴性控制）：
#   A1 真值件可解析（`ast.parse`；不用 py_compile，免得写 __pycache__ 落仓）
#   A2 入口面齐全：--baseline/--baseline-rev/--current/--sink/--negctl/--selftest
#   A3 只读：0 处外发/网络通道（urlopen/requests./smtplib/sendmail/curl/wget/gh）；
#      `git` 只出现在 `git show`（取基线），不 commit/push
#   A4 `.pi/plans/*/checks/lines_kept.py` 副本 md5 唯一（0 份也算过——判据已收进 scripts/），
#      且每份是薄壳（含 `doc-sink-verify.py` 引用、不含 `collections.Counter` 比较逻辑）
#   A5 薄壳真转发：4 份逐份喂同一对夹具（正例必绿 / 删归档件一行必红），rc 与真值件一致
#   A6 2 份 `sink_d10.py` 已退役：正文点名「已退役」+ 取代者，执行 rc=2（不再是可用搬运器）
#   A7 真下沉对 canary（现查，不是快照）：第四十三轮 baseline vs 现 D10 ∪ 归档件 ⇒ rc=0 且 missing=0
#   S1 真值件 `--selftest` rc=0 且印 `N/N PASS`（10 条：正例/删行/次数不足/无假红/行序/negctl/
#      旧位置参/--baseline-rev 临时仓/基线缺失 rc=2/缺 --sink rc=2）
#   X1 反作弊：把真值件复制到临时目录改成**恒绿**（`return 1 if missing else 0` → `return 0`）
#      再以 `DOC_SINK_VERIFY=<坏副本>` 跑本节 ⇒ 必须出现 `[FAIL]`（否则本节对本体腐化无判别力）
#   X2 canary 有判别力：canary 的归档件临时副本删掉一行 ⇒ 真值件必 rc=1 且印 `MISSING`
# 分档：纯文本 + 十余次 python 短调用（实测 <1 s），零网络零设备 ⇒ 进 fast 档。
# 反作弊：`--selftest` 只跑 X 段；默认两段都跑；`--no-selftest` 跳过 X 段（X1 的内层调用用它防递归）。
# 覆盖：`DOC_SINK_VERIFY=<path>` 可把 A1–A3/S1/X2 指向另一份真值件（X1 与 A/B 对照用）。
. "$(dirname "$0")/_lib.sh"

VERIFY="${DOC_SINK_VERIFY:-$HELPERS/doc-sink-verify.py}"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '58. 文档下沉多重集回找（scripts/doc-sink-verify.py：真值件 + 薄壳 + 退役件）'

if ! command -v python3 >/dev/null 2>&1; then
	warnf "SKIP：缺 python3（判据未核，不是绿）"
	exit 0
fi
TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor58.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# 夹具：基线 5 行（`c` 出现 2 次）⇒ current 留指针行，早先 4 行搬进归档件。
write_fixture() { # $1=目录
	mkdir -p "$1"
	printf 'a\nb\nc\nc\nd\n' >"$1/base.md"
	printf 'a\n\n指针行：已下沉\n' >"$1/cur.md"
	printf 'b\nc\nc\nd\n' >"$1/sink.md"
	printf 'b\nc\nc\n' >"$1/sink-cut.md" # X2/删行夹具：少 d
}
write_fixture "$TMPD/fx"

# A7 与 X2 共用的真下沉对（第四十三轮 baseline → 现 D10 ∪ 归档件-b）
# 2026-12-12 扁平化：canary 基线随轮次目录归档到 archive/ ⇒ 路径同步（判据本体不变）；
# 归档不该让判据失效（旧写法只扫 .pi/plans/*/，归档后恒 SKIP ⇒ 判据实际死了）。
CAN_BASE='archive/2026-12-plans-rounds/2026-12-07-第四十三轮/baseline/D10.md'
CAN_CUR='TASKS/dim/D10.md'
CAN_SINK='TASKS/sessions/2026-12-07-D10轮次读数下沉-b.md'

VERIFY_RC=0
run_verify() { # 真值件参数原样转发；rc 存 VERIFY_RC，输出进 $TMPD/out
	timeout -k 2 30 python3 "$VERIFY" "$@" >"$TMPD/out" 2>&1
	VERIFY_RC=$?
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	if [ ! -f "$VERIFY" ]; then
		bad "A1 缺真值件 $VERIFY（多重集判据没有唯一实现）"
	else
		if timeout -k 2 15 python3 -c 'import ast,sys; ast.parse(open(sys.argv[1],encoding="utf-8").read())' "$VERIFY" 2>/dev/null; then
			ok "A1 真值件可解析（ast.parse scripts/doc-sink-verify.py）"
		else
			bad "A1 $VERIFY 语法错误（ast.parse 失败）⇒ 4 份薄壳与本节一起失效"
		fi
		_miss=""
		for f in --baseline --baseline-rev --current --sink --negctl --selftest; do
			grep -q -- "\"$f\"" "$VERIFY" || grep -q -- "'$f'" "$VERIFY" || _miss="$_miss $f"
		done
		if [ -z "$_miss" ]; then
			ok "A2 入口面齐全（--baseline/--baseline-rev/--current/--sink/--negctl/--selftest）"
		else
			bad "A2 真值件缺入口：${_miss# }（plan-local 薄壳/收尾路径会断）"
		fi
		_n=$(grep -cE 'urlopen|requests\.|smtplib|sendmail|send-email|curl |wget |(^|[^a-z])gh ' "$VERIFY" || true)
		_g=$(grep -cE 'git (commit|push|send-email)' "$VERIFY" || true)
		if [ "$_n" = 0 ] && [ "$_g" = 0 ]; then
			ok "A3 真值件只读（外发/网络通道 0 处；git 只用 show）"
		else
			bad "A3 真值件出现外发/网络 $_n 处、git 写操作 $_g 处（期望 0；本器必须只读）"
		fi
	fi

	# A4 薄壳副本 md5 唯一 + 确实是薄壳
	n_files=$(ls .pi/plans/*/checks/lines_kept.py 2>/dev/null | wc -l)
	n_md5=$(md5sum .pi/plans/*/checks/lines_kept.py 2>/dev/null | awk '{print $1}' | sort -u | wc -l)
	if [ "$n_files" -eq 0 ]; then
		ok "A4 lines_kept.py 副本 0 份（判据只活在 scripts/doc-sink-verify.py）"
	elif [ "$n_md5" -eq 1 ]; then
		_thin=""
		for f in .pi/plans/*/checks/lines_kept.py; do
			grep -q 'doc-sink-verify\.py' "$f" || _thin="$_thin $f(无真值件引用)"
			grep -q 'collections\.Counter' "$f" && _thin="$_thin $f(仍持比较逻辑)"
		done
		if [ -z "$_thin" ]; then
			ok "A4 lines_kept.py $n_files 份 md5 唯一且都是薄壳（逻辑只在 scripts/）"
		else
			bad "A4 副本不是薄壳：${_thin# }（改了真值件却留下第二份逻辑）"
		fi
	else
		bad "A4 lines_kept.py $n_files 份有 $n_md5 个 md5（口径又分叉；应收成同一份薄壳）"
	fi

	# A5 薄壳真转发：正例绿 + 删行红，rc 与真值件逐份一致
	if [ "$n_files" -gt 0 ]; then
		_broken=""
		for f in .pi/plans/*/checks/lines_kept.py; do
			timeout -k 2 30 python3 "$f" "$TMPD/fx/base.md" "$TMPD/fx/cur.md" "$TMPD/fx/sink.md" \
				>/dev/null 2>&1 || _broken="$_broken $f(正例未绿)"
			if timeout -k 2 30 python3 "$f" "$TMPD/fx/base.md" "$TMPD/fx/cur.md" "$TMPD/fx/sink-cut.md" \
				>/dev/null 2>&1; then
				_broken="$_broken $f(删行未红)"
			fi
		done
		if [ -z "$_broken" ]; then
			ok "A5 4 份薄壳真转发（同一夹具：正例 rc=0 / 删一行 rc=1）"
		else
			bad "A5 薄壳转发异常：${_broken# }"
		fi
	fi

	# A6 一次性搬运器退役
	_n=0
	_stale=""
	for f in .pi/plans/*/checks/sink_d10.py archive/2026-12-plans-rounds/*/checks/sink_d10.py; do
		[ -f "$f" ] || continue
		_n=$((_n + 1))
		grep -q '已退役' "$f" || _stale="$_stale $f(未标退役)"
		grep -q 'scripts/doc-sink-verify\.py' "$f" || _stale="$_stale $f(未写取代者)"
		timeout -k 2 10 python3 "$f" >/dev/null 2>&1
		[ $? -eq 2 ] || _stale="$_stale $f(执行未 rc=2)"
	done
	if [ "$_n" -eq 0 ]; then
		warnf "SKIP A6：无 sink_d10.py（已整体移除；判据不适用）"
	elif [ -z "$_stale" ]; then
		ok "A6 一次性搬运器 $_n 份已退役（点名「已退役」+ 取代者；执行 rc=2）"
	else
		bad "A6 退役指针不合格：${_stale# }"
	fi

	# A7 真下沉对 canary（现查）
	if [ -f "$CAN_BASE" ] && [ -f "$CAN_CUR" ] && [ -f "$CAN_SINK" ]; then
		run_verify --baseline "$CAN_BASE" --current "$CAN_CUR" --sink "$CAN_SINK"
		if [ "$VERIFY_RC" -eq 0 ] && grep -q 'missing=0' "$TMPD/out"; then
			ok "A7 真下沉对 canary rc=0（$(head -1 "$TMPD/out")）"
		else
			bad "A7 真下沉对 canary 应为 rc=0 + missing=0，现查 rc=$VERIFY_RC：$(head -1 "$TMPD/out")"
		fi
	else
		warnf "SKIP A7：canary 件不在盘（判据未核）"
	fi

	# S1 真值件自带自检
	run_verify --selftest
	_case=$(sed -n 's/.*selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS.*/\1/p' "$TMPD/out")
	if [ "$VERIFY_RC" -eq 0 ] && [ -n "$_case" ]; then
		ok "S1 真值件 --selftest 全过（$_case：正例/删行/次数/无假红/行序/negctl/旧位置参/rev）"
	else
		bad "S1 真值件 --selftest 期望 rc=0 且印 PASS 计数，现查 rc=$VERIFY_RC（${_case:-无计数}）：$(grep -m3 'FAIL' "$TMPD/out" | tr '\n' ' ')"
	fi
fi

# ---------------------------------------------------------------- X 阴性控制
if [ "$NO_SELFTEST" = 0 ]; then
	printf '\n== 58-selftest 阴性控制（改坏必红） ==\n'

	# X2 canary 有判别力：归档件副本删一行 ⇒ 必 rc=1 且点名 MISSING
	if [ -f "$CAN_BASE" ] && [ -f "$CAN_CUR" ] && [ -f "$CAN_SINK" ]; then
		_cut="$TMPD/canary-cut.md"
		grep -v '^| 2026-12-05T12:25Z' "$CAN_SINK" >"$_cut"
		run_verify --baseline "$CAN_BASE" --current "$CAN_CUR" --sink "$_cut"
		if [ "$VERIFY_RC" -eq 1 ] && grep -q 'MISSING' "$TMPD/out"; then
			ok "X2 canary 归档件删一行 ⇒ rc=1 且印 MISSING（判据不是恒绿）"
		else
			bad "X2 canary 删一行后期望 rc=1 + MISSING，现查 rc=$VERIFY_RC：$(head -1 "$TMPD/out")"
		fi
	else
		warnf "SKIP X2：canary 件不在盘（阴性控制未核）"
	fi

	# X1 反作弊：真值件副本改成恒绿 ⇒ 本节必须出 [FAIL]
	if [ -f "$VERIFY" ]; then
		_broken="$TMPD/doc-sink-verify-broken.py"
		sed 's/^    return 1 if missing else 0$/    return 0/' "$VERIFY" >"$_broken"
		if cmp -s "$VERIFY" "$_broken"; then
			bad "X1 无法构造「恒绿」坏副本（sed 目标行已不在真值件里）⇒ 反作弊失效"
		else
			_out=$(DOC_SINK_VERIFY="$_broken" timeout -k 2 120 bash "$0" --no-selftest 2>&1)
			if printf '%s' "$_out" | grep -q '\[FAIL\]'; then
				ok "X1 真值件副本改坏（恒绿）⇒ 本节必红（$(printf '%s' "$_out" | grep -c '\[FAIL\]') 条 FAIL）"
			else
				bad "X1 真值件副本改成恒绿后本节仍全绿 ⇒ 本门对本体腐化无判别力"
			fi
		fi
	else
		warnf "SKIP X1：真值件不存在（反作弊未核）"
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && {
	if [ "$FAILS" -eq 0 ]; then
		echo "  SELFTEST OK（阴性控制全部按预期判红）"
	else
		echo "  SELFTEST FAIL（$FAILS 条）"
	fi
}
exit 0
