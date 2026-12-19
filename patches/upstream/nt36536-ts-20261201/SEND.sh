#!/bin/bash
# SEND.sh —— NT36536 / novatek-nvt-ts 扩展系列（G-E3）投递脚本（**默认 dry-run**；真发必须显式 `--yes`）
#
# 现状（2026-12-02）：**7 枚全部备好**（bus ops 抽象 / core 拆分 / SPI 传输 / binding(SPI) /
# NT36536 解码 / binding(compatible) / no-flash 固件下载）；每枚都过了 README §3 的四道门。
# **v2（同日）**：0002 在 probe 里补 `dev_set_drvdata()`——v1 删了 `i2c_set_clientdata()` 却没替身，
#   suspend/resume 的 `dev_get_drvdata()` 拿到 NULL（sashiko [High]），修法与证据见
#   archive/20261219-reports-old/nt36536-ts-v2-botfix-20261202.md。
# **v3（同日）**：v2 的机器人评审逐条定真伪后修 6 条真缺陷（0005/0007 为引入点），1 条误报只改注释；
#   逐条判定与门禁原文见 archive/20261219-reports-old/nt36536-ts-v3-bottriage-20261202.md；Subject 均 `[PATCH v3 N/7]`。
# **v3b（同日，版本号仍 v3）**：真机热插拔实测的三处缺陷修进同一批 —— 0003 改单枚全双工 SPI 读帧、
#   0002 reset GPIO 改 `_optional`、0007 trim 不匹配补 `dev_err`；供电两路判定不改代码。
#   门禁重跑日志 = patches/upstream/nt36536-ts-20261201/logs/v3b-gates-20261202/，
#   报告 = archive/20261219-reports-old/nt36536-ts-v3b-hardware-fixes-20261202.md。
# **v3c（同日，版本号仍 v3）**：0007 的分区载荷补上最后一字节（容器的长度字段 = 末字节的文件偏移，
#   少 1 字节时 boot loader 不启动自动拷贝，真机停在 auto-copy timeout）；门禁重跑日志 =
#   logs/v3c-gates-20261202/，真机自证与报告 = archive/20261219-reports-old/nt36536-ts-v3c-partition-length-20261202.md。
# **v4（同日，v3 发出后的机器人评审）**：sashiko 在 v3 线程上给 2 条 [Medium] —— ①「校验和偏移差一」判**误报**
#   （在跑的本地驱动 `novatek-nvt36xxx-spi.c` 就是 `sum(data[1..64])` 对 `data[65]`，逐字节等价；只把
#   `PACKET_SIZE` 109→108 对齐真实报文长度）；②「`ABS_MT_TOUCH_MAJOR` 无条件注册」判**成立**，改为
#   `nvt_ts_chip_data.reports_width` 门控（只有 NT36536 置 true）。报告 = archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md。
# 口径来源：archive/20261219-reports-old/novatek-touch-upstream-prep-20261201.md（先例审计）、TASKS/UPSTREAM.md G-E3。
# 第 7 枚的写法依据 = Konrad Dybcio 2026-12-01T13:31:43Z 的裁决（方案 (b)：DT 里 firmware-name，
# blob 由用户/发行版自备）—— 原文与抓取记录见 archive/20261219-reports-old/nt36536-ts-patch7-20261202.md。
#
# 契约 = patches/upstream/SEND-TEMPLATE.sh：
#   门 0 = `scripts/send-preflight.sh` 的 PREFLIGHT_OK receipt 存在、无 VERDICT: FAIL、< 24 h；
#   门 1 = `scripts/send-approval.sh --status` rc=0（用户二次核对 approved + 内容指纹一致）。
# 用法：bash SEND.sh          # dry-run（门 0/1 + git send-email --dry-run）
#       bash SEND.sh --yes    # 真发
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SERIES="nt36536-ts-20261201"                 # = 本目录 basename（preflight --name 与台账键都用它）
REPO=$(git rev-parse --show-toplevel) || exit 1

SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 不认识的参数：$arg（只接受 --yes；不带参数 = dry-run）"; exit 1 ;;
	esac
done

# ---- 门 0：preflight receipt（缺件/过期/有 FAIL ⇒ 拒发）----
PREFLIGHT_OK_LINE=$(grep -h "^PREFLIGHT_OK $SERIES " "$REPO"/reports/artifacts/send-preflight/"$SERIES"-*.txt 2>/dev/null | tail -1)
if [ -z "$PREFLIGHT_OK_LINE" ]; then
	echo "❌ 先跑 preflight：scripts/send-preflight.sh --name $SERIES --series $REPO/patches/upstream/$SERIES（未找到含 PREFLIGHT_OK 的 receipt）"; exit 1
