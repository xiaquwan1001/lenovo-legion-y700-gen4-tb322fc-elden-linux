#!/bin/bash
# SEND.sh —— T82 三枚 binding 补丁（board-dts-conformance-20261201 安全子集）
# 三枚为**独立单件**（pci / leds / sound 三个不相交子系统），不是同一系列 ⇒ 无 cover letter。
# 补丁本体 = patches/（= 上游目录 3 枚 + tearline/AI 披露块， Supervisor 2026-12-02 批准 A 案）。
# 原件 = orig/（sha256 见 SENT.md）。通道 = USTC smtp（技能 upstream-mail-ustc；PITFALLS #803 预检）。
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SEND=0
for arg in "$@"; do
	case "$arg" in
	--yes) SEND=1 ;;
	*) echo "❌ 只接受 --yes；不带参数 = dry-run"; exit 1 ;;
	esac
done

FROM="Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>"
send() { # send <patch> <to> <cc> <tag>
	local p=$1 to=$2 cc=$3 tag=$4
	local CMD=(git send-email --confirm=never --no-annotate --from="$FROM" --to="$to" --cc="$cc" "$p")
	echo "== dry-run $tag"
	local DRY=logs/dry-run-$tag.txt
	timeout -k 5 300 "${CMD[@]}" --dry-run > "$DRY" 2>&1 || { echo "❌ dry-run 失败 $tag"; tail -20 "$DRY"; exit 1; }
	grep -E '^(Subject|Message-ID|RCPT TO)' "$DRY" | sed 's/^/  /'
	echo "== precheck"
	[ -n "$(git config --get sendemail.smtpserver)" ] || { echo "❌ 未配置 sendemail.*"; exit 1; }
	timeout -k 5 15 python3 -c 'import keyring,sys;sys.exit(0 if keyring.get_password("smtp","xiaqinghuan@mail.ustc.edu.cn") else 1)' || { echo "❌ keyring 取不到 SMTP 密码（#803）⇒ 需用户解锁桌面会话后跑 $PWD/SEND.sh --yes"; exit 1; }
	echo "  keyring 可取 ✓"
	if [ "$SEND" = 0 ]; then echo "  (dry-run only)"; return 0; fi
	local SENT=logs/sent-$tag.txt
	timeout -k 5 900 "${CMD[@]}" >"$SENT" 2>&1
	local rc=$?
	tail -6 "$SENT"
	local n; n=$(grep -c 'Result: 250' "$SENT" || true)
	echo "  $tag Result:250 × $n (rc=$rc)"
	[ "$rc" = 0 ] && [ "$n" -eq 1 ] || { echo "❌ $tag 发送未绿 ⇒ 不要盲目重试（#803），报告原文"; exit 1; }
}

send patches/0001-*.patch \
  "mani@kernel.org,lpieralisi@kernel.org,kwilczynski@kernel.org" \
  "robh@kernel.org,bhelgaas@google.com,krzk+dt@kernel.org,conor+dt@kernel.org,andersson@kernel.org,linux-pci@vger.kernel.org,linux-arm-msm@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org" \
  0001-pcie
send patches/0002-*.patch \
  "lee@kernel.org,pavel@kernel.org" \
  "robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,quic_fenglinw@quicinc.com,linux-arm-msm@vger.kernel.org,linux-leds@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org" \
  0002-flash-led
send patches/0003-*.patch \
  "srini@kernel.org,broonie@kernel.org,lgirdwood@gmail.com" \
  "robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,linux-sound@vger.kernel.org,linux-arm-msm@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org" \
  0003-sm8250-snd

[ "$SEND" = 0 ] && { echo; echo "ℹ dry-run 全过。真发：bash SEND.sh --yes"; exit 0; }
echo
echo "→ 发完：2–5 min 后查 patchwork/lore；写 SENT.md（MID、收件人、门禁读数、归档复核）"
