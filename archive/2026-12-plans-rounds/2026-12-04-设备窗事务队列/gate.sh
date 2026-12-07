#!/usr/bin/env bash
# 设备窗事务队列 gate：--lane d（runner）| --lane l（锁单一真源）| --lane w（接线）；无参 = 三条都跑
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
#
# 隔离纪律：lane l 的所有争锁实验都用**假 TAB**（锁路径落在 /tmp/elden-device-fake_…），
# 绝不碰真设备锁 `/tmp/elden-device-root_192_168_7_1.lock`，也不会挡住并行会话的设备访问。
set -uo pipefail
REPO=/home/xuqianhui/y700-elden
cd "$REPO" || exit 2
SELF=$(basename "$0")
fail() { echo "  FAIL: $*"; RC=1; }
ok() { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

RC=0
DO_D=0
DO_L=0
DO_W=0
case "${1:---all}" in
--lane) case "${2:-}" in d) DO_D=1 ;; l) DO_L=1 ;; w) DO_W=1 ;; *) echo "usage: $SELF --lane d|l|w"; exit 2 ;; esac ;;
--all | "") DO_D=1; DO_L=1; DO_W=1 ;;
*) echo "usage: $SELF [--lane d|l|w]"; exit 2 ;;
esac

DJ=scripts/device-job.sh
FAKE_TAB=fake@10.0.0.1
FAKE_LOCK=/tmp/elden-device-fake_10_0_0_1.lock
TMP=$(mktemp -d "${TMPDIR:-/tmp}/device-job-gate.XXXXXX") || { echo "cannot mktemp" >&2; exit 2; }
trap 'rm -rf "${TMP:-}"' EXIT

