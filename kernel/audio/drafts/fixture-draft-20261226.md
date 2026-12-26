# kernel audio 耳机 HPH / TX3 模拟麦 夹具草案（2026-12-26）

> 性质：**host-only 草案**（只读调研 + 方案）。本轮**未碰设备**（无 ssh/adb/fastboot/device-ctl）、
> 未改任何既有脚本/UCM/tplg/报告、未 git add/commit/push、未外发。唯一新增 = 本文件。
> 上游方案：`device/reports/fixture-test-platform-plan-20261226.md`（§2 行 7、§3 层模型、§4 P1-5/P2-9）；
> 人工批次：`device/reports/human-device-batches-20261226.md` §7（slug `kernel-audio-headset`，task `t-20261226-cc8c6a`）。
> 状态词限定：**已具备 / 需补件 / 需 HIL / 未上机 / 未证实 / 未解**。凡未上机项一律不冒充已验证。

## 0. 结论（数字先行）

- **能做机判的部分**：播放/录音数据通路、1 kHz 频带能量、静音阴性对照、频响/THD/左右分离/串音、
  jack/dmesg 事件、mixer 只读前后值、tplg sha + 卡控件数 + PID 恢复读回 —— 全部可由「注入信号 → 采集 → 指标 → 门」
  自动判，**不需要人耳**。这批夹具 ≈ 把 §7 批次里「agent 能自动做」的那 80% 系统化，并把「听感」拆成可判电学量。
- **不能冒充的部分**：客观电声读数（USB 声卡环回/内置麦耦合）**只证明电信号通路**（设备 DAC → 3.5 mm 口 → 线/空气 →
  ADC），**不证明「人耳听感」**；听感主观判断**留 L4**，不写进 PASS/FAIL 门。
  真实 codec 模拟通路（WCD939x HPH DAC/HPHL/HPHR、麦克风 bias/模拟麦）与物理插拔硬件行为标 **HIL / 未上机**。
- **两个必须先承认的既有事实（决定夹具怎么写）**：
  1. **stock tplg（`c6fffdbc…`，130 控件）没有 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1` 路由控件**，
     只有 `SECONDARY_MI2S_RX Audio Mixer MultiMedia1/2`（`EV/baseline-extra.txt:71-72`）；新件 tplg
     （`779a4465…`，129 控件）才有 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`（numid=61，`EV/new-controls-and-dmesg.txt:68`）。
     ⇒ **耳机（RX_CODEC_DMA_RX_0）播放路由在 stock 上是否存在/可写，属未上机未证实**；
     新 tplg 是「已知有该路由控件」的那一版（本轮不擅自改 UCM/tplg，见 §9）。
  2. **mute 是 PipeWire 软件静音、不是 mixer 控件**：`wpctl set-mute @DEFAULT_SINK@ 1` 后三个 numid
     （1/2/58）**预期逐值不变**、`.monitor` 仍 −9.7 dBFS、`muted-mic` 的 1 kHz 带消失
     （`band_frac` 0.001/0.013/0.014，`mute-ctrl-ok-rootcause-20261226.md` §0/§2/§5）。
     ⇒ 阴性对照**必须用 1 kHz 频带口径**（`band_frac`/`band_dbfs`），**不能用宽带 RMS vs 一次 floor**（既有脚本缺口）。
- **阈值不拍脑袋**：本稿所有门都给「初版门 + 可调区间 + 依据」，并规定**相对门**（同 run 的 floor 为参考）
  与 `--calibrate` 标定 run（先只记录不判、再固定门，§4.4）。无实测支撑的项（THD、电环回增益、串音）明确标
  「未标定，首轮只采基线」。
- **工作量拆分**：P0 = host-only 可做（指标件扩展 + runner 骨架 + 信号件 + 用例定义）；
  P1 = 1 个设备窗口（userspace 先验 + mute 只读 + TX3 直测 + HPH 路由只读探测）；
  P2 = 需 HIL 硬件（USB 声卡环回 / 假麦头 / 继电器插拔）+ 设备窗口 + 标定。

## 1. 分层：什么算「等效输入」、能证明什么

沿用 `device/reports/fixture-test-platform-plan-20261226.md` §1 的 L0–L4：

| 层 | 本主题做法 | 能证明 | 不能证明 |
|---|---|---|---|
| L0 | PipeWire 虚拟 sink/loopback（`pactl load-module module-null-sink`、`pw-loopback`）→ `pw-record` | 注入→采集→指标管线自证；指标件/阈值/runner 正确 | codec、HPH、模拟麦 |
| L1 | 设备侧真实 ALSA/PipeWire 端点：`pw-play`/`aplay -D hw:0,0` → `pw-record --target <id>` / `arecord -D hw:0,2`；mixer 读写（只读为主）、`wpctl set-mute/volume`（可复原） | 设备 playback/capture 数据通路、UCM/路由、静音语义、jack/mixer 可读 | 3.5 mm 模拟电路、HPH DAC、麦克风 bias |
| L2 | （不适用）QEMU 无本机 codec/tplg 模型 | — | — |
| L3 | **HIL 电声**：3.5 mm TRRS 环回线 / 假负载 + USB 声卡（line-in）；隔直 + 假麦头注入；继电器插拔 | **电信号通路**（DAC→jack→线→ADC / 信号源→隔直→假麦头→麦克风引脚） | 空气耦合/听感/主观音质 |
| L4 | 人耳听感：是否从耳机出声、有无爆音/断续、左右听感平衡、舒适度 | 主观验收 | 不应作为唯一功能门；不写 PASS/FAIL 机判 |

**边界**（写进每份夹具 summary）：本文的「声学/电声」读数只回答「信号在不在、是不是我们放的那段、纯不纯」，
**不回答「好不好听」**；后者 L4 人工抽检，单列字段、不与机判混淆。

## 2. 夹具拓扑（三条链，按可用硬件递进）

### 2.1 链 A（L0，userspace 先验；不需 HIL、不需额外硬件）

1. 宿主生成确定性信号件（沿用 `audio-path-verdict.sh:293-300` 的 1 kHz 生成法，48 kHz / 立体声 16 bit / 半幅 2 s）：
   `tone1k.wav`、`sweep.wav`（log 100 Hz–8 kHz）、`silence.wav`、`tone1k-L.wav`、`tone1k-R.wav`、`noise.wav`。
