# 设备「声音输入输出都不在」真因：WirePlumber 路由状态丢失（不是驱动加载失败）

> 2026-12-03T09:5xZ。触发 = 用户反馈「由于驱动加载问题，声音输入输出都不在，没法测语音输入」。
> 结论：**驱动与设备全部在位**；丢的是用户态 PipeWire/WirePlumber 的 ALSA 路由（Sink 退化成「虚拟输出」、Sources 空）。重启 wireplumber 即恢复，无需重启设备、无需换内核/模块。

## 1. 症状（修前，现查）

```
$ wpctl status            # 以桌面用户、XDG_RUNTIME_DIR=/run/user/1001
Audio
 ├─ Devices: 55. 内置音频 [alsa]
 ├─ Sinks:   * 38. 虚拟输出   [vol: 0.60]      ← 只有 dummy
 ├─ Sources: （空）
```

`scripts/device-regression.sh --quick` 同刻把 `audio` 判 **SKIP**（「Sinks 段无名字含 Speaker 的条目」）——这条 SKIP 设计上就是在说「宿主音频不归本脚本判」，不是设备坏。

## 2. 驱动面核查（全部正常，逐条命令）

| 检查 | 读数 |
|---|---|
| `cat /proc/asound/cards` | `0 [LenovoY700Gen4]: sm8750 - Lenovo-Y700-Gen4`（卡在） |
| `aplay -l` | `card 0: … device 0: MultiMedia1 Playback` / `device 1: MultiMedia2 Playback`（PCM 在） |
| `dmesg`（boot） | `remoteproc0: Booting fw image qcom/sm8750/adsp.mdt` → `adsp is now up`；`PDR … audio_pd`；`wcd939x_codec … bound sdw:2:0:0217:010e:00:4` / `sdw:3:…:00:3` |
| i2c codec | `/sys/bus/i2c/devices/9-0034`、`9-0037` 名字均 `aw88461`、`driver=aw88461`（两颗功放都 bound） |
| 占用 | `fuser -v /dev/snd/*` 只有 `wireplumber`（无第二家抢占，droidloom 也没抢） |

旁注（不是故障，只是日志噪声）：`ASoC: no backend DAIs enabled for MultiMedia2 Playback, possibly missing ALSA mixer-based routing or UCM profile` —— 这是 ALSA 侧「没配路由」的提示，正好对应下面的用户态问题。

## 3. 修复（一条命令，已执行）

```sh
systemctl --machine=xuqianhui1001@.host --user restart wireplumber
# 或设备上： runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user restart wireplumber
```

修后同一 `wpctl status`：

```
 ├─ Sinks:   * 35. 内置音频 Speaker playback            [vol: 0.18]
 ├─ Sources: * 34. 内置音频 Internal analog microphone (WCD939x AMIC1) [vol: 1.00]
```

## 4. 判据（可复跑）

- 正面：`wpctl status` 的 Sinks 出现名字含 `Speaker` 的条目、Sources 出现 `WCD939x` —— 二者同时在场才算恢复（只有 Sink 不算）。
- 反面：修前该两项缺失、`device-regression --quick` 的 `audio` = SKIP；重启 wireplumber 后仍缺 ⇒ 才去查驱动/固件面。
- 不要用「重启设备」当第一次尝试：本条实证驱动全在位、重启用户态服务即可（设备今天已重启多次，不受益）。

## 5. 与 T58 的关系

用户裁定「用之前的结果」结项 T58（语音输入曾实测上词：无人 E2E PASS + OSK 语音键桥协议级 PASS）。本条只解释「现在的测不了」不是功能回归，而是用户态音频路由丢了，并且已经恢复 —— 后续若还想现场复测语音，先按 §3 恢复 Sink/Source 再测。
