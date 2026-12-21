#!/bin/bash
# SEND.sh —— aw88461 follow-up 修正件（单枚；2026-12-11 lane B23 第二段备料）
#
# 形态：叠在 2026-12-11T03:58:26Z 已投的 cover + 0001–0010（共 11 枚）**之后**的增量修一件，
# 不改已投系列。它修的是那一批自己的两处 probe 路径缺陷：
#   1) 03/10 用 devm_regulator_get_enable_optional() 却把任何 ret 当致命 ⇒ 无 dvdd-supply 的板 probe 失败；
#   2) 无 RSTN 的板 shutdown 停在 aw88461_reset()（有 guard 后是空操作）⇒ 功放带着 TXEN/I2SEN 进重启。
# pre-image = 11 枚全部应用后的树尖（见 BASELINE.tsv）；门的读数见
# reports/aw88461-v2-followup-prep-20261211.md。
#
# 通道 = USTC smtp（技能 upstream-mail-ustc）。**默认 dry-run**，真发必须 --yes。
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + git send-email --dry-run）
#   bash SEND.sh --yes    # 真发（需先过 send-rate / send-approval / send-preflight 三道外门）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="broonie@kernel.org"
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
mapfile -t PATCHES < <(ls -1 0*.patch | sort)

echo "== 1) 件数（单枚 follow-up，无 cover）"
[ "${#PATCHES[@]}" -eq 1 ] || { echo "❌ 期望 1 封，实际 ${#PATCHES[@]}"; exit 1; }
p="${PATCHES[0]}"
subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
echo "  $p → $subj"
case "$subj" in
"[PATCH] ASoC: codecs: aw88461: "*) echo "  subject 前缀 [PATCH] ✓" ;;
*) echo "❌ subject 前缀不对（期望 [PATCH]，follow-up 不是 v2 重发）"; exit 1 ;;
esac
grep -q '^Subject: \[PATCH v' "$p" && { echo "❌ 带版本号：follow-up 不重发系列"; exit 1; }

echo "== 2) 收件面"
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac
[ "$TO" = "broonie@kernel.org" ] || { echo "❌ TO 不是 broonie"; exit 1; }
grep -qi 'awinic.com' "$p" && { echo "❌ 补丁里出现 awinic.com 地址（PITFALLS #808 退信源）"; exit 1; }

echo "== 3) 是新线程（不带 In-Reply-To/References；与已投系列的先后关系写在 tearline 下）"
grep -qE '^(In-Reply-To|References):' "$p" && { echo "❌ 带线程头"; exit 1; }
grep -q '^Follow-up to the series posted on 2026-12-11' "$p" || { echo "❌ tearline 下缺 follow-up 说明"; exit 1; }
echo "  follow-up 说明 ✓"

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
ms=$(timeout -k 5 30 git mailinfo /tmp/mi-fu-msg /tmp/mi-fu-patch < "$p" 2>/dev/null) || { echo "❌ mailinfo 失败"; exit 1; }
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
	echo "ℹ dry-run 通过。真发前另有三道外门（本脚本不代替，命令见 README.md §4）："
	# 族名必须写成 aw88461-followup-v2-<日期>：send-rate 的 family 键 = 系列名反复剥尾部日期与
	# -vN 后缀。写成目录名 aw88461-followup-fix-20261213 会得到 family:aw88461-followup-fix，
	# 与已发的 aw88461-followup 不同族 ⇒ 族间隔层静默放过（2026-12-11 实测 rc=0）。
	echo "  1) 频门   python3 scripts/send-rate.py --check --date <D> --to $TO --cc \"$CC\" --series aw88461-followup-v2-20261213"
	echo "  2) 审批闸 bash scripts/send-approval.sh --request --series patches/upstream/aw88461-followup-fix-20261213 \\"
	echo "              --send-sh patches/upstream/aw88461-followup-fix-20261213/SEND.sh     # 未批准/内容变了都拒发"
	echo "  3) 预检   bash scripts/send-preflight.sh --series patches/upstream/aw88461-followup-fix-20261213 \\"
	echo "              --tree <0001–0010 已应用的干净 worktree> --base <该树的 HEAD> --send-sh ./SEND.sh"
	echo "  然后：bash SEND.sh --yes"
	exit 0
fi

echo "== 10) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -20 "$SENT"
[ "$rc" -eq 0 ] || { echo "❌ 发送失败 rc=$rc（日志 $SENT）"; exit "$rc"; }
echo "  ✅ 已发（日志 $SENT）—— 下一步：SENT.md + lore 回读 + send-rate.py --record"
