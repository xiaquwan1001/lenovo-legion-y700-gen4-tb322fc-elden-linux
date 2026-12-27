#!/bin/bash
# hil-grub-menu.sh — UEFI/GRUB 菜单真机 HIL 编排（主机侧；默认 --dry-run，零设备动作）
#
# 依据：uefi/grub-esp/drafts/fixture-draft-20261226.md §3（H-1..H-6）、§4 边界纪律、§5.1/§5.2 P0-4/P1-5/P1-6。
#
# 用法：
#   hil-grub-menu.sh [--dry-run] [--artifacts DIR]      # 默认：只打印计划，不碰设备（rc=0）
#   hil-grub-menu.sh --device-window --yes [--artifacts DIR]   # 真跑（需设备窗口 + HIL 件）
#   hil-grub-menu.sh --selftest-ocr                     # 纯主机：合成菜单图 + tesseract 自测
#
# 边界（违反即事故）：
#   · dry-run 不调用 ssh/adb/fastboot/device-ctl，不写设备、不建 artifacts、不取锁。
#   · --device-window 必须同时给 --yes；缺 --yes 直接 rc=3，且在任何设备访问之前拒绝。
#   · 真跑需要 HIL 件钩子：HIL_PRESS_CMD（后接按键名：up|down|power）、HIL_CAPTURE_CMD（后接输出 PNG）。
#     两者未配置 ⇒ rc=4 BLOCKED（继电器/舵机/USB 摄像头未到货/未验证），不碰 BCB、不重启设备。
#   · 所有设备动作经 device/scripts/device-ctl（put 上传 hil-device-readback.sh 到 /tmp 再 sh）+ 整轮 device-lock；
#     写 BCB/重启/清 BCB 均为显式步骤，失败即停并尽力清 BCB（§4 第 9 条停手阈值）。
#   · 设备侧只读经 uefi/grub-esp/scripts/hil-device-readback.sh（POSIX sh，只读）。
#
# 环境变量：
#   TAB=${TAB:-root@192.168.7.1}     SSH 目标（device-ctl 同源）
#   LOCK_WAIT=7200                   device-lock 等待秒数（整轮锁定）
#   HIL_PRESS_CMD / HIL_CAPTURE_CMD  物理按键/取屏钩子（真跑必需）
#   HIL_OCR_RE='Elden|GRUB|Linux'   菜单图 OCR 命中正则
#   HIL_KEY_UP/DOWN/POWER           传给 HIL_PRESS_CMD 的键名（缺省 up/down/power）
#   HIL_EXPECT_UNAME=vk212          选 Linux 项后的 uname -r 子串
#   HIL_ARTIFACTS / --artifacts     证据目录（缺省 uefi/reports/artifacts/hil-grub-menu-<UTC>）
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
DEVICE_CTL=$ROOT/device/scripts/device-ctl
READBACK=$ROOT/uefi/grub-esp/scripts/hil-device-readback.sh

MODE=dry-run
YES=0
ART=""
SELFTEST_OCR=0
while [ $# -gt 0 ]; do
	case "$1" in
		--dry-run) MODE=dry-run; shift ;;
		--device-window) MODE=device-window; shift ;;
		--yes) YES=1; shift ;;
		--artifacts) ART=${2:-}; [ -n "$ART" ] || { echo "--artifacts 需要目录" >&2; exit 2; }; shift 2 ;;
		--selftest-ocr) SELFTEST_OCR=1; shift ;;
		--help|-h) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) echo "未知参数: $1" >&2; exit 2 ;;
	esac
done

