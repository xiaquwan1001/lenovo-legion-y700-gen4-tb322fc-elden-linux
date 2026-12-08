#!/bin/bash
# SEND.sh —— WCN7861 Bluetooth **v5**（单补丁：只改 qcom,wcn7850-bt.yaml 的 compatible fallback + firmware-name 必填）。
# 基线 Linux 7.4-rc5（fe6ff8d5d675c = build/daily tag t86-7.4-rc5）。
# 契约 = ../SEND-TEMPLATE.sh：门 0 = preflight receipt（存在、无 VERDICT: FAIL、< 24 h）；
#   门 1 = send-approval --status rc=0（用户二次核对 approved + 内容指纹一致）；
#   门 2 = 频率门（#847：同一 UTC 日同一域/列表/系列族只投一次）。
#   三门只在 --yes 真发时硬拦；dry-run 只打印状态。
# 收件人来源 = 基线树 `scripts/get_maintainer.pl --no-git-fallback --no-rolestats`（现查）：
#   bindings/net/bluetooth/qcom,wcn7850-bt.yaml ⇒ Bartosz / Marcel / Luiz / Rob / Krzysztof / Conor /
#   Balakrishna / Rocky + linux-arm-msm + linux-bluetooth + devicetree；LKML 按惯例补 Cc。
# 注意：v5 = v4 基线 + bot-review-handled.tsv 两条机械修（d0e59673/8fe020bd）；设计层（76d382fd）留 H19，裁前不发。
#   回 Luiz（2026-12-07T20:27:54Z，MID <CABBYNZKHtV2cmnQLw=JUZQf9FVt2d3sBQp79J3kcxBja3RP2Ow@mail.gmail.com>）
#   的信稿 = 本目录 reply-luiz.txt，**与补丁分开按 thread 回**（In-Reply-To 指那封），不并入本 dry-run。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES=$(basename "$PWD")
REPO=$(git rev-parse --show-toplevel) || exit 1
NPATCH=1
EXPECT=1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 只接受 --dry-run / --yes（不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="Marcel Holtmann <marcel@holtmann.org>,Luiz Augusto von Dentz <luiz.dentz@gmail.com>,linux-bluetooth@vger.kernel.org"
CC="Bartosz Golaszewski <brgl@kernel.org>"
CC="$CC,Rob Herring <robh@kernel.org>,Krzysztof Kozlowski <krzk+dt@kernel.org>,Conor Dooley <conor+dt@kernel.org>"
CC="$CC,Balakrishna Godavarthi <quic_bgodavar@quicinc.com>,Rocky Liao <quic_rjliao@quicinc.com>"
CC="$CC,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"

gate_preflight() {
	local line receipt ts age
	line=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
	[ -n "$line" ] || { echo "  门 0：无 PREFLIGHT_OK receipt（先跑 scripts/send-preflight.sh --series patches/upstream/$SERIES --base t86-7.4-rc5 --send-sh $PWD/SEND.sh）"; return 1; }
	receipt=$(echo "$line" | awk '{print $3}')
	grep -q 'VERDICT: FAIL' "$receipt" && { echo "  门 0：receipt 有 VERDICT: FAIL（$receipt）"; return 1; }
	ts=$(echo "$line" | awk '{print $4}')
	age=$(( $(date -u +%s) - $(date -u -d "${ts:0:8} ${ts:9:2}:${ts:11:2}:${ts:13:2}" +%s) ))
	[ "$age" -lt 86400 ] || { echo "  门 0：receipt 超 24 h（age=${age}s）"; return 1; }
	echo "  门 0：preflight receipt 绿且新鲜（$receipt）"
}

gate_approval() {
	local out rc
	out=$(bash "$REPO/scripts/send-approval.sh" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); rc=$?
	if [ "$rc" -ne 0 ]; then echo "  门 1：未获批准（rc=$rc）"; printf '%s\n' "$out" | sed 's/^/    /'; return 1; fi
	echo "  门 1：已批准且内容未变（$(printf '%s\n' "$out" | grep '^fingerprint:' | head -1)）"
}

