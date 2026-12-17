#!/usr/bin/env bash
# close-txn.sh — 「收尾」事务：把收尾五项串成一条可回放、可续跑、三态退出码的事务
#
# 为什么存在：`.pi/AGENT-OPS.md` §5 的收尾定义是**五件事**（产物落盘 / SSOT 同步 / 设备安全态 /
# check-doctor FAIL=0 / commit+push+工作区干净），但五项一直靠 L0 每轮凭记忆逐条手敲。
# 实测代价（2026-12-04）：同一批红门被反复人工发现（05-vk、HISTORY 落后、scripts/README.md 过期、
# reports 孤儿），且 `main` 一度领先 github/main 93 条、origin/main 26 条而无人提醒。
# 本脚本＝把「该跑什么、按什么顺序、哪一步能自动修、哪一步必须人点头」固化成一次事务。
#
# 顺序（失败即停后续**写**动作；只读判据照跑，报告完整）：
#   1 preflight  分支 / dirty 数 / 每远端领先条数                        只读
#   2 gens       三个生成器新鲜度（gen-history / gen-scripts-index / reports-index）  仅 --fix 才写
#   3 counts     check-progress-counts.sh --selftest                     只读
#   3b pending   pending-queue.py --brief（.pi/pending 台账的到期项）      只读
#   4 doctor     check-doctor.sh --json 的 fail 数                       只读
#   5 device     device-regression.sh --quick --json（仅 --device）      只读
#   6 git        dirty==0 且每远端 ahead==0                              仅 --commit / --push 才写
#
# 用法：
#   scripts/close-txn.sh                    # 默认只读：跑 1–4 步，报三态，不写任何文件
#   scripts/close-txn.sh --fix              # 第 2 步过期就重生成（生成器幂等，只动派生件）
#   scripts/close-txn.sh --device           # 加第 5 步（只读回归，设备不可达 ⇒ SKIP 不判 FAIL）
#   scripts/close-txn.sh --commit [-m 消息] # 第 6 步提交**已跟踪**改动（--all 才含未跟踪件）；
#                                          # --commit/--push 隐含 --fix（派生件先重生成再提交，
#                                          # 否则会像 2026-12-04 首次 dogfood 那样把过期的
#                                          # HISTORY/days 一起推上去）
#   scripts/close-txn.sh --push             # 第 6 步推 github + origin 的 main，并复核领先=0
#   scripts/close-txn.sh --fetch            # 先 fetch 各远端 main 再算领先/落后（否则用本地引用，可能过期）
#   scripts/close-txn.sh --commit --push -m "..."   # 完整收尾（提交+双远端推送+复核）
#   scripts/close-txn.sh --json             # 机器可读（stdout 只有一行 JSON）
#   scripts/close-txn.sh --dry-run          # 只打印将执行的命令，不执行任何步骤、不建日志目录
#   scripts/close-txn.sh --selftest         # 离线自检（桩替掉全部被调件，绝不碰设备/远端）
#   scripts/close-txn.sh --only gens,doctor # 只跑指定步骤（调试判据用）
#
# 退出码：0 = 全绿；1 = 有 FAIL；2 = 用法错；3 = 判据绿但有待人工项（未提交 / 未推送 / 设备未跑）
#
# 输出：每步一行 `[PASS]/[FAIL]/[SKIP]/[ATTN] <step>  <detail>  <秒>`，末尾汇总行；
#       原始日志落 out/close-txn/<ts>/<step>.log（--dry-run 不建目录）。
#
# 环境覆盖（验收接缝，正常使用无需设）：
#   CTX_DOCTOR / CTX_COUNTS / CTX_GEN_HISTORY / CTX_GEN_SCRIPTS_INDEX / CTX_GEN_REPORTS_INDEX /
#   CTX_PENDING / CTX_DEVICE / CTX_GIT   被调件路径（自检桩用）
#   CTX_OUT=<dir>                   日志根（默认 out/close-txn）
#   CTX_REMOTES="github origin"     推送目标与领先判据的远端集合（禁在此加 https 远端）
#   CTX_STEP_BOX=<s> / CTX_PUSH_BOX=<s>   各步硬截止盒（默认 900 / 300；全局规则 14 要求套 timeout -k）
#   CLOSE_TXN_SELFTEST=<path>       自检入口（默认 scripts/close-txn-selftest.sh）
set -uo pipefail
SELF=$(basename "$0")
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || { echo "close-txn: 进不了仓库根 $ROOT" >&2; exit 2; }

