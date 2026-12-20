#!/bin/bash
# SEND.sh —— WCN7861 Bluetooth **v3** 2 枚（binding + hci_qca），基线 Linux 7.4-rc5（fe6ff8d5d675c）。
# v3 变更：1/2 的 Subject 加 "Bluetooth: " 前缀（CI SubjectPrefix），cover 注明 MAINTAINERS 由既有条目覆盖；
#   两枚的 diff 与 v2 逐字节相同（只改 Subject/版本行）。
# 契约 = ../SEND-TEMPLATE.sh：门 0 = preflight receipt（存在、无 VERDICT: FAIL、< 24 h）；
#   门 1 = send-approval --status rc=0（用户二次核对 approved + 内容指纹一致）。
#   两门只在 --yes 真发时硬拦；dry-run 只打印状态。
# 收件人来源 = 基线树 `scripts/get_maintainer.pl --no-git-fallback --no-rolestats`（逐路径现查）：
#   hci_qca.c ⇒ Bartosz Golaszewski / Marcel Holtmann / Luiz Augusto von Dentz + linux-bluetooth + linux-arm-msm；
#   bindings/net/bluetooth/ ⇒ Marcel / Luiz / Rob Herring / Krzysztof Kozlowski / Conor Dooley + devicetree。
#   LKML 按惯例补 Cc（非 get_maintainer 输出）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES=$(basename "$PWD")
REPO=$(git rev-parse --show-toplevel) || exit 1
VER=""
NPATCH=2
EXPECT=3          # cover + 2

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 只接受 --dry-run / --yes（不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="Marcel Holtmann <marcel@holtmann.org>,Luiz Augusto von Dentz <luiz.dentz@gmail.com>,linux-bluetooth@vger.kernel.org"
CC="Bartosz Golaszewski <brgl@kernel.org>,Rob Herring <robh@kernel.org>"
CC="$CC,Krzysztof Kozlowski <krzk+dt@kernel.org>,Conor Dooley <conor+dt@kernel.org>"
CC="$CC,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org"

gate_preflight() {
	local line receipt ts age
	line=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
	[ -n "$line" ] || { echo "  门 0：无 PREFLIGHT_OK receipt（先跑 scripts/send-preflight.sh --name $SERIES ...）"; return 1; }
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
# 门 2（2026-12-05 加）：发信频率——同一天不给同一域/列表/系列族发第二版。
# 事故原文（Marcel Holtmann）：“v1 was sent three hours before… you send too many versions the same day”。
RATE_OUT=$(python3 "$REPO/scripts/send-rate.py" --check --from-send-sh "$PWD/SEND.sh" 2>&1); G2=$?
if [ "$G2" -ne 0 ]; then echo "  门 2：频率门拒（rc=$G2）"; printf '%s\n' "$RATE_OUT" | sed 's/^/    /'; else echo "  门 2：今日无同域/同列表/同族重复"; fi
if [ "$SEND" = 1 ] && { [ "$G0" -ne 0 ] || [ "$G1" -ne 0 ] || [ "$G2" -ne 0 ]; }; then echo "❌ 真发需门 0/1/2 全绿 ⇒ 拒发"; exit 1; fi

mapfile -t PATCHES < <(ls -1 000[0-9]-*.patch 2>/dev/null | sort)
echo "== 1) 件数 ${#PATCHES[@]}/${EXPECT}"
[ "${#PATCHES[@]}" -eq "$EXPECT" ] || { echo "❌ 系列不完整"; [ "$SEND" = 1 ] && exit 1; exit 3; }

echo "== 2) Subject 编号 + Signed-off-by"
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	i=$((i + 1)); [ "$i" -eq 1 ] && continue
	n=$((i - 1))
	case "$subj" in "[PATCH ${n}/${NPATCH}"*|"[PATCH v2 ${n}/${NPATCH}"*|"[PATCH v3 ${n}/${NPATCH}"*) ;; *) echo "❌ 第 $n 枚 Subject 前缀不是 [PATCH [v2 ]$n/$NPATCH]"; exit 1 ;; esac
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 Signed-off-by"; exit 1; }
done

echo "== 3) cover 主题 + AI 披露"
grep -qE '^Subject: \[PATCH( v2| v3)? 0/2\] Bluetooth: qca: add WCN7861 support$' 0000-cover-letter.patch || { echo "❌ cover Subject 不符"; exit 1; }
grep -q 'AI-assistance disclosure' 0000-cover-letter.patch || { echo "❌ cover 缺 AI 披露"; exit 1; }

echo "== 4) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo /tmp/wcn-mi-msg /tmp/wcn-mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/wcn-mi-msg ] || { echo "❌ mailinfo 空 message：$p"; exit 1; }
done
echo "  mailinfo OK（${#PATCHES[@]}/${EXPECT}）"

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
grep -cE '^Subject: \[PATCH' "$DRY" | sed 's/^/  Subject 行数: /'
grep -E '^(Subject|RCPT TO)' "$DRY" | sed 's/^/  /'
if [ "$SEND" = 0 ]; then echo "ℹ dry-run 通过（$EXPECT 封）。真发：bash SEND.sh --yes"; exit 0; fi

echo "== 7) 真发（$EXPECT 封）"
SENT="logs/sent-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 10 600 "${CMD[@]}" > "$SENT" 2>&1
rc=$?; tail -8 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $n（期望 $EXPECT，rc=$rc）"
[ "$rc" = 0 ] && [ "$n" -eq "$EXPECT" ] || { echo "❌ 发送未全绿 ⇒ 不盲目重试（#803）；原文 $SENT"; exit 1; }
echo "✓ 已发 $n 封；原文 = $SENT"
# 发完记频率台账（幂等；漏记也能被 preflight G8 的 --backfill 从日志补回）
python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" \
	|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会从 $SENT 回填）"
