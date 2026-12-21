# 震动不生效 + 按键音不响：修复回执（2026-11-30）

范围：y700-elden 设备（root@192.168.7.1，内核 7.3.6-debug-vk189）。不动 droidloom/phoc/Mesa/内核；不改发行版文件。**物理感受留给人：本报告只证明软件链已通。**

## 结论：PASS（两条链的软件链路均已打通）

## 1. 震动（aw86927-haptics）

### 改动
新增 `/etc/udev/rules.d/99-elden-haptics.rules`（不改发行版 `90-feedbackd.rules`）：

```
# elden: aw86927-haptics is a new upstream driver not covered by 90-feedbackd.rules
SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT}=="1", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"
```

**为什么用 `ATTRS{name}` 而不是 `ENV{ID_PATH}`**：90-feedbackd.rules 的 vibra 首条匹配
`ENV{ID_PATH}=="platform-vibrator"`，而 aw86927 是 I2C 设备（`ID_PATH=platform-a98000.i2c`），
该值永远不命中；发行版另外两条（drv2624/spmi_haptics）正是用 `ATTRS{name}` 匹配的，故沿用同一写法。

### 判据①（udev 属性，原始输出）

```
# udevadm control --reload-rules && udevadm trigger --subsystem-match=input --action=change
# udevadm info /sys/class/input/event2 | grep -E "FEEDBACKD_TYPE|TAGS"
E: FEEDBACKD_TYPE=vibra
E: TAGS=:uaccess:
E: CURRENT_TAGS=:uaccess:
```
（event3 同样命中，两枚节点同名 `aw86927-haptics`。）

### 判据②（feedbackd 打开 input fd，原始输出）

`systemctl --user restart feedbackd` 的 Unit 不存在（feedbackd 0.8.2 走 D-Bus 激活），
改为 kill 后由 `gdbus call org.sigxcpu.Feedback.TriggerFeedback` 重新拉起：

```
# ls -l /proc/550039/fd | grep event
lrwx------ 1 xuqianhui1001 xuqianhui1001 64 11月30日 10:31 5 -> /dev/input/event2
lrwx------ 1 xuqianhui1001 xuqianhui1001 64 11月30日 10:31 6 -> /dev/input/event3
```
journal（`journalctl _COMM=feedbackd`）：`11月30 10:31:08 elden feedbackd: No usable led found`（服务存活，无 error）。

### 判据③（FF 上传，EVIOCSFF）

- 以会话用户 `xuqianhui1001`（O_RDWR 打开）上传 FF_RUMBLE：**EVIOCSFF OK, effect id = 0**（python/`<HhHHHHH` 48 字节布局）。
- 阳性对照：`/usr/local/bin/ffrumble /dev/input/event2 200 0x8000` → `rumble ON id=0 dev=/dev/input/event2 mag=0x8000 200ms`。
- 排障记录（供后来者）：
  - `EVIOCSFF` 必须以**可写** fd 调用，O_RDONLY 一律 EINVAL；
  - 该内核（7.3.6）`struct ff_effect` 已扩 `ff_haptic_effect`，sizeof=48（宿主头文件实测）；
  - 设备上有 `FF_HAPTIC(0x4f)`/`FF_RUMBLE`/`FF_SINE…` ffbit，FF_HAPTIC 上传仍 EINVAL（驱动侧另查，不属本工单）。

## 2. 按键音（button-pressed.oga）

### 改动
`sound-theme-freedesktop 0.8-6~deb13u1` 不带 `button-pressed.oga`（上游合成集本就无此事件音）。
用 ffmpeg 合成 **30 ms 双频（1900+1400 Hz）指数衰减脉冲**，44100 Hz / Vorbis / 立体声（与包内 bell.oga 参数一致），装到
`/usr/share/sounds/freedesktop/stereo/button-pressed.oga`。**属本地补件，可被任何主题包/发行版更新随时替换覆盖。**

- sha256: `0c8bcbcd4276e4a85b918a4678ac0012bcd670374c0f718db913b30872aa781d`（4565 B）

### 判据（流出现）

```
# pw-play /tmp/button-pressed-loop.oga（2s 循环样本，仅测试用）&
# pactl list sink-inputs | grep -E "Sink Input #|media.name"
Sink Input #263
    media.name = "/tmp/button-pressed-loop.oga"
```
pw-play/pipewire 无 error 输出。`--check` 用连续重放 10×30ms 抓流窗口，计得 1 条 Sink Input。

## 3. 可重放与回滚

- 部署/自检：`scripts/deploy-haptic-sound.sh [--check|--selftest]`（幂等；依赖 `scripts/lib-ssh.sh`）。
- **回滚**：
  ```
  rm /etc/udev/rules.d/99-elden-haptics.rules && udevadm control --reload-rules && udevadm trigger --subsystem-match=input --action=change
  rm /usr/share/sounds/freedesktop/stereo/button-pressed.oga
  kill $(pgrep -x feedbackd)   # feedbackd 由 D-Bus 按需重启
  ```

## 附录：上游化备料（不发，待批）

**收件**：feedbackd (sigxcpu) / 或 meta-feedbackd 仓库 issue。
**标题**：`udev rules: add aw86927-haptics to the vibra matchers (or match generically on FF capability)`

草稿正文：

> Devices with the Awinic AW86927/AW86937 haptic controller (new upstream driver
> `drivers/input/misc/aw86927.c`, input device name `aw86927-haptics`) get no haptic
> feedback with feedbackd 0.8.x: none of the matchers in `90-feedbackd.rules`
> (`ENV{ID_PATH}=="platform-vibrator"`, `ATTRS{name}=="drv2624:haptics"`,
> `ATTRS{name}=="spmi_haptics"`) match, so feedbackd never opens the input node even
> though the device exposes an `ff` capability bitmap (`EV_FF`, FF_RUMBLE).
>
> Two possible fixes, would you prefer either?
>
> a) add one more name-based line, consistent with the existing drv2624/spmi_haptics entries:
> ```
> # Awinic AW86927/AW86937 (Fairphone/Nothing/Lenovo tablets etc., mainline driver)
> SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT}=="1", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"
> ```
> b) (more general) match any input device with a force-feedback capability instead of
> per-driver names, e.g. via a udev builtin/import similar to `ID_INPUT_*`, or
> `ATTRS{capabilities/ff}!="0"`-style matching, so future haptic drivers work out of the box.
>
> Our local workaround is (a); tested on aarch64, feedbackd 0.8.2, systemd udev, and
> verified `FEEDBACKD_TYPE=vibra` + `uaccess` on the node and feedbackd opening the fd.
> Happy to send an MR for whichever approach you prefer.

要点备注：b 方案需 udev 侧新 builtin（libudev 没有现成 `ID_INPUT_FF`），成本高于 a；建议先 a 后议 b。

## 残余风险
- FF_HAPTIC 上传 EINVAL（内核 7.3.6 新 ABI），feedbackd 目前走 FF_RUMBLE，不影响本修复；属驱动层后续议题。
- `button-pressed.oga` 为合成件，音色与官方主题不一致属预期；主题包更新会覆盖（重跑部署脚本即可恢复）。
- 物理振动强度/手感未验证（留给人工）：软件链（udev→feedbackd fd→EVIOCSFF→ffrumble 阳性对照）已全通。
