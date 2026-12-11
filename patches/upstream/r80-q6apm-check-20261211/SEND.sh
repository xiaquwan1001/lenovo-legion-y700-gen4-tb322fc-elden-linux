#!/bin/bash
# SEND.sh —— r80-q6apm-check-20261211（单枚，新线程；2026-12-11 第八十轮备料，12-12 r81 补出投递面）
#
# 件：0001-ASoC-qcom-qdsp6-q6apm-check-the-return-value-of-comm.patch（15+/4−，只改
#     sound/soc/qcom/qdsp6/q6apm.c，基线 v7.4-base = a2a317968，见 BASELINE.tsv）。
# 通道 = USTC smtp（技能 upstream-mail-ustc）。**默认 dry-run**，真发必须 --yes。
# 三道具名硬门在本脚本内强制（与 SEND-TEMPLATE.sh 同口径）：
#   门 0 preflight receipt（含 PREFLIGHT_OK 且无 VERDICT: FAIL、< 24 h）
#   门 1 send-approval（approved 行 + 内容指纹一致）
#   门 2 send-rate 频率门（当场读数）
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + 三道外门读数 + git send-email --dry-run）
#   bash SEND.sh --yes    # 真发（三道外门任一红即 exit 1）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES="r80-q6apm-check-20261211"
REPO=$(git rev-parse --show-toplevel) || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="srini@kernel.org,broonie@kernel.org,lgirdwood@gmail.com"
CC="linux-sound@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"

# ---- 三道硬门只在真发（--yes）时执行；dry-run 只报状态，不拦（dry-run 不做任何外发）----
ENFORCE_GATES=0
[ "$SEND" = 1 ] && ENFORCE_GATES=1
gate_fail() { # gate_fail <说明>
	echo "❌ $1"
	[ "$ENFORCE_GATES" = 1 ] && exit 1
	echo "   （dry-run：只记录，不拦）"
}

# ---- 门 0：preflight receipt ----
PREFLIGHT_OK_LINE=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
if [ -z "$PREFLIGHT_OK_LINE" ]; then
	gate_fail "门0：未找到含 PREFLIGHT_OK 的 receipt（先跑 preflight，见 BASELINE.tsv 头的命令）"
else
	RECEIPT=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $3}')
	if grep -q 'VERDICT: FAIL' "$RECEIPT"; then
		gate_fail "门0：receipt 有 VERDICT: FAIL（$RECEIPT）"
	else
		TS=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $4}')
		AGE=$(( $(date -u +%s) - $(date -u -d "${TS:0:8} ${TS:9:2}:${TS:11:2}:${TS:13:2}" +%s) ))
		if [ "$AGE" -lt 86400 ]; then echo "✓ 门0 preflight receipt 绿且新鲜：$RECEIPT"
		else gate_fail "门0：receipt 超过 24 h（age=${AGE}s）⇒ 重跑 preflight"; fi
	fi
fi

# ---- 门 1：用户二次核对批准 ----
APPROVAL_SH="$REPO/scripts/send-approval.sh"
[ -f "$APPROVAL_SH" ] || { echo "❌ 门1：缺 $APPROVAL_SH"; exit 1; }
APPROVAL_OUT=$(bash "$APPROVAL_SH" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); APPROVAL_RC=$?
if [ "$APPROVAL_RC" -ne 0 ]; then
	gate_fail "门1：未获用户二次核对批准（send-approval --status rc=$APPROVAL_RC）"
	printf '%s\n' "$APPROVAL_OUT" | sed 's/^/  /'
else
	echo "✓ 门1 已批准且内容未变：$(printf '%s\n' "$APPROVAL_OUT" | grep '^fingerprint:' | head -1)"
fi

# ---- 门 2：频率门（当场读数）----
RATE_OUT=$(timeout -k 5 60 python3 "$REPO/scripts/send-rate.py" --check --from-send-sh "$PWD/SEND.sh" 2>&1); RATE_RC=$?
printf '%s\n' "$RATE_OUT" | sed 's/^/  /'
if [ "$RATE_RC" -eq 0 ]; then echo "✓ 门2 频率门 rc=0"
else gate_fail "门2：频率门拒（rc=$RATE_RC）⇒ 等下一个 UTC 日（或当日独占日）"; fi

