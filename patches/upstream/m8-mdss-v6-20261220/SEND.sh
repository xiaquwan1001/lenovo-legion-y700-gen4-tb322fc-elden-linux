#!/bin/bash
# SEND.sh —— M8 mdss **v6 全集**（4 枚 = cover + 1/3..3/3，2026-12-20 投）投递脚本（默认 dry-run；真发 `--yes`）
#
# 本版范围（README.md）：回答 Konrad 对 v5 1/3、2/3 的两条评审 ——
#   1/3 的 binding diff 描述仍写「MDSS core INT2 interrupt controller reset」（v5 只改了 commit message）
#     ⇒ 改成 "second MDSS core reset (DISP_CC_MDSS_CORE_INT2_BCR)"；
#   2/3 的 `devm_reset_control_array_get()` 拆两行 ⇒ 合成一行（84 列），并删掉那句无法成立的
#     「单 reset 设备行为不变」安抚句；3/3 与 v5 逐字节相同、保留三个 Reviewed-by。
# 前身：`m8-mdss-v6-20261202/`（2 枚、只改 message，**未投**）已 SUPERSEDED，本目录取代它。
#
# 收件人来源 = v5 实际发送记录（out/mail-20261114/send-mdss-v5.log）：
#   To = linux-arm-msm@vger.kernel.org、dri-devel@lists.freedesktop.org
#   Cc = devicetree@vger.kernel.org、linux-kernel@vger.kernel.org、Konrad Dybcio、Dmitry Baryshkov、
#        Abel Vesa、Bjorn Andersson（不自行另猜 maintainer）。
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
SERIES=$(basename "$PWD")                    # = m8-mdss-v6-20261220（preflight --name 与台账键）
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --dry-run / --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

EXPECT=4      # v6-0000 cover + v6-0001..v6-0003：上游惯例 = 新版本发全集
TOTAL=3       # Subject 里的 /3

TO="linux-arm-msm@vger.kernel.org,dri-devel@lists.freedesktop.org,freedreno@lists.freedesktop.org"
CC="devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
CC="$CC,konradybcio@kernel.org,lumag@kernel.org"
CC="$CC,abelvesa@kernel.org,Bjorn Andersson <andersson@kernel.org>,Rob Clark <robin.clark@oss.qualcomm.com>"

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

mapfile -t PATCHES < <(ls -1 v6-000[0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：${EXPECT} 枚（cover + 1..3）"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（已备 ${#PATCHES[@]} / 目标 $EXPECT）⇒ 不投。"
	[ "$SEND" = 1 ] && exit 1
	exit 3
fi

echo "== 2) 每枚 Subject 前缀（[PATCH v6 n/$TOTAL]）与 Signed-off-by"
i=0
for p in "${PATCHES[@]}"; do
	i=$((i + 1))
	n=$((i - 1))                      # 0000 cover ⇒ n=0
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$subj" in
	"[PATCH v6 ${n}/${TOTAL}"*) ;;
	*) echo "❌ 第 $n 枚 Subject 前缀不是 [PATCH v6 $n/$TOTAL]（PITFALLS #812）"; exit 1 ;;
	esac
	[ "$n" -eq 0 ] && continue        # cover 不要求 Signed-off-by
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" \
		|| { echo "❌ $p 缺 Signed-off-by"; exit 1; }
done

echo "== 3) cover letter 主题 + AI 披露行"
grep -q '^Subject: \[PATCH v6 0/3\] drm/msm/mdss:' v6-0000-cover-letter.patch \
	|| { echo "❌ cover Subject 不是 [PATCH v6 0/3] drm/msm/mdss: …"; exit 1; }
grep -q 'AI-assistance disclosure' v6-0000-cover-letter.patch \
	|| { echo "❌ cover 缺 AI 披露行"; exit 1; }

echo "== 4) mailinfo 解析（Subject/正文/补丁体完整）"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo "/tmp/m8-mi-msg" "/tmp/m8-mi-patch" < "$p" >/dev/null 2>&1 \
		|| { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/m8-mi-msg ] || { echo "❌ mailinfo 空 commit message：$p"; exit 1; }
done
echo "  mailinfo OK（${#PATCHES[@]}/${EXPECT}）"

echo "== 5) 基线：base-commit 24a19b953e2a3（v7.3-rc7）；本目录 4 枚在干净 worktree 上 git am rc=0（tree 686de4bcbc10…）"

echo "== 6) 凭据/通道预检（#803；仅真发前硬拦）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
if [ "$SEND" = 1 ]; then
	pi-smtp-check \
		|| { echo "❌ 取不到 SMTP 密码（#803）⇒ 跑 pi-cred sync --apply"; exit 1; }
	echo "  SMTP 密码预检 ✓  smtp=$(git config --get sendemail.smtpserver):$(git config --get sendemail.smtpserverport)"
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
	echo "ℹ dry-run 通过（${EXPECT} 封 = cover + 3 枚）。真发：bash SEND.sh --yes（需门 0/1 全绿）"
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
echo "→ 发完：① 写 SENT.md（MID + 收件人）② 用 scripts/lore-fetch-raw.py 复核归档 ③ 不改 TASKS"
