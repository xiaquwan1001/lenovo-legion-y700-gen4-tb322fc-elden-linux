## #882 bluez sink 的 monitor tap 不能用于左右声道归因（ch1=混合 / ch2=零），ground truth 只有空口抓帧

**日期**：2026-12-09（第六十九轮 lane h，iQOO TWS 2「SBC 单边无声」定因）
**类别**：蓝牙音频取证 / 判据可信度（与 `criterion-self-proof` 同族）

## 事实

- 现场：A2DP 普通 SBC ⇒ 只有右耳有声；切 SBC-XQ ⇒ 立体声正常。按常规想「录 sink monitor 看左右 RMS」归因，**结论会反**：

  ```
  parec -d bluez_output.4C_99_92_32_D6_65.1.monitor --channels=2 …   # 10 s
  → ch1 有内容（混合）/ ch2 恒 0
  ```

  按这份读数会判「主机把左声道丢了」——**错**。同一时刻空口抓帧（`btmon` ACL TX → 剥 RTP → SBC 帧头 byte1 bits3-2）显示
  `mode=JOINT` 4087 帧、解码后 **ch1 440 Hz −19.2 dB / ch2 1000 Hz −19.2 dB**，左右满幅、无交换。

- 机制：bluez 的 `a2dp-sink` 端点 monitor 只反映 **pipewire 侧**那条流的形状（这里是单条等幅混音 + 一条不连通的通道），
  与**耳机实际收到的帧**不是同一层；而真正的丢声道在耳机固件（JOINT_STEREO 解码或左右 bud 转发）。
- 同一轮配套坑：`busctl get-property … MediaTransport1 Configuration` 把字节数组按**十进制**打印（`20 21 2 39` = `0x14 0x15 0x02 0x27`），
  照十六进制读会把 bitpool 读成 39 vs 0x39=57 这类假差异。

## 判据（可复用）

- 归因「主机 or 耳机」的唯一硬判据 = **空口帧**：`btmon` 抓 ACL TX → 剥 RTP → SBC 帧头 mode 位统计 + `ffmpeg` 解码算分频能量；
   两侧都满幅 ⇒ 主机无罪。
- monitor tap 只能用于「有没有流」，不能用于「哪个声道有没有声音」。
- 修法侧：pipewire 的 SBC channel-mode 由 `spa/plugins/bluez5/a2dp-codec-sbc.c` 的 `sbc_channel_modes[]` 优先级表硬编码
   （JOINT_STEREO 排第一），**没有配置项**；主机侧可执行的规避 = 选 `a2dp-sink-sbc_xq`（本例已持久化
   `~/.local/state/wireplumber/default-profile`），要改默认行为须走上游。

## 账

`reports/bt-a2dp-sbc-r69c-20261209.md`、`out/bt-a2dp-r69c/`（`btmon_{sbc,xq}.log`、`sbc_air.raw/.wav`、`capture-*.sh`、monitor 录音）。
