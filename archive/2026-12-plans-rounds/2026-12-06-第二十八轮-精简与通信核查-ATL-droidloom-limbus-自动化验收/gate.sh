#!/usr/bin/env bash
# 2026-12-06 第二十八轮 gate（lane a–g）
# 用法：bash gate.sh --lane <a|b|c|d|e|f|g> | --all | --list
# 退出码：0 = PASS；1 = FAIL；2 = 用法错
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." 2>/dev/null && pwd)
cd "$REPO" || exit 2

RC=0
fail() { echo "  FAIL: $*"; RC=1; }
ok()   { echo "  ok:   $*"; }
skip() { echo "  SKIP: $*"; }

LANES="a b c d e f g"
DRAFTS=$(ls -1 out/mail-20261209/ping-*.txt 2>/dev/null)

# ---------------------------------------------------------------- lane a
lane_a() {
	echo "== lane a: 仓库精简（实测回收 ≥ 400 MB）=="
	local rpt=reports/repo-slim-r28-20261206.md rec=out/repo-slim-r28-20261206/reclaim.tsv
	[ -s "$rpt" ] && ok "a1 报告落盘（$rpt）" || fail "a1 缺报告 $rpt"
	if [ -s "$rec" ]; then
		local sum mb
		sum=$(awk -F'\t' 'NF>=3 && $2 ~ /^[0-9]+$/ {s+=$2} END{printf "%d", s+0}' "$rec")
		mb=$((sum / 1048576))
		if [ "$mb" -ge 400 ]; then
			ok "a2 reclaim.tsv 合计回收 ${mb} MB（≥400）"
		else
			fail "a2 reclaim.tsv 合计仅 ${mb} MB（<400）"
		fi
		local bad
		bad=$(awk -F'\t' 'NF<4 || $2 !~ /^[0-9]+$/ {n++} END{print n+0}' "$rec")
		[ "$bad" = 0 ] && ok "a3 reclaim.tsv 每行四列且 bytes 为数字" || fail "a3 reclaim.tsv 有 $bad 行列数/字节不合规"
	else
		fail "a3 缺 $rec"
	fi
	if grep -qE 'df .*(before|前)|已用.*剩' "$rpt"; then ok "a4 报告含前后磁盘读数"; else fail "a4 报告缺前后 df 读数"; fi
	if timeout -k 10 180 python3 scripts/reports-index.py --check >/tmp/g28a-index.log 2>&1; then
		ok "a5 reports-index --check rc=0"
	else
		fail "a5 reports-index --check 非 0（/tmp/g28a-index.log）"
	fi
	if timeout -k 10 180 python3 scripts/reports-orphan-check.py --check >/tmp/g28a-orphan.log 2>&1; then
		ok "a6 reports-orphan-check --check rc=0"
	else
		fail "a6 reports-orphan-check --check 非 0"
	fi
	if timeout -k 10 240 ~/.pi/agent/bin/docs-health --brief 2>/tmp/g28a-dh.log | grep -q '0 FAIL'; then
		ok "a7 docs-health --brief = 0 FAIL"
	else
		fail "a7 docs-health 非 0 FAIL（$(tail -1 /tmp/g28a-dh.log 2>/dev/null)）"
	fi
}

