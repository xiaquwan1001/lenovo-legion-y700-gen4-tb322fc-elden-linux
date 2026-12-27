#!/usr/bin/env bash
# selftest-uefi-scripts.sh — 2026-12-27 过期 UEFI 脚本现盘适配的离线自检
#   · 不 ssh、不 scp、不 qdl、不写任何设备/分区（只用 mktemp 临时目录）
#   · 校验：默认 ESP 指向 vendor_boot_b/LUN4；拒绝 /dev/sda18/pstoreblk/eldenesp；
#           --dry-run 不触设备；GRUB cfg 用 LABEL=linux；dtbo_a 写门需 --yes-wipe-dtbo-a
set -u
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
S=$ROOT/uefi/grub-esp/scripts
P=$ROOT/uefi/slot-gpt-bcb/scripts
TMP=$(mktemp -d /tmp/uefi-script-selftest.XXXXXX)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0
ok()   { echo "PASS  $*"; pass=$((pass+1)); }
bad()  { echo "FAIL  $*"; fail=$((fail+1)); }
check_rc() { # desc want_rc actual_rc
	if [ "$3" = "$2" ]; then ok "$1（rc=$3）"; else bad "$1（want rc=$2 got rc=$3）"; fi
}
check_has() { # desc needle file
	if grep -qF -- "$2" "$3"; then ok "$1"; else bad "$1（缺 $2）"; cat "$3" >&2; fi
}
check_no() { # desc needle file
	if grep -qF -- "$2" "$3"; then bad "$1（不应出现 $2）"; grep -nF -- "$2" "$3" >&2; else ok "$1"; fi
}

# 假 EFI / loader
printf 'MZfake-efi-%s\n' "$$" > "$TMP/fake.efi"

# ---------- 1. esp-install-grub.sh ----------
out=$("$S/esp-install-grub.sh" --dry-run --efi "$TMP/fake.efi" 2>&1); rc=$?
check_rc "esp-install-grub dry-run 默认参数" 0 "$rc"
printf '%s\n' "$out" > "$TMP/out1"
check_has "esp-install-grub 默认 ESP=vendor_boot_b" "/dev/disk/by-partlabel/vendor_boot_b" "$TMP/out1"
check_has "esp-install-grub dry-run 标记" "dry-run" "$TMP/out1"

out=$("$S/esp-install-grub.sh" --dry-run --efi "$TMP/fake.efi" --esp-part /dev/sda18 2>&1); rc=$?
check_rc "esp-install-grub 拒绝 /dev/sda18" 2 "$rc"
printf '%s\n' "$out" > "$TMP/out2"
check_has "拒绝原因含 pstore" "pstoreblk" "$TMP/out2"

out=$("$S/esp-install-grub.sh" --dry-run --efi "$TMP/fake.efi" --esp-part /dev/disk/by-partlabel/pstoreblk 2>&1); rc=$?
check_rc "esp-install-grub 拒绝 by-partlabel/pstoreblk" 2 "$rc"

# dry-run 不应误触发 scp/ssh（把 PATH 里的 ssh/scp 换成会写标记的桩）
mkdir -p "$TMP/bin"
for t in ssh scp; do
	printf '#!/bin/sh\necho "%s CALLED" >> "$STUB_LOG"; exit 99\n' "$t" > "$TMP/bin/$t"
	chmod +x "$TMP/bin/$t"
done
STUB_LOG=$TMP/stub.log PATH="$TMP/bin:$PATH" "$S/esp-install-grub.sh" --dry-run --efi "$TMP/fake.efi" >/dev/null 2>&1
if [ -s "$TMP/stub.log" ]; then bad "esp-install-grub dry-run 调用了 ssh/scp"; cat "$TMP/stub.log" >&2; else ok "esp-install-grub dry-run 未调用 ssh/scp"; fi

# ---------- 2. esp-put-loader.sh ----------
out=$("$S/esp-put-loader.sh" --loader "$TMP/fake.efi" --dry-run 2>&1); rc=$?
check_rc "esp-put-loader dry-run 默认参数" 0 "$rc"
printf '%s\n' "$out" > "$TMP/out3"
check_has "esp-put-loader 默认 ESP_PART=vendor_boot_b" "/dev/disk/by-partlabel/vendor_boot_b" "$TMP/out3"
check_has "esp-put-loader dry-run 标记" "dry-run" "$TMP/out3"

