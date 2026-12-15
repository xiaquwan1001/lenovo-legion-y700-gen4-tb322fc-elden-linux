Cell playback reaches the host playback stream but is silent: the Android player is muted by OP_CONTROL_AUDIO

On release 0.1.0-66, starting a media playback inside the cell (for example
`am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d <ringtone uri>`)
does reach the host audio broker: the broker logs

    droidloom-audio: Playback 48000/2 PCM16, four shared buffers, generation <id>, burst_position=true

and `pw-dump` shows a `droidloom.playback.<gen>` node with two links to the host speaker sink, while
`logcat` shows `AudioTrack: stop(...): called with 162432 frames delivered`.

The host-side PCM is still silent, though. Recording the sink monitor with
`pw-record --target=<sink id> --format s16 --rate 48000 --channels 2` gives
`rms=0.00 peak=0`, and inside the cell `dumpsys audio` reports for the same player:

    type:android.media.MediaPlayer ... state:started ... mutedState:opControlAudio

`opControlAudio` matches AOSP's MUTED_BY_OP_CONTROL_AUDIO; the cell power state at that moment is
`dumpsys power | grep mWakefulness` -> Asleep and `dumpsys window | grep mCurrentFocus` -> null,
even while `wlrctl toplevel list` on the host shows a mapped settings window and the window is visible.
Setting the app ops to allow (`cmd appops set com.android.music CONTROL_AUDIO allow`, also with
`--uid`) did not clear the muted state; `TAKE_AUDIO_FOCUS` was already allow as well.

Question: is a window that is mapped on the host expected to keep the Android app foreground (and the
display awake), or is the display sleeping while a host window is visible a known state? Pointers to
where the presenter syncs foreground/display power to the host would help me measure the audio path.

Note: this investigation was carried out by me with AI assistance; the readings above are mine and reproducible.
