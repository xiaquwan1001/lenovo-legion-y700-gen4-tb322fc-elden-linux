#!/bin/bash
# SEND-TEMPLATE.sh —— 内核补丁投递脚本模板（2026-12-01 立，恢复条件②的 SEND 侧半边）。
#
# ★ 新建投递目录时 copy 本模板：`cp patches/upstream/SEND-TEMPLATE.sh patches/upstream/<系列>/SEND.sh`
#   然后只替换 @@SERIES@@（= 系列目录 basename，用于定位 receipt）与逐封 send 段；
#   占位符形如 @@XXX@@，漏改会在预检一关直接红（receipt 名对不上 ⇒ 拒发），不会静默真发。
#
# 强制预检（TASKS/UPSTREAM.md §7 恢复条件②；PITFALLS #813）：
#   真发前必须存在 scripts/send-preflight.sh 产的 receipt，且满足全部三条，否则 exit 1：
#     ① receipt 存在且含 `PREFLIGHT_OK @@SERIES@@ ...` 行（preflight 脚本保证：红门只印 PREFLIGHT_FAIL，不印 OK）；
#     ② receipt 全文不含 `VERDICT: FAIL`（双保险：即便有人伪造 OK 行，红 verdict 也拦住）；
#     ③ receipt 距今 < 24 h（旧 receipt = 树或补丁可能已变，重跑 preflight）。
#   ⇒ 先跑：scripts/send-preflight.sh --series patches/upstream/@@SERIES@@ [--send-sh $PWD/SEND.sh]
#
# 第二道硬门（2026-12-01 用户要求「发信前显式通知用户二次核对」）：
#   真发前必须存在该系列在 versions/send-approvals.tsv 里的 `approved` 行，且行内**内容指纹**
#   与当前投出件一致（send-approval.sh --status rc=0），否则 exit 1 拒发：
#     ① 先 `scripts/send-approval.sh --request --series patches/upstream/@@SERIES@@ [--send-sh $PWD/SEND.sh]`
#        生成待发摘要（out/mail-<日期>/APPROVAL-REQUEST.md）并**把摘要呈给用户核对**；
#     ② 用户核对后 `scripts/send-approval.sh --approve --series patches/upstream/@@SERIES@@ --by <user>`；
#     ③ 事后改了任一投出件 ⇒ 指纹变 ⇒ --status 报 stale ⇒ 重新 --request，不许带旧批准发新版。
#
# 其余段落照 out/mail-20261202/SEND.sh 体例：凭据预检（#803）、dry-run、逐封发送、
# Result 捕获、Subject N/M 断言（PITFALLS #812）。**本模板不真发**——send 函数体在
# copy 时按系列填好后才能用；未填占位符时任何 --yes 调用都会被拒。
#
# 第三道硬门（2026-12-05 事故后加，`门 2`）：发信**频率**。判据 = scripts/send-rate.py：
#   每人域 / 每邮件列表 / 每**系列族** 每天 ≤ 1 次投递（UTC 日界；台账 versions/send-log.tsv
#   由 logs/sent-*.txt 回填）。事故原文：同日相隔 3 小时重投 v2，Marcel Holtmann 回
#   “you were told multiple times you send too many versions the same day”。
#   真发后本模板会自动 `send-rate.py --record --from-log <日志>`，下次不再靠人记。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES="@@SERIES@@"                       # ← copy 后必改
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 只接受 --yes；不带参数 = dry-run"; exit 1 ;;
	esac
done

# ---- 门 0：preflight receipt（缺件/过期/有 FAIL ⇒ 拒发）----
PREFLIGHT_OK_LINE=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
if [ -z "$PREFLIGHT_OK_LINE" ]; then
	echo "❌ 先跑 preflight：scripts/send-preflight.sh --series $REPO/patches/upstream/$SERIES（未找到含 PREFLIGHT_OK 的 receipt）"; exit 1
fi
RECEIPT=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $3}')
if grep -q 'VERDICT: FAIL' "$RECEIPT"; then
	echo "❌ 先跑 preflight：receipt 有 VERDICT: FAIL ⇒ 拒发（$RECEIPT）"; exit 1
fi
TS=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $4}')   # YYYYmmddTHHMMSSZ
AGE=$(( $(date -u +%s) - $(date -u -d "${TS:0:8} ${TS:9:2}:${TS:11:2}:${TS:13:2}" +%s) ))
if [ "$AGE" -ge 86400 ]; then
	echo "❌ 先跑 preflight：receipt 超过 24 h（age=${AGE}s，$RECEIPT）⇒ 树/补丁可能已变，重跑"; exit 1
fi
echo "✓ preflight receipt 绿且新鲜：$RECEIPT"