# ---------------------------------------------------------------------------
# OCR 管线自测（合成菜单图；纯主机）
# ---------------------------------------------------------------------------
selftest_ocr() {
	command -v tesseract >/dev/null || { echo "缺 tesseract（apt install tesseract-ocr）" >&2; return 2; }
	local mk=""
	if command -v magick >/dev/null; then mk=magick
	elif command -v convert >/dev/null; then mk=convert
	else echo "缺 ImageMagick（magick/convert）" >&2; return 2; fi
	local tmp img out
	tmp=$(mktemp -d /tmp/hil-ocr-selftest-XXXXXX) || return 2
	img=$tmp/menu.png
	"$mk" -size 900x400 xc:black -fill white -font DejaVu-Sans-Mono -pointsize 40 \
		-annotate +30+80 'GRUB  Elden Linux' \
		-annotate +30+160 'NEG: wrong menu entry' \
		-annotate +30+240 'reboot' "$img" 2>"$tmp/mk.err" \
		|| "$mk" -size 900x400 xc:black -fill white -font DejaVu-Sans -pointsize 40 \
			-annotate +30+80 'GRUB  Elden Linux' \
			-annotate +30+160 'NEG: wrong menu entry' \
			-annotate +30+240 'reboot' "$img" 2>>"$tmp/mk.err" \
		|| { echo "FAIL: 合成菜单图失败（见 $tmp/mk.err）: $(head -2 "$tmp/mk.err")"; rm -rf "$tmp"; return 1; }
	out=$(timeout -k 5 60 tesseract "$img" stdout 2>/dev/null || true)
	echo "---- OCR 文本 ----"
	printf '%s\n' "$out"
	echo "------------------"
	if printf '%s' "$out" | grep -Eq "${HIL_OCR_RE:-Elden|GRUB|Linux}"; then
		echo "PASS: hil-grub-menu OCR 管线自测（合成图命中 ${HIL_OCR_RE:-Elden|GRUB|Linux}）"
		rm -rf "$tmp"
		return 0
	fi
	echo "FAIL: hil-grub-menu OCR 管线自测（未命中 ${HIL_OCR_RE:-Elden|GRUB|Linux}）"
	rm -rf "$tmp"
	return 1
}

if [ "$SELFTEST_OCR" = 1 ]; then
	selftest_ocr
	exit $?
fi

# ---------------------------------------------------------------------------
# dry-run（默认）：只打印计划；零设备调用
# ---------------------------------------------------------------------------
dry_run() {
	local planned_art=$ART
	if [ -z "$planned_art" ]; then
		planned_art="$ROOT/uefi/reports/artifacts/hil-grub-menu-<UTC>"
	fi
	cat <<EOF
[dry-run] hil-grub-menu.sh 计划（mode=dry-run，未执行任何设备动作）
[dry-run] device_window=0 yes=$YES artifacts=$planned_art
[dry-run] 前置门（真跑时才检查）:
[dry-run]   device-lock --status 必须 free；整轮持锁：LOCK_WAIT=7200
[dry-run]   设备现态：$DEVICE_CTL who（不得沿用旧读数）
[dry-run]   写盘前必须有本轮新备份（LUN4/LUN0 GPT 双表、misc 头 4K、/boot 清单）
[dry-run] 步骤（--device-window --yes 才会执行；每步写面需用户批准）:
[dry-run]   1) 锁:   bash $ROOT/device/scripts/device-lock.sh -w 7200 <this> --device-window --yes
[dry-run]   2) 基线: bash $DEVICE_CTL put $READBACK /tmp/elden-hil-readback.sh --mode 755
[dry-run]            S_TIMEOUT=180 bash $DEVICE_CTL ssh 'sh /tmp/elden-hil-readback.sh' > baseline-readback.txt
[dry-run]   3) 备料: python3 生成 bcb-4k.bin（sha=8698abf4…，misc 头 4K=boot-recovery）与 bcb-zero-4k.bin（sha=ad7facb2…）
[dry-run]   4) 写BCB: bash $DEVICE_CTL put bcb-4k.bin /tmp/elden-bcb-4k.bin --mode 644
[dry-run]            bash $DEVICE_CTL ssh 'dd if=/tmp/elden-bcb-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync'
[dry-run]            读回 misc 头 4K sha 必须 = 8698abf4…，不符即停并清 BCB
[dry-run]   5) 重启+看屏: bash $DEVICE_CTL ssh 'sync; systemctl reboot'；等 ≤240s（Mu UEFI p69 台阶约 75s 属设计）
[dry-run]            HIL_CAPTURE_CMD <screen.png> + tesseract → 命中 /${HIL_OCR_RE:-Elden|GRUB|Linux}/ 判菜单出现
[dry-run]            HIL_PRESS_CMD ${HIL_KEY_DOWN:-down} → 截 menu-01；HIL_PRESS_CMD ${HIL_KEY_UP:-up} → 截 menu-02；HIL_PRESS_CMD ${HIL_KEY_POWER:-power} 确认默认 Linux 项
[dry-run]   6) 断言: 等 SSH ≤240s；S_TIMEOUT=180 bash $DEVICE_CTL ssh 'sh /tmp/elden-hil-readback.sh' > postboot-readback.txt
[dry-run]            /proc/cmdline 含 elden_bootmenu=grub 且 elden_grub_token=20261225 恰 1 次；uname -r 含 ${HIL_EXPECT_UNAME:-vk212}；
[dry-run]            dmesg 无 broken padding / no cpio magic；boot_id 与基线不同（H-2/H-3）
[dry-run]   7) 恢复: 写 bcb-zero-4k.bin 到 misc 头 4K；读回 sha=ad7facb2…；reboot；等 SSH；
[dry-run]            读回断言 /proc/cmdline 无 GRUB 令牌且含 androidboot.slot_suffix=_b（H-4/H-6）
[dry-run] 真跑 HIL 钩子: HIL_PRESS_CMD=${HIL_PRESS_CMD:-<未配置>} HIL_CAPTURE_CMD=${HIL_CAPTURE_CMD:-<未配置>}
[dry-run]   （未配置 ⇒ 真跑会 rc=4 BLOCKED，不碰设备；当前 HIL 硬件未到货/未验证）
[dry-run] 未调用任何 ssh/adb/fastboot/device-ctl（executed_device_commands=0，rc=0）
EOF
	return 0
}