# ---------------------------------------------------------------- lane b
lane_b() {
	echo "== lane b: 邮件频率 + 收件人防重核查（零外发）=="
	local rpt=reports/mail-rate-rcpt-audit-20261206.md base=out/mail-audit-20261206/rate
	[ -s "$rpt" ] && ok "b1 报告落盘（$rpt）" || fail "b1 缺报告 $rpt"
	if timeout -k 10 180 python3 scripts/send-rate.py --self-test >/tmp/g28b-rate.log 2>&1; then
		ok "b2 send-rate --self-test rc=0"
	else
		fail "b2 send-rate --self-test 非 0（/tmp/g28b-rate.log）"
	fi
	if [ -s "$base/stats.tsv" ] && [ "$(wc -l <"$base/stats.tsv")" -ge 10 ]; then
		ok "b3 stats.tsv 在且 ≥10 行"
	else
		fail "b3 缺 $base/stats.tsv（或 <10 行）"
	fi
	if [ -s "$base/reconcile.tsv" ] && grep -q '漏记\|unrecorded\|reconcile' "$base/reconcile.tsv"; then
		ok "b4 reconcile.tsv 在且含对账口径"
	else
		fail "b4 缺 $base/reconcile.tsv 或未写对账口径"
	fi
	if [ -x scripts/mail-rcpt-dedup.py ] && timeout -k 10 120 scripts/mail-rcpt-dedup.py --self-test >/tmp/g28b-dd.log 2>&1; then
		ok "b5 mail-rcpt-dedup.py --self-test rc=0"
	else
		fail "b5 mail-rcpt-dedup.py 缺失或 --self-test 非 0"
	fi
	if [ -n "$DRAFTS" ]; then
		# shellcheck disable=SC2086
		if timeout -k 10 120 python3 scripts/mail-draft-check.py --quiet $DRAFTS >/tmp/g28b-draft.log 2>&1; then
			ok "b6 4 封 ping 草稿 mail-draft-check rc=0"
		else
			fail "b6 草稿静态核对非 0（/tmp/g28b-draft.log）"
		fi
		if timeout -k 10 120 scripts/mail-rcpt-dedup.py --check $DRAFTS >/tmp/g28b-dd2.log 2>&1; then
			ok "b7 草稿 To/Cc 防重 rc=0"
		else
			fail "b7 草稿 To/Cc 有重复/交集（/tmp/g28b-dd2.log）"
		fi
	else
		skip "b6/b7 无 out/mail-20261209/ping-*.txt（草稿被移动则跳过）"
	fi
	if grep -q '零外发\|未发送\|0 封发出' "$rpt"; then ok "b8 报告声明零外发"; else fail "b8 报告未声明零外发"; fi
}

# ---------------------------------------------------------------- lane c
lane_c() {
	echo "== lane c: 邮件投递目标复核（零外发）=="
	local rpt=reports/mail-target-review-20261206.md tsv=out/mail-audit-20261206/targets/targets.tsv
	[ -s "$rpt" ] && ok "c1 报告落盘（$rpt）" || fail "c1 缺报告 $rpt"
	if [ -s "$tsv" ]; then
		local rows series
		rows=$(awk -F'\t' 'NF>=4' "$tsv" | wc -l | tr -d ' ')
		series=$(awk -F'\t' 'NF>=4{print $1}' "$tsv" | sort -u | wc -l | tr -d ' ')
		[ "$rows" -ge 12 ] && ok "c2 targets.tsv $rows 行（≥12）" || fail "c2 targets.tsv 仅 $rows 行（<12）"
		[ "$series" -ge 4 ] && ok "c3 targets.tsv 覆盖 $series 个系列（≥4）" || fail "c3 仅覆盖 $series 个系列（<4）"
		local bad
		bad=$(awk -F'\t' 'NF>=4 && ($2=="" || $4=="") {n++} END{print n+0}' "$tsv")
		[ "$bad" = 0 ] && ok "c4 每行都有地址和 source" || fail "c4 有 $bad 行缺地址/source"
	else
		fail "c4 缺 $tsv"
	fi
	local n
	n=$(grep -c 'MAINTAINERS' "$rpt" 2>/dev/null || true)
	[ "${n:-0}" -ge 5 ] && ok "c5 报告含 MAINTAINERS 证据 $n 处" || fail "c5 报告 MAINTAINERS 证据不足（$n<5）"
	grep -q 'linux-arm-msm@vger.kernel.org' "$rpt" && ok "c6 报告点名 linux-arm-msm 列表" || fail "c6 报告缺 linux-arm-msm 列表面"
	grep -q 'linux-kernel@vger.kernel.org' "$rpt" && ok "c7 报告点名 linux-kernel 列表" || fail "c7 报告缺 linux-kernel 列表面"
	if [ -n "$DRAFTS" ]; then
		if python3 - $DRAFTS >/tmp/g28c-dedup.log 2>&1 <<'PY'
import email,sys,re
bad=0
for p in sys.argv[1:]:
    m=email.message_from_file(open(p,encoding='utf-8',errors='replace'))
    def addrs(h):
        out=[]
        if not h: return out
        for n,a in email.utils.getaddresses([str(h)]):
            if a: out.append(a.strip().lower())
        return out
    to=addrs(m.get('To')); cc=addrs(m.get('Cc'))
    dup=[a for a in set(to) if to.count(a)>1]+[a for a in set(cc) if cc.count(a)>1]
    inter=sorted(set(to)&set(cc))
    if dup or inter:
        print("BAD",p,"dup=",dup,"to_cc=",inter); bad=1
    else:
        print("OK",p,"to=",len(to),"cc=",len(cc))
sys.exit(1 if bad else 0)
PY
		then ok "c8 草稿 To/Cc 无重复无交集（RFC 解析）"; else fail "c8 草稿 To/Cc 有重复或交集（/tmp/g28c-dedup.log）"; fi
	else
		skip "c8 无 ping 草稿"
	fi
	if grep -q '错配.*0\|错配 = 0\|缺收件人.*0' "$rpt"; then ok "c9 报告给出三类错配计数（0）"; else fail "c9 报告未给「错配/缺收件人/多发列表」计数"; fi
}

