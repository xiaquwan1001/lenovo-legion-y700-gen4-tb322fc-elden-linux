# audioreach-topology #99 新 tplg 上机测试（2026-12-26）

> 任务：`TASK_ID=t-20261226-1ac617`（taskboard `device:1` 锁内，2026-12-26 02:54Z–03:19Z 持有租约）。
> 设备：TB322FC/elden，在线 Linux b 槽（`device-ctl who` 2026-12-26 03:18Z 现查），内核
> `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
> 证据目录：`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`（下称 `EV/`）。
> 本报告只写设备测试与恢复；未 push、未改 MR/issue、未外发、未改待发草稿/命令。
> 状态词限定：**已上机 / 未上机 / 未证实 / 未解**。

## 0. 数字结论（先数字）

| 项 | 读数 | 状态 | 证据 |
|---|---|---|---|
| 新件 | `/tmp/art99-build/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin` **13268 B**，sha256 `779a4465b8b6e6aa91c45fd1697417c7c46bd94be0ae98b2b9857c6eb68b6cda`（任务单写 `/tmp/art99-build/build/qcom/...`，实际路径无 `build/` 一层；sha/尺寸与整改报告一致） | 已核 | `EV/new-tplg.sha256`、`EV/new-Lenovo-Y700-Gen4-tplg.bin` |
| 基线 stock tplg | `/lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin` = **18236 B / `c6fffdbc…73eb42`**（= `/usr/lib/firmware/...` 同件，dpkg 无归属） | 已上机（只读） | `EV/baseline-probe.txt`、`EV/stock-Lenovo-Y700-Gen4-tplg.bin` |
| 基线声卡 | card0 `Lenovo-Y700-Gen4`；**3 PCM**：`00-00 MultiMedia1 Playback` / `00-01 MultiMedia2 Playback` / `00-02 MultiMedia3 Capture`；mixer 控件 **130** | 已上机（只读） | `EV/baseline-probe.txt`、`EV/baseline-extra.txt` |
| **部署新件 + 冷/重启后** | 仍是旧拓扑（3 PCM / 130 控件 / 含 MM2）——**未生效** | 已上机（实测） | `EV/new-probe.txt` |
| 不生效根因 | 声卡在 **initramfs 阶段 t=6.47 s** probe（`input: Lenovo-Y700-Gen4 Headset Jack`），`switch_root` 到 `/dev/sda17` 在 **t=8.07 s** ⇒ tplg 来自 **boot 镜像内 initramfs 的 `/lib/firmware`**，rootfs 的 `/lib/firmware` 不参与开机加载 | 已证实（时序） | `EV/new-probe2.txt`（`/run/dmesg-boot.txt` grep）、`EV/baseline-dmesg-audio.txt` |
| 生效方式（不写 boot 槽） | `echo sound > /sys/bus/platform/drivers/snd-sc8280xp/unbind` 再 `.../bind` → 重跑 `q6apm_audio_probe→audioreach_tplg_init→request_firmware()`（现在读已挂载 rootfs） | 已上机（UNBIND_RC=0 / BIND_RC=0） | `EV/card-reload.txt`、`EV/dev-card-reload.sh` |
| 新 tplg 生效证 | **2 PCM**（`00-00 MultiMedia1 Playback`、`00-02 MultiMedia3 Capture`；**MM2 00-01 消失**）；mixer 控件 **130→129**；`SECONDARY_MI2S_RX Audio Mixer MultiMedia2`（numid=61）与 `stream1.vol_ctrl1 MultiMedia2 Playback Volu`（numid=59）消失；新见 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`（numid=61） | 已上机 | `EV/card-reload.txt`、`EV/new-controls-and-dmesg.txt` |
| 裸 ALSA 播放（新 tplg，停 uid-1001 PipeWire 后 `hw:0,0` 4 s 1 kHz 立体声 48 kHz，峰值 0.5） | `audio-alsa-init playback` rc=0（`mm1[on,off] L[400] R[400]`）；`aplay cold rc=0` / `aplay hot rc=0`；后台循环 **6/6 rc=0**（每次 4 s） | 已上机 | `EV/new-bare-alsa.txt`、`EV/new-play-repeat.txt` |
| AW88461 播放中寄存器（只读 `aw88461-i2c.py`，bus 9，0x34/0x37 两片） | 两片均 `ID(0x00)=0x2308`、`SYSST(0x01)=0x0315`（PLL_LOCK bits0/4=1、SWITCHING bit8=1、BOOST_READY bit9=1）、`SYSCTRL(0x04)=0x7240`（TXEN bit13=1）、`I2SCTRL1(0x06)=0x2408/0x2808` —— 与 aw88461 v4 上机 PASS 报告的「播放中」读数逐值相同；播放后 `SYSST=0x0000`、`SYSCTRL=0xd343` | 已上机 | `EV/new-bare-alsa.txt` |
| 声学「真出声」（`audio-path-verdict.sh --go`，PipeWire/UCM 默认 sink，临时改 sink 音量后已还原） | 默认 vol 0.18：`digital_ok=1`（tone_mon −9.7 dBFS、band_frac 1.0）/ `acoustic_ok=0`（tone_mic −53.0 vs floor −53.9，**+0.9 dB < 3 dB 门**）/ `mute_ctrl_ok=0`；**vol 0.55**：`digital_ok=1` / **`acoustic_ok=1`**（tone_mic −28.0 vs floor −43.9，**+15.9 dB**，band 0.98，Δband 1.0，clip 0）/ `mute_ctrl_ok=0` / cleanup 1 | 已上机（vol 0.55 下声学 PASS；默认音量下不足判） | `EV/new-apv.log`、`EV/new-apv-vol55.log`、`EV/apv-new*/` |
| 阴性对照（sink 静音） | `wpctl set-mute @DEFAULT_SINK@ 1` 后播放，麦克风仍 −29.2 dBFS（≈ 播放中 −28.0）⇒ **静音不生效/负对照失败**；回 stock tplg A/B 同样 `mute_ctrl_ok=0`（muted −43.8 vs tone −26.1）⇒ **既有环境行为，非新 tplg 引入** | 已上机（A/B） | `EV/new-apv-vol55.log`、`EV/restored-apv-vol55b.log` |
| dmesg（新 tplg，reload 后） | tplg 加载失败/`component load failed`/aw88461 error/underrun/`amplifier fault` 计数 **0**；启动期仅既有 1 条（stock tplg 下）：`MultiMedia2 Playback: ASoC: no backend DAIs enabled…`（新 tplg 无 MM2，无该行） | 已上机 | `EV/new-state.txt`、`EV/new-aplay-hot-probe.txt` |
| 恢复 stock | 从 `/root/art99-backup-20261226/Lenovo-Y700-Gen4-tplg.bin.stock` 原子还原 → `TPL_SHA_AFTER=c6fffdbc…` / 18236 B（`RESTORE_RC=0`）；`systemctl reboot` 后 boot_id `9adb4b17-0f29-4d36-93df-cac1f387c57f`；**3 PCM / 130 控件**回归 | 已上机（读回校验） | `EV/restore-log.txt`、`EV/restored-probe.txt`、`EV/reboot-restore.log` |
| 恢复后播放 | 裸 ALSA cold rc=0 / hot rc=0，寄存器 `SYSST=0x0315 / SYSCTRL=0x7240`（播放中）与 `0x0000 / 0xd343`（播放后）同基线；声学 APV（vol 0.55）：`digital_ok=1`、`acoustic_ok=1`（+27.7 dB）、`mute_ctrl_ok=0` | 已上机 | `EV/restored-bare-alsa.txt`、`EV/restored-apv-vol55b.log` |
| 收尾状态 | 设备在线 Linux b 槽；tplg `c6fffdbc` 18236 B（mtime 11:12:50）；PipeWire/wireplumber 全 active；`systemctl --failed`=0；残留 `aplay/pw-play/pw-record`=0；`/tmp/art99*`、`/tmp/elden-apv-*`、`/dev/shm/apv-*`、`/root/art99-backup-20261226` 命中 **0**；sink 音量 0.18、未静音 | 已上机 | `EV/final-state.txt`、`EV/post-cleanup.txt` |