if [ "$MODE" = dry-run ]; then
	dry_run
	exit $?
fi

# ---------------------------------------------------------------------------
# 真机模式（--device-window）：先过确认门/HIL 钩子门，再碰设备
# ---------------------------------------------------------------------------
if [ "$YES" != 1 ]; then
	echo "hil-grub-menu: --device-window 需要 --yes（未给 ⇒ 拒绝；零设备访问，rc=3）" >&2
	exit 3
fi
if [ -z "${HIL_PRESS_CMD:-}" ] || [ -z "${HIL_CAPTURE_CMD:-}" ]; then
	echo "hil-grub-menu: BLOCKED — HIL 硬件钩子未配置（需 HIL_PRESS_CMD 与 HIL_CAPTURE_CMD；继电器/舵机/USB 摄像头未到货/未验证）" >&2
	echo "hil-grub-menu: 未碰设备、未写 BCB、未重启（rc=4）" >&2
	exit 4
fi
export TAB=${TAB:-root@192.168.7.1}

if [ -n "$ART" ]; then
	OUT=$ART
	if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then
		echo "artifacts 目录非空（禁复用旧产物）: $OUT" >&2; exit 2
	fi
else
	OUT=$ROOT/uefi/reports/artifacts/hil-grub-menu-$(date -u +%Y%m%dT%H%M%SZ)
	[ -e "$OUT" ] && OUT="${OUT}-$$"
fi
mkdir -p "$OUT" || exit 2
OUT=$(cd "$OUT" && pwd)

# 整轮持设备锁（单一真源 lib-device-lock.sh；子进程继承 DEVICE_LOCK_HELD 避免自锁）
LOCK_WAIT=${LOCK_WAIT:-7200}
export LOCK_WAIT
. "$ROOT/device/scripts/lib-device-lock.sh"
device_lock_acquire