CTX_DOCTOR=${CTX_DOCTOR:-$ROOT/scripts/check-doctor.sh}
CTX_COUNTS=${CTX_COUNTS:-$ROOT/scripts/check-progress-counts.sh}
CTX_GEN_HISTORY=${CTX_GEN_HISTORY:-$ROOT/scripts/gen-history.sh}
CTX_GEN_SCRIPTS_INDEX=${CTX_GEN_SCRIPTS_INDEX:-$ROOT/scripts/gen-scripts-index.py}
CTX_GEN_REPORTS_INDEX=${CTX_GEN_REPORTS_INDEX:-$ROOT/scripts/reports-index.py}
CTX_PENDING=${CTX_PENDING:-$ROOT/scripts/pending-queue.py}
CTX_DEVICE=${CTX_DEVICE:-$ROOT/scripts/device-regression.sh}
CTX_GIT=${CTX_GIT:-git}
SELFTEST=${CLOSE_TXN_SELFTEST:-$ROOT/scripts/close-txn-selftest.sh}
CTX_OUT=${CTX_OUT:-$ROOT/out/close-txn}
CTX_REMOTES=${CTX_REMOTES:-"github origin"}
STEP_BOX=${CTX_STEP_BOX:-900}
PUSH_BOX=${CTX_PUSH_BOX:-300}
COMMIT_MSG_DEFAULT="chore: 收尾事务（close-txn）"

ALL_STEPS="preflight gens counts pending doctor device git"

JSON=0
DRY=0
FIX=0
DEVICE=0
COMMIT=0
PUSH=0
FETCH=0
ADD_ALL=0
MSG=""
ONLY=""

usage() {
	sed -n '2,/^set -uo pipefail/p' "$SELF" | grep '^#' | sed 's/^# \{0,1\}//'
}
die_usage() {
	echo "close-txn: $*" >&2
	echo "用法：scripts/close-txn.sh [--fetch] [--fix] [--device] [--commit [-m 消息] [--all]] [--push]" >&2
	echo "                        [--json] [--dry-run] [--selftest] [--only a,b] [--help]" >&2
	exit 2
}

while [ $# -gt 0 ]; do
	case "$1" in
	--fix) FIX=1 ;;
	--device) DEVICE=1 ;;
	--commit) COMMIT=1 ;;
	--push) PUSH=1 ;;
	--fetch) FETCH=1 ;;
	--all) ADD_ALL=1 ;;
	-m | --message) shift; [ $# -gt 0 ] || die_usage "-m 需要参数"; MSG=$1 ;;
	--json) JSON=1 ;;
	--dry-run) DRY=1 ;;
	--only) shift; [ $# -gt 0 ] || die_usage "--only 需要参数"; ONLY=$1 ;;
	--selftest) shift; exec bash "$SELFTEST" "$@" ;;
	-h | --help) usage; exit 0 ;;
	*) die_usage "未知参数 $1" ;;
	esac
	shift
done

# --commit/--push 隐含 --fix：派生件（HISTORY/days、scripts/README.md、reports/README.md）
# 必须先与提交一致，否则「门绿」与「提交内容」脱节。
if [ "$COMMIT" = 1 ] || [ "$PUSH" = 1 ]; then FIX=1; fi

# --only 归一化（未列出的步骤直接不跑；空 = 全部）
want_step() {
	[ -z "$ONLY" ] && return 0
	case ",$ONLY," in *,"$1",*) return 0 ;; esac
	return 1
}
case "$ONLY" in
	"") ;;
	*) for s in ${ONLY//,/ }; do
		case " $ALL_STEPS " in *" $s "*) ;; *) die_usage "--only 未知步骤：$s（可选：$ALL_STEPS）" ;; esac
	done ;;