## 1. 做法与复现

### 1.1 锁与基线（只读）

- `taskboard claim t-20261226-1ac617 --ttl 4h`：等待期间 `device:1` 被其他任务占用约 41 min（t-20261226-7c22e2 → t-20261226-9ffd1a），02:54:41Z 拿到租约；每次设备访问经 `device/scripts/device-ctl`（内部 `lib-device-lock.sh`）串行化。
- `device-ctl who`：在线/Linux、内核 `…g0c176e8fd5eb`、active 槽 `_b`。
- 只读探针 `EV/dev-probe.sh`（`put` 到设备 `/tmp` 后 `sh` 执行，整文件 scp、POSIX sh）：
  `EV/baseline-probe.txt`、`EV/baseline-extra.txt`（mixer 全表）、`EV/baseline-dmesg-audio.txt`。
- 关键基线事实：
  - `/proc/modules` 52 项、**无任何 audio/snd/q6apm/aw88461 模块** ⇒ 音频栈 builtin（所以无「重载音频模块」路径）。
  - `ls /sys/bus/platform/drivers/` 有 `snd-sc8280xp`（`/sys/devices/platform/sound` 绑它）、`q6apm-dai`、`q6apm-lpass-dais`、`q6apm-lpass-dais`、`qcom-soundwire`、`wcd939x_codec`。
  - `/run/dmesg-boot.txt` 无任何 `tplg`/`Loaded FW` 行（当前内核 `topology.c` 只打 `dev_err`，成功加载不打印）。

