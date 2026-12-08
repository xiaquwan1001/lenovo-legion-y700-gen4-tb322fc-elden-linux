#!/bin/bash
# 51-close-txn.sh — §51 收尾事务门（`scripts/close-txn.sh` 是收尾的唯一命令版，每条会话都跑）。
#
# 立此节的原因（2026-12-08 门禁机械化盘点 reports/reorg-gates-20261208.md §1.1②）：
#   `.pi/AGENT-OPS.md` §5 把「收尾」定义成一次 `close-txn` 事务（preflight→gens→counts→pending→
#   doctor→device→git）。它的形状（哪几步在、退码是不是三态、默认是不是只读、git 写动作是不是
#   全落在 step_git 里、https 远端是不是拒推）此前只被 2026-12-04 那个**一次性轮次门**验过一次；
#   轮次一归档 ⇒ 有人删掉一个步骤、把三态退码改成单值、或让 git add 跑到 step_git 外面，都没人知道。
#   本节只搬判据本体，**不搬**当轮报告锚点（PLAN/REPORT 是否存在这类一次性断言已删）。
#
# 判据（A 静态不变量 / S 分层自测 / X 阴性控制）：
#   A1 语法：`bash -n` 主件 + 自检件
#   A2 事务件不裸碰设备（0 处 ssh@/192.168.7.1/fastboot —— 设备动作只能走 device-job/device-ctl）
#   A3 外部命令套截止盒：`timeout -k` ≥3 处（全局规则 14）
#   A4 三态退码 + 三个安全档入口：--dry-run/--selftest/--json 分支在位、用法退 2、存在 rc=3 分支
#   A5 https 远端拒推分支在位（全局规则 14：未登录图形会话禁 HTTPS 远端命令）
#   A6 默认只读：**全部** `$CTX_GIT add|commit|push` 都必须落在 step_git 函数体内（wall == win ≥3）
#   A7 步骤面：ALL_STEPS 含全部 7 步（含 pending）、`step_pending()` 在位、`CTX_PENDING` 接缝在位
#   S1 `--only pending --dry-run`：rc=0 且打印将跑的 argv（dry-run 不得执行、不建日志目录）
#   S2 真件只读跑 pending 步：`CTX_OUT=<tmp> --json` rc=0、steps[0]=pending/status=PASS，
#      且 logdir 落在临时目录（证明默认跑不会往仓里写日志）
#   S3 门不是恒绿：桩 doctor 判红 ⇒ 主件 `--only doctor --json` 必 rc=1 且 status=FAIL
#   S4 host-queue digest 口径：仅 `## 需要注意` ⇒ rc=0/PASS；含 `## 需要修` ⇒ rc=3/ATTN
#   X1 副本把 ALL_STEPS 里的 pending 删掉 ⇒ A7 必红（点名 ALL_STEPS）
#   X2 副本把用法 `exit 2` 改成 `exit 0` ⇒ A4 必红（三态退码被削平）
#   X3 副本删掉 https 拒推分支 ⇒ A5 必红
# 分档：静态 grep + 3 次本地短跑（实测 ~0.35 s）⇒ 进 fast 档。
# 反作弊：所有变异/桩都在 mktemp 目录里（副本 + 桩 doctor + CTX_OUT 指向 tmp），
#   真件只读、不写仓、不联网、不碰设备。
. "$(dirname "$0")/_lib.sh"

MAIN="$HELPERS/close-txn.sh"
ST="$HELPERS/close-txn-selftest.sh"
FAILS=0
bad() { FAILS=$((FAILS + 1)); printf '  [FAIL] %s\n' "$1"; }

SELFTEST_ONLY=0
NO_SELFTEST=0
case "${1:-}" in
--selftest) SELFTEST_ONLY=1 ;;
--no-selftest) NO_SELFTEST=1 ;;
esac