esac

NAMES=()
FAILS=0
STS=()
DETS=()
SECS=()
LOGDIR=""

record() { NAMES+=("$1"); STS+=("$2"); DETS+=("$3"); SECS+=("$4"); }

# 步骤日志：每步 stdout+stderr 落 <logdir>/<step>.log；--dry-run 时只写 /dev/null
step_log() { if [ -n "$LOGDIR" ]; then printf '%s' "$1" >"$LOGDIR/$2.log"; fi; }

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\000-\037'; }
tail5() { printf '%s' "$1" | tail -5 | tr '\n' ' ' | tr -s ' '; }

# probe <cmd...> → P_RC / P_OUT（output 全量；报告只取末 5 行）
probe() {
	P_OUT=$(timeout -k 10 "$STEP_BOX" "$@" 2>&1)
	P_RC=$?
	return 0
}

# ---------------- 1. preflight ----------------
ahead_of() { # ahead_of <remote> → 本地领先条数；远端引用缺失 ⇒ -1
	local n
	n=$("$CTX_GIT" rev-list --count "$1/main..main" 2>/dev/null) || n=-1
	case "$n" in '' | *[!0-9-]*) n=-1 ;; esac
	printf '%s' "$n"
}

behind_of() { # behind_of <remote> → 本地落后条数；远端引用缺失 ⇒ -1
	local n
	n=$("$CTX_GIT" rev-list --count "main..$1/main" 2>/dev/null) || n=-1
	case "$n" in '' | *[!0-9-]*) n=-1 ;; esac
	printf '%s' "$n"
}

SYNC_ONCE=0
sync_remotes() { # 只在 --fetch 时真联网（每轮只取一次）；返回 1 = 任一远端 fetch 失败
	local r rc=0 out
	[ "$FETCH" = 1 ] || return 0
	[ "$SYNC_ONCE" = 1 ] && return 0
	SYNC_ONCE=1
	for r in $CTX_REMOTES; do
		out=$(timeout -k 10 "$PUSH_BOX" "$CTX_GIT" fetch --quiet "$r" main 2>&1)
		if [ $? -ne 0 ]; then
			SYNC_DETAIL="$SYNC_DETAIL fetch-$r=FAIL($(tail5 "$out"))"
			rc=1
		else
			SYNC_DETAIL="$SYNC_DETAIL fetch-$r=ok"
		fi
	done
	return "$rc"
}

dirty_count() {
	local n
	n=$("$CTX_GIT" status --porcelain 2>/dev/null | wc -l) 2>/dev/null || n=-1
	printf '%s' "$((n + 0))"
}

current_branch() {
	local b
	b=$("$CTX_GIT" rev-parse --abbrev-ref HEAD 2>/dev/null) || b='?'
	printf '%s' "${b:-?}"
}

step_preflight() {
	local br dirty detail r n b
	br=$(current_branch)
	dirty=$(dirty_count)
	SYNC_DETAIL=""
	sync_remotes
	detail="branch=$br dirty=$dirty${SYNC_DETAIL:+ ·$SYNC_DETAIL}"
	for r in $CTX_REMOTES; do
		n=$(ahead_of "$r")
		b=$(behind_of "$r")
		detail="$detail $r/main+$n/-$b"
	done
	step_log "$detail" preflight
	# preflight 只做观测、不下判决：dirty/领先 的「待人工」结论由 git 步负责，
	# 否则 --commit/--push 场景里 preflight 的 ATTN 会把已处理项重复算进退出码（自检实测）。
	S_DETAIL="$detail"
	return 0
}

