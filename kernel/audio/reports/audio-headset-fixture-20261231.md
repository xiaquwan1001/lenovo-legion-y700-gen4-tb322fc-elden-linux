# kernel audio 耳机 HPH / TX3 夹具上机（2026-12-31，P1 机检）

- 结论数字：**P1 机检 9/9 PASS + 恢复读回 PASS；P2 HIL 2 项 BLOCKED（HIL 缺件）**。
- [夹具](../scripts/fixture/audio-fixture.sh) · [逐项汇总](artifacts/audio-headset-fixture-20261231T122953Z/summary.txt) · [标定](artifacts/audio-headset-fixture-20261231T122953Z/calibration.txt) · [混音器前](artifacts/audio-headset-fixture-20261231T122953Z/mixer-before.txt) / [后](artifacts/audio-headset-fixture-20261231T122953Z/mixer-after.txt) · [恢复读回](artifacts/audio-headset-fixture-20261231T122953Z/restore.txt)。
- [完整窗口清单](artifacts/audio-headset-fixture-20261231T122953Z/SHA256SUMS.txt)含本地波形、指标与日志。2027-01-01 复核本地 181/181 项一致，其中 94 项可从 Git 直接校验，另 87 项未入库。干净检出不能用全量清单判定缺件。
- 设备：TB322FC/elden，Linux 槽 `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；
  tplg `c6fffdbc…73eb42`（stock，18236 B，130 控件，3 PCM），恢复读回后 tplg sha/尺寸/控件数/PCM 数一致。
- 状态词边界：真 codec 模拟通路（HPH DAC/HPHL/HPHR、AMIC2 耳麦麦）与物理插拔 **未上机**；L4 听感 **未上机**，不写机判 PASS。

## 逐 case 读数

| case | 层 | verdict | 关键读数 |
|---|---|---|---|
| c1-metrics-selftest | L0 | PASS | 指标件 selftest 29/29、runner 36/36；noise 变异被 T1 打红、假静音变异被 T6 打红 |
| c2-userspace-loopback | L0 | PASS | `tone band_frac=1.0 rms=-9.9 dBFS clip=0`；`silence rms=-240.0`；`noise band_frac=0.004` |
| c3-playback-capture | L1 | PASS | `mon floor=-240.0 / tone=-9.8 band_frac=1.0 / gain=230.2 dB`；`mic tone_band=-28.9`；`muted mic band_frac=0.003 band=-64.7`；`mutesilent mic rms=-49.2 band_frac=0.002`；音量 0.21→0.55→0.21 |
| c4-mute-mixer-readonly | L1 | PASS | `wpctl [MUTED]=1`、`pactl Mute: yes=1`；`Left/Right Playback Volume=1023` 与 `stream0.vol_ctrl0 MultiMedia1 Playback Volu=8192` 静音前后逐值不变 |
| c5-hph-readonly | L1 | PASS | HPH 8 个控件可 cget（`HPHL/R Switch=off`、`Vol=20`、`HPH Type=0`、`RX HPH Mode=0`、阻抗=268435454）；`jack_lines=5`；`RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1` 路由控件在 stock tplg 上不存在（需新 tplg `779a4465` + card rebind，**未上机**） |
| c6-tx3-capture | L1 | PASS | `floor band=-66.9 dBFS / 0.009`；`tone band=-28.4 dBFS / 0.998`，抬升 `38.5 dB`、`band_frac Δ=1.0`，`clip=0`、`headroom=2.4 dB`、`thd=-39.1 dB`（T9 未标定，只记录）；`silence band=-67.9 / 0.007`；TX3 路由 off 后 `bytes=0` 无采集；采集 `hw:0,2` 需 2 声道（`-c 1` 不支持） |
| c7-jack-dmesg | L1 | PASS | `Headset Jack input=1`、`Mic Jack input=0`、jack 控件行=2；dmesg 当前 ring jack 命中=0、boot 日志命中=2；audio 上下文错误新增=0（白名单外=0）；物理插拔=**未上机**（L4/HIL 抽检项，不参与 PASS 判定） |
| c8-restore-readback | L1 | PASS | 逐键 before=after；`tplg_sha/size`、`pcm_count=3`、`controls_count=130`、`mixer_controls_sha`、PID/服务（pipewire/wireplumber/pipewire-pulse 各 1）、`sink_volume=0.21`、`sink_mute=0`、`tmp/shm_residue=0`。`systemctl_failed` 为设备既有 session scope failed 计数（起跑=收尾，门记 `PREEXISTING_NONZERO`） |
| p1-2-snd-aloop-probe | L1 | PASS | `modinfo` 有 `snd-aloop.ko`；`modprobe` rc=0，card 1→2（新增 `Loopback`）、PCM 3→5；`rmmod` rc=0 后 card 1、PCM 3、模块 0。坑：wireplumber 自动 open `controlC1` 持 refcnt，需临时 stop wireplumber 再 rmmod、随后恢复 active |
| c5-hph-loopback | L3 | BLOCKED | `未上机(HIL 缺件)`：需 USB 声卡 line-in、3.5 mm 环回线/假负载 |
| c6-headset-mic-inject | L3 | BLOCKED | `未上机(HIL 缺件)`：需假麦头（隔直+限流）与外部信号源 |
| restore（顶层） | L1 | PASS | `restore-before.txt` vs `restore.txt` 逐键门 PASS（`systemctl_failed` 为基线既有计数） |

## 阴性对照（均按 1 kHz 频带口径，非宽带 RMS）

- c2：`silence` rms -240 dBFS、`noise` band_frac 0.004（错频率不进 1 kHz 带）。
- c3：sink 软件 mute 后 `muted mic band_frac=0.003`、1 kHz 带比 tone 低 35.8 dB；`mutesilent` rms 不高于 floor + 2 dB、band_frac=0.002。
- c6：静音注入 `band_frac=0.007`、1 kHz 带比 tone 低 39.5 dB；TX3 路由 off 无采集 raw（`bytes=0`）。
- 夹具自检变异件：错频率 noise 被纯度门打红；带 1 kHz 的假静音被 T6 门打红；恢复读回缺任一必查键/残留/服务异常均被打红。

## 本轮修过的夹具问题（已落盘在 `kernel/audio/scripts/fixture/`）

1. `setpriv` 选项顺序：`--init-groups` 放在 `--reuid/--regid` 之后在设备上报 `initgroups failed: 不允许的操作`，改为 `--init-groups --reuid=… --regid=…`。
2. `device-ctl` 子命令把 `[lock] acquired…` 打到 stderr，会污染 stdout 读数；`fx_dev_ssh` 同步过滤该行。
3. `dev-probe.sh` 的 `amixer sget name=` 对 DAPM 控件不可靠，改为 `controls` 查 numid 后 `cget numid=`（修复 c5 全 ABSENT 假红）。
4. `dev-mixer-snapshot.sh` 控件名修正为实际截断名 `stream0.vol_ctrl0 MultiMedia1 Playback Volu`（修复 c4 假红）。
5. `dev-dmesg.sh` 错误正则改为词边界（原 `fault` 命中 `default` 造成 99 行假错误），并补 boot dmesg jack 命中统计（ring 可能被 Android 容器日志冲掉）。
6. `dev-play-record.sh` 创建 `/dev/shm/eld-fx` 后 `chmod 777`（root 建目录导致 uid 1001 `pw-record` 权限不够写文件）。
7. `dev-restore.sh`/收尾顺序：先清理 `/dev/shm/eld-fx` 再采 restore-after，避免 `shm_residue` 误报；`systemctl_failed` 基线既有计数按 before=after 放行并标注 `PREEXISTING_NONZERO`。
8. C6/C7 设备侧 body 补齐（`dev-tx3-capture.sh` 自动探测采集声道数 1→2/plughw，`dev-jack-probe.sh` 只读）；顶层 `--restore` 用 `restore-before.txt` 做真实 before/after 门。
9. 新增 `dev-aloop-probe.sh`：snd-aloop 可逆探测（临时停/起 wireplumber）。

## 仍需 HIL / 未上机项（HIL 硬件清单）

| # | 硬件 | 用途 | 状态 |
|---|---|---|---|
| 1 | USB 声卡（line-in，48 kHz） | HPH 电声环回采集、夹具自标定 | 未上机（HIL 缺件） |
| 2 | 3.5 mm TRRS 环回线（线序 CTIA/OMTP 待实测） | 设备 3.5 mm → USB 声卡 line-in | 未上机（HIL 缺件） |
| 3 | 假负载（3.5 mm 插头 + 2×32 Ω，可选 1 kΩ 串阻） | 保护功放/示波器探针/无环回确认输出 | 未上机（HIL 缺件） |
| 4 | 假麦头（3.5 mm TRRS 插头 + 隔直 1–10 µF + 串阻 1–2.2 kΩ） | AMIC2/耳麦麦电注入（C6 P2） | 未上机（HIL 缺件） |
| 5 | 小扬声器/耳机单元 + 支架 | 内置麦 AMIC1 声学耦合（P1 已用设备自带外放/内置麦路径替代） | 可选 |
| 6 | USB 继电器/舵机 + 3.5 mm 测试插头 | C7 自动插拔 ≥3 轮 | 未上机（HIL 缺件） |
| 7 | 转接线（3.5 mm ↔ 双 RCA / TRRS↔TRS） | 接多数 USB 声卡 line-in | 未上机（HIL 缺件） |

L4 听感抽检 **未上机**，不作为机判 PASS。
