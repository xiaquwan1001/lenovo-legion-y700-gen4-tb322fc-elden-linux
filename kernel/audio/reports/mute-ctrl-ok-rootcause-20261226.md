# `mute_ctrl_ok=0` 根因调查（纯离线，2026-12-26）

> 背景：`kernel/audio/reports/audioreach-topology-99-device-20261226.md` §0/§3 记录「新/旧 tplg 的
> `mute_ctrl_ok` 阴性对照均失败（既有环境行为）」，「未解：PipeWire/UCM mute 未落到 AW88461 增益控件
> or 脚本口径；削弱自动化 PASS 判定」。
> 本轮 = **纯离线**（不连设备、不写设备、不外发/push/评论、不改任何现有文件）；
> 唯一新建文件 = 本报告。所有数字均从仓内已落盘工件重算（`device/out/` 与 `kernel/audio/reports/artifacts/`）。
> 状态词：**已证实（离线重算） / 未证实 / 未解 / 需上机**。

## 0. 数字结论（先数字）

| # | 结论 | 读数 | 状态 | 证据 |
|---|---|---|---|---|
| 1 | `mute_ctrl_ok` 判的是**宽带 RMS 回到地板**（`muted_mic − floor_mic ≤ 2 dB`），**不看 1 kHz 频带** | `audio-path-verdict.sh:419-420`：`MUT_OK=1` 当且仅当 `! apv_gain_ok "$M_MIC" "$F_MIC" "$MUT_DB"`；`M_MIC` 取 `muted-mic.metrics` 的 `rms_dbfs`（`field` 第 405 行）；`MUT_DB=2`（第 60 行） | 已证实（源码） | `kernel/audio/scripts/audio-path-verdict.sh` |
| 2 | **静音实际生效**：三次 12-26 运行的 `muted` 录音里 **1 kHz 纯音消失** | `muted-mic.band_frac` = **0.001 / 0.013 / 0.014**（tone 时 **0.98 / 0.999 / 0.617**）；1 kHz 带 `band_dbfs` 比 tone 低 **−31.7 / −37.6 / −6.3 dB** | 已证实（离线重算 raw → FFT） | `apv-new-vol55/…/muted-mic.metrics`、`apv-restored-vol55b/…/muted-mic.metrics`、`apv-new/…/muted-mic.metrics` |
| 3 | `mute_ctrl_ok=0` 的直接原因是 **muted 录音窗抓到了与纯音无关的环境/瞬态噪声**（宽带），把 `rms_dbfs` 抬高 10.0–14.7 dB，超过 2 dB 门 | `muted_gain_db` = **+10.1 / +14.7 / +10.0**；`muted-mic` 的三次频谱形状互不相同：vol55 那次 **16–24 kHz 占 0.709**（20 ms 起就响，早于 tone 起播 0.3 s）；restored 那次 20–200 Hz 占 0.216（77 Hz 峰值）；apv-new 那次 2–8 kHz 占 0.25 | 已证实（离线重算） | 见 §2 表 |
| 4 | 环境噪声在 12-26 运行中本身高度不稳定（同 run 内 floor 从 −53.9 到 −43.9；100 ms 窗内 bursts −40…−33 dBFS） | `apv-new-vol55/…/floor-mic.metrics` `rms_dbfs=-43.9`（`band_frac=0.017`）vs `apv-new/…/floor-mic.metrics` `-53.9` | 已证实 | 同上 |
| 5 | **AW88461 没有 mute switch 控件**，只有 0–1023 的音量 `Left/Right Playback Volume`（0 = 底部 = mute）；tplg 侧只有 `stream0.vol_ctrl0 MultiMedia1 Playback Volume`（PGA，TLV min 0 / mute 0）与 DAPM 路由布尔 `SECONDARY_MI2S_RX Audio Mixer MultiMedia1` | 130/129 控件全表里**没有任何播放路径的 `* Playback Switch`**（只有 HPH/ADC/DMIC/DAPM 的那些）；`SOC_SINGLE_EXT("Playback Volume", SND_SOC_NOPM, 0, 1023, …)`，`Playback Switch` 明确「留给后续 ABI 小系列」 | 已证实（源码/工件） | `new-controls-and-dmesg.txt`、`baseline-extra.txt`、`kernel/aw88461/audio/drafts/aw88461-v3-20261221/series/0000-cover-letter.patch:26`、`0006-*.patch:117-119` |
| 6 | **UCM 不映射音量/静音**：`HiFi.conf` 的 Speaker 设备只写 `PlaybackPCM`/通道/优先级，verb 里 `cset Left/Right Playback Volume 1023`（功放满档）就完；没有 `PlaybackVolume`/`PlaybackSwitch`/`PlaybackMute` | 全仓 `git grep PlaybackVolume\|PlaybackSwitch\|PlaybackMute` = **0 命中**；`HiFi.conf` 全文见 §3 | 已证实（源码） | `kernel/audio/scripts/audio-ucm/HiFi.conf` |
| 7 | 因此 `wpctl set-mute @DEFAULT_SINK@ 1` **不应有**对应 ALSA mixer 控件；它是 **PipeWire 节点级软件静音**（在 `.monitor` 取样点之后、写 ALSA 之前）——这正好解释「monitor 仍 −9.7 dBFS、麦克风里 1 kHz 消失」 | 三次运行 `muted-mon` 全部 `rms_dbfs=-9.7/-9.7/-9.7`、`band_frac=1.0`；`muted-mic` 1 kHz 带消失 | 已证实（工件自洽 + 源码推算）；「mixer 值前后逐字节不变」**需上机只读确认**（见 §5-B） | `*-mon.metrics`、§5-B |
| 8 | 12-06 历史运行时曾出现「muted 里纯音仍在」的真失败（`muted-mic.band_frac=0.981`、`band_dbfs=-38.4` vs tone −24.7；同 run 音量 0.45→0.33 被改），与本轮 12-26 三次「纯音消失」矛盾 | `device/out/audio-path-verdict/20261206-121525/muted-mic.metrics` | 未解（旧运行、当时状态未记；不影响 12-26 结论） | 同左 |
| 9 | 12-01/12-19 的 `mute_ctrl_ok=1` 是**宽带口径碰巧过**：12-19 muted 是 −36.7 而 floor 是 −28.9（floor 抓到了大声环境声，band 0.141）；12-01 各次 muted ≈ floor（−55.2…−56.7） | `device/out/audio-path-verdict/20261219-220615/*.metrics`、`20261201-*/muted-mic.metrics` | 已证实 | 同左 |

