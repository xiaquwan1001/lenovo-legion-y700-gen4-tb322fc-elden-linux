#!/bin/bash
# r106 lane E · 收尾只读状态复核（设备宿主执行，外层持 device-lock）
set -uo pipefail
A="adb -s 10.177.0.2:5555"
echo "=== $(date -u +%Y-%m-%dT%H:%M:%SZ) ==="
echo "-- release"; grep -o '"release": [0-9]*' /usr/share/droidloom/package.json
echo "-- failed_units"; systemctl --failed --no-legend | wc -l
echo "-- cell"; droidloomctl status 2>&1 | tail -2
echo "-- adb"; $A get-state 2>&1
echo "-- audio_broker"; systemctl --user -M xuqianhui1001@ is-active droidloom-audio.service droidloom-audio.socket 2>&1
echo "-- droidloomctl_reset_failed_strings"; strings /usr/bin/droidloomctl | grep -c 'reset-failed'
echo "-- appops_music_control_audio"; $A shell 'cmd appops get com.android.music CONTROL_AUDIO; cmd appops get com.android.music TAKE_AUDIO_FOCUS'
echo "-- cell_tmp_leftovers"; $A shell 'ls /data/local/tmp 2>&1'
echo "-- music_proc"; $A shell 'ps -A -o NAME | grep -cx com.android.music'
echo "-- host_toplevels"; XDG_RUNTIME_DIR=/run/user/1001 wlrctl toplevel list 2>&1 | head -6
echo "-- host_tmp_files"; ls -l /tmp/r106-audio /tmp/host-rms.py /tmp/audio-*.sh 2>&1 | head -20
echo "-- broker_log_tail"; journalctl -b _UID=1001 _SYSTEMD_USER_UNIT=droidloom-audio.service --no-pager 2>&1 | tail -6