# ---------------------------------------------------------------- lane d
lane_d() {
	echo "== lane d: ATL GLES/SurfaceView 真墙 =="
	local rpt=reports/atl-gles-r28-20261206.md sum=out/atl-r28-20261206/summary.tsv
	[ -s "$rpt" ] && ok "d1 报告落盘（$rpt）" || fail "d1 缺报告 $rpt"
	if [ -s "$sum" ]; then
		local rows
		rows=$(awk -F'\t' 'NF>=3' "$sum" | wc -l | tr -d ' ')
		[ "$rows" -ge 6 ] && ok "d2 summary.tsv $rows 行（≥6）" || fail "d2 summary.tsv 仅 $rows 行（<6）"
		awk -F'\t' '$1=="demo_app" && $3=="ran_ok"{f=1} END{exit !f}' "$sum" && ok "d3 demo_app 无回归（ran_ok）" || fail "d3 demo_app 回归（非 ran_ok）"
		awk -F'\t' '$1=="sample_sdl2_app" && $3=="ran_ok"{f=1} END{exit !f}' "$sum" && ok "d4 sample_sdl2_app 无回归（ran_ok）" || fail "d4 sample_sdl2_app 回归（非 ran_ok）"
		if awk -F'\t' '$1=="gles3jni" && $3=="ran_ok"{f=1} END{exit !f}' "$sum"; then
			ok "d5 gles3jni 已 ran_ok（墙跨过）"
		else
			if grep -q 'ROOTCAUSE:' "$rpt" && [ -s out/atl-r28-20261206/gles-diag.txt ]; then
				ok "d5 gles3jni 未跨过但有 ROOTCAUSE + 原始诊断"
			else
				fail "d5 gles3jni 未 ran_ok 且缺 ROOTCAUSE/gles-diag.txt"
			fi
		fi
	else
		fail "d5 缺 $sum"
	fi
	if timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test >/tmp/g28d.log 2>&1; then
		ok "d6 atl-sandbox --self-test rc=0"
	else
		fail "d6 atl-sandbox --self-test 非 0（/tmp/g28d.log）"
	fi
	if grep -qE 'vscreen|禁 .*:0|REFUSE' "$rpt"; then ok "d7 报告记录 vscreen/:0 隔离"; else fail "d7 报告缺 :0 隔离记录"; fi
}

# ---------------------------------------------------------------- lane e
lane_e() {
	echo "== lane e: limbus 反作弊单变量矩阵 =="
	local rpt=reports/limbus-singlekey-r28-20261206.md out=out/limbus-r28-20261206
	[ -s "$rpt" ] && ok "e1 报告落盘（$rpt）" || fail "e1 缺报告 $rpt"
	if [ -s "$out/matrix.tsv" ] && [ "$(wc -l <"$out/matrix.tsv")" -ge 5 ]; then
		ok "e2 matrix.tsv ≥5 行"
	else
		fail "e2 缺 $out/matrix.tsv（或 <5 行）"
	fi
	local ev
	ev=$(find "$out" -type f ! -name matrix.tsv 2>/dev/null | wc -l | tr -d ' ')
	[ "$ev" -ge 3 ] && ok "e3 原始证据 $ev 件（≥3）" || fail "e3 原始证据仅 $ev 件（<3）"
	grep -q 'TRACE_CLEANED' "$rpt" && ok "e4 报告记录 tracefs 清理" || fail "e4 报告缺 TRACE_CLEANED"
	if grep -q 'Root_Detection' "$rpt" && grep -q '20059' "$rpt"; then
		ok "e5 报告含 .hkr 三判据读数"
	else
		fail "e5 报告缺 Root_Detection/20059 读数"
	fi
	grep -q '回滚' "$rpt" && ok "e6 报告记录回滚与逐字节核对" || fail "e6 报告缺回滚记录"
}

