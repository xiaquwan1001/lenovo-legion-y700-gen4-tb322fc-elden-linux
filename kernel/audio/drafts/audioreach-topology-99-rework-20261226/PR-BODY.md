Add sm8550/SM8750-Lenovo-Y700-Gen4.m4 and its TPLGS entry.

The Lenovo Legion Y700 Gen4 (TB322FC, SM8750) drives two Awinic AW88461
I2S amplifiers on Secondary MI2S, headset playback on RX_CODEC_DMA_RX_0,
and an analog microphone on TX_CODEC_DMA_TX_3. The kernel asks for this
file as qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin (from driver_name and card
name), so without it the board has no working audio.

The board file lives under sm8550/ because SM8750 boards reuse
sm8550/SM8550-HDK.m4 as their base in CMakeLists.txt, like SM8750-MTP
and SM8750-QRD; MultiMedia1 is the playback frontend, MultiMedia3 the
capture frontend.

This replaces my withdrawn linux-firmware submission of the same binary,
per Dmitry Baryshkov's request to keep the firmware copy from drifting
from its source (message-id
<ati2wpebhaxwo3p3a7gwmhyflj62oblhalcqc3wtqr5unq3vru@m5ydtynk7ihh>); it
will not be resent.

Built from this commit through the tree's own CMake path on main
592149f12d16:

  $ cmake --build build --target topology_Lenovo-Y700-Gen4

  build/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
  13268 bytes
  sha256 779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda

alsatplg prints three "undefined sink/source widget" route warnings, as
it does for SM8750-MTP.

Testing on the tablet (kernel 7.4.0-rc6-debug): the revision booting
today is 18236 bytes, sha256
c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42 (same
routes plus an extra MultiMedia2 frontend). I loaded the new 13268-byte
binary on the device from rootfs via snd-sc8280xp unbind/bind: the card
reports 2 PCMs (MultiMedia2 gone) and 129 controls (was 130); bare ALSA
playback 6/6 rc=0; AW88461 registers during playback match the baseline
(SYSST=0x0315, SYSCTRL=0x7240); an audible tone at sink volume 0.55
(+15.9 dB over floor), not at default volume 0.18 (+0.9 dB); the
sink-mute negative control fails on the stock binary too. Booting the
new file needs the copy in the boot image initramfs updated, since the
card probes at 6.47 s before switch_root at 8.07 s; the stock binary is
restored and re-verified (3 PCMs, 130 controls). Headset and TX3 analog
capture were not re-tested.

The topology was drafted with an AI assistant; I checked every line and
verified the build and the measurements above myself.

Assisted-by: pi coding agent (LLM)
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