STATUS=FAIL
REASON=""
BCB_WRITTEN=0
write_summary() {
	{
		echo "# hil-grub-menu summary（L3 真机 HIL 轨）"
		echo "layer=L3"
		echo "mode=device-window"
		echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		echo "artifacts=${OUT}"
		echo "hil=HIL 执行（HIL_PRESS_CMD/HIL_CAPTURE_CMD 已配置）"
		echo "status=${STATUS}"
		echo "reason=${REASON}"
		echo "bcb_written=${BCB_WRITTEN}"
	} > "$OUT/summary.txt"
	if [ -s "$OUT/screen-teardown.log" ]; then
		grep -E '^(drm_dpms|bl_power|actual_brightness|screen_off|screen_teardown|screen_teardown_reason)=' "$OUT/screen-teardown.log" >> "$OUT/summary.txt" || true
	fi
}

# 收尾统一屏态终态（restore 之后）：熄屏 + 读回 drm_dpms=Off（device/fixtures 统一入口）
teardown_screen() {
	local tdout tdrc=0
	if [ -x "$ROOT/device/scripts/fixture-screen-teardown.sh" ]; then
		tdout=$(bash "$ROOT/device/scripts/fixture-screen-teardown.sh" --out "$OUT" 2>&1) || tdrc=$?
	else
		tdrc=4
		tdout="screen_teardown=FAIL reason=missing-helper $ROOT/device/scripts/fixture-screen-teardown.sh"
	fi
	printf '%s\n' "$tdout" > "$OUT/screen-teardown.log"
	return "$tdrc"
}

dc() { S_TIMEOUT=${S_TIMEOUT:-180} "$DEVICE_CTL" "$@"; }
dc_ssh() { S_TIMEOUT=${S_TIMEOUT:-180} "$DEVICE_CTL" ssh "$@"; }

readback_to() { # $1=out.txt
	dc put "$READBACK" /tmp/elden-hil-readback.sh --mode 755 >"$1.put.log" 2>&1 || return 1
	dc_ssh 'sh /tmp/elden-hil-readback.sh' >"$1" 2>"$1.err" || return 1
}

misc_head4k_sha() {
	dc_ssh 'dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum' 2>/dev/null | awk '{print $1}'
}

ocr_png() { # $1=png $2=txt
	timeout -k 5 60 tesseract "$1" stdout 2>/dev/null > "$2" || true
	grep -Eq "${HIL_OCR_RE:-Elden|GRUB|Linux}" "$2"
}

hil_press() { timeout -k 5 30 sh -c "$HIL_PRESS_CMD \"\$1\"" _ "$1" >/dev/null 2>&1; }
hil_capture() { timeout -k 5 60 sh -c "$HIL_CAPTURE_CMD \"\$1\"" _ "$1" >/dev/null 2>&1; }

cleanup_bcb_best_effort() {
	[ "$BCB_WRITTEN" = 1 ] || return 0
	echo "[hil] 失败停手：尽力清 BCB 4K 全 0" >&2
	dc put "$OUT/bcb-zero-4k.bin" /tmp/elden-bcb-zero-4k.bin --mode 644 >/dev/null 2>&1 || true
	dc_ssh 'dd if=/tmp/elden-bcb-zero-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync' >/dev/null 2>&1 || true
	local got
	got=$(misc_head4k_sha || true)
	echo "[hil] 清 BCB 后 misc 头 4K sha=$got（期望 ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7）" >&2
}

fail_stop() { REASON="$1"; echo "[hil] STOP: $1" >&2; cleanup_bcb_best_effort || true; teardown_screen || true; STATUS=FAIL; write_summary; exit 1; }

# 1) 基线只读
dc who > "$OUT/baseline-who.txt" 2>&1 || fail_stop "device-ctl who 失败（设备不在 Linux/不可达）"
readback_to "$OUT/baseline-readback.txt" || fail_stop "基线 readback 上传/执行失败"
if grep -q '^cmdline=.*elden_grub_token=' "$OUT/baseline-readback.txt"; then
	fail_stop "基线 /proc/cmdline 已含 GRUB 令牌（设备不在 ABL 直启基线；先查槽/BCB）"