### 1.2 备份、部署（写前先备份，路径固定）

- 备份（设备侧）：`/root/art99-backup-20261226/Lenovo-Y700-Gen4-tplg.bin.stock`（`cp -a`，sha `c6fffdbc…`，18236 B）；另 `device-ctl get` 拉回宿主留档 `EV/stock-Lenovo-Y700-Gen4-tplg.bin`（两侧 sha 对齐）。
- 新件 `device-ctl put EV/new-Lenovo-Y700-Gen4-tplg.bin /tmp/art99-Lenovo-Y700-Gen4-tplg.bin`（两侧 sha `779a4465…`）。
- 部署脚本 `EV/dev-deploy.sh`（设备侧 POSIX sh）：`install -m 644 → .new → chown → mv -f` 原子替换；`DEPLOY_RC=0`，替换后 sha/尺寸读回 `779a4465…`/13268 B（`EV/deploy-log.txt`）。

### 1.3 第一次重启：新件未生效（根因现查）

- `device-ctl ssh 'sync; systemctl reboot'` → 设备 03:01Z 起来（boot_id `c0e05df1-0968-45f8-a297-dab9b1d7c4b7`，重启约 4.5 min；本次及恢复重启均为 ~3.5–4.5 min，比 v4 报告的 61 s 慢，非异常）。
- 探针 `EV/new-probe.txt`：tplg 文件 sha 已是 `779a4465…`/13268 B，但声卡仍是 **3 PCM（含 MM2）/130 控件** ⇒ 加载的仍是旧拓扑。
- 根因（时序，`EV/new-probe2.txt` 中 `/run/dmesg-boot.txt`）：
  `[6.472612] input: Lenovo-Y700-Gen4 Headset Jack …/card0/input6` 早于
  `[8.073306] [init] switching root to /dev/sda17 (/init)`；且 `[7.752208] [init] root fs type=tmpfs on_initramfs=1`。
  ⇒ **tplg 在 kernel 内置驱动 probe 时（initramfs tmpfs 根）从 boot 镜像内嵌 initramfs 的 `/lib/firmware` 读取**（`ramdisk-vk181-working.cpio.gz` 内含 `lib/firmware/qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin`），rootfs（sda17）的 `/lib/firmware` 只在 `switch_root` 之后才可见。
  ⇒ 「改 rootfs + 重启」这条路 **不足以** 让新 tplg 生效；要改 boot 加载件只能改 boot 镜像 initramfs（=写 boot 槽，本轮纪律禁止，未做）。

### 1.4 运行时生效：card unbind/rebind（不写任何分区/固件）

- 依据：`q6apm_audio_probe()`（`sound/soc/qcom/qdsp6/q6apm.c:857`）在 ASoC component probe（=card bind）时调
  `audioreach_tplg_init()`（`topology.c:1438`）→ `request_firmware("qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin")`；此时 rootfs 已挂载 ⇒ 读新件。
  kernel 里还有 `q6apm_audio_remove()` 的重复 bind 修复（graph 映射释放），支持重绑。
