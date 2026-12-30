#!/bin/sh
set -u
DIR=/tmp/ssc-pr143-review-exp
echo "=== date ==="
date -Is
echo "=== kernel ==="
uname -r
echo "=== files ==="
sha256sum "$DIR/libssc.so.2" "$DIR/ssccli" "$DIR/device-review"
echo "=== baseline services ==="
systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service
echo "=== system hashes ==="
sha256sum /usr/lib/aarch64-linux-gnu/libssc.so.2 /usr/bin/ssccli

echo "=== s1 on-change open ==="
SSC_TEST_STREAM_TYPE=on-change G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 10 "$DIR/ssccli" --debug --sensor accelerometer --timeout 10 > "$DIR/s1.log" 2>&1
echo "S1_RC=$?"
grep -E "SSC_TEST|Enabling sensor|Message 130|SSC error event|Unable to open|Sensor enable request" "$DIR/s1.log" | tail -30

echo "=== s2 operating + 514 ==="
SSC_TEST_AFTER_OPEN_514=1 G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 12 "$DIR/ssccli" --debug --sensor accelerometer --timeout 3 > "$DIR/s2.log" 2>&1
echo "S2_RC=$?"
grep -E "SSC_TEST|Enabling sensor|Message 130|SSC error event|Unable to open|Measurement received|Configuration updated|Sensor enable" "$DIR/s2.log" | tail -60
echo "S2_MEASUREMENT_LINES=$(grep -c 'Message 1025' "$DIR/s2.log")"

echo "=== s3 disable after failed open (forced on-change) ==="
SSC_TEST_STREAM_TYPE=on-change SSC_TEST_DOUBLE_DISABLE=1 G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 15 "$DIR/device-review" disable > "$DIR/s3.log" 2>&1
echo "S3_RC=$?"
grep -E "OPEN_OK|CLOSE_OK|SSC_TEST|Enabling sensor|Disabling sensor|Message 130|SSC error event|Sensor disable request|Sensor enable request" "$DIR/s3.log" | tail -60

echo "=== s4 normal open + double disable ==="
SSC_TEST_DOUBLE_DISABLE=1 G_MESSAGES_DEBUG=all LD_LIBRARY_PATH="$DIR" timeout -k 2 15 "$DIR/device-review" operating > "$DIR/s4.log" 2>&1
echo "S4_RC=$?"
grep -E "OPEN_OK|CLOSE_OK|SSC_TEST|Enabling sensor|Disabling sensor|Message 130|SSC error event|Sensor disable request|Measurement received" "$DIR/s4.log" | tail -80

echo "=== after services ==="
systemctl is-active iio-sensor-proxy.service ssc-udp-relay.service