section '51. 收尾事务（close-txn.sh：步骤面 / 三态退码 / 默认只读 / 拒推 https）'

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/doctor51.XXXXXX") || {
	warnf "SKIP：无法建临时目录（判据未核，不是绿）"
	exit 0
}
trap 'rm -rf "$TMPD"' EXIT INT TERM

# ---------------------------------------------------------------- 静态判据族（X 段对副本复用）
# $1 = close-txn.sh 路径；$2 = 消息前缀（真件为空、"「副本」" 用于变异探针）
static_checks() {
	local f="$1" tag="$2" n wall win _miss _u _s
	# A1 语法
	if bash -n "$f" 2>/dev/null; then
		ok "${tag}A1 bash -n 通过（$f）"
	else
		bad "${tag}A1 bash -n 失败（$f）⇒ 收尾命令整体不可用"
	fi
	if [ "$f" = "$MAIN" ]; then
		if [ -f "$ST" ] && bash -n "$ST" 2>/dev/null; then
			ok "A1 bash -n 通过（scripts/close-txn-selftest.sh）"
		else
			bad "A1 scripts/close-txn-selftest.sh 缺失或语法错误 ⇒ 自检入口断了"
		fi
	fi
	# A2 不裸碰设备
	n=$(grep -cE 'ssh +(-[a-zA-Z]+ +)*[a-z]*@|192\.168\.7\.1|fastboot' "$f" || true)
	if [ "$n" = 0 ]; then
		ok "${tag}A2 不裸碰设备（设备通道 0 处）"
	else
		bad "${tag}A2 事务件出现 $n 处设备通道（期望 0：设备动作只能走 device-job/device-ctl）"
	fi
	# A3 截止盒
	n=$(grep -c 'timeout -k' "$f" || true)
	if [ "$n" -ge 3 ]; then
		ok "${tag}A3 timeout -k 包裹 $n 处（≥3）"
	else
		bad "${tag}A3 timeout -k 仅 $n 处（期望 ≥3，全局规则 14）"
	fi
	# A4 三态退码 + 安全档入口
	_miss=""
	for opt in --dry-run --selftest --json; do
		grep -qE "^[[:space:]]*$opt\)" "$f" || _miss="$_miss $opt"
	done
	_u=$(awk '/^die_usage\(\)/,/^}/' "$f" | grep -c 'exit 2' || true)
	_s=$(grep -c 'rc=3\|return 3' "$f" || true)
	if [ -z "$_miss" ] && [ "$_u" -ge 1 ] && [ "$_s" -ge 1 ]; then
		ok "${tag}A4 三态退码在位（--dry-run/--selftest/--json 入口 + die_usage exit 2 + rc=3 分支）"
	elif [ -n "$_miss" ]; then
		bad "${tag}A4 缺安全档入口：${_miss# }（期望 --dry-run/--selftest/--json 三分支都在）"
	else
		bad "${tag}A4 三态退码被削平（期望 die_usage 内 exit 2 与 rc=3 分支都在；现查 die_usage exit2=$_u rc3=$_s）"
	fi
	# A5 https 拒推
	if grep -q '\*https://\*' "$f"; then
		ok "${tag}A5 https 远端拒推分支在位"
	else
		bad "${tag}A5 缺 https 拒推分支（期望存在 '*https://*' case 分支，全局规则 14）"
	fi
	# A6 默认只读：git 写动作必须全在 step_git 内
	wall=$(grep -c 'CTX_GIT" \(add\|commit\|push\)' "$f" || true)
	win=$(awk '/^step_git\(\)/,/^}/' "$f" | grep -c 'CTX_GIT" \(add\|commit\|push\)' || true)
	if [ "$wall" -ge 3 ] && [ "$wall" = "$win" ]; then
		ok "${tag}A6 git 写动作 $wall 处全在 step_git 内（默认档不提交/不推送）"
	else
		bad "${tag}A6 git 写动作 $wall 处 / step_git 内 $win 处（期望相等且 ≥3：墙外写动作=默认档偷偷改仓）"
	fi
	# A7 步骤面
	_miss=""
	for s in preflight gens counts pending doctor device git; do
		grep -q "ALL_STEPS=\"[^\"]*\b$s\b" "$f" || _miss="$_miss $s"
	done
	if [ -z "$_miss" ]; then
		ok "${tag}A7 ALL_STEPS 含全部 7 步（preflight/gens/counts/pending/doctor/device/git）"
	else
		bad "${tag}A7 ALL_STEPS 缺步骤：${_miss# }（期望 7 步全在）"
	fi
	if grep -q 'step_pending()' "$f"; then
		ok "${tag}A7 step_pending() 在位"
	else
		bad "${tag}A7 缺 step_pending()（收尾少了「待批台账」这一步）"
	fi
	if grep -q 'CTX_PENDING' "$f"; then
		ok "${tag}A7 CTX_PENDING 接缝在位（自检可换桩）"
	else
		bad "${tag}A7 缺 CTX_PENDING 接缝（step_pending 变成不可测的硬编码路径）"
	fi
}

