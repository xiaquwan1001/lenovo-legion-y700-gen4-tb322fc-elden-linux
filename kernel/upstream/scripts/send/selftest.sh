#!/usr/bin/env bash
# scripts/send/selftest.sh — scripts/send/gate.sh 的离线自测（本地 SMTP sink，零外发、零真台账）。
#
# 8 条阴性控制 + 1 条正例（契约 = .pi/plans/2026-12-12-send-gate-unify/PLAN.md §1/§3），
# 外加 2026-12-12 事故后的三条硬化控制：
#   9  不带 --yes 的 send            ⇒ 只 dry-run（sink 0 封、无 sent 日志、rc=0）
#   10 SEND_GATE_TEST=1 但无 --smtp-server ⇒ 真发请求直接 exit 2（不拿全局 sendemail.* 发信）
#   11 正例发送日志必须显示 `Server: 127.0.0.1`（全局 sendemail.* 被 --smtp-server 覆盖）
#   1  缺 receipt                       ⇒ send exit 1
#   2  旧 receipt（30 h > 24 h）        ⇒ send exit 1
#   3  未批准                            ⇒ send exit 1
#   4  批准后改 CC（SEND.conf）          ⇒ send exit 1（指纹含 SEND.conf ⇒ stale）
#   5  批准后改一封 patch                ⇒ send exit 1（指纹变 ⇒ stale）
#   6  频率红（临时台账有当天投递）      ⇒ send exit 1
#   7  Subject 编号坏（01/09 vs 2 枚）   ⇒ send exit 1
#   8  Subject 版本与 PATCH_VERSION 不符 ⇒ send exit 1（另加：非 ASCII ⇒ send exit 1）
#   正例：check 的 receipt 判据绿 → request → approve → send（本地 sink）N 封每封 `Result: 250`
#         → record 写**临时**台账；再验 `--dry-run` 不写台账。
# 断言全程 versions/send-log.tsv 与 versions/send-approvals.tsv 的 sha256 未变。
#
# 用法: bash scripts/send/selftest.sh        （rc=0 全绿；1 有例失败；2 环境错）
set -uo pipefail
SELF_DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
GATE="$SELF_DIR/gate.sh"
REPO=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "not in a git repo" >&2; exit 2; }
[ -f "$GATE" ] || { echo "missing $GATE" >&2; exit 2; }
[ -f "$SELF_DIR/smtp-sink.py" ] || { echo "missing $SELF_DIR/smtp-sink.py" >&2; exit 2; }