# ---------------- lane D：runner ----------------
lane_d() {
	echo "== lane D：device-job runner =="
	bash -n "$DJ" && ok "A1 bash -n $DJ" || fail "A1 bash -n $DJ"
	command -v jq >/dev/null && ok "A1 依赖 jq 在位（$(jq --version)）" || fail "A1 缺 jq"
	for f in new run list status validate --selftest --dry-run --from-scratch; do
		grep -q -- "$f" "$DJ" && ok "A1 支持 $f" || fail "A1 缺 $f"
	done
	local n
	n=$(grep -cE 'ssh +[a-z]*@|192\.168\.7\.1|fastboot ' "$DJ" || true)
	[ "$n" = 0 ] && ok "A2 不自造设备通道（0 处）" || fail "A2 runner 出现 $n 处设备通道"
	grep -q 'lib-device-lock.sh' "$DJ" && ok "A2 持锁走 lib（单一真源）" || fail "A2 未走 lib 持锁"
	n=$(grep -c "elden-device-" "$DJ" || true)
	[ "$n" = 0 ] && ok "A2 不自拼锁路径（0 处）" || fail "A2 自拼锁路径 $n 处"
	n=$(grep -c 'timeout -k' "$DJ" || true)
	[ "$n" -ge 2 ] && ok "A3 timeout -k 包裹 $n 处" || fail "A3 timeout -k 仅 $n 处"

	# S1 自检
	local out rc cnt
	out=$(timeout -k 5 300 bash "$DJ" --selftest 2>&1)
	rc=$?
	cnt=$(printf '%s' "$out" | sed -n 's/== device-job selftest \([0-9]*\/[0-9]*\) PASS ==/\1/p')
	[ "$rc" = 0 ] && ok "S1 自检 $cnt" || fail "S1 自检 rc=$rc：$(printf '%s' "$out" | grep '  FAIL' | head -3 | tr '\n' ' ')"

	# S2 示例 spec 通过 validate
	for s in 20261204-readonly-sample 20261204-quick-verify; do
		rc=0
		bash "$DJ" validate "$s" >/dev/null 2>&1 || rc=$?
		[ "$rc" = 0 ] && ok "S2 spec 合法：$s" || fail "S2 spec 非法：$s"
	done

	# S3 真设备跑过的证据（离线判读；没有记录就 SKIP，不装成绿）
	local sum
	sum=$(ls -1d out/device-jobs/20261204-readonly-sample/*/ 2>/dev/null | tail -1)
	if [ -n "$sum" ] && [ -f "$sum/summary.json" ]; then
		local jrc jn
		jrc=$(jq -r .rc "$sum/summary.json")
		jn=$(cat "$sum"/journal.jsonl | grep -c '"stage"')
		[ "$jrc" = 0 ] && [ "$jn" -ge 4 ] && ok "S3 真设备一次运行 rc=0 且 journal $jn 条" \
			|| fail "S3 真设备运行 rc=$jrc journal=$jn"
	else
		skip "S3 无 out/device-jobs/20261204-readonly-sample 运行记录（真设备未跑过）"
	fi

	# X 反向控制：pre 失败的 spec ⇒ rc=1 且不跑 steps（离线，不碰设备）
	cat >"$TMP/pre-fail.json" <<EOF
{"id":"gate-prefail","needs_device":false,"pre":[{"name":"p","argv":["sh","-c","exit 1"]}],
 "steps":[{"name":"s","argv":["sh","-c","touch $TMP/should-not-exist"]}]}
EOF
	rc=0
	DEVICE_JOBS_DIR=$TMP/jobs DEVICE_JOBS_OUT=$TMP/out bash "$DJ" run "$TMP/pre-fail.json" >"$TMP/prefail.log" 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "X pre 失败 ⇒ rc=1" || fail "X pre 失败 rc=$rc"
	[ ! -e "$TMP/should-not-exist" ] && ok "X pre 失败不跑 steps" || fail "X pre 失败仍跑了 steps"
	grep -q "未动设备" "$TMP/prefail.log" && ok "X 文案说明未动设备" || fail "X 缺「未动设备」文案"
}

# ---------------- lane L：锁单一真源 ----------------
lane_l() {
	echo "== lane L：设备锁单一真源（PITFALLS #834） =="

	# A1 路径计算点收敛
	local hits
	hits=$(grep -rn 'elden-device-' scripts/*.sh scripts/*.py 2>/dev/null | grep -v '^scripts/d23-kdump-run.sh' | wc -l)
	[ "$hits" -le 3 ] && ok "A1 /tmp 锁路径计算点 $hits 处（应只在 lib + device-lock.sh + 注释）" \
		|| fail "A1 锁路径计算点 $hits 处（>3：又有地方自拼）"
	grep -q 'device_lock_path' scripts/lib-device-lock.sh && ok "A1 lib 提供 device_lock_path()" || fail "A1 lib 缺 device_lock_path()"
	grep -q 'LOCK=$(device_lock_path)' scripts/device-lock.sh && ok "A1 device-lock.sh 用 lib 口径" || fail "A1 device-lock.sh 仍自拼"

	# A2 两个入口算出的路径必须逐字相同
	local p1 p2
	p1=$(TAB=$FAKE_TAB bash -c '. scripts/lib-device-lock.sh; device_lock_path')
	p2=$(TAB=$FAKE_TAB bash -c 'bash scripts/device-lock.sh --status' | sed 's/.*(\(.*\))/\1/')
	[ "$p1" = "$p2" ] && ok "A2 两条入口路径一致（$p1）" || fail "A2 路径不一致：lib=$p1 device-lock=$p2"

	# S1 双向互斥：lib 家族持锁 ⇒ device-lock.sh 必 BUSY
	rm -f "$FAKE_LOCK"
	( flock -x 9 && sleep 6 ) 9>>"$FAKE_LOCK" &
	local holder=$!
	sleep 1
	local st rc=0
	st=$(TAB=$FAKE_TAB bash scripts/device-lock.sh --status)
	case "$st" in BUSY*) ok "S1 lib 家族持锁 ⇒ device-lock.sh --status = BUSY" ;; *) fail "S1 --status 未报 BUSY：$st" ;; esac
	rc=0
	TAB=$FAKE_TAB LOCK_WAIT=1 timeout -k 5 30 bash scripts/device-lock.sh true >/dev/null 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "S1 lib 家族持锁 ⇒ device-lock.sh 拒绝执行（rc=1）" || fail "S1 device-lock.sh 未被挡住（rc=$rc）"
	wait "$holder" 2>/dev/null

	# S2 反向：device-lock.sh 持锁 ⇒ lib 家族必阻塞
	rm -f "$FAKE_LOCK"
	TAB=$FAKE_TAB bash scripts/device-lock.sh bash -c 'sleep 5' >/dev/null 2>&1 &
	holder=$!
	sleep 1.2
	rc=0
	TAB=$FAKE_TAB LOCK_WAIT=1 bash -c '. scripts/lib-device-lock.sh; device_lock_acquire' >/dev/null 2>&1 || rc=$?
	[ "$rc" = 1 ] && ok "S2 device-lock.sh 持锁 ⇒ lib 家族阻塞（rc=1）" || fail "S2 lib 家族未被挡住（rc=$rc）"
	wait "$holder" 2>/dev/null
	rm -f "$FAKE_LOCK"

	# X 反作弊：把 device-lock.sh 换回旧口径（echo）的副本 ⇒ S1 必须看不到 BUSY
	local old=$TMP/device-lock-old.sh
	sed 's#LOCK=$(device_lock_path)#LOCK=${DEVICE_LOCK:-/tmp/elden-device-$(echo "$TAB" | tr -c "A-Za-z0-9" "_").lock}#' \
		scripts/device-lock.sh >"$old"
	chmod +x "$old"
	if diff -q "$old" scripts/device-lock.sh >/dev/null; then
		skip "X 无法构造旧口径副本（sed 未命中）"
	else
		rm -f "$FAKE_LOCK"
		( flock -x 9 && sleep 4 ) 9>>"$FAKE_LOCK" &
		holder=$!
		sleep 1
		local stold
		stold=$(TAB=$FAKE_TAB bash "$TMP/device-lock-old.sh" --status 2>/dev/null)
		case "$stold" in
		BUSY*) fail "X 旧口径副本竟看到 BUSY（说明 #834 未被真正修掉）" ;;
		*) ok "X 旧口径副本看不到 BUSY（＝#834 的失效机制真实存在，门有判别力）" ;;
		esac
		wait "$holder" 2>/dev/null
		rm -f /tmp/elden-device-fake_10_0_0_1_.lock "$FAKE_LOCK"
	fi

	# S3 PITFALLS 条目与索引齐（doctor §8 口径）
	local dout drc
	dout=$(timeout -k 5 300 python3 scripts/doctor/s07-08-docs.py 2>&1)
	drc=$?
	[ "$drc" = 0 ] && ok "S3 doctor §7/§8（索引↔正文）绿" || fail "S3 doctor §7/§8 红：$(printf '%s' "$dout" | grep FAIL | head -2 | tr '\n' ' ')"
	grep -q '^# #834' PITFALLS/sessions/834-*.md && ok "S3 正文含 ## #834" || fail "S3 正文缺标题"
	grep -q '#834' PITFALLS/README.md && ok "S3 索引含 #834" || fail "S3 索引缺 #834"
}

# ---------------- lane W：接线 ----------------
lane_w() {
	echo "== lane W：接线与收尾 =="
	grep -q 'scripts/device-job.sh' .pi/AGENT-OPS.md && ok "A1 AGENT-OPS 指向 device-job.sh" || fail "A1 AGENT-OPS 缺指针"
	if timeout -k 5 120 python3 scripts/gen-scripts-index.py --check-struct >/dev/null 2>&1; then
		ok "A2 scripts/README.md 结构最新"
	else
		fail "A2 scripts/README.md 过期 → python3 scripts/gen-scripts-index.py"
	fi
	grep -q 'device-job.sh' scripts/README.md && ok "A2 索引含 device-job.sh" || fail "A2 索引缺 device-job.sh"
	local refs
	refs=$(grep -rl 'device-job' --include='*.md' --include='*.sh' . 2>/dev/null | grep -v '^./out/' | grep -v 'scripts/device-job' | wc -l)
	[ "$refs" -ge 3 ] && ok "A3 被 $refs 个文件引用（非孤儿）" || fail "A3 引用者仅 $refs 个"
	[ -f .pi/plans/2026-12-04-设备窗事务队列/REPORT.md ] && ok "A4 有 REPORT.md" || fail "A4 缺 REPORT.md"

	local out rc nf
	out=$(timeout -k 5 900 bash scripts/check-doctor.sh 2>&1)
	rc=$?
	nf=$(printf '%s' "$out" | grep -c '  \[FAIL\]' || true)
	[ "$rc" = 0 ] && [ "$nf" = 0 ] && ok "S1 全量 check-doctor FAIL=0" \
		|| fail "S1 check-doctor rc=$rc FAIL=$nf：$(printf '%s' "$out" | grep '  \[FAIL\]' | head -3 | tr '\n' ' ')"
}

[ "$DO_D" = 1 ] && lane_d
[ "$DO_L" = 1 ] && lane_l
[ "$DO_W" = 1 ] && lane_w
echo "== gate rc=$RC =="
exit "$RC"
