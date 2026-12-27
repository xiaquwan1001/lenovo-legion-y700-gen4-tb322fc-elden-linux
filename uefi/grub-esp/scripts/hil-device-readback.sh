#!/bin/sh
# hil-device-readback.sh — 设备侧只读读回片段（POSIX sh；经 `device-ctl put ... /tmp/elden-hil-readback.sh --mode 755` 后 `sh` 执行）
#
# 依据：uefi/grub-esp/drafts/fixture-draft-20261226.md §3.3 H-4/H-5/H-6、§5.1/§5.2、§5.2 P0-4。
# 纪律：只读（不改分区、不写文件、不重启、不联网）；所有输出走 stdout（宿主重定向落 artifacts）。
#       外部命令一律 timeout -k 包住；缺块设备/缺工具输出 MISSING/ERR，不中断整份读回。
#
# 用法：sh /tmp/elden-hil-readback.sh
# 覆盖：/proc/cmdline、uname -r、boot_id、槽(qbootctl)、misc 头 4K、dtbo_a/b sha+首 4B、
#       boot_b/vbmeta_b/vendor_boot_b/recovery_b(前 16405 块)、LUN0/LUN4 GPT 主备表、
#       linux17:/boot 文件、/sys/firmware/efi、dmesg 关键字（broken padding / no cpio magic / ramoops）。
set -u

PL=/dev/disk/by-partlabel
echo "== hil-device-readback (read-only) =="

dev_of() { readlink -f "$PL/$1" 2>/dev/null || true; }

is_block() {
	_d=$(dev_of "$1")
	[ -n "$_d" ] && [ -b "$_d" ]
}

full_sha() { # $1=label → sha256 or MISSING/ERR
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_v=$(timeout -k 5 180 sha256sum "$_d" 2>/dev/null | awk '{print $1}')
		[ -n "$_v" ] && echo "$_v" || echo ERR
	else
		echo MISSING
	fi
}

head4k_sha() { # $1=label → 头 4 KiB sha256
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_v=$(timeout -k 5 60 dd if="$_d" bs=4096 count=1 2>/dev/null | sha256sum | awk '{print $1}')
		[ -n "$_v" ] && echo "$_v" || echo ERR
	else
		echo MISSING
	fi
}

head4k_hex32() { # $1=label → 头 32 字节 hex
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_v=$(timeout -k 5 60 dd if="$_d" bs=4096 count=1 2>/dev/null | od -An -tx1 -N 32 2>/dev/null | tr -d ' \n')
		[ -n "$_v" ] && echo "$_v" || echo ERR
	else
		echo MISSING
	fi
}

first4_hex() { # $1=label → 首 4 字节 hex（dtbo 合法性）
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_v=$(timeout -k 5 60 dd if="$_d" bs=4096 count=1 2>/dev/null | od -An -tx1 -N 4 2>/dev/null | tr -d ' \n')
		[ -n "$_v" ] && echo "$_v" || echo ERR
	else
		echo MISSING
	fi
}

rec_head_sha() { # $1=label $2=blocks(4096) → 前 N 块 sha256
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_v=$(timeout -k 5 120 dd if="$_d" bs=4096 count="$2" 2>/dev/null | sha256sum | awk '{print $1}')
		[ -n "$_v" ] && echo "$_v" || echo ERR
	else
		echo MISSING
	fi
}

part_size() { # $1=label
	if is_block "$1"; then
		_d=$(dev_of "$1")
		_s=$(timeout -k 5 10 blockdev --getsize64 "$_d" 2>/dev/null || true)
		[ -n "$_s" ] && echo "$_s" || echo ERR
	else
		echo MISSING
	fi
}

parent_of() { # $1=label → 其所在 LUN 的块设备（/dev/sda17 → /dev/sda）
	_d=$(dev_of "$1")
	[ -b "$_d" ] || { echo ""; return; }
	printf '%s\n' "$_d" | sed -E 's#[0-9]+$##'
}

gpt_dump() { # $1=label(用于解析父设备) $2=tag
	_p=$(parent_of "$1")
	if [ -z "$_p" ] || [ ! -b "$_p" ]; then
		echo "gpt_${2}_dev=MISSING"
		echo "gpt_${2}_primary=MISSING"
		echo "gpt_${2}_backup=MISSING"
		return
	fi
	_prim=$(timeout -k 5 60 dd if="$_p" bs=4096 count=6 2>/dev/null | sha256sum | awk '{print $1}')
	_sz=$(timeout -k 5 10 blockdev --getsize64 "$_p" 2>/dev/null || echo 0)
	_back=MISSING
	if [ "${_sz:-0}" -gt 0 ]; then
		_secs=$((_sz / 4096))
		if [ "$_secs" -gt 10 ]; then
			_skip=$((_secs - 5))
			_back=$(timeout -k 5 60 dd if="$_p" bs=4096 skip="$_skip" count=5 2>/dev/null | sha256sum | awk '{print $1}')
		fi
	fi
	echo "gpt_${2}_dev=$_p"
	echo "gpt_${2}_primary=$_prim"
	echo "gpt_${2}_backup=$_back"
}