2. 设备侧（uid-1001 PipeWire 会话）：
   `pactl load-module module-null-sink sink_name=elden_fixture_sink`（或 `pw-loopback`）→
   `pactl list short sources | awk ...` 现取 **数字 source id**（头注已证：`pw-record --target <名字>` 不认名字、
   会静默回落默认 source）→ `pw-play --target <sink id> tone1k.wav` 与 `pw-record --target <mon id>` 同时跑（成对采集，
   复用 `EV/apv-new-vol55/20261226-111154/dev-rec.sh` 的 `mon+mic 成对` 写法）。
3. 判：`audio-metrics.py` 得 `band_frac ≈ 1`、`rms_dbfs` 与 `band_dbfs`。
- 作用：**先验**注入→采集→指标→门整条管线；证明的是 tests 自身与指标件正确，**不是** codec/HPH。
- **可选 `snd-aloop`**（内核 ALSA loopback，不走 PipeWire）：`snd-aloop` 给 bare-ALSA 一条环回（`arecord -D hw:<aloop>`）。
  现状：`kernel/build/patches/config-daily-c1` 是 7.2.0 配置快照，写 `CONFIG_SND_ALOOP=m`；**当前运行内核
  `7.4.0-rc6-…g0c176e8fd5eb` 是否带 `snd-aloop` 未证实**（`/proc/modules` 52 项、无音频模块 ⇒ 音频栈 builtin，
  `snd-aloop` 若加载会新增 card 并**改变 card 编号**，证据必须记 card id 名而非硬编码 `-c 0`）。→ P1 先探测。

### 2.2 链 B（L1，设备端点直测；需 1 个设备窗口）

- **播放侧**：停/不停 PipeWire 两条路都留：
  - PipeWire（默认 sink `内置音频 Speaker playback`，12-26 实测名）：`pw-play --target <sink id> tone1k.wav`；
  - bare-ALSA：`audio-alsa-init.sh playback`（写路由 + `Left/Right Playback Volume=400`）→ `aplay -D hw:0,0 tone1k.wav`
    （12-26 实测 cold/hot/6 次重复全 rc=0，`EV/new-bare-alsa.txt`、`EV/new-play-repeat.txt`）。
- **采集侧**：`arecord -D hw:0,2 -f S16_LE -r 48000 -c 1 -d 4 out.raw`（bare-ALSA，`hw:0,2` = MultiMedia3 Capture，编号**以
  `/proc/asound/pcm` 现查为准**）；或 `pw-record --target <mic id> --rate 48000 --channels 1 --format s16`。
- **HPH 路由**（耳机通路）：需把 `RX_CODEC_DMA_RX_0` 接上并开 WCD939x HPH 开关——见 §3.5 用例 C5；**路由可行性未上机**。
- **TX3**：`audio-alsa-init.sh capture`（或照其 capture 段逐条 `amixer -c 0 cset`）建
  `MultiMedia3 Mixer TX_CODEC_DMA_TX_3 on` → `ADC2 MUX` → `ADC2 Switch/SWITCH` → `TX DEC0 MUX=SWR_MIC` →
  `TX SMIC MUX0=SWR_MIC1` → `TX_AIF1_CAP Mixer DEC0 on`，再 `arecord -D hw:0,2`。

### 2.3 链 C（L3 HIL 电声；需硬件，见 §6）

- **HPH 电声环回**：设备 3.5 mm TRRS / TRS 口 ←→ 环回线 ←→ **USB 声卡 line-in/mic-in**（USB 声卡插宿主 USB，宿主
  `arecord -D plughw:<usb>` 采集；采样率固定 48 kHz、s16、stereo 以取左右分离）。设备侧只负责"放"，宿主侧负责"录"。
  备选：**假负载**（3.5 mm 插头接 32 Ω×2 模拟耳机，用于"无环回时只看是否有输出"或配合示波器/声卡）。
- **TX3 / 耳麦麦注入**：外部信号源（宿主 USB 声卡 line-out，或小型信号发生器）→ **隔直电容**（~1–10 µF）+ 串联限流/模拟阻抗
  （~1–2.2 kΩ，模拟 electret 负载）→ **3.5 mm TRRS 插头的 MIC 环**（"假麦头"）→ 设备 jack → AMIC2 headset-mic 通路。
  - 备选（不动 3.5 mm 电针）：**声学耦合**——小扬声器/耳机单元贴机身麦孔播 1 kHz（§7 批次已用内置麦空气耦合，pin 级注入是加强版）。
  - 注意：3.5 mm 耳麦 MIC 是**外部可插的模拟麦引脚**（AMIC2），而当前 UCM 只走 **AMIC1**（内置模拟麦，`ADC2 MUX=CH2_AMIC1`、
    `TX SMIC MUX0=SWR_MIC1`）；厂商映射里 headset-mic = **AMIC2 → ADC2 → DEC0 → SWR_MIC5 → MUX0**
    （`kernel/audio/archive/topics/MIC-ARRAY-2026-10-04.md` §3）。⇒ 走 3.5 mm 假麦头要把 `ADC2 MUX=CH2_AMIC2` +
    `TX SMIC MUX0=SWR_MIC5`，**枚举名与可写性未上机证实**（用 `amixer -c 0 sget name='ADC2 MUX'` 现查）。
  - **电气安全**：mic 引脚有 bias 直流，注入必须隔直；注入头制作属台架工作（§6 #4）。

## 3. 用例清单（每条：注入/采集 → 阳性判据 → 阴性对照 → 恢复读回）

> 约定：`EV` = `kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>/`；
> 每条都先落「基线快照」再动，跑完必做「恢复读回」。设备侧脚本一律 POSIX sh、整文件 `device-ctl put` 到 `/tmp` 再 `sh`；
> `device-ctl ssh` 默认 `S_TIMEOUT=10s` 会截断长命令 ⇒ **`S_TIMEOUT=300`**（12-26 已踩）。

### 3.1 C1 — 骨架/指标自证（L0，host-only，0 设备窗口）

- 注入：`audio-fixture-metrics.py --selftest`（合成夹具：sine / noise / clip / harmonic / sweep / 静音）。
- 阳性判据：`selftest` 全 PASS，且**变异件必须变红**（把 1 kHz 带挪到 3 kHz ⇒ `band_frac` 塌；去掉 `band_frac` 门 ⇒
  12-06 真失败夹具变绿 ⇒ 判据非恒真）。沿用 `audio-metrics.py --selftest` 现有 12 条 + `audio-path-verdict.sh --selftest` 风格。
