#!/bin/bash
# 53-device-job.sh — §53 设备窗事务门（`.pi/AGENT-OPS.md` §2「设备窗 = 一笔事务」的机器面）。
#
# 立此节的原因（2026-12-08 门禁机械化盘点 reports/reorg-gates-20261208.md §1.1④）：
#   设备动作是全项目最高风险面，runner（`scripts/device-job.sh`）的契约是「不自造设备通道、
#   持锁只走 lib-device-lock 的单一真源、每步套截止盒、pre 断言失败即整笔不执行」。
#   这四条此前只被 2026-12-04 那个**一次性轮次门**验过一次；轮次归档后，新 spec 绕开
#   device-lock、或 runner 里出现一行 ssh，就没人知道。doctor 内 `grep -rl device-job scripts/doctor/`
#   曾为空；06/17 只查静态卫生（timeout/BatchMode/pkill），**不查**「持锁走 lib」。
#   本节只搬判据本体，**不搬**当轮报告锚点（REPORT.md 存在性、引用者计数已删）。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 `bash -n` 通过
#   A2 依赖 jq 在位（缺 ⇒ 需要 jq 的判据 SKIP，不判绿）
#   A3 入口面在：new/run/list/status/validate/--selftest/--dry-run/--from-scratch
#   A4 单一真源：不自造设备通道 0 处（ssh@/192.168.7.1/fastboot）、持锁走 `lib-device-lock.sh`、
#      不自拼锁路径 0 处（`elden-device-`）
#   A5 每步截止盒：`timeout -k` ≥2 处
#   S1 仓内示例 spec 合法（validate 通过）
#   S2 真设备运行证据：`out/device-jobs/20261204-readonly-sample/<run>/summary.json` rc=0 且
#      journal ≥4 条 stage；没有运行记录 ⇒ `[warn] SKIP`（判据未核，不装成绿）
#   S3 门不是恒绿（离线，零设备）：`pre` 断言必失败的 spec ⇒ rc=1、**不执行 steps**、
#      文案说明「未动设备」
#   X1 副本删掉 `lib-device-lock.sh` 引用 ⇒ A4「持锁走 lib」必红
#   X2 副本塞一行 `ssh …@…` ⇒ A4「不自造设备通道」必红
# 分档：静态 grep + validate/1 次离线 run（实测 ~0.15 s）⇒ 进 fast 档。
#   被委托件全量 `--selftest` 实测 0.98 s（28 断言，含多次 runner 启动）超 fast 档预算
#   ⇒ 默认 **不跑**，只打 `[warn] SKIP ...（判据未核）`；要跑：`FORCE=1 scripts/doctor/53-device-job.sh`。
# 反作弊：spec / journal / 副本全在 mktemp 目录（DEVICE_JOBS_DIR、DEVICE_JOBS_OUT 指向 tmp），
#   真件只读、不写仓、不联网、不碰设备。
. "$(dirname "$0")/_lib.sh"

