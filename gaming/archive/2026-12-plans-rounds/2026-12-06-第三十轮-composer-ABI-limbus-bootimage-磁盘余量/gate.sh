#!/usr/bin/env bash
# 2026-12-06 第三十轮 gate（lane a/b/c）
# 用法：bash gate.sh --lane <a|b|c> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." 2>/dev/null && pwd)
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c"

# ---------------------------------------------------------------- lane a
lane_a() {
	echo "== lane a: droidloom 61 composer ABI 差分 =="
	local D=out/droidloom-composer-abi-20261206 rpt=reports/droidloom-composer-abi-r30-20261206.md
	local s55=eb3787b07e72a27f419ec6d0dc47a155a3a4d6710989d71a5bcbb4250ea82a8a
	local s61=f39934fa46d7c51610e931752d1ab8ce8a3a957fa814952692493d40395e9998
	[ -f "$D/composer-55.dylib.so" ] && [ "$(sha256sum "$D/composer-55.dylib.so" | awk '{print $1}')" = "$s55" ] \
		&& ok "a1 composer-55 sha 与在役件一致" || fail "a1 composer-55 缺或 sha 不符"
	[ -f "$D/composer-61.dylib.so" ] && [ "$(sha256sum "$D/composer-61.dylib.so" | awk '{print $1}')" = "$s61" ] \
		&& ok "a2 composer-61 sha 与 61 包一致" || fail "a2 composer-61 缺或 sha 不符"
	if [ -s "$D/abi.tsv" ]; then
		local n
		n=$(awk -F'\t' 'NR>1 && NF>=4' "$D/abi.tsv" | wc -l | tr -d ' ')
		[ "$n" -ge 10 ] && ok "a3 abi.tsv 数据行 $n（≥10）" || fail "a3 abi.tsv 数据行仅 $n（<10）"
		head -1 "$D/abi.tsv" | grep -q 'verdict' && ok "a3 abi.tsv 含 verdict 列" || fail "a3 abi.tsv 缺 verdict 列"
		awk -F'\t' 'NR>1 && $NF==""{c++} END{exit c>0}' "$D/abi.tsv" \
			&& ok "a4 每行有 verdict" || fail "a4 有 verdict 为空的行"
	else
		fail "a3 缺 $D/abi.tsv"
	fi
	[ -s "$D/needed.tsv" ] && ok "a5 needed.tsv 在（DT_NEEDED 差分）" || fail "a5 缺 $D/needed.tsv"
	[ -s "$rpt" ] && ok "a6 报告在（$rpt）" || fail "a6 缺报告 $rpt"
	if [ -s "$rpt" ]; then
		grep -qE '^(ROOTCAUSE|NO-DIFF):' "$rpt" && ok "a7 报告有 ROOTCAUSE:/NO-DIFF: 结论行" \
			|| fail "a7 报告缺 ROOTCAUSE:/NO-DIFF: 结论行"
		grep -qiE '下一步|next step' "$rpt" && ok "a7 报告有下一步" || fail "a7 报告缺下一步"
	fi
}