- 脚本 `EV/dev-card-reload.sh`：先停 uid-1001 PipeWire 栈（`systemctl --user stop` + 按 comm `kill`），
  `echo sound > /sys/bus/platform/drivers/snd-sc8280xp/unbind`（`UNBIND_RC=0`，`--- no soundcards ---`），
  `echo sound > …/bind`（`BIND_RC=0`）。
- 结果（`EV/card-reload.txt`）：卡回来且为新拓扑——见 §0「新 tplg 生效证」；dmesg 无 tplg 失败行
  （`[194.551578] snd-sc8280xp sound: ASoC: Parent card not yet available, widget card binding deferred` 为正常绑定过程日志）。

### 1.5 播放（裸 ALSA + 功放寄存器只读）

- `EV/dev-bare-alsa.sh`（照 aw88461 v4 的 device-test.sh 口径：停 PipeWire → `audio-alsa-init playback` → `aplay -D hw:0,0` cold/hot → 播放中/后读 `aw88461-i2c.py` 寄存器 → 重启 PipeWire）。读数见 §0（`EV/new-bare-alsa.txt`）。
- 注：`Left/Right PCM Playback Volume` 控件名在本机内核不存在（本机内核早于 v4 0006；仍为 `Left/Right Playback Volume`），`audio-alsa-init.sh` 的 `cset_any` 已兼容，`L[400] R[400]` 生效。
- 重复播放：`EV/dev-play-repeat.sh` 设备侧 setsid 循环 6 次 `timeout -k 5 12 aplay -D hw:0,0` → **6/6 rc=0，每次 4 s**（`EV/new-play-repeat.txt`）。
  - 说明：中途两次「看起来卡住」是**宿主侧** `device-ctl ssh` 的 `S_TIMEOUT` 默认 10 s 把 ssh 连接砍了（不是设备/内核卡死）；改用 `S_TIMEOUT=300` 重跑完整通过，并以设备侧 setsid 日志复核。已排除 aplay/DSP 卡死。

### 1.6 声学「出声」判据（既有用户态探针 `audio-path-verdict.sh`）

- 脚本：`kernel/audio/scripts/audio-path-verdict.sh --go`（该件无执行位，用 `bash` 跑；`OUT_ROOT` 指向 `EV/apv-*`；临时静音/音量状态由脚本 `trap` 复原）。
- 结果（新 tplg）：
  - vol **0.18**（设备默认）：`floor mic/mon=-53.9/-240.0`，`tone mic/mon=-53.0/-9.7`（+0.9 dB），`muted mic=-43.8` ⇒ `digital_ok=1 acoustic_ok=0 mute_ctrl_ok=0`（音量太低，声学不足判）。
  - vol **0.55**（临时 `wpctl set-volume @DEFAULT_SINK@ 0.55`，跑完已还原 0.18，见 `EV/apv-volume-ops.log`）：
    `floor mic/mon=-43.9/-240.0`，`tone mic/mon=-28.0/-9.8`，`tone_mic_band=0.98`、`tone_mon_band=1.0`、`clip=0`、
    `acoustic_gain_db=15.9`、`muted mic=-29.2` ⇒ `digital_ok=1 acoustic_ok=1 mute_ctrl_ok=0 cleanup_ok=1`（rc=1，只因负对照）。
- A/B（回 stock tplg，reboot 后，vol 0.55）：`digital_ok=1 acoustic_ok=1`（+27.7 dB，band 0.999）、`mute_ctrl_ok=0`（muted −43.8 vs floor −53.8）⇒ **负对照（sink 静音）失败与新 tplg 无关**，是既有 PipeWire/UCM/脚本行为（本轮未查根因）。

### 1.7 恢复 stock 与恢复验证

