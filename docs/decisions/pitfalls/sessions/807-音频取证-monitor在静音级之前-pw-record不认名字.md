## #807 音频「听见」取证的两个仪器事实：sink 静音不影响 `.monitor`；`pw-record --target <名字>` 静默回落默认 source

**现象（2026-12-01，真）**：做 `scripts/audio-path-verdict.sh`（扬声器 → 空气 → 麦克风）时连踩两坑，两个都**不报错**：

- **①** 按常规设计「先静音 sink 再放纯音」当阴性对照，结果 **monitor 仍采到 −9.9 dBFS 的纯音**（与放音时逐位同电平），
  而**同一刻麦克风从 −42.3 掉到 −56.3 dBFS** ⇒ 扬声器**确实**静音了。
  结论：`wpctl set-mute @DEFAULT_SINK@ 1` 的静音级在 **monitor 取样点之后**（monitor 采的是 sink 的输入侧），
  所以 **sink 静音不能用来判「输出是否哑」**；阴性对照必须放**声学侧**（麦克风）。
- **②** `pw-record --target alsa_output.platform-sound.HiFi__Speaker__sink.monitor` 与
  `pw-record --target 78`（麦克风 id）同时录 2 s，两份 raw **md5 完全相同**
  （`217833c506ae4a2ab5c92e27ae58fdb5`）——pipewire 1.4.2 的 `pw-record --target` **不认节点名**，
  认不出就**静默回落到默认 source**。必须先 `pactl list short sources` 取**数字 id** 再 `--target <id>`。
  同族坑：设备上**没有 numpy**，`pw-record` 采回来的 raw 只能搬回宿主机算（`scripts/audio-metrics.py`）。

**判据（下次照这个顺序查）**

- 想证「sink 静音了」：看**麦克风**电平回不回地板，别查 monitor（monitor 恒有信号）。
- 想证「采到的是那个节点」：同刻录两份**不同**节点，`md5sum` 必须不同；相同即回落。
  或者录之前 `pactl list short sources` 打出 id 与名字，把 `--target <id>` 写死。
- 想让判据能抓「不纯/杂音」：别只看 RMS，要看**频带占比**（`band_frac`）与削顶占比（`clip_frac`）——
  地板环境 0.001–0.003 vs 纯音 0.889–0.966，两类样本完全分离。

**同族**：#792（语音底噪三道闸）、#795/#797（whisper 线程与模型选型）、#806（测量前先证明仪器看见东西）。
