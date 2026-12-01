#!/bin/bash
# SEND.sh —— aw88461 v3（G-E1 第三轮）投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 背景：v1（2026-11-30T23:28）5 条 sashiko 评审 → v2（2026-12-01T07:47，cover MID
# `<20261130234745.1063224-1-xiaqinghuan@mail.ustc.edu.cn>`，patchwork 15039558/15039559 = new）。
# v2 之后 patchwork 又挂来 1 条 sashiko `[Medium]`（`15039559` 的 comments，2026-11-30T23:57Z）：
# `aw88461_down()` 没有清 TXEN、也没有把 VOLUME 复位到 1023。**核到代码成立**（stop() 任一步失败
# 进 down() 时，这三件正是没做完的）⇒ v3 只改这一处 + changelog，patch 1 与 v2 逐字节相同。
#
# 通道 = USTC smtp（Message-ID 逐字保真；技能 `upstream-mail-ustc`）。
# 用法：
#   bash SEND.sh          # dry-run（静态检查 + `git send-email --dry-run`）
#   bash SEND.sh --yes    # 真发
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

TO="broonie@kernel.org"
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,wangweidong.a@awinic.com,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,alsa-devel@alsa-project.org,linux-kernel@vger.kernel.org"
PREV="../aw88461-20261201-v2"
mapfile -t PATCHES < <(ls -1 000*.patch | sort)

echo "== 1) 件数/Subject（必须是 v3 编号）"
[ "${#PATCHES[@]}" -eq 3 ] || { echo "❌ 期望 3 封（cover + 2），实际 ${#PATCHES[@]}"; exit 1; }
i=0
for p in "${PATCHES[@]}"; do
	subj=$(sed -n 's/^Subject: //p' "$p" | head -1)
	echo "  $p → $subj"
	case "$i" in
	0) case "$subj" in "[PATCH v3 0/2] "*) ;; *) echo "❌ cover Subject 不对"; exit 1 ;; esac ;;
	1) case "$subj" in "[PATCH v3 1/2] "*) ;; *) echo "❌ 1/2 Subject 不对"; exit 1 ;; esac ;;
	2) case "$subj" in "[PATCH v3 2/2] "*) ;; *) echo "❌ 2/2 Subject 不对"; exit 1 ;; esac ;;
	esac
	i=$((i+1))
done

echo "== 2) binding 枚与 v2 逐字节同内容（v3 不碰 binding）"
# 只比**内容**：`index` 行的缩写长度随 format-patch 配置变、文末 `-- 2.x` 签名是 format-patch 加的，
# 两者都不进上游树 ⇒ 归一化后逐字节比。
norm() { awk '/^diff --git/{f=1} f' "$1" | grep -v '^index ' | sed -e '/^-- $/,$d'; }
norm "$PREV"/0001-*.patch > /tmp/aw88461-prev-0001.diff || { echo "❌ 取 v2 0001 失败"; exit 1; }
norm 0001-*.patch > /tmp/aw88461-v3-0001.diff
cmp -s /tmp/aw88461-prev-0001.diff /tmp/aw88461-v3-0001.diff || { echo "❌ binding 内容与 v2 不一致"; diff -u /tmp/aw88461-prev-0001.diff /tmp/aw88461-v3-0001.diff | head -10; exit 1; }
echo "  binding 内容与 v2 逐字节相同（忽略 index 缩写/文末签名）✓"

echo "== 3) 相对 v2 只多了 down() 的 park 三行 + 注释（Kconfig/Makefile 段不动）"
# seg <文件名片段> <patch> —— 只取该文件那一段（每遇 `diff --git` 重新判定）
seg() { awk -v f="$1" '/^diff --git/{on=($0 ~ f); next} on' "$2"; }
for f in Kconfig Makefile; do
	a=$(seg "$f" "$PREV"/0002-*.patch | grep -cE '^[+-][^+-]')
	b=$(seg "$f" 0002-*.patch | grep -cE '^[+-][^+-]')
	[ "$a" = "$b" ] || { echo "❌ $f 变更行数变了（v2 $a → v3 $b）"; exit 1; }
	echo "  $f 变更行 $a 未变 ✓"
done
grep -qP '^\+\tif \(regmap_update_bits\(map, AW88461_SYSCTRL, AW88461_TXEN, 0\)\)$' 0002-*.patch || { echo "❌ 缺 TXEN 清零"; exit 1; }
grep -qP '^\+\tif \(regmap_update_bits\(map, AW88461_SYSCTRL2, AW88461_VOLUME, 1023\)\)$' 0002-*.patch || { echo "❌ 缺 VOLUME 复位"; exit 1; }
echo "  down() 新增 TXEN 清零 + VOLUME=1023 ✓"

