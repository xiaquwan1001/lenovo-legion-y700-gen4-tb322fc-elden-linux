#!/bin/bash
# SEND.sh —— aw88461 v2（cover + 11 枚；2026-12-12 备料）
#
# 形态：**完整重投**，取代 2026-12-11T03:58:26Z 那批 follow-up（cover + 10）。不是叠在它之后的增量。
# 排序 = Marco 要的「fixes 先行、cleanups 之后」：0001–0005 fix，0006–0011 cleanup。
# pre-image = v3 合入后的树 f8943fa8851c（见 BASELINE.tsv）；件在 series/ 下。
#
# 通道 = USTC smtp（技能 upstream-mail-ustc）。**默认 dry-run**，真发必须 --yes。
# 用法：bash SEND.sh [--yes]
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
CC="marco_giunta@outlook.it,lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
# Marco Giunta 是这批整改的来源评审人，v1 那次没 Cc 他（r82 §5 认过的流程错）⇒ 门里硬卡。
mapfile -t PATCHES < <(ls -1 series/0*.patch | sort)

echo "== 1) 件数（cover + 11 = 12）"
[ "${#PATCHES[@]}" -eq 12 ] || { echo "❌ 期望 12 封，实际 ${#PATCHES[@]}"; exit 1; }
case "${PATCHES[0]}" in *0000-cover-letter.patch) echo "  cover 在首位 ✓" ;; *) echo "❌ 首件不是 cover"; exit 1 ;; esac
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	want=$(printf "[PATCH v2 %02d/11] " "$i")
	case "$subj" in
	"$want"*) ;;
	*) echo "❌ 第 $i 封 subject 编号/版本不对（期望前缀 '$want'）：$subj"; exit 1 ;;
	esac
	i=$((i + 1))
done

echo "== 2) 未完成标记（TODO 未清 ⇒ 不许发）"
if grep -n 'TODO(' "${PATCHES[@]}" | grep -v '^$'; then
	echo "❌ 件里还有 TODO( 标记（先补上机读数再发）"; exit 1
fi
echo "  无 TODO( ✓"

echo "== 3) 收件面 + 退信源"
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac
case "$CC" in *marco_giunta@outlook.it*) echo "  CC 含 Marco Giunta（评审人）✓" ;; *) echo "❌ CC 缺 marco_giunta@outlook.it"; exit 1 ;; esac
[ "$TO" = "broonie@kernel.org" ] || { echo "❌ TO 不是 broonie"; exit 1; }
grep -qi 'awinic.com' "${PATCHES[@]}" && { echo "❌ 补丁里出现 awinic.com 地址（PITFALLS #808 退信源）"; exit 1; }
echo "  收件面 ✓"

echo "== 4) 新线程（不带 In-Reply-To/References）"
grep -qE '^(In-Reply-To|References):' "${PATCHES[@]}" && { echo "❌ 带线程头（v2 走新线程）"; exit 1; }
echo "  无线程头 ✓"

echo "== 5) 每封 SoB=1、披露在 tearline 下、纯 ASCII"
bad=0
for p in "${PATCHES[@]}"; do
	n=$(awk '/^---$/{exit}{print}' "$p" | grep -c '^Signed-off-by:')
	[ "$n" -eq 1 ] || { echo "❌ $p SoB=$n"; bad=1; }
	t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1); d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ -n "$t" ] && [ "$d" -gt "$t" ] || { echo "❌ $p 披露不在 tearline 下"; bad=1; }
	LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ $p 非 ASCII"; bad=1; }
done
[ "$bad" -eq 0 ] || exit 1
echo "  12/12 ✓"

echo "== 6) mailinfo 解析（逐封）"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-v2-msg /tmp/mi-v2-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  12/12 OK ✓"

echo "== 7) smtp 配置 + 密码预检"
if [ "$SEND" = 0 ]; then
	echo "  dry-run：跳过密码预检（真发前 pi-smtp-check 必须绿，否则 PITFALLS #803 静默失败）"
else
	pi-smtp-check 2>/dev/null || { echo "❌ 取不到 SMTP 密码 ⇒ pi-cred sync --apply"; exit 1; }
	echo "  SMTP 密码预检 ✓"
fi

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 8) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -c '^RCPT TO:' "$DRY" | sed 's/^/  RCPT 行数: /'
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  dry-run 通过 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ 真发前另有三道外门（本脚本不代替，命令见 README.md §5）："
	# 族名必须写成 aw88461-followup-v2-<日期>：send-rate 反复剥尾部日期与 -vN。
	# 写成目录名 aw88461-v2-20261220 会得到 family:aw88461-v2（新族）⇒ 族间隔层静默放过。
	echo "  1) 频门   python3 scripts/send-rate.py --check --date <D> --to $TO --cc \"$CC\" --series aw88461-followup-v2-20261220"
	echo "  2) 审批闸 bash scripts/send-approval.sh --request --series patches/upstream/aw88461-v2-20261220 --send-sh patches/upstream/aw88461-v2-20261220/SEND.sh"
	echo "  3) 预检   bash scripts/send-preflight.sh --series patches/upstream/aw88461-v2-20261220 --tree <base f8943fa8851c 的干净 worktree> --base f8943fa8851c --send-sh ./SEND.sh"
	echo "  然后：bash SEND.sh --yes"
	exit 0
fi

echo "== 9) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -20 "$SENT"
[ "$rc" -eq 0 ] || { echo "❌ 发送失败 rc=$rc（日志 $SENT）"; exit "$rc"; }
echo "  ✅ 已发（日志 $SENT）—— 下一步：SENT.md + lore 回读 + send-rate.py --record"