**一句话**：不是「静音没生效」，是 `audio-path-verdict.sh` 的阴性对照量错了东西（宽带 RMS vs 一次 floor）——
`muted` 录音窗抓到环境噪声就必红；改判 **1 kHz 频带是否消失**（`band_frac` / `band_dbfs`）即可。

## 1. `mute_ctrl_ok` 的判定命令与预期控件（源码原文）

判据入口 = `kernel/audio/scripts/audio-path-verdict.sh`（无执行位，需 `bash` 跑）：

| 环节 | 位置 | 内容 |
|---|---|---|
| 静音命令 | `:381` | `dsh "$AS_USER wpctl set-mute @DEFAULT_SINK@ 1"` → `sleep 0.3` → `rec muted /tmp/elden-apv-tone.wav` |
| 设备侧采集 | `:315-338`（`dev-rec.sh`） | 成对 `pw-record --target <数字 id>`（mic + monitor，`pactl list short sources` 现取 id）；`sleep 0.3` 后 `pw-play --volume 1.0 tone1k.wav`（48k/立体声/16 bit/半幅/2 s） |
| 读指标 | `:398-405` | `F_MIC/F_MON/T_MIC/T_MON/T_MIC_BF/T_MON_BF/T_MIC_CF/F_MIC_BF/M_MIC` 全部取 `*.metrics` 的 **`rms_dbfs`**（唯一用 `band_frac`/`clip_frac` 的是 acoustic 段 `:414-417`） |
| 阴性判据 | `:418-420` | `MUT_OK=0; if ! apv_gain_ok "$M_MIC" "$F_MIC" "$MUT_DB"; then MUT_OK=1; fi`（`MUT_DB=2`，`:60`）→ **`muted_mic − floor_mic ≤ 2 dB` 才算过** |
| 收尾 | `:424-432` | `wpctl get-volume` 还原静音位、`cleanup_ok` |

