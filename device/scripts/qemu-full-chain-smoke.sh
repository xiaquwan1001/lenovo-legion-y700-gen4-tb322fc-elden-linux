#!/bin/bash
# qemu-full-chain-smoke.sh — QEMU 复刻「AAVMF → GRUB → EFI-stub → vk188 内核 → 串口 dmesg」全链
# （B16，2026-11-13；替掉 UEFI 线拍屏取证。配方依据 device/archive/20261219-reports-old/qemu-usage-survey-20261112.md §3
#   + 本轮实测修正，见 device/archive/20261219-reports-old/qemu-full-chain-20261113.md）
#
# 默认判据（四条全绿 = PASS）：
#   1) 串口有 `Linux version`（vk188 UTS）
#   2) 串口有 `efi: EFI v2` （EFI-stub 交接成功，非 -kernel 直装）
#   3) 串口有 `Run /init as init process`
#   4) 串口有 `Console: switching to colour frame buffer device`（-device ramfb 下 fbcon 有后端）
#
# 用法（默认全链模式）：
#   bash device/scripts/qemu-full-chain-smoke.sh [--keep] [IMAGE] [INITRD]   （BOOT_WAIT=150 秒上限）
#   IMAGE   默认 device/out/vk188-bootfiles/Image（vk188 sysfbfb）
#   INITRD  默认 device/out/initramfs-slim.cpio.gz（thin initrd，QEMU 无 UDC/无 linux17，够判据）
#   --keep  保留本次独立工作区；从输出的 serial.log 取证。QFC_TMPDIR 指定已存在的父目录（默认 /tmp）。
#
# GRUB 菜单 QMP 自动化模式（L2 预演轨，纯主机；见 uefi/grub-esp/drafts/fixture-draft-20261226.md §2/§5.2 P0-3）：
#   bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp [--artifacts DIR] [--menu-cfg FILE]
#                                               [--arm positive|wrong-entry|timeout|reboot-no-linux]
#                                               [--menu-timeout N] [--keep] [IMAGE] [INITRD]
#   --menu-qmp        走菜单夹具：QMP 驱动 send-key/screendump，判据 Q-1..Q-6（缺省跑全部臂）
#   --artifacts DIR   证据目录（须不存在或为空；缺省 uefi/reports/artifacts/uefi-grub-qemu-<UTC>）
#   --menu-cfg FILE   菜单 cfg（缺省 uefi/grub-esp/scripts/grub-menu-qemu.cfg）
#   --arm ARM         只跑一个臂（缺省 all = positive + wrong-entry + timeout + reboot-no-linux）
#   --menu-timeout N  覆盖 cfg 的 `set timeout=`（timeout 臂缺省自动用 5；交互臂缺省用 cfg 原值）
#   产物：menu.cfg / serial.log / qmp-transcript.jsonl / qemu-stdout.log / menu-00..02.png /
#         diff-00-01.txt / diff-00-02.txt / serial-assert.txt / summary.txt；阴性臂在
#         negative-wrong-entry/ negative-timeout/ negative-reboot/ 子目录。
#   注（2026-12-26 实测）：QMP send-key 要到达 GRUB，QEMU 必须有键盘设备；本模式加
#         `-device qemu-xhci -device usb-kbd`（默认路径不加）。菜单在 ramfb 上以 EFI 文本控制台渲染。
#
# 实测关键点（都是本轮踩过的）：
#   - **不要用 `-drive file=fat:rw:DIR`（vvfat）**：vvfat 对 ≥32 MiB 文件/长名不可靠，GRUB 报
#     `error: file '/boot/Image' not found`（本轮实测）；用 mkfs.vfat + pyfatfs 灌真镜像。
#   - `-M virt` 必须 `acpi=off`（本内核无 CONFIG_ACPI ⇒ build_all_zonelists 空指针 panic）。
#   - 内核阶段显示设备必须 `-device ramfb`（virtio-gpu 本内核无驱动）；串口判据用
#     `console=ttyAMA0,115200 earlycon=pl011,0x09000000`（设备的 ttyGS0/efifb 在 virt 上不存在）。
#   - GRUB cfg 必须显式 `search --no-floppy --file --set=root /boot/Image`（standalone 件不猜 root）。
#   - 单轮 ≈ 30–40 s（TCG，无 KVM）。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QEMU=${QEMU:-qemu-system-aarch64}
BIOS=${BIOS:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}
BOOT_WAIT=${BOOT_WAIT:-150}
GRUB_MODULES="normal linux fdt ext2 fat disk part_gpt part_msdos search search_label search_fs_file echo test sleep reboot halt minicmd cat ls configfile font gfxterm all_video efi_gop"
ASSERT_SH=$ROOT/uefi/grub-esp/scripts/qemu-grub-menu-assert.sh