# ---------------------------------------------------------------- lane b
lane_b() {
	echo "== lane b: limbus 单键 ro.bootimage.build.fingerprint =="
	local D=out/limbus-bootimage-r30-20261206 rpt=reports/limbus-singlekey-bootimage-r30-20261206.md
	for f in 00-pregate-resolve-activity.txt 05-baseline-launch.txt 06-hkr-baseline.txt \
	         10-edit.diff 12-build-sha.txt 13-abidiff.tsv 14-device-backup.txt 15-deploy.txt \
	         16-getprop-after.txt 17-getprop-diff.txt 20-judge-launch.txt 21-hkr-after.txt \
	         30-rollback-deploy.txt 32-rollback-verify.txt 33-negative-control-launch.txt \
	         40-src-restore.txt 41-final-state.txt; do
		[ -s "$D/$f" ] && ok "b1 $f 在" || fail "b1 缺 $D/$f"
	done
	[ -s "$D/10-edit.diff" ] && \
		{ [ "$(grep -c '^@@' "$D/10-edit.diff")" -le 2 ] && ok "b2 源码 diff 只有 1 个 hunk（≤2 @@）" || fail "b2 源码 diff 多个 hunk"; }
	[ -s "$D/10-edit.diff" ] && grep -q 'ro\.bootimage\.build\.fingerprint' "$D/10-edit.diff" \
		&& ok "b3 改的是目标键" || fail "b3 diff 未含 ro.bootimage.build.fingerprint"
	if [ -s "$D/17-getprop-diff.txt" ]; then
		if grep -qi 'INVALID' "$D/17-getprop-diff.txt"; then
			ok "b4 键未生效被如实判 INVALID（回滚后仍算 lane 通过）"
		else
			grep -q 'ro\.bootimage\.build\.fingerprint' "$D/17-getprop-diff.txt" \
				&& ok "b4 getprop 侧该键有变化记录" || fail "b4 getprop diff 未涉及该键"
		fi
	else
		fail "b4 缺 17-getprop-diff.txt"
	fi
	[ -s "$D/21-hkr-after.txt" ] && grep -q 'Root_Detection' "$D/21-hkr-after.txt" \
		&& grep -q 'ErrCode' "$D/21-hkr-after.txt" && ok "b5 判据 .hkr 三判据在" || fail "b5 判据 .hkr 不全"
	[ -s "$D/32-rollback-verify.txt" ] && grep -q '0f175d5c' "$D/32-rollback-verify.txt" \
		&& ok "b6 回滚核实含 0f175d5c…" || fail "b6 回滚核实未证 0f175d5c…"
	[ -s "$D/40-src-restore.txt" ] && grep -q '536c1287' "$D/40-src-restore.txt" \
		&& ok "b7 源码树已还原（536c1287…）" || fail "b7 源码树未还原"
	[ -s "$D/41-final-state.txt" ] && grep -q 'Android is ready' "$D/41-final-state.txt" \
		&& ok "b8 设备终态 ready" || fail "b8 设备终态非 ready"
	[ -s "$D/drive.sh" ] && ok "b9 drive.sh 在（可复跑）" || fail "b9 缺 drive.sh"
	[ -s "$rpt" ] && ok "b10 报告在（$rpt）" || fail "b10 缺报告 $rpt"
	ls patches-userland/droidloom-single-key-bootimage-20261206/0001-*.patch >/dev/null 2>&1 \
		&& ok "b11 补丁件在" || fail "b11 缺补丁件"
	# 设备现查（只读；无锁也能读）
	local sha
	sha=$(timeout -k 5 60 ssh elden-root 'sha256sum /usr/bin/droidloom-supervisor' 2>/dev/null | awk '{print $1}')
	if [ "$sha" = 0f175d5c15cdaa06cc3798eac432ee5758e9946244c2dceda38cf5381bd3ff76 ]; then
		ok "b12 设备在役 supervisor 现查 = 0f175d5c…（已回滚）"
	else
		fail "b12 设备在役 supervisor 现查 = ${sha:-<读不到>}（不是 0f175d5c…）"
	fi
}