脚本头注（`:19`、`:23-24`）已写明它当年（2026-12-01）的假设与实测事实：**sink 静音不会让 `.monitor` 变哑**
（monitor 是静音级之前的取样点），所以「阴性对照只能放在声学侧」——但**声学侧的口径选成了「整体 RMS 回到地板」**。
`audio-metrics.py` 对 `muted-mic.raw` 其实已经算了 `band_frac`/`band_dbfs`（`muted-mic.metrics` 里就在），**只是脚本没读**。

预期控件（见 §3）：`wpctl set-mute` 预期在 ALSA mixer 上**没有任何对应控件**（无 mute switch、UCM 也没映射）。

## 2. 三次 12-26 运行的离线重算（1 kHz 频带口径）

数据源 = `EV/apv-new/20261226-111101/`、`EV/apv-new-vol55/20261226-111154/`、`EV/apv-restored-vol55b/20261226-111807/`
（`EV = kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`）。
下表 `band_*` 直接来自 `audio-metrics.py` 的 `*.metrics`（1 kHz±50 Hz，Hann 窗）；「带差」= `muted band_dbfs − tone band_dbfs`。

| run（tplg / sink vol） | 段 | `rms_dbfs` | `band_frac` | `band_dbfs` | `peak` | 备注 |
|---|---|---|---|---|---|---|
| `apv-new`（新 tplg / 0.18） | floor | −53.9 | 0.004 | −78.6 | 439 | |
| | tone | −53.0 | **0.617** | −56.0 | 652 | acoustic 段本就不过（+0.9 dB） |
| | muted | −43.8 | **0.014** | −62.3 | 5175 | 带差 **−6.3 dB**；rms 比 floor 高 **+10.1 dB** |
| | muted-mon | −9.7 | 1.0 | −9.7 | 16383 | monitor 仍是纯音（静音在取样点后） |
| `apv-new-vol55`（新 tplg / 0.55） | floor | −43.9 | 0.017 | −61.3 | 6930 | **floor 自己就抓到环境噪声**（100 ms 窗 −40.8/−33.0） |
| | tone | −28.0 | **0.98** | −28.2 | 5652 | acoustic PASS |
| | muted | −29.2 | **0.001** | −59.9 | 16384 | 带差 **−31.7 dB**；rms +14.7 dB；**16–24 kHz 占 0.709** |
| | muted-mon | −9.7 | 1.0 | −9.7 | 16383 | |
| `apv-restored-vol55b`（stock tplg / 0.55） | floor | −53.8 | 0.001 | −87.4 | 2139 | |
| | tone | −26.1 | **0.999** | −26.1 | 3254 | acoustic PASS |
| | muted | −43.8 | **0.013** | −63.7 | 5334 | 带差 **−37.6 dB**；rms +10.0 dB；20–200 Hz 占 0.216（77 Hz 峰） |
| | muted-mon | −9.7 | 1.0 | −9.8 | 16383 | |

判读：

- **纯音确实被静音掉了**：`muted-mic.band_frac` 三次都是 0.001–0.014（= 非 1 kHz 内容），tone 时是 0.62–0.999；
  1 kHz 带能量比 tone 低 6.3–37.6 dB（vol 0.55 两次 ≥ 31 dB）。
- **rms 为什么不过**：`muted` 的宽带能量来自环境/瞬态（three profiles 互不相同）；
  `apv-new-vol55` 那次 100 ms 包络 **从第 0 窗（−22.2 dBFS）就是响的**，而 `muted-mon` 前 3 窗还是 −240（**纯音尚未起播**）
  ⇒ 噪声不是纯音也不是「播放触发的」，且 16–24 kHz 占 0.709（HF 嘶声/电气噪声类）。`restored` 那次首 3 窗 ＝ −42/−39/−40，
  同样是 **0.3 s 起播前**就有的低频敲击（77 Hz 峰）⇒ 环境/手持噪声。
- 结论：`mute_ctrl_ok` 门把「环境噪声」判成「没静音」——**脚本口径缺陷**，不是 mute 失效。