fi

# 2) 主机备料 BCB 4K（sha 必须钉死）
python3 - "$OUT/bcb-4k.bin" "$OUT/bcb-zero-4k.bin" <<'PY' || fail_stop "生成 BCB 4K 件失败/sha 不符"
import hashlib, sys
rec = bytearray(4096); rec[0:13] = b"boot-recovery"
zero = bytes(4096)
open(sys.argv[1], "wb").write(rec)
open(sys.argv[2], "wb").write(zero)
assert hashlib.sha256(rec).hexdigest() == "8698abf44b69b8040dd109feefc23706f070a26932c47f2b44a835efb2b9c801"
assert hashlib.sha256(zero).hexdigest() == "ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7"
PY

# 3) 写 BCB 并读回
dc put "$OUT/bcb-4k.bin" /tmp/elden-bcb-4k.bin --mode 644 >"$OUT/bcb-put.log" 2>&1 || fail_stop "put bcb-4k.bin 失败"
dc_ssh 'dd if=/tmp/elden-bcb-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync' >"$OUT/bcb-write.log" 2>&1 || fail_stop "写 misc 头 4K 失败"
BCB_WRITTEN=1
got=$(misc_head4k_sha || true)
echo "misc_head4k_sha_after_write=$got" > "$OUT/bcb-readback.txt"
[ "$got" = "8698abf44b69b8040dd109feefc23706f070a26932c47f2b44a835efb2b9c801" ] || fail_stop "BCB 写后读回 sha 不符（实测 $got）"

# 4) 重启 → 看屏/OCR 等菜单 → 物理键
dc_ssh 'sync; systemctl reboot' >"$OUT/reboot.log" 2>&1 || true
mkdir -p "$OUT/hil"
menus_ok=0
t0=$(date +%s)
i=0
while [ $(( $(date +%s) - t0 )) -lt 240 ]; do
	i=$((i + 1))
	shot=$OUT/hil/screen-$(printf '%02d' "$i").png
	hil_capture "$shot" || { sleep 5; continue; }
	if ocr_png "$shot" "${shot%.png}.txt"; then menus_ok=1; break; fi
	sleep 5
done
[ "$menus_ok" = 1 ] || fail_stop "240s 内未从屏幕/OCR 检测到 GRUB 菜单（H-1 停手阈值）"
cp "${shot%.png}.txt" "$OUT/hil/screen-menu-00.txt"
hil_capture "$OUT/hil/screen-menu-00.png" || true
hil_press "${HIL_KEY_DOWN:-down}"; sleep 1
hil_capture "$OUT/hil/screen-menu-01.png" || true
hil_press "${HIL_KEY_UP:-up}"; sleep 1
hil_capture "$OUT/hil/screen-menu-02.png" || true
compare -metric AE "$OUT/hil/screen-menu-00.png" "$OUT/hil/screen-menu-01.png" null: >/dev/null 2>"$OUT/hil/diff-00-01.txt" || true
hil_press "${HIL_KEY_POWER:-power}"

# 5) 等 Linux 起来 + 读回断言（H-3）
up=0; t0=$(date +%s)
while [ $(( $(date +%s) - t0 )) -lt 240 ]; do
	if dc_ssh 'echo up' 2>/dev/null | grep -qx up; then up=1; break; fi
	sleep 5
