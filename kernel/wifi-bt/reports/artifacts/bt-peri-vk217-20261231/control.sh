#!/bin/sh
# Compare the original and diagnostic hci_qca.c, on the host only.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
[ "$#" = 2 ] || exit 2
printf 'diag\tinput\trc\twake_calls\ttag\n'
diag=0
for src do
    awk '/^#define QCA_PERI_COMMAND_PKT/,/^#define IBS_WAKE_RETRANS_TIMEOUT_MS/' "$src" > "$d/protocol.h"
    awk '/^static void qca_peripheral_arm/ {keep=1}
         /^static int qca_peripheral_download/ {keep=0}
         /^static int qca_peripheral_wake/ {keep=1}
         /^static int qca_setup[(]/ {exit}
         keep' "$src" > "$d/control.h"
    cc -std=c11 -Werror -DDIAG=$diag -I"$d" "$here/peri-control.c" -o "$d/test"
    "$d/test"
    diag=1
done
