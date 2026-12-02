#!/bin/bash
# SEND.sh —— novatek-nt36536 panel **v3**（5 枚 = cover + 4，基线 v7.4-rc5 = fe6ff8d5d675c）投递脚本
#             v3 相对 v2：1/4 的 csot_pp8807hb1_1_modes[] 40Hz 块整体前移到 30Hz 之前
#             （120/60/40/30/24）；2/4–4/4 diff 段逐字未变，只是 Subject 前缀 v2→v3。
#             **默认 dry-run**；真发必须显式 `--yes`。
#
# 收件人来源 = `scripts/get_maintainer.pl --no-git-fallback --no-rolestats` 在该基线树现查
#   （MAINTAINERS: DRM PANEL DRIVERS = Neil Armstrong (M), Jessica Zhang (R), dri-devel@;
#     DRM DRIVERS = David Airlie / Simona Vetter, dri-devel@）。LKML 为惯例补 CC，非 get_maintainer 输出。
#
# 契约 = patches/upstream/SEND-TEMPLATE.sh：
#   门 0 = scripts/send-preflight.sh 的 receipt（存在、无 VERDICT: FAIL、< 24 h）；
#   门 1 = scripts/send-approval.sh --status rc=0（用户二次核对 approved + 内容指纹一致）。
#   ★门 0/1 只在 `--yes` 真发时硬拦；dry-run 里只打印状态后继续（dry-run 不可能把信发出去）。
# 用法：
#   bash SEND.sh            # dry-run（默认）
#   bash SEND.sh --dry-run  # 同上，显式写法
#   bash SEND.sh --yes      # 真发（先跑同一套检查）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES=$(basename "$PWD")                    # = novatek-nt36536-panel-v3-20261202（preflight --name 与台账键）
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --dry-run / --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

NPATCH=4   # 补丁枚数（Subject 里的 /4）
VER="v3"   # 期望 Subject 前缀 [PATCH v3 n/4]
EXPECT=5   # 文件枚数 = 0000 cover + 0001..0004

TO="Neil Armstrong <neil.armstrong@linaro.org>,Jessica Zhang <jesszhan0024@gmail.com>,dri-devel@lists.freedesktop.org"
CC="Maarten Lankhorst <maarten.lankhorst@linux.intel.com>,Maxime Ripard <mripard@kernel.org>"
CC="$CC,Thomas Zimmermann <tzimmermann@suse.de>,David Airlie <airlied@gmail.com>,Simona Vetter <simona@ffwll.ch>"
CC="$CC,linux-kernel@vger.kernel.org"

# ---- 门 0：preflight receipt（缺件/过期/有 FAIL ⇒ 真发拒）----
gate_preflight() {
	local line receipt ts age
	line=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
	if [ -z "$line" ]; then
		echo "  门 0：未找到 PREFLIGHT_OK receipt（先跑 scripts/send-preflight.sh --name $SERIES --series $REPO/patches/upstream/$SERIES）"
		return 1
	fi
	receipt=$(echo "$line" | awk '{print $3}')
	if grep -q 'VERDICT: FAIL' "$receipt"; then echo "  门 0：receipt 有 VERDICT: FAIL（$receipt）"; return 1; fi
	ts=$(echo "$line" | awk '{print $4}')
	age=$(( $(date -u +%s) - $(date -u -d "${ts:0:8} ${ts:9:2}:${ts:11:2}:${ts:13:2}" +%s) ))
	if [ "$age" -ge 86400 ]; then echo "  门 0：receipt 超过 24 h（age=${age}s，$receipt）"; return 1; fi
	echo "  门 0：preflight receipt 绿且新鲜（$receipt）"
	return 0
}

# ---- 门 1：用户二次核对批准 ----
gate_approval() {
	local out rc
	out=$(bash "$REPO/scripts/send-approval.sh" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); rc=$?
	if [ "$rc" -ne 0 ]; then
		echo "  门 1：未获批准（--status rc=$rc，pending/未申请）"
		printf '%s\n' "$out" | sed 's/^/    /'
		return 1
	fi
	echo "  门 1：用户二次核对已批准且内容未变（$(printf '%s\n' "$out" | grep '^fingerprint:' | head -1)）"
	return 0
}

