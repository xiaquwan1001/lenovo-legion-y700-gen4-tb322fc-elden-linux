# droidloom 功能面扩大 · 第一百零六轮 lane E（2026-12-15，设备在役 `v0.1.0-66`）

> 任务书 = `.pi/plans/2026-12-15-r106/PLAN.md` lane E ①。设备 = 本机平板（`root@192.168.7.1`，TB322FC/elden）；
> cell = `adb -s 10.177.0.2:5555`（其余 adb 设备 `MDX5T20730009849` = 他人机，**全程零接触**）。
> 整笔设备动作经 `scripts/device-lock.sh` 串行持锁；所有命令套 `timeout -k`。
> 证据等级：**[实测]** = 本轮原始输出（`out/droidloom-r106-20261215/**`、`reports/artifacts/droidloom-r106-20261215/**`）；
> **[未证实]** = 本轮未取到判据级证据（写明卡点）。
> 状态词只用「未解 / 未证实 / 未上机」；本轮程序化判据已落盘、可复跑。

## 0 结论（三行）

| 项 | 读数 | 判读 |
|---|---|---|
| 选中缺口 | **音频输出端到端（cell 播放 → 宿主 PipeWire sink 的 PCM）** —— 见 §1 排除表 | 选中 |
| 图级 / 日志级 | cell 起播即向宿主 broker 建流：`droidloom-audio` 记 `Playback 48000/2 PCM16, four shared buffers, generation <id>, burst_position=true`；宿主 `pw-dump` 出现 `droidloom.playback.<gen>` 节点，2 条 link 接 `alsa_output.platform-sound.HiFi__Speaker__sink` | ✅ **[实测]** 链路在建 |
| PCM 级 | 宿主 sink monitor 录音 **全臂 rms = 0.00（-200 dBFS，peak 0）**；cell `dumpsys audio` 每臂都写 `mutedState:opControlAudio`（AOSP Android 17 `MUTED_BY_OP_CONTROL_AUDIO`，`OP_CONTROL_AUDIO` 默认 `MODE_FOREGROUND`） | **未证实**：被 cell 侧前景 AppOp 静音挡住；本轮 3 次 appops 覆盖均未解除（§4.3） |
| 阴性对照 | ① 判据脚本自检 **5/5 PASS（含 4 条必红阴性）**；② 设备侧两条对照**均失效并已定性**：node linger（idle 臂不归零）、socket activation（停 `droidloom-audio.service` 被立即拉起） | 如实记录；下一轮 A/B/NEG 必须按 §7 改设计 |

**一句话**：本轮把 r87 的「音频出声与否未验（需人耳）」升级为**可机检判据**（脚本 + selftest + 宿主读数口径），
并证实**图级链路在 66 上成立**；**PCM 级仍未证实**，根因读数指向 cell 侧 `opControlAudio` 静音（播放器启动时应用不在 cell 前台），
设备侧阴性对照的两条常规做法在本机上被 node linger / socket activation 反射掉（写进判据约束，别再踩）。

## 1 缺口选择与排除（现查后择一）

| 候选缺口 | 现态（本轮复核读数） | 判 | 理由 |
|---|---|---|---|
| **音频输出端到端** | 宿主 `droidloom-audio.service` active（pid 6217，socket `/run/user/1001/droidloom/audio.sock`）；PipeWire 1.6.11，Sink `52. 内置音频 Speaker playback [vol: 0.30]`；cell `audio`/`media.audio_flinger`/`media.audio_policy` 在，features 有 `android.hardware.audio.output`；HAL = `/apex/com.android.hardware.audio.droidloom/bin/hw/android.hardware.audio.service-aidl.droidloom`（uid 1041）；r87 判词「出声与否仍未验，需人耳确认」 | **选中** | 从未在本机做过端到端测量；上游 docs 也只写了 x86_64 本地 cell 的 loopback 验证（`~/src/droidloom/docs/audio-integration-proposal.md`） |
| DRM / Widevine | 本轮复核：`service list \| grep -i drm` = 仅 `android.hardware.drm.IDrmFactory/clearkey`；`pm list features \| grep -icE 'widevine\|drm'` = **0**；`dumpsys media.drm` = `Can't find service: media.drm` | 排除 | 与 r87 §2.3 逐字相同；镜像无 mediadrm 插件 ⇒ 无「可干预变量」做单变量 A/B（只能重复读数）；改判词前不做 |
| 传感器跨重启 | T131 记录「unit 已 enabled，未真重启过」 | 排除 | 需整机或 cell 重启；本轮 lane D 同窗口要只读设备读数，重启会打断；留作下次整机重启顺带核对 |
| 传感器真值 | r94/r95：3 台在列、~5 Hz、宿主桩同刻数值一致、F2 宿主计数 19→24/10 s | 排除 | 已做完，无新缺口 |
| 相机 | 1 台（`droidloom-braun-camera-stub.service` active+enabled，r96 跨代成立） | 排除 | 无新缺口 |
| 输入多窗口（键路由） | 本地 `0003 key_target` 已上机（r96 sha 对齐）；上游 `#74` closed「不收」 | 排除（候选留档） | 单变量 A/B 需宿主键注入 + 观察 Android focus 交叉验证，本轮时间窗不够；记入 §7 候选 |

