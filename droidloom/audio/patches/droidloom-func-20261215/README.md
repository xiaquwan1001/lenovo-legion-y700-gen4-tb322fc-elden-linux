# droidloom 音频输出面判据包（r106 lane E，2026-12-15）

> 对象：设备在役 droidloom `v0.1.0-66` 的**音频输出经宿主播音桥**这条线（cell 播放 → 宿主 `droidloom-audio` broker → PipeWire sink）。
> 读数与结论见 `reports/droidloom-func-r106-20261215.md`。本目录只放**可复跑判据**，不含对上游的补丁（本轮零外发）。

## 判据

| 级 | 判据 | 命令 | 本轮读数 |
|---|---|---|---|
| **P1（PCM 级，主判据）** | 宿主 sink monitor 录音 rms ≥ 300 LSB（≈ -40.8 dBFS）；成对 A/B 时另要求 A ≥ 5×B | `sh check-audio-output.sh --pcm <raw> [--min-rms 300]` / `--pcm A --baseline B` | r106 全部臂 **FAIL**（rms 0.00）；2026-12-20 实测 B2/B3/B4 FAIL、A3/A2 PASS（§6 报告） |
| **P2（图级旁证）** | `pw-dump` 中 `droidloom.playback.<gen>` 节点 + 2 条 link 接 `…HiFi__Speaker__sink` | 见 `reports/…r106…md` §4.2 的命令 | ✅ 成立（A 臂） |
| **P3（日志级旁证）** | `journalctl -b _UID=1001 _SYSTEMD_USER_UNIT=droidloom-audio.service` 出现新 generation 的 `Playback 48000/2 PCM16, four shared buffers, generation <id>, burst_position=true` | `grep -c 'droidloom-audio: Playback'` | ✅ 每次起播 +1（generation 变更） |

**分级纪律**：P2/P3 绿**不算**功能绿（r87 用过的同一条纪律）；只有 P1 绿才算「音频回环出声」成立。

## 本脚本（`check-audio-output.sh`）

```sh
sh check-audio-output.sh --pcm <file.raw> [--min-rms 300]   # rc 0=PASS 1=FAIL 2=用法/缺文件
sh check-audio-output.sh --pcm <A.raw> --baseline <B.raw> [--min-rms 300] [--min-ratio 5]  # 成对 A/B 判据（推荐）
sh check-audio-output.sh --gen {tone|zero} <out.raw> [secs] # 造样本（离线）
sh check-audio-output.sh --selftest                         # 阴性对照：ok=8 bad=0
```

`--selftest` 的 8 条：`tone→PASS`；`zero→FAIL(1)`；`empty→FAIL(1)`；`tone@min_rms=30000→FAIL`；缺文件→`rc=2`；
B2-like 本底（rms≈113）在默认阈值 300 下→FAIL；成对 A3-like/B3-like→PASS；成对 B2-like/B3-like（ratio<5）→FAIL。

2026-12-27 收紧口径：旧默认 100 与实测底噪（B2=113.52 / B3=77.70 / B4=86.13）贴近，B2 会误 PASS；
默认阈值改为 **300**（B2/B3/B4 均 FAIL，A3=970.16 / A2=2416.42 / pcm1=574.59 仍 PASS），并加
`--baseline/--min-ratio` 成对判据（A ≥ 5×B）；显式 `--min-rms 100` 仍可覆盖。

## 臂设计约束（本轮实测踩到的两条，别再踩）

1. **不要用「节点在否」当 A/B 判据**：`droidloom.playback.<gen>` 在 idle 臂仍在图上（node linger），B 臂不归零。
    区分臂用 **generation 变更 / broker 日志行增量** + P1。
2. **`systemctl --user stop droidloom-audio.service` 不是阴性对照**：`droidloom-audio.socket` 仍 active，cell 一起来就把 service 拉回（新 pid / 新 generation）。
   要断流 = 先停 socket 再停 service（恢复 = `start droidloom-audio.socket`）。
3. **播放侧必须在 cell 内算「前台」**：否则 Android 17 的 `OP_CONTROL_AUDIO`（默认 `MODE_FOREGROUND`）让 AudioService 把播放器标成
   `mutedState:opControlAudio`，AudioTrack 写入的帧全被丢掉（本轮 3 种 `cmd appops set … allow` 覆盖均无效）。

## 设备侧命令序列（读数口径；全部走 `scripts/device-lock.sh`）

```sh
# 0) 采集：宿主 sink 52 的 monitor，s16le/48k/2ch
XDG_RUNTIME_DIR=/run/user/1001 pw-record --target=52 --format s16 --rate 48000 --channels 2 /tmp/a.raw &
# 1) 触发（cell 内起播；示例 = 内置 Music 的 AudioPreview）
adb -s 10.177.0.2:5555 shell \
  'am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d content://media/internal/audio/media/170'
# 2) 读三路
sh check-audio-output.sh --pcm /tmp/a.raw
XDG_RUNTIME_DIR=/run/user/1001 pw-dump | grep -c '"node.name": "droidloom'
adb -s 10.177.0.2:5555 shell 'dumpsys audio | grep -E "AudioPlaybackConfiguration piid" | tail -2'
journalctl -b _UID=1001 _SYSTEMD_USER_UNIT=droidloom-audio.service --no-pager | tail -3
```

## 回滚

本判据包**不写设备配置**；实验用到的设备写动作与复原见 `reports/droidloom-func-r106-20261215.md` §6
（appops 复原 `foreground`、`am force-stop`、`droidloom-audio.service` 回 `active`、cell `/data/local/tmp` 临时文件已删）。
