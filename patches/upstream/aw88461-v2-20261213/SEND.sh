#!/bin/bash
# SEND.sh —— aw88461 v2 备料（03/10 的善后；2026-12-11 r78 备料，**未实发**）
#
# 背景：2026-12-11T03:58:26Z 已投 cover + 0001–0010，其中 03/10 用
# devm_regulator_get_enable_optional() 却把任何 ret 当致命 ⇒ 无 dvdd-supply 的板 probe 失败
# （drivers/regulator/devres.c:110-114 → core.c:2186）。04:41:45Z 已发 self-NACK 承诺替换。
#
# 本目录有两枚**互斥可选**的件（同一修复的两种投递形态，README §1）：
#   --form increment    0002 = 叠在已投 01..10 之后的增量（[PATCH]，r78 默认形态）
#   --form replacement  0001 = 03/10 的原位替换件（[PATCH v2]，pre-image = 01+02；选它则 04..10 要重导）
# 12-13 实发只选其一，选择权在发送日 L0。
#
# pre-image 见 BASELINE.tsv；门读数见 GATES-v2.md 与 reports/aw88461-v2-0003-fix-r78-20261211.md。
#
# 通道 = USTC smtp（技能 upstream-mail-ustc）。**默认 dry-run**，真发必须 --yes。
# 用法：
#   bash SEND.sh                        # dry-run（默认 increment 形态）
#   bash SEND.sh --form replacement     # dry-run（替换形态）
#   bash SEND.sh [--form …] --yes       # 真发（需先过 send-rate / send-approval / send-preflight 三道外门）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
FORM=increment
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--form=increment|--form=replacement) FORM="${arg#--form=}" ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes / --form=increment / --form=replacement）"; exit 1 ;;
	esac
done

if [ "$FORM" = increment ]; then
	PATCH=(0002-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch)
	WANT_PREFIX='[PATCH]'
	WANT_NOTE='Follow-up to the series posted on 2026-12-11'
	NOTE_NAME='follow-up 说明段'
else
	PATCH=(0001-ASoC-codecs-aw88461-support-boards-without-RSTN-and-.patch)
	WANT_PREFIX='[PATCH v2]'
	WANT_NOTE='v2, replacing [PATCH 03/10]'
	NOTE_NAME='v2 替换说明段'
fi
[ -s "${PATCH[0]}" ] || { echo "❌ 找不到 ${PATCH[0]}"; exit 1; }
p="${PATCH[0]}"

TO="broonie@kernel.org"
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"

echo "== 1) 形态与件数（互斥单枚：form=$FORM）"
subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
echo "  $p → $subj"
case "$subj" in
"$WANT_PREFIX ASoC: codecs: aw88461: "*) echo "  subject 前缀 $WANT_PREFIX ✓" ;;
*) echo "❌ subject 前缀不对（期望 $WANT_PREFIX）"; exit 1 ;;
esac

echo "== 2) 收件面"
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac
[ "$TO" = "broonie@kernel.org" ] || { echo "❌ TO 不是 broonie"; exit 1; }
grep -qi 'awinic.com' "$p" && { echo "❌ 补丁里出现 awinic.com 地址（PITFALLS #808 退信源）"; exit 1; }

echo "== 3) 是新线程（不带 In-Reply-To/References；$NOTE_NAME 在 tearline 下）"
grep -qE '^(In-Reply-To|References):' "$p" && { echo "❌ 带线程头"; exit 1; }
grep -qF "$WANT_NOTE" "$p" || { echo "❌ tearline 下缺 $NOTE_NAME"; exit 1; }
echo "  $NOTE_NAME ✓"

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
ms=$(timeout -k 5 30 git mailinfo /tmp/mi-v2-msg /tmp/mi-v2-patch < "$p" 2>/dev/null) || { echo "❌ mailinfo 失败"; exit 1; }
echo "  OK（$(printf '%s\n' "$ms" | grep '^Subject: ')）"

echo "== 7) 纯 ASCII"
LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII"; exit 1; }
echo "  全 ASCII ✓"

echo "== 8) smtp 配置（sendemail.*）+ 密码预检（PITFALLS #803）"
smtp=$(git config --get sendemail.smtpserver || true)
user=$(git config --get sendemail.smtpuser || true)
echo "  sendemail.smtpserver=${smtp:-<未设>} smtpuser=${user:-<未设>}"
if [ "$SEND" = 0 ]; then
	echo "  dry-run：跳过密码预检（真发前必须 pi-smtp-check 绿，否则 #803 静默失败）"
else
	[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*（见技能 upstream-mail-ustc）"; exit 1; }
	pi-smtp-check 2>/dev/null || { echo "❌ 取不到 SMTP 密码 ⇒ pi-cred sync --apply"; exit 1; }
	echo "  SMTP 密码预检 ✓"
fi

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCH[@]}")
echo "== 9) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -24
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  linux-sound 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过（form=$FORM）。真发前另有三道外门（本脚本不代替，命令见 README.md §4）："
	# 族名必须写成 aw88461-followup-v2-<日期>：send-rate 的 family 键 = 系列名剥掉尾部日期，
	# 写成 aw88461-v2-<日期> 会得到 family:aw88461，族间隔层看不到 12-11 那版（静默放过）。
	echo "  1) 频门   python3 scripts/send-rate.py --check --date <D> --to $TO --cc \"$CC\" --series aw88461-followup-v2-20261213"
	echo "  2) 审批闸 bash scripts/send-approval.sh --request --series patches/upstream/aw88461-v2-20261213 \\"
	echo "              --send-sh patches/upstream/aw88461-v2-20261213/SEND.sh     # 未批准/内容变了都拒发"
	echo "  3) 预检   bash scripts/send-preflight.sh --series patches/upstream/aw88461-v2-20261213 \\"
	echo "              --tree <pre-image 干净 worktree，见 BASELINE.tsv> --base <该树 HEAD> --send-sh ./SEND.sh"
	echo "  然后：bash SEND.sh [--form $FORM] --yes"
	exit 0
fi

echo "== 10) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -20 "$SENT"
[ "$rc" -eq 0 ] || { echo "❌ 发送失败 rc=$rc（日志 $SENT）"; exit "$rc"; }
echo "  ✅ 已发（日志 $SENT）—— 下一步：SENT.md + lore 回读 + send-rate.py --record"
