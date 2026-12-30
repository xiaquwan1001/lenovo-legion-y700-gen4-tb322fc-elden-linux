#!/bin/bash
# device-test.sh — vk214 pstore/ram v3 真机零写盘 fastboot boot 验证。
#
# 调用方必须已持有 dev-lease（建议 --mode critical）；本脚本自身只做：
#   预部署模块（写设备 /lib/modules/<UTS>，由 deploy-modules.sh 备份/读回）
#   → Linux reboot bootloader → fastboot boot 指定镜像（不写 boot_b）
#   → 等 SSH、采集候选内核证据 → 可选 quick regression
#   → reboot 回原 b 槽生产内核并核对 UTS/boot_id/boot_b sha。
#
# 用法：
#   SER=<serial> bash the/script <boot.img> <artifacts-dir> <modules.tar.gz> <UTS> <overlap|nonoverlap>
#
# 输出：artifacts-dir 下 pre-state / candidate-state / candidate-dmesg /
#       candidate-params / fb-boot / regression / post-state / run-summary；
#       stdout/stderr 同时落 run.log。
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../../../.." && pwd)
SER=${SER:-}
TAB=${TAB:-root@192.168.7.1}
BOOT_IMG=${1:-}
ART=${2:-}
BUNDLE=${3:-}
UTS=${4:-}
MODE=${5:-overlap}
[ -n "$SER" ] && [ -n "$BOOT_IMG" ] && [ -n "$ART" ] && [ -n "$BUNDLE" ] && [ -n "$UTS" ] || {
	echo "usage: SER=<serial> $0 <boot.img> <artifacts-dir> <modules.tar.gz> <UTS> <overlap|nonoverlap>" >&2
	exit 2
}
[ -f "$BOOT_IMG" ] && [ -f "$BUNDLE" ] || { echo "missing boot image or module bundle" >&2; exit 2; }
mkdir -p "$ART"
ART=$(cd "$ART" && pwd)
cd "$ROOT"

TAB=$TAB
. "$ROOT/device/scripts/lib-fastboot.sh"
S() { timeout "${2:-25}" ssh -o BatchMode=yes -o ConnectTimeout=8 \
	-o ServerAliveInterval=5 -o ServerAliveCountMax=2 \
	-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
	"$TAB" "$@"; }

wait_old_boot() { # wait_old_boot <max_s> <forbidden_bootid> <want_uts>
	local max=${1:-180} bad=$2 want=$3 t0=$SECONDS out u b
	while [ $((SECONDS - t0)) -lt "$max" ]; do
		out=$(timeout 10 ssh -o BatchMode=yes -o ConnectTimeout=2 \
			-o ServerAliveInterval=2 -o ServerAliveCountMax=1 \
			-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
			"$TAB" 'uname -r; cat /proc/sys/kernel/random/boot_id' 2>/dev/null) || { sleep 3; continue; }
		u=$(printf '%s\n' "$out" | sed -n '1p' | tr -d '\r')
		b=$(printf '%s\n' "$out" | sed -n '2p' | tr -d '\r')
		if [ -n "$u" ] && [ "$u" = "$want" ] && [ "$b" != "$bad" ]; then
			echo "[device-test] restored to production: uts=$u boot_id=$b after $((SECONDS - t0))s"
			return 0
		fi
		sleep 3
	done
	echo "[device-test] restore wait timeout (${max}s) last uts=$u boot_id=$b" >&2
	return 1
}

echo "== [1/8] pre-state ($(date -Is)) =="
{
	echo "CAPTURE_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	S 'printf "UTS=%s\nBOOT_ID=%s\n" "$(uname -r)" "$(cat /proc/sys/kernel/random/boot_id)"; cat /proc/cmdline; sha256sum /dev/disk/by-partlabel/boot_b; sha256sum /boot/grub/grub.cfg; ls -l /boot; systemctl --failed --no-legend | wc -l'
} > "$ART/pre-state.txt" 2>&1
cat "$ART/pre-state.txt"
pre_uts=$(sed -n 's/^UTS=//p' "$ART/pre-state.txt" | tr -d '\r')
pre_bootid=$(sed -n 's/^BOOT_ID=//p' "$ART/pre-state.txt" | tr -d '\r')
pre_bootb=$(grep ' /dev/disk/by-partlabel/boot_b$' "$ART/pre-state.txt" | awk '{print $1}')
echo "pre_uts=$pre_uts pre_bootid=$pre_bootid pre_boot_b=$pre_bootb"
[ -n "$pre_uts" ] && [ "$pre_uts" != "$UTS" ] || { echo "pre-state UTS invalid or already target" >&2; exit 1; }