1. `EV/dev-restore.sh`：校验备份 sha=`c6fffdbc…` → 原子还原 → 读回 `TPL_SHA_AFTER=c6fffdbc…`、`TPL_SIZE_AFTER=18236`、`RESTORE_RC=0`（`EV/restore-log.txt`）。
2. `sync; systemctl reboot` → boot_id `9adb4b17-0f29-4d36-93df-cac1f387c57f`（`EV/reboot-restore.log`）。
3. 读回（`EV/restored-probe.txt`、`EV/final-state.txt`）：tplg `c6fffdbc`/18236 B（mtime 2026-12-26 11:12:50）、card **3 PCM / 130 控件**（= 基线）、两片 AW88461 绑 `aw88461`、PipeWire/wireplumber(socket) 全 active、`systemctl --failed`=0。
4. 恢复后播放：`EV/restored-bare-alsa.txt`（cold rc=0 / hot rc=0，寄存器同基线）、`EV/restored-apv-vol55b.log`（acoustic_ok=1）、`restored-apv-vol55.log`（该次因 sink 有别的流 `guard -24.2 dBFS` 被脚本安全门 SKIP，rc=3，已记录）。
5. 清理（`EV/post-cleanup.txt`）：删除设备 `/tmp/art99*`、`/tmp/elden-apv-*`、`/dev/shm/apv-*`、`/root/art99-backup-20261226`；复核命中 **0**；残留 `aplay/pw-play/pw-record=0`；sink 音量 0.18（未静音）。

## 2. 状态表（只此四词）

| 项 | 状态 | 判据 |
|---|---|---|
| 新件 sha/尺寸与本机部署件一致（13268 B / `779a4465…`） | 已上机 | `deploy-log.txt` 两侧 sha 对齐 |
| 新 tplg 被内核加载（2 PCM、129 控件、无 MM2 控件） | 已上机 | `card-reload.txt`、`new-controls-and-dmesg.txt` |
| AW88461 经 Secondary MI2S 播放（裸 ALSA cold/hot + 6/6 重复；功放 TXEN/PLL_LOCK 寄存器态 = v4 PASS 态） | 已上机 | `new-bare-alsa.txt`、`new-play-repeat.txt` |
| 空气耦合「听见」（1 kHz 纯音被内置麦采到 +15.9 dB、band 0.98、无削顶） | 已上机（仅在 sink vol 0.55 时成立） | `new-apv-vol55.log` |
| 默认音量（vol 0.18）下声学判据（+0.9 dB < 3 dB 门） | 已上机（读数不足判，非 PASS） | `new-apv.log` |
| 「改 rootfs + 重启」让新 tplg 生效 | 未解（实测**不生效**，已定位根因：initramfs 先于 rootfs 加载；本轮用 card 重绑，未写 boot 槽） | `new-probe.txt`、`new-probe2.txt` |
| 静音负对照（`mute_ctrl_ok`） | 未解（新/旧 tplg 均失败，既有环境行为） | `new-apv-vol55.log`、`restored-apv-vol55b.log` |
| 新 tplg 的 TX3 模拟麦采集（`arecord` 直测、非 PipeWire 系） | 未证实（仅经 `audio-path-verdict` 的 PipeWire/UCM 麦克风路径间接确认麦克风在收音） | `new-apv*.log` |
| 新 tplg 在 boot 加载路径（initramfs 内件）下的持久生效 + 长期稳定性 | 未上机（需改 boot 镜像 initramfs = 写 boot 槽，本轮禁止） | — |
| PR #99 旧件与新件以外的音频面（耳机 HPH、WCD939x RX_CODEC 路由） | 未上机 | — |

## 3. 未证实 / 边界 / 建议

- **给下游/上游的关键提醒**：
  - 设备开机加载的 tplg 来自 **boot 镜像内嵌 initramfs**（t≈6.4 s，早于 `switch_root` t≈8.1 s）。任何「换 tplg」的验证要么改 boot 镜像 initramfs（写 boot 槽），要么走 `snd-sc8280xp` unbind/bind（本报告路径，`unbind` 需先停 PipeWire）。
  - 因此 PR #99 的 Testing 段若要写「本修订二进制已在设备实测」，应说明实测路径是 **rootfs 件 + card rebind**（新件 13268 B / `779a4465…`；2 PCM / 129 控件 / 无 MM2），并注明**开机默认加载仍是旧件**（boot 镜像 initramfs 未换，本轮禁止写 boot 槽）。
