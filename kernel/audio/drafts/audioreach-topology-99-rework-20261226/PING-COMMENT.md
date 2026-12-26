Rebased onto current main and cleaned up the series:

- the board file is now sm8550/SM8750-Lenovo-Y700-Gen4.m4, because SM8750 boards reuse sm8550/SM8550-HDK.m4 as their base in CMakeLists.txt; say if you would rather see a separate sm8750/ directory
- removed the unused MultiMedia2 playback frontend: MultiMedia1 is the playback frontend, MultiMedia3 the capture frontend
- translated the remaining comments to English

I also ran the new 13268-byte binary on the tablet (kernel 7.4.0-rc6-debug): loaded from rootfs via snd-sc8280xp unbind/bind, the card shows 2 PCMs (MultiMedia2 gone) and 129 controls, bare ALSA playback 6/6 rc=0, and the AW88461 registers match the baseline. An audible tone was measured at sink volume 0.55 (+15.9 dB) but not at default 0.18 (+0.9 dB); the sink-mute negative control fails on the stock binary too. Booting the file needs the initramfs copy in the boot image updated, since the card probes before switch_root; the stock binary is restored. Headset and TX3 capture were not re-tested.

The earlier revision is what runs on the tablet today; the Builds workflow has not run for this PR, so could you approve it once the branch is updated? On the host it builds with:

  $ cmake --build build --target topology_Lenovo-Y700-Gen4

which logs three "undefined sink/source widget" route warnings, same as SM8750-MTP.

Assisted-by: pi coding agent (LLM)
