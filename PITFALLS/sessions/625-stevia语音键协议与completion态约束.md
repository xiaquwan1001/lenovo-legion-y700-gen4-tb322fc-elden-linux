## #793 Stevia 0.59 的语音键：协议要照源码抄，且**文本只在 completion bar 模式才提交**

**日期**：2026-11-30（T58 lane 逐行读源码 + 用上游自带客户端验证，父代理复核）

### 协议（`build/sync-stevia-20261129/src/pos-speech-input.c`，逐行）

| 行 | 事实 |
|---|---|
| `:32` | 客户端**主动连** `ws://127.0.0.1:2700`，无子协议、无鉴权 |
| `:33-34` | 固定 16 kHz；攒满 **4000 B** 发一帧 |
| `:129` | 音频 = `S16LE / 1ch / 16 kHz` **裸 PCM**（无包头） |
| `:270` | 连上后第一帧 text：`{ "config" : { "sample_rate" : 16000 } }`（含空格，一字不差） |
| `:183-189` | 服务端 `{"partial":"…"}` ⇒ 走 preedit |
| `:193-210` | 服务端 `{"result":[{"word","start","end"},…]}` ⇒ `g_strjoinv(" ", words)` 成最终文本；**空数组 = 不上屏** |
| `:311` | 关闭语音时发 `{"reset":1}`，**不发 close** |

### 消费端约束（决定「能不能上屏」）

- `src/pos-input-surface.c:2404-2415`：`on_speech_input_text` 里 **`if (!pos_input_surface_is_completion_mode(self)) return;`** ⇒
  **只有 completion bar 模式下才会 `pos_input_method_send_string(text)`**；普通 OSK 键盘形态下收到 text 也会被丢弃。
- `src/ui/completion-bar.ui:21-31` + `pos-input-surface.c:2553-2557`：麦克风按钮是 completion bar 里的 `GtkToggleButton`，
  `visible` 绑 `PosCompletionBar:speech-input-visible` ⇒ **按钮只在 completion bar 出现**。
- ⇒ 想「点 OSK 的语音键就出字」，靶子必须是**处于 completion 模式的输入框**，不是任意文本框。

### 本机实现

桥 = `packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge`（python，扮演伪 vosk server，后端 whisper-cli）+ `usr/lib/systemd/user/elden-vosk-bridge.service`；
验证到「Stevia 自己的客户端代码（上游 `tools/pos-speech-test`）连上 2700 → 收到 `text` 信号 `got '欢迎大家来体验打模院推出的语音识别模型'`」；
**面板按钮点击未做**（缺 completion 模式靶子 + 需真人/解锁会话），whisper 非流式 ⇒ 本桥只发空 `partial`。

**指针**：`archive/20261219-reports-old/osk-voice-vosk-bridge-20261130.md`、`TASKS/next/T58.md`。

---

## 附：`#791` 的 udev 规则只是 trixie 的 workaround（2026-11-30 父代理核实）

- Debian **sid `feedbackd 0.8.11-1`** 的 `data/72-feedbackd.rules` **已含** `ATTRS{name}=="aw86927-haptics"`（父代理从
  `sources.debian.org/data/main/f/feedbackd/0.8.11-1/data/72-feedbackd.rules` 取原文，`grep -c aw86927` = 1）；
  trixie 在役 `0.8.2-1` 的 `data/90-feedbackd.rules` = **0 命中**（只覆盖 `platform-vibrator` 与 `drv2624:haptics`）。
- ⇒ `/etc/udev/rules.d/99-elden-haptics.rules` 属**本机 workaround**；设备升到 feedbackd ≥0.8.5 后应删除并复核
  `udevadm info /sys/class/input/event2 | grep FEEDBACKD_TYPE` 仍为 `vibra`（那时由 `72-feedbackd.rules` 提供）。
- Debian 无 trixie-backports 版本（`sources.debian.org` 现查：`trixie 0.8.2-1` / `forky,sid 0.8.11-1`）。

### ★2026-11-30 已落地：workaround 退役

设备上把 `feedbackd`/`feedbackd-common` 从 trixie `0.8.2-1` 升到 sid `0.8.11-1`（依赖模拟 0 卸载，件已备份
`/root/feedbackd-backup-20261130/`），然后 **删掉 `/etc/udev/rules.d/99-elden-haptics.rules`**：
`udevadm info /sys/class/input/event2` 仍给 `FEEDBACKD_TYPE=vibra` + `TAGS=:uaccess:`（由包内
`/usr/lib/udev/rules.d/72-feedbackd.rules` 提供），feedbackd 仍持有 event2/event3，`ffrumble /dev/input/event2 200 0x8000`
= `rumble ON id=0`、`fbcli -E button-pressed` 无报错。`scripts/deploy-haptic-sound.sh` 已改成「设备包内规则命中即 SKIP 并删本机件」。
全账 = `archive/20261219-reports-old/feedbackd-0811-upgrade-20261130.md`。
