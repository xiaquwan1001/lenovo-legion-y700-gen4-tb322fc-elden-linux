#!/bin/sh
# audio-test2.sh — second audio arm set: cell STREAM_MUSIC 5->15 temporary (restored), media id 11, B-A-B.
# Writes: temporary stop/start audio-share-client.service; temporary cell stream volume set/restore;
#         cell AudioPreview play + force-stop. No persistent settings. POSIX sh, device root.
set -u
U=xuqianhui1001; UID_=1001; SER=10.177.0.2:5555
RENV="HOME=/home/$U XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus"
as_user() { runuser -u "$U" -- env $RENV "$@"; }
as_adb()  { runuser -u "$U" -- env HOME=/home/$U timeout -k 3 60 adb -s "$SER" "$@"; }
RAW=/tmp/droidloom-74-review/raw
mkdir -p "$RAW"; chown "$U:$U" "$RAW"; chmod 700 "$RAW"

echo "== H0 pre-state"
echo "music_vol_before=$(as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>&1 | tr -d '\r' | grep -o 'volume is [0-9]*' | tail -1)"
echo "sink_vol_before=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"
as_user timeout -k 5 25 systemctl --user stop audio-share-client.service; echo "as_stop_rc=$?"
printf 'as_client='; as_user timeout -k 5 15 systemctl --user is-active audio-share-client.service 2>&1 | tr -d '\n'; echo
printf 'pw_cat_procs='; ps -eo comm | grep -cx pw-cat
sleep 1

echo "== H1 B5 arm (no playback, cell vol 5, 8s)"
rm -f "$RAW/B5.raw"
as_user timeout -k 3 14 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B5.raw" 2>/dev/null
printf 'B5 size=%s sha256=%s\n' "$(wc -c < "$RAW/B5.raw" 2>/dev/null)" "$(sha256sum "$RAW/B5.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B5.json 2>/dev/null

echo "== H2 set cell STREAM_MUSIC=15 (temporary) + readback"
as_adb shell 'cmd media_session volume --stream 3 --set 15' 2>&1 | tr -d '\r'
sleep 2
echo "music_vol_now=$(as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>&1 | tr -d '\r' | grep -o 'volume is [0-9]*' | tail -1)"
echo "sink_vol_now=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"

echo "== H3 A4 arm (media 11, cell vol 15, 10s rec, play at +2s)"
rm -f "$RAW/A4.raw"
as_user timeout -k 3 16 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/A4.raw" 2>/dev/null &
REC=$!
sleep 2
as_adb shell 'am start -a android.intent.action.VIEW -d content://media/internal/audio/media/11 -n com.android.music/.AudioPreview' 2>&1 | tr -d '\r'
sleep 1.5
as_adb shell 'dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus"' 2>&1 | tr -d '\r'
as_adb shell 'dumpsys audio 2>/dev/null | grep "MediaPlayer" | grep -v "state:idle"' 2>&1 | tr -d '\r' | head -3
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-A4.json 2>/dev/null
wait $REC 2>/dev/null
printf 'A4 size=%s sha256=%s\n' "$(wc -c < "$RAW/A4.raw" 2>/dev/null)" "$(sha256sum "$RAW/A4.raw" 2>/dev/null | cut -c1-64)"
as_adb shell 'am force-stop com.android.music' 2>&1 | tr -d '\r'
sleep 2

echo "== H4 B6 arm (after force-stop, cell vol 15, 8s)"
rm -f "$RAW/B6.raw"
as_user timeout -k 3 14 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B6.raw" 2>/dev/null
printf 'B6 size=%s sha256=%s\n' "$(wc -c < "$RAW/B6.raw" 2>/dev/null)" "$(sha256sum "$RAW/B6.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B6.json 2>/dev/null

echo "== H5 restore cell vol=5 + audio-share-client + final state"
as_adb shell 'cmd media_session volume --stream 3 --set 5' 2>&1 | tr -d '\r'
sleep 2
echo "music_vol_restored=$(as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>&1 | tr -d '\r' | grep -o 'volume is [0-9]*' | tail -1)"
echo "sink_vol_restored=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"
as_user timeout -k 5 25 systemctl --user start audio-share-client.service; echo "as_start_rc=$?"
sleep 2
printf 'as_client_restored='; as_user timeout -k 5 15 systemctl --user is-active audio-share-client.service 2>&1 | tr -d '\n'; echo
printf 'pw_cat_procs_restored='; ps -eo comm | grep -cx pw-cat
printf 'music_after_stop='; as_adb shell 'ps -A -o NAME | grep -cx com.android.music' 2>&1 | tr -d '\r'
echo "failed_units=$(systemctl --failed --no-legend 2>/dev/null | wc -l)"
echo "user_failed_units=$(as_user timeout -k 5 15 systemctl --user --failed --no-legend 2>/dev/null | wc -l)"
echo "ctl=$(as_user timeout -k 5 20 droidloomctl status 2>/dev/null | tail -1)"
echo "boot_id=$(cat /proc/sys/kernel/random/boot_id)"
echo "== DONE"
