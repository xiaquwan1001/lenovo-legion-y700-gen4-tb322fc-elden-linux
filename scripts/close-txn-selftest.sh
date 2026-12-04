#!/bin/bash
# close-txn-selftest.sh — scripts/close-txn.sh 的离线自检（绝不连设备、绝不碰真 git 远端）
#
# 方法（同 device-regression-selftest 的打桩法）：在 $TMPROOT/bin 里造 7 个桩
#   doctor / counts / gen-history / gen-scripts-index.py / reports-index.py / device-regression / git
# 全部由 STUB_* 环境变量作答，并把收到的 argv 记进 $STUB_LOG；然后用 CTX_* 接缝跑**真脚本本体**。
#
# 断言（阴性对照，门必须会红）：
#   ① 全绿 ⇒ rc=0 且六步表齐（无 --device 时 device 不出现）
#   ② doctor 红 ⇒ rc=1，且 doctor 行 FAIL、后续只读步骤仍跑
#   ③ gens 过期未 --fix ⇒ rc=1 且提示 --fix；给 --fix ⇒ 生成器被调用、复核转 ok ⇒ rc=0
#   ④ dirty 未 --commit ⇒ rc=3（ATTN，不是 FAIL）
#   ⑤ --commit 会把 add -u + commit 发出去，且 commit 消息原样传递
#   ⑥ ahead 未 --push ⇒ rc=3；--push ⇒ 每个远端各推一次，推后领先归零 ⇒ rc=0
#   ⑦ 远端是 https ⇒ 拒推 rc=1（全局规则 14）
#   ⑧ --device：设备红 ⇒ rc=1；设备不可达(rc=3) ⇒ SKIP 不判 FAIL
#   ⑨ --dry-run：桩一次都没被调用、不建日志目录、rc=0
#   ⑩ --json：stdout 只有一行合法 JSON，字段齐（rc/summary/steps）
#   ⑪ --only gens,doctor 只跑两步
#   ⑫ 未知参数 / --only 未知步骤 ⇒ rc=2
#
# 用法：bash scripts/close-txn-selftest.sh    退出码 0 = 自检全过 / 1 = 有 FAIL
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
MAIN=${CLOSE_TXN_MAIN:-$HERE/close-txn.sh}
[ -f "$MAIN" ] || { echo "close-txn-selftest: 缺 $MAIN" >&2; exit 2; }

TMPROOT=$(mktemp -d /tmp/close-txn-selftest.XXXXXX)
trap 'rm -rf "${TMPROOT:-}"' EXIT
BIN=$TMPROOT/bin
mkdir -p "$BIN"
STUB_LOG=$TMPROOT/stub-args.log
STUB_STATE=$TMPROOT/state
mkdir -p "$STUB_STATE"

# ---------------- 桩 ----------------
cat >"$BIN/doctor" <<'EOS'
#!/bin/bash
printf 'doctor %s\n' "$*" >>"${STUB_LOG:-/dev/null}"
f=${STUB_DOCTOR_FAIL:-0}
if [ "$f" = 0 ]; then
  printf '{"fail":0,"warn":3,"profile":"full","total":35.0,"secs":{},"sections":[]}\n'
  exit 0
fi
printf '{"fail":%s,"warn":0,"profile":"full","total":35.0,"secs":{},"sections":[{"name":"05-vk","msg":"vk 账不一致"}]}\n' "$f"
exit 1
EOS

cat >"$BIN/counts" <<'EOS'
#!/bin/bash
printf 'counts %s\n' "$*" >>"${STUB_LOG:-/dev/null}"
echo "G1 36/38  G2 10/13"
exit "${STUB_COUNTS_RC:-0}"
EOS

# 生成器桩：--check 看 marker，marker 存在 = 已新鲜；无参调用 = 「重生成」⇒ 写 marker
for g in gen-history; do
	GU=$(printf '%s' "$g" | tr 'a-z-' 'A-Z_')
	cat >"$BIN/$g" <<EOS