# ---------------------------------------------------------------- 判据本体
if [ "$SELFTEST_ONLY" = 0 ]; then
	if [ ! -f "$MAIN" ]; then
		bad "缺 scripts/close-txn.sh（收尾唯一命令版不见了）"
	else
		static_checks "$MAIN" ""

		# S1 dry-run
		_rc=0
		_out=$(timeout -k 5 60 bash "$MAIN" --only pending --dry-run 2>&1) || _rc=$?
		if [ "$_rc" -eq 0 ] && printf '%s' "$_out" | grep -q 'pending-queue.py --brief'; then
			ok "S1 --only pending --dry-run rc=0 且打印待跑 argv（不执行、不建日志目录）"
		else
			bad "S1 --only pending --dry-run 期望 rc=0 + argv 含 pending-queue.py --brief，现查 rc=$_rc：$(printf '%s' "$_out" | tail -1 | cut -c1-120)"
		fi

		# S2 pending 步：**桩台账**（due=0 与 due=1 各断言一次）。
		# 2026-12-08 修（PITFALLS #870）：旧版拿**生产**台账跑，仓里只要有一条合法到期项就判红
		# ⇒ 自检结果 = 仓库状态而不是代码状态，pre-commit 被卡。桩 repo 里脚本、待批台账全在临时目录
		# （与 S4 同一套路），生产台账一次都不读。
		mkdir -p "$TMPD/s2repo/scripts" "$TMPD/s2repo/.pi/pending"
		cp "$MAIN" "$TMPD/s2repo/scripts/close-txn.sh"
		cp "$HELPERS/pending-queue.py" "$TMPD/s2repo/scripts/pending-queue.py"
		s2_run() { # $1=trigger.date  $2=CTX_OUT 子目录  ⇒ 打印 name|status|logdir|detail|rc
			printf '{"id":"S2X","kind":"ping","title":"S2 fixture","action":"self-test stub, no action","trigger":{"date":"%s"},"owner":"agent","state":"open"}\n' "$1" \
				>"$TMPD/s2repo/.pi/pending/ledger.jsonl"
			local rc=0 js line
			js=$(CTX_OUT="$TMPD/$2" timeout -k 5 120 bash "$TMPD/s2repo/scripts/close-txn.sh" --only pending --json 2>&1) || rc=$?
			line=$(printf '%s' "$js" | timeout -k 2 10 python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("x|x|x|x"); raise SystemExit(0)
steps = d.get("steps") or [{}]
s = steps[0]
print("%s|%s|%s|%s" % (s.get("name"), s.get("status"), d.get("logdir", ""), (s.get("detail") or "")))' 2>/dev/null | tail -1)
			printf '%s|%s\n' "${line:-x|x|x|x}" "$rc"
		}
		_sum=$(s2_run 2100-01-01 s2out0)
		IFS='|' read -r _name _status _logdir _detail _rc <<<"${_sum:-x|x|x|x|x}"
		if [ "$_rc" -eq 0 ] && [ "$_name" = pending ] && [ "$_status" = PASS ] && printf '%s' "$_detail" | grep -q 'due=0' && [ "${_logdir#"$TMPD"}" != "$_logdir" ]; then
			ok "S2 桩台账 due=0 ⇒ pending 步 rc=0 / PASS，日志落临时目录（未写仓 out/close-txn）"
		else
			bad "S2 桩台账 due=0 期望 rc=0 + steps[0]=pending/PASS + detail 含 due=0 + logdir 在临时目录；现查 rc=$_rc name=$_name status=$_status logdir=${_logdir:-?} detail=${_detail:-?}"
		fi
		_sum=$(s2_run "$(date -u +%F)" s2out1)
		IFS='|' read -r _name _status _logdir _detail _rc <<<"${_sum:-x|x|x|x|x}"
		if [ "$_rc" -eq 3 ] && [ "$_name" = pending ] && [ "$_status" = ATTN ] && printf '%s' "$_detail" | grep -q 'due=1 \[S2X\]'; then
			ok "S2 桩台账 due=1 ⇒ pending 步 rc=3 / ATTN 且点名到期项（到期是真信息，不判 FAIL）"
		else
			bad "S2 桩台账 due=1 期望 rc=3 + steps[0]=pending/ATTN + detail 点名 due=1 [S2X]；现查 rc=$_rc name=$_name status=$_status detail=${_detail:-?}"
		fi
		rm -rf "$TMPD/s2repo" "$TMPD/s2out0" "$TMPD/s2out1"

		# S3 门不是恒绿：桩 doctor 判红 ⇒ 主件 rc=1
		printf '#!/bin/bash\necho %s\nexit 1\n' "'{\"fail\":2,\"warn\":0}'" >"$TMPD/doctor"
		chmod +x "$TMPD/doctor"
		_rc=0
		_js=$(CTX_DOCTOR="$TMPD/doctor" CTX_OUT="$TMPD/out2" timeout -k 5 120 bash "$MAIN" --only doctor --json 2>&1) || _rc=$?
		if [ "$_rc" -eq 1 ] && printf '%s' "$_js" | grep -q '"name":"doctor","status":"FAIL"'; then
			ok "S3 桩 doctor 判红 ⇒ 主件 rc=1 且 status=FAIL（收尾不会把红门当绿）"
		else
			bad "S3 桩 doctor 判红时期望主件 rc=1 + status=FAIL，现查 rc=$_rc：$(printf '%s' "$_js" | cut -c1-120)"
		fi

		# S4 host-queue digest 口径（2026-12-08 修）：`需要注意` 只推到眼前不改退码；`需要修` 才 ATTN
		mkdir -p "$TMPD/s4repo/scripts" "$TMPD/s4repo/out/host-queue"
		cp "$MAIN" "$TMPD/s4repo/scripts/close-txn.sh"
		cp "$HELPERS/pending-queue.py" "$TMPD/s4repo/scripts/pending-queue.py"
		printf '# d\n\n## 需要注意（不算失败，但该看一下）\n- bot-review-all：rc=3（日志 bot-review-all.log）\n\n## 全部作业\n' \
			>"$TMPD/s4repo/out/host-queue/latest.md"
		_rc=0
		_js=$(CTX_OUT="$TMPD/s4out" timeout -k 5 120 bash "$TMPD/s4repo/scripts/close-txn.sh" --only pending --json 2>&1) || _rc=$?
		if [ "$_rc" -eq 0 ] && printf '%s' "$_js" | grep -q '"name":"pending","status":"PASS"'; then
			ok "S4 digest 仅「需要注意」⇒ rc=0 / PASS（已登记 Medium 不把收尾判红）"
		else
			bad "S4 digest 仅「需要注意」时期望 rc=0/PASS，现查 rc=$_rc：$(printf '%s' "$_js" | cut -c1-120)"
		fi
		printf '# d\n\n## 需要修（非预期退码 / 超时）\n- pending-due：rc=7（日志 pending-due.log）\n\n## 全部作业\n' \
			>"$TMPD/s4repo/out/host-queue/latest.md"
		_rc=0
		_js=$(CTX_OUT="$TMPD/s4out2" timeout -k 5 120 bash "$TMPD/s4repo/scripts/close-txn.sh" --only pending --json 2>&1) || _rc=$?
		if [ "$_rc" -eq 3 ] && printf '%s' "$_js" | grep -q '"name":"pending","status":"ATTN"'; then
			ok "S4 digest 含「需要修」⇒ rc=3 / ATTN（真错误不被吞）"
		else
			bad "S4 digest 含「需要修」时期望 rc=3/ATTN，现查 rc=$_rc：$(printf '%s' "$_js" | cut -c1-120)"
		fi
		rm -rf "$TMPD/s4repo" "$TMPD/s4out" "$TMPD/s4out2"
	fi
fi

# ---------------------------------------------------------------- X 阴性控制（副本变异）
if [ "$NO_SELFTEST" = 0 ] && [ -f "$MAIN" ]; then
	printf '\n== 51-selftest 阴性控制（把副本改坏 ⇒ 对应判据必红） ==\n'

	# X1 删掉 ALL_STEPS 里的 pending
	sed 's/^ALL_STEPS="preflight gens counts pending doctor device git"/ALL_STEPS="preflight gens counts doctor device git"/' \
		"$MAIN" >"$TMPD/x1.sh"
	if diff -q "$TMPD/x1.sh" "$MAIN" >/dev/null; then
		warnf "SKIP X1：ALL_STEPS 锚点未命中（副本没改成）⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x1.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A7 ALL_STEPS 缺步骤：.*pending'; then
			ok "X1 副本删 ALL_STEPS 的 pending ⇒ A7 判红（$(printf '%s' "$_out" | grep 'A7 ALL_STEPS 缺步骤' | sed 's/^ *\[FAIL\] //' | cut -c1-80)）"
		else
			bad "X1 副本删 pending 后 A7 仍绿（漏判）⇒ 判据无判别力"
		fi
	fi

	# X2 用法退码 exit 2 → exit 0
	sed '0,/^\texit 2$/s//\texit 0/' "$MAIN" >"$TMPD/x2.sh"
	if diff -q "$TMPD/x2.sh" "$MAIN" >/dev/null; then
		warnf "SKIP X2：用法 exit 2 锚点未命中 ⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x2.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A4 三态退码被削平'; then
			ok "X2 副本把用法 exit 2 改成 exit 0 ⇒ A4 判红"
		else
			bad "X2 副本削平退码后 A4 仍绿（漏判）⇒ 判据无判别力"
		fi
	fi

	# X3 删 https 拒推分支
	grep -v '\*https://\*' "$MAIN" >"$TMPD/x3.sh"
	if diff -q "$TMPD/x3.sh" "$MAIN" >/dev/null; then
		warnf "SKIP X3：https 分支锚点未命中 ⇒ 阴性控制未核"
	else
		_out=$(static_checks "$TMPD/x3.sh" "「副本」")
		if printf '%s' "$_out" | grep -q 'A5 缺 https 拒推分支'; then
			ok "X3 副本删 https 拒推分支 ⇒ A5 判红"
		else
			bad "X3 副本删 https 分支后 A5 仍绿（漏判）⇒ 判据无判别力"
		fi
	fi
fi

[ "$SELFTEST_ONLY" = 1 ] && { [ "$FAILS" -eq 0 ] && echo "  SELFTEST OK（阴性控制全部按预期判红）" || echo "  SELFTEST FAIL（$FAILS 条）"; }
exit 0
