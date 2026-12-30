#!/bin/sh
# audio-test.sh — droidloom 74 audio PCM smoke (B-A-B three arms, same shape as droidloom-67 audio-test4.sh)
# Writes: (1) temporary stop user service audio-share-client.service (restored at end);
#         (2) cell AudioPreview playback then force-stop; (3) wake screen (teardown by fixture-screen-teardown.sh).
# No persistent settings/appops/unit changes. POSIX sh, device root.
set -u
U=xuqianhui1001; UID_=1001; SER=10.177.0.2:5555
RENV="HOME=/home/$U XDG_RUNTIME_DIR=/run/user/$UID_ DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_/bus"
as_user() { runuser -u "$U" -- env $RENV "$@"; }
as_adb()  { runuser -u "$U" -- env HOME=/home/$U timeout -k 3 60 adb -s "$SER" "$@"; }
RAW=/tmp/droidloom-74-review/raw
mkdir -p "$RAW"; chown "$U:$U" "$RAW"; chmod 700 "$RAW"

echo "== G0 wake screen + pre-state"
as_user timeout -k 5 10 gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive false 2>&1
sleep 1
for f in /sys/class/drm/card*-DSI-1/dpms /sys/class/backlight/*/bl_power /sys/class/graphics/fb0/blank; do [ -e "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"; done
echo "-- stop interference audio-share-client.service"
as_user timeout -k 5 25 systemctl --user stop audio-share-client.service; echo "as_stop_rc=$?"
printf 'as_client='; as_user timeout -k 5 15 systemctl --user is-active audio-share-client.service 2>&1 | tr -d '\n'; echo
printf 'pw_cat_procs='; ps -eo comm | grep -cx pw-cat
sleep 1

echo "== G1 B3 arm (no cell playback, 8s)"
rm -f "$RAW/B3.raw"
as_user timeout -k 3 14 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B3.raw" 2>/dev/null
printf 'B3 size=%s sha256=%s\n' "$(wc -c < "$RAW/B3.raw" 2>/dev/null)" "$(sha256sum "$RAW/B3.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B3.json 2>/dev/null

echo "== G2 A3 arm (cell AudioPreview playback, 10s rec, play at +2s)"
MEDIA_ID=""
for id in 170 11; do
  if as_adb shell "content query --uri content://media/internal/audio/media/$id" 2>/dev/null | grep -q "_id=$id"; then MEDIA_ID=$id; break; fi
done
echo "media_id=$MEDIA_ID"
rm -f "$RAW/A3.raw"
as_user timeout -k 3 16 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/A3.raw" 2>/dev/null &
REC=$!
sleep 2
as_adb shell "am start -a android.intent.action.VIEW -d content://media/internal/audio/media/$MEDIA_ID -n com.android.music/.AudioPreview" 2>&1 | tr -d '\r'
sleep 1.5
as_adb shell 'dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus"' 2>&1 | tr -d '\r'
as_adb shell 'dumpsys audio 2>/dev/null | grep "MediaPlayer" | grep -v "state:idle"' 2>&1 | tr -d '\r' | head -3
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-A3.json 2>/dev/null
wait $REC 2>/dev/null
printf 'A3 size=%s sha256=%s\n' "$(wc -c < "$RAW/A3.raw" 2>/dev/null)" "$(sha256sum "$RAW/A3.raw" 2>/dev/null | cut -c1-64)"
echo "-- cell logcat AudioTrack stop (frames delivered)"
as_adb shell 'logcat -d -t 150 2>/dev/null | grep -E "AudioTrack: stop" | tail -3' 2>&1 | tr -d '\r'
as_adb shell 'am force-stop com.android.music' 2>&1 | tr -d '\r'
sleep 2

echo "== G3 B4 arm (after force-stop, 8s)"
rm -f "$RAW/B4.raw"
as_user timeout -k 3 14 sh -c "pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms $RAW/B4.raw" 2>/dev/null
printf 'B4 size=%s sha256=%s\n' "$(wc -c < "$RAW/B4.raw" 2>/dev/null)" "$(sha256sum "$RAW/B4.raw" 2>/dev/null | cut -c1-64)"
as_user timeout -k 3 30 pw-dump > /tmp/droidloom-74-review/pwdump-B4.json 2>/dev/null

echo "== G4 restore interference + final state"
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
