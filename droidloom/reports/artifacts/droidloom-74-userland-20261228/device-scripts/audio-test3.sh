#!/bin/sh
# audio-test3.sh — third audio arm: cell STREAM_MUSIC raised via KEYCODE_VOLUME_UP while playing (restored by DOWN),
# media 16 (Neon.ogg, 20.4s). B7-A5-B8. Temporary writes only (as-client stop/start, volume up/down, AudioPreview).
set -u
U=xuqianhui1001; UID_=1001; SER=10.177.0.2:5555
RENV="HOME=/home/$U XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus"
as_user() { runuser -u "$U" -- env $RENV "$@"; }
as_adb()  { runuser -u "$U" -- env HOME=/home/$U timeout -k 3 60 adb -s "$SER" "$@"; }
RAW=/tmp/droidloom-74-review/raw
vol() { as_adb shell 'cmd media_session volume --stream 3 --get 2>&1' 2>/dev/null | tr -d '\r' | sed -n 's/.*volume is \([0-9]*\).*/\1/p' | tail -1; }

echo "== I0 pre-state =="
echo "screen_dpms=$(cat /sys/class/drm/card0-DSI-1/dpms 2>/dev/null)"
echo "ss_active=$(as_user timeout -k 5 10 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.GetActive 2>&1)"
echo "music_vol_before=$(vol)"
echo "sink_vol_before=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"
as_user timeout -k 5 25 systemctl --user stop audio-share-client.service; echo "as_stop_rc=$?"
sleep 1
printf 'as_client='; as_user timeout -k 5 15 systemctl --user is-active audio-share-client.service 2>&1 | tr -d '\n'; echo
printf 'pw_cat_procs='; ps -eo comm | grep -cx pw-cat

echo "== I1 B7 arm (no playback, 6s)"
rm -f "$RAW/B7.raw"
as_user timeout -k 3 12 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B7.raw" 2>/dev/null
printf 'B7 size=%s sha256=%s\n' "$(wc -c < "$RAW/B7.raw" 2>/dev/null)" "$(sha256sum "$RAW/B7.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B7.json 2>/dev/null

echo "== I2 start media 16 (Neon.ogg 20400ms) + raise STREAM_MUSIC via KEYCODE_VOLUME_UP x10"
as_adb shell 'am start -a android.intent.action.VIEW -d content://media/internal/audio/media/16 -n com.android.music/.AudioPreview' 2>&1 | tr -d '\r'
sleep 2
i=0
while [ "$i" -lt 10 ]; do as_adb shell input keyevent KEYCODE_VOLUME_UP >/dev/null 2>&1; sleep 0.2; i=$((i+1)); done
sleep 1
echo "music_vol_after_up=$(vol)"
echo "sink_vol_after_up=$(as_user timeout -k 5 10 wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>&1 | tail -1)"
as_adb shell 'dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus"' 2>&1 | tr -d '\r'
as_adb shell 'dumpsys audio 2>/dev/null | grep "MediaPlayer" | grep -v "state:idle"' 2>&1 | tr -d '\r' | head -2

echo "== I3 A5 arm (playback at raised volume, 10s rec)"
rm -f "$RAW/A5.raw"
as_user timeout -k 3 14 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/A5.raw" 2>/dev/null &
REC=$!
sleep 1
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-A5.json 2>/dev/null
wait $REC 2>/dev/null
printf 'A5 size=%s sha256=%s\n' "$(wc -c < "$RAW/A5.raw" 2>/dev/null)" "$(sha256sum "$RAW/A5.raw" 2>/dev/null | cut -c1-64)"
as_adb shell 'dumpsys audio 2>/dev/null | grep "MediaPlayer" | grep -v "state:idle"' 2>&1 | tr -d '\r' | head -2
as_adb shell 'am force-stop com.android.music' 2>&1 | tr -d '\r'
sleep 2

echo "== I4 B8 arm (after force-stop, volume still raised, 6s)"
rm -f "$RAW/B8.raw"
as_user timeout -k 3 12 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B8.raw" 2>/dev/null
printf 'B8 size=%s sha256=%s\n' "$(wc -c < "$RAW/B8.raw" 2>/dev/null)" "$(sha256sum "$RAW/B8.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B8.json 2>/dev/null

echo "== I5 restore volume to 5 via KEYCODE_VOLUME_DOWN + restore audio-share-client"
cur=$(vol); n=0
while [ "${cur:-0}" -gt 5 ] && [ "$n" -lt 20 ]; do
  as_adb shell input keyevent KEYCODE_VOLUME_DOWN >/dev/null 2>&1; sleep 0.25
  cur=$(vol); n=$((n+1))
done
echo "vol_down_keys=$n music_vol_restored=$(vol)"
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
