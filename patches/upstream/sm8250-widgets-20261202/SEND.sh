#!/bin/bash
# SEND.sh —— sm8250-widgets 独立单枚重投（2026-12-02；Mark Brown 流程异议后的重发）
#
# 背景：2026-12-01 三枚互不相关的 binding 补丁分三次 send-email 投出，却各自保留
# `[PATCH n/3]` 编号且无 cover letter ⇒ Mark Brown
# （<a5939937-5e59-4541-bebd-a3e0bc568365@sirena.org.uk>，2026-12-01T14:34Z）指出
# 「You've not copied me on the rest of the series … Either copy everyone on the whole
# series or at least copy them on the cover letter … If there are no strong
# interdependencies then it's generally simplest to just send the patches separately」。
# 本目录 = 该建议的落实：本枚无 n/m 编号、有自己的完整 Cc 表，独立投出。
#
# 原件（已发出、历史件，不改）= patches/upstream/board-dts-conformance-20261201/0003-*.patch
# 以及实际投出件 out/mail-20261202/patches/0003-*.patch；本目录 = 后者去掉 `3/3` 编号 +
# 补一句「无依赖，单独发」。
#
# 契约 = patches/upstream/SEND-TEMPLATE.sh：默认 dry-run；无 preflight receipt 拒发；
# 无 versions/send-approvals.tsv 的 approved 行（且内容指纹一致）拒发。
# 通道 = USTC smtp（Message-ID 逐字保真；技能 upstream-mail-ustc；PITFALLS #803）。
#
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + `git send-email --dry-run`）
#   bash SEND.sh --yes    # 真发（须先过下面门 0/门 1）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
# preflight receipt 名 = 系列目录 basename（与 send-approval 台账键一致，省得两边不同名）。
RECEIPT_NAME="sm8250-widgets-20261202"
SERIES="sm8250-widgets-20261202"          # = 本目录 basename（send-approval 台账键）
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 只接受 --yes；不带参数 = dry-run"; exit 1 ;;
	esac
done

# ---- 门 0：preflight receipt（缺件/过期/有 FAIL ⇒ 拒发）----
PREFLIGHT_OK_LINE=$(grep -h "^PREFLIGHT_OK $RECEIPT_NAME " "$REPO"/reports/artifacts/send-preflight/"$RECEIPT_NAME"-*.txt 2>/dev/null | tail -1)
if [ -z "$PREFLIGHT_OK_LINE" ]; then
	echo "❌ 先跑 preflight：scripts/send-preflight.sh --name $RECEIPT_NAME --series $REPO/patches/upstream/$SERIES（未找到含 PREFLIGHT_OK 的 receipt）"; exit 1
fi
RECEIPT=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $3}')
if grep -q 'VERDICT: FAIL' "$RECEIPT"; then
	echo "❌ 先跑 preflight：receipt 有 VERDICT: FAIL ⇒ 拒发（$RECEIPT）"; exit 1
fi
TS=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $4}')   # YYYYmmddTHHMMSSZ
AGE=$(( $(date -u +%s) - $(date -u -d "${TS:0:8} ${TS:9:2}:${TS:11:2}:${TS:13:2}" +%s) ))
if [ "$AGE" -ge 86400 ]; then
	echo "❌ 先跑 preflight：receipt 超过 24 h（age=${AGE}s，$RECEIPT）⇒ 树/补丁可能已变，重跑"; exit 1
fi
echo "✓ preflight receipt 绿且新鲜：$RECEIPT"

# ---- 门 1：用户二次核对批准（approved 行 + 内容指纹一致 ⇒ 才可发）----
APPROVAL_SH="$REPO/scripts/send-approval.sh"
[ -f "$APPROVAL_SH" ] || { echo "❌ 缺 $APPROVAL_SH（用户二次核对闸门）⇒ 拒发"; exit 1; }
APPROVAL_OUT=$(bash "$APPROVAL_SH" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); APPROVAL_RC=$?
if [ "$APPROVAL_RC" -ne 0 ]; then
	echo "❌ 未获用户二次核对批准（send-approval --status rc=$APPROVAL_RC）⇒ 拒发："
	printf '%s\n' "$APPROVAL_OUT" | sed 's/^/  /'
	echo "   先申请：scripts/send-approval.sh --request --series patches/upstream/$SERIES --send-sh $PWD/SEND.sh"
	echo "   把 out/mail-<日期>/APPROVAL-REQUEST.md 呈给用户核对，用户批准后再："
	echo "           scripts/send-approval.sh --approve --series patches/upstream/$SERIES --by <user>"
	exit 1
