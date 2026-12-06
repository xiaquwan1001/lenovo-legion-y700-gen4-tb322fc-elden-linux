# 自动化验收（触屏 / 音频 / 输入法）建立与补完 — 第二十八轮 lane g（2026-12-06）

> 目标：把「点得中 / 出得声 / 键盘自动弹」这三件长期靠人看的设备验收变成一条可重复命令，
> 每条都带**阳性 + 阴性对照**，缺设备/锁屏时**诚实 SKIP**（不假绿）。
> 产物：`scripts/acceptance-automation.sh`（新）、`scripts/device-ctl`（只修 tap 坐标）、
> `out/acceptance-r28-20261206/`、本报告。

## 1. 结论

| case | verdict | 原始读数 | 证据 |
|---|---|---|---|
| touch | **PASS** | 正控 CLICKS `0→1→2`；负控（空白 `20,594`）`2→2→2` | `out/acceptance-r28-20261206/{touch.log,touch-target.png}` |
| audio | **PASS** | `tone_rms=5276.8`（阈 ≥200）、`silent_rms=0.0`（阈 <32） | `out/acceptance-r28-20261206/{audio.log,audio-tone.raw,audio-silent.raw}` |
| ime | **PASS** | `client_enable=1 show_input_panel=1 Visible=true` | `out/acceptance-r28-20261206/{ime.log,ime-target.png}` |

`out/acceptance-r28-20261206/run.tsv`（3 行，无 FAIL）：

```
touch	PASS	pos=0/1/2 neg=2/2/2 center=1518,950px logic=506,316	touch.log
audio	PASS	tone_rms=5276.8 silent_rms=0.0 sink=acc-audio-r28	audio.log
ime	PASS	client_enable=1 show_input_panel=1 Visible=true tap=506,316	ime.log
```

脚本自检（离线，含 NEG 变异）`--self-test` = **11/11 PASS**；`device-ctl --selftest` = **87/87 PASS**。
`scripts/device-regression.sh --quick` = **8 PASS / 0 FAIL / 2 SKIP**（无回归）。

## 2. 触屏：修 `device-ctl tap` 坐标系（PITFALLS #849）

**根因**：`uinput-touch` 只从环境变量 `VS_W/VS_H` 取面板尺寸（默认 1904×3042），`device-ctl tap X Y`
却把调用方的**逻辑坐标**（本机横屏 1013×634）原样当面板坐标传下去 ⇒ 落点被 transform/scale 压扁。

**修法**（`scripts/device-ctl`）：`tap/swipe/arc` 的坐标统一为**逻辑坐标**（与 AT-SPI extents、
`wlr-randr` 逻辑布局同口径）；执行前读 `wlr-randr` 的 `mode / Transform / Scale`，按 output transform
把逻辑坐标换成面板原生坐标，并显式 `VS_W=mode_w VS_H=mode_h`：

- transform 90（本机）：`px = mode_w − ly·scale`，`py = lx·scale`
- 越界逻辑坐标 ⇒ **rc=2**（不再静默打偏）；`DEVICE_CTL_GEOM` 是离线自检接缝。

自检新增两条：`dry-run-tap-convert`（1904×3040/90/3 下逻辑 `(560,405)` → `VS_W=1904 VS_H=3040
uinput-touch tap 689 1680`）与 `dry-run-tap-oob`（逻辑 `2000,100` 越界 ⇒ rc=2）。

**阳性/阴性对照**（GTK4 靶子 `elden-osk-flow-target`，洋红输入框按像素求中心，现算不猜）：
靶心 grim `(1518,950)` → 逻辑 `(506,316)`；两次点靶心 `CLICKS 0→1→2`，两次点窗口外空白
`CLICKS 2→2→2` ⇒ 同一坐标两次读数一致、阴性不误计。第二次独立复跑（12:28）读数相同。

## 3. 音频：复用「三段听见」判据的确定性数字段 + 阴性

为不干扰用户/不依赖气压耦合漂移，验收用专用 **null-sink** `acc-audio-r28`（临时设为默认 sink，
**收尾恢复** `alsa_output.platform-sound.HiFi__Speaker__sink`），设备侧用 `parec` 采原始 s16：

- 有声档：1 kHz 正弦 `pw-play` 进 null-sink，`parec -d acc-audio-r28.monitor` ⇒ `tone_rms=5276.8`（≥200 PASS）
- 静音档（NEG）：全零 wav 保持节点活跃，同法采 ⇒ `silent_rms=0.0`（<32 PASS；若静音档也超阈则 FAIL）

**踩到的真坑**：本机 `parec` 不带 `--latency-msec/--process-time-msec` 时在 PipeWire 上**缓冲不落地
（0 字节）**；补上 `--latency-msec=100 --process-time-msec=20` 后正常（原始文件各 182 400 B）。
（`audio-path-verdict.sh --go` 在用户音量 0.04 时 acoustic 段红，临时抬到 0.45 后 `acoustic_ok=1`
（SNR 31.3 dB）——说明该判据有效但依赖用户音量，故本验收用不吵用户、可重复的数字段 + 静音负控；
音量已复原 0.04。）

## 4. 输入法：G1-38 协议读数（自动弹出链两条原始行）

GTK4 靶子以 `WAYLAND_DEBUG=1` 起，点输入框后：

```
[04:29:00.788014] {Default Queue}  -> zwp_text_input_v3#58.enable()
[04:29:04.152175] {Default Queue}  -> zwp_text_input_v3#58.show_input_panel()
```

IM/合成器侧：`sm.puri.OSK0` 的 `Visible = true`（随后截图可见完整 QWERTY，见 `target-osk.png`）。
判据 = 客户端 `enable()` 且 `Visible=true`；任一缺失即 FAIL 并打印断点（哪一段没有）。
GTK3（`zenity --entry`）仍按 G1-38 的已知断点（发 enable 不发 show_input_panel）处理，不在本 case 判绿。

## 5. 诚实 SKIP 规则

`device_ready`：`device-ctl wait-ssh` 失败、或设备无 `phoc` 会话（锁屏/greeter）⇒ 该 case 记 **SKIP + 原因**；
`grab`/显示几何取不到 ⇒ SKIP。**没有任何一条会把「没测到」写成 PASS**。

## 6. 设备复原读数（收尾实读）

| 项 | 读数 |
|---|---|
| idle-delay | `uint32 300` |
| lock-enabled | `true` |
| mobi.phosh.osk ignore-hw-keyboards | `true` |
| `sm.puri.OSK0 Visible` | `b false` |
| `systemctl --failed` | `0` |
| phoc / phosh-osk-stevia | `1 / 1` |
| 默认 sink | `alsa_output.platform-sound.HiFi__Speaker__sink`（vol 0.04） |
| 残留 `acc-audio-r28` module / 靶子进程 | `0 / 0` |
| DPMS | `On` |

（注：`gsettings` 须在用户真实 `HOME=/home/xuqianhui1001` 下读；`/run/user/1001` 是另一份临时 dconf。）

## 7. 回滚

删 `scripts/acceptance-automation.sh` + `out/acceptance-r28-20261206/`；`scripts/device-ctl`
`git checkout -- scripts/device-ctl` 即净（本 lane 未改设备系统件/槽位/boot/账号）。