## 3. AW88461 控件 / ALSA mixer / PipeWire UCM 路径

### 3.1 mixer 控件清单（设备实采，两版 tplg 一致）

`EV/baseline-extra.txt`（130 控件）/ `EV/new-controls-and-dmesg.txt`（129 控件，删 MM2 后少 `SECONDARY_MI2S_RX Audio Mixer MultiMedia2` + `stream1.vol_ctrl1 …`）。与播放链路相关的只有：

| numid | 名称 | 是什么 | 谁在写 |
|---|---|---|---|
| 1 / 2 | `Left Playback Volume` / `Right Playback Volume` | **AW88461 codec 增益**（`SOC_SINGLE_EXT("Playback Volume", NOPM, 0, 1023, …)`，反向：0 = 底部 = mute，1023 = 最大），两颗片各一 | UCM verb `cset 1023`；`audio-alsa-init.sh` 裸 ALSA 时写 400 |
| 58 | `stream0.vol_ctrl0 MultiMedia1 Playback Volume` | tplg 里 `stream0.vol_ctrl0` 的 **PGA** mixer（`kernel/audio/scripts/audio-tplg/out/Lenovo-Y700-Gen4.conf:307-330`，TLV `min 0 step 100 mute 0`） | UCM **未映射**（默认值未记录） |
| 60（新）/ 62（stock） | `SECONDARY_MI2S_RX Audio Mixer MultiMedia1` | DAPM **路由布尔**（FE→BE 连接） | UCM verb/Device `cset on` |
| — | **没有任何播放路径的 `* Playback Switch`** | AW88461 驱动**不暴露** mute switch：`0000-cover-letter.patch:26`「Not in this series: … a "Playback Switch" control」 | — |

### 3.2 UCM 配置（`kernel/audio/scripts/audio-ucm/HiFi.conf`，设备上由 `start-desktop.sh:72-73` 幂等安装）

- `SectionVerb.EnableSequence`：开路由 `SECONDARY_MI2S_RX Audio Mixer MultiMedia1 on`，`Left/Right Playback Volume 1023`，再开采集链。
- `SectionDevice."Speaker"`：只写 `PlaybackChannels 2`、`PlaybackPriority 100`、`PlaybackPCM "hw:${CardId},0"`；**没有 `PlaybackVolume` / `PlaybackSwitch` / `PlaybackMute`**。
- `SectionDevice."Mic"`：`CapturePCM "hw:${CardId},2"`，无音量映射。
- 全仓搜 `PlaybackVolume|PlaybackSwitch|PlaybackMute` = **0 命中** ⇒ UCM 不向 WirePlumber 暴露任何硬件音量/静音。
- 旁证：设备 `wpctl status` 里 Sink 名 `内置音频 Speaker playback`（`EV/new-state.txt`）= `Comment "Speaker playback"` / 设备名，说明设备跑的 UCM 就是这份 `HiFi.conf`。

### 3.3 结论：`wpctl set-mute @DEFAULT_SINK@ 1` 落点

- 因为 UCM 没映射 hardware volume/switch，WirePlumber 给该 sink 节点配的是**软件音量 + 软件静音**：
  - `wpctl get-volume` 读到的 `Volume: 0.18` / `0.55` 是 PipeWire 节点音量（功放仍固定在 1023 = 满档），
  - `wpctl set-mute 1` 只在 PipeWire 图上把样本乘 0 → **ALSA mixer 应无任何变化**、`.monitor` 仍满幅（实测 `muted-mon=-9.7 dBFS`），但写进 ALSA PCM 的是静音 ⇒ 功放无信号输出 ⇒ 空气里听不到。
- 与实测完全一致：`muted-mon` 三次全 −9.7 / band 1.0；`muted-mic` 里 1 kHz 带消失（band_frac ≤0.014）。
- **所以「mute 是否由 mixer 控件承载」这条假设不成立**：它不落到 `Left/Right Playback Volume`（也不存在别处 switch），
  这是设计如此（软件静音），不是缺陷。「无 mixer 控件可看」≠「静音没生效」。

## 4. 定位：脚本口径缺陷，不是静音未生效

