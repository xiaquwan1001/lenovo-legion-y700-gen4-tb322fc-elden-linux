#!/bin/bash
# SEND.sh —— novatek-nt36536 panel **v2**（4 枚，基线 v7.4-rc5 = fe6ff8d5d675c）投递脚本
#             v2 相对 v1：patches 2-4 加 `Fixes:` + `Cc: stable`，4/4 补「为何不搬进 drm_panel_enable()」的论证
#             **默认 dry-run**；真发必须显式 `--yes`。
#
# 现状（2026-12-01）：4 枚 + cover 全部备齐并过门禁（见 GATES.md）。
# 本脚本只做机械检查 + dry-run；真实发送 = `--yes`。投递口径（2026-12-01 现行）= **外发默认允许、发完报备**
# （`AGENTS.md` 上游发信条；2026-11-30 的「投递 hold」已被用户本人称为当时的夸大其词）。
#
# 收件人来源 = `scripts/get_maintainer.pl --no-git-fallback --no-rolestats` 在该基线树现查
#   （MAINTAINERS: DRM PANEL DRIVERS = Neil Armstrong (M), Jessica Zhang (R), dri-devel@;
#     DRM DRIVERS = David Airlie / Simona Vetter, dri-devel@）。LKML 为惯例补 CC，非 get_maintainer 输出。
# 用法：
#   bash SEND.sh            # dry-run（默认）
#   bash SEND.sh --dry-run  # 同上，显式写法
#   bash SEND.sh --yes      # 真发（先跑同一套检查）
set -uo pipefail
cd "$(dirname "$0")" || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	--dry-run) SEND=0 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --dry-run / --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

NPATCH=4   # 补丁枚数（Subject 里的 /4）
VER="v2"   # 期望 Subject 前缀 [PATCH v2 n/4]
EXPECT=5   # 文件枚数 = 0000 cover + 0001..0004

TO="Neil Armstrong <neil.armstrong@linaro.org>,Jessica Zhang <jesszhan0024@gmail.com>,dri-devel@lists.freedesktop.org"
CC="Maarten Lankhorst <maarten.lankhorst@linux.intel.com>,Maxime Ripard <mripard@kernel.org>"
CC="$CC,Thomas Zimmermann <tzimmermann@suse.de>,David Airlie <airlied@gmail.com>,Simona Vetter <simona@ffwll.ch>"
CC="$CC,linux-kernel@vger.kernel.org"

mapfile -t PATCHES < <(ls -1 ${VER}-000[0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：${EXPECT} 枚（cover + 4）"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（缺 $((EXPECT - ${#PATCHES[@]})) 枚）⇒ 不投。"
	[ "$SEND" = 1 ] && exit 1
	exit 3
fi

echo "== 2) 每枚的 Subject 前缀与 Signed-off-by"
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	i=$((i + 1))
	[ "$i" -eq 1 ] && continue   # 0000 cover 在 §3 单判
	n=$((i - 1))
	case "$subj" in
	"[PATCH ${VER} ${n}/${NPATCH}"*) ;;
	*)
		echo "❌ 第 $n 枚 Subject 前缀不是 [PATCH $VER $n/$NPATCH]"
		exit 1
		;;
	esac
	grep -q '^Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>$' "$p" \
		|| { echo "❌ $p 缺 Signed-off-by"; exit 1; }
done

echo "== 3) cover letter 主题 + AI 披露行"
grep -q "^Subject: \[PATCH ${VER} 0/4\] drm/panel: novatek-nt36536:" ${VER}-0000-cover-letter.patch \
	|| { echo "❌ cover Subject 不是 [PATCH 0/4] drm/panel: novatek-nt36536: …"; exit 1; }
grep -q 'AI-assistance disclosure' ${VER}-0000-cover-letter.patch \
	|| { echo "❌ cover 缺 AI 披露行"; exit 1; }

echo "== 4) mailinfo 解析（Subject/正文/补丁体完整）"
for p in "${PATCHES[@]}"; do
	timeout -k 5 60 git mailinfo "/tmp/n2-mi-msg" "/tmp/n2-mi-patch" < "$p" >/dev/null 2>&1 \
		|| { echo "❌ mailinfo 失败：$p"; exit 1; }
	[ -s /tmp/n2-mi-msg ] || { echo "❌ mailinfo 空 commit message：$p"; exit 1; }
done
echo "  mailinfo OK（5/5）"

echo "== 5) 基线提示（本脚本不建树；复跑命令见 README.md §1 / GATES.md）"
echo "  期望空 v7.4-rc5 worktree + git am -4 全绿"

echo "== 6) SMTP 密码可取（PITFALLS #803：锁着时 send-email 会静默不发）"
# 2026-12-04：判据改为问 git credential 链（首位 helper 读 ~/.config/pi-auto/tokens.env），不再要求桌面登录
if ! pi-smtp-check; then
	echo "❌ 取不到 SMTP 密码 ⇒ 跑 pi-cred sync --apply（或登录桌面解锁 keyring）"
	[ "$SEND" = 1 ] && exit 1
fi

CMD=(git send-email --confirm=never --no-annotate --suppress-from --to="$TO" --cc="$CC" "${PATCHES[@]}")

echo "== 7) dry-run"
timeout -k 10 300 "${CMD[@]}" --dry-run || { echo "❌ dry-run 失败"; exit 1; }
if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过（5 封：1 cover + 4 patch）。本脚本**不会**自己决定放行。"
	echo "  真发：bash SEND.sh --yes   ——投递口径（2026-12-01 现行）= 外发默认允许、发完报备"
	exit 0
fi

echo "== 8) 真发"
mkdir -p logs
timeout -k 10 600 "${CMD[@]}" | tee "logs/sent-$(date +%Y%m%d-%H%M%S).txt"
echo
echo "→ 发完：① 写 SENT.md（MID + 收件人）② 用 scripts/lore-fetch-raw.py 复核 dri-devel ③ 不改 TASKS"