echo "== [2/8] deploy modules ($(date -Is)) =="
if [ "${SKIP_DEPLOY:-0}" = 1 ]; then
	echo "SKIP_DEPLOY=1: assume $UTS modules already deployed" | tee "$ART/deploy-modules.log"
else
	DEPLOY_ANY_UTS=1 "$ROOT/kernel/build/scripts/deploy-modules.sh" \
		--bundle "$BUNDLE" --uts "$UTS" --lock 2>&1 | tee "$ART/deploy-modules.log"
	[ "${PIPESTATUS[0]}" = 0 ] || { echo "deploy-modules failed" >&2; exit 1; }
fi

echo "== [3/8] reboot to bootloader ($(date -Is)) =="
timeout -k 2 10 ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no \
	-o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$TAB" 'reboot bootloader' \
	> "$ART/reboot-to-bootloader.log" 2>&1 || true
fb=0
for _ in $(seq 1 60); do
	if FBTO=5 fbx getvar current-slot >/dev/null 2>&1; then fb=1; break; fi
	sleep 2
done
if [ "$fb" != 1 ]; then
	echo "fastboot not available after reboot" >&2
	timeout 10 fastboot devices > "$ART/fastboot-site.txt" 2>&1 || true
	exit 1
fi
FBTO=10 fbx getvar current-slot || true
printf '%s\n' "$_FB_OUT" > "$ART/fb-check.txt"
cat "$ART/fb-check.txt"
slot=$(printf '%s\n' "$_FB_OUT" | sed -n 's/^current-slot: *//p' | tr -d '\r' | head -1)
[ "$slot" = b ] || { echo "active slot=$slot != b; abort fastboot boot" >&2; exit 1; }

echo "== [4/8] fastboot boot $BOOT_IMG ($(date -Is)) =="
SER="$SER" "$ROOT/device/scripts/fb-boot.sh" "$BOOT_IMG" > "$ART/fb-boot.log" 2>&1
fb_rc=$?
cat "$ART/fb-boot.log"
[ "$fb_rc" = 0 ] || echo "[device-test] WARN fastboot boot rc=$fb_rc (continue SSH probe)"

echo "== [5/8] wait SSH candidate ($(date -Is)) =="
SSH_OK=0
if wait_ssh_up 180 3 | tee "$ART/wait-ssh-candidate.log"; then SSH_OK=1; fi
cand_bootid=""
if [ "$SSH_OK" = 1 ]; then
	{
		echo "UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		S 'uname -a; uname -r; cat /proc/sys/kernel/random/boot_id; cat /proc/cmdline; systemctl --failed --no-legend | wc -l; lsmod | wc -l; ls -l /sys/class/drm/renderD128 /dev/fastrpc-adsp 2>&1; cat /proc/asound/cards 2>/dev/null'
	} > "$ART/candidate-state.txt" 2>&1
	S dmesg > "$ART/candidate-dmesg.txt" 2>&1 || true
	{
		echo '-- chosen initrd --'
		for f in linux,initrd-start linux,initrd-end; do
			printf '%s=' "$f"
			S "od -An -tx1 /proc/device-tree/chosen/$f | tr -d ' \\n'" | tr -d '\r'
			echo
		done
		echo '-- ramoops dt --'
		S 'for n in /proc/device-tree/reserved-memory/ramoops*; do echo NODE=$n; for p in status reg record-size console-size pmsg-size; do printf "%s=" "$p"; od -An -tx1 "$n/$p" 2>/dev/null | tr -d " \\n"; echo; done; done'
		echo '-- ramoops params --'
		S 'for p in /sys/module/ramoops/parameters/*; do printf "%s=" "$(basename "$p")"; cat "$p"; done'
		echo '-- fs pstore --'
		S 'ls -la /sys/fs/pstore'
	} > "$ART/candidate-params.txt" 2>&1
	cand_bootid=$(sed -n 's/^CANDIDATE_BOOT_ID=//p' "$ART/candidate-state.txt")
	cand_bootid=$(S 'cat /proc/sys/kernel/random/boot_id' | tr -d '\r')
	echo "candidate_boot_id=$cand_bootid"
	echo '-- dmesg key lines --'
	grep -Ei 'Initramfs|initrd|ramoops|pstore|Run /init|broken padding|no cpio|Kernel panic|Oops|Unable to handle' "$ART/candidate-dmesg.txt" | tail -80 || true
	ATSPI_PROBE="$ROOT/phosh/ux/scripts/atspi-probe.sh" \
		DEVICE_REGRESSION_OUT="$ART/device-regression" \
		bash "$ROOT/device/scripts/device-regression.sh" --quick --json \
		> "$ART/regression.json" 2> "$ART/regression.log" || true
	echo '-- regression summary --'
	grep -oE '"summary":\{[^}]*\}' "$ART/regression.json" | head -1 || true