| 候选解释 | 判定 | 依据 |
|---|---|---|
| PipeWire/UCM mute 未落到 AW88461 增益控件 / `Left/Right Playback Volume` | **不成立**：UCM 不映射音量/静音；软件静音即预期路径 | §3 |
| mute 被旁路 / 未生效 | **与 12-26 三次运行不符**：`muted-mic` 的 1 kHz 带比 tone 低 31.7 / 37.6 dB（vol0.55）、band_frac 0.98→0.001 | §2 |
| 脚本口径缺陷：阴性对照用宽带 RMS vs 一次性 floor | **成立**（直接原因） | §1/§2：muted 抓到环境/瞬态噪声；1 kHz 带其实已消失 |
| 环境/仪器：设备默认 vol 0.18 下 tone 只比 floor 高 0.9 dB，本身不足判 | 成立（次要）：vol 0.55 才 +15.9 dB | 主报告 §0；`apv-new` 表 |
| 历史异常：12-06 一次 `muted-mic.band_frac=0.981`（纯音仍在） | **未解**（旧运行、当时状态未记，可能与当时音量/pipewire 状态有关） | §0 表 #8 |

## 5. 最小上机只读/低风险验证序列（下一轮用；本轮未跑）

前置：设备在线 Linux b 槽、PipeWire/wireplumber active、默认 sink = Speaker playback；全程只读 + 临时静音/音量（跑完复原）。
`AS` = uid-1001 会话前缀（同 `audio-path-verdict.sh:53` 的 `AS_USER`）。

### A. 状态快照（只读）

```sh
AS='setpriv --reuid=1001 --regid=1001 --init-groups env HOME=/run/user/1001 XDG_RUNTIME_DIR=/run/user/1001 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus'
$AS wpctl get-volume @DEFAULT_SINK@        # 预期: Volume: 0.18  (无 [MUTED])
$AS pactl get-sink-mute @DEFAULT_SINK@     # 预期: Mute: no
amixer -c 0 controls | grep -iE "playback|stream"   # 预期: 无任何播放 *Playback Switch（无 mute switch）
amixer -c 0 cget numid=1                   # Left Playback Volume  -> values=1023（UCM verb 写的满档）
amixer -c 0 cget numid=2                   # Right Playback Volume -> values=1023
amixer -c 0 cget numid=58                  # stream0.vol_ctrl0 MultiMedia1 Playback Volume -> 记下当前值（供对照）
```

### B. 证明 mute 落在 PipeWire 而非 mixer（前后对比，只读）

```sh
$AS wpctl set-mute @DEFAULT_SINK@ 1
$AS wpctl get-volume @DEFAULT_SINK@        # 预期: Volume: 0.18 [MUTED]
$AS pactl get-sink-mute @DEFAULT_SINK@     # 预期: Mute: yes
amixer -c 0 cget numid=1                   # 预期: 与 A 同值（不变）
amixer -c 0 cget numid=2                   # 预期: 与 A 同值（不变）
amixer -c 0 cget numid=58                  # 预期: 与 A 同值（不变）
$AS wpctl set-mute @DEFAULT_SINK@ 0
```

判据：`wpctl/pactl` 看得到 MUTED、**三个 numid 全不变** ⇒ 确认软件静音，无硬件 mute 路径（若 numid=1/2 变成 0，
才说明有硬件映射，与本文 §3 的推算相反，需重定位）。可选：`$AS pw-dump | grep -n '"mute"'` 或 `pw-cli info <sink-id>` 复核节点静音位。

### C. 声学复核（把阴性对照改成 1 kHz 频带口径；不改脚本、手工跑）

1. `wpctl set-volume @DEFAULT_SINK@ 0.55`（tone 才够响；跑完 `wpctl set-volume @DEFAULT_SINK@ 0.18` 复原）。
2. 复用 `EV/apv-new-vol55/20261226-111154/dev-rec.sh` 的四段（`--ms 2000`），**多录一段 `mutesilent`**：
   `floor`（不放音）→ `tone`（放 tone）→ `muted`（先 `wpctl set-mute 1` 再放 tone）→
   `mutesilent`（**保持静音、不放音**）。
3. 宿主 `python3 kernel/audio/scripts/audio-metrics.py <raw> --rate 48000 --channels 1 --sample s16` 各算一份。

