#!/bin/sh
# cleanup-fixture.sh — kill fixture target + remove fixture temp files on device
pids=$(ps -eo pid=,args= | grep '[e]lden-osk-flow-target' | awk '{print $1}')
if [ -n "$pids" ]; then kill $pids 2>/dev/null || true; fi
sleep 0.5
rm -f /tmp/elden-osk-flow-target /tmp/elden-osk-flow-fixture.state /tmp/elden-osk-flow-fixture.ctl \
	/tmp/fixture-target.log /tmp/stevia-fixture-state.sh /tmp/fixture-state.sh \
	/tmp/restart-target.sh /tmp/osk-set.sh /tmp/rot.sh /tmp/dump-target.sh /tmp/inject.sh \
	/tmp/focus-target.sh /tmp/reset-target.sh /tmp/keydrag-set.sh /tmp/touchpoints.sh \
	/tmp/calib-capture.sh /tmp/cleanup-fixture.sh /tmp/atspi-probe.py /tmp/tcal-* \
	/tmp/neg-move-nodown-T*.ui /tmp/t3-neg-move-T*.ui /tmp/t4-T*.ui /tmp/wake.png /tmp/after-focus.png
echo "targets=$(ps -eo pid=,args= | grep '[e]lden-osk-flow-target' | tr '\n' '|')"
echo "tmp_left=$(ls -d /tmp/stevia-* /tmp/fixture-* /tmp/elden-osk-flow* /tmp/r350-* /tmp/tcal-* /tmp/atspi-probe* /tmp/inject.sh /tmp/restart-target.sh /tmp/osk-set.sh /tmp/rot.sh /tmp/dump-target.sh /tmp/focus-target.sh /tmp/reset-target.sh /tmp/keydrag-set.sh /tmp/touchpoints.sh /tmp/calib-capture.sh 2>/dev/null | tr '\n' ',')"