KEEP=0
MENU_QMP=0
ARTIFACTS=""
MENU_CFG=""
ARM="all"
MENU_TIMEOUT=""
POSITIONAL=()
while [ $# -gt 0 ]; do
	case "$1" in
		--keep) KEEP=1; shift ;;
		--menu-qmp) MENU_QMP=1; shift ;;
		--artifacts) ARTIFACTS=${2:-}; [ -n "$ARTIFACTS" ] || { echo "--artifacts 需要目录" >&2; exit 2; }; shift 2 ;;
		--menu-cfg) MENU_CFG=${2:-}; [ -n "$MENU_CFG" ] || { echo "--menu-cfg 需要文件" >&2; exit 2; }; shift 2 ;;
		--arm) ARM=${2:-}; [ -n "$ARM" ] || { echo "--arm 需要值" >&2; exit 2; }; shift 2 ;;
		--menu-timeout) MENU_TIMEOUT=${2:-}; [ -n "$MENU_TIMEOUT" ] || { echo "--menu-timeout 需要 N" >&2; exit 2; }; shift 2 ;;
		--help|-h) sed -n '2,40p' "$0"; exit 0 ;;
		--) shift; while [ $# -gt 0 ]; do POSITIONAL+=("$1"); shift; done ;;
		-*) echo "未知参数: $1" >&2; exit 2 ;;
		*) POSITIONAL+=("$1"); shift ;;
	esac
done
IMAGE=${POSITIONAL[0]:-$ROOT/device/out/vk188-bootfiles/Image}
INITRD=${POSITIONAL[1]:-$ROOT/device/out/initramfs-slim.cpio.gz}

if [ "$MENU_QMP" = 0 ]; then
	[ -z "$ARTIFACTS$MENU_CFG$MENU_TIMEOUT" ] && [ "$ARM" = all ] || {
		echo "--artifacts/--menu-cfg/--arm/--menu-timeout 仅用于 --menu-qmp" >&2; exit 2; }
fi

[ -f "$IMAGE" ] || { echo "缺 $IMAGE" >&2; exit 2; }
[ -f "$INITRD" ] || { echo "缺 $INITRD" >&2; exit 2; }
[ -f "$BIOS" ] || { echo "缺 $BIOS（apt install qemu-efi-aarch64）" >&2; exit 2; }
command -v mkfs.vfat >/dev/null || { echo "缺 mkfs.vfat（dosfstools）" >&2; exit 2; }
python3 -c 'import pyfatfs' 2>/dev/null || pip install --user --break-system-packages --quiet pyfatfs

# ==========================================================================
# 默认全链：每次新建目录，既不清除并发任务的产物，也不复用旧判据。
# ==========================================================================
if [ "$MENU_QMP" = 0 ]; then
	W=$(mktemp -d -- "${QFC_TMPDIR:-/tmp}/qfc-XXXXXX") || exit 2
	echo "[qemu] workdir=$W"
	# 1) GRUB standalone（含 search_fs_file；菜单内嵌）
	cat > "$W/menu.cfg" <<'EOF'
set timeout=2
menuentry "qemu-smoke" {
  search --no-floppy --file --set=root /boot/Image
  linux ($root)/boot/Image console=ttyAMA0,115200 earlycon=pl011,0x09000000 keep_bootcon loglevel=8 ignore_loglevel panic=-1
  initrd ($root)/boot/initrd.img
}
EOF
	WORK=$W/grub-build MODULES="$GRUB_MODULES" \
	  CFG=$W/menu.cfg GRUB_FONT_SIZE=40 bash "$ROOT/uefi/grub-esp/scripts/grub-arm64-standalone.sh" >&2 || exit 3

	# 2) 真 FAT32 ESP（≈100 MB 够 64 MiB Image + initrd；不使用 vvfat，见头注）
	dd if=/dev/zero of="$W/esp.img" bs=1M count=320 2>/dev/null || exit 3
	mkfs.vfat -n ELDENQEMU "$W/esp.img" >/dev/null || exit 3
	python3 - "$W/esp.img" "$W/grub-build/grubaa64.efi" "$IMAGE" "$INITRD" <<'PY' || exit 3