| 段 | 预期读数（12-26 vol 0.55 实测水平） | 判据 |
|---|---|---|
| `tone-mic` | `band_frac ≥ 0.9`、`band_dbfs ≈ −26…−28`、`rms ≈ −28…−26` | 纯音被采到（正控） |
| `muted-mic` | `band_frac < 0.05`（实测 0.001/0.013）、`band_dbfs ≤ tone − 20 dB`（实测 −59.9/−63.7） | **静音生效** |
| `muted-mon` | `band_frac ≈ 1.0`、`rms ≈ −9.7` | monitor 在静音级之前（expected，非故障） |
| `mutesilent-mic` | `band_frac < 0.05` 且 `rms ≤ floor + 2 dB` | 若安静 ⇒ muted 的噪声来自环境；**若仍高 ⇒ 静音态本身在出声（另立缺陷：功放/空闲噪声），要读 AW88461 寄存器复核** |
| `mutesilent-mic`（可选 i2c） | 播放中 `SYSST=0x0315 / SYSCTRL=0x7240`；静音态若仍 `0x0315/0x7240` | 说明流仍跑、功放仍开、只是送 0 样本（与软件静音一致） |

### D. 判据汇总（一句话）

`mute_ctrl_ok` 应改判：**`muted-mic.band_frac < 0.05` 且 `muted-mic.band_dbfs ≤ tone-mic.band_dbfs − 10 dB`**。
按 12-26 三次数据：vol55 新/旧 tplg 两次都过；apv-new（vol 0.18）也满足 `band_frac=0.014`，但 acoustic 段本来就不过
（`+0.9 dB`），不构成回归。

## 6. 修复建议

### 6.1 脚本（主修，最小、无 UCM/tplg 改动）

`kernel/audio/scripts/audio-path-verdict.sh`：

1. `:405` 附近多读三个字段（`*.metrics` 已经有了）：
   `M_MIC_BF=$(field "$LOGDIR/muted-mic.metrics" band_frac)`、`M_MIC_BAND=$(field "$LOGDIR/muted-mic.metrics" band_dbfs)`、
   `T_MIC_BAND=$(field "$LOGDIR/tone-mic.metrics" band_dbfs)`；
   加两个可覆盖阈值（沿用现风格）：`MUT_BAND_MAX=${APV_MUT_BAND_MAX:-0.05}`、`MUT_DROP_DB=${APV_MUT_DROP_DB:-10}`。
2. `:418-420` 改判：`MUT_OK=1` 当且仅当 `M_MIC_BF < MUT_BAND_MAX` 且 `M_MIC_BAND ≤ T_MIC_BAND − MUT_DROP_DB`
   （用 `apv_ge` 模板写；任一字段非数字 ⇒ 0，保持「缺失即判红」）。
   `muted_mic − floor_mic` 的旧读数保留打印（`muted_gain_db`）但**不再当门**（或降到 diag）。
3. `--selftest` 增补三枚实测夹具（`:136-154` 现有夹具继续保留）：
   - 过：`muted bf 0.001 / band −59.9` vs `tone −28.2`（12-26 vol55）；
   - 过：`muted bf 0.013 / band −63.7` vs `tone −26.1`（12-26 restored）；
   - 红：`muted bf 0.981 / band −38.4` vs `tone −24.7`（12-06 真失败）＋ 变异（去掉 `band_frac` 门 ⇒ 该夹具变绿）；
   - 现有「`apv_verdict 1 1 0 1` ⇒ FAIL」保留。
4. 顺带：`chmod +x kernel/audio/scripts/audio-path-verdict.sh`（主报告 §3-5 已记无执行位）。
5. 可选（不改判据）：清测前记录 `mutesilent` 对照、或把 `floor` 改成 muted 前紧邻再录一次（缩小环境漂移窗）；
   以及把「`muted` 时 monitor 仍 −9.7 dBFS」写进输出便于排查。

### 6.2 UCM / tplg（**不建议**为修这个缺口去动）