echo "== 0) 门 0/1"
G0=0; gate_preflight || G0=1
G1=0; gate_approval || G1=1
if [ "$SEND" = 1 ] && { [ "$G0" -ne 0 ] || [ "$G1" -ne 0 ]; }; then
	echo "❌ 真发需要门 0/1 全绿 ⇒ 拒发"
	exit 1
fi
[ "$SEND" = 0 ] && [ "$G0" -ne 0 -o "$G1" -ne 0 ] && echo "  （dry-run：门未全绿也不发信，继续机械检查）"

mapfile -t PATCHES < <(ls -1 ${VER}-000[0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：${EXPECT} 枚（cover + 4）"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（缺 $((EXPECT - ${#PATCHES[@]})) 枚）⇒ 不投。"
	[ "$SEND" = 1 ] && exit 1
	exit 3
fi

echo "== 2) 每枚的 Subject 前缀与 Signed-off-by"
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	i=$((i + 1))
	[ "$i" -eq 1 ] && continue   # 0000 cover 在 §3 单判
	n=$((i - 1))
	case "$subj" in
	"[PATCH ${VER} ${n}/${NPATCH}"*) ;;
	*)
		echo "❌ 第 $n 枚 Subject 前缀不是 [PATCH $VER $n/$NPATCH]"
		exit 1
		;;
	esac
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" \
		|| { echo "❌ $p 缺 Signed-off-by"; exit 1; }
done

echo "== 3) cover letter 主题 + AI 披露行"
grep -q "^Subject: \[PATCH ${VER} 0/4\] drm/panel: novatek-nt36536:" ${VER}-0000-cover-letter.patch \
	|| { echo "❌ cover Subject 不是 [PATCH ${VER} 0/4] drm/panel: novatek-nt36536: …"; exit 1; }
grep -q 'AI-assistance disclosure' ${VER}-0000-cover-letter.patch \
	|| { echo "❌ cover 缺 AI 披露行"; exit 1; }

echo "== 4) mailinfo 解析（Subject/正文/补丁体完整）"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo "/tmp/n2-mi-msg" "/tmp/n2-mi-patch" < "$p" >/dev/null 2>&1 \
		|| { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/n2-mi-msg ] || { echo "❌ mailinfo 空 commit message：$p"; exit 1; }
done
echo "  mailinfo OK（${#PATCHES[@]}/${EXPECT}）"

echo "== 5) 基线提示（本脚本不建树；复跑命令见 README.md / GATES.md）"
echo "  期望空 v7.4-rc5 worktree + git am -4 全绿"

echo "== 6) 凭据/通道预检（#803：锁着时 send-email 会静默不发；仅真发前硬拦）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
if [ "$SEND" = 1 ]; then
	timeout -k 5 20 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' \
		|| { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需解锁桌面会话"; exit 1; }
	echo "  keyring ✓  smtp=$(git config --get sendemail.smtpserver):$(git config --get sendemail.smtpserverport)"
fi

CMD=(git send-email --confirm=never --no-annotate --suppress-from --to="$TO" --cc="$CC" "${PATCHES[@]}")

echo "== 7) dry-run"
mkdir -p logs
DRY="logs/dry-run-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 10 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -cE '^Subject: \[PATCH' "$DRY" | sed 's/^/  Subject 行数: /'
grep -E '^(Subject|RCPT TO)' "$DRY" | sed 's/^/  /'
if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过（${EXPECT} 封：1 cover + 4 patch）。本脚本**不会**自己决定放行。"
	echo "  真发：bash SEND.sh --yes   ——需门 0（preflight receipt）+ 门 1（用户二次核对）全绿"
	exit 0
fi

echo "== 8) 真发（${EXPECT} 封，逐封 Result 断言）"
SENT="logs/sent-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 10 600 "${CMD[@]}" > "$SENT" 2>&1
rc=$?
tail -8 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $n（期望 $EXPECT，rc=$rc）"
[ "$rc" = 0 ] && [ "$n" -eq "$EXPECT" ] || { echo "❌ 发送未全绿 ⇒ 不要盲目重试（#803），报告原文 $SENT"; exit 1; }
echo "✓ 已发 $n 封；报文原文 = $SENT"
echo "→ 发完：① 写 SENT.md（MID + 收件人）② 用 scripts/lore-fetch-raw.py 复核 dri-devel ③ 不改 TASKS"