import sys
from pyfatfs.PyFatFS import PyFatFS
img, efi, image, initrd = sys.argv[1:5]
fs = PyFatFS(img)
for d in ('/EFI','/EFI/BOOT','/boot'):
    try: fs.makedir(d)
    except Exception: pass
for src, dst in ((efi,'/EFI/BOOT/BOOTAA64.EFI'), (image,'/boot/Image'), (initrd,'/boot/initrd.img')):
    with open(src,'rb') as f, fs.openbin(dst,'w') as o:
        while True:
            b = f.read(1<<20)
            if not b: break
            o.write(b)
fs.close()
PY

	# 3) 跑 QEMU（ramfb + 串口文件；最多 180 s）
	timeout 180 $QEMU -M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 4 \
	  -bios "$BIOS" -drive "file=$W/esp.img,format=raw,if=virtio" \
	  -display none -device ramfb -serial "file:$W/serial.log" \
	  -monitor "unix:$W/mon.sock,server,nowait" >/dev/null 2>&1 &
	QPID=$!
	# 等到「判据都出现」或超时再杀（★ 2026-11-27 修：原实现一看到 `Linux version` 就 kill，
	# 而 J3/J4 发生在 20–40 s 之后 ⇒ 两条判据**结构上不可能 PASS**，基线同样 2/4（假红）。
	# 现在的语义：轮询到 J3+J4 都出现（提前收工）或 BOOT_WAIT 秒到点；两种都只杀 QEMU，不改判据。）
	_t0=$(date +%s)
	for _ in $(seq 1 $((BOOT_WAIT / 3))); do
		[ -e "$W/serial.log" ] || { sleep 3; continue; }
		grep -aq "Run /init as init process" "$W/serial.log" 2>/dev/null && \
		  grep -aq "Console: switching to colour" "$W/serial.log" 2>/dev/null && break
		[ $(( $(date +%s) - _t0 )) -ge "$BOOT_WAIT" ] && break
		sleep 3
	done
	kill $QPID 2>/dev/null; wait $QPID 2>/dev/null
	echo "[qemu] 用时 $(( $(date +%s) - _t0 )) s（上限 ${BOOT_WAIT}s）"

	# 4) 判据
	pass=0
	chk() { if grep -aq "$1" "$W/serial.log"; then echo "PASS: $2"; pass=$((pass+1)); else echo "FAIL: $2"; fi; }
	chk "Linux version"                    "J1 Linux version（内核真跑起来）"
	chk "efi: EFI v"                       "J2 EFI-stub 交接（非 -kernel 直装）"
	chk "Run /init as init process"        "J3 initramfs 执行到 /init"
	chk "Console: switching to colour"     "J4 ramfb fbcon 有后端（simpledrm）"
	echo "---- serial.log: $W/serial.log"
	[ "$KEEP" = 1 ] || rm -rf -- "$W"
	[ "$pass" = 4 ] && { echo "== FULL-CHAIN PASS (4/4)"; exit 0; } || { echo "== FULL-CHAIN FAIL ($pass/4)"; exit 1; }
fi

# ==========================================================================
# --menu-qmp：GRUB 菜单 QMP 自动化（Q-1..Q-6；纯主机，零设备）
# ==========================================================================
case "$ARM" in
	all|positive|wrong-entry|timeout|reboot-no-linux) : ;;
	*) echo "--arm 只允许 all|positive|wrong-entry|timeout|reboot-no-linux（收到 '$ARM'）" >&2; exit 2 ;;
esac
if [ -n "$MENU_TIMEOUT" ]; then
	case "$MENU_TIMEOUT" in
		-1|''|*[!0-9]*) echo "--menu-timeout 必须是整数（可 -1）" >&2; exit 2 ;;
	esac