## 2 设计（单变量 A/B + 阴性对照）

- **自变量**：cell 内是否有一次真实播放（`com.android.music/.AudioPreview` 对 `content://media/internal/audio/media/170`（Flutey Phone，`settings get system ringtone` 现值）发起 `ACTION_VIEW`）。
- **被测读数**（三路，全部取宿主机）：
  1. **PCM 级（主判据）**：`pw-record --target=52 --format s16 --rate 48000 --channels 2` 录 Speaker playback 的 monitor，算 RMS（阈值 100 LSB ≈ -50.3 dBFS）。脚本 = `patches-userland/droidloom-func-20261215/check-audio-output.sh`。
  2. **图级**：`pw-dump` 里 `node.name` 以 `droidloom` 开头的节点数 / `PipeWire:Interface:Link` 数 / 对端名。
  3. **日志级**：`journalctl -b _UID=1001 _SYSTEMD_USER_UNIT=droidloom-audio.service | grep -c 'droidloom-audio: Playback'` 与 generation。
- **臂**：
  - **A（播放）**：cell 起播 → 采集 8–9 s；
  - **B（静默/不播放）**：同口径采集、cell 不起播（对照臂）；
  - **N1（阴性对照）**：`systemctl --user -M xuqianhui1001@ stop droidloom-audio.service` 后同一次播放；
  - **A2（恢复臂）**：`start droidloom-audio.service` 后再播一次（验证可复现）。
- **排除的播放源（现查）**：cell 内 `/dev/snd` **不存在**（`ls -l /dev/snd` → No such file）⇒ `tinyplay`（在 `/system/bin`）**不可用**，不是可选声源；`sound_effects_enabled=0` ⇒ 音量键 beep 路线不可用；`droidloomctl launch com.android.music <content://…> --component …AudioPreview` 被 droidloom 拒（`not an app link`，只收 app link 形态 URI）。

## 3 设备只读现态复核（`out/droidloom-r106-20261215/recon-20261215T032621Z.txt`）

| 项 | 读数 [实测] |
|---|---|
| 内核 / 代次 | `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`；`"release": 66` |
| failed units | **0** |
| cell | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`adb get-state` = `device` |
| 宿主 droidloom 进程 | `droidloomd`(1360) / `droidloom-wayland`(2103) / `droidloom-devices`(3952) / `droidloom-applications`(2193) / `droidloomctl supervise --cell`(2230) / `droidloom-audio --socket /run/user/1001/droidloom/audio.sock`(6217) |
| 用户单位 | `droidloom-audio.socket` active、`droidloom-audio.service` active、`droidloom-devices.*` active、`droidloom-gpu.socket` active |
| PipeWire | `pipewire-0` 1.6.11；Sink `52. 内置音频 Speaker playback [vol: 0.30]`；Source `53. … WCD939x AMIC1 [vol: 1.00]`；常驻流 `80. pw-cat`（`audio-share-client.service` 的 PC 音频，monitor 采样 **rms 0.00** ⇒ 不污染本轮测量，见 `out/…/host-rms.py` 11:32 基线：238592 frames rms 0.00 peak 0） |
| cell 音频服务 | `android.hardware.audio.core.IConfig/default`、`…IModule/default`、`audio`、`media.audio_flinger`、`media.audio_policy` 全在；features `android.hardware.audio.output` |
| cell 音频 HAL 进程 | uid 1041 `/apex/com.android.hardware.audio.droidloom/bin/hw/android.hardware.audio.service-aidl.droidloom` (3900) |
| cell 播放器 | 每臂 `dumpsys audio` 见 `AudioPlaybackConfiguration piid:<n> … type:android.media.MediaPlayer u/pid:10060/<pid> state:started … mutedState:opControlAudio … sampleRate:44100` |
| AudioTrack 实绩 | `logcat`：`AudioTrack: stop(6): called with 162432 frames delivered`（3.38 s @48k）⇒ 应用侧确实写入了 PCM，不是空跑 |
| 宿主流（11:34） | `95. droidloom.playback.7ec4d0a018b009c0`：`output_FL/FR > Speaker playback:playback_FL/FR [active]` |
| 宿主播音日志 | `droidloom-audio[6217]: droidloom-audio: Playback 48000/2 PCM16, four shared buffers, generation 7ec4d0a018b009c0, burst_position=true` |