#!/bin/bash
printf '$g %s\n' "\$*" >>"\${STUB_LOG:-/dev/null}"
marker="\${STUB_STATE:-/tmp}/$g.fixed"
case "\$1" in
--check|--check-struct)
  if [ -e "\$marker" ] || [ "\${STUB_${GU}_STALE:-0}" = 0 ]; then echo "OK $g"; exit 0; fi
  echo "$g: 落后 2 条"; exit 1 ;;
*)
  : >"\$marker"; echo "regenerated $g"; exit 0 ;;
esac
EOS
	chmod +x "$BIN/$g"
done
for g in gen-scripts-index reports-index; do
	GU=$(printf '%s' "$g" | tr 'a-z-' 'A-Z_')
	cat >"$BIN/$g.py" <<EOS
#!/usr/bin/env python3
import os, sys
open(os.environ.get("STUB_LOG", "/dev/null"), "a").write("$g " + " ".join(sys.argv[1:]) + "\n")
marker = os.path.join(os.environ.get("STUB_STATE", "/tmp"), "$g.fixed")
stale_key = "STUB_${GU}_STALE"
stale = os.environ.get(stale_key, "0") == "1"
if len(sys.argv) > 1 and sys.argv[1].startswith("--check"):
    if os.path.exists(marker) or not stale:
        print("OK $g"); sys.exit(0)
    print("$g: 过期"); sys.exit(1)
open(marker, "w").close(); print("regenerated $g"); sys.exit(0)
EOS
	chmod +x "$BIN/$g.py"
done

cat >"$BIN/pending-queue.py" <<'EOS'
#!/usr/bin/env python3
import os, sys
open(os.environ.get("STUB_LOG", "/dev/null"), "a").write("pending " + " ".join(sys.argv[1:]) + "\n")
due = int(os.environ.get("STUB_PENDING_DUE", "0"))
ids = ",".join("P%d" % i for i in range(1, due + 1)) or "-"
print("pending: due=%d [%s] scheduled=2 conditions=1 open=%d closed=3 today=2026-12-04" % (due, ids, due + 3))
if os.environ.get("STUB_PENDING_FAIL") == "1":
    print("  [FAIL] 台账 schema 坏")
EOS
chmod +x "$BIN/pending-queue.py"

cat >"$BIN/device-regression" <<'EOS'
#!/bin/bash
printf 'device %s\n' "$*" >>"${STUB_LOG:-/dev/null}"
case "${STUB_DEVICE_RC:-0}" in
3) echo "device-regression: 设备不可达"; exit 3 ;;
esac
printf '{"device":"TB322FC/elden","rc":%s,"ok":true,"logdir":"/tmp/x","summary":{"pass":8,"fail":%s,"skip":2},"checks":[]}\n' \
  "${STUB_DEVICE_RC:-0}" "${STUB_DEVICE_FAIL:-0}"
exit "${STUB_DEVICE_RC:-0}"
EOS

# git 桩：状态都在 $STUB_STATE 里（dirty 行数、每远端领先、远端 URL），push 后领先归零
cat >"$BIN/git" <<'EOS'
#!/bin/bash
printf 'git %s\n' "$*" >>"${STUB_LOG:-/dev/null}"
S=${STUB_STATE:-/tmp}
get() { [ -f "$S/$1" ] && cat "$S/$1" || printf '%s' "$2"; }
case "$1 $2" in
"rev-parse --abbrev-ref") echo main ;;
"status --porcelain")
	n=$(get dirty 0); i=0
	while [ "$i" -lt "$n" ]; do echo " M file$i"; i=$((i + 1)); done ;;
