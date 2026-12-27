#!/bin/bash
# qemu-grub-menu-assert.sh — QEMU GRUB 菜单轨断言辅助（Q-2 像素差 / Q-3..Q-6 串口判据）
#
# 依据：uefi/grub-esp/drafts/fixture-draft-20261226.md §2.3（Q-2..Q-6）。
# 由 device/scripts/qemu-full-chain-smoke.sh --menu-qmp 调用；也可独立跑。
#
# usage:
#   qemu-grub-menu-assert.sh highlight <ART_DIR>
#       读 menu-00/01/02.png（+可选 menu-still.png）→ 写 diff-00-01.txt / diff-00-02.txt / diff-still.txt
#       阈值（2026-12-26 首轮 QEMU 实测标定）：
#         AE(00,01) >= 200（高亮下移；实测 ~2.5e4）
#         AE(00,02) <= max(50, AE01/4)（再按 up 回原位；实测 ~1e3，余量来自倒计时文字刷新）
#         AE(00,still) < 2000 且 4*AE(00,still) < AE01（无按键静置基线；容忍倒计时数字刷新）
#   qemu-grub-menu-assert.sh serial <arm> <serial.log> <out.txt>
#       arm = positive | wrong-entry | timeout | reboot-no-linux
#       判据：
#         positive    J1..J4 全绿；`Kernel command line:` 行含 elden_bootmenu=grub 且
#                     elden_grub_token=20261225 恰 1 次、不含 WRONG_ENTRY_20261226
#         wrong-entry Kernel command line 行含 elden_grub_token=WRONG_ENTRY_20261226 且不含 20261225
#         timeout     J1 Linux version + Kernel command line 行含 elden_bootmenu=grub 与 20261225 恰 1 次
#         reboot-no-linux  串口不得出现 `Linux version` / 任一 GRUB 令牌
#
# 输出：stdout 一行 `PASS|FAIL Q-n ...`；detail 写 <out.txt>。rc：0 过 / 1 不过 / 2 用法错。
# 屏态终态：本件属 L2 QEMU 轨（无 Linux 面板）⇒ detail 里显式标 screen_teardown=N/A + 原因。
set -uo pipefail

TOKEN_RIGHT="elden_grub_token=20261225"
TOKEN_WRONG="elden_grub_token=WRONG_ENTRY_20261226"

ae_write() { # $1=A $2=B $3=outfile → stdout 整数 AE（失败 = ERR）
	local a=$1 b=$2 outf=$3 raw val
	[ -s "$a" ] && [ -s "$b" ] || { echo ERR; return; }
	compare -metric AE "$a" "$b" null: >/dev/null 2>"$outf" || true
	raw=$(cat "$outf" 2>/dev/null || true)
	val=$(printf '%s' "$raw" | sed -E 's/^[[:space:]]*([0-9]+).*/\1/')
	case "$val" in
		''|*[!0-9]*) echo ERR ;;
		*) echo "$val" ;;
	esac
}

do_highlight() {
	local art=$2 ae01 ae02 still limit ok=1 reason="" miss="" f
	[ -d "$art" ] || { echo "FAIL Q-2 highlight: 缺目录 $art"; return 1; }
	for f in menu-00.png menu-01.png menu-02.png; do
		[ -s "$art/$f" ] || miss="$miss $f"
	done
	[ -z "$miss" ] || { echo "FAIL Q-2 highlight: 缺$miss"; return 1; }
	ae01=$(ae_write "$art/menu-00.png" "$art/menu-01.png" "$art/diff-00-01.txt")
	ae02=$(ae_write "$art/menu-00.png" "$art/menu-02.png" "$art/diff-00-02.txt")
	still=NA
	[ -s "$art/menu-still.png" ] && still=$(ae_write "$art/menu-00.png" "$art/menu-still.png" "$art/diff-still.txt")
	if [ "$ae01" = ERR ] || [ "$ae02" = ERR ]; then
		echo "FAIL Q-2 highlight: compare -metric AE 计算失败（ae01=$ae01 ae02=$ae02）"
		return 1
	fi
	limit=$(( ae01 / 4 ))
	[ "$limit" -lt 50 ] && limit=50
	[ "$ae01" -ge 200 ] || { ok=0; reason="$reason AE01<200"; }
	[ "$ae02" -le "$limit" ] || { ok=0; reason="$reason AE02>limit($limit)"; }
	if [ "$still" != NA ]; then
		if [ "$still" = ERR ]; then
			ok=0; reason="$reason still=ERR"
		else
			[ "$still" -lt 2000 ] || { ok=0; reason="$reason AE(still)>=2000"; }
			[ $(( still * 4 )) -lt "$ae01" ] || { ok=0; reason="$reason 4*AE(still)>=AE01"; }
		fi
	fi
	if [ "$ok" = 1 ]; then
		printf 'screen_teardown=N/A (L2 QEMU: 无 Linux 面板)\n' > "$art/screen-teardown.txt"
		echo "PASS Q-2 highlight: AE(00,01)=$ae01 AE(00,02)=$ae02 (limit=$limit) still=$still"
		return 0
	fi
	echo "FAIL Q-2 highlight: AE(00,01)=$ae01 AE(00,02)=$ae02 (limit=$limit) still=$still reason:$reason"
	return 1
}