## 4 A/B 与阴性对照读数

### 4.1 臂表（同一读取口径；raw 见 `reports/artifacts/droidloom-r106-20261215/raw/r106-audio/*.raw`）

| 时刻(UTC+8) | 臂 | 条件 | monitor 帧数 | rms | peak | cell `mutedState` | 记录 |
|---|---|---|---|---|---|---|---|
| 11:32 | 基线 | 无 cell 播放 | 238592 | **0.00** | 0 | — | 首测 monitor（`out` 读数） |
| 11:34 | A0 | 起播（cell `Asleep`） | 408576 | **0.00** | 0 | `opControlAudio` | 宿主流节点在（7ec4d0a0…） |
| 11:38 | A1 | `droidloomctl launch com.android.settings` 后起播（`mWakefulness=Awake`、`mCurrentFocus=Settings`） | 456960 | 0.00 | 0 | `opControlAudio` | 图级：`94. droidloom.playback.f424ebaec99190f1` 在 |
| 11:38 | B1 | 不播放 | 455680 | 0.00 | 0 | — | 对照 |
| 11:38 | N1-1 | 停 broker 后起播 | 458752 | 0.00 | 0 | `opControlAudio` | ⚠ 见 §4.4 |
| 11:38 | A2 | 恢复 broker 后起播 | 457728 | 0.00 | 0 | `opControlAudio` | 可复现 |
| 11:41 | A3 | `TAKE_AUDIO_FOCUS=allow`（包级）+ 起播 | 456192 | 0.00 | 0 | `opControlAudio` | 覆盖无效 |
| 11:42 | A4 | `CONTROL_AUDIO=allow`（包级）+ 起播 | 456192 | 0.00 | 0 | `opControlAudio` | 覆盖无效 |
| 11:43 | A5 | `cmd appops set --uid com.android.music CONTROL_AUDIO allow` + 起播 | 394496 | 0.00 | 0 | `opControlAudio` | 覆盖无效；`STREAM_MUSIC streamVolume:5` |
| 11:44 | A6 | `input tap 2900 300` 后再起播 | 395776 | 0.00 | 0 | `opControlAudio` | `mWakefulness=Asleep` / `mCurrentFocus=null` |
| 11:46 | A7 / B2 / N1-2 | 图级三点取样（见 §4.2） | — | — | — | `opControlAudio` | 见 §4.2 |

### 4.2 图级 A/B/NEG 三点（`out/droidloom-r106-20261215` 读数，11:46 运行 `audio-final-verify.sh`）

```
epoch A（起播）      droidloom_nodes=1 droidloom.playback.10ca2a0bbaf98c84
                     droidloom_links=2 peers=alsa_output.platform-sound.HiFi__Speaker__sink,droidloom.playback.10ca2a0bbaf98c84
                     broker_playback_log_lines: before=5 after=5   （该 generation 已在 11:42 建立）
epoch B（idle）      同上：节点与 2 条 link 仍在  ← node linger，**B 不归零**
epoch NEG（停 service 后起播）
                     droidloom_nodes=1 droidloom.playback.30af48312ee1cd3b
                     broker_playback_log_lines: after_NEG=6    ← socket 激活把 broker 又拉起来了（新 pid 153859）
restore: droidloom-audio.service active / droidloom-audio.socket active；systemctl --failed=0
```

### 4.3 判读（为什么 PCM 级是「未证实」）

1. **图级 / 日志级成立**：每次 cell 起播都会在宿主 broker 建一条新 generation 的 playback 流（日志逐条可见：
   `7ec4d0a0…` → `f424ebae…` → `b0a481f0…` → `8908fd82…` → `10ca2a0b…` → `30af4831…`），`pw-dump` 里确有 `droidloom.playback.<gen>`
   节点且 2 条 link 接 Speaker sink。
