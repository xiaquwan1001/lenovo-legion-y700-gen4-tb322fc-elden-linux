#!/bin/bash
# SEND.sh —— linux-firmware：SM8750 / Lenovo Legion Y700 Gen4（TB322FC）AudioReach tplg。
#
# 契约 = ../SEND-TEMPLATE.sh，但**三处按 linux-firmware 的实际形态落地**（不是内核补丁）：
#   门 0 = preflight receipt（存在、无 VERDICT: FAIL、< 24 h）。基线树 = `/tmp/lf-baseline`
#          （= 上游 main 的 WHENCE 快照，2026-12-09 09:5x CST 由
#          `curl https://git.kernel.org/…/plain/WHENCE?h=main` 取到，545658 B），
#          因为本系列只改 WHENCE + 加一个二进制，不存在内核树可套。
#   门 1 = send-approval --status rc=0（用户二次核对 approved + 内容指纹一致）。
#   门 2 = 频率门（#847：同一 UTC 日同一域/列表/系列族只投一次）。
#   三门只在 --yes 真发时硬拦；dry-run 只打印状态。
# 收件人：linux-firmware@kernel.org（唯一入口，见上游 README.md §Submission paths:
#   "send a git binary diff to linux-firmware@kernel.org"）；
#   Cc = Srinivas Kandagatla（audioreach-topology 的 qcom 侧维护者，本文件的上游源作者）+ linux-arm-msm。
# 载荷 sha256 = c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42（18236 B）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES=$(basename "$PWD")
REPO=$(git rev-parse --show-toplevel) || exit 1
NPATCH=1
EXPECT=1
PAYLOAD_SHA=c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42
BASELINE_TREE=${LF_BASELINE_TREE:-/tmp/lf-baseline}

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 只接受 --dry-run / --yes（不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="linux-firmware@kernel.org"
CC="Srinivas Kandagatla <srinivas.kandagatla@oss.qualcomm.com>,linux-arm-msm@vger.kernel.org"

gate_preflight() {
	local line receipt ts age
	line=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
	[ -n "$line" ] || { echo "  门 0：无 PREFLIGHT_OK receipt（先跑 scripts/send-preflight.sh --series patches/upstream/$SERIES --tree $BASELINE_TREE --send-sh $PWD/SEND.sh）"; return 1; }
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
echo "== 1) 件数 ${#PATCHES[@]}/$EXPECT"
[ "${#PATCHES[@]}" -eq "$EXPECT" ] || { echo "❌ 系列不完整"; [ "$SEND" = 1 ] && exit 1; exit 3; }

echo "== 2) Subject + Signed-off-by + From"
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 Signed-off-by"; exit 1; }
	grep -q '^From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 From:"; exit 1; }
done

echo "== 3) 内容断言（只许 WHENCE + 一件二进制）"
# 注：本补丁带 GIT binary patch，`git apply --stat/--numstat` 对它报 0 files（实测），
# 所以路径从 `diff --git` 头解，应用与产物用 §3 末的端到端校验。
files=$(grep '^diff --git' "${PATCHES[0]}" | sed 's|^diff --git a/[^ ]* b/||' | sort)
[ "$(printf '%s\n' "$files" | grep -vc '^$')" -eq 2 ] || { echo "❌ 改动文件数不是 2：$files"; exit 1; }
printf '%s\n' "$files" | grep -qx 'WHENCE' || { echo "❌ 缺 WHENCE 改动"; exit 1; }
printf '%s\n' "$files" | grep -qx 'qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin' || { echo "❌ 缺载荷文件"; exit 1; }
grep -q '^+File: qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin$' "${PATCHES[@]}" || { echo "❌ WHENCE 缺 File:"; exit 1; }
grep -q '^+Link: qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin -> LENOVO/TB322FC/audioreach-tplg.bin$' "${PATCHES[@]}" || { echo "❌ WHENCE 缺 Link:"; exit 1; }
grep -q '^GIT binary patch$' "${PATCHES[@]}" || { echo "❌ 补丁里没有二进制 diff（format-patch 少了 --binary）"; exit 1; }
# 端到端：把补丁应用到基线树副本，产物 sha256 必须等于设备件
TMPT=$(mktemp -d); trap 'rm -rf "$TMPT"' EXIT
cp -a "$BASELINE_TREE/WHENCE" "$TMPT/WHENCE" 2>/dev/null || { echo "❌ 基线树缺 WHENCE：$BASELINE_TREE"; exit 1; }
cp "$PWD/${PATCHES[0]}" "$TMPT/p.patch"
( cd "$TMPT" && git init -q . && git apply p.patch ) || { echo "❌ 补丁打不到基线 WHENCE 上"; exit 1; }
got=$(sha256sum "$TMPT/qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin" 2>/dev/null | awk '{print $1}')
[ "$got" = "$PAYLOAD_SHA" ] || { echo "❌ 应用后载荷 sha256=$got ≠ $PAYLOAD_SHA"; exit 1; }
echo "  应用后 sha256 = $got（= 设备件）"

echo "== 4) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo /tmp/lf-mi-msg /tmp/lf-mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/lf-mi-msg ] || { echo "❌ mailinfo 空 message：$p"; exit 1; }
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
