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

**指针**：`reports/osk-voice-vosk-bridge-20261130.md`、`TASKS/next/T58.md`。
