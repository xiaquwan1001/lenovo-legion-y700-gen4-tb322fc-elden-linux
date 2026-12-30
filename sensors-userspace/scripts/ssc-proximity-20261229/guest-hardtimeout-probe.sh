#!/bin/sh
# PREPARED ONLY - NOT EXECUTED by the host-only 2026-12-29 round.
# Next locked device window: isolated proximity client with EXTERNAL hard timeout.
# Runs a temporary ssccli against a temporary libssc tree; never talks to the
# production sensor proxy over D-Bus and never edits /usr or services.
#
# Required env:
#   PROX_LIBDIR  temp dir holding libssc.so.2 and ssccli (uploaded into tmpfs)
#   PROX_OUT     temp output dir; log + wrapper markers are written here
# Optional:
#   HARD_TIMEOUT seconds for external timeout -k (default 10)
#   WINDOW       seconds passed to ssccli --timeout (default 3) - NOTE: this
#                timer only starts after open_sync returns, so it CANNOT bound
#                a hung open; the external timeout -k is the real bound.
set -u

: "${PROX_LIBDIR:?set PROX_LIBDIR to temp dir with libssc.so.2 and ssccli}"
: "${PROX_OUT:?set PROX_OUT to temp output dir}"
HARD_TIMEOUT="${HARD_TIMEOUT:-10}"
WINDOW="${WINDOW:-3}"

mkdir -p "$PROX_OUT" || exit 2
exec >"$PROX_OUT/ssccli-proximity.log" 2>&1

echo "[probe] start boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "[probe] pre iio_count=$(ps -eo comm | grep -cx iio-sensor-proxy)"
echo "[probe] libdir=$PROX_LIBDIR"
echo "[probe] identity:"
sha256sum "$PROX_LIBDIR/libssc.so.2" "$PROX_LIBDIR/ssccli" 2>/dev/null || true
LD_LIBRARY_PATH="$PROX_LIBDIR" ldd "$PROX_LIBDIR/ssccli" 2>&1 | grep -E 'libssc|libqmi|libglib' || true

start_ns=$(date +%s%N)
timeout -k 2 "$HARD_TIMEOUT" env LD_LIBRARY_PATH="$PROX_LIBDIR" G_MESSAGES_DEBUG=all \
    "$PROX_LIBDIR/ssccli" --sensor proximity --timeout "$WINDOW"
rc=$?
end_ns=$(date +%s%N)
echo "[hard-timeout-runner] rc=$rc elapsed_ms=$(( (end_ns - start_ns) / 1000000 ))"
if [ "$rc" -eq 124 ]; then
    echo "[hard-timeout-runner] HARD_TIMEOUT rc=124"
fi

echo "[probe] post iio_count=$(ps -eo comm | grep -cx iio-sensor-proxy)"
echo "[probe] post boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "[probe] NOTE: absence of 130/768/769 in this log is NOT a firmware rejection;"
echo "[probe] NOTE: open_sync hang + external rc=124 only proves no completion within window."