fi
RECEIPT=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $3}')
grep -q 'VERDICT: FAIL' "$RECEIPT" && { echo "❌ receipt 有 VERDICT: FAIL ⇒ 拒发（$RECEIPT）"; exit 1; }
TS=$(echo "$PREFLIGHT_OK_LINE" | awk '{print $4}')
AGE=$(( $(date -u +%s) - $(date -u -d "${TS:0:8} ${TS:9:2}:${TS:11:2}:${TS:13:2}" +%s) ))
[ "$AGE" -ge 86400 ] && { echo "❌ receipt 超过 24 h（age=${AGE}s）⇒ 树/补丁可能已变，重跑 preflight"; exit 1; }
echo "✓ 门 0 preflight receipt 绿且新鲜：$RECEIPT"

# ---- 门 1：用户二次核对批准 ----
APPROVAL_SH="$REPO/scripts/send-approval.sh"
[ -f "$APPROVAL_SH" ] || { echo "❌ 缺 $APPROVAL_SH ⇒ 拒发"; exit 1; }
APPROVAL_OUT=$(bash "$APPROVAL_SH" --status --series "$REPO/patches/upstream/$SERIES" 2>&1); APPROVAL_RC=$?
if [ "$APPROVAL_RC" -ne 0 ]; then
	echo "❌ 未获用户二次核对批准（--status rc=$APPROVAL_RC）⇒ 拒发："
	printf '%s\n' "$APPROVAL_OUT" | sed 's/^/  /'
	echo "   先：scripts/send-approval.sh --request --series patches/upstream/$SERIES --send-sh $PWD/SEND.sh"
	echo "   呈摘要给用户 → scripts/send-approval.sh --approve --series patches/upstream/$SERIES --by <user>"
	exit 1
fi
echo "✓ 门 1 用户二次核对已批准且内容未变：$(printf '%s\n' "$APPROVAL_OUT" | grep '^fingerprint:' | head -1)"

TO="dmitry.torokhov@gmail.com,hansg@kernel.org"
# Cc = pristine v7.4-rc3 树 get_maintainer.pl 实查（driver + binding 两份路径，2026-12-02 现跑）
#      + 三位先例作者（沿用 2023/2024 系列 SPI/固件思路的诚实署名，见 README §3 第 5 条）
#      + konrad.dybcio（答复固件问题、本系列第 7 枚的写法依据）
CC="linux-input@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"
CC="$CC,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org"
CC="$CC,konrad.dybcio@oss.qualcomm.com,kholk11@gmail.com,gchan9527@gmail.com"
EXPECT=7
VER=4      # 系列版本：v4 = v3 已发后的 2 条 sashiko [Medium] 处置（archive/20261219-reports-old/nt36536-ts-v4-bot-review-20261202.md）

mapfile -t PATCHES < <(ls -1 00[0-9][0-9]-*.patch 2>/dev/null | sort)

echo "== 1) 件数/编号"
echo "  已备：${#PATCHES[@]} 枚；目标：$EXPECT 枚"
if [ "${#PATCHES[@]}" -ne "$EXPECT" ]; then
	echo "❌ 系列不完整（已备 ${#PATCHES[@]} / 目标 $EXPECT）⇒ 不投。补齐顺序见 README §2"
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
echo "== 2) 凭据/通道预检（#803）"
[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
pi-smtp-check \
	|| { echo "❌ 取不到 SMTP 密码（#803）⇒ 跑 pi-cred sync --apply"; exit 1; }
echo "  SMTP 密码预检 ✓  smtp=$(git config --get sendemail.smtpserver):$(git config --get sendemail.smtpserverport)"

CMD=(git send-email --confirm=never --no-annotate --from="$FROM" --to="$TO" --cc="$CC" "${PATCHES[@]}")

echo "== 3) dry-run"
mkdir -p logs
DRY="logs/dry-run-$(date -u +%Y%m%dT%H%M%SZ).txt"
timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败"; tail -20 "$DRY"; exit 1; }
grep -cE '^Subject: \[PATCH' "$DRY" | sed 's/^/  Subject 行数: /'
grep -E '^(Subject|RCPT TO)' "$DRY" | head -20 | sed 's/^/  /'

if [ "$SEND" = 0 ]; then
	echo "==(dry-run only；真发加 --yes)"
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