else
	{
		echo "SSH_OK=0 mode=$MODE time=$(date -Is)"
		echo '-- fastboot devices --'; timeout 10 fastboot devices 2>&1 || true
		echo '-- fastboot vars --'
		for k in current-slot product slot-successful:a slot-successful:b slot-unbootable:a slot-unbootable:b; do
			FBTO=5 fbx getvar "$k" || true
			printf '%s\n' "$_FB_OUT"
		done
		echo '-- lsusb --'; lsusb 2>/dev/null | grep -E '18d1:|17ef:|05c6:' || true
	} > "$ART/fastboot-site.txt" 2>&1
	cat "$ART/fastboot-site.txt"
	# 若回了 fastboot，发送 reboot 回原 b 槽（boot_b 从未写）
	if FBTO=10 fbx reboot > "$ART/restore-fastboot-reboot.log" 2>&1; then :; fi
fi

echo "== [6/8] restore production b-slot ($(date -Is)) =="
# 候选成功时先 reboot；候选失败时上面可能已从 fastboot reboot（或需等待设备回落）
if [ "$SSH_OK" = 1 ]; then
	timeout -k 2 10 ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no \
		-o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$TAB" 'reboot' \
		> "$ART/reboot-restore.log" 2>&1 || true
fi
restored=0
if wait_old_boot 220 "${cand_bootid:-none}" "$pre_uts" | tee "$ART/restore-wait.log"; then restored=1; fi

echo "== [7/8] post-state =="
{
	echo "CAPTURE_UTC=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	S 'printf "UTS=%s\nBOOT_ID=%s\n" "$(uname -r)" "$(cat /proc/sys/kernel/random/boot_id)"; cat /proc/cmdline; sha256sum /dev/disk/by-partlabel/boot_b; sha256sum /boot/grub/grub.cfg; systemctl --failed --no-legend | wc -l'
} > "$ART/post-state.txt" 2>&1 || true
cat "$ART/post-state.txt" 2>/dev/null || true
post_uts=$(sed -n 's/^UTS=//p' "$ART/post-state.txt" | tr -d '\r')
post_bootid=$(sed -n 's/^BOOT_ID=//p' "$ART/post-state.txt" | tr -d '\r')
post_bootb=$(grep ' /dev/disk/by-partlabel/boot_b$' "$ART/post-state.txt" | awk '{print $1}')

echo "== [8/8] summary =="
{
	echo "mode=$MODE"
	echo "image=$BOOT_IMG"
	echo "image_sha256=$(python3 "$ROOT/device/scripts/odirect-sha.py" --tsv --require-odirect "$BOOT_IMG" | awk -F'\t' '{print $3}')"
	echo "modules_uts=$UTS"
	echo "pre_uts=$pre_uts"
	echo "pre_boot_id=$pre_bootid"
	echo "pre_boot_b_sha=$pre_bootb"
	echo "candidate_ssh_ok=$SSH_OK"
	echo "candidate_boot_id=$cand_bootid"
	echo "restored=$restored"
	echo "post_uts=$post_uts"
	echo "post_boot_id=$post_bootid"
	echo "post_boot_b_sha=$post_bootb"
	if grep -q 'refusing ramoops .*overlaps initrd pages' "$ART/candidate-dmesg.txt" 2>/dev/null; then echo "candidate_refusal=yes"; else echo "candidate_refusal=no"; fi
	if grep -qE 'ramoops.*using 0x[0-9a-f]+@0x' "$ART/candidate-dmesg.txt" 2>/dev/null; then echo "candidate_registered=yes"; else echo "candidate_registered=no"; fi
	if grep -qE 'Initramfs unpacking failed|broken padding|no cpio magic|Kernel panic|Oops:' "$ART/candidate-dmesg.txt" 2>/dev/null; then echo "candidate_unpack_or_panic=yes"; else echo "candidate_unpack_or_panic=no"; fi
} | tee "$ART/run-summary.txt"

if [ "$SSH_OK" = 1 ] && [ "$restored" = 1 ] && [ "$post_uts" = "$pre_uts" ] && [ "$post_bootb" = "$pre_bootb" ]; then
	echo "[device-test] PASS: candidate booted and production restored; verdict based on candidate-state/dmesg"
	exit 0
fi
echo "[device-test] INCOMPLETE: SSH_OK=$SSH_OK restored=$restored post_uts=$post_uts post_boot_b=$post_bootb" >&2
exit 1
