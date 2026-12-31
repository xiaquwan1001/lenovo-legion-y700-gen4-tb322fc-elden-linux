#!/bin/sh
# Offline only. Compare vk215..218's exact BT firmware loop; no UART or real sleeps.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
T=${1:?Linux tree}
rd=${2:?ramdisk}
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
src=$T/drivers/bluetooth
for k in vk215 vk216 vk217 vk218; do
    for f in btqca.c btqca.h; do
        test "$(git -C "$T" rev-parse "$k:drivers/bluetooth/$f")" = "$(git hash-object "$src/$f")"
    done
done
printf '%s  %s
' 3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e "$rd" | sha256sum --quiet -c -
awk '/^#define (EDL_PATCH_CMD_OPCODE|EDL_CMD_REQ_RES_EVT|EDL_TVL_DNLD_RES_EVT|EDL_PATCH_TLV_REQ_CMD|MAX_SIZE_PER_TLV_SEGMENT)[[:space:]]/{print}
     /^enum qca_tlv_dnld_mode /,/^};/{print}' "$src/btqca.h" >"$d/defs.h"
awk '/^static int qca_tlv_send_segment[(]/,/^}/{print}' "$src/btqca.c" >"$d/send.h"
awk '/^	segment = data;/,/^out:/{print}' "$src/btqca.c" >"$d/loop.h"
cc -std=c11 -Wall -Werror -I"$d" "$here/pace.c" -o "$d/test"
gzip -dc "$rd" | cpio -i --quiet --to-stdout lib/firmware/qca/brhbtfw20.tlv | "$d/test"
