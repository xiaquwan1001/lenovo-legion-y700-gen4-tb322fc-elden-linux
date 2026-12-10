#!/bin/bash
# SEND.sh —— aw88461 followup（cover + 10 枚增量；2026-12-10 r73 备料）
#
# 背景：v3 已合入（broonie/sound for-7.5 + 2f1e8c7f7cd3 + e316e097ee60 ⇒ 本地代理件 f8943fa8851c），
# 本系列 = 叠在 v3 之上的「Marco Giunta 评审整改 + 清洁化」，不是 v4（不重发 v3 已合内容）。
# pre-image 见 `BASELINE.tsv`；门的读数见 `reports/d10-monitor-r73-20261210.md` §3。
#
# 通道 = USTC smtp（Message-ID 逐字保真；技能 `upstream-mail-ustc`）。**默认 dry-run**，真发必须 `--yes`。
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + `git send-email --dry-run`）
#   bash SEND.sh --yes    # 真发
# 发信前另有三道硬门（本脚本不代替）：`send-rate.py --check`（当日频门）、`send-approval.sh --request`、
# `send-preflight.sh`（G1–G8）。
# ⚠ preflight 必须显式带上三件（2026-12-10 r73 实测）：
#   --series patches/upstream/aw88461-followup-20261210 \
#   --send-sh patches/upstream/aw88461-followup-20261210/SEND.sh \
#   --tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c
#   （不带 --send-sh ⇒ G4/G6/G8 三处都只 warn、不计入 verdict；不带 --tree ⇒ `broonie/sound` 别名
#    在 send-preflight 里没有本地克隆映射 ⇒ rc=2 baseline tree undeterminable。该树目前只在 /tmp
#    有 1.9 GB 副本 `/tmp/r73-aw88461-base`，**发信前必须持久化到 ~/elden-cache/src/ 下**。）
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
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,wangweidong.a@awinic.com,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
mapfile -t PATCHES < <(ls -1 0*.patch | sort)

echo "== 1) 件数（cover + 10 = 11）"
[ "${#PATCHES[@]}" -eq 11 ] || { echo "❌ 期望 11 封，实际 ${#PATCHES[@]}"; exit 1; }
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	if [ "$i" -eq 0 ]; then
		case "$subj" in "[PATCH 0/10] "*) ;; *) echo "❌ cover Subject 不对"; exit 1 ;; esac
	else
		case "$subj" in "[PATCH $(printf '%02d' "$i")/10] "*) ;; *) echo "❌ 第 $i 枚 Subject 编号不对（期望 [PATCH $(printf '%02d' "$i")/10]）"; exit 1 ;; esac
	fi
	i=$((i+1))
done

echo "== 2) 收件面"
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac
[ "$TO" = "broonie@kernel.org" ] || { echo "❌ TO 不是 broonie"; exit 1; }

echo "== 3) 是新线程（cover 不带 In-Reply-To/References）"
grep -qE '^(In-Reply-To|References):' 0000-cover-letter.patch && { echo "❌ cover 带线程头"; exit 1; } || true

echo "== 4) AI 披露（cover 正文内 + 每枚在 tearline 之下）"
grep -q 'AI-assistance disclosure' 0000-cover-letter.patch || { echo "❌ cover 缺披露"; exit 1; }
echo "  cover 披露 ✓"
for p in "${PATCHES[@]:1}"; do
	t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1)
	d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ $p 缺 tearline 下的披露（tearline ${t:-无}, 命中 ${d:-无}）"; exit 1; }
done
echo "  10/10 披露在 tearline 下 ✓"

echo "== 5) Signed-off-by 恰一枚"
for p in "${PATCHES[@]}"; do
	n=$(awk '/^---$/{exit}{print}' "$p" | grep -c '^Signed-off-by:')
	[ "$n" -eq 1 ] || { echo "❌ $p 的 SoB 数 = $n（应 1）"; exit 1; }
done
echo "  11/11 SoB=1 ✓"

echo "== 6) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-msg /tmp/mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  11/11 OK"

echo "== 7) 纯 ASCII"
for p in "${PATCHES[@]}"; do
	LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII：$p"; exit 1; }
done
echo "  全 ASCII ✓"

echo "== 8) smtp 配置 + SMTP 密码预检（PITFALLS #803）"
smtp=$(git config --get sendemail.smtpserver || true)
user=$(git config --get sendemail.smtpuser || true)
echo "  sendemail.smtpserver=${smtp:-<未设>} smtpuser=${user:-<未设>}"
[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*（见技能 upstream-mail-ustc）"; exit 1; }
if ! pi-smtp-check 2>/dev/null; then
	echo "❌ 取不到 SMTP 密码（#803：无人值守时会静默失败）⇒ 跑 pi-cred sync --apply"; exit 1
fi
echo "  SMTP 密码预检 ✓"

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
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes"
	exit 0
fi

echo "== 10) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -20 "$SENT"
[ "$rc" -eq 0 ] || { echo "❌ 发送失败 rc=$rc（日志 $SENT）"; exit "$rc"; }
echo "  ✅ 已发（日志 $SENT）—— 下一步：写 SENT.md + lore 回读 + send-rate.py --record"