ESP_PART=/dev/sda18 "$S/esp-put-loader.sh" --loader "$TMP/fake.efi" --dry-run >/dev/null 2>&1; rc=$?
check_rc "esp-put-loader 拒绝 /dev/sda18" 1 "$rc"
ESP_PART=/dev/disk/by-partlabel/pstoreblk "$S/esp-put-loader.sh" --loader "$TMP/fake.efi" --dry-run >/dev/null 2>&1; rc=$?
check_rc "esp-put-loader 拒绝 pstoreblk" 1 "$rc"
rm -f "$TMP/stub.log"
STUB_LOG=$TMP/stub.log PATH="$TMP/bin:$PATH" "$S/esp-put-loader.sh" --loader "$TMP/fake.efi" --dry-run >/dev/null 2>&1
if [ -s "$TMP/stub.log" ]; then bad "esp-put-loader dry-run 调用了 ssh/scp"; cat "$TMP/stub.log" >&2; else ok "esp-put-loader dry-run 未调用 ssh/scp"; fi

# ---------- 3. esp-apply.sh ----------
# 合成 24576 B 主 GPT（含 4K 扇区 LUN4 vendor_boot_b 分区）
mkdir -p "$TMP/espdir/EFI/BOOT" "$TMP/espdir/EFI/elden" "$TMP/espdir/boot" "$TMP/gptdir"
printf 'efi\n' > "$TMP/espdir/EFI/BOOT/BOOTAA64.EFI"
printf 'loader\n' > "$TMP/espdir/EFI/elden/Loader.efi"
printf 'boot\n' > "$TMP/espdir/boot/boot.img"
printf 'set timeout=8\n' > "$TMP/espdir/menu.cfg"
python3 - "$TMP/gptdir/gpt4-primary.bin" <<'PY'
import struct, sys
buf = bytearray(24576)
h = bytearray(92)
h[0:8] = b'EFI PART'
struct.pack_into('<II', h, 80, 4, 128)  # nent=4, esize=128
buf[4096:4096+92] = h
e = bytearray(128)
e[0:16] = b'\x11'*16
struct.pack_into('<QQ', e, 32, 1000, 1000+24575)
name = 'vendor_boot_b'.encode('utf-16-le')
e[56:56+len(name)] = name
buf[8192:8192+128] = e
open(sys.argv[1], 'wb').write(buf)
PY
out=$("$S/esp-apply.sh" --esp-dir "$TMP/espdir" --gpt "$TMP/gptdir" 2>&1); rc=$?
check_rc "esp-apply dry-run（默认 LUN4+part）" 0 "$rc"
printf '%s\n' "$out" > "$TMP/out4"
check_has "esp-apply 计划 LUN4 分区 vendor_boot_b" "LUN4 分区 vendor_boot_b" "$TMP/out4"
check_has "esp-apply dry-run 未写盘" "dry-run" "$TMP/out4"

out=$("$S/esp-apply.sh" --esp-dir "$TMP/espdir" --gpt "$TMP/gptdir" --part eldenesp 2>&1); rc=$?
check_rc "esp-apply 拒绝 --part eldenesp" 2 "$rc"
out=$("$S/esp-apply.sh" --esp-dir "$TMP/espdir" --gpt "$TMP/gptdir" --part pstoreblk 2>&1); rc=$?
check_rc "esp-apply 拒绝 --part pstoreblk" 2 "$rc"

