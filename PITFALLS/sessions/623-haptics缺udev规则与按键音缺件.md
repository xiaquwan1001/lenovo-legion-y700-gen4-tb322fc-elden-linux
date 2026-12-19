## #791 触觉不生效 = `aw86927-haptics` 没人给它打 `FEEDBACKD_TYPE=vibra`；按键音不响 = 主题里没有 `button-pressed.oga`

**日期**：2026-11-30（D18 调查 → 修复 lane 上机，父代理复核）

### ① 触觉（震动）整链断在第 1 环

- **现象**：phosh/OSK 按键有 `lfb_event_new("button-pressed")`（stevia 0.59 `src/pos-input-surface.c:220-222`），
  `gsettings org.sigxcpu.feedbackd max-haptic-strength` 也能写，但**马达一点不动**。
- **根因**：feedbackd 只对带 `FEEDBACKD_TYPE=vibra` 的 input 设备上效果；Debian 的 `/usr/lib/udev/rules.d/90-feedbackd.rules`
  只覆盖 `ENV{ID_PATH}=="platform-vibrator"` / `ATTRS{name}=="drv2624:haptics"` / `ATTRS{name}=="spmi_haptics"`；
  本机设备名是 **`aw86927-haptics`**（`/sys/class/input/event2|event3`）⇒ **无人打标**，feedbackd 一个 fd 都不开。
- **判据（修前/修后）**：
  ```sh
  udevadm info /sys/class/input/event2 | grep -E 'FEEDBACKD_TYPE|TAGS'   # 修前：无 FEEDBACKD_TYPE
  pgrep -x feedbackd | xargs -I{} sudo ls -l /proc/{}/fd | grep -c event  # 修前：0
  ```
- **本机修法（已落）**：`/etc/udev/rules.d/99-elden-haptics.rules`
  `SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT}=="1", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"`
  → `udevadm control --reload-rules && udevadm trigger --subsystem-match=input --action=change`；修后 `FEEDBACKD_TYPE=vibra` + `TAGS=:uaccess:`，feedbackd 持有 `event2`/`event3`。

### ② 顺带两个 FF 细节（排障时踩到）

- `EVIOCSFF` 必须用**可写** fd（`O_RDONLY` 直接 `EINVAL`）；内核 7.3.6 的 `sizeof(struct ff_effect)` = **48**（新增 `ff_haptic_effect`）；
  `FF_HAPTIC` effect 上传仍 `EINVAL`（驱动侧遗留，不阻塞 rumble 路径：`ffrumble event2 200 0x8000` → `rumble ON id=0`）。

### ③ 按键音

- **现象**：`mobi.phosh.osk` 只有 `profile: full/quiet/silent` 等 6 键（**没有声音键**），触发时 `pactl list sink-inputs` 为 0 条。
- **根因**：`sound-theme-freedesktop 0.8-6~deb13u1` **包里没有 `button-pressed.oga`**（`dpkg -L … | grep -c button-pressed` = **0**）。
- **本机修法（已落）**：合成 30 ms 双频衰减脉冲（44100 Hz / Vorbis / 立体声 / 4565 B）装到 `/usr/share/sounds/freedesktop/stereo/button-pressed.oga`；
  判据 = `pw-play` 该文件时 `pactl list sink-inputs` 出现 `Sink Input #N`。

**可重放脚本**：`scripts/deploy-haptic-sound.sh`（`--check` 全绿即两条都在位）。
**指针**：`archive/20261219-reports-old/haptic-sound-fix-20261130.md`、`TASKS/dim/D18.md`。上游形态 = `gitlab.freedesktop.org/feedbackd/feedbackd`（无同类既有 issue，草稿在报告附录）。