# ---------------- 2. gens ----------------
# gen_check <name> <check-args...>；过期时（--fix）跑 <name> 无参重生成并复核
gen_one() { # gen_one <label> <bin-or-py> <check-arg|""> <write-args...>
	local label=$1 bin=$2 check=$3
	shift 3
	local out rc
	if [ -n "$check" ]; then
		case "$bin" in
		*.py) out=$(timeout -k 5 120 python3 "$bin" "$check" 2>&1) ;;
		*) out=$(timeout -k 5 120 bash "$bin" "$check" 2>&1) ;;
		esac
		rc=$?
	else
		out=""; rc=0
	fi
	if [ "$rc" = 0 ]; then
		GEN_DETAIL="$GEN_DETAIL $label=ok"
		return 0
	fi
	GEN_DETAIL="$GEN_DETAIL $label=STALE"
	[ "$FIX" = 1 ] || return 1
	case "$bin" in
	*.py) out=$(timeout -k 5 120 python3 "$bin" "$@" 2>&1) ;;
	*) out=$(timeout -k 5 120 bash "$bin" "$@" 2>&1) ;;
	esac
	rc=$?
	[ "$rc" = 0 ] || { GEN_DETAIL="$GEN_DETAIL $label=REGEN-FAIL($(tail5 "$out"))"; return 1; }
	# 重生成后复核：必须真的干净（防止生成器「跑了但没修好」）
	if [ -n "$check" ]; then
		case "$bin" in
		*.py) out=$(timeout -k 5 120 python3 "$bin" "$check" 2>&1) ;;
		*) out=$(timeout -k 5 120 bash "$bin" "$check" 2>&1) ;;
		esac
		rc=$?
		[ "$rc" = 0 ] || { GEN_DETAIL="$GEN_DETAIL $label=STILL-STALE"; return 1; }
	fi
	GEN_DETAIL=$(printf '%s' "$GEN_DETAIL" | sed "s/$label=STALE/$label=fixed/")
	return 0
}

step_gens() {
	GEN_DETAIL=""
	local rc=0
	gen_one gen-history "$CTX_GEN_HISTORY" --check || rc=1
	gen_one gen-scripts-index "$CTX_GEN_SCRIPTS_INDEX" --check-struct || rc=1
	gen_one reports-index "$CTX_GEN_REPORTS_INDEX" --check || rc=1
	# taskboard 任务指针（漂移 exit 1；缺 taskboard 或缺指针文件则跳过，不引入硬依赖）
	if command -v taskboard >/dev/null 2>&1 && [ -f "$ROOT/.pi/taskboard-pointer.md" ]; then
		if timeout -k 5 20 taskboard index --file "$ROOT/.pi/taskboard-pointer.md" --check >/dev/null 2>&1; then
			GEN_DETAIL="$GEN_DETAIL taskboard-pointer=ok"
		elif [ "$FIX" = 1 ] && timeout -k 5 20 taskboard index --file "$ROOT/.pi/taskboard-pointer.md" --write >/dev/null 2>&1; then
			GEN_DETAIL="$GEN_DETAIL taskboard-pointer=fixed"
		else
			GEN_DETAIL="$GEN_DETAIL taskboard-pointer=STALE"
			rc=1
		fi
	fi
	S_DETAIL="$(printf '%s' "$GEN_DETAIL" | sed 's/^ //')"
	step_log "$S_DETAIL" gens
	[ "$rc" = 0 ] || {
		[ "$FIX" = 1 ] || S_DETAIL="$S_DETAIL（跑 --fix 重生成）"
		return 1
	}
	return 0
}

# ---------------- 3. counts ----------------
step_counts() {
	probe bash "$CTX_COUNTS" --selftest
	step_log "$P_OUT" counts
	if [ "$P_RC" = 0 ]; then
		S_DETAIL="计数门自检 rc=0"
		return 0
	fi
	S_DETAIL="计数门自检 rc=$P_RC：$(tail5 "$P_OUT")"
	return 1
}