- 阴性对照：合成「全零」录 1 s ⇒ `rms_dbfs=-240`（不是 0/inf）。
- 恢复读回：N/A（不改设备）；verify = rc=0。

### 3.2 C2 — userspace loopback 先验（L0，设备窗口 P1）

- 注入：`pw-play --target <fixture sink id>` 播 `tone1k.wav`（+ `silence.wav`、`noise.wav` 各一段）。
- 采集：`pw-record --target <mon id>`，`audio-metrics.py` 逐段算。
- 阳性判据：`tone1k` `band_frac ≥ 0.90`、`rms_dbfs` 落 `[−40, −3]`、`clip_frac == 0`；
  `silence` 段 `rms_dbfs ≤ tone − 30`；`noise` 段 `band_frac < 0.6`（区分频率）。
- 阴性对照：`silence.wav`（不注入有效信号）；`noise.wav`（错频率，不落 1 kHz 带）。
- 恢复读回：`pactl unload-module` 卸 fixture sink；`pactl list short sinks/sources` 回测前集合；
  `pw-play/pw-record` 残留 0（`ps -eo comm | grep -cx`）；默认 sink 音量/静音回测前值。

### 3.3 C3 — 设备 playback/capture 数据通路 + 裸 ALSA（L1，设备窗口 P1）

- 注入：`tone1k.wav`（4 s）经默认 sink（PipeWire）与 `aplay -D hw:0,0`（bare-ALSA）各放 1 次；重复 3 次冷/热交替。
- 采集：`pw-record`（monitor + mic）与 `arecord -D hw:0,2`（TX3，见 C6）。读数落 `metrics/`。
- 阳性判据：播放 rc=0（3/3）；monitor `band_frac ≥ 0.90`、`tone_mon − floor_mon ≥ 30 dB`（沿用 `audio-path-verdict.sh` 的
  `DIG_DB=30`，12-26 实测 230 dB）；`tone_mic − floor_mic ≥ 3 dB`（`AC_DB=3`，12-26 vol 0.55 实测 +15.9 dB，vol 0.18 仅 +0.9 dB
  ⇒ **声学段在默认音量下不可判**，要么设 `wpctl set-volume 0.55` 并跑完还原，要么只作 diag）。
- 阴性对照：静音注入（`silence.wav`）；`wpctl set-mute @DEFAULT_SINK@ 1` + 播 tone1k ⇒ **1 kHz 带消失**
  （`muted-mic.band_frac < 0.05`、`muted-mic.band_dbfs ≤ tone_mic.band_dbfs − 10 dB`，`mute-ctrl-ok-rootcause` §5-D）。
  另加 `mutesilent` 段（保持静音、不放音）区分"静音态自身噪声" vs 环境噪声。
- 恢复读回：sink 音量/静音回起跑值；残留 `aplay/pw-play/pw-record/arecord` = 0；`systemctl --user is-active`
  pipewire/wireplumber=active；`systemctl --failed`=0；`/dev/shm`、`/tmp` 无 `*apv*`/`*fixture*` 残留。

### 3.4 C4 — mute 与 mixer 只读前后对比（L1，设备窗口 P1）

照 `mute-ctrl-ok-rootcause-20261226.md` §5-A/B 的最小只读序列（**不改 UCM/tplg**）：

- A（只读快照）：`$AS wpctl get-volume @DEFAULT_SINK@`、`$AS pactl get-sink-mute @DEFAULT_SINK@`、
  `amixer -c 0 controls`、`amixer -c 0 cget numid=<现查 左/右 Playback Volume 与 stream0.vol_ctrl0>`。
- B（mute 前后）：`$AS wpctl set-mute @DEFAULT_SINK@ 1` → 再读同样三组 → `$AS wpctl set-mute @DEFAULT_SINK@ 0`。
- 阳性判据：`wpctl get-volume` 出现 `[MUTED]`、`pactl get-sink-mute` = `Mute: yes`，而
  `numid=1/2/58` **逐值不变**（= 确认软件静音、无硬件 mute 映射）。
- 阴性/反证：若 numid 变了 ⇒ 假设被推翻，**记未解并另行定位**（不得写 PASS）；若 `wpctl` 仍不显示 MUTED ⇒ FAIL。
- 恢复读回：`amixer -c 0 controls | wc -l` = 基线（stock 130 / new 129）、各 numid 值 = 快照值、sink 未静音。

### 3.5 C5 — HPH 耳机通路（L1 只读探测 + L3 电声，设备窗口 P1/P2）

