#!/bin/bash
# SEND.sh —— elden-dts-v13-20261209（B21 板 DTS v13：&iris okay）投递脚本。
#
# 契约 = ../SEND-TEMPLATE.sh（`send <patch> <to> <cc> <tag>` 形态），按本系列的实际情况落三处：
#   · 计划投递日 = **2026-12-21**；本轮（12-09）只做备件与门禁，**不实发**。
#   · 门 0/1/2 只在 `--yes` 真发时硬拦；dry-run 打印三门状态后继续（否则 r68 无 receipt/无批准时
#     连 dry-run 都跑不起来，模板那侧 v10-delta/tplg 两个先例同样是这个落法）。
#   · `--dry-run` 不带凭据依赖：keyring/SMTP 预检只在 `--yes` 分支要求（#803）。
#
# 三道硬门（真发缺一不可，红即 exit 1，不许绕过）：
#   门 0 preflight receipt：`scripts/send-preflight.sh --series patches/upstream/elden-dts-v13-20261209
#        --base ca0eb21c2777 --send-sh $PWD/SEND.sh` ⇒ 有 PREFLIGHT_OK 行、全文无 `VERDICT: FAIL`、
#        距今 < 24 h（★所以 receipt 必须**发信当天**重跑）。
#   门 1 用户二次核对：`scripts/send-approval.sh --status` rc=0（approved + 内容指纹一致）。
#        先 `--request` 生成申请单呈用户，用户 `--approve` 后才可能有 approved 行。
#   门 2 频率：`scripts/send-rate.py`（每人域 / 每列表 / 每系列族 每天 ≤1 投，UTC 日界；PITFALLS #847）。
#
# 基线 = ca0eb21c2777（qcom for-next 上 v10 2/2 的 applied 件）。基线不可回落 mainline：
# 板文件在 mainline 里不存在 ⇒ 见 BASELINE.tsv 与 README.md §2。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES="elden-dts-v13-20261209"                       # ← 目录 basename，用于定位 receipt
REPO=$(git rev-parse --show-toplevel) || exit 1
BASE=ca0eb21c2777
EXPECT=1
PATCH_1=v13-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-and-use-upstream-gmu.patch

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 只接受 --dry-run / --yes；不带参数 = dry-run"; exit 1 ;;
	esac
done

# 收件面 = 基线树 scripts/get_maintainer.pl 现算（README.md §3，存档 logs/elden-dts-v13-r68-01/02-*）。
TO="andersson@kernel.org,konradybcio@kernel.org"
CC="robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org"
FROM="Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>"

# ---- 门 0：preflight receipt（缺件/过期/有 FAIL ⇒ 真发拒）----
gate_preflight() {
	local line receipt ts age
	line=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
	[ -n "$line" ] || { echo "  门 0：无 PREFLIGHT_OK receipt ⇒ 先跑 scripts/send-preflight.sh --series patches/upstream/$SERIES --base $BASE --send-sh $PWD/SEND.sh"; return 1; }
	receipt=$(echo "$line" | awk '{print $3}')
	if grep -q 'VERDICT: FAIL' "$receipt"; then echo "  门 0：receipt 有 VERDICT: FAIL ⇒ 拒发（$receipt）"; return 1; fi
	ts=$(echo "$line" | awk '{print $4}')			# YYYYmmddTHHMMSSZ
	age=$(( $(date -u +%s) - $(date -u -d "${ts:0:8} ${ts:9:2}:${ts:11:2}:${ts:13:2}" +%s) ))
	[ "$age" -lt 86400 ] || { echo "  门 0：receipt 超过 24 h（age=${age}s，$receipt）⇒ 发信当天重跑"; return 1; }
	echo "  门 0：preflight receipt 绿且新鲜（$receipt，age=${age}s）"
}

# ---- 门 1：用户二次核对批准 ----
gate_approval() {
	local out rc
	[ -f "$REPO/scripts/send-approval.sh" ] || { echo "  门 1：缺 send-approval.sh ⇒ 拒发"; return 1; }
	out=$(bash "$REPO/scripts/send-approval.sh" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); rc=$?
	if [ "$rc" -ne 0 ]; then
		echo "  门 1：未获用户二次核对批准（rc=$rc）"
		printf '%s\n' "$out" | sed 's/^/    /'
		echo "    先申请：scripts/send-approval.sh --request --series patches/upstream/$SERIES --send-sh $PWD/SEND.sh"
		echo "    用户核对申请单后：scripts/send-approval.sh --approve --series patches/upstream/$SERIES --by <user>"
		return 1
	fi
	echo "  门 1：已批准且内容未变（$(printf '%s\n' "$out" | grep '^fingerprint:' | head -1)）"
}

# ---- 门 2：频率（send-rate.py；--date 默认当天 UTC）----
RATE_OUT=$(python3 "$REPO/scripts/send-rate.py" --check --to "$TO" --cc "$CC" --series "$SERIES" 2>&1); G2=$?
echo "== 0) 门 0/1/2"
G0=0; gate_preflight || G0=1
G1=0; gate_approval || G1=1
if [ "$G2" -ne 0 ]; then echo "  门 2：频率门拒（rc=$G2）"; printf '%s\n' "$RATE_OUT" | sed 's/^/    /'
else echo "  门 2：判定日 $(date -u +%F) 无同域/同列表/同族重复"; fi
if [ "$SEND" = 1 ] && { [ "$G0" -ne 0 ] || [ "$G1" -ne 0 ] || [ "$G2" -ne 0 ]; }; then
	echo "❌ 真发需门 0/1/2 全绿 ⇒ 拒发（不许改日期参数、不许 --override-reason、不许跳门）"; exit 1
