#!/bin/bash
# SEND.sh —— NT36536 / novatek-nvt-ts 扩展系列 **v5** 投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 现状（2026-12-02）：**7 枚全部备好**（bus ops 抽象 / core 拆分 / SPI 传输 / binding(SPI) /
# NT36536 解码 / binding(compatible) / no-flash 固件下载），基底 = torvalds 7.4-rc5 fe6ff8d5d675c。
# **v5（2026-12-02，版本号 v5）**：v4（2026-12-02T06:14Z 实发，7/7 `Result: 250`）原样七枚 +
#   两处 `cleanup.h` 写法清理（改动只在 3/7 与 7/7，其余五枚 hunk 逐字未变）。
#   依据 = sashiko 在 v4 线程上的两条 `[Low]`（key e367d4df44d6505e / 3ee99b41a9b247dc），
#   逐条判定与门禁原文见 reports/bot-lowrisk-fixes-20261202-b.md、本目录 README.md §2/§3。
#   旧代次 v3/v4 的 changelog 见 patches/upstream/nt36536-ts-20261201/SEND.sh 注释（本目录不复述）。
# 口径来源：reports/novatek-touch-upstream-prep-20261201.md（先例审计）、TASKS/UPSTREAM.md G-E3。
# 第 7 枚的写法依据 = Konrad Dybcio 2026-12-01T13:31:43Z 的裁决（方案 (b)：DT 里 firmware-name，
# blob 由用户/发行版自备）—— 原文与抓取记录见 reports/nt36536-ts-patch7-20261202.md。
#
# 契约 = patches/upstream/SEND-TEMPLATE.sh：
#   门 0 = `scripts/send-preflight.sh` 的 PREFLIGHT_OK receipt 存在、无 VERDICT: FAIL、< 24 h；
#   门 1 = `scripts/send-approval.sh --status` rc=0（用户二次核对 approved + 内容指纹一致）。
#   ★门 0/1 只在 `--yes` 真发时硬拦；dry-run 里只打印状态后继续（dry-run 不可能把信发出去）。
# 用法：bash SEND.sh          # dry-run（门 0/1 状态 + git send-email --dry-run）
#       bash SEND.sh --yes    # 真发（门 0/1 全绿才发）
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES=$(basename "$PWD")                    # = nt36536-ts-20261201-v5-20261202（preflight --name 与台账键）
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --dry-run / --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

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

TO="dmitry.torokhov@gmail.com,hansg@kernel.org"
# Cc = pristine v7.4-rc3 树 get_maintainer.pl 实查（driver + binding 两份路径，2026-12-02 现跑）
#      + 三位先例作者（沿用 2023/2024 系列 SPI/固件思路的诚实署名，见 README §3 第 5 条）
#      + konrad.dybcio（答复固件问题、本系列第 7 枚的写法依据）
CC="linux-input@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
CC="$CC,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org"
CC="$CC,konrad.dybcio@oss.qualcomm.com,kholk11@gmail.com,gchan9527@gmail.com"
EXPECT=7
VER=5      # 系列版本：v5 = v4 已发后的 2 条 sashiko [Low]（cleanup.h 写法）处置（reports/bot-lowrisk-fixes-20261202-b.md）

mapfile -t PATCHES < <(ls -1 00[0-9][0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：$EXPECT 枚"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（已备 ${#PATCHES[@]} / 目标 $EXPECT）⇒ 不投。补齐顺序见 README §2"
	[ "$SEND" = 1 ] && exit 1
	exit 3
fi
i=0
for p in "${PATCHES[@]}"; do
	i=$((i + 1))
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$subj" in
	"[PATCH v${VER} ${i}/${EXPECT}]"*) ;;
	*) echo "❌ 第 $i 枚 Subject 前缀不是 [PATCH v$VER $i/$EXPECT]（PITFALLS #812）"; exit 1 ;;
	esac
done

FROM="Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>"
echo "== 2) 凭据/通道预检（#803；仅真发前硬拦）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
if [ "$SEND" = 1 ]; then
	timeout -k 5 20 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' \
		|| { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需解锁桌面会话"; exit 1; }
	echo "  keyring ✓  smtp=$(git config --get sendemail.smtpserver):$(git config --get sendemail.smtpserverport)"
fi

CMD=(git send-email --confirm=never --no-annotate --from="$FROM" --to="$TO" --cc="$CC" "${PATCHES[@]}")

echo "== 3) dry-run"
mkdir -p logs
DRY="logs/dry-run-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -cE '^Subject: \[PATCH' "$DRY" | sed 's/^/  Subject 行数: /'
grep -E '^(Subject|RCPT TO)' "$DRY" | head -20 | sed 's/^/  /'

if [ "$SEND" = 0 ]; then
	echo "==(dry-run only；真发加 --yes，需门 0/1 全绿)"
	exit 0
fi

echo "== 4) 真发（7 封，逐封 Result 断言）"
SENT="logs/sent-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 5 900 "${CMD[@]}" > "$SENT" 2>&1
rc=$?
tail -8 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $n（期望 $EXPECT，rc=$rc）"
[ "$rc" = 0 ] && [ "$n" -eq "$EXPECT" ] || { echo "❌ 发送未全绿 ⇒ 不要盲目重试（#803），报告原文 $SENT"; exit 1; }
echo "✓ 已发 $n 封；报文原文 = $SENT；台账由父代理写 out/mail-$(date -u +%Y%m%d)/SENT.md"
