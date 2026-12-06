#!/bin/bash
# SEND.sh —— elden DTS v10 2/2 delta 备料投递脚本（**默认只做本地检查**；真发需显式 --send）
#
# 系列 = cover + 1 枚 delta 补丁（相对已 applied 的 ca0eb21c2777 状态）。
# 用法：
#   bash SEND.sh              # 本地检查（不连 SMTP）
#   bash SEND.sh --dry-run    # 追加 `git send-email --dry-run`
#   bash SEND.sh --send       # 真发（须先过 send-approval --request/--approve + preflight）
#
# ★ 2026-12-05 本轮状态 = 只备料：--send 分支不允许执行（见 README「未发声明」）。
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

echo "== 4) 无 SENT 件（本轮只备料）"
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

echo "== 6) 真发 —— 本目录处于「只备料」状态，禁止 --send"
echo "   流程：send-approval.sh --request --series . → 用户 --approve → send-preflight → 才允许重写本分支"
exit 99