fi
MENU_CFG=${MENU_CFG:-$ROOT/uefi/grub-esp/scripts/grub-menu-qemu.cfg}
[ -f "$MENU_CFG" ] || { echo "缺菜单 cfg: $MENU_CFG" >&2; exit 2; }
[ -x "$ASSERT_SH" ] || { echo "缺断言辅助或不可执行: $ASSERT_SH" >&2; exit 2; }
command -v compare >/dev/null || { echo "缺 ImageMagick compare（断言 Q-2 需要）" >&2; exit 2; }
python3 -c 'import PIL' 2>/dev/null || { echo "缺 python3 PIL（判 screendump 非黑占比需要）" >&2; exit 2; }

if [ -n "$ARTIFACTS" ]; then
	ART=$ARTIFACTS
	if [ -e "$ART" ] && [ -n "$(ls -A "$ART" 2>/dev/null)" ]; then
		echo "artifacts 目录非空（禁复用旧产物）: $ART" >&2; exit 2
	fi
else
	ART=$ROOT/uefi/reports/artifacts/uefi-grub-qemu-$(date -u +%Y%m%dT%H%M%SZ)
	[ -e "$ART" ] && ART="${ART}-$$"
fi
mkdir -p "$ART" || exit 2
ART=$(cd "$ART" && pwd)
TOPW=$(mktemp -d /tmp/qfc-grubmenu-XXXXXX) || exit 2
ARM_WORK=$TOPW/work

Q1_LINE="SKIP Q-1 menu-ready（--arm 未选 positive）"
Q2_LINE="SKIP Q-2 highlight（--arm 未选 positive）"
Q3_LINE="SKIP Q-3 positive（--arm 未选 positive）"
Q4_LINE="SKIP Q-4 wrong-entry（--arm 未选 wrong-entry）"
Q5_LINE="SKIP Q-5 timeout（--arm 未选 timeout）"
Q6_LINE="SKIP Q-6 reboot-no-linux（--arm 未选 reboot-no-linux）"