# ---- 门 1：用户二次核对批准（send-approval：approved 行 + 内容指纹一致 ⇒ 才可发）----
APPROVAL_SH="$REPO/scripts/send-approval.sh"
[ -f "$APPROVAL_SH" ] || { echo "❌ 缺 $APPROVAL_SH（用户二次核对闸门）⇒ 拒发"; exit 1; }
APPROVAL_OUT=$(bash "$APPROVAL_SH" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); APPROVAL_RC=$?
if [ "$APPROVAL_RC" -ne 0 ]; then
	echo "❌ 未获用户二次核对批准（send-approval --status rc=$APPROVAL_RC）⇒ 拒发："
	printf '%s\n' "$APPROVAL_OUT" | sed 's/^/  /'
	echo "   先申请：scripts/send-approval.sh --request --series patches/upstream/$SERIES --send-sh $PWD/SEND.sh"
	echo "   把 out/mail-<日期>/APPROVAL-REQUEST.md 呈给用户核对，用户批准后再："
	echo "           scripts/send-approval.sh --approve --series patches/upstream/$SERIES --by <user>"
	exit 1
fi
echo "✓ 用户二次核对已批准且内容未变：$(printf '%s\n' "$APPROVAL_OUT" | grep '^fingerprint:' | head -1)"

# ---- 门 2：发信频率（scripts/send-rate.py；2026-12-05 事故后加）----
# 口径 = 每人域 / 每邮件列表 / 每系列族 每天 ≤1 次投递（UTC 日界）。
# 为什么单独一道：preflight 的 G8 与 approval 的 rate_gate 都挡了，但 SEND.sh 可能带旧 receipt +
# 早就 approved 的行 —— 发信前这一步必须是最后一次、当场的读数。
RATE_SH="$REPO/scripts/send-rate.py"
[ -f "$RATE_SH" ] || { echo "❌ 缺 $RATE_SH（频率门）⇒ 拒发"; exit 1; }
RATE_OUT=$(python3 "$RATE_SH" --check --from-send-sh "$PWD/SEND.sh" 2>&1); RATE_RC=$?
printf '%s\n' "$RATE_OUT" | sed 's/^/  /'
if [ "$RATE_RC" -ne 0 ]; then
	echo "❌ 频率门拒（rc=$RATE_RC）：同一天不给同一域/同一列表/同一系列族发第二个版本 ⇒ 等下一个 UTC 日"
	echo "   （维护者原话：“you were told multiple times you send too many versions the same day”）"
	[ "$SEND" = 1 ] && exit 1
fi

FROM="Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>"
send() { # send <patch> <to> <cc> <tag>
	local p=$1 to=$2 cc=$3 tag=$4
	local CMD=(git send-email --confirm=never --no-annotate --from="$FROM" --to="$to" --cc="$cc" "$p")
	echo "== dry-run $tag"
	local DRY=logs/dry-run-$tag.txt
	mkdir -p logs
	timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败 $tag"; tail -20 "$DRY"; exit 1; }
	grep -E '^(Subject|Message-ID|RCPT TO)' "$DRY" | sed 's/^/  /'
	# Subject N/M 断言（PITFALLS #812）：本封 Subject 必须带 [PATCH n/m]，且 m = 系列总枚数
	local NM TOTAL
	NM=$(grep -oP '^Subject: \[PATCH[^\]]*\]' "$DRY" | head -1)
	[ -n "$NM" ] || { echo "❌ $tag Subject 缺 [PATCH ...] 标注（#812）"; exit 1; }
	TOTAL=$(ls patches/*.patch | wc -l)
	case "$NM" in
		*"/$TOTAL]") : ;;
		*) echo "❌ $tag Subject 编号与系列枚数不符：$NM（共 $TOTAL 枚）（#812）"; exit 1 ;;
	esac
	echo "== precheck"
	[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
	timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' || { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需用户解锁桌面会话后跑 $PWD/SEND.sh --yes"; exit 1; }
	echo "  keyring 可取 ✓"
	if [ "$SEND" = 0 ]; then echo "  (dry-run only)"; return 0; fi
	local SENT=logs/sent-$tag.txt
	timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
	local rc=$?
	tail -6 "$SENT"
	local n; n=$(grep -c 'Result: 250' "$SENT" || true)
	echo "  $tag Result:250 × $n (rc=$rc)"
	[ "$rc" = 0 ] && [ "$n" -eq 1 ] || { echo "❌ $tag 发送未绿 ⇒ 不要盲目重试（#803），报告原文"; exit 1; }
	# 发完立即记频率台账（不靠人记；缺失时 preflight G8 的 --backfill 还能从日志补回来）
	python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" >/dev/null 2>&1 \
		|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会从 $SENT 回填）"
}

# ---- ↓↓↓ copy 后按系列填写：逐封 send 段（照 out/mail-20261202/SEND.sh 体例）----
echo "❌ 模板未填写 send 段（@@SERIES@@=$SERIES）⇒ 拒发。copy 本模板到系列目录后填 send(...) 调用。"
exit 1
# 示例（copy 后替换）：
#send patches/@@NNNN@@-*.patch \
#  "<maintainer@example.com>" \
#  "<list@vger.kernel.org>" \
#  @@NNNN@@-tag
