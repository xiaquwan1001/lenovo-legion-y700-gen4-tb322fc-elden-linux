#!/bin/bash
# SEND.sh —— elden DTS v10 2/2 delta 备料投递脚本（**默认只做本地检查**；真发需显式 --send）
#
# 系列 = cover + 1 枚 delta 补丁（相对已 applied 的 ca0eb21c2777 状态）。
# 用法：
#   bash SEND.sh              # 本地检查（不连 SMTP）
#   bash SEND.sh --dry-run    # 追加 `git send-email --dry-run`
#   bash SEND.sh --send       # 真发（须先过 send-approval --request/--approve + preflight）
#
# ★ 2026-12-06：--send 分支已接真发三道门（preflight receipt / 用户批准 / 频率门）；发后本目录出现 SENT.md ⇒ 再次 --send 被第 4 节拦住（防重投）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
MODE=local
case "${1:-}" in
	--dry-run) MODE=dryrun ;;
	--send)    MODE=send ;;
	"")        ;;
	*) echo "用法: bash SEND.sh [--dry-run|--send]"; exit 2 ;;
esac

# 收件人沿用 v10（archive/topics/patches-upstream/elden-dts-v10-20261126/SEND.sh）的
# get_maintainer 结果（同子系统同维护者；本机 linux/ 树缺 get_maintainer.pl，未重算）。
TO="andersson@kernel.org,konradybcio@kernel.org"
CC="robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,devicetree@vger.kernel.org,linux-arm-msm@vger.kernel.org,linux-kernel@vger.kernel.org,abelvesa@kernel.org"

mapfile -t PATCHES < <(ls -1 *.patch | sort)

echo "== 1) 件数 / 形状（cover + 1 delta）"
[ "${#PATCHES[@]}" -eq 2 ] || { echo "❌ 期望 2 封（cover + 1），实际 ${#PATCHES[@]}"; exit 1; }
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p  →  $subj"
done
grep -q '^\[PATCH 1/1\]' <(sed -n 's/^Subject: //p' 0001-*.patch | head -1) \
	|| { echo "❌ delta 补丁不是 [PATCH 1/1] 形状"; exit 1; }

echo "== 2) delta 断言：只动 sm8750-lenovo-elden.dts，且就是 4 条 vin-supply + 注释"
grep -q '^diff --git a/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts b/' 0001-*.patch \
	|| { echo "❌ delta 未改目标文件"; exit 1; }
[ "$(grep -c '^diff --git' 0001-*.patch)" -eq 1 ] || { echo "❌ delta 改了多个文件"; exit 1; }
for s in vin12-supply vin34-supply vin5-supply vin7-supply; do
	grep -q "^+.*$s = <&wl2868c_vsys>;" 0001-*.patch || { echo "❌ 缺 $s"; exit 1; }
done
grep -q '^+.*vin6-supply' 0001-*.patch && { echo "❌ 不该有 vin6-supply"; exit 1; }

echo "== 3) cover 必含（why-now / 基线 sha / 测试 / AI 披露，无 changelog 墙）"
for pat in "ca0eb21c2777" "65f5541efa94" "for-next" "v7.4-rc3" "checkpatch" "dtbs_check" "LLM coding assistant"; do
	grep -qF "$pat" 0000-cover-letter.patch || { echo "❌ cover 缺「$pat」"; exit 1; }
done
[ "$(sed -n '/^Subject/,/^Qianhui Xu (1)/p' 0000-cover-letter.patch | wc -l)" -le 40 ] \
	|| { echo "❌ cover 正文超过一页"; exit 1; }

echo "== 4) 无 SENT 件（已发过则拒绝重跑 = 防重投）"
compgen -G "SENT*" >/dev/null && { echo "❌ 出现 SENT 件"; exit 1; }
compgen -G "sent/*" >/dev/null && { echo "❌ 出现 sent/ 件"; exit 1; }

echo "== 5) 行宽 / 非 ASCII"
for p in "${PATCHES[@]}"; do
	awk 'length > 998 {print FILENAME": 行过宽"; bad=1} END{exit bad?1:0}' "$p" || exit 1
	LC_ALL=C grep -nP '[^\x00-\x7F]' "$p" && { echo "❌ $p 含非 ASCII"; exit 1; }
done
echo "  全部 ≤998 且纯 ASCII ✅"

[ "$MODE" = local ] && { echo "== 本地检查结束（未发、未连 SMTP）"; exit 0; }

