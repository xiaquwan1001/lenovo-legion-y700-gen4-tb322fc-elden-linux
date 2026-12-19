#!/bin/bash
# SEND.sh —— aw88461 v2（G-E1 第二轮）投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 背景：v1（`../aw88461-20261201/`）已于 2026-11-30T23:28+0800 实发（3 封全 250，
# cover MID `<20261130152838.979263-1-xiaqinghuan@mail.ustc.edu.cn>`，patchwork
# 15038341/15038342 = new）。2026-11-30T15:52Z patchwork 收到 sashiko-bot 的 5 条自动评审
# （comment 27420223），本 v2 是对其中 3 条真缺陷 + 1 条健壮性 + 1 条 Kconfig 的整改。
#
# 通道 = USTC smtp（Message-ID 逐字保真；技能 `upstream-mail-ustc`）。
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + `git send-email --dry-run`）
#   bash SEND.sh --yes    # 真发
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
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,wangweidong.a@awinic.com,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,alsa-devel@alsa-project.org,linux-kernel@vger.kernel.org"
V1="../aw88461-20261201"
mapfile -t PATCHES < <(ls -1 000*.patch | sort)

echo "== 1) 件数/Subject（必须是 v2 编号）"
[ "${#PATCHES[@]}" -eq 3 ] || { echo "❌ 期望 3 封（cover + 2），实际 ${#PATCHES[@]}"; exit 1; }
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$i" in
	0) case "$subj" in "[PATCH v2 0/2] "*) ;; *) echo "❌ cover Subject 不对"; exit 1 ;; esac ;;
	1) case "$subj" in "[PATCH v2 1/2] "*) ;; *) echo "❌ 1/2 Subject 不对"; exit 1 ;; esac ;;
	2) case "$subj" in "[PATCH v2 2/2] "*) ;; *) echo "❌ 2/2 Subject 不对"; exit 1 ;; esac ;;
	esac
	i=$((i+1))
done

echo "== 2) binding 枚与 v1 逐字节同内容（v2 不碰 binding）"
awk '/^diff --git/{f=1} f' "$V1"/0001-*.patch > /tmp/aw88461-v1-0001.diff || { echo "❌ 取 v1 0001 失败"; exit 1; }
awk '/^diff --git/{f=1} f' 0001-*.patch > /tmp/aw88461-v2-0001.diff
cmp -s /tmp/aw88461-v1-0001.diff /tmp/aw88461-v2-0001.diff || { echo "❌ binding diff 段与 v1 不一致"; exit 1; }
echo "  binding diff 与 v1 相同 ✓"

echo "== 3) Kconfig 相对 v1 只多一行 imply，其余 hunk 不变"
grep -q '^+	imply SND_SOC_AW88461$' 0002-*.patch || { echo "❌ 缺 imply SND_SOC_AW88461"; exit 1; }
a=$(awk '/^diff --git/{f=1} f' "$V1"/0002-*.patch | grep -cE '^[+-][^+-]')
b=$(awk '/^diff --git/{f=1} f' 0002-*.patch | grep -cE '^[+-][^+-]')
echo "  v1 变更行 $a → v2 变更行 $b（预期 +73：imply 1 + 驱动 72）"

echo "== 4) cover 是新线程 + 含 Changes in v2 + 收件人含 linux-sound"
grep -qE '^(In-Reply-To|References):' 0000-cover-letter.patch && { echo "❌ cover 带线程头"; exit 1; }
grep -q '^Changes in v2:' 0000-cover-letter.patch || { echo "❌ cover 缺 Changes in v2"; exit 1; }
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac

echo "== 5) AI 披露（cover 在正文内；每枚在 tearline 之下）"
grep -q 'AI-assistance disclosure' 0000-cover-letter.patch || { echo "❌ cover 缺披露"; exit 1; }
echo "  cover 披露 ✓"
for p in "${PATCHES[@]:1}"; do
	t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1)
	d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ $p 缺 tearline 下的披露（tearline ${t:-无}, 命中 ${d:-无}）"; exit 1; }
	echo "  $(basename "$p") 披露 @ $d > tearline $t ✓"
done

echo "== 6) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-msg /tmp/mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  3/3 OK"

echo "== 7) 纯 ASCII（补丁头/正文）"
for p in "${PATCHES[@]}"; do
	LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII：$p"; exit 1; }
done
echo "  全 ASCII ✓"

echo "== 8) smtp 配置"
smtp=$(git config --get sendemail.smtpserver || true)
user=$(git config --get sendemail.smtpuser || true)
echo "  sendemail.smtpserver=${smtp:-<未设>} smtpuser=${user:-<未设>}"
[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*（见技能 upstream-mail-ustc）"; exit 1; }

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 9) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -20
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  linux-sound 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes"
	exit 0
fi

echo "== 10) 真发"
timeout -k 5 900 "${CMD[@]}" 2>&1 | tee "logs/sent-$(date +%Y%m%d-%H%M%S).txt"
echo
echo "→ 发完：① 记 SENT.md（v2 cover MID + 每封 Result）② patchwork/lore 复核"
echo "  ③ 更新 TASKS/UPSTREAM.md G-E1 与 archive/20261219-reports-old/aw88461-upstream-prep-20261201.md"