echo "== 0) 门 0/1/2"
G0=0; gate_preflight || G0=1
G1=0; gate_approval || G1=1
RATE_OUT=$(python3 "$REPO/scripts/send-rate.py" --check --from-send-sh "$PWD/SEND.sh" 2>&1); G2=$?
if [ "$G2" -ne 0 ]; then echo "  门 2：频率门拒（rc=$G2）"; printf '%s\n' "$RATE_OUT" | sed 's/^/    /'; else echo "  门 2：今日无同域/同列表/同族重复"; fi
if [ "$SEND" = 1 ] && { [ "$G0" -ne 0 ] || [ "$G1" -ne 0 ] || [ "$G2" -ne 0 ]; }; then echo "❌ 真发需门 0/1/2 全绿 ⇒ 拒发"; exit 1; fi

mapfile -t PATCHES < <(ls -1 000[0-9]-*.patch 2>/dev/null | sort)
echo "== 1) 件数 ${#PATCHES[@]}/${EXPECT}"
[ "${#PATCHES[@]}" -eq "$EXPECT" ] || { echo "❌ 系列不完整"; [ "$SEND" = 1 ] && exit 1; exit 3; }

echo "== 2) Subject + Signed-off-by"
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$subj" in "[PATCH v5]"*) ;; *) echo "❌ Subject 前缀不是 [PATCH v5]（单补丁不分 N/M 也可接受，但本系列固定 v5）"; exit 1 ;; esac
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 Signed-off-by"; exit 1; }
	grep -q '^From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 From:"; exit 1; }
done

echo "== 3) 内容断言（v5 = 只改 binding，驱动 0 行）"
grep -q '^+++ b/Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml$' "${PATCHES[@]}" || { echo "❌ 目标文件不是 qcom,wcn7850-bt.yaml"; exit 1; }
! grep -q '^+++ b/drivers/' "${PATCHES[@]}" || { echo "❌ v5 不允许有驱动改动"; exit 1; }
grep -q 'required:' "${PATCHES[@]}" && grep -q 'firmware-name' "${PATCHES[@]}" || { echo "❌ 缺 firmware-name 必填段"; exit 1; }
grep -q 'minItems: 2' "${PATCHES[@]}" || { echo "❌ 缺 firmware-name minItems: 2（机械修②）"; exit 1; }
# 只判例子里新增的 firmware-name 行（commit message 里提 "qca/" 是正常叙述，不算）
! grep -qE '^\+ *firmware-name = "qca/' "${PATCHES[@]}" || { echo "❌ 例子不得带 qca/ 前缀（机械修①）"; exit 1; }
grep -qE '^\+ *firmware-name = "nvm\.bin", "rampatch\.bin";$' "${PATCHES[@]}" || { echo "❌ 例子 firmware-name 不是两条裸名"; exit 1; }

echo "== 4) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo /tmp/wcn-mi-msg /tmp/wcn-mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/wcn-mi-msg ] || { echo "❌ mailinfo 空 message：$p"; exit 1; }
done
echo "  mailinfo OK"

echo "== 5) 凭据/通道（#803）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
if [ "$SEND" = 1 ]; then
	pi-smtp-check || { echo "❌ 取不到 SMTP 密码（#803）"; exit 1; }
	echo "  SMTP 预检 ✓  smtp=$(git config --get sendemail.smtpserver):$(git config --get sendemail.smtpserverport)"
fi

CMD=(git send-email --confirm=never --no-annotate --suppress-from --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 6) dry-run"
mkdir -p logs
DRY="logs/dry-run-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 10 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
n=$(grep -cE '^Subject: \[PATCH' "$DRY")
echo "  Subject 行数: $n（期望 $EXPECT）"
grep -E '^(Subject|RCPT TO)' "$DRY" | sed 's/^/  /'
[ "$n" -eq "$EXPECT" ] || { echo "❌ dry-run 封数不符"; exit 1; }
if [ "$SEND" = 0 ]; then echo "ℹ dry-run 通过（$EXPECT 封）。真发：bash SEND.sh --yes"; exit 0; fi

echo "== 7) 真发（$EXPECT 封）"
SENT="logs/sent-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 10 600 "${CMD[@]}" > "$SENT" 2>&1
rc=$?; tail -8 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $n（期望 $EXPECT，rc=$rc）"
[ "$rc" = 0 ] && [ "$n" -eq "$EXPECT" ] || { echo "❌ 发送未全绿 ⇒ 不盲目重试（#803）；原文 $SENT"; exit 1; }
echo "✓ 已发 $n 封；原文 = $SENT"
python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" \
	|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会从 $SENT 回填）"