# 菜单驱动（QMP）：等菜单就绪（screendump 非黑稳定两帧）→ 按臂发键/截屏。
# 参数：$1=工作区 $2=产物目录(absolute) $3=arm
menu_drive() {
	python3 - "$1" "$2" "$3" >"$2/qmp-drive.log" 2>&1 <<'PY'
import json, os, socket, sys, time
W, ART, ARM = sys.argv[1], sys.argv[2], sys.argv[3]

def connect(path, timeout=30.0):
    end = time.time() + timeout
    last = None
    while True:
        s = None
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(30)
            s.connect(path)
            f = s.makefile("rw", encoding="utf-8", newline="\n")
            line = f.readline()
            if not line:
                raise OSError("EOF before greeting")
            return s, f, json.loads(line)
        except (OSError, ValueError) as e:
            last = e
            if s is not None:
                try: s.close()
                except OSError: pass
            if time.time() >= end:
                raise SystemExit(f"Q-1 FAIL: qmp 连不上 {path}（{last}）")
            time.sleep(0.1)

sock = os.path.join(W, "qmp.sock")
s, f, greeting = connect(sock)
tr = open(os.path.join(ART, "qmp-transcript.jsonl"), "w", encoding="utf-8")
tr.write(json.dumps(greeting) + "\n"); tr.flush()

def qmp(obj):
    f.write(json.dumps(obj) + "\n"); f.flush()
    while True:
        line = f.readline()
        if not line:
            raise SystemExit("FAIL: qmp 对端关闭")
        if not line.endswith("\n"):
            line += "\n"
        tr.write(line); tr.flush()
        r = json.loads(line)
        if "event" in r and "return" not in r and "error" not in r:
            continue
        if r.get("error"):
            raise SystemExit(f"FAIL: qmp error {r}")
        return r

qmp({"execute": "qmp_capabilities"})

from PIL import Image

def shot(name):
    p = os.path.join(ART, name)
    if os.path.exists(p):
        os.unlink(p)
    qmp({"execute": "screendump", "arguments": {"filename": p, "format": "png"}})
    return p

def stats(p):
    im = Image.open(p).convert("RGB")
    raw = im.tobytes()
    px = len(raw) // 3
    nb = 0
    for i in range(0, len(raw), 3):
        if raw[i] + raw[i + 1] + raw[i + 2] > 30:
            nb += 1
    return nb / px, os.path.getsize(p), im.size

def key(qcode):
    qmp({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": qcode}], "hold-time": 50}})

# Q-1 菜单就绪：非黑占比 > 0.5%，且连续两帧占比/字节数稳定（容忍倒计时文字刷新）
poll = open(os.path.join(ART, "poll.log"), "w", encoding="utf-8")
prev = None
ready = False
for i in range(45):
    p = shot("poll.png")
    ratio, size, dim = stats(p)
    poll.write(f"t={i:02d} ratio={ratio:.6f} size={size} dim={dim[0]}x{dim[1]}\n"); poll.flush()
    if (prev is not None and ratio > 0.005 and prev[0] > 0.005
            and abs(ratio - prev[0]) < 0.002
            and abs(size - prev[1]) <= max(64, int(prev[1] * 0.02))):
        ready = True
        break
    prev = (ratio, size)
    time.sleep(1)
poll.close()
if not ready:
    tr.close(); s.close()
    raise SystemExit("Q-1 FAIL: 45s 内 screendump 未检测到稳定非空菜单")
ratio, size, dim = stats(p)
os.replace(os.path.join(ART, "poll.png"), os.path.join(ART, "menu-00.png"))
print(f"Q-1 PASS: 菜单就绪 ratio={ratio:.4f} size={size} dim={dim[0]}x{dim[1]}")

if ARM == "positive":
    time.sleep(0.2)
    shot("menu-still.png")          # 无按键静置基线（Q-2）
    key("down"); time.sleep(0.4); shot("menu-01.png")
    key("up");   time.sleep(0.4); shot("menu-02.png")
    key("ret")
elif ARM == "wrong-entry":
    key("down"); time.sleep(0.3); key("ret")
elif ARM == "reboot-no-linux":
    key("down"); time.sleep(0.3); key("down"); time.sleep(0.3); key("ret")
elif ARM == "timeout":
    pass                            # 不按键，等 set timeout= 自动选默认项
else:
    tr.close(); s.close()
    raise SystemExit(f"FAIL: unknown arm {ARM}")
tr.close(); s.close()
PY
}

record_arm() { # $1=arm → 0 ok / 1 fail
	local arm=$1 adir w tmo cfg_src drv_rc hrc src rc out t0
	case "$arm" in
		positive)        adir=$ART ;;
		wrong-entry)     adir=$ART/negative-wrong-entry ;;
		timeout)         adir=$ART/negative-timeout ;;
		reboot-no-linux) adir=$ART/negative-reboot ;;
	esac
	mkdir -p "$adir" || return 1
	w=$ARM_WORK/$arm
	rm -rf "$w"; mkdir -p "$w"

	# 菜单 cfg（timeout 臂缺省覆盖 timeout=5；其余用 cfg 原值，或 --menu-timeout 显式覆盖）
	tmo=$MENU_TIMEOUT
	if [ "$arm" = timeout ] && [ -z "$tmo" ]; then tmo=5; fi
	cfg_src=$MENU_CFG
	cp "$cfg_src" "$w/menu.cfg" || return 1
	if [ -n "$tmo" ]; then
		grep -qE '^set[[:space:]]+timeout=' "$w/menu.cfg" || {
			echo "FAIL: cfg 无 set timeout= 行，无法覆盖为 $tmo" >&2; return 1; }
		sed -E -i "s/^set[[:space:]]+timeout=.*/set timeout=$tmo/" "$w/menu.cfg"
	fi
	cp "$w/menu.cfg" "$adir/menu.cfg"
	echo "[$arm] cfg=$cfg_src timeout=${tmo:-<cfg 原值>} artifacts=$adir"

	# GRUB standalone + FAT32 ESP（共享 grub-build 缓存，避免每臂重下 deb）
	WORK=$TOPW/grub-build MODULES="$GRUB_MODULES" CFG=$w/menu.cfg GRUB_FONT_SIZE=40 \
	  bash "$ROOT/uefi/grub-esp/scripts/grub-arm64-standalone.sh" >"$adir/grub-build.log" 2>&1 || {
		echo "[$arm] FAIL: grub-arm64-standalone 失败（见 $adir/grub-build.log）" >&2; return 1; }
	dd if=/dev/zero of="$w/esp.img" bs=1M count=320 2>/dev/null || return 1
	mkfs.vfat -n ELDENQEMU "$w/esp.img" >/dev/null || return 1
	python3 - "$w/esp.img" "$TOPW/grub-build/grubaa64.efi" "$IMAGE" "$INITRD" <<'PY' || return 1