2. **PCM 级为 0 的直接读数**：cell `dumpsys audio` **每一臂**都是 `state:started … mutedState:opControlAudio`。
   `opControlAudio` = AOSP `AudioPlaybackConfiguration.MUTED_BY_OP_CONTROL_AUDIO (1<<7)`（Android 17 新 `OP_CONTROL_AUDIO`，默认 `MODE_FOREGROUND`）：
   应用不在前台时 AudioService 把该播放器静音 ⇒ AudioTrack 写入的帧被丢弃（`stop(6): 162432 frames delivered` 说明写入发生了，但输出为静音）。
3. **本轮 3 次 appops 覆盖均未解除**（`TAKE_AUDIO_FOCUS=allow`、`CONTROL_AUDIO=allow`、`--uid CONTROL_AUDIO allow`）：`mutedState` 仍为 `opControlAudio`
   ⇒ 触发条件不是这两条 AppOp 的**模式**本身，更可能是 cell 判定「该应用不在前台」：本轮 `dumpsys power` 在检查时多为 `mWakefulness=Asleep`、
   `dumpsys window | grep mCurrentFocus` = `null`，**尽管宿主侧 `wlrctl toplevel list` 有 `com.android.settings: Settings` 在屏**（`host-screen2.png` 截图可见 Settings 界面）。
   即：**cell 的「会话/前台」判定与宿主窗口可见性在本机不一致**（原因未定位；本轮不猜）。
4. 已恢复：`cmd appops set com.android.music CONTROL_AUDIO foreground` / `TAKE_AUDIO_FOCUS foreground`，收尾复读 = `foreground`
   （`reports/artifacts/droidloom-r106-20261215/device/final-state.txt`）。

### 4.4 阴性对照（两条常规做法都失效，写进约束）

| 对照 | 做法 | 读数 | 结论 |
|---|---|---|---|
| ① 判据脚本自带 | `check-audio-output.sh --selftest` | `ok=5 bad=0`：tone→PASS；zero→FAIL(rc=1)；empty→FAIL(rc=1)；tone@min_rms=30000→FAIL；缺文件→rc=2 | ✅ **有牙**（含 4 条必红阴性） |
| ② 设备侧 idle 臂 | B 臂（不播放） | `droidloom.playback.<gen>` 节点与 link **仍在**（node linger：broker 不停，节点留图） | ❌ 不成立 → 图级「节点在否」**不能**当 A/B 判据，只能用 **generation 变更 / 日志行增量 + PCM** |
| ③ 设备侧停 broker | `systemctl --user -M xuqianhui1001@ stop droidloom-audio.service` 后起播 | socket activation 立刻拉起 broker（新 pid 153859 / 新 generation `30af4831…`），日志行 5→6 | ❌ 不成立 → 要真断只能同时 `stop droidloom-audio.socket`（本轮未做，避免动 socket 激活态）；否则「停 service」不是阴性对照 |

## 5 判据交付（可复跑，含 selftest）

产物：`patches-userland/droidloom-func-20261215/`

| 件 | 内容 |
|---|---|
| `check-audio-output.sh` | **PCM 级判据**：`--pcm <raw>`（s16le 48k 2ch → rms/peak/dBFS，默认阈值 100 LSB）、`--gen {tone|zero} <out> [secs]`、`--selftest`（4 条必红阴性 + 1 条正样本） |
| `README.md` | 判据口径、设备侧命令序列、臂设计约束（node linger / socket activation）、回滚 |

读数：`sh -n` rc=0；`--selftest` **ok=5 bad=0 rc=0**；对本轮真实 raw（`A.raw`）→ `FAIL: frames=526336 rms=0.00 (-200.0 dBFS) peak=0` rc=1（与 §4 一致）。

## 6 本轮设备写动作与回滚（全部同轮已复原）