TMP=$(mktemp -d /tmp/send-gate-selftest.XXXXXX) || exit 2
SINK_PID=""
cleanup() {
  [ -n "$SINK_PID" ] && kill "$SINK_PID" 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

PASS=0 FAIL=0
note() { # $1 = ok|bad, $2 = 描述
  if [ "$1" = ok ]; then PASS=$((PASS + 1)); echo "selftest ok: $2"
  else FAIL=$((FAIL + 1)); echo "selftest FAIL: $2"; fi
}

# ---- 真台账基线（自测结束时必须逐位不变）----
real_sums() {
  sha256sum "$REPO/kernel/upstream/versions/send-log.tsv" "$REPO/kernel/upstream/versions/send-approvals.tsv" 2>/dev/null \
    | awk '{print $1}' | paste -sd, -
}
SUMS_BEFORE=$(real_sums)

# ---- 沙盒：临时 git 仓 + 系列（SEND.conf + series/0*.patch）----
new_fixture() { # stdout = 沙盒根
  local d; d=$(mktemp -d "$TMP/case.XXXXXX") || return 1
  git init -q "$d"
  mkdir -p "$d/patches/upstream/demo-series/series" "$d/device/reports/artifacts/send-gate" "$d/versions"
  cat > "$d/patches/upstream/demo-series/SEND.conf" <<'CONF'
# selftest 夹具：系列规格（gate 直接 source）
SERIES_NAME=demofam
TO="maint@example.org"
CC="demo-list@example.org,reviewer@example.org"
PATCH_GLOB="series/0*.patch"
CONF
  cat > "$d/patches/upstream/demo-series/series/0000-cover-letter.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
From: Demo Author <demo@example.org>
Date: Mon, 1 Dec 2025 00:00:00 +0000
Subject: [PATCH v2 00/02] demo: cover letter

Cover letter body.

---
PATCH
  cat > "$d/patches/upstream/demo-series/series/0001-demo-first.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
From: Demo Author <demo@example.org>
Date: Mon, 1 Dec 2025 00:00:00 +0000
Subject: [PATCH v2 01/02] demo: first change

First change body.

---
diff --git a/demo/file.c b/demo/file.c
--- a/demo/file.c
+++ b/demo/file.c
@@ -1 +1,2 @@
 x
+y
PATCH
  cat > "$d/patches/upstream/demo-series/series/0002-demo-second.patch" <<'PATCH'
From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
From: Demo Author <demo@example.org>
Date: Mon, 1 Dec 2025 00:00:00 +0000
Subject: [PATCH v2 02/02] demo: second change

Second change body.

---
diff --git a/demo/file.c b/demo/file.c
--- a/demo/file.c
+++ b/demo/file.c
@@ -1,2 +1,3 @@
 x
 y
+z
PATCH
  printf '%s\n' "$d"
}

utc_stamp() { date -u "$@" +%Y%m%dT%H%M%SZ; }

# 伪造 gate receipt（真实 check 要跑 preflight + 内核树 ⇒ 自测不跑；这里只造 receipt 判据那一面）。
# $1 = 沙盒根, $2 = UTC 戳, $3 = OK|FAIL, $4 = series_name（默认 demofam）
mk_receipt() {
  local d=$1 ts=$2 verdict=$3 sn=${4:-demofam}
  local f="$d/device/reports/artifacts/send-gate/demo-series-$ts.txt"
  {
    printf '# send-gate receipt（selftest 夹具）\n'
    printf 'series: demo-series\nseries_name: %s\ndate_utc: %s\n' "$sn" "$ts"
    if [ "$verdict" = OK ]; then
      printf 'VERDICT: OK\nPREFLIGHT_OK %s %s %s\n' "$sn" "$f" "$ts"
    else
      printf 'VERDICT: FAIL\nPREFLIGHT_FAIL %s %s %s\n' "$sn" "$f" "$ts"
    fi
  } > "$f"
  printf '%s\n' "$f"
}

# 各沙盒的同名同版系列不能共用批准，避免重复 request 复用上一例的 approved。
# 在沙盒里跑 gate（台账一律指向临时文件，绝不碰 versions/*.tsv；SEND_GATE_TEST=1 强制本地 sink）
run_gate() { # $1 = 沙盒根, 其余 = gate 参数
  local d=$1; shift
  ( cd "$d" && SEND_GATE_TEST=1 SEND_LOG_LEDGER="$TMP/rate-ledger.tsv" SEND_APPROVAL_LEDGER="$d/versions/approvals.tsv" \
      SEND_GATE_SENDEMAIL_EXTRA="$SEND_EMAIL_EXTRA" bash "$GATE" "$@" )
}

run_gate_noextra() { # 同上，但**不给** --smtp-server（验“无本地 sink 就不得真发”）
  local d=$1; shift
  ( cd "$d" && SEND_GATE_TEST=1 SEND_LOG_LEDGER="$TMP/rate-ledger.tsv" SEND_APPROVAL_LEDGER="$d/versions/approvals.tsv" \
      bash "$GATE" "$@" )
}

approve_chain() { # $1 = 沙盒根：request → approve
  local d=$1
  run_gate "$d" request --series patches/upstream/demo-series >/dev/null 2>&1 || return 1
  run_gate "$d" approve --series patches/upstream/demo-series --by tester >/dev/null 2>&1 || return 1
}

# ---- 本地 SMTP sink（只监听 127.0.0.1；端口由内核分配）----
python3 "$SELF_DIR/smtp-sink.py" "$TMP/sink-port" "$TMP/mails" >"$TMP/sink.log" 2>&1 &
SINK_PID=$!
for _ in $(seq 1 100); do
  [ -s "$TMP/sink-port" ] && break
  sleep 0.1
done
[ -s "$TMP/sink-port" ] || { echo "selftest FAIL: 本地 SMTP sink 没起来（$TMP/sink.log）" >&2; exit 2; }
SINK_PORT=$(head -1 "$TMP/sink-port")
# 契约要求「每封 Result: 250 断言」⇒ 必须走 Net::SMTP；sendmail 程序模式只打 `Result: OK`。
SEND_EMAIL_EXTRA="--smtp-server=127.0.0.1 --smtp-server-port=$SINK_PORT --no-smtp-auth --smtp-encryption=plain"
echo "selftest: 本地 SMTP sink = 127.0.0.1:$SINK_PORT（零外发）"
GLOBAL_SMTP=$(git config --get sendemail.smtpserver 2>/dev/null || true)
echo "selftest: 全局 sendemail.smtpserver = ${GLOBAL_SMTP:-（未配）}；真发路径必须被 --smtp-server 覆盖"

# ---- 1 缺 receipt ----
T=$(new_fixture)
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '缺新鲜 preflight receipt'; then
  note ok "1/8 缺 receipt ⇒ send exit 1"
else note bad "1/8 期望 exit 1 + 缺新鲜 receipt，得 rc=$rc"; fi
rm -rf "$T"

# ---- 2 旧 receipt（30 h）----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp -d '-30 hours')" OK >/dev/null
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '缺新鲜 preflight receipt'; then
  note ok "2/8 旧 receipt（30 h）⇒ send exit 1"
else note bad "2/8 期望 exit 1（旧 receipt 不算新鲜），得 rc=$rc"; fi
rm -rf "$T"

# ---- 3 未批准 ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '未获批准'; then
  note ok "3/8 未 request/approve ⇒ send exit 1"
else note bad "3/8 期望 exit 1 + 未获批准，得 rc=$rc"; fi
rm -rf "$T"

# ---- 3b receipt 的**头注释**里出现判据串（`VERDICT: FAIL`）不得把绿件误伤成红件 ----
# 2026-12-12 实测：gate receipt 自己的头注释写着「全文无 VERDICT: FAIL」⇒ 旧代码 grep 全文，
# 每份绿 receipt 都被当成红件 ⇒ send 永远卡在 ①（4 个系列全同）。判据只认**非注释行**。
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
_r=$(ls "$T"/device/reports/artifacts/send-gate/demo-series-*.txt | head -1)
sed -i '1a # 判据 = 末尾 PREFLIGHT_OK + 全文无 VERDICT: FAIL + date_utc < 24 h' "$_r"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'receipt 绿且新鲜' && printf '%s' "$out" | grep -q '未获批准'; then
  note ok "3b/8 receipt 头注释里的『VERDICT: FAIL』字样 ⇒ 仍判绿（只认非注释行）"
else note bad "3b/8 注释误伤绿件：期望过 ① 停在 ②，得 rc=$rc"; fi
rm -rf "$T"

# ---- 3c 非注释的 VERDICT: FAIL ⇒ 红件（判据未放宽）----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" FAIL >/dev/null
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '缺新鲜 preflight receipt'; then
  note ok "3c/8 receipt 有非注释 VERDICT: FAIL ⇒ 不算新鲜 ⇒ send exit 1"
else note bad "3c/8 期望 exit 1（红件），得 rc=$rc"; fi
rm -rf "$T"

# ---- 4 批准后改 CC（SEND.conf）----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
approve_chain "$T" || note bad "4/8 approve 前置失败"
python3 - "$T/patches/upstream/demo-series/SEND.conf" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
p.write_text(p.read_text().replace('reviewer@example.org', 'other-reviewer@example.org'))
PY
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '内容已变\|stale'; then
  note ok "4/8 批准后改 CC（SEND.conf）⇒ 指纹 stale ⇒ send exit 1"
else note bad "4/8 期望 exit 1（stale），得 rc=$rc"; fi
rm -rf "$T"

# ---- 5 批准后改一封 patch ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
approve_chain "$T" || note bad "5/8 approve 前置失败"
printf 'tweak\n' >> "$T/patches/upstream/demo-series/series/0002-demo-second.patch"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '内容已变\|stale'; then
  note ok "5/8 批准后改一封 patch ⇒ 指纹 stale ⇒ send exit 1"
else note bad "5/8 期望 exit 1（stale），得 rc=$rc"; fi
rm -rf "$T"

# ---- 6 频率红 ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
approve_chain "$T" || note bad "6/8 approve 前置失败"
# 批准之后才把「当天已投过同一族/域」记进**临时**台账（否则 request/approve 的频率门先拒）
timeout -k 5 60 python3 "$SELF_DIR/rate.py" --record --series demofam --to maint@example.org \
  --cc demo-list@example.org --ledger "$TMP/rate-ledger.tsv" >/dev/null 2>&1 \
  || note bad "6/8 频率台账预置失败"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '频率门拒'; then
  note ok "6/8 当天同族/域已投 ⇒ 频率门拒 ⇒ send exit 1"
else note bad "6/8 期望 exit 1（频率门拒），得 rc=$rc"; fi
rm -rf "$T"
rm -f "$TMP/rate-ledger.tsv"   # 后面的用例要干净的临时台账

# ---- 7 Subject 编号坏 ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
python3 - "$T/patches/upstream/demo-series/series/0001-demo-first.patch" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
p.write_text(p.read_text().replace('[PATCH v2 01/02]', '[PATCH v2 01/09]'))
PY
approve_chain "$T" || note bad "7/8 approve 前置失败"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'Subject 编号'; then
  note ok "7/8 Subject 编号坏（01/09 vs 2 枚）⇒ send exit 1"
else note bad "7/8 期望 exit 1（Subject 编号），得 rc=$rc"; fi
rm -rf "$T"

# ---- 8 Subject 版本与 PATCH_VERSION 不符 + 非 ASCII ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
printf 'PATCH_VERSION=7\n' >> "$T/patches/upstream/demo-series/SEND.conf"
approve_chain "$T" || note bad "8/8 approve 前置失败"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q 'Subject 版本'; then
  note ok "8/8 PATCH_VERSION=7 而 Subject 是 v2 ⇒ send exit 1"
else note bad "8/8 期望 exit 1（Subject 版本），得 rc=$rc"; fi
rm -rf "$T"

T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
python3 - "$T/patches/upstream/demo-series/series/0001-demo-first.patch" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
p.write_text(p.read_text().replace('First change body.', 'First change body 中文。'))
PY
approve_chain "$T" || note bad "8b/8 approve 前置失败"
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
if [ "$rc" -eq 1 ] && printf '%s' "$out" | grep -q '非 ASCII'; then
  note ok "8b/8 commit message 含非 ASCII ⇒ send exit 1"
else note bad "8b/8 期望 exit 1（非 ASCII），得 rc=$rc"; fi
rm -rf "$T"

# ---- 正例：receipt 绿 → request → approve → send（默认 dry-run → --yes 真发到本地 sink）→ record ----
T=$(new_fixture)
mk_receipt "$T" "$(utc_stamp)" OK >/dev/null
# 版本断言同步：PATCH_VERSION=2 写在夹具 conf 里 ⇒ Subject `[PATCH v2 ...]` 必须匹配。
printf 'PATCH_VERSION=2\n' >> "$T/patches/upstream/demo-series/SEND.conf"
approve_chain "$T" || note bad "正例 approve 前置失败"

# 9 不带 --yes ⇒ 只 dry-run：rc=0、不发信、无 sent 日志、不写台账
before_mails=$(find "$TMP/mails" -name 'msg-*.eml' 2>/dev/null | wc -l)
before_ledger=$(sha256sum "$TMP/rate-ledger.tsv" 2>/dev/null | awk '{print $1}')
out=$(run_gate "$T" send --series patches/upstream/demo-series 2>&1); rc=$?
after_mails=$(find "$TMP/mails" -name 'msg-*.eml' 2>/dev/null | wc -l)
after_ledger=$(sha256sum "$TMP/rate-ledger.tsv" 2>/dev/null | awk '{print $1}')
n_sent_logs=$(find "$T/device/reports/artifacts/send-gate/logs" -name '*-sent-*.txt' 2>/dev/null | wc -l)
if [ "$rc" -eq 0 ] && [ "$after_mails" -eq "$before_mails" ] && [ "$n_sent_logs" -eq 0 ] \
   && [ "$before_ledger" = "$after_ledger" ] && printf '%s' "$out" | grep -q '默认 dry-run'; then
  note ok "9/11 不带 --yes ⇒ 只 dry-run（sink 0 封、无 sent 日志、台账不变）"
else note bad "9/11 期望 dry-run-only（rc=$rc, 新增邮件 $((after_mails - before_mails)), sent 日志 $n_sent_logs）"; fi

# 10 SEND_GATE_TEST=1 但没给 --smtp-server ⇒ 真发请求直接 exit 2（不拿全局配置发信）
out=$(run_gate_noextra "$T" send --series patches/upstream/demo-series --yes 2>&1); rc=$?
if [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -q 'smtp-server'; then
  note ok "10/11 SEND_GATE_TEST=1 无 --smtp-server ⇒ --yes 被拒 rc=2"
else note bad "10/11 期望 rc=2（缺 --smtp-server），得 rc=$rc"; fi

# 11 显式 --dry-run 同样不写台账
before_dry=$(sha256sum "$TMP/rate-ledger.tsv" 2>/dev/null | awk '{print $1}')
out=$(run_gate "$T" send --series patches/upstream/demo-series --dry-run 2>&1); rc=$?
after_dry=$(sha256sum "$TMP/rate-ledger.tsv" 2>/dev/null | awk '{print $1}')
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q 'dry-run 通过' && [ "$before_dry" = "$after_dry" ]; then
  note ok "11/11 --dry-run rc=0 且不写频率台账"
else note bad "11/11 --dry-run 期望 rc=0 且台账不变，得 rc=$rc"; fi

out=$(run_gate "$T" send --series patches/upstream/demo-series --yes 2>&1); rc=$?
n_results=$(printf '%s\n' "$out" | grep -c '^Result: 250' || true)
sent_log=$(find "$T/device/reports/artifacts/send-gate/logs" -name 'demo-series-sent-*.txt' 2>/dev/null | head -1)
n_ledger=$( [ -f "$TMP/rate-ledger.tsv" ] && grep -c 'demofam' "$TMP/rate-ledger.tsv" || echo 0 )
n_mails=$(find "$TMP/mails" -name 'msg-*.eml' 2>/dev/null | wc -l)
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '⑤ 3 封各自 Result: 250'; then
  note ok "正例 1：send rc=0，3 封各自 Result: 250（本地 sink）"
else note bad "正例 1：期望 rc=0 + 3 封 Result: 250，得 rc=$rc（result 行 $n_results）"; fi
if [ -n "$sent_log" ] && [ "$(grep -c '^Result: 250' "$sent_log")" -eq 3 ]; then
  note ok "正例 2：发送日志 3 行 Result: 250"
else note bad "正例 2：发送日志缺 3 行 Result: 250（$sent_log）"; fi
if [ -n "$sent_log" ] && grep -q '^Server: 127.0.0.1$' "$sent_log" \
   && { [ -z "$GLOBAL_SMTP" ] || ! grep -qF "$GLOBAL_SMTP" "$sent_log"; }; then
  note ok "正例 2b：发送日志 Server: 127.0.0.1（全局 sendemail.smtpserver=${GLOBAL_SMTP:-未配} 已被覆盖）"
else note bad "正例 2b：发送日志未显示 Server: 127.0.0.1（全局配置可能没被覆盖）"; fi
if [ "$n_ledger" -ge 1 ]; then
  note ok "正例 3：record 写了临时台账（family:demofam）"
else note bad "正例 3：临时台账没有记录（n=$n_ledger）"; fi
if [ "$n_mails" -eq 3 ]; then
  note ok "正例 4：本地 sink 收到 3 封（对应 cover + 2 枚）"
else note bad "正例 4：sink 收到 $n_mails 封（期望 3）"; fi
rm -rf "$T"

# ---- 末尾：真台账必须逐位未变 ----
SUMS_AFTER=$(real_sums)
if [ "$SUMS_BEFORE" = "$SUMS_AFTER" ]; then
  note ok "versions/send-log.tsv + versions/send-approvals.tsv sha256 未变"
else
  note bad "真台账被改动：before=$SUMS_BEFORE after=$SUMS_AFTER"
fi

echo "selftest: pass=$PASS fail=$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