import sys
from pyfatfs.PyFatFS import PyFatFS
img, efi, image, initrd = sys.argv[1:5]
fs = PyFatFS(img)
for d in ('/EFI','/EFI/BOOT','/boot'):
    try: fs.makedir(d)
    except Exception: pass
for src, dst in ((efi,'/EFI/BOOT/BOOTAA64.EFI'), (image,'/boot/Image'), (initrd,'/boot/initrd.img')):
    with open(src,'rb') as f, fs.openbin(dst,'w') as o:
        while True:
            b = f.read(1<<20)
            if not b: break
            o.write(b)
fs.close()
PY

	# QEMU：-qmp + xhci/usb-kbd（QMP send-key 只有存在输入设备时才能到 GRUB）+ -no-reboot（reboot 臂自然退出）
	timeout 240 "$QEMU" -M virt,acpi=off -cpu cortex-a72 -m 2048 -smp 4 \
	  -bios "$BIOS" -drive file=$w/esp.img,format=raw,if=virtio \
	  -display none -device ramfb \
	  -device qemu-xhci -device usb-kbd \
	  -serial file:$adir/serial.log \
	  -qmp unix:$w/qmp.sock,server=on,wait=off -no-reboot \
	  >"$adir/qemu-stdout.log" 2>&1 &
	local qpid=$!

	# QMP 菜单驱动
	menu_drive "$w" "$adir" "$arm"
	drv_rc=$?
	cat "$adir/qmp-drive.log"
	if [ "$drv_rc" -ne 0 ]; then
		[ -s "$adir/qemu-stdout.log" ] && tail -5 "$adir/qemu-stdout.log" >&2
		kill "$qpid" 2>/dev/null; wait "$qpid" 2>/dev/null
		return 1
	fi

	# 等内核/退出
	t0=$(date +%s)
	if [ "$arm" = reboot-no-linux ]; then
		while kill -0 "$qpid" 2>/dev/null; do
			[ $(( $(date +%s) - t0 )) -ge 30 ] && break
			sleep 1
		done
	else
		for _ in $(seq 1 $((BOOT_WAIT / 3))); do
			if [ -f "$adir/serial.log" ] && \
			   grep -aq "Run /init as init process" "$adir/serial.log" 2>/dev/null && \
			   grep -aq "Console: switching to colour" "$adir/serial.log" 2>/dev/null; then
				break
			fi
			kill -0 "$qpid" 2>/dev/null || break
			[ $(( $(date +%s) - t0 )) -ge "$BOOT_WAIT" ] && break
			sleep 3
		done
	fi
	kill "$qpid" 2>/dev/null; wait "$qpid" 2>/dev/null
	echo "[$arm] 用时 $(( $(date +%s) - t0 )) s（上限 $([ "$arm" = reboot-no-linux ] && echo 30 || echo "$BOOT_WAIT")s）"

	# 断言
	rc=0
	case "$arm" in
		positive)
			Q1_LINE="PASS Q-1 menu-ready: $(grep -a '^Q-1 PASS: ' "$adir/qmp-drive.log" | head -1 | sed 's/^Q-1 PASS: //')"
			Q2_LINE=$("$ASSERT_SH" highlight "$adir" 2>&1); hrc=$?
			echo "$Q2_LINE"
			[ "$hrc" -eq 0 ] || rc=1
			Q3_LINE=$("$ASSERT_SH" serial positive "$adir/serial.log" "$adir/serial-assert.txt" 2>&1); src=$?
			echo "$Q3_LINE"
			[ "$src" -eq 0 ] || rc=1 ;;
		wrong-entry)
			Q4_LINE=$("$ASSERT_SH" serial wrong-entry "$adir/serial.log" "$adir/serial-assert.txt" 2>&1); src=$?
			echo "$Q4_LINE"
			[ "$src" -eq 0 ] || rc=1 ;;
		timeout)
			Q5_LINE=$("$ASSERT_SH" serial timeout "$adir/serial.log" "$adir/serial-assert.txt" 2>&1); src=$?
			echo "$Q5_LINE"
			[ "$src" -eq 0 ] || rc=1 ;;
		reboot-no-linux)
			Q6_LINE=$("$ASSERT_SH" serial reboot-no-linux "$adir/serial.log" "$adir/serial-assert.txt" 2>&1); src=$?
			echo "$Q6_LINE"
			[ "$src" -eq 0 ] || rc=1 ;;
	esac
	return "$rc"
}