# ---------------------------------------------------------------- lane c
lane_c() {
	echo "== lane c: 磁盘/文档余量第三刀 =="
	local D=out/repo-slim3-r30 rpt=reports/repo-slim3-r30-20261206.md
	local ho=$HOME/elden-cache/out-of-repo/SESSIONS-archive-20261206
	# c1 裁决（2026-12-06 父代理）：SESSIONS/archive **保留仓内**。
	# 理由：scripts/doctor/41-session-archive.sh 把 `session-archive.py --check` 硬接为 §41；
	# mode_check 用 os.path.join(root, r['path']) 解析 238 行 `SESSIONS/archive/…`，外置根当前不支持 ⇒
	# 移出即 238 行 [bad]、check-doctor FAIL=1（第十八轮已实测并回滚）。127 MiB 收益 ≪ 改门风险。
	# 三态：留仓 + 裁决件 ⇒ ok；留仓无裁决件 ⇒ ok（默认）；已移出 ⇒ 必须 §41 仍绿，否则 FAIL。
	if [ -d SESSIONS/archive ] && [ -n "$(ls -A SESSIONS/archive 2>/dev/null)" ]; then
		if [ -s "$D/archive-decision.txt" ]; then
			ok "c1 SESSIONS/archive 依裁决保留仓内（$D/archive-decision.txt）"
		else
			ok "c1 SESSIONS/archive 保留仓内（默认，§41 硬门要求现场）"
		fi
		if timeout -k 10 120 python3 scripts/session-archive.py --check >/tmp/g30-arc.log 2>&1; then
			ok "c1b session-archive --check rc=0（§41 判据未红）"
		else
			fail "c1b session-archive --check 非 0（/tmp/g30-arc.log）"
		fi
		[ -s SESSIONS/ARCHIVE-INDEX.tsv ] && ok "c2 名录在仓（ARCHIVE-INDEX.tsv）" || fail "c2 名录缺失"
		skip "c3/c4/c5 出仓件（已裁决不出仓，不适用）"
	else
		[ -s "$ho/MANIFEST.sha256" ] && ok "c1 出仓件有 MANIFEST.sha256" || fail "c1 已移出但缺 $ho/MANIFEST.sha256"
		[ -s "$ho/README.md" ] && grep -q 'mv ' "$ho/README.md" && ok "c2 出仓 README 有还原命令" || fail "c2 出仓 README 缺还原命令"
		[ -s SESSIONS/ARCHIVE-INDEX.tsv ] && ok "c3 名录留仓（ARCHIVE-INDEX.tsv）" || fail "c3 名录被移走"
		[ -s SESSIONS/archive-MOVED.md ] && ok "c4 仓内 MOVED 指针在" || fail "c4 缺 SESSIONS/archive-MOVED.md"
		if timeout -k 10 120 python3 scripts/session-archive.py --check >/tmp/g30-arc.log 2>&1; then
			ok "c5 移出后 §41 判据仍绿（外置根已获支持）"
		else
			fail "c5 移出后 §41 判据红（外置根未支持；见裁决）"
		fi
	fi
	if [ -s "$D/reclaim3.tsv" ]; then
		local b
		b=$(awk -F'\t' 'NR>1{s+=$2}END{print s+0}' "$D/reclaim3.tsv")
		ok "c6 reclaim3.tsv 在（合计 $b B）"
		[ -s "$D/df-before.txt" ] && [ -s "$D/df-after.txt" ] && ok "c7 df 前后件在" || fail "c7 缺 df 前后件"
	else
		[ -s "$D/plan.txt" ] && grep -qi 'candidates=0' "$D/plan.txt" \
			&& skip "c6 artifacts 已无可压件（candidates=0）" || fail "c6 缺 reclaim3.tsv 且无 candidates=0 说明"
	fi
	[ -s "$rpt" ] && ok "c8 报告在（$rpt）" || fail "c8 缺报告 $rpt"
	if [ -n "$(git status --porcelain | grep '^ D ')" ]; then
		fail "c9 有 git 跟踪件被删"; git status --porcelain | grep '^ D ' | head -5
	else
		ok "c9 无跟踪件删除"
	fi
	if timeout -k 10 180 python3 scripts/reports-index.py --check >/tmp/g30-index.log 2>&1; then
		ok "c10 reports-index --check rc=0"
	else
		fail "c10 reports-index --check 非 0（/tmp/g30-index.log）"
	fi
	if timeout -k 10 180 python3 scripts/reports-orphan-check.py --check >/tmp/g30-orphan.log 2>&1; then
		ok "c11 reports-orphan-check --check rc=0"
	else
		fail "c11 orphan 非 0（/tmp/g30-orphan.log）"
	fi
	if command -v docs-health >/dev/null 2>&1 || [ -x "$HOME/.pi/agent/bin/docs-health" ]; then
		local dh; dh=$(command -v docs-health 2>/dev/null || echo "$HOME/.pi/agent/bin/docs-health")
		if timeout -k 10 300 "$dh" --brief >/tmp/g30-dh.log 2>&1 && ! grep -qE '[1-9][0-9]* FAIL' /tmp/g30-dh.log; then
			ok "c12 docs-health 0 FAIL"
		else
			fail "c12 docs-health 有 FAIL（/tmp/g30-dh.log）"
		fi
	else
		skip "c12 docs-health 不可用"
	fi
}

case "${1:-}" in
	--list) echo "$LANES" ;;
	--lane)
		case "${2:-}" in
			a) lane_a ;; b) lane_b ;; c) lane_c ;;
			*) echo "usage: $0 --lane <a|b|c>" >&2; exit 2 ;;
		esac ;;
	--all) lane_a; lane_b; lane_c ;;
	*) echo "usage: $0 --lane <a|b|c> | --all | --list" >&2; exit 2 ;;
esac
[ "$RC" -eq 0 ] && echo "== RESULT: PASS ($*) ==" || echo "== RESULT: FAIL ($*) =="
exit "$RC"