echo "--- identity ---"
echo "utc=$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo '')"
echo "uname_r=$(uname -r 2>/dev/null || echo '')"
echo "hostname=$(hostname 2>/dev/null || echo '')"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || echo '')"
echo "cmdline=$(cat /proc/cmdline 2>/dev/null || echo '')"
echo "root_mount=$(awk '$2=="/"{print $1" "$3" "$4}' /proc/mounts 2>/dev/null | head -1)"
echo "sys_firmware_efi=$(ls -ld /sys/firmware/efi 2>&1 | head -1)"
echo "slot_active=$(qbootctl -a 2>/dev/null | head -1 || echo '')"
echo "qbootctl_status=$(qbootctl 2>/dev/null | tr '\n' ';' | cut -c1-400 || echo '')"
# 屏态读回（恢复读回增 dpms/brightness；只读 sysfs，无值写 na）
_v=$(cat /sys/class/drm/card*-DSI-*/dpms 2>/dev/null | head -1); echo "drm_dpms=${_v:-na}"
_v=$(cat /sys/class/backlight/*/bl_power 2>/dev/null | head -1); echo "bl_power=${_v:-na}"
_v=$(cat /sys/class/backlight/*/actual_brightness 2>/dev/null | head -1); echo "actual_brightness=${_v:-na}"

echo "--- block partitions (read-only) ---"
echo "misc_dev=$(dev_of misc)"
echo "misc_size=$(part_size misc)"
echo "misc_head4k_sha=$(head4k_sha misc)"
echo "misc_head32_hex=$(head4k_hex32 misc)"
for lbl in boot_b vbmeta_b vendor_boot_b dtbo_a dtbo_b; do
	echo "${lbl}_size=$(part_size "$lbl")"
	echo "${lbl}_sha256=$(full_sha "$lbl")"
	echo "${lbl}_first4_hex=$(first4_hex "$lbl")"
done
echo "recovery_b_size=$(part_size recovery_b)"
echo "recovery_b_head16405blk_sha256=$(rec_head_sha recovery_b 16405)"
echo "recovery_b_first4_hex=$(first4_hex recovery_b)"
echo "vendor_boot_b_blkid=$(blkid "$PL/vendor_boot_b" 2>/dev/null | head -1 || echo '')"
echo "linux17_blkid=$(blkid "$PL/linux17" 2>/dev/null | head -1 || echo '')"

echo "--- GPT (LUN0 via linux17/misc; LUN4 via boot_b) ---"
gpt_dump linux17 lun0
gpt_dump boot_b lun4

echo "--- /boot (linux17) ---"
echo "boot_ls=$(ls -la /boot 2>&1 | tr '\n' '|' | cut -c1-500)"
for f in /boot/Image /boot/initrd.img /boot/elden.dtb /boot/grub/grub.cfg; do
	_n=$(printf '%s' "$f" | sed 's#^/boot/##; s#/#_#g')
	if [ -f "$f" ]; then
		echo "file_${_n}_sha256=$(timeout -k 5 60 sha256sum "$f" 2>/dev/null | awk '{print $1}')"
		echo "file_${_n}_size=$(timeout -k 5 10 stat -c %s "$f" 2>/dev/null || echo ERR)"
	else
		echo "file_${_n}=ABSENT"
	fi
done
if [ -f /boot/grub/grub.cfg ]; then
	echo "grub_cfg_has_label_linux=$(grep -c -- '--label linux' /boot/grub/grub.cfg 2>/dev/null || true)"
	echo "grub_cfg_has_token_20261225=$(grep -c -- 'elden_grub_token=20261225' /boot/grub/grub.cfg 2>/dev/null || true)"
	echo "grub_cfg_has_linux17=$(grep -c -- 'linux17' /boot/grub/grub.cfg 2>/dev/null || true)"
fi

echo "--- dmesg 关键字 ---"
echo "dmesg_broken_padding=$(dmesg 2>/dev/null | grep -c 'broken padding' || true)"
echo "dmesg_no_cpio_magic=$(dmesg 2>/dev/null | grep -c 'no cpio magic' || true)"
echo "dmesg_ramoops=$(dmesg 2>/dev/null | grep -i 'ramoops' | head -4 | tr '\n' '|' | cut -c1-300 || true)"
echo "== end hil-device-readback =="