# ---------------- 3b. pending 台账 ----------------
step_pending() {
	if [ ! -f "$CTX_PENDING" ]; then
		S_DETAIL="缺 $CTX_PENDING（待批台账求值器）"
		return 1
	fi
	probe python3 "$CTX_PENDING" --brief
	step_log "$P_OUT" pending
	local due
	due=$(printf '%s' "$P_OUT" | sed -n 's/.*due=\([0-9]\{1,\}\).*/\1/p' | tail -1)
	if [ -z "$due" ]; then
		S_DETAIL="无判读（rc=$P_RC）：$(tail5 "$P_OUT")"
		return 1
	fi
	if printf '%s' "$P_OUT" | grep -q 'FAIL'; then
		S_DETAIL="台账 schema 坏：$(tail5 "$P_OUT")"
		return 1
	fi
	S_DETAIL="$(printf '%s' "$P_OUT" | sed -n 's/^pending: //p' | tail -1)"

	# 2026-12-08 仓库重整：把 host-queue 的最新 digest 也推到眼前（同一判据不再靠「记得看 out/host-queue」）。
	# 只读、缺文件即跳过。口径（2026-12-08 修）：`## 需要注意` 是 host-queue 自己定义的 attention_rc
	# （如 bot-review rc=3 = 未处理 Medium，已登记台账 B10/H19）⇒ 只推到眼前、不改本步退码；
	# 只有 `## 需要修`（非预期退码 / 超时）才算待处理。否则一条已登记的 Medium 会让收尾长期假红。
	local hq_digest="$ROOT/out/host-queue/latest.md" hq_attn="" hq_err=""
	if [ -f "$hq_digest" ]; then
		hq_attn=$(awk '/^## 需要注意/{f=1;next} /^## /{f=0} f && NF' "$hq_digest" | head -3)
		hq_err=$(awk '/^## 需要修/{f=1;next} /^## /{f=0} f && NF' "$hq_digest" | head -3)
	fi
	if [ -n "$hq_attn" ]; then
		S_DETAIL="$S_DETAIL（host-queue 注意：$(printf '%s' "$hq_attn" | tr '\n' ';' | cut -c1-120)）"
	fi
	if [ -n "$hq_err" ]; then
		S_DETAIL="$S_DETAIL（host-queue 需修：$(printf '%s' "$hq_err" | tr '\n' ';' | cut -c1-120)）"
		return 3
	fi
	[ "$due" = "0" ] && return 0
	return 3
}

# ---------------- 4. doctor ----------------
step_doctor() {
	probe bash "$CTX_DOCTOR" --json
	step_log "$P_OUT" doctor
	local fails warns
	fails=$(printf '%s' "$P_OUT" | sed -n 's/.*"fail":\([0-9]\{1,\}\).*/\1/p' | tail -1)
	warns=$(printf '%s' "$P_OUT" | sed -n 's/.*"warn":\([0-9]\{1,\}\).*/\1/p' | tail -1)
	if [ -z "$fails" ]; then
		S_DETAIL="无 JSON 汇总（rc=$P_RC）：$(tail5 "$P_OUT")"
		[ "$P_RC" = 0 ] && return 0
		return 1
	fi
	S_DETAIL="fail=$fails warn=${warns:-?}"
	[ "$fails" = "0" ] && return 0
	# 只把 FAIL 行摘出来（不把整份日志读进上下文）
	local bad
	bad=$(printf '%s' "$P_OUT" | grep -o '"msg":"[^"]*"' | head -3 | sed 's/"msg":"//;s/"$//')
	[ -n "$bad" ] && S_DETAIL="$S_DETAIL 首条：$(printf '%s' "$bad" | head -1)"
	return 1
}

# ---------------- 5. device ----------------
step_device() {
	if [ "$DEVICE" = 0 ]; then
		S_DETAIL="未启用（--device 才跑）"
		return 4
	fi
	probe bash "$CTX_DEVICE" --quick --json
	step_log "$P_OUT" device
	local fails
	fails=$(printf '%s' "$P_OUT" | sed -n 's/.*"summary":{"pass":[0-9]*,"fail":\([0-9]\{1,\}\).*/\1/p' | tail -1)
	if [ -z "$fails" ]; then
		if [ "$P_RC" = 3 ]; then
			S_DETAIL="设备不可达 ⇒ SKIP（rc=3）"
			return 4
		fi
		S_DETAIL="无 JSON 汇总（rc=$P_RC）：$(tail5 "$P_OUT")"
		return 1
	fi
	S_DETAIL="fail=$fails"
	[ "$fails" = "0" ] && return 0
	return 1
}