cnt_str() { printf '%s' "$1" | grep -oF -- "$2" 2>/dev/null | wc -l | tr -d ' '; }
cnt_file() { grep -aoF -- "$2" "$1" 2>/dev/null | wc -l | tr -d ' '; }

do_serial() {
	local arm=$2 s=$3 outf=$4
	local j1=0 j2=0 j3=0 j4=0 cmdline="" c_right=0 c_wrong=0 has_bm=0
	local total_right=0 total_wrong=0
	[ -f "$s" ] || { : > "$outf" 2>/dev/null || true; echo "FAIL Q serial: 缺串口日志 $s"; return 1; }
	grep -aq "Linux version" "$s" && j1=1
	grep -aq "efi: EFI v" "$s" && j2=1
	grep -aq "Run /init as init process" "$s" && j3=1
	grep -aq "Console: switching to colour" "$s" && j4=1
	cmdline=$(grep -a "Kernel command line:" "$s" | head -1 || true)
	c_right=$(cnt_str "$cmdline" "$TOKEN_RIGHT")
	c_wrong=$(cnt_str "$cmdline" "$TOKEN_WRONG")
	printf '%s' "$cmdline" | grep -qF -- "elden_bootmenu=grub" && has_bm=1
	total_right=$(cnt_file "$s" "$TOKEN_RIGHT")
	total_wrong=$(cnt_file "$s" "$TOKEN_WRONG")
	{
		echo "# arm=$arm serial=$s"
		echo "j1_linux_version=$j1 j2_efi=$j2 j3_init=$j3 j4_fbcon=$j4"
		echo "cmdline=$cmdline"
		echo "cmdline_token_20261225=$c_right cmdline_token_wrong=$c_wrong has_elden_bootmenu_grub=$has_bm"
		echo "serial_total_token_20261225=$total_right serial_total_token_wrong=$total_wrong"
		echo "# 注：串口内核日志因 keep_bootcon/earlycon 有重复行 + 'Unknown kernel command line parameters' + init 环境转储，"
		echo "#     令牌在整份串口里会出现多次；判据口径 = Kernel command line 行内恰 1 次（draft §2.3 Q-3）。"
		echo "screen_teardown=N/A"
		echo "screen_teardown_reason=L2 QEMU 轨（无 Linux 面板，不驱动物理屏幕）"
	} > "$outf" 2>/dev/null || true

	case "$arm" in
		positive)
			if [ "$j1$j2$j3$j4" = 1111 ] && [ "$c_right" = 1 ] && [ "$c_wrong" = 0 ] && [ "$has_bm" = 1 ]; then
				echo "PASS Q-3 positive: J1-J4 全绿；Kernel command line 含 elden_bootmenu=grub + token=20261225×1"
				return 0
			fi
			echo "FAIL Q-3 positive: j1=$j1 j2=$j2 j3=$j3 j4=$j4 cmdline_token=$c_right wrong=$c_wrong bootmenu=$has_bm"
			return 1 ;;
		wrong-entry)
			if [ "$c_wrong" -ge 1 ] && [ "$c_right" = 0 ]; then
				echo "PASS Q-4 wrong-entry: cmdline token=WRONG_ENTRY_20261226×$c_wrong 且不含 20261225（j1..j4=$j1$j2$j3$j4）"
				return 0
			fi
			echo "FAIL Q-4 wrong-entry: cmdline_wrong=$c_wrong cmdline_right=$c_right j1..j4=$j1$j2$j3$j4"
			return 1 ;;
		timeout)
			if [ "$j1" = 1 ] && [ "$c_right" = 1 ] && [ "$c_wrong" = 0 ] && [ "$has_bm" = 1 ]; then
				echo "PASS Q-5 timeout: 未按键自动选默认项（J1 + cmdline token=20261225×1 + elden_bootmenu=grub）"
				return 0
			fi
			echo "FAIL Q-5 timeout: j1=$j1 cmdline_token=$c_right wrong=$c_wrong bootmenu=$has_bm"
			return 1 ;;
		reboot-no-linux)
			if [ "$j1" = 0 ] && [ "$total_right" = 0 ] && [ "$total_wrong" = 0 ]; then
				echo "PASS Q-6 reboot-no-linux: 串口无 Linux version 且无任何 GRUB 令牌（阴性对照成立）"
				return 0
			fi
			echo "FAIL Q-6 reboot-no-linux: j1=$j1 token_right=$total_right token_wrong=$total_wrong"
			return 1 ;;
		*)
			echo "usage: qemu-grub-menu-assert.sh serial <positive|wrong-entry|timeout|reboot-no-linux> <serial.log> <out.txt>" >&2
			return 2 ;;
	esac
}

case "${1:-}" in
	highlight) [ $# -eq 2 ] || { echo "usage: $0 highlight <ART_DIR>" >&2; exit 2; }; do_highlight "$@"; exit $? ;;
	serial)    [ $# -eq 4 ] || { echo "usage: $0 serial <arm> <serial.log> <out.txt>" >&2; exit 2; }; do_serial "$@"; exit $? ;;
	-h|--help) sed -n '2,24p' "$0"; exit 0 ;;
	*) echo "usage: $0 highlight <ART_DIR> | serial <arm> <serial.log> <out.txt>" >&2; exit 2 ;;
esac