# ---------------------------------------------------------------- lane f
lane_f() {
	echo "== lane f: droidloom 代次排障 =="
	local rpt=reports/droidloom-generation-r28-20261206.md tsv=out/droidloom-r28-20261206/generations.tsv
	[ -s "$rpt" ] && ok "f1 报告落盘（$rpt）" || fail "f1 缺报告 $rpt"
	if [ -s "$tsv" ]; then
		local rows
		rows=$(awk -F'\t' 'NF>=4' "$tsv" | wc -l | tr -d ' ')
		[ "$rows" -ge 3 ] && ok "f2 generations.tsv $rows 行（≥3）" || fail "f2 generations.tsv 仅 $rows 行（<3）"
	else
		fail "f2 缺 $tsv"
	fi
	if grep -q 'Android is ready' "$rpt" && grep -q 'adb' "$rpt"; then
		ok "f3 报告含就绪 + adb 读数"
	elif grep -q 'ROOTCAUSE:' "$rpt"; then
		ok "f3 未就绪但有 ROOTCAUSE 判据"
	else
		fail "f3 报告既无 ready+adb 读数也无 ROOTCAUSE"
	fi
	grep -q '回滚' "$rpt" && ok "f4 报告记录回滚 55" || fail "f4 报告缺回滚记录"
	grep -qE 'droidloomctl status|--failed' "$rpt" && ok "f5 报告含设备健康回读" || fail "f5 报告缺设备健康回读"
}

# ---------------------------------------------------------------- lane g
lane_g() {
	echo "== lane g: 自动化验收（触屏/音频/输入法）=="
	local s=scripts/acceptance-automation.sh rpt=reports/acceptance-automation-r28-20261206.md run=out/acceptance-r28-20261206/run.tsv
	[ -x "$s" ] && ok "g1 acceptance-automation.sh 在且可执行" || fail "g1 缺 $s（或不可执行）"
	if [ -x "$s" ] && timeout -k 10 180 bash "$s" --self-test >/tmp/g28g.log 2>&1; then
		ok "g2 --self-test rc=0"
	else
		fail "g2 --self-test 非 0（/tmp/g28g.log）"
	fi
	if [ -s "$run" ]; then
		local rows bad
		rows=$(awk -F'\t' 'NF>=3' "$run" | wc -l | tr -d ' ')
		bad=$(awk -F'\t' 'NF>=3 && $2!="PASS" && $2!="SKIP" {n++} END{print n+0}' "$run")
		[ "$rows" -ge 3 ] && [ "$bad" = 0 ] && ok "g3 run.tsv $rows 行且无 FAIL" || fail "g3 run.tsv 行数 $rows / 非 PASS 行 $bad"
		for k in touch audio ime; do
			awk -F'\t' -v k="$k" '$1==k{print $2}' "$run" | grep -q 'PASS\|SKIP' || fail "g3 缺 $k 行"
		done
	else
		fail "g3 缺 $run"
	fi
	[ -s "$rpt" ] && ok "g4 报告落盘（$rpt）" || fail "g4 缺报告 $rpt"
	grep -q '复原' "$rpt" && ok "g5 报告含设备复原读数" || fail "g5 报告缺复原读数"
	grep -qE 'NEG|阴性' "$rpt" && ok "g6 报告含阴性对照" || fail "g6 报告缺阴性对照"
}

# ---------------------------------------------------------------- 派发
SEL=()
case "${1:---all}" in
  --lane)
    [ $# -ge 2 ] || { echo "usage: bash $0 --lane <lane>"; exit 2; }
    case " $LANES " in *" $2 "*) SEL=("$2") ;; *) echo "usage: $0 --lane <lane>（可选：$LANES）"; exit 2 ;; esac ;;
  --all|"") SEL=($LANES) ;;
  --list) for l in $LANES; do echo "$l"; done; exit 0 ;;
  -h|--help) echo "usage: $0 [--lane <x>|--all|--list]（可选：$LANES）"; exit 0 ;;
  *) echo "usage: $0 [--lane <x>|--all|--list]"; exit 2 ;;
esac
for l in "${SEL[@]}"; do
  lane_$l
done
echo "== gate rc=$RC =="
exit "$RC"