# ---------------- 6. git ----------------
step_git() {
	local dirty detail r n b rc=0 attn=0
	# 契约（PLAN §3）：前序步骤有 FAIL ⇒ 只做只读判读，不提交、不推送。
	# 理由：2026-12-04 首次 dogfood 实测过漏洞——doctor/gens 红了仍然 commit+push，
	# 把过期的 HISTORY/days 推上远端，等于门禁形同虚设。
	if [ "$COMMIT" = 1 ] || [ "$PUSH" = 1 ]; then
		if [ "$FAILS" -gt 0 ]; then
			S_DETAIL="前序 $FAILS 步 FAIL ⇒ 跳过提交/推送（只读判据：dirty=$(dirty_count)）"
			step_log "$S_DETAIL" git
			return 1
		fi
	fi
	SYNC_DETAIL=""
	sync_remotes
	dirty=$(dirty_count)
	detail="dirty=$dirty"

	if [ "$dirty" != "0" ]; then
		if [ "$COMMIT" = 0 ]; then
			detail="$detail 未提交（--commit 提交已跟踪件，--all 含未跟踪件）"
			attn=1
		else
			local out
			out=$(timeout -k 5 "$STEP_BOX" "$CTX_GIT" add -u 2>&1)
			rc=$?
			[ "$rc" = 0 ] || { S_DETAIL="git add -u 失败：$(tail5 "$out")"; step_log "$out" git; return 1; }
			if [ "$ADD_ALL" = 1 ]; then
				out=$(timeout -k 5 "$STEP_BOX" "$CTX_GIT" add -A 2>&1)
				rc=$?
				[ "$rc" = 0 ] || { S_DETAIL="git add -A 失败：$(tail5 "$out")"; step_log "$out" git; return 1; }
			fi
			local msg=${MSG:-$COMMIT_MSG_DEFAULT}
			out=$(timeout -k 5 "$STEP_BOX" "$CTX_GIT" commit -m "$msg" 2>&1)
			rc=$?
			step_log "$out" git
			if [ "$rc" != 0 ]; then
				S_DETAIL="commit 失败：$(tail5 "$out")"
				return 1
			fi
			dirty=0
			detail="$detail→已提交"
		fi
	fi

	for r in $CTX_REMOTES; do
		n=$(ahead_of "$r")
		b=$(behind_of "$r")
		detail="$detail $r/main+$n/-$b"
		if [ "$n" = "0" ]; then
			[ "$b" = "0" ] || { attn=1; detail="$detail 落后远端（需先取回/合并）"; }
			continue
		fi
		if [ "$PUSH" = 0 ]; then
			attn=1
			continue
		fi
		case "$("$CTX_GIT" remote get-url "$r" 2>/dev/null)" in
		*https://*)
			S_DETAIL="$detail 拒绝推送 $r：远端是 https（全局规则 14：未登录图形会话禁 HTTPS 远端命令）"
			step_log "$S_DETAIL" git
			return 1
			;;
		esac
		local pout
		pout=$(timeout -k 10 "$PUSH_BOX" "$CTX_GIT" push "$r" main 2>&1)
		rc=$?
		step_log "$pout" "git-push-$r"
		if [ "$rc" != 0 ]; then
			S_DETAIL="$detail push $r 失败：$(tail5 "$pout")"
			return 1
		fi
		n=$(ahead_of "$r")
		detail="$detail(push→+$n)"
		[ "$n" = "0" ] || { attn=1; detail="$detail 推送后仍领先"; }
	done

	if [ "$attn" = 1 ] && [ "$FETCH" = 0 ]; then
		detail="$detail（领先数基于本地远端引用，可能过期：加 --fetch 取真值）"
	fi
	S_DETAIL="$detail"
	step_log "$S_DETAIL" git
	[ "$rc" = 0 ] || return 1
	[ "$attn" = 0 ] && return 0
	return 3
}