"rev-list --count")
	case "$3" in
	main..*) r=${3#main..}; r=${r%%/*}; echo "$(get "behind_$r" 0)" ;;
	*) r=${3%%/*}; echo "$(get "ahead_$r" "$(get ahead 0)")" ;;
	esac ;;
"fetch --quiet") exit "${STUB_FETCH_RC:-0}" ;;
"remote get-url")
	r=$3; echo "$(get "url_$r" "git@github.com:xiaquwan1001/x.git")" ;;
"add -u"|"add -A") echo "$(get dirty 0)" >"$S/dirty" ;;
"commit -m") echo 0 >"$S/dirty" ;;
push*)
	r=$2; echo 0 >"$S/ahead_$r" ;;
*) : ;;
esac
exit 0
EOS
chmod +x "$BIN"/*

# ---------------- 断言助手 ----------------
PASS=0
TOTAL=0
ok() { PASS=$((PASS + 1)); TOTAL=$((TOTAL + 1)); printf '  ok   %s\n' "$1"; }
bad() { TOTAL=$((TOTAL + 1)); printf '  FAIL %s  %s\n' "$1" "${2:-}"; }
check_rc() { # check_rc <name> <want>
	if [ "$RC" = "$2" ]; then ok "$1 (rc=$2)"; else bad "$1" "want rc=$2 got rc=$RC | $(tail -3 "$OUT" | tr '\n' ' ')"; fi
}
check_has() { # check_has <case> <pattern>
	if grep -qF -- "$2" "$OUT"; then ok "$1 含「$2」"; else bad "$1 含「$2」" "缺该行"; fi
}
check_absent() {
	if grep -qF -- "$2" "$OUT"; then bad "$1 不含「$2」" "出现了该行"; else ok "$1 不含「$2」"; fi
}
check_nrows() { # check_nrows <case> <name> <want>
	got=$(grep -cE "^\[(PASS|FAIL|SKIP|ATTN)\] +$2 " "$OUT")
	if [ "$got" = "$3" ]; then ok "$1 $2 行数=$3"; else bad "$1 $2 行数" "want $3 got $got"; fi
}
check_count() { # check_count <name> <pattern> <want>
	got=$(grep -cF -- "$2" "${STUB_LOG:-/dev/null}")
	if [ "$got" = "$3" ]; then ok "$1（$2 ×$3）"; else bad "$1" "$2 次数 want $3 got $got"; fi
}

OUT=$TMPROOT/out.txt
RC=0
RESET_CTXOUT=$TMPROOT/ctxout

reset_env() {
	rm -f "$STUB_LOG"
	rm -rf "$STUB_STATE" "$RESET_CTXOUT"
	mkdir -p "$STUB_STATE"
	export STUB_LOG STUB_STATE
	unset STUB_DOCTOR_FAIL STUB_COUNTS_RC STUB_DEVICE_RC STUB_DEVICE_FAIL \
		STUB_GEN_HISTORY_STALE STUB_GEN_SCRIPTS_INDEX_STALE STUB_REPORTS_INDEX_STALE \
		STUB_PENDING_DUE STUB_PENDING_FAIL 2>/dev/null
	export CTX_DOCTOR=$BIN/doctor CTX_COUNTS=$BIN/counts
	export CTX_GEN_HISTORY=$BIN/gen-history CTX_GEN_SCRIPTS_INDEX=$BIN/gen-scripts-index.py
	export CTX_GEN_REPORTS_INDEX=$BIN/reports-index.py
	export CTX_PENDING=$BIN/pending-queue.py CTX_DEVICE=$BIN/device-regression CTX_GIT=$BIN/git
	export CTX_OUT=$RESET_CTXOUT CTX_REMOTES="github origin"
}

run_case() {
	RC=0
	bash "$MAIN" "$@" >"$OUT" 2>&1 || RC=$?
}

# ---------------- ① 全绿 ----------------
reset_env
run_case
check_rc "全绿" 0
check_has "全绿" "[PASS] preflight"
check_has "全绿" "[PASS] gens"
check_has "全绿" "[PASS] doctor"
check_has "全绿" "[PASS] pending   due=0"
check_has "全绿" "== 6 PASS / 0 FAIL / 1 SKIP"
check_has "全绿" "[SKIP] device"
if [ -d "$RESET_CTXOUT" ] && ls "$RESET_CTXOUT"/*/doctor.log >/dev/null 2>&1; then
	ok "每步日志落盘"
else bad "每步日志落盘" "缺 doctor.log"; fi

# ---------------- ② doctor 红 ⇒ rc=1，只读步骤仍跑 ----------------
reset_env
export STUB_DOCTOR_FAIL=2
run_case
check_rc "doctor-红" 1
check_has "doctor-红" "[FAIL] doctor"
check_has "doctor-红" "[PASS] pending"
check_has "doctor-红" "[PASS] git"
check_rc_note=$(grep -c "== 5 PASS / 1 FAIL / 1 SKIP" "$OUT" || true)
if [ "$check_rc_note" = 1 ]; then ok "doctor-红 汇总 5P/1F/1S"; else bad "doctor-红 汇总" "不是 5P/1F/1S"; fi

# ---------------- ③ gens 过期 / --fix ----------------
reset_env
export STUB_GEN_HISTORY_STALE=1
run_case
check_rc "gens-过期" 1
check_has "gens-过期" "gen-history=STALE"
check_has "gens-过期" "--fix"
check_count "gens-过期 未重生成" "gen-history " 1
reset_env
export STUB_GEN_HISTORY_STALE=1
run_case --fix
check_rc "gens-fix" 0
check_has "gens-fix" "gen-history=fixed"
check_count "gens-fix check→写→复核 三次" "gen-history " 3

# ---------------- ④⑤ dirty：ATTN vs --commit ----------------
reset_env
echo 2 >"$STUB_STATE/dirty"
run_case
check_rc "dirty-未提交" 3
check_has "dirty-未提交" "[ATTN] git"
check_count "dirty-未提交 不 commit" "git commit" 0
reset_env
echo 2 >"$STUB_STATE/dirty"
run_case --commit -m "chore: 自检提交"
check_rc "dirty-commit" 0
check_count "dirty-commit add -u" "git add -u" 1
check_count "dirty-commit 消息" "git commit -m chore: 自检提交" 1

# ---------------- ⑤b --commit 隐含 --fix，且前序 FAIL 阻断 git 写动作 ----------------
reset_env
export STUB_GEN_HISTORY_STALE=1
echo 2 >"$STUB_STATE/dirty"
run_case --commit -m "chore: 自动补派生件"
check_rc "commit-隐含fix" 0
check_count "commit-隐含fix 重生成" "gen-history " 3
reset_env
export STUB_DOCTOR_FAIL=1
echo 2 >"$STUB_STATE/dirty"
run_case --commit --push
check_rc "前序FAIL-阻断写" 1
check_count "前序FAIL 不 commit" "git commit" 0
check_count "前序FAIL 不 push" "git push" 0
check_has "前序FAIL-阻断写" "跳过提交/推送"

# ---------------- ⑥ ahead：ATTN vs --push ----------------
reset_env
echo 3 >"$STUB_STATE/ahead"
run_case
check_rc "ahead-未推" 3
check_has "ahead-未推" "github/main+3"
reset_env
echo 3 >"$STUB_STATE/ahead"
run_case --push
check_rc "ahead-push" 0
check_count "ahead-push github" "git push github main" 1
check_count "ahead-push origin" "git push origin main" 1
check_has "ahead-push" "(push→+0)"

# ---------------- ⑦ https 远端 ⇒ 拒推 ----------------
reset_env
echo 3 >"$STUB_STATE/ahead"
echo "https://example.com/x.git" >"$STUB_STATE/url_github"
run_case --push
check_rc "https-拒推" 1
check_has "https-拒推" "拒绝推送 github"
check_count "https-拒推 不 push" "git push" 0

# ---------------- ⑥b --fetch：真取远端后再判，落后也算 ATTN ----------------
reset_env
echo 2 >"$STUB_STATE/ahead"
run_case --fetch
check_rc "fetch-领先" 3
check_count "fetch 每远端各取一次（不重复取）" "git fetch --quiet" 2
check_has "fetch-领先" "github/main+2/-0"
reset_env
echo 2 >"$STUB_STATE/behind_github"
run_case --fetch
check_rc "fetch-落后" 3
check_has "fetch-落后" "落后远端"
reset_env
echo 2 >"$STUB_STATE/behind_github"
STUB_FETCH_RC=1 run_case --fetch
check_rc "fetch-失败" 3
check_has "fetch-失败" "fetch-github=FAIL"

# ---------------- ⑦b pending 台账 ----------------
reset_env
STUB_PENDING_DUE=2 run_case
check_rc "pending-到期" 3
check_has "pending-到期" "[ATTN] pending"
check_has "pending-到期" "due=2"
reset_env
STUB_PENDING_FAIL=1 run_case
check_rc "pending-坏账" 1
check_has "pending-坏账" "[FAIL] pending"

# ---------------- ⑧ --device ----------------
reset_env
run_case --device
check_rc "device-绿" 0
check_has "device-绿" "fail=0"
reset_env
STUB_DEVICE_FAIL=2 STUB_DEVICE_RC=1 run_case --device
check_rc "device-红" 1
check_has "device-红" "[FAIL] device"
reset_env
STUB_DEVICE_RC=3 run_case --device
check_rc "device-不可达" 0
check_has "device-不可达" "设备不可达"

# ---------------- ⑨ --dry-run ----------------
reset_env
rm -rf "$RESET_CTXOUT"
run_case --dry-run --device --push
check_rc "dry-run" 0
check_has "dry-run" "dry-run："
check_has "dry-run device 计划" "device     bash"
if [ -s "$STUB_LOG" ]; then bad "dry-run 不执行" "桩被调用：$(tr '\n' ' ' <"$STUB_LOG")"; else ok "dry-run 一步都没执行"; fi
if [ -e "$RESET_CTXOUT" ]; then bad "dry-run 不建日志目录" "创建了 $RESET_CTXOUT"; else ok "dry-run 不建日志目录"; fi

# ---------------- ⑩ --json ----------------
reset_env
run_case --json
check_rc "json-全绿" 0
nlines=$(wc -l <"$OUT")
if [ "$nlines" = 1 ]; then ok "json 单行输出"; else bad "json 单行输出" "行数=$nlines"; fi
if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["rc"]==0; assert d["summary"]["fail"]==0; assert len(d["steps"])==7; assert {s["name"] for s in d["steps"]}=={"preflight","gens","counts","pending","doctor","device","git"}' "$OUT" 2>/dev/null; then
	ok "json 结构（rc/summary/steps 齐）"
else bad "json 结构" "字段不符"; fi
reset_env
export STUB_DOCTOR_FAIL=1
run_case --json
check_rc "json-红" 1
if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["rc"]==1 and d["summary"]["fail"]==1' "$OUT" 2>/dev/null; then
	ok "json 红态 rc/fail 一致"
else bad "json 红态" "rc/fail 不符"; fi

# ---------------- ⑪ --only ----------------
reset_env
run_case --only gens,doctor
check_rc "only" 0
check_has "only" "[PASS] gens"
check_has "only" "[PASS] doctor"
check_absent "only" "[PASS] preflight"
check_absent "only" "[PASS] git"

# ---------------- ⑫ 用法错 ----------------
reset_env
run_case --nope
check_rc "未知参数" 2
run_case --only nosuchstep
check_rc "only-未知步骤" 2

echo "== close-txn selftest $PASS/$TOTAL PASS =="
[ "$PASS" = "$TOTAL" ]