fi
echo "✓ 用户二次核对已批准且内容未变：$(printf '%s\n' "$APPROVAL_OUT" | grep '^fingerprint:' | head -1)"

FROM="Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>"
# 收件人 = pristine 树 `scripts/get_maintainer.pl --no-git-fallback --no-rolestats
# Documentation/devicetree/bindings/sound/qcom,sm8250.yaml` 实查输出（2026-12-02，
# build/elden-tree @ v7.4-rc3 = aebb72744764）：
#   Srinivas Kandagatla, Liam Girdwood, Mark Brown, Rob Herring, Krzysztof Kozlowski,
#   Conor Dooley, linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org,
#   devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
# 分工照 get_maintainer 角色：ASoC/QCom sndcard 维护者进 To，list + binding 维护者进 Cc。
TO="srini@kernel.org,broonie@kernel.org,lgirdwood@gmail.com"
CC="robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,linux-sound@vger.kernel.org,linux-arm-msm@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"

echo "== 1) 件数/Subject（独立单枚：必须无 n/m 编号）"
mapfile -t PATCHES < <(ls -1 0*.patch | sort)
[ "${#PATCHES[@]}" -eq 1 ] || { echo "❌ 期望 1 枚（无 cover letter），实际 ${#PATCHES[@]}"; exit 1; }
SUBJ=$(sed -n 's/^Subject: //p' "${PATCHES[0]}" | head -1)
echo "  ${PATCHES[0]} → $SUBJ"
case "$SUBJ" in
	"[PATCH] dt-bindings: sound: qcom,sm8250: document widgets") ;;
	*) echo "❌ Subject 不是独立单枚形态（期望 '[PATCH] dt-bindings: sound: qcom,sm8250: document widgets'）"; exit 1 ;;
esac
case "$SUBJ" in
	*[0-9]/[0-9]*) echo "❌ Subject 仍带 n/m 编号（Mark Brown 2026-12-01 异议点）"; exit 1 ;;
esac

echo "== 2) dry-run（git send-email --dry-run）"
mkdir -p logs
DRY=logs/dry-run-0001-sm8250-widgets.txt
git send-email --confirm=never --no-annotate --from="$FROM" --to="$TO" --cc="$CC" \
	"${PATCHES[0]}" --dry-run >"$DRY" 2>&1 || { echo "❌ dry-run 失败"; tail -20 "$DRY"; exit 1; }
grep -E '^(Subject|Message-ID|RCPT TO|To:|Cc:)' "$DRY" | sed 's/^/  /'
# Subject 断言（PITFALLS #812 的独立单枚变体）：dry-run 出来的 Subject 也必须无 n/m
DRY_SUBJ=$(grep -m1 '^Subject: ' "$DRY" | sed 's/^Subject: //')
case "$DRY_SUBJ" in
	*[0-9]/[0-9]*) echo "❌ dry-run Subject 仍带 n/m：$DRY_SUBJ"; exit 1 ;;
esac

echo "== 3) 凭据预检（#803）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' || { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需用户解锁桌面会话后跑 $PWD/SEND.sh --yes"; exit 1; }
echo "  keyring 可取 ✓"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 全过。真发：bash SEND.sh --yes"
	exit 0
fi

SENT=logs/sent-0001-sm8250-widgets.txt
git send-email --confirm=never --no-annotate --from="$FROM" --to="$TO" --cc="$CC" \
	"${PATCHES[0]}" >"$SENT" 2>&1
RC=$?
tail -6 "$SENT"
N=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $N (rc=$RC)"
[ "$RC" = 0 ] && [ "$N" -eq 1 ] || { echo "❌ 发送未绿 ⇒ 不要盲目重试（#803），报告原文"; exit 1; }
echo
echo "→ 发完：2–5 min 后查 lore/patchwork；把 MID/收件人/归档复核写进 out/mail-20261202/SENT.md"
