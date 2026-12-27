#!/bin/sh
set -u
DIR=/tmp/ssc-msg130-exp
echo "=== date ==="
date -Is
echo "=== files ==="
sha256sum "$DIR/libssc.so.2" "$DIR/ssccli"
LD_LIBRARY_PATH="$DIR" ldd "$DIR/ssccli" | grep libssc
echo "=== on-change (expect quick GError, not rc=124 timeout) ==="
SSC_TEST_STREAM_TYPE=on-change G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 10 "$DIR/ssccli" --debug --sensor accelerometer --timeout 10
echo "ONCHANGE_RC=$?"
echo "=== continuous control (expect measurements + rc=0) ==="
SSC_TEST_STREAM_TYPE=continuous G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 8 "$DIR/ssccli" --debug --sensor accelerometer --timeout 1
echo "CONTINUOUS_RC=$?"
echo "=== services after ==="
systemctl is-active ssc-udp-relay.service iio-sensor-proxy.service
pwd
