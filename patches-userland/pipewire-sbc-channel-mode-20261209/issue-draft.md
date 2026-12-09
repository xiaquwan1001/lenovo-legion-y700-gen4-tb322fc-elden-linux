# bluez5: SBC channel mode is not selectable; TWS headset renders joint-stereo stream in one ear only

One TWS headset plays only the right earbud under plain SBC (negotiated JOINT_STEREO). Switching the profile to SBC-XQ (negotiated DUAL_CHANNEL) fixes it immediately. The OTA bitstream decodes with both channels at full scale, so the stream pipewire sends is well-formed; the failure is the headset's rendering of joint-stereo frames.

## Reproduction

```
pactl set-card-profile bluez_card.XX a2dp-sink        # plain SBC -> right ear only
pactl set-card-profile bluez_card.XX a2dp-sink-sbc_xq # SBC-XQ    -> both ears
```

With `btmon` sniffing both sessions: plain SBC negotiates config `0x11 0x15 0x02 0x35` (JOINT/48k/16blk/8sub/bitpool 2–53); SBC-XQ negotiates `0x14 0x15 0x02 0x27` (DUAL/bitpool 2–39). Decoding the captured A2DP stream shows the tone at full amplitude on both channels (`ch1 440 Hz −19.2 dB, ch2 1000 Hz −19.2 dB`, no L/R swap) — see evidence table below.

## Evidence

| capture | negotiated mode | decoded check | result in earbuds |
|---|---|---|---|
| plain SBC (btmon + raw A2DP stream) | JOINT_STEREO (frame header `9c fd` = 48k/16blk/joint) | both channels full-scale | right ear only |
| SBC-XQ (btmon + raw A2DP stream) | DUAL_CHANNEL (frame header `9c f5`) | both channels full-scale | both ears |

## Root cause location

`spa/plugins/bluez5/a2dp-codec-sbc.c` (pipewire 1.6.11):

- `sbc_channel_modes[]` (L121–126) ranks JOINT_STEREO first; `codec_select_config()` (L175–179) picks it unconditionally.
- Settings are passed all the way into `select_config()` (`bluez5-dbus.c` L806/L4855 pass `global_settings`/device settings) but the SBC codec never reads the `settings` argument, so there is no way for a user to force STEREO or DUAL_CHANNEL for plain SBC.

## Proposal

Expose a per-codec setting, e.g. `bluez5.a2dp.sbc.channel-mode` (`mono|stereo|dual|joint`), read in the SBC codec from the settings dict it already receives, biasing/overriding `media_codec_select_config()` the same way `bluez5.a2dp.aac.bitratemode` is handled in `a2dp-codec-aac.c` (`codec_init_props`). Default behavior unchanged.

We can prepare and test the patch against 1.6.x; happy to iterate on the key name and whether the override should be a preference (like the AAC bitrate mode) or a hard cap. Related, in the other direction: #5545 (AirPods Max plays in one ear on SBC-XQ, stereo on AAC) is the same
class of failure on a different codec/parameter, so a setting here is not only about joint-stereo. If you would
rather solve this per device, #5608 would cover ours too; a per-codec setting is the smaller change but we will
follow whichever route you prefer.

*Prepared with AI assistance (Claude); verified against local reproductions by a human.*
