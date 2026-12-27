#!/bin/sh
# reset-target.sh — send {"cmd":"reset"} to the fixture target FIFO and print state
printf '{"cmd":"reset"}\n' > /tmp/elden-osk-flow-fixture.ctl 2>/dev/null || {
	echo "reset-target: ctl fifo write failed" >&2; exit 1; }
sleep 0.4
/tmp/elden-osk-flow-target --dump --app-id fixture
