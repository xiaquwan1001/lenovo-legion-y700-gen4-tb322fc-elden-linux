# Evidence appendix — SBC channel mode not selectable in pipewire bluez5

One TWS headset fails on plain SBC (JOINT_STEREO) with right-ear-only audio; SBC-XQ (DUAL_CHANNEL) is correct.
Device identity (diagnostic input only, not for issue body):
- Bluetooth MAC `4C:99:92:32:D6:65`; model: iQOO TWS 2 (TWS earbuds).
- Host stack: pipewire 1.6.11-2 / wireplumber 0.5.19-1 / libspa-0.2-bluetooth 1.6.11-2 / bluez 5.88-1+b1; wireplumber and pipewire config dirs empty (pure defaults).

## 1. Over-the-air capture (host is not at fault)

Files (repo `out/bt-a2dp-r69c/`):

| file | content | key numbers |
|---|---|---|
| `btmon_sbc.log` | HCI ACL sniff, plain SBC profile | 69,147 lines; L2CAP PSM 0x19 stream |
| `btmon_xq.log` | HCI ACL sniff, SBC-XQ profile | 90,007 lines |
| `sbc_air.raw` / `sbc_air.wav` | OTA SBC bitstream + decoded wav (plain SBC) | md5 `26873063c1bf56027b7b94e357446298` |
| `sbc_xq_air.raw` / `sbc_xq_air.wav` | OTA SBC bitstream + decoded wav (SBC-XQ) | md5 `8e924d3c6c91c9222660c07b5d8af9a3` |
| `capture-sbc.sh` / `capture-xq.sh` | replay scripts (pactl profile switch + btmon + pw-cat tone) | |

Frame-header verification (first 2 bytes of each captured frame):

```
$ head -c 2 sbc_air.raw    | xxd   -> 9c fd   # 48kHz/16 blocks/JOINT_STEREO/loudness
$ head -c 2 sbc_xq_air.raw | xxd   -> 9c f5   # 48kHz/16 blocks/DUAL_CHANNEL/loudness
$ grep -ac $'\x9c\xfd' sbc_air.raw -> 8256 (sync+mode matches incl. payload hits)
```

Negotiated A2DP configuration bytes (from btmon): SBC `0x11 0x15 0x02 0x35` (JOINT/48k/16blk/8sub/bitpool 2–53); SBC-XQ `0x14 0x15 0x02 0x27` (DUAL/bitpool 2–39).

Decoded channel-energy check (both channels full-scale, no L/R swap; failure is in-earbud rendering of joint-stereo stream):

- plain SBC: ch1 440 Hz −19.2 dB / ch2 1000 Hz −19.2 dB
- SBC-XQ: same test signal, both cups audible

## 2. Source grounding (pipewire 1.6.11, git tag 1.6.11)

`spa/plugins/bluez5/a2dp-codec-sbc.c`:

- L121–126: `sbc_channel_modes[]` — `{JOINT_STEREO, 2, prio 3}, {STEREO, 2, 2}, {DUAL_CHANNEL, 2, 1}, {MONO, 1, 0}`. JOINT_STEREO has the highest priority.
- L129–133: `sbc_xq_channel_modes[]` — DUAL first (prio 2).
- L158–207: `codec_select_config()` — L175 calls `media_codec_select_config(..., conf.channel_mode, info->channels)`; the result is unconditionally taken (L179), no user-facing override.
- `spa/plugins/bluez5/media-codecs.c` L18–55: `media_codec_select_config()` scores candidates by capability intersection + priority + channel-count preference; nothing consults user settings.
- L249–251 `codec_caps_preference_cmp()`: plain SBC prefers JOINT_STEREO again, XQ prefers DUAL.
- L69–106 `default_bitpool()`: for 48 kHz DUAL returns 39 — exactly the XQ bitpool 2–39 seen OTA.

Settings reach the codec but are ignored: `spa/plugins/bluez5/bluez5-dbus.c` L806 and L4855 pass `monitor->global_settings` / device `settings` into `select_config`; `a2dp-codec-sbc.c` never reads the `settings` argument. Full inventory of codec settings read anywhere in `spa/plugins/bluez5/`: `bluez5.a2dp.aac.bitratemode`, `bluez5.a2dp.ldac.quality`, `bluez5.a2dp.opus.pro.*`. There is **no** key affecting SBC channel mode.

Precedents for both proposal forms already in-tree:
- AAC per-codec setting: `a2dp-codec-aac.c` L280–291 (`codec_init_props` reads `bluez5.a2dp.aac.bitratemode` from the settings dict).
- Hardware quirks table: `bluez-hardware.conf` L23+, `no-features = [ sbc-xq ]` entries (e.g. Motorola DC800, L41–42) — name-based, disables a codec variant per device.

## 3. Dedup (gitlab.freedesktop.org, GET only, 2026-12-09)

Searched pipewire/pipewire issues+MRs (`sbc_channel_mode`, `JOINT_STEREO`, `channel mode sbc`, `one ear`, `sbc-xq`, `dual channel`, `TWS right`, ...) and pipewire/wireplumber issues.

| id | title | state | relation |
|---|---|---|---|
| pipewire#5545 | AirPods Max plays in one ear on SBC-XQ, stereo on AAC | open | inverse symptom (XQ broken, AAC fine); distinct device & direction; cited as same class |
| pipewire#1307 | Cannot connect BT headphones in Dual Channel SBC XQ | closed | XQ connectivity, not channel-mode selection |
| pipewire#2291 | soundcore 2 a2dp works with sbc but not sbc-xq | closed | codec-variant bug, not mode negotiation |
| pipewire#5608 | bluez5: per-device user configurable features | open | related feature request; we will cross-link |
| MR#430 | connect to SBC endpoints in order of preference | merged | endpoint ordering, not channel mode |

No existing issue/MR asks for a user-selectable SBC channel mode or reports one-ear audio under plain SBC JOINT_STEREO. Conclusion: **new issue is appropriate**.

## 4. Reproduction

```
# profile switch + sniff + tone, as shipped in out/bt-a2dp-r69c/
bash out/bt-a2dp-r69c/capture-sbc.sh   # plain SBC -> right ear only
bash out/bt-a2dp-r69c/capture-xq.sh    # SBC-XQ    -> both ears
ffmpeg -f s16le -ar 48000 -ac 2 -i sbc_air.wav   # inspect decoded channels
```
