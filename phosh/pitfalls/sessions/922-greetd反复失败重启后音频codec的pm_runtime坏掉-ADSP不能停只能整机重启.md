# #922 greetd 反复失败重启后音频 codec 的 pm_runtime 会坏（`-110/-61`），ADSP 侧不能停（#576）⇒ 只能整机重启

**现象（2026-12-13 r94 设备窗，20:10–20:14 连续 `restart greetd` 5 次 `start-limit-hit` 之后）**

- `wpctl status` 只剩「虚拟输出」，`audio-speaker`/`audio-mic` 两条门红；`aplay -l` 仍看得到 card 0。
- dmesg：`MultiMedia1 Playback: ASoC error (-110)`、`q6apm-dai: No graph found with id 0 / Could not allocate memory`、
  `va_macro/tx_macro: __pm_clk_enable: failed to enable clk …, error -110`；再重启一次后变成 `wcd939x_codec: ASoC error (-61) at snd_soc_pcm_component_pm_runtime_get()`。
- 同机 19:56 的 `check-doctor` 两条音频门还是绿的 ⇒ **是本轮会话 churn 之后坏的**，不是存量。

**为什么不能就地修**

- `snd_q6apm`/`q6afe`/`q6prm` 是**内建**（`lsmod` 空）⇒ 没有模块可重载。
- 停 ADSP（`echo stop > /sys/class/remoteproc/remoteproc0/state`）= **整机静默硬复位**（`PITFALLS #576`，2/2 实测）⇒ 不能作为恢复手段。
- 试过：`wireplumber-alsa-selfheal`（自动 3 轮）、`systemctl --user restart droidloom-audio + wireplumber + pipewire*` ⇒ 仍只有虚拟 sink。

**判据 / 处置**

- 判据：`wpctl status` 的 Sinks 段出现 `内置音频 Speaker playback` 且 Sources 段有 `Internal analog microphone`（`check-doctor` 的 audio-speaker/audio-mic 两条门即此口径）。
- 处置：**整机重启**（用户物理/授权），重启后 20 s 内 `wait-alsa-card-ready` 会等到 mixer 控件就绪，音频即恢复。
- 纪律：**同一设备窗里不要连续 `restart greetd` 多轮**——先 `systemctl stop greetd`、等用户会话真正结束（`loginctl list-sessions` 无 1001 会话 / 等 8–10 s）、再 `start`，一次成功；
  失败时先看 dmesg 的 `msm_dpu … recover_worker`（#921 同轮）再决定重试，别靠 systemd 的自动 restart 循环去撞。

**指针**：`reports/phoc-touch-swipe-20261213.md` §4（触发场景）· `PITFALLS #576`（ADSP stop = 硬复位）· `.pi/memory/failures-device.md`（音频 UCM/wait-alsa 相关）
