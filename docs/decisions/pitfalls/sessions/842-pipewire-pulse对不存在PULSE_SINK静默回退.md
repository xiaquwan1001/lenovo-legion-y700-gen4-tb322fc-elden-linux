# #842 `pipewire-pulse` 对不存在的 `PULSE_SINK` 静默回退默认 sink ⇒「不存在的 sink」不能当阴性对照

> 发现：2026-12-05 第二十四轮 lane b（`reports/atl-audio-r24-20261205.md` §6②）。

## 现象

`pa_simple_new()` 指定 `PULSE_SINK=no-such-sink` 时：**连接成功、写入成功、err=0**（不报错）。
真实 PulseAudio 会返回 `PA_ERR_NOENTITY`，pipewire-pulse 则是**静默落到默认 sink**。

后果：把「不存在的 sink」当 NEG（「若出错就说明隔离生效」），会得到「一切正常」的假绿。

## 判据 / 修法

- NEG 只能用**行为**判，不能用「名字不存在」判：本项目的 NEG 改为「同一 monitor 不播放 ⇒ 必须静音（S7）」。
- 要判「是否真落到目标 sink」，用 `pactl list sink-inputs` 看 `Sink:` 字段，或对比两条采集的字节/统计量（见 #841）。

## 规则

音频后端类判据：**不要用「配置里写了一个不存在的目标」做阴性对照**。判据必须落在可观测行为上
（有没有声音、落到哪个 sink、input 的 `Sink:` 字段），而不是落在「后端会不会报错」这种实现细节上。