fi

echo "== 1) 件数 / 形状（1 枚，无 cover）"
mapfile -t PATCHES < <(ls -1 v13-00*.patch 2>/dev/null | sort)
[ "${#PATCHES[@]}" -eq "$EXPECT" ] || { echo "❌ 期望 $EXPECT 枚，实际 ${#PATCHES[@]}"; exit 1; }
# 防重投：SENT.md 的 MID 栏一旦填了真 Message-ID（`<2026…>`）就说明本系列已投出
if grep -qE 'MID.*<2026[0-9]{2}[0-9]{4}[0-9]{2}\.' SENT.md 2>/dev/null; then
	echo "❌ SENT.md 已填 MID ⇒ 本系列已投递，禁止重投（要重投请新目录 + 新系列名）"; exit 1
fi
[ -f "$PATCH_1" ] || { echo "❌ 缺 $PATCH_1"; exit 1; }

echo "== 2) 内容与签名断言"
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	grep -q '^From: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 From:"; exit 1; }
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" || { echo "❌ $p 缺 Signed-off-by"; exit 1; }
	[ "$(grep -c '^diff --git' "$p")" -eq 1 ] || { echo "❌ $p 改了多个文件"; exit 1; }
	grep -q '^diff --git a/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts b/' "$p" || { echo "❌ $p 未改目标板文件"; exit 1; }
	grep -q '^+&iris {$' "$p" || { echo "❌ $p 缺 &iris 节点"; exit 1; }
	# N5 = 板级零 diff：commit message 允许解释 gmu，但**新增行**里不许出现 gmu 改动
	grep -q '^+.*gmu' "$p" && { echo "❌ $p 新增了 gmu 相关行（N5 = 板级零 diff）"; exit 1; }
	LC_ALL=C grep -nP '[^\x00-\x7F]' "$p" >/dev/null && { echo "❌ $p 含非 ASCII"; exit 1; }
done

send() { # send <patch> <to> <cc> <tag>
	local p=$1 to=$2 cc=$3 tag=$4
	local CMD=(git send-email --confirm=never --no-annotate --no-chain-reply-to --thread
		--from="$FROM" --to="$to" --cc="$cc" --suppress-cc=all --no-signed-off-cc
		--transfer-encoding=8bit "$p")
	mkdir -p logs
	local DRY=logs/dry-run-$tag.txt
	echo "== dry-run $tag"
	timeout -k 10 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败 $tag"; tail -20 "$DRY"; exit 1; }
	grep -E '^(Subject|Message-ID|RCPT TO)' "$DRY" | sed 's/^/  /'
	# Subject N/M 断言（PITFALLS #812）：本封必须带 [PATCH … n/m]，m = 系列总枚数
	local nm total
	nm=$(grep -oP '^Subject: \[PATCH[^\]]*\]' "$DRY" | head -1)
	[ -n "$nm" ] || { echo "❌ $tag Subject 缺 [PATCH …] 标注（#812）"; exit 1; }
	total=$(ls -1 v13-00*.patch | wc -l)
	case "$nm" in
		*"/$total]") : ;;
		*) echo "❌ $tag Subject 编号与系列枚数不符：$nm（共 $total 枚）（#812）"; exit 1 ;;
	esac
	echo "  Subject 编号 ✓ $nm"
	if [ "$SEND" = 0 ]; then echo "  (dry-run only；真发：bash SEND.sh --yes)"; return 0; fi
	echo "== precheck（凭据 #803）"
	[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
	timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' \
		|| { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需用户解锁桌面会话后跑 $PWD/SEND.sh --yes"; exit 1; }
	echo "  keyring 可取 ✓"
	local SENT=logs/sent-$tag-$(date -u +%Y%m%dT%H%M%SZ).txt
	timeout -k 10 900 "${CMD[@]}" > "$SENT" 2>&1
	local rc=$? n
	tail -6 "$SENT"
	n=$(grep -c 'Result: 250' "$SENT" || true)
	echo "  $tag Result:250 × $n（期望 1）rc=$rc 原文=$SENT"
	[ "$rc" = 0 ] && [ "$n" -eq 1 ] || { echo "❌ $tag 发送未绿 ⇒ 不要盲目重试（#803），报告原文"; exit 1; }
	python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" >/dev/null 2>&1 \
		|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会从 $SENT 回填）"
	echo "  ✓ 已发：MID 只认 $SENT 的 stdout ⇒ 回填 SENT.md 的 MID 栏（回填后本脚本即拒绝重跑）"
}

# ---- 逐封发送（1 枚；文件名写死，不用变量，方便 grep/审计「send <patch>」面）----
send v13-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-and-use-upstream-gmu.patch "$TO" "$CC" v13-0001-iris-okay
echo "== 结束（SEND=$SEND）"
