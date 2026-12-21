# T80 真空⑤（听见）转机器判据：扬声器 → 空气 → 麦克风（2026-12-01）

> 一句话：`scripts/audio-path-verdict.sh` + `scripts/audio-metrics.py` 把「改完音频链之后只能贴耳朵听」变成三段可量判据：
> 纯音到 sink（数字）/ 纯音被内置麦克风采到（空气）/ 静音后回到地板（阴性）。
> 上机 **PASS**：数字 +230.2 dB、声学 **+10.8 dB**（band 占比 0.889、纯净度差 0.9）、静音 −0.4 dB、收尾干净；
> 把声学门抬到 40 dB ⇒ **FAIL**（判据不恒绿）；用户正在放音频时 ⇒ **SKIP**（实测 −18.8…−24.3 dBFS 三次触发）。

## 1. 为什么要它

`TASKS/next/T80.md` 的六类真空里，⑤ = 「主观『看见/听见』验收（撕裂/杂音）」。功放（aw88461）、
编解码、路由、tplg 每次改动目前只能靠人贴耳朵判断「有没有声音、有没有杂音」。本轮的「听见」半边做成机器判据，
「撕裂」半边仍是人（见 §6）。

## 2. 判据（三段 + 两道门）

| 段 | 内容 | 阈值 | 实测（PASS 那次） |
|---|---|---|---|
| ① 数字 | 采 sink 的 `.monitor`：放 1 kHz 纯音时电平必须远高于地板，且带占比 ≥0.9 | `tone_mon − floor_mon ≥ 30 dB` | **+230.2 dB**，band 1.000 |
| ② 声学 | 采内置麦克风：同一段纯音必须被「听见」，且成分就是它（纯度） | `+3 dB`、`band_frac ≥ 0.5`、`Δband_frac ≥ 0.4`、`clip_frac = 0` | **+10.8 dB**，band 0.889，Δ0.9 |
| ③ 阴性 | 把 sink 静音再放同一段纯音 ⇒ 麦克风必须回到地板 | `muted_mic − floor_mic ≤ 2 dB` | **−0.4 dB** |
| 安全门 | sink monitor 地板必须 ≤ −55 dBFS，否则 **SKIP**（有人在听东西，本脚本不插播纯音） | −55 dBFS | 用户流活跃时 **−18.8 / −22.2 / −24.3** ⇒ 三次都正确 SKIP |
| 收尾门 | sink 音量数字与静音位复原、无残留 `pw-record` | 精确相等 | `Volume: 0.30`、muted 0/0、残留 0 |

**为什么增益门只给 3 dB**：本机内置麦克风与扬声器的空气耦合很弱，sink 音量 0.30 时实测 SNR 在 **4.4–11.8 dB** 之间漂
（15:47 那次真跑就是 **4.4 dB ⇒ FAIL**，不是阈值把戏）。所以判别的重心放在**纯度门**上：
地板的环境噪声 `band_frac` 实测 0.001–0.003，纯音一到就跳到 0.889–0.966 —— 这两类样本完全分离，
而增益门只负责「确实有能量进来」。

## 3. 上机读数（2026-12-01 15:42–15:50，设备 `7.3.6-debug-vk189-suspend-ga6726a2def8f`）

| 跑 | floor mic / mon | tone mic / mon | muted mic | 数字 Δ | 声学 Δ | band（mic） | 结论 |
|---|---|---|---|---|---|---|---|
| 手工三段（15:42） | −51.9 / −240.0 | −42.3 / −9.9 | −56.3 | +230.1 | **+9.6** | 0.966 | 读数可用 |
| `--go` #1（15:47:47，AC_DB=5） | −48.5 / −240.0 | −44.1 / −9.8 | −55.2 | +230.2 | **+4.4** | 0.947 | **FAIL**（真实低 SNR） |
| `--go` #2（15:48:32，AC_DB=3） | −55.0 / −240.0 | −44.2 / −9.8 | −55.4 | +230.2 | **+10.8** | 0.889 | **PASS** |
| `--go` #3（15:50:40，`APV_AC_DB=40`） | −56.0 / −240.0 | −44.2 / −9.7 | −56.7 | +229.9 | +11.8 | — | **FAIL**（判据会红） |

`--selftest` **20/20**（含 2 条变异：去掉增益门 ⇒ 0.9 dB 的差被误判「听见」；去掉 band 门 ⇒ 不纯的音被误判「纯」）；
`scripts/audio-metrics.py --selftest` **12/12**（合成夹具：全零 / 纯音 / 等功率白噪声 / 300 Hz / 削顶 / 双声道下混 / 带外变异）。

## 4. 两个必须记住的仪器事实（都是本轮实测撞出来的）

- **sink 静音不会让 `.monitor` 变哑**：`wpctl set-mute @DEFAULT_SINK@ 1` 之后 monitor 仍采到 **−9.9 dBFS** 的纯音，
  而同一刻麦克风从 −42.3 掉到 **−56.3** ⇒ 扬声器**确实**静音了。⇒ monitor 是**静音级之前**的取样点，
  **阴性对照只能放在声学侧**；拿 monitor 判静音会永远「失败」。
- **`pw-record --target <名字>`（pipewire 1.4.2）不认名字，静默回落到默认 source**：
  用 `--target alsa_output…sink.monitor` 与 `--target 78`（麦克风）录出来的两份文件 **md5 完全相同**
  （`217833c506ae4a2ab5c92e27ae58fdb5`）⇒ 必须用 `pactl list short sources` 现取**数字 id**。
  另：设备上没有 numpy，指标计算放宿主机（`scripts/audio-metrics.py`），raw 落 `/dev/shm` 再 `device-ctl get`。

## 5. 判据入口

```bash
python3 scripts/audio-metrics.py --selftest            # 12/12（合成夹具 + 带外变异）
bash scripts/audio-path-verdict.sh --selftest          # 20/20（判据 + 2 条变异）
bash scripts/audio-path-verdict.sh --go                # 约 15 s；sink 有人在用就 SKIP rc=3
APV_AC_DB=40 bash scripts/audio-path-verdict.sh --go   # 验证「判据会红」
```

输出 `KEY=VALUE`：`floor_mic/floor_mon/tone_mic/tone_mon/muted_mic/floor_mic_band/tone_mic_band/tone_mon_band/tone_mic_clip`、
`digital_gain_db/acoustic_gain_db/acoustic_band_delta/muted_gain_db`、`digital_ok/acoustic_ok/mute_ctrl_ok/cleanup_ok`；
日志 `out/audio-path-verdict/<ts>/`（`*.metrics` / `*.raw` / `main.log`）。退码 0 PASS / 1 FAIL / 2 用法 / 3 SKIP。

## 6. 明确仍归人的部分

- **「撕屏」**：需要逐帧看合成器出帧是否与动画一致（本轮结论：`grim` 单帧 92–400 ms，做不到 60 fps 级取证；
  `wf-recorder` 未装、`kmsgdiff` 类方案在该 GPU 上取不到帧 —— 见 `archive/20261219-reports-old/cc-page-switch-visual-20261201.md` §4）。
- **「杂音」的音色判断**：`band_frac` / `clip_frac` 只能抓「成分不对/削顶」，抓不到「高频嘶嘶声」这类需要听感的判定；
  要做可以再上 1/8 倍频程谱对比（把「正常」录一段当基线），但那是另一条判据。
- 真手指手感、电源/音量键硬入口（真空 ④）、宿主 OSK layer（真空 ③）—— 与音频无关，状态不变。