echo "== 4) cover 是新线程 + 含 Changes in v3 + 收件人含 linux-sound"
grep -qE '^(In-Reply-To|References):' 0000-cover-letter.patch && { echo "❌ cover 带线程头"; exit 1; }
grep -q '^Changes in v3:' 0000-cover-letter.patch || { echo "❌ cover 缺 Changes in v3"; exit 1; }
case "$CC" in *linux-sound@vger.kernel.org*) echo "  CC 含 linux-sound ✓" ;; *) echo "❌ CC 缺 linux-sound"; exit 1 ;; esac

echo "== 5) AI 披露（cover 在正文内；每枚在 tearline 之下）"
grep -q 'AI-assistance disclosure' 0000-cover-letter.patch || { echo "❌ cover 缺披露"; exit 1; }
echo "  cover 披露 ✓"
for p in "${PATCHES[@]:1}"; do
	t=$(grep -n '^---$' "$p" | head -1 | cut -d: -f1)
	d=$(grep -n 'AI-assistance disclosure' "$p" | head -1 | cut -d: -f1)
	[ -n "$d" ] && [ "$d" -gt "$t" ] || { echo "❌ $p 缺 tearline 下的披露（tearline ${t:-无}, 命中 ${d:-无}）"; exit 1; }
	echo "  $(basename "$p") 披露 @ $d > tearline $t ✓"
done

echo "== 6) mailinfo 解析"
for p in "${PATCHES[@]}"; do
	timeout -k 5 30 git mailinfo /tmp/mi-msg /tmp/mi-patch < "$p" >/dev/null 2>&1 || { echo "❌ mailinfo 失败：$p"; exit 1; }
done
echo "  3/3 OK"

echo "== 7) 纯 ASCII（补丁头/正文）"
for p in "${PATCHES[@]}"; do
	LC_ALL=C grep -qP '[^\x00-\x7F]' "$p" && { echo "❌ 非 ASCII：$p"; exit 1; }
done
echo "  全 ASCII ✓"

echo "== 8) smtp 配置 + keyring 未锁（PITFALLS #803）"
smtp=$(git config --get sendemail.smtpserver || true)
user=$(git config --get sendemail.smtpuser || true)
echo "  sendemail.smtpserver=${smtp:-<未设>} smtpuser=${user:-<未设>}"
[ -n "$smtp" ] || { echo "❌ 未配置 sendemail.*（见技能 upstream-mail-ustc）"; exit 1; }
if ! timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' 2>/dev/null; then
	echo "❌ keyring 取不到 SMTP 密码（#803：无人值守时会静默失败）⇒ 等用户登录会话再发"; exit 1
fi
echo "  keyring 可取 ✓"

CMD=(git send-email --confirm=never --no-annotate --to="$TO" --cc="$CC" "${PATCHES[@]}")
echo "== 9) dry-run"
mkdir -p logs
DRY=logs/dry-run-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败（$DRY）"; tail -20 "$DRY"; exit 1; }
grep -E '^(RCPT TO|Subject|Message-ID):' "$DRY" | sed 's/^/  /' | head -20
grep -q 'RCPT TO:<linux-sound@vger.kernel.org>' "$DRY" || { echo "❌ 收件人缺 linux-sound"; exit 1; }
echo "  linux-sound 在收件人里 ✓（日志 $DRY）"

if [ "$SEND" = 0 ]; then
	echo
	echo "ℹ dry-run 通过。真发：bash SEND.sh --yes"
	exit 0
fi

echo "== 10) 真发"
SENT=logs/sent-$(date +%Y%m%d-%H%M%S).txt
timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
rc=$?
tail -12 "$SENT"
n=$(grep -c 'Result: 250' "$SENT" || true)
echo "  封数（Result 行）= $n"
[ "$rc" = 0 ] && [ "$n" -eq 3 ] || { echo "❌ 发送未全绿（rc=$rc, 250=$n）⇒ 不要重试，按 #803 排查并报备"; exit 1; }
echo
echo "→ 发完：① 记 out/mail-20261201/SENT.md（v3 cover MID + 每封 Result）② patchwork/lore 复核"
echo "  ③ 更新 TASKS/UPSTREAM.md G-E1 与 reports/aw88461-upstream-prep-20261201.md"