- **不需要动**：静音已经生效（软件静音），阴性对照失败是判据口径问题。
- 若将来想让 `wpctl set-volume`/`set-mute` 落到硬件（可选、独立立项，非本缺口）：
  - `HiFi.conf` 的 `SectionDevice."Speaker"` 可加 UCM 硬件音量映射（`PlaybackVolume` → `Left Playback Volume` / `Right Playback Volume`；
    该控件 0 = mute），需要处理左右两个控件与 `aw88461` v4 `0006` 把名字改成 `Left/Right PCM Playback Volume` 的**内核版本耦合**
    （本机内核 `g0c176e8fd5eb` 早于 0006，仍是旧名）。
  - 或映射到 tplg 的 `stream0.vol_ctrl0 MultiMedia1 Playback Volume`（audioreach PGA，`mute 0`）。
  - 这两条都会改变 `wpctl set-volume` 的语义（当前是 PipeWire 软件音量、功放固定 1023）与听感标定 ⇒ 属产品决策，别顺带做。

### 6.3 报告勘误（不在本轮改，留给下次）

- 主报告 §0「阴性对照（sink 静音）」那条的「⇒ **静音不生效**/负对照失败」应改为「静音已生效（1 kHz 带消失 + band_frac ≤0.014）；
  负对照失败原因是脚本宽带 RMS 口径撞到环境噪声」；§3 建议第 2 条的未解缺口可指向本报告。

## 7. 未证实 / 未解 / 边界

- **未证实（需上机只读，§5-A/B）**：`wpctl set-mute` 前后 `numid=1/2/58` 逐值不变（本文由「UCM 无映射 + 无 Playback Switch」
  推出，未取到 12-26 当场的 mixer 前后读数）；设备上 `/usr/share/alsa/ucm2/…/HiFi.conf` 与仓内件逐字节一致（只有 Sink 名旁证）。
- **未证实（需上机 §5-C `mutesilent`）**：`apv-new-vol55` 那次 muted 录音里 16–24 kHz 占 0.709 的 HF 噪声究竟是房间/手持噪声
  还是静音态设备自身噪声（它与 0.3 s 起播前就已出现，更像环境；但不能完全排除）。
- **未解**：12-06-121525 的 `muted-mic.band_frac=0.981`（纯音仍在；同 run 音量 0.45→0.33 被改）——旧运行状态未留档。
- **边界**：`muted-mic` 的统计是 2.24 s 单窗；vol 0.18 下 tone 仅 +0.9 dB，声学段本身不可判，所以 12-26 只有 vol 0.55 两次有意义。
- 本轮未改任何现有文件（含主报告、脚本、UCM/tplg），未连设备，未外发。

## 8. 证据路径

- 脚本/判据：`kernel/audio/scripts/audio-path-verdict.sh`（`:19,:23-24,:60,:301-323,:381,:399-420`）、
  `kernel/audio/scripts/audio-metrics.py`（`band_frac`/`band_dbfs` 定义）。
- UCM/tplg/驱动：`kernel/audio/scripts/audio-ucm/HiFi.conf`、`.../Lenovo-Y700-Gen4.conf`、`.../install.sh`、
  `kernel/audio/scripts/audio-tplg/out/Lenovo-Y700-Gen4.conf:288-330`、
  `kernel/aw88461/audio/drafts/aw88461-v3-20261221/series/0000-cover-letter.patch:26`、`0006-…patch:117-119`、
  `kernel/aw88461/audio/drafts/aw88461-followup-20261210/README.md` §1 #3。
- 12-26 工件（`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`）：
  `new-apv.log`、`new-apv-vol55.log`、`restored-apv-vol55b.log`、
  `apv-new/20261226-111101/*`、`apv-new-vol55/20261226-111154/*`、`apv-restored-vol55b/20261226-111807/*`（含 `*.raw`/`*.metrics`/`dev-rec.sh`）、
  `new-controls-and-dmesg.txt`、`baseline-extra.txt`、`new-state.txt`、`final-state.txt`、`new-bare-alsa.txt`。
- 历史对照（`device/out/audio-path-verdict/`）：`20261201-154747`、`20261201-154832`、`20261206-121525`、`20261219-220615`；
  `kernel/audio/archive/20261219-reports-old/audio-path-verdict-20261201.md`、`kernel/audio/reports/audio-share-restore-20261219.md` §0。