COMMON=(git send-email --confirm=never --no-annotate --no-chain-reply-to --thread
	--to="$TO" --cc="$CC" --suppress-cc=all --no-signed-off-cc
	--transfer-encoding=8bit)
mkdir -p logs
if [ "$MODE" = dryrun ]; then
	DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
	timeout -k 10 300 "${COMMON[@]}" --dry-run "${PATCHES[@]}" > "$DRY" 2>&1
	rc=$?
	grep -E '^(To|Cc|Subject|Message-ID|Result):' "$DRY" | sed 's/^/  /' | head -30
	echo "  send-email dry-run rc=$rc（日志 $DRY）"
	exit "$rc"
fi

echo "== 6) 真发门禁（preflight receipt → 用户二次核对批准 → 频率门）"
REPO=$(git rev-parse --show-toplevel) || { echo "❌ 不在 git 仓库内"; exit 1; }
SERIES=$(basename "$PWD")

# ---- 门 0：preflight receipt（缺件 / 有 FAIL / 超过 24 h ⇒ 拒发）----
PREFLIGHT_OK_LINE=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
[ -n "$PREFLIGHT_OK_LINE" ] || { echo "❌ 先跑 preflight：bash scripts/send-preflight.sh --series '$PWD' --send-sh '$PWD/SEND.sh'（无 PREFLIGHT_OK receipt）"; exit 1; }
RECEIPT=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $3}')
grep -q 'VERDICT: FAIL' "$RECEIPT" && { echo "❌ receipt 有 VERDICT: FAIL ⇒ 拒发（$RECEIPT）"; exit 1; }
TS=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $4}')
AGE=$(( $(date -u +%s) - $(date -u -d "${TS:0:8} ${TS:9:2}:${TS:11:2}:${TS:13:2}" +%s) ))
[ "$AGE" -lt 86400 ] || { echo "❌ receipt 超过 24 h（age=${AGE}s）⇒ 重跑 preflight"; exit 1; }
echo "  ✓ preflight receipt 绿且新鲜：$RECEIPT（age=${AGE}s）"

# ---- 门 1：用户二次核对批准（approved 行 + 内容指纹一致）----
APPROVAL_OUT=$(bash "$REPO/scripts/send-approval.sh" --status --series "$PWD" 2>&1); APPROVAL_RC=$?
if [ "$APPROVAL_RC" -ne 0 ]; then
	echo "❌ 未获用户二次核对批准（send-approval --status rc=$APPROVAL_RC）⇒ 拒发"
	printf '%s\n' "$APPROVAL_OUT" | sed 's/^/  /'
	exit 1
fi
echo "  ✓ 已批准且内容未变：$(printf '%s\n' "$APPROVAL_OUT" | grep '^fingerprint:' | head -1)"

# ---- 门 2：发信频率（每人域 / 每列表 / 每系列族 每天 ≤1）----
RATE_OUT=$(python3 "$REPO/scripts/send-rate.py" --check --from-send-sh "$PWD/SEND.sh" 2>&1); RATE_RC=$?
printf '%s\n' "$RATE_OUT" | sed 's/^/  /'
[ "$RATE_RC" -eq 0 ] || { echo "❌ 频率门拒（rc=$RATE_RC）⇒ 等下一个 UTC 日"; exit 1; }

# ---- 门 3：凭据（#803：keyring 取不到就停，不盲目重试）----
timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' \
	|| { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需解锁桌面会话后重跑"; exit 1; }
echo "  ✓ keyring 可取"

echo "== 7) 真发"
SENT=logs/sent-$(date +%Y%m%dT%H%M%SZ).txt
timeout -k 10 900 git send-email --confirm=never --no-annotate --no-chain-reply-to --thread \
	--to="$TO" --cc="$CC" --suppress-cc=all --no-signed-off-cc --transfer-encoding=8bit \
	"${PATCHES[@]}" > "$SENT" 2>&1
rc=$?
tail -8 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  Result:250 × $n（期望 2）rc=$rc 日志=$SENT"
[ "$rc" = 0 ] && [ "$n" -eq 2 ] || { echo "❌ 发送未绿 ⇒ 不要盲目重试（#803），报告原文"; exit 1; }
python3 "$REPO/scripts/send-rate.py" --record --from-log "$SENT" --series "$SERIES" >/dev/null 2>&1 \
	|| echo "  ⚠ 频率台账补记失败（下次 preflight G8 会从 $SENT 回填）"
echo "→ 发完：① 写 SENT.md（每封 MID + Result）② lore t.mbox.gz 复核 ③ 更新 TASKS/HUMAN.md H12 与 TASKS/next/T7.md"