# ---------- 4. grub-bootfiles.sh（合成 boot.img，离线解包） ----------
python3 - "$TMP/boot.img" <<'PY'
import gzip, struct, sys
ps = 4096
k = gzip.compress(b'MZ' + b'\0'*256, mtime=0)
r = b'initrd-dummy' * 8
dtb = b'dtb-dummy' * 8
hdr = bytearray(ps)
hdr[0:8] = b'ANDROID!'
struct.pack_into('<I', hdr, 8, len(k))
struct.pack_into('<I', hdr, 16, len(r))
struct.pack_into('<I', hdr, 36, ps)
struct.pack_into('<I', hdr, 40, 2)
hdr[64:64+512] = b'console=ttyGS0,115200 root=/dev/ram0'.ljust(512, b'\0')
struct.pack_into('<I', hdr, 1648, len(dtb))
def pad(n): return ((n + ps - 1)//ps)*ps
out = bytes(hdr) + k.ljust(pad(len(k)), b'\0') + r.ljust(pad(len(r)), b'\0') + dtb
open(sys.argv[1], 'wb').write(out)
PY
"$S/grub-bootfiles.sh" --boot-img "$TMP/boot.img" --out "$TMP/bfout" >/dev/null 2>&1; rc=$?
check_rc "grub-bootfiles 离线解包+生成 grub.cfg" 0 "$rc"
check_has "grub-bootfiles search LABEL=linux" "search --no-floppy --label --set=root linux" "$TMP/bfout/grub.cfg"
check_has "grub-bootfiles root=LABEL=linux" "root=LABEL=linux" "$TMP/bfout/grub.cfg"
check_no "grub-bootfiles 无 linux17 label" "linux17" "$TMP/bfout/grub.cfg"

# ---------- 5. grub-arm64-standalone.sh ----------
# 5a 静态：嵌入 cfg 与 need 串
check_has "standalone 嵌入 search LABEL=linux" "search --no-floppy --label --set=root linux" "$S/grub-arm64-standalone.sh"
check_no "standalone 无 label linux17" "--label --set=root linux17" "$S/grub-arm64-standalone.sh"
check_has "standalone 自校验 need 串用完整 search linux" "b'search --no-floppy --label --set=root linux'" "$S/grub-arm64-standalone.sh"
# 5b 实际打包（若本机缓存齐全；用临时 WORK 避免覆盖共享产物）
CACHE=$ROOT/kernel/cache/build/grub-arm64
if command -v grub-mkstandalone >/dev/null 2>&1 && [ -d "$CACHE/usr/lib/grub/arm64-efi" ]; then
	mkdir -p "$TMP/gwork/usr/lib/grub" "$TMP/gwork/usr/share/grub"
	cp -a "$CACHE/usr/lib/grub/arm64-efi" "$TMP/gwork/usr/lib/grub/"
	[ -f "$CACHE/usr/share/grub/unicode.pf2" ] && cp "$CACHE/usr/share/grub/unicode.pf2" "$TMP/gwork/usr/share/grub/"
	WORK="$TMP/gwork" "$S/grub-arm64-standalone.sh" >/dev/null 2>&1; rc=$?
	check_rc "standalone 实际打包+自校验（临时 WORK）" 0 "$rc"
else
	echo "SKIP  standalone 实际打包（缺 grub-mkstandalone 或本地 deb 缓存）"
fi

# ---------- 6. uefi-grubcfg-arming.sh（静态 cfg 模板） ----------
check_has "arming search LABEL=linux" "search --no-floppy --label --set=root linux" "$S/uefi-grubcfg-arming.sh"
check_has "arming root=LABEL=linux" "root=LABEL=linux" "$S/uefi-grubcfg-arming.sh"
check_has "arming elden_root=LABEL=linux" "elden_root=LABEL=linux" "$S/uefi-grubcfg-arming.sh"
check_no "arming 无 LABEL=linux17" "LABEL=linux17" "$S/uefi-grubcfg-arming.sh"
check_no "arming 无 label linux17" "--label --set=root linux17" "$S/uefi-grubcfg-arming.sh"

# ---------- 7. uefi-a-slot-prepare.sh 写门 ----------
out=$("$P/uefi-a-slot-prepare.sh" 2>&1); rc=$?
check_rc "a-slot-prepare 无 --yes-wipe-dtbo-a 拒绝" 2 "$rc"
printf '%s\n' "$out" > "$TMP/out7"
check_has "a-slot-prepare 拒绝提示含 --yes-wipe-dtbo-a" "--yes-wipe-dtbo-a" "$TMP/out7"
out=$("$P/uefi-a-slot-prepare.sh" --yes-wipe-dtbo-a 2>&1); rc=$?
check_rc "a-slot-prepare 缺 SER 拒绝（不触设备）" 2 "$rc"
printf '%s\n' "$out" > "$TMP/out8"
check_has "a-slot-prepare 提示显式 SER" "SER=" "$TMP/out8"

echo "==== selftest: pass=$pass fail=$fail ===="
[ "$fail" -eq 0 ]