# ---------------- 调度 ----------------
run_step() { # run_step <name> <fn>
	local name=$1 fn=$2 t0 t1 rc st
	t0=$(date +%s%N)
	"$fn"
	rc=$?
	t1=$(date +%s%N)
	SEC=$(((t1 - t0) / 1000000))
	case "$rc" in
	0) st=PASS ;;
	3) st=ATTN ;;
	4) st=SKIP ;;
	*) st=FAIL ;;
	esac
	[ "$st" = FAIL ] && FAILS=$((FAILS + 1))
	record "$name" "$st" "${S_DETAIL:-}" "$SEC"
	[ "$JSON" = 1 ] || printf '[%s] %-9s %s  %sms\n' "$st" "$name" "${S_DETAIL:-}" "$SEC"
}

STEP_FNS=""
for s in $ALL_STEPS; do want_step "$s" && STEP_FNS="$STEP_FNS $s"; done
[ -n "$STEP_FNS" ] || die_usage "没有选中任何步骤"

if [ "$DRY" = 1 ]; then
	echo "== close-txn dry-run：$STEP_FNS =="
	for s in $STEP_FNS; do
		case "$s" in
		preflight) echo "  preflight  $CTX_GIT rev-parse --abbrev-ref HEAD; $CTX_GIT status --porcelain; rev-list --count <r>/main..main" ;;
		gens) echo "  gens       bash $CTX_GEN_HISTORY --check; python3 $CTX_GEN_SCRIPTS_INDEX --check-struct; python3 $CTX_GEN_REPORTS_INDEX --check$([ "$FIX" = 1 ] && echo '（过期则重生成）')" ;;
		counts) echo "  counts     bash $CTX_COUNTS --selftest" ;;
		pending) echo "  pending    python3 $CTX_PENDING --brief" ;;
		doctor) echo "  doctor     bash $CTX_DOCTOR --json" ;;
		device) [ "$DEVICE" = 1 ] && echo "  device     bash $CTX_DEVICE --quick --json" || echo "  device     跳过（未给 --device）" ;;
		git) echo "  git        status/add -u$([ "$ADD_ALL" = 1 ] && echo ' + add -A')$([ "$COMMIT" = 1 ] && echo ' + commit')$([ "$PUSH" = 1 ] && echo " + push $CTX_REMOTES")" ;;
		esac
	done
	echo "  （dry-run：不执行、不建日志目录、不改工作区）"
	exit 0
fi

TS=$(date +%Y%m%d-%H%M%S)
LOGDIR="$CTX_OUT/$TS"
mkdir -p "$LOGDIR" 2>/dev/null || LOGDIR=""
[ "$JSON" = 1 ] || echo "== close-txn $(date +%F' '%T) · logdir=$LOGDIR =="

for s in $STEP_FNS; do
	run_step "$s" "step_$s"
done

np=0 nf=0 ns=0 na=0
for i in "${!NAMES[@]}"; do
	case "${STS[$i]}" in
	PASS) np=$((np + 1)) ;;
	FAIL) nf=$((nf + 1)) ;;
	SKIP) ns=$((ns + 1)) ;;
	ATTN) na=$((na + 1)) ;;
	esac
done

rc=0
[ "$nf" -gt 0 ] && rc=1
[ "$rc" = 0 ] && [ "$na" -gt 0 ] && rc=3

if [ "$JSON" = 1 ]; then
	printf '{"rc":%d,"logdir":"%s","summary":{"pass":%d,"fail":%d,"skip":%d,"attn":%d},"steps":[' \
		"$rc" "$(json_escape "${LOGDIR:-}")" "$np" "$nf" "$ns" "$na"
	first=1
	for i in "${!NAMES[@]}"; do
		[ "$first" = 1 ] || printf ','
		first=0
		printf '{"name":"%s","status":"%s","detail":"%s","ms":%s}' \
			"$(json_escape "${NAMES[$i]}")" "${STS[$i]}" "$(json_escape "${DETS[$i]}")" "${SECS[$i]}"
	done
	printf ']}\n'
	exit "$rc"
fi

echo "== $np PASS / $nf FAIL / $ns SKIP / $na ATTN =="
case "$rc" in
0) echo "结论：收尾判据全绿" ;;
1) echo "结论：有 FAIL → 先修，再重跑（日志 $LOGDIR）" ;;
3) echo "结论：判据绿，但有待人工项（未提交 / 未推送 / 设备未跑）→ 见 ATTN 行" ;;
esac
exit "$rc"