done
[ "$up" = 1 ] || fail_stop "选 Linux 项后 240s 内 SSH 未回（H-3）"
readback_to "$OUT/postboot-readback.txt" || fail_stop "启动后 readback 失败"
post_cmd=$(grep -m1 '^cmdline=' "$OUT/postboot-readback.txt" || true)
post_uname=$(grep -m1 '^uname_r=' "$OUT/postboot-readback.txt" || true)
post_bp=$(grep -m1 '^dmesg_broken_padding=' "$OUT/postboot-readback.txt" || true)
post_nc=$(grep -m1 '^dmesg_no_cpio_magic=' "$OUT/postboot-readback.txt" || true)
post_bid=$(grep -m1 '^boot_id=' "$OUT/postboot-readback.txt" || true)
base_bid=$(grep -m1 '^boot_id=' "$OUT/baseline-readback.txt" || true)
tok_n=$(printf '%s' "$post_cmd" | grep -oF -- 'elden_grub_token=20261225' | wc -l | tr -d ' ')
case "$post_cmd" in *elden_bootmenu=grub*) : ;; *) fail_stop "H-3：/proc/cmdline 缺 elden_bootmenu=grub" ;; esac
[ "$tok_n" = 1 ] || fail_stop "H-3：/proc/cmdline 令牌 elden_grub_token=20261225 出现 $tok_n 次（期望 1）"
case "$post_uname" in *${HIL_EXPECT_UNAME:-vk212}*) : ;; *) fail_stop "H-3：uname -r 不含 ${HIL_EXPECT_UNAME:-vk212}（$post_uname）" ;; esac
case "$post_bp" in *'=0'|'') : ;; *) fail_stop "H-3：dmesg 出现 broken padding" ;; esac
case "$post_nc" in *'=0'|'') : ;; *) fail_stop "H-3：dmesg 出现 no cpio magic" ;; esac
[ "$post_bid" != "$base_bid" ] || fail_stop "H-3：boot_id 未变化（仍 $base_bid）"

# 6) 恢复：清 BCB → 日常路径回归（H-4/H-6 部分）
dc put "$OUT/bcb-zero-4k.bin" /tmp/elden-bcb-zero-4k.bin --mode 644 >"$OUT/bcb-zero-put.log" 2>&1 || fail_stop "put bcb-zero-4k.bin 失败"
dc_ssh 'dd if=/tmp/elden-bcb-zero-4k.bin of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync' >"$OUT/bcb-clear.log" 2>&1 || fail_stop "清 BCB 写失败"
got=$(misc_head4k_sha || true)
echo "misc_head4k_sha_after_clear=$got" > "$OUT/bcb-clear-readback.txt"
[ "$got" = "ad7facb2586fc6e966c004d7d1d16b024f5805ff7cb47c7a85dabd8b48892ca7" ] || fail_stop "清 BCB 后读回 sha 不符（实测 $got）"
BCB_WRITTEN=0
dc_ssh 'sync; systemctl reboot' >"$OUT/reboot-after-clear.log" 2>&1 || true
up=0; t0=$(date +%s)
while [ $(( $(date +%s) - t0 )) -lt 240 ]; do
	if dc_ssh 'echo up' 2>/dev/null | grep -qx up; then up=1; break; fi
	sleep 5
done
[ "$up" = 1 ] || fail_stop "清 BCB 重启后 240s 内 SSH 未回（H-4）"
readback_to "$OUT/final-readback.txt" || fail_stop "最终 readback 失败"
fin_cmd=$(grep -m1 '^cmdline=' "$OUT/final-readback.txt" || true)
case "$fin_cmd" in *elden_grub_token=*) fail_stop "H-4：清 BCB 后 /proc/cmdline 仍有 GRUB 令牌" ;; esac
case "$fin_cmd" in *androidboot.slot_suffix=_b*) : ;; *) fail_stop "H-4：/proc/cmdline 缺 androidboot.slot_suffix=_b" ;; esac

STATUS=PASS
REASON="H-1/H-2/H-3/H-4 阳性判据全过；H-5 阴性臂/H-6 全量恢复读回仍需后续设备窗口"
# 收尾统一屏态终态：回到 Linux b 槽后必须熄屏并读回 drm_dpms=Off（HIL 看屏/重启不得把屏留在亮态）
if ! teardown_screen; then
	fail_stop "收尾屏态终态失败：熄屏/读回 drm_dpms=Off 未达（看 $OUT/screen-teardown.log）"
fi
write_summary
echo "== HIL-GRUB-MENU PASS（L3；H-5/H-6 全量项未含在本轮）"
exit 0
