# 音频「驱动全丢」定因与修复件（2026-12-04 第十轮附带；**设备侧状态未收口**）

> 用户报告：麦克风、扬声器、传感器等「很多驱动丢失」。本报告只收音频面；传感器面结论见 §4。

## 1. 结论（不是驱动丢失）

开机后 PipeWire 只剩「虚拟输出」、Sources 为空。硬件与驱动全在：

| 判据 | 读数 |
|---|---|
| `aplay -l` / `arecord -l` | card0 `LenovoY700Gen4`：MultiMedia1/2 Playback、MultiMedia3 Capture |
| mixer 控件 | `amixer -c0 scontrols` = **122** 条（UCM 要的 `SECONDARY_MI2S_RX …` 全在） |
| UCM | `/usr/share/alsa/ucm2/Qualcomm/sm8750/Lenovo-Y700-Gen4/HiFi.conf` + `conf.d/sm8750/Lenovo-Y700-Gen4.conf` 在 |
| 采集实测 | `arecord -D hw:0,2 -c2 …` 录到 2 s；`pw-record` 2 s = 280 576 帧，peak 1054 / rms 58（非零） |
| 播放实测 | `aplay -D hw:0,0` 静音 1 s 通过 |

真因 = **启动期竞态**：ADSP 音频图比声卡注册晚就绪，dmesg 有
`qcom-apm gprsvc:service:2:3: CMD timeout for [1001021] opcode`（6.37 s）。WirePlumber 的
ACP(alsa-card-profile) 探测采集 PCM 失败 ⇒ 整卡判「无可用 profile」⇒ PipeWire 只留 dummy 节点。
手工 `systemctl --user restart wireplumber` **两次实测都立刻恢复**（出现
`内置音频 Speaker playback` 与 `Internal analog microphone (WCD939x AMIC1)`）。

## 2. 修复件（已部署到设备，仓内真源）

| 件 | 作用 |
|---|---|
| `scripts/wait-alsa-card-ready.sh` | user unit `ExecStartPre`：等「卡 + pcm0p/pcm2c info + mixer 控件 ≥100」，**不打开任何 PCM** |
| `scripts/systemd/wireplumber-alsa-wait.conf` | `/etc/systemd/user/wireplumber.service.d/50-wait-alsa.conf` |
| `scripts/wireplumber-alsa-selfheal.sh` + `scripts/systemd/wireplumber-alsa-selfheal.service` | 起完再检查：Sinks 里只有「虚拟输出」就重启 wireplumber（≤3 次），`enabled` 已生效 |
| `scripts/deploy-wireplumber-alsa-wait.sh` | 部署 + `--verify-only` |

**v1 的坑（已改掉，写进脚本头注）**：v1 用 `aplay/arecord` 真开一次 PCM 当就绪判据 ⇒ 重启后反而稳定落到
「虚拟输出」（探针刚放开的 DPCM 后端未回收）。**判据不许扰动被测量对象**。
**unit 的坑**：自愈 unit 不能写 `PartOf=wireplumber.service`（它的动作正是重启 wireplumber ⇒ 自我了断，
实测 `start-limit-hit`）。

## 3. 设备侧现状（**未收口，需重启**）

反复重启 wireplumber/pipewire 后 ADSP 侧的 `qcom-prm gprsvc:service:2:7: CMD timeout for [100100f]` 开始
连续刷（uptime ≈ 3 h），此刻 PipeWire 又只剩「虚拟输出」，`wpctl` 偶发挂住 ⇒ **音频栈要 reboot 才能清**。
⇒ 下一会话：**先重启设备**，再验 §2 的两条判据（真 sink + 真 source）是否在无人工干预下自动出现。

## 4. 同时核过的其它「丢失」面

- **传感器（Linux 侧正常）**：`HasAccelerometer=true`、`AccelerometerTilt=face-up`、`HasAmbientLight=true`、
  qrtr svc **400** 在、`/dev/fastrpc-adsp` 在、`elden-sensorspd` running 3 h+。
- **传感器/相机（安卓内缺失，另一件事）**：dmesg `Could not find android.hardware.sensors.ISensors/default in the VINTF manifest`。
- **相机节点**：开机后 `/dev/video*` 只有 1 个（sysfs 19 个 video + 32 subdev），`udevadm trigger` 后 19/19 齐。
- **生产内核仍有 fork 缺陷**：`SMR mask 0x40/0x20 out of range for SMMU (0x2)` ×22（fastrpc compute-cb 11 个挂不上 CDSP）；
  修法 `patches-userland/arm-smmu-preserve-mask-20261204/` 已在零写盘试机件 PASS（SMR 越界 22→0），**尚未进 boot_b**。