mapfile -t PATCHES < <(ls -1 0*.patch | sort)
echo "== 1) 件数（单枚，无 cover）"
[ "${#PATCHES[@]}" -eq 1 ] || { echo "❌ 期望 1 封，实际 ${#PATCHES[@]}"; exit 1; }
p="${PATCHES[0]}"
subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
echo "  $p → $subj"
case "$subj" in
"[PATCH] ASoC: qcom: qdsp6: q6apm: "*) echo "  subject 前缀 ✓" ;;
*) echo "❌ subject 前缀不对（期望 [PATCH] ASoC: qcom: qdsp6: q6apm: …）"; exit 1 ;;
esac
case "$subj" in *"[PATCH v"*) echo "❌ 带版本号：单枚新件不带 v"; exit 1 ;; esac

echo "== 2) 收件面"
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac
case "$CC" in *linux-arm-msm@vger.kernel.org*) echo "  CC 含 linux-arm-msm ✓" ;; *) echo "❌ CC 缺 linux-arm-msm"; exit 1 ;; esac
case "$TO" in *broonie@kernel.org*) echo "  TO 含 broonie ✓" ;; *) echo "❌ TO 缺 broonie"; exit 1 ;; esac

echo "== 3) 新线程（不带 In-Reply-To/References）"
grep -qE '^(In-Reply-To|References):' "$p" && { echo "❌ 带线程头"; exit 1; }
echo "  新线程 ✓"

echo "== 4) AI 披露在 tearline 之下"
t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1)
d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ 披露不在 tearline 下（tearline ${t:-无}, 命中 ${d:-无}）"; exit 1; }
echo "  披露在 tearline 下 ✓（tearline 第 $t 行 / 披露第 $d 行）"

echo "== 5) Signed-off-by 恰一枚"
n=$(awk '/^---$/{exit}{print}' "$p" | grep -c '^Signed-off-by:')
[ "$n" -eq 1 ] || { echo "❌ SoB 数 = $n（应 1）"; exit 1; }
echo "  SoB=1 ✓"

echo "== 6) mailinfo 解析"
ms=$(timeout -k 5 30 git mailinfo /tmp/mi-q6apm-msg /tmp/mi-q6apm-patch < "$p" 2>/dev/null) || { echo "❌ mailinfo 失败"; exit 1; }
echo "  OK（$(printf '%s\n' "$ms" | grep '^Subject: ')）"

echo "== 7) 纯 ASCII"
LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII"; exit 1; }
echo "  全 ASCII ✓"

echo "== 8) smtp 配置 + 密码预检（PITFALLS #803）"
smtp=$(git config --get sendemail.smtpserver || true)
echo "  sendemail.smtpserver=${smtp:-<未设>}"
if [ "$SEND" = 0 ]; then
	echo "  dry-run：跳过密码预检（真发前必须 pi-smtp-check 绿）"
else
	[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
	pi-smtp-check 2>/dev/null || { echo "❌ 取不到 SMTP 密码 ⇒ pi-cred sync --apply"; exit 1; }
	echo "  SMTP 密码预检 ✓"
fi

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 9) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -24
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  linux-sound 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes（三道外门须当场所跑即绿）"
	exit 0
fi

echo "== 10) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -20 "$SENT"
[ "$rc" -eq 0 ] || { echo "❌ 发送失败 rc=$rc（日志 $SENT）"; exit "$rc"; }
n=$(grep -c 'Result: 250' "$SENT" || true)
[ "$n" -eq 1 ] || { echo "❌ Result:250 计数 = $n（应 1）⇒ 报告原文，不盲目重试（#803）"; exit 1; }
python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" >/dev/null 2>&1 \
	|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会回填）"
echo "  ✅ 已发（日志 $SENT）—— 下一步：SENT.md + lore 回读 + send-rate --record 核对"
