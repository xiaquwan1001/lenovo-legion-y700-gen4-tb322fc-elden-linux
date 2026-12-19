#!/bin/bash
# SEND.sh —— aw88461（G-E1）投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 通道 = USTC smtp（Message-ID 逐字保真；技能 `upstream-mail-ustc`、PITFALLS §二十七）。
# 系列 = 2 枚（binding + driver/Kconfig/Makefile），基线 v7.4-rc5（fe6ff8d5d675）。
# 本次相对备料件只改 **tearline 之下**：`Assisted-by: LLM` → 块状 `*** AI-assistance disclosure ***`
#   （stock checkpatch 对 `Assisted-by: LLM` 报 BAD_SIGN_OFF，块状写法与已投的 coresight/dwc3 一致）。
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
mapfile -t PATCHES < <(ls -1 000*.patch | sort)
REPO=$(git rev-parse --show-toplevel)

echo "== 1) 件数/Subject"
[ "${#PATCHES[@]}" -eq 3 ] || { echo "❌ 期望 3 封（cover + 2），实际 ${#PATCHES[@]}"; exit 1; }
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$i" in
	0) case "$subj" in "[PATCH 0/2] "*) ;; *) echo "❌ cover Subject 不对"; exit 1 ;; esac ;;
	1) case "$subj" in "[PATCH 1/2] "*) ;; *) echo "❌ 1/2 Subject 不对"; exit 1 ;; esac ;;
	2) case "$subj" in "[PATCH 2/2] "*) ;; *) echo "❌ 2/2 Subject 不对"; exit 1 ;; esac ;;
	esac
	i=$((i+1))
done

echo "== 2) diff 段与备料件（HEAD）逐字节一致（只许 tearline 下变动）"
for n in 1 2; do
	f=$(ls 000$n-*.patch)
	git -C "$REPO" show "HEAD:patches/upstream/aw88461-20261201/$(basename "$f")" > /tmp/aw88461-head-$n.patch || { echo "❌ 取 HEAD 版失败：$f"; exit 1; }
	awk '/^diff --git/{f=1} f' /tmp/aw88461-head-$n.patch > /tmp/aw88461-head-$n.diff
	awk '/^diff --git/{f=1} f' "$f" > /tmp/aw88461-new-$n.diff
	cmp -s /tmp/aw88461-head-$n.diff /tmp/aw88461-new-$n.diff || { echo "❌ $n/2 的 diff 段变了"; exit 1; }
	echo "  $n/2 diff 段未变 ✓"
done

echo "== 3) cover 无线程头（新线程），收件人含 linux-sound"
grep -qE '^(In-Reply-To|References):' 0000-cover-letter.patch && { echo "❌ cover 带线程头"; exit 1; }
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac

echo "== 4) AI 披露在 tearline 之下（cover + 每枚）"
for p in "${PATCHES[@]}"; do
	t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1)
	d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ $p 缺 tearline 下的披露（tearline ${t:-无}, 命中 ${d:-无}）"; exit 1; }
	echo "  $(basename "$p") 披露 @ $d > tearline $t ✓"
done

echo "== 5) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-msg /tmp/mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  3/3 OK"

echo "== 6) 纯 ASCII（补丁头/正文）"
for p in "${PATCHES[@]}"; do
	LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII：$p"; exit 1; }
done
echo "  全 ASCII ✓"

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
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -20
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  linux-sound 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes"
	exit 0
fi

echo "== 9) 真发"
timeout -k 5 900 "${CMD[@]}" | tee "logs/sent-$(date +%Y%m%d-%H%M%S).txt"
echo
echo "→ 发完：① 记 SENT.md（cover MID + 每封 Result）② lore 复核 linux-sound / linux-devicetree"
echo "  ③ 更新 TASKS/UPSTREAM.md G-E1 与 archive/20261219-reports-old/aw88461-upstream-prep-20261201.md"
