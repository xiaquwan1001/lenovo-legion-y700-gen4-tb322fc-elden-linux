#!/bin/bash
# SEND.sh —— dwc3 v17 投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 通道 = USTC smtp（Message-ID 逐字保真；技能 `upstream-mail-ustc`、PITFALLS §二十七）。
# v17 = v16 对 **v7.4-rc5** 的 rebase 重出：三枚 patch-id 与 v16 完全一致，只有 3/3 的
#   6 行元数据差异（index 行 + core.h 四个 hunk 的 @@ 行号 +1）；1/3、2/3 正文逐字节相同。
# `Cc:` 仍含 `linux-usb@vger.kernel.org`（Greg KH 2026-11-24 的要求）。
# 用法：
#   bash SEND.sh          # dry-run（跑全部静态检查 + `git send-email --dry-run`）
#   bash SEND.sh --yes    # 真发（同一套检查通过才发）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="Thinh.Nguyen@synopsys.com"
CC="gregkh@linuxfoundation.org,linux-usb@vger.kernel.org,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"
V16_DIR="../dwc3-v16-20261125"
mapfile -t PATCHES < <(ls -1 v17-000*.patch | sort)

echo "== 1) 件数/版本号"
[ "${#PATCHES[@]}" -eq 4 ] || { echo "❌ 期望 4 封（cover + 3），实际 ${#PATCHES[@]}"; exit 1; }
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$subj" in
	"[PATCH v17 0/3] "*|"[PATCH v17 "*) ;;
	*) echo "❌ 版本号不是 v17：$p"; exit 1 ;;
	esac
done

echo "== 2) patch-id 与 v16 一致（2/3 逐字节、3/3 只许元数据差）"
for n in 1 2 3; do
	v16f=$(ls "$V16_DIR"/v16-000$n-*.patch)
	v17f=$(ls v17-000$n-*.patch)
	id16=$(git patch-id --stable < "$v16f" | cut -d' ' -f1)
	id17=$(git patch-id --stable < "$v17f" | cut -d' ' -f1)
	[ "$id16" = "$id17" ] || { echo "❌ $n/3 patch-id 不同：v16=$id16 v17=$id17"; exit 1; }
	echo "  $n/3 patch-id = $id17（与 v16 同）"
	if [ "$n" != 3 ]; then
		awk '/^diff --git/{f=1} f' "$v16f" > /tmp/v17-cmp-v16-$n.diff
		awk '/^diff --git/{f=1} f' "$v17f" > /tmp/v17-cmp-v17-$n.diff
		cmp -s /tmp/v17-cmp-v16-$n.diff /tmp/v17-cmp-v17-$n.diff \
			|| { echo "❌ $n/3 的 diff 段与 v16 不同；只许 3/3 有元数据差"; exit 1; }
		echo "    diff 段与 v16 逐字节相同 ✓"
	fi
done

echo "== 3) cover：新线程 + 收件人含 linux-usb"
if grep -qE '^(In-Reply-To|References):' v17-0000-cover-letter.patch; then
	echo "❌ cover 带线程头"; exit 1
fi
echo "  cover 无 In-Reply-To/References ✓"
case "$CC" in
*linux-usb@vger.kernel.org*) echo "  CC 含 linux-usb ✓" ;;
*) echo "❌ CC 缺 linux-usb"; exit 1 ;;
esac

echo "== 4) changelog / AI 披露必须在 tearline 之下"
tear=$(grep -n '^---$' v17-0000-cover-letter.patch | head -1 | cut -d: -f1)
[ -n "$tear" ] || { echo "❌ cover 无 --- tearline"; exit 1; }
for pat in '*** AI-assistance disclosure' 'Changes since v16' 'Changes since v15' 'Changes since v14'; do
	line=$(awk -v p="$pat" 'index($0, p) == 1 { print NR; exit }' v17-0000-cover-letter.patch)
	if [ -z "$line" ] || [ "$line" -lt "$tear" ]; then
		echo "❌ 「$pat」不在 tearline 之下（tearline $tear，命中 ${line:-无}）"; exit 1
	fi
	echo "  「$pat」@ $line > $tear ✓"
done

echo "== 5) 每枚补丁 tearline 下都有 AI 披露"
for n in 1 2 3; do
	f=$(ls v17-000$n-*.patch)
	t=$(grep -n '^---$' "$f" | head -1 | cut -d: -f1)
	d=$(grep -n 'AI-assistance disclosure' "$f" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ $n/3 缺 tearline 下的 AI 披露（tearline ${t}, 命中 ${d:-无}）"; exit 1; }
	echo "  $n/3 披露 @ $d > tearline $t ✓"
done

echo "== 6) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-msg /tmp/mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  4/4 OK"

echo "== 7) smtp 配置"
smtp=$(git config --get sendemail.smtpserver || true)
user=$(git config --get sendemail.smtpuser || true)
echo "  sendemail.smtpserver=${smtp:-<未设>} smtpuser=${user:-<未设>}"
[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*（见技能 upstream-mail-ustc）"; exit 1; }

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 8) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -40
grep -q 'RCPT TO:<linux-usb@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-usb"; exit 1; }
echo "  linux-usb 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes"
	exit 0
fi

echo "== 9) 真发"
timeout -k 5 600 "${CMD[@]}" | tee "logs/sent-$(date +%Y%m%d-%H%M%S).txt"
echo
echo "→ 发完：① 记 SENT.md（cover MID + 每封 Result）② lore 复核 linux-usb / linux-devicetree"
echo "  ③ 更新 TASKS §7 与 archive/20261219-reports-old/dwc3-v17-rebase-20261130.md"