| 动作 | 回滚 / 复原 | 收尾复核 |
|---|---|---|
| `droidloomctl launch com.android.settings`（开窗） | 无需回滚（常规运行态）；关闭 = `wlrctl toplevel close "com.android.settings: Settings"`（**未执行**，窗口留在屏上，无害） | `wlrctl toplevel list` → `com.android.settings: Settings` [实测] |
| `am start com.android.music/.AudioPreview` ×多臂 | `adb shell am force-stop com.android.music` 已执行 | `ps -A -o NAME \| grep -cx com.android.music` = **0** |
| `cmd appops set com.android.music TAKE_AUDIO_FOCUS allow` | 恢复 `foreground` | `cmd appops get …` = `TAKE_AUDIO_FOCUS: foreground` |
| `cmd appops set [--uid] com.android.music CONTROL_AUDIO allow` | 恢复 `foreground` | `CONTROL_AUDIO: foreground; time=+1m52s…` |
| `systemctl --user -M xuqianhui1001@ stop droidloom-audio.service` | `start` 已执行 | `is-active droidloom-audio.service` = **active**；`droidloom-audio.socket` = **active** |
| cell `/data/local/tmp/{sc.png,sc2.png,ui.xml}` | 已 `rm -f` | 目录里余项（`ui2..ui5.xml`/`imecap*.txt`/`droidloom-*.sha256`）非本轮产物，未动 |
| 宿主 `/tmp/{r106-audio,audio-*.sh,host-rms.py,host-rms-…,final-state-readonly.sh,r106-audio.tgz}` | 可 `rm -rf`（中间产物） | 已打包含脚本副本落 `reports/artifacts/…/raw/` |
| settings 值 | **未改**任何 `settings put` | — |

终态（`reports/artifacts/droidloom-r106-20261215/device/final-state.txt`，11:48Z）：
`release=66`、`failed_units=0`、`cell Android is ready`、`adb device`、`droidloom-audio.service/socket active`、
`/usr/bin/droidloomctl` 含 `reset-failed`（1 命中）⇒ 上游 #111 的修在 66 的 ctl 二进制里也在。

## 7 未做 / 下一轮最小动作（把「未证实」变绿）

1. **用 cell 内前台应用出声**（首选）：让 `com.android.settings` 自己的界面播声 —— `Settings → Sound & vibration → Phone ringtone`（SoundPicker 的
   列表点选会播预览，走前景应用 AppOp ⇒ 不该被 `opControlAudio` 静音）。需要 cell 唤醒的几秒内完成：`droidloomctl launch com.android.settings`
   紧接 `input tap`（cell 坐标 3040×1904；`host-screen2.png` 可见「Sound & vibration」行 ≈ y 555）。
   判据不变：`check-audio-output.sh --pcm …` + `pw-dump` generation。
2. **阴性对照改法**：断流用 `systemctl --user -M xuqianhui1001@ stop droidloom-audio.socket droidloom-audio.service`（先停 socket 再停 service，
   否则 socket 激活把 service 拉回），恢复 = `start droidloom-audio.socket`。
3. **A/B 判据改法**：图级用「generation/日志行增量」，**不要**用「节点在否」（node linger）。
4. 待定的功能缺口（本机已量）：`mWakefulness=Asleep` / `mCurrentFocus=null` 而宿主 toplevel 在屏；若这是 droidloom 的会话/电源策略行为，
   会影响所有前台 AppOp 受限应用（含音频），值得单独取证（本轮证据不足，未外发）。

## 8 复现命令（本轮原样）

```sh
# 只读现态（持锁）
scripts/device-lock.sh -w 120 bash out/droidloom-r106-20261215/device-recon.sh   # 实际在宿主跑：见 recon 脚本头
ssh root@192.168.7.1 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json; systemctl --failed --no-legend | wc -l; droidloomctl status'
# 音频臂（设备宿主；整笔持锁）
scripts/device-lock.sh -w 180 bash -c 'timeout -k 10 260 ssh root@192.168.7.1 "bash /tmp/audio-ab.sh"'
scripts/device-lock.sh -w 180 bash -c 'timeout -k 10 170 ssh root@192.168.7.1 "bash /tmp/audio-final-verify.sh"'
# 判据自检（离线）
sh patches-userland/droidloom-func-20261215/check-audio-output.sh --selftest
sh patches-userland/droidloom-func-20261215/check-audio-output.sh --pcm reports/artifacts/droidloom-r106-20261215/raw/r106-audio/A.raw
```

## 9 产物清单

- 本报告
- `patches-userland/droidloom-func-20261215/{README.md,check-audio-output.sh}`
- `out/droidloom-r106-20261215/`（`gh-*.txt`、`recon-*.txt`、`final-state.txt`、`probe-stdout.txt`、`collect-*.sh`、`audio-*.sh`、`host-rms.py`、3 张截图）
- `reports/artifacts/droidloom-r106-20261215/{device,gh,raw}/`（raw 录音 7 件打包 `raw/r106-audio.tgz`）
- `.pi/plans/2026-12-15-r106/LANE-E.md`