ALL_PASS=1
run_one() { # $1=arm
	local arm=$1 msg
	if record_arm "$arm"; then return 0; fi
	ALL_PASS=0
	case "$arm" in
		positive)
			if ! grep -qa '^Q-1 PASS' "$ART/qmp-drive.log" 2>/dev/null; then
				msg=$(grep -aE '^Q-1 FAIL|^FAIL:' "$ART/qmp-drive.log" 2>/dev/null | head -1)
				Q1_LINE="FAIL Q-1 menu-ready（positive）: ${msg:-见 $ART/qmp-drive.log}"
				Q2_LINE="FAIL/SKIP Q-2 highlight（Q-1 未过）"
				Q3_LINE="FAIL Q-3 positive: 前置失败（Q-1 未过）"
			else
				case "$Q2_LINE" in PASS*|FAIL*) : ;; *) Q2_LINE="FAIL Q-2 highlight: 前置失败（见 $ART/qmp-drive.log）" ;; esac
				case "$Q3_LINE" in PASS*|FAIL*) : ;; *) Q3_LINE="FAIL Q-3 positive: 前置失败（见 $ART/serial.log）" ;; esac
			fi ;;
		wrong-entry) case "$Q4_LINE" in PASS*|FAIL*) : ;; *) Q4_LINE="FAIL Q-4 wrong-entry: 前置失败（见 $ART/negative-wrong-entry/）" ;; esac ;;
		timeout) case "$Q5_LINE" in PASS*|FAIL*) : ;; *) Q5_LINE="FAIL Q-5 timeout: 前置失败（见 $ART/negative-timeout/）" ;; esac ;;
		reboot-no-linux) case "$Q6_LINE" in PASS*|FAIL*) : ;; *) Q6_LINE="FAIL Q-6 reboot-no-linux: 前置失败（见 $ART/negative-reboot/）" ;; esac ;;
	esac
}

if [ "$ARM" = all ]; then
	for a in positive wrong-entry timeout reboot-no-linux; do run_one "$a"; done
else
	run_one "$ARM"
fi

# 收尾：清工作区/确认自己的 QEMU 已退出（全局余量只记录，避免误伤并行跑步）
[ "$KEEP" = 1 ] || rm -rf "$TOPW"
RESIDUAL=$(ps -eo comm | grep -cx qemu-system-aar || true)

{
	echo "# uefi-grub-qemu fixture summary（L2 QEMU 预演轨；纯主机，零设备）"
	echo "layer=L2"
	echo "mode=qemu-menu-qmp"
	echo "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	echo "arm=${ARM}"
	echo "artifacts=${ART}"
	echo "image=${IMAGE}"
	echo "initrd=${INITRD}"
	echo "hil=未执行（需设备窗口 + HIL 件；L2 通过不得写成设备/双系统已验证）"
	echo "qemu_system_aarch64_residual_procs=${RESIDUAL}"
	echo "$Q1_LINE"
	echo "$Q2_LINE"
	echo "$Q3_LINE"
	echo "$Q4_LINE"
	echo "$Q5_LINE"
	echo "$Q6_LINE"
	echo "result=$([ "$ALL_PASS" = 1 ] && echo PASS || echo FAIL)"
} > "$ART/summary.txt"

echo "---- summary: $ART/summary.txt"
cat "$ART/summary.txt"
if [ "$ALL_PASS" = 1 ]; then
	echo "== GRUB-MENU QMP PASS"
	exit 0
else
	echo "== GRUB-MENU QMP FAIL"
	exit 1
fi