- 未证实/边界：
  1. 声学判据依赖环境：默认 vol 0.18 只有 +0.9 dB；vol 0.55 才 +15.9 dB。设备安静环境与麦克风位置会影响读数。
  2. 负对照 `mute_ctrl_ok=0` 既有；原因（PipeWire/UCM mute 未落到 AW88461 增益控件 or 脚本口径）**未解**，不影响「out 出声」结论但削弱该脚本的自动化 PASS 判定。
  3. `dmesg` 在 stock tplg 启动期有 1 条既有 `MultiMedia2 Playback: ASoC: no backend DAIs enabled …`（旧 tplg 的 MM2 无 UCM 路由时 PipeWire 探测所致）；新 tplg 已去 MM2，重载后无该行。
  4. 新 tplg 控制面比 stock 多出 `RX_CODEC_DMA_RX_0 Audio Mixer MultiMedia1`（numid=61），而 stock（`c6fffdbc`）控制表里**未见任何 RX_CODEC 控件**；原因未查（本轮只做观测）。
  5. `audio-path-verdict.sh` 无执行位（`-rw-rw-r--`），需 `bash` 调用（未改仓内文件）。
- 建议下一步（不在本轮范围）：
  1. 若要让新旧 tplg 在「开机加载路径」生效，需要安排一次 boot 镜像 initramfs 替换（写 boot 槽）任务，本轮未做。
  2. `mute_ctrl_ok` 既有缺口可另立小项排查（`wpctl set-mute @DEFAULT_SINK@ 1` 是否落到 `Left/Right Playback Volume`/UCM）。
  3. `audio-path-verdict.sh` 加执行位。

## 4. 证据路径（`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`）

- 设备侧脚本（POSIX sh，整文件 `device-ctl put` 到设备 `/tmp` 后 `sh` 执行）：
  `dev-probe.sh`、`dev-deploy.sh`、`dev-restore.sh`、`dev-card-reload.sh`、`dev-bare-alsa.sh`、`dev-play-repeat.sh`
- 件与 sha：`new-Lenovo-Y700-Gen4-tplg.bin`（13268 B / `779a4465…`）、`new-tplg.sha256`、`stock-Lenovo-Y700-Gen4-tplg.bin`（18236 B / `c6fffdbc…`）
- 基线：`baseline-probe.txt`、`baseline-extra.txt`、`baseline-dmesg-audio.txt`
- 部署/重启/重载：`deploy-log.txt`、`reboot-deploy.log`、`new-probe.txt`、`new-probe2.txt`、`new-sysfs-audio.txt`、`card-reload.txt`
- 新 tplg 验证：`new-controls-and-dmesg.txt`、`new-bare-alsa.txt`、`new-play-repeat.txt`、`new-aplay-hot-probe.txt`、`new-state.txt`
- 声学：`new-apv.log`、`new-apv-vol55.log`、`apv-volume-ops.log`、`apv-new/*/`、`apv-new-vol55/*/`
- 恢复：`restore-log.txt`、`reboot-restore.log`、`restored-probe.txt`、`restored-bare-alsa.txt`、`restored-apv-vol55.log`、`restored-apv-vol55b.log`、`restored-apv-volume-ops.log`、`apv-restored-vol55*/*/`
- 收尾：`post-cleanup.txt`、`final-state.txt`
- 每设备命令的宿主原始日志：`device/out/device-ctl/<ts>/cmd.log`（device-ctl 自落，out 忽略面）

## 5. 收尾状态（2026-12-26 03:18Z 现查）

- 设备在线，Linux b 槽，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，boot_id `9adb4b17-0f29-4d36-93df-cac1f387c57f`。
- tplg = stock `c6fffdbc…` / 18236 B（`/lib/firmware` 与 `/usr/lib/firmware` 同件）；card0 `Lenovo-Y700-Gen4` 3 PCM（MM1/MM2/MM3）/ 130 控件。
- PipeWire/wireplumber(socket) active，`systemctl --failed`=0；残留 `aplay/pw-play/pw-record`=0；设备 `/tmp`、`/dev/shm`、`/root/art99-backup-20261226` 无残留。
- 未写任何分区/GPT/boot 槽/固件；未用 fastboot/kexec/EDL；未在设备编译；未 commit / 未 push / 未外发；未改待发命令/草稿。