DJ="$HELPERS/device-job.sh"
SAMPLE=20261204-readonly-sample
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '53. 设备窗事务（device-job：不自造设备通道 / 持锁走 lib / 截止盒 / pre 失败不执行）'

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor53.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# $1 = device-job.sh 路径；$2 = 消息前缀（X 段对副本复用）
static_checks() {
	local f="$1" tag="$2" n _miss
	if bash -n "$f" 2>/dev/null; then
		ok "${tag}A1 bash -n 通过（$f）"
	else
		bad "${tag}A1 bash -n 失败（$f）⇒ 设备事务 runner 整体不可用"
	fi
	if command -v jq >/dev/null 2>&1; then
		ok "${tag}A2 依赖 jq 在位（$(jq --version 2>/dev/null)）"
	else
		warnf "${tag}SKIP A2 缺 jq（spec 解析依赖它；S1/S3 判据未核）"
	fi
	_miss=""
	for opt in new run list status validate --selftest --dry-run --from-scratch; do
		grep -q -- "$opt" "$f" || _miss="$_miss $opt"
	done
	if [ -z "$_miss" ]; then
		ok "${tag}A3 入口面齐全（new/run/list/status/validate/--selftest/--dry-run/--from-scratch）"
	else
		bad "${tag}A3 缺入口：${_miss# }（期望 8 个都在）"
	fi
	n=$(grep -cE 'ssh +[a-z]*@|192\.168\.7\.1|fastboot ' "$f" || true)
	if [ "$n" = 0 ]; then
		ok "${tag}A4 不自造设备通道（0 处 ssh@/设备地址/fastboot）"
	else
		bad "${tag}A4 runner 出现 $n 处设备通道（期望 0：设备动作只能由持锁的 step 发起）"
	fi
	if grep -q 'lib-device-lock.sh' "$f"; then
		ok "${tag}A4 持锁走 lib-device-lock.sh（单一真源）"
	else
		bad "${tag}A4 未走 lib-device-lock.sh（期望引用它持锁）⇒ 锁口径分叉，PITFALLS #834 会复发"
	fi
	n=$(grep -c 'elden-device-' "$f" || true)
	if [ "$n" = 0 ]; then
		ok "${tag}A4 不自拼锁路径（elden-device- 0 处）"
	else
		bad "${tag}A4 自拼锁路径 $n 处（期望 0：路径只能由 lib 的 device_lock_path 算）"
	fi
	n=$(grep -c 'timeout -k' "$f" || true)
	if [ "$n" -ge 2 ]; then
		ok "${tag}A5 timeout -k 包裹 $n 处（≥2）"
	else
		bad "${tag}A5 timeout -k 仅 $n 处（期望 ≥2：每步都要截止盒，全局规则 14）"
	fi
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	if [ ! -f "$DJ" ]; then
		bad "缺 scripts/device-job.sh（设备窗唯一事务 runner 不见了）"
	else
		static_checks "$DJ" ""

	# S2 真设备运行证据
		_sum=$(ls -1d "out/device-jobs/$SAMPLE"/*/ 2>/dev/null | tail -1)
		if [ -z "$_sum" ] || [ ! -f "${_sum}summary.json" ]; then
			warnf "SKIP S2 无 out/device-jobs/$SAMPLE 运行记录（真设备未跑过）⇒ 判据未核"
		elif ! command -v jq >/dev/null 2>&1; then
			warnf "SKIP S2 缺 jq（读不了 summary.json）⇒ 判据未核"
		else
			_jrc=$(jq -r '.rc // "?"' "${_sum}summary.json" 2>/dev/null)
			_jn=$(grep -c '"stage"' "${_sum}journal.jsonl" 2>/dev/null || echo 0)
			if [ "$_jrc" = 0 ] && [ "${_jn:-0}" -ge 4 ]; then
				ok "S2 真设备一次运行 rc=0 且 journal $_jn 条 stage（${_sum#out/device-jobs/}）"
			else
				bad "S2 真设备运行 期望 rc=0 且 journal ≥4 stage，现查 rc=${_jrc:-?} journal=${_jn:-0}（${_sum#out/device-jobs/}）"
			fi
		fi

		if ! command -v jq >/dev/null 2>&1; then
			warnf "SKIP S1/S3 缺 jq（spec validate / 离线 run 判据未核）"
		else
			# S1 示例 spec 合法
			_badspec=""
			for s in "$SAMPLE" 20261204-quick-verify; do
				_rc=0
				timeout -k 5 30 bash "$DJ" validate "$s" >/dev/null 2>&1 || _rc=$?
				[ "$_rc" -eq 0 ] || _badspec="$_badspec $s(rc=$_rc)"
			done
			if [ -z "$_badspec" ]; then
				ok "S1 仓内示例 spec 合法（$SAMPLE / 20261204-quick-verify 均通过 validate）"
			else
				bad "S1 示例 spec 非法：${_badspec# }（期望 rc=0）⇒ spec schema 与样本脱节"
			fi

			# S3 离线：pre 断言失败 ⇒ rc=1 且不执行 steps
			cat >"$TMPD/pre-fail.json" <<EOF
{"id":"doctor53-prefail","needs_device":false,"pre":[{"name":"p","argv":["sh","-c","exit 1"]}],
 "steps":[{"name":"s","argv":["sh","-c","touch $TMPD/should-not-exist"]}]}
EOF
			_rc=0
			_out=$(DEVICE_JOBS_DIR="$TMPD/jobs" DEVICE_JOBS_OUT="$TMPD/out" \
				timeout -k 5 60 bash "$DJ" run "$TMPD/pre-fail.json" 2>&1) || _rc=$?
			if [ "$_rc" -eq 1 ] && [ ! -e "$TMPD/should-not-exist" ] && printf '%s' "$_out" | grep -q '未动设备'; then
				ok "S3 pre 断言失败 ⇒ rc=1、steps 未执行、文案说明「未动设备」（门不是恒绿）"
			elif [ "$_rc" -ne 1 ]; then
				bad "S3 pre 断言失败时期望 rc=1，现查 rc=$_rc ⇒ 前置失败仍会往下跑"
			elif [ -e "$TMPD/should-not-exist" ]; then
				bad "S3 pre 断言失败后仍执行了 steps（$TMPD/should-not-exist 被创建）"
			else
				bad "S3 缺「未动设备」文案（期望日志点名未动设备）：$(printf '%s' "$_out" | tail -1 | cut -c1-100)"
			fi
		fi

			# S4 被委托件全量自检（默认跳过：0.98 s）
		if [ "${SKIP_SELFTEST:-0}" != 1 ]; then   # 2026-12-08：全量自检实测 0.98 s ⇒ fast 档也跑（不再常驻 SKIP）
			_rc=0
			_out=$(timeout -k 5 300 bash "$DJ" --selftest 2>&1) || _rc=$?
			_case=$(printf '%s' "$_out" | sed -n 's/== device-job selftest \([0-9]\{1,\}\/[0-9]\{1,\}\) PASS ==/\1/p')
			if [ "$_rc" -eq 0 ]; then
				ok "S4 被委托件 --selftest 全过（$_case）"
			else
				bad "S4 被委托件 --selftest rc=$_rc（$_case）：$(printf '%s' "$_out" | grep -m3 '  FAIL' | tr '\n' ' ')"
			fi
		else
			printf '  [info] S4 全量 --selftest 按 SKIP_SELFTEST=1 跳过（判据未核、不是绿）\n'
		fi
	fi
fi

# ---------------------------------------------------------------- X 阴性控制
if [ "$NO_SELFTEST" = 0 ] && [ -f "$DJ" ]; then
	printf '\n== 53-selftest 阴性控制（把副本改坏 ⇒ 对应判据必红） ==\n'

	# X1 删掉 lib-device-lock 引用
	sed '/lib-device-lock\.sh/d' "$DJ" >"$TMPD/x1.sh"
	if diff -q "$TMPD/x1.sh" "$DJ" >/dev/null; then
		warnf "SKIP X1：lib-device-lock 锚点未命中 ⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x1.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A4 未走 lib-device-lock.sh'; then
			ok "X1 副本删掉 lib-device-lock 引用 ⇒ A4「持锁走 lib」判红"
		else
			bad "X1 副本删 lib 引用后 A4 仍绿（漏判）⇒ 单一真源判据无判别力"
		fi
	fi

	# X2 塞一行裸 ssh
	{
		cat "$DJ"
		printf '\nssh root@192.168.7.1 true\n'
	} >"$TMPD/x2.sh"
	_out=$(static_checks "$TMPD/x2.sh" "「副本」")
	if printf '%s' "$_out" | grep -q 'A4 runner 出现 .* 处设备通道'; then
		ok "X2 副本塞一行 ssh ⇒ A4「不自造设备通道」判红"
	else
		bad "X2 副本塞 ssh 后 A4 仍绿（漏判）⇒ 设备通道判据无判别力"
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && { [ "$FAILS" -eq 0 ] && echo "  SELFTEST OK（阴性控制全部按预期判红）" || echo "  SELFTEST FAIL（$FAILS 条）"; }
exit 0
