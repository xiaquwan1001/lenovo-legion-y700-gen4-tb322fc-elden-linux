#!/bin/sh
set -u
DIR=/tmp/ssc-attr-probe-exp
echo "=== date ==="
date -Is
echo "=== files ==="
sha256sum "$DIR/libssc.so.2" "$DIR/probe-attrs"
echo "=== attrs (GET_ATTRIBUTES only, no enable) ==="
G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 20 "$DIR/probe-attrs"
echo "PROBE_RC=$?"
echo "=== services after ==="
systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service
