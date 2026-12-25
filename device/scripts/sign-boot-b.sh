#!/bin/bash
# Sign a mainline boot image for slot b (self-signed AVB, see Android/docs/bootslot-b-README.md).
#
# usage: device/scripts/sign-boot-b.sh <in.img> [out.img]
#        out.default = device/bootslot-b/boot_b.img；历史默认输入 device/out/boot-elden-vk13.img 已归档，不再默认（必须显式给 in.img）
#
# The signed image is padded to the boot partition size (96 MiB) and carries an
# AVB hash footer signed with device/bootslot-b/avb.key. The matching vbmeta for slot b
# (its chain descriptor `boot` must point at the SAME key) is built by
# device/scripts/build-vbmeta-b.sh -> device/out/vbmeta-b/vbmeta_b-flags3.img; its --check mode
# verifies the whole chain offline (also check-doctor §26).
# 2026-11-21: 2026-10-18 换钥后 vbmeta_b 没跟着重签 —— 旧注释里那个 fc1e3b33… 是旧钥；
# 现役 avb.key 公钥 sha1 = 1e54e86e…，详见 device/archive/20261219-reports-old/vbmeta-b-resign-20261121.md。
set -eu
cd "$(dirname "$0")/../.."
IN=${1:?用法: sign-boot-b.sh <in.img> [out.img]（device/out/ 历史镜像已归档到 device/backup/out-history-20261105/，先查 kernel/build/versions/vk-registry.tsv 取现役件）}
OUT=${2:-bootslot-b/boot_b.img}
KEY=device/bootslot-b/avb.key
[ -f "$IN" ] || { echo "no such image: $IN" >&2; exit 1; }
# 2026-11-18 审计 R2 P2-6：旧版先 `cp -f "$IN" "$OUT"` 再签 —— 输入 > 96 MiB 时 avbtool
# 失败但 $OUT 已经被覆盖成**未签名件**，下一次 `fastboot flash boot_b` 就用它了。
# 现在签到同目录临时件，成功才原子替换。
TMP="$OUT.tmp-$$"
trap 'rm -f "$TMP"' EXIT
cp -f "$IN" "$TMP"
python3 device/scripts/tools/avbtool.py add_hash_footer --image "$TMP" --partition_name boot \
	--partition_size 100663296 --key "$KEY" --algorithm SHA256_RSA4096 >/dev/null \
	|| { echo "[sign] avbtool 失败（$IN 是否 > 96 MiB / key 是否在？）—— $OUT 未被改动" >&2; exit 1; }
mv -f "$TMP" "$OUT"
python3 device/scripts/tools/avbtool.py info_image --image "$OUT" | grep -E "Public key|Partition Name|Image Size|Digest"
ls -la "$OUT"
echo "[sign] ready: fastboot flash boot_b $OUT"