- **P1 只读/可写探测（先做，不接 HIL）**：读 `HPHL Switch`/`HPHR Switch`/`HPHL Volume`/`HPHR Volume`/`HPH Type`/
  `RX HPH Mode`/`HPHL Impedance`/`HPHR Impedance` 的当前值与枚举域；读 `Headphone Jack` / `Mic Jack`（CARD iface）；
  确认 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1` 在**当前 tplg**上是否存在（stock 无 / new 有，§0 事实 1）。
  - 阳性判据：控件存在且可 cget；`amixer -c 0 cget numid=<Headphone Jack 现查>` 在插入前后值变化（jack 事件，见 C7）。
  - 失败停手：若 HPH 路由控件在 stock tplg 上不存在，**不改 stock 去"凑"**；记 "需新 tplg（779a4465）+ card rebind"（§0）。
- **P2 HIL 电声（接 §6 硬件后）**：
  - 注入：设备侧 `pw-play`（或 bare-ALSA `aplay`）播 `tone1k.wav`、`sweep.wav`、`tone1k-L.wav`、`tone1k-R.wav`、
    `silence.wav`，经 HPH 通路出到 3.5 mm 口 → 环回线 → USB 声卡 line-in → 宿主 `arecord`。
  - 采集：宿主 `arecord -D plughw:<usb> -f S16_LE -r 48000 -c 2 -d 4`；`audio-fixture-metrics.py` 出
    `rms_dbfs / band_frac / band_dbfs / clip_frac / thd_db / fr_rel_db[] / sep_db`。
  - 阳性判据（初版，见 §4）：环回 1 kHz `rms_dbfs ≥ floor + 20 dB`、`band_frac ≥ 0.90`、`clip_frac == 0`；
    扫频逐段落 §4 频响门；左右分离 `sep_db ≥ 20 dB`；外放不串音：**耳机播 tone1k 时内置麦 1 kHz 带不抬**
    （`mic.band_dbfs ≤ floor_mic.band_dbfs + 3 dB` 或 `mic.band_frac < 0.05`）。
  - 阴性对照：① 静音注入（`silence.wav`）⇒ 环回 `band_dbfs ≤ tone − 25 dB`；② **拔出头**（继电器断开/手工拔）⇒
    环回无 1 kHz；③ 错通道（`tone1k-L` 只应在 L，R 应 `≤ L − 20 dB`，反之亦然）；④ 不注入（只 record）⇒ floor。
  - 恢复读回：sink 音量/静音复原；HPH 开关/音量复原到测前值；AW88461 寄存器回 idle
    （`SYSST=0x0000` / `SYSCTRL=0xd343`，12-26 实测 idle 态）；tplg sha + 控件数 + PID 复原（§5）。

### 3.6 C6 — TX3 / 模拟麦注入（L1/L3，设备窗口 P1/P2）

- 注入：外部信号源（USB 声卡 line-out 或信号发生器）摆幅先标定 → **隔直 + 假麦头**进 3.5 mm MIC 环（AMIC2）；
  或声学耦合小扬声器到机身麦孔（AMIC1，现 UCM 已通）。
- 采集：`arecord -D hw:0,2 -f S16_LE -r 48000 -c 1 -d 4 out.raw`（bare-ALSA，先 `audio-alsa-init.sh capture`）或
  `pw-record --target <mic id>`（UCM Mic device = AMIC1）。
- 阳性判据（初版）：`band_frac ≥ 0.90`、`band_dbfs − floor_band ≥ 20 dB`（电注入应远好于空气耦合，实测 12-26 空气耦合 +15.9 dB
  是在 vol 0.55 下；电注入门需标定）、`clip_frac == 0`；`rms_dbfs` 落 `[−40, −3]`（增益标定后固定）。
- 阴性对照：① 信号源不注入（floor）；② 信号源传 `silence.wav`（静音注入）；③ 错通道/错路径：`ADC2 MUX` 指到未接的
  `CH2_AMIC3`（厂商观测 `peak≈72`，`MIC-ARRAY` §2）⇒ 必须落到 floor（证明判据不是靠环境）；④ `MultiMedia3 Mixer
  TX_CODEC_DMA_TX_3 off` ⇒ 无采集。
- 恢复读回：`ADC2 MUX` / `TX SMIC MUX0` / `TX DEC0 MUX` / `TX_AIF1_CAP Mixer DEC0` / `MultiMedia3 Mixer TX_CODEC_DMA_TX_3`
  逐条复原为测前值（快照对比）；tplg sha / 控件数 / PID 复原。

### 3.7 C7 — jack / dmesg 事件（L1 + HIL，设备窗口 P1/P2）

- 插入检测路径：① **P1 人工一次**——人把 3.5 mm 耳机插好（再拔、再插各一次），设备侧同一时刻读
  `dmesg | tail -n 40 | grep -iE 'Headset Jack|wcd939x|jack'` 与 CARD jack control；之后**不插拔**自动复测 C5/C6。
  ② **P2 HIL 继电器**——3.5 mm 测试插头 + 继电器/舵机由宿主控制做 ≥3 轮插拔，每轮落 jack 值 + dmesg 新行 + 时间戳。
- 阳性判据：`Headset Jack` input device 存在（`/proc/bus/input/devices` 含 `Lenovo-Y700-Gen4 Headset Jack`；boot 期
  `dmesg` 已有 `[6.46] input: … Headset Jack …card0/input6`）；插入/拔出时 CARD jack control 值变化 ≥1 次；
  `dmesg` 新行命中 `Headset Jack`（或 WCD939x HPH/开关相关）且 **无** `error|fail|fault|underrun|timeout`（audio 上下文）。
- 阴性对照：不插拔时 jack 值不应跳变；不插时 C5 环回无 1 kHz。
- 恢复读回：拔掉插头；dmesg 无新增 fault/underrun（区别于既有 boot 期一条 `CMD timeout for [1001021]`，属既有噪声，不作判据）。

### 3.8 C8 — 恢复读回（每条用例的收尾，独立断言）

统一「恢复读回」模板（跑完任何用例都必须全绿才算该用例通过）：

```sh
# 1) tplg sha + 尺寸（stock c6fffdbc…73eb42 / 18236 B；new 779a4465… / 13268 B）
sha256sum /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
stat -c 'size=%s mtime=%y' /lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin
# 2) 卡状态：card0 在、PCM 列表、控件数（stock 3 PCM/130 控件；new 2 PCM/129 控件）
cat /proc/asound/cards; cat /proc/asound/pcm; amixer -c 0 controls | wc -l
# 3) mixer numid 快照（按 name 现查 numid，不硬编码数字）
amixer -c 0 controls | grep -E "HPHL Switch|HPHR Switch|HPHL Volume|HPHR Volume|RX HPH Mode|ADC2 MUX|TX SMIC MUX0|Left Playback Volume|Right Playback Volume|stream0.vol_ctrl0"
# 4) PID / 服务 恢复
ps -eo comm | grep -cx pipewire; ps -eo comm | grep -cx wireplumber; ps -eo comm | grep -cx pipewire-pulse
ps -eo comm | grep -cx aplay; ps -eo comm | grep -cx pw-play; ps -eo comm | grep -cx pw-record; ps -eo comm | grep -cx arecord
systemctl --user -M 1001@.host is-active pipewire pipewire.socket pipewire-pulse pipewire-pulse.socket wireplumber
systemctl --failed
# 5) sink 音量 / 静音位 回基线（实测基线 volume 0.18、未静音）
# 6) 残留文件 / AW88461 idle 寄存器（可选）：SYSST=0x0000 / SYSCTRL=0xd343
```

- 阳性判据：tplg sha/尺寸 = 测前快照；控件数 = 测前；PCM 数 = 测前；`pipewire/wireplumber/pipewire-pulse` 各 = 1；
  `aplay/pw-play/pw-record/arecord` = 0；`systemctl --failed` 无输出；sink volume/mute = 测前；无 `/dev/shm`、`/tmp` 残留。
- 阴性对照：故意留一个 `pw-play` 或改 sink volume ⇒ 读回必须判红（夹具自检项，进 P0 selftest）。

## 4. 机判指标与初版阈值 + 标定方法

### 4.1 指标定义（逐项）

| 指标 | 定义 | 工具 | 现状 |
|---|---|---|---|
| `rms_dbfs` | `20log10(RMS)`，满刻度 0 | `audio-metrics.py`（已有） | 已有 |
| `band_frac` | `f0±band`（默认 1 kHz±50 Hz，Hann）能量 / 去 DC 总能量 | 同上（已有） | 已有 |
| `band_dbfs` | 频带清零后逆变换到时域再算 RMS | 同上（已有） | 已有 |
| `clip_frac` / `headroom_db` | `|x|≥0.999FS` 占比 / `0 − peak_dbfs` | 同上（已有） | 已有 |
| `thd_db`（THD+N） | `2f0..10f0` 谐波能量 / `f0` 能量（dB） | **需新增**（`audio-fixture-metrics.py`） | 需补件 |
| 频响 `fr_rel_db[]` | 扫频/逐段音 `band_dbfs(f)` 与 1 kHz 差值（dB） | **需新增** | 需补件 |
| 左右分离 `sep_db` | 播 L-only 时 `own_ch − other_ch`（dB）；R-only 同理 | **需新增**（需 **逐通道** 不混音） | 需补件 |
| 串音 `xtalk_db` | 耳机播放时内置麦 1 kHz 带 vs floor（或外放侧读数） | 现有 `band_dbfs` 组合 | 已有（组合） |
| 增益 `gain_db` | `tone − floor`（同 run 相对） | 现有差值 | 已有 |
| jack/dmesg | CARD jack control 值 + `dmesg` 新行计数/error 计数 | 设备侧 POSIX sh | 已有骨架（`dev-probe.sh`） |

> **已知缺口**：`audio-metrics.py` 的 `--channels >1` 是**混音下混成单声道**（`load()` 里 `.mean(axis=1)`），
> 无法算左右分离；THD/频响也没有。⇒ P0 增 `audio-fixture-metrics.py`（或给 `audio-metrics.py` 加 `--split`/`--thd`，
> 保持 `--selftest` 全套合成夹具+变异件，不破坏现有调用方）。

### 4.2 初版阈值（含区间与依据；**未标定项只作诊断**）

> 口径：**相对门**优先（同 run 的 floor 为参考）；绝对门（电平/绝对 dbfs）只在 `--calibrate` run 固定后才用于判。
> 所有数字都可 `APV_*` 风格的环境变量覆盖（沿用 `audio-path-verdict.sh:56-61` 风格）。

| # | 判据 | 初版门 | 可调区间 | 依据 |
|---|---|---|---|---|
| T1 | 数字/环回 1 kHz 纯度 | `band_frac ≥ 0.90` | [0.85, 0.97] | 12-26 `tone_mon` 实测 1.0；`audio-path-verdict` 用 0.9（数字）/0.5（声学） |
| T2 | 数字/环回 增益 | `tone − floor ≥ 20 dB` | [15, 30] | 数字 `DIG_DB=30`（实测 230 dB）；环回无实测 → 标定项 |
| T3 | 环回 1 kHz 带抬升 | `tone band_dbfs − floor band_dbfs ≥ 25 dB` | [20, 40] | 无电环回实测；空气耦合 vol0.55 为 +15.9 dB（rms 口径）→ 标定项 |
| T4 | 削顶 | `clip_frac == 0` 且 `headroom_db ≥ 1` | [0, 3] | 既有 `apv_pure_ok` 要求 `clip_frac==0` |
| T5 | 绝对电平落窗 | `rms_dbfs ∈ [−40, −3]` | [−45, −3] | 12-26 `tone_mon −9.7`、`tone_mic −28` → 先采基线后定，标定项 |
| T6 | 静音阴性对照（band 口径） | `muted.band_frac < 0.05` 且 `muted.band_dbfs ≤ tone − 10 dB` | [0.05, 0.10] / [10, 20] | `mute-ctrl-ok-rootcause` §5-D；12-26 实测 0.001–0.014，带差 −31.7/−37.6 dB |
| T7 | `mutesilent`（保持静音不放音） | `band_frac < 0.05` 且 `rms ≤ floor + 2 dB` | — | §5-C；区分静音态自身噪声 vs 环境 |
| T8 | 声学段（内置麦，空气耦合） | `tone − floor ≥ 3 dB` 且 `band_frac ≥ 0.5` 且 `Δband ≥ 0.4` | 沿用现门 | `audio-path-verdict.sh` `AC_DB/BAND_MIN/BAND_DELTA`；**默认 vol 0.18 下不可判**（+0.9 dB）→ 需 vol 0.55 |
| T9 | THD+N | **未标定**（先只记录）；初版参考 `thd_db ≤ −30 dB` | [−40, −20] | 无设备实测（此前从未测过）→ 首轮只采基线 |
| T10 | 频响 | **未标定**；初版参考：200 Hz–4 kHz `|Δ| ≤ 3 dB`、100 Hz–8 kHz `|Δ| ≤ 6 dB` | — | 同上；**必须减去 USB 声卡自环回频响** |
| T11 | 左右分离 | `sep_db ≥ 20 dB` | [15, 35] | 无实测；USB 声卡 crosstalk 未知 → 标定项 |
| T12 | 外放不串音 | 耳机播 tone1k 时 `mic 1 kHz band_dbfs ≤ floor + 3 dB`（或 `band_frac < 0.05`） | — | 12-26 空气耦合会到 +15.9 dB（那是外放播的）→ 反向用作串音探针；标定项 |
| T13 | jack 事件 | 插入/拔出时 CARD jack value 变化 ≥1 次，dmesg 新行命中 ≥1 | — | boot 期已有 `Headset Jack` input 行；数值枚举以 `cget` 现查 |
| T14 | dmesg 洁净 | audio 上下文 `error|fail|fault|underrun` 新增 = 0 | — | `dev-probe.sh` 已有口径（既有 boot 一条 `CMD timeout` 白名单） |

### 4.3 为什么这样定（不拍脑袋硬阈值的规则）

1. **先有 floor 再有门**：每个 run 都现采一次 floor（不注入/静音注入），门是相对它的差；不用跨 run/跨天常量。
2. **只用本仓已落盘读数做种子**：12-26 三次运行（`apv-new` / `apv-new-vol55` / `apv-restored-vol55b`）给了
   `tone/floor/muted` 的 `rms_dbfs`、`band_frac`、`band_dbfs`、`clip_frac`（见 §2 表）——涉及这些数值的门有据可依；
   **没有实测的指标（THD/频响/分离/电环回增益）一律标「未标定」，首轮只记录不判**。
3. **每条判据至少一个阴性对照**（静音/不注入/拔出头/错通道/错路径），且阴性对照能在夹具自检里被变异件打红。
4. **门可覆盖**（env 变量），标定后写进 `calibration.txt` 并可追溯到那次 run。

### 4.4 标定方法（`--calibrate`）

1. **夹具自标定（无设备）**：USB 声卡 `line-out → line-in` 自环回 10 s（tone1k / sweep / silence），记
   `fixture_floor / fixture_thd_db / fixture_fr_rel_db[] / fixture_sep_db` —— 这些是**夹具自身**底噪/失真/频响/串音；
   之后设备读数**要减去/扣除**它们（或取 `max(设备门, 夹具值 + 3 dB)`）。
2. **设备基线（无 HIL，1 个设备窗口）**：`floor` / `tone_mon` / `tone_mic` / `muted` / `mutesilent` 各录 3 次，
   落 `calibration/` 原始 raw + metrics；同时读 mixer 全量 + tplg sha + 控件数 + PID。
3. **固定门**：用上面 1–2 的实测，按 §4.2 区间收紧/放宽（例：若实测电环回 `tone − floor` 稳定在 45 dB，则 T2/T3 收紧到 30/35 dB），
   写进 `calibration.txt` 并在每次 run 的 `summary.txt` 记 `calibration_id`。
4. **复测**：每次 run 重新采 floor/tone-mon 验证门仍成立（如 floor 超 `GUARD_DBFS=-55` 或环境噪声抬升 ⇒ **SKIP/不可判**，
   不写 PASS，沿用 `audio-path-verdict.sh` 的安全门思想）。
5. **禁止**：把某一次 run 的读数当固定门；把旧报告/旧产物读数直接搬来当本次读数。

## 5. 任务拆分 P0 / P1 / P2

### P0（host-only，0 设备窗口；可立即做）

| # | 任务 | 落点 |
|---|---|---|
| P0-1 | `audio-fixture-metrics.py`（新件）：`--split`（逐通道不混音）、`--thd`、`--sweep`（频响）、`--selftest`（合成夹具 + 变异）；或扩展 `audio-metrics.py` 且保持旧行为 | `kernel/audio/scripts/` |
| P0-2 | 夹具 runner 骨架：`--selftest / --list / --go --case <id> / --calibrate / --restore`；`SUMMARY.txt` + 证据目录 + 退出码（0 PASS/1 FAIL/2 用法/3 SKIP/4 BLOCKED）；设备访问只经 `device-ctl` | `kernel/audio/scripts/fixture/audio-fixture.sh` |
| P0-3 | 信号件确定性生成器（1 kHz / sweep / silence / L-only / R-only / noise；沿用 `audio-path-verdict.sh:293-300` 的生成法） | `kernel/audio/scripts/fixture/gen-tones.py` |
| P0-4 | 用例定义（case id / 注入 / 采集 / 指标名 / 阈值名 / 层级 Lx / 是否需 HIL） | `kernel/audio/scripts/fixture/cases/*.sh`（或 `.tsv`） |
| P0-5 | 设备侧 POSIX sh 片段（probe / play / record / mixer-snapshot / restore），整文件 put /tmp 再 sh | `kernel/audio/scripts/fixture/dev/*.sh` |
| P0-6 | 阈值表 + 标定协议 + `calibration.txt` 模板（本稿 §4 的机器可读版） | `kernel/audio/scripts/fixture/thresholds.env` |
| P0-7 | 夹具自检（含「阴性对照必须被打红」「恢复读回缺一必红」） | runner `--selftest` 里 |

### P1（1 个设备窗口，无 HIL 硬件）

| # | 任务 | 依赖 |
|---|---|---|
| P1-1 | C2 userspace loopback 先验（`module-null-sink`/`pw-loopback`，数字 source id 现取） | 设备窗口 |
| P1-2 | `snd-aloop` 可用性探测（`modinfo`/`modprobe`，记 card 编号变化/是否需卸载）；不改变默认流程 | 设备窗口 |
| P1-3 | C3/C4：playback 裸 ALSA/PipeWire、mute 只读前后（§5-A/B）、`mutesilent`；`audio-path-verdict.sh` mute 口径改 `band_frac` 门（§6.1，单列小修） | 设备窗口 |
| P1-4 | C6 TX3 直测：`audio-alsa-init.sh capture` → `arecord -D hw:0,2`（不注入/静音注入/内置麦声学耦合） | 设备窗口 |
| P1-5 | C5 只读：HPH 控件存在性/枚举域、`Headphone Jack`/`Mic Jack` 读数、`RX_CODEC_DMA_RX_0` 路由控件在 stock vs new tplg 的有无（§0 事实 1） | 设备窗口 |
| P1-6 | C7 人工插拔一次：jack/dmesg 采集（之后自动复测，不反复人工） | 设备窗口 + 人一次 |

### P2（HIL 硬件；设备窗口）

| # | 任务 | 依赖 |
|---|---|---|
| P2-1 | C5 电声环回：USB 声卡 line-in + 3.5 mm 环回线，播 tone1k/sweep/L/R/silence → 宿主 `arecord` → 指标 | §6 硬件 |
| P2-2 | C6 假麦头注入：隔直 + 阻抗 + 3.5 mm TRRS MIC 环（AMIC2）+ `ADC2 MUX=CH2_AMIC2` / `TX SMIC MUX0=SWR_MIC5` 通路（未上机，先探测） | §6 硬件 |
| P2-3 | C7 继电器/舵机插拔夹具（≥3 轮）+ 自动复测 | §6 硬件 |
| P2-4 | 标定 run（`--calibrate`）+ 门收紧（§4.4） | ~1 设备窗口 |
| P2-5 | 长稳/重复：≥N 轮重复播/录、跨重启（boot initramfs tplg 持久生效**不在本批次**，需写 boot 槽、另批） | 设备窗口 |

## 6. 需 HIL 硬件清单（按性价比/必要性）

| # | 件 | 用途 | 必要性 |
|---|---|---|---|
| 1 | **USB 声卡**（带 line-in / mic-in，48 kHz，主流 C-Media 芯片即可） | 宿主侧采集环回信号（C5 电声）；自环回夹具自标定 | 必须（电声测量核心） |
| 2 | **3.5 mm TRRS 环回线**（双头 3.5 mm；线序 CTIA/OMTP 需确认——设备侧 TRRS 标准未证实，先实测确认） | 设备 3.5 mm 口 → USB 声卡 line-in | 必须 |
| 3 | **假负载**：3.5 mm 插头 + 2×32 Ω（或耳机单元）+ 可选 1 kΩ 串阻 | 无环回时确认有输出 / 保护功放 / 示波器探针 | 建议 |
| 4 | **假麦头/注入头**：3.5 mm TRRS 插头 + 隔直电容 1–10 µF + 串联 1–2.2 kΩ（模拟 electret） | 外部信号源 → 设备 MIC 环（AMIC2，C6） | 建议（P2） |
| 5 | **小扬声器/耳机单元** + 支架 | 内置麦 AMIC1 声学耦合注入（不动 3.5 mm；P1 即可用） | 建议 |
| 6 | **USB 继电器模块**（或舵机/直线机构）+ 3.5 mm 测试插头 | 自动插拔 jack 事件（C7，P2） | 可选（P1 可人工一次替代） |
| 7 | 转接线（3.5 mm ↔ 双 RCA / TRRS↔TRS） | 接声卡 line-in（多数为 RCA/3.5 TRS） | 建议 |

> 成本档：1+2+3+5 ≈ 最低可用（能做 C5 电声 + C6 声学耦合）；4 提高 TX3 电注入精度；
> 6 只影响 C7 的自动化程度（无 6 时用「人工一次 + 自动复测」）。
> 所有 HIL 件在报告里标 **HIL/未上机**，不写成"已验"直到真跑出读数。

## 7. 脚本落点、验收命令、证据目录

### 7.1 落点（新件都在 `kernel/audio/scripts/fixture/` 下，与主题分仓一致；不改既有脚本）

- host runner：`kernel/audio/scripts/fixture/audio-fixture.sh`（bash，调用 `device/scripts/device-ctl`）
- 设备侧 POSIX sh：`kernel/audio/scripts/fixture/dev/{dev-probe.sh,dev-play-record.sh,dev-mixer-snapshot.sh,dev-restore.sh}`
  （照 `EV/dev-*.sh` 口径：整文件 `device-ctl put` 到 `/tmp`，再 `sh`）
- 指标件：`kernel/audio/scripts/audio-fixture-metrics.py`（新；复用/兼容 `audio-metrics.py`）
- 信号件：`kernel/audio/scripts/fixture/gen-tones.py`
- 用例/门：`kernel/audio/scripts/fixture/cases/`、`thresholds.env`
- 报告/证据：`kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>/`、报告 `kernel/audio/reports/audio-headset-fixture-<DATE>.md`
- 平台级统一 runner 后续可包（`device/reports/fixture-test-platform-plan-20261226.md` §3.1/§3.3），本批先主题内自足。

### 7.2 验收命令

```sh
# ---- P0：host-only（0 设备窗口）----
python3 kernel/audio/scripts/audio-metrics.py --selftest                 # 现有 12 条必须仍 PASS
python3 kernel/audio/scripts/audio-fixture-metrics.py --selftest         # 新件：split/thd/sweep + 变异件
kernel/audio/scripts/audio-fixture.sh --selftest                         # runner 自检（含恢复读回/阴性对照变异）
kernel/audio/scripts/audio-fixture.sh --list                             # 用例表 + Lx + 是否需 HIL

# ---- P1：设备窗口（先查锁与现态）----
device/scripts/device-lock.sh --status
device/scripts/device-ctl who                                            # 期望：在线/Linux/b 槽
kernel/audio/scripts/audio-fixture.sh --go --case userspace-loopback \
        --evidence kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>
kernel/audio/scripts/audio-fixture.sh --go --case tx3-capture --calibrate
# 设备侧脚本仍走 device-ctl；长命令记得 S_TIMEOUT=300
S_TIMEOUT=300 device/scripts/device-ctl ssh 'sh /tmp/<dev-script>.sh'

# ---- 收尾读回 ----
kernel/audio/scripts/audio-fixture.sh --restore --evidence kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>
```

### 7.3 证据目录约定

```
kernel/audio/reports/artifacts/audio-headset-fixture-<UTC>/
  summary.txt                 # 逐 case PASS/FAIL/SKIP/BLOCKED + Lx + calibration_id + 结论一句话
  calibration.txt             # 本次门来源（含 §4.2 表对应值 + 依据 run id）
  cases/<case-id>/
    logs/{pre,run,restore,dmesg}.txt
    raw/*.raw                 # 裸 PCM（可被 audio-metrics.py 复算）
    metrics/*.metrics         # KEY=VALUE（audio-metrics/audio-fixture-metrics 输出）
    signals/*.wav             # 本次注入的确定性信号件（带 sha256）
  mixer-before.txt / mixer-after.txt
  dmesg-window.txt
  restore.txt                 # tplg sha/尺寸、PCM 列表、控件数、numid 值、PID、服务、sink 音量/静音
  SHA256SUMS.txt
```

- `summary.txt` 必须含：`layer=L0|L1|L3|L4`、`calibration_id=<file>`、每 case 的阳性判据读数 + 阴性对照读数 +
  恢复读回，以及一句结论（只允许「PASS / FAIL / SKIP / BLOCKED / 未上机(HIL 缺件)」）。
- 不从旧报告/旧产物搬读数；每次跑重新采、重新落盘。

## 8. 需设备窗口 / 需 HIL 标注（汇总）

| 项 | 需设备窗口 | 需 HIL 硬件 | 人工 |
|---|---|---|---|
| P0（指标扩展 / runner / 信号件 / 用例定义 / 门表） | 否 | 否 | 否 |
| C2 userspace loopback（P1） | 是（1 窗） | 否 | 否 |
| C3 设备 playback/capture + mute 只读（P1） | 是（同窗） | 否 | 否 |
| C4 mute 只读前后（P1） | 是（同窗） | 否 | 否 |
| C6 TX3 直测（P1 声学耦合 / P2 电注入） | 是 | P2 需 #4/#5 | 否 |
| C5 HPH 只读探测（P1） | 是 | 否 | 否 |
| C5 HPH 电声环回（P2） | 是 | **需 #1/#2/#3** | 否 |
| C6 假麦头电注入（P2） | 是 | **需 #4/#1** | 否 |
| C7 jack 人工一次（P1） / 继电器（P2） | 是 | P2 需 #6 | P1 需**人一次**插拔 |
| 标定 run（P2） | 是（1 窗） | 需 #1 | 否 |
| L4 听感抽检 | 是 | 否 | **人工（不写机判 PASS）** |
| boot initramfs tplg 持久生效 | 是（写 boot 槽，**不在本批**） | — | — |

## 9. 未解 / 未证实 / 边界 / 风险

1. **HPH 路由在 stock tplg 上是否存在（未证实）**：stock 控制表无 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`
   （`EV/baseline-extra.txt`），新件才有（`EV/new-controls-and-dmesg.txt:68`）。⇒ C5 电声环回可能要**先部署新 tplg
   （779a4465）+ `snd-sc8280xp` unbind/bind**（12-26 已证路径，需先停 uid-1001 PipeWire）；**是否因此需要改 UCM 加 Headphone
   device / 用 bare-ALSA 手工开 HPH，属产品/路由决策，本稿不擅自定，需先上机只读探测后再裁决**。
2. **`snd-aloop` 在当前 7.4.0-rc6 内核是否可用（未证实）**：仅 7.2.0 配置快照有 `CONFIG_SND_ALOOP=m`；加载可能改变
   card 编号 ⇒ 证据要记 card id 名，不是 `-c 0` 硬编码。
3. **TX3/耳麦麦电注入通路（未证实）**：需 `ADC2 MUX=CH2_AMIC2` + `TX SMIC MUX0=SWR_MIC5`（厂商映射），枚举名/可写性未
   上机；当前 UCM 走 AMIC1 ⇒ 这是「耳麦麦」而非「内置麦」的子项，`MIC-ARRAY` 报告里 AMIC2 未插时 peak=110（近 floor）。
4. **3.5 mm TRRS 线序（CTIA vs OMTP）未证实**：影响环回线/假麦头接线；先实测确认再焊。
5. **THD/频响/左右分离/电环回增益 全部未标定**：本稿只给区间与标定法，首轮只采基线、不判 PASS。
6. **`audio-metrics.py` 现状不能算左右分离（下混）和 THD/频响**：需 P0 补件；补件必须带 `--selftest` 变异件（否则门恒真）。
7. **`audio-path-verdict.sh` 的 `mute_ctrl_ok` 口径缺陷**（宽带 RMS vs 一次 floor）已有离线定位
   （`mute-ctrl-ok-rootcause-20261226.md` §6.1），本稿把新门写成 band 口径；**既有脚本的修改单列小修，不在本稿**（且
   该脚本无执行位，需 `bash` 调）。
8. **设备默认 sink 音量 0.18 下声学段不可判（+0.9 dB）**：C3/C8 需要临时 `wpctl set-volume 0.55` 并**跑完还原**（12-26
   实测流程）；不做「改用户音量不还原」。
9. **`device-ctl ssh` 默认 `S_TIMEOUT=10s` 会截断长命令**：长采集/循环用 `S_TIMEOUT=300`（12-26 已踩，属宿主超时不是设备卡死）。
10. **物理插拔/真 codec 模拟通路**：单靠本夹具（含 HIL 电声）只能证明**电信号通路**；真实「空气里听见」只由 `audio-path-verdict.sh`
    的空气耦合（声学段）与 L4 听感回答；**L4 不写机判 PASS**。
11. **不改 boot initramfs**：新 tplg 的**开机持久生效**需改 boot 镜像（写 boot 槽，禁止在本批）；设备重启后回 stock `c6fffdbc`。

## 10. 关联件（指针）

- 夹具平台总纲：`device/reports/fixture-test-platform-plan-20261226.md`（§2 行 7、§3.1 音频适配器、§4 P1-5/P2-9）
- 人工批次：`device/reports/human-device-batches-20261226.md` §7（`kernel-audio-headset`）；§8 一行（mute 口径修复）
- 12-26 上机报告：`kernel/audio/reports/audioreach-topology-99-device-20261226.md`；
  整改：`kernel/audio/reports/audioreach-topology-99-rework-20261226.md`；
  mute 根因：`kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md`
- 证据/脚本模板：`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/{dev-probe.sh,dev-bare-alsa.sh,dev-card-reload.sh,dev-restore.sh}`
  与 `apv-new-vol55/20261226-111154/dev-rec.sh`
- 现有指标件：`kernel/audio/scripts/audio-metrics.py`（`--selftest`）、`kernel/audio/scripts/audio-path-verdict.sh`
- bare-ALSA 路由：`kernel/audio/scripts/audio-alsa-init.sh`（playback/capture 段）
- UCM / tplg 源：`kernel/audio/scripts/audio-ucm/HiFi.conf`、`kernel/audio/scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4`
  （`RX_CODEC_DMA_RX_0` 段在 m4:45-57、conf:1012-1258；TX3 在 m4:78-88、conf:1650-1760）
- 麦克风映射：`kernel/audio/archive/topics/MIC-ARRAY-2026-10-04.md` §2/§3（AMIC1/AMIC2/AMIC4 + headset-mic 映射）
- 设备控制：`device/scripts/device-ctl`（put/get/ssh/wait-ssh）、`device/scripts/device-lock.sh`

## 11. 本次任务零越界声明

- 新增：仅本文件 `kernel/audio/drafts/fixture-draft-20261226.md`。
- **未碰设备**（无 ssh/adb/fastboot/device-ctl/EDL）；未改任何既有脚本/UCM/tplg/报告；未 git add/commit/push；未外发。
- 所有数字均从仓内已落盘工件/源码读出（指针见 §10）；未上机项一律标「未上机/未证实/未标定」。
