#!/bin/bash
# SEND.sh — NT36536 / novatek-nvt-ts 扩展系列（G-E3）投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 现状（2026-12-01）：**只有前 2 枚备好**（bus ops 抽象 + core 拆分），SPI 传输 / NT36536 变体 /
# no-flash 固件下载三枚**还没写**（见 README.md §2）⇒ 本脚本默认会以「系列不完整」拒绝 dry-run 之外的任何动作。
# 口径来源：reports/novatek-touch-upstream-prep-20261201.md（先例审计）、TASKS/UPSTREAM.md G-E3。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="linux-input@vger.kernel.org"
CC="hansg@kernel.org,phone-devel@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
# 若正文沿用了 2023/2024 系列的 SPI/固件思路，必须补上这两位（诚实署名，见 README §3 第 5 条）
CC_EXTRA="konrad.dybcio@oss.qualcomm.com,kholk11@gmail.com,gchan9527@gmail.com"
EXPECT=7   # 目标系列共 7 枚：1 bus-ops + 2 core 拆分 + 3 SPI 总线 + 4 binding(SPI) + 5 NT36536 解码 + 6 binding(compatible) + 7 no-flash 固件下载（见 README §2）

mapfile -t PATCHES < <(ls -1 000[0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：${EXPECT} 枚"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（缺 $((EXPECT - ${#PATCHES[@]})) 枚：no-flash 固件下载；等 linux-input 对固件问信的回答，见 README §2 与 SENT.md §10）⇒ 不投。"
	echo "   补齐顺序与判据见 README.md §2；固件那枚还要先解决可再分发性（README §2 第 5 行）。"
	[ "$SEND" = 1 ] && exit 1
	exit 3
fi

echo "== 2) 每枚的 Subject 与前缀"
i=0
for p in "${PATCHES[@]}"; do
	i=$((i + 1))
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$subj" in
	"[PATCH ${i}/"*) ;;
	*)
		echo "❌ 第 $i 枚 Subject 前缀不是 [PATCH $i/$EXPECT]"
		exit 1
		;;
	esac
done

echo "== 3) 基底与可应用性（要求空 7.4-rc5 worktree，见 README §1 命令）"
echo "  （本脚本不自动建 worktree：请按 README.md §1 的 4 条命令在 /tmp/nvt-check 里复跑并贴日志）"

echo "== 4) keyring 未锁（PITFALLS #803：锁着时 send-email 会静默不发）"
if ! loginctl list-sessions --no-legend 2>/dev/null | grep -qv greeter; then
	echo "❌ 只有 greeter 会话 ⇒ login keyring 可能锁着；先让用户登录解锁（无用户会话时不要发）"
	[ "$SEND" = 1 ] && exit 1
fi

echo "== 5) 发信（TO=$TO）"
if [ "$SEND" = 0 ]; then
	echo "[dry-run] git send-email --dry-run --to=$TO --cc=$CC --cc=$CC_EXTRA ${PATCHES[*]}"
	exit 0
fi
git send-email --to="$TO" --cc="$CC" --cc="$CC_EXTRA" "${PATCHES[@]}"
