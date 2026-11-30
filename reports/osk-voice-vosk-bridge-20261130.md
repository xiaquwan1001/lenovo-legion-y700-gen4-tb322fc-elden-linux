# OSK 自带语音输入键接活（Stevia 0.59 → whisper.cpp 桥）—— lane 报告（2026-11-30）

> 任务：把 Stevia 0.59 **自带**的语音输入键（`pos-speech-input`）接到本机 whisper.cpp，用 fixture wav 验证，不需要人说话。
> 结论口径：**协议以源码为准**（`build/sync-stevia-20261129/src/pos-speech-input.c`），不按 vosk 文档臆测。
> 边界遵守：未改 stevia 二进制/源码、未改 phoc/Mesa、未改 TASKS/、未重启会话（只 `enable --now` 了一个**新** user unit）。

## 0. 一句话结论

**协议级 + Stevia 自身客户端代码级 PASS**：桥在 127.0.0.1:2700 扮演「伪 vosk server」，Stevia 自己的
`pos-speech-input.c`（上游 `tools/pos-speech-test` 二进制，直连 libpos.a）连上 → 推 PCM → **收到 `text` 信号
`got '欢迎大家来体验打模院推出的语音识别模型'`**。真 OSK 面板上的键**未点**（见 §5 为什么，非桥的问题）。

## 1. 从源码抄出的协议序列（逐行引用）

| 行号 | 源码 | 含义 |
|---|---|---|
| `:32` | `#define VOSK_SERVER_URL "http://127.0.0.1:2700"` | 客户端**主动连** `ws://127.0.0.1:2700`，无子协议、无鉴权 |
| `:33` | `#define SAMPLE_RATE "16000"` | 固定 16 kHz |
| `:34` | `#define VOSK_CHUNK_SIZE 4000` | 攒满 **4000 字节**才发一帧 |
| `:129` | `pulsesrc ! audioconvert ! audioresample ! audio/x-raw,format=S16LE,channels=1,rate=16000 ! appsink` | 音频格式 = **S16LE / 1 ch / 16 kHz 裸 PCM**，无包头 |
| `:106-109` | `if (self->buffer->len >= VOSK_CHUNK_SIZE && !silence) soup_websocket_connection_send_binary(...)` | 二进制帧 = 裸 PCM，4000 B = **125 ms** |
| `:270` | `vosk_websocket_send_text (self, "{ \"config\" : { \"sample_rate\" : 16000 } }")` | **连上后第一件事**：text 帧（一字不差，含空格） |
| `:183-189` | `if (json_object_has_member (obj, "partial")) … g_signal_emit (PARTIAL)` | 服务端 → `{"partial":"<str>"}` ⇒ 走 preedit |
| `:193-210` | `json_object_has_member (obj,"result")` → 逐项取 `word`/`start`/`end`，`g_strjoinv(" ", words)` | 服务端 → `{"result":[{"word":s,"start":f,"end":f},…]}` ⇒ 最终文本；**空数组 = 不上屏** |
| `:311` | `vosk_websocket_send_text (self, "{\"reset\" : 1}")` | 关闭语音输入时发 reset 收尾，**不发 close**，连接保持 |

消费端约束（决定「能不能上屏」，见 §5）：
- `src/pos-input-surface.c:2404-2415`：`on_speech_input_text` 里 `if (pos_input_surface_is_completion_mode(self) == FALSE) return;` ⇒ **只有 completion bar 模式才提交文本**（提交 = `pos_input_method_send_string(text)` + 再补一个空格）。
- `src/ui/completion-bar.ui:21-31`：麦克风按钮 = `win.speech-input` 的 GtkToggleButton，`visible` 绑 `PosCompletionBar:speech-input-visible`（`src/pos-input-surface.c:2553-2557`）⇒ 按钮只在 completion bar 里出现。

## 2. 产物

| 件 | 仓内路径 | sha256 |
|---|---|---|
| 桥 | `packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge` | `cacb7f9fed4f423e9db0f5d2e482d20038f444ebebc426dd27ff476ae32091a6` |
| user unit | `packaging/elden-userland/extra/usr/lib/systemd/user/elden-vosk-bridge.service` | `e26d4d04c327f51de4fc66fa5544f3191c134522acbd79e47b24d7d9a4020789` |
| 客户端测试（一次性，设备 /tmp） | `/tmp/vosk-client-test.py` | 复刻 §1 序列，见 §3 |
| 真键级测试（一次性，设备 /tmp） | `/tmp/real-key-test.sh` + `/tmp/pos-speech-test` | 上游 `tools/pos-speech-test`（aarch64，`_b-059/tools/`，`7b37703c…`） |

设备侧落位（两份 sha 与仓内逐字节一致，已核）：
`/usr/local/bin/elden-vosk-bridge`（755，`cacb7f9f…`）、`/usr/lib/systemd/user/elden-vosk-bridge.service`（644，`e26d4d04…`）。
-> `systemctl --user enable --now elden-vosk-bridge` ⇒ `Active: active (running)`，`ss -tnlp | grep 2700` = `python3 pid=599460 LISTEN 127.0.0.1:2700`。

桥的行为要点（都可 `--print-config` 复核）：
- 固定 16 kHz mono S16LE；按 **峰值 dBFS** 做 VAD（阈值 -40 dB，与 `elden-voice-input` 同口径），
  **静音尾 0.9 s 自动收段** 或 **收到 `{"reset":1}` 立即收段**（两种都测过）；段首回 `{"partial":""}`（客户端对空串直接 return，安全）。
- 落盘 → `whisper-cli -m <model> -l zh -nt -t 4 -f <wav>`（阈值以下不调用，回 `{"result":[]}`）。
- `--dry-run`（不调 whisper，只走协议）、`--selftest`（11 条）、`--print-config`。
- 单连接语义：第二条并发连接 `close(1013,"busy")`；断开后槽位释放可重连。

## 3. 自检与验证数字

| 测试 | 命令 | 结果 |
|---|---|---|
| 桥自检（主机 x86，python 3.14 / websockets 15.0.1） | `elden-vosk-bridge --selftest` | **RESULT PASS 11/11** |
| 桥自检（设备 aarch64，同一件） | 同上 | **RESULT PASS 11/11** |
| 协议客户端（设备，真 whisper） | `python3 /tmp/vosk-client-test.py` | `CLIENT-TEST PASS`：TX config → 177 494 B/35 帧 → reset；RX `partial ''` + **result 文本 = `欢迎大家来体验打磨院推出的语音识别模型`**；桥侧 `whisper 6.2-6.5 s`（5.55 s 音频，RTF≈1.15，与 11-30 lane 历史一致） |
| **真键级②：Stevia 自己的客户端代码** | `runuser -u xuqianhui1001 -- /tmp/real-key-test.sh`（pulse null-sink monitor 播 fixture，不改麦克风默认源，结束自动还原） | 桥：`连接建立 → 收到 config（一字不差）→ VAD 收段 6.63 s peak -1.5 dB → result`；客户端：**`got '欢迎大家来体验打模院推出的语音识别模型'`**（`text` 信号，`tools/pos-speech-test.c:on_text`） |
| 部署后同链路（systemd 单元拥有 2700） | 同上两条 | 均复现 PASS（journal: `connections=2 frames=164 bytes=714134 segments=4 texts=2 errors=0`） |

静音/错误帧判据（自检覆盖）：纯 0 音频 2 s ⇒ `{"result":[]}`（客户端不 emit text）；5 种脏 text 帧（非 JSON / 非对象 / 未知键 / 截断 JSON / 100 KB 长帧）+ 奇数长度二进制 + 空二进制帧 ⇒ 连接不崩、后续仍能出文本；并发第二连接 ⇒ `code=1013`。

## 4. 复现（三条命令）

```sh
# 1) 主机自检
packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge --selftest
# 2) 设备协议客户端（真 whisper，fixture 5.55 s）
ssh root@192.168.7.1 'runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
  python3 /tmp/vosk-client-test.py'   # 末行期望 CLIENT-TEST PASS ... =欢迎大家来体验…
# 3) Stevia 自身客户端代码（真键级②，不需要人说话）
ssh root@192.168.7.1 'runuser -u xuqianhui1001 -- /tmp/real-key-test.sh'  # 期望 got '欢迎大家…'
```

## 5. 「真键」验证到哪一步，为什么没到面板点击

**到「Stevia 自身 C 代码连上 2700 + 收到 text 信号」为止（级②）**，未做「点 OSK 面板上的麦克风按钮」（级③）。三条实测原因：

1. **GAction 不在 D-Bus 上**：`speech-input` 挂在 **widget 级** action group（`pos-input-surface.c:2482 gtk_widget_insert_action_group(..., "win", ...)`），
   `gdbus introspect --session --dest sm.puri.OSK0 /sm/puri/OSK0` 只有 `set_visible`（`src/pos-osk-dbus.c:105`）；
   `/sm/puri/osk` 节点为空、无 `org.gtk.Actions` ⇒ `gdbus call`/`busctl` **无处可发**（不是没查，是查了没有）。
2. **按钮在 completion bar 里**（§1 末尾）：`speech-input-visible` 只在 completion 模式可见，且 `on_speech_input_text`
   在非 completion 模式下**直接 return**（不提交）。⇒ 即便点到了按钮，靶子也必须是「completion bar 激活的输入框」。
3. **设备当前在锁屏**：`grim` 截图 = 「向上滑动以解锁」，进桌面要点/滑屏 = 用户动作，本轮边界内不做。

级② 的强度：`/tmp/pos-speech-test` 是**上游同一份源码**编译出的客户端（`tools/pos-speech-test.c` + `libpos.a` 里的同一个
`pos-speech-input.c`），它的 `text` 信号即 `pos-input-surface.c:2404` 消费的同一条信号。缺的只是「按钮到信号的这一段 GTK 装配」。

## 6. 回滚

```sh
# 设备侧
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user disable --now elden-vosk-bridge
rm -f /usr/lib/systemd/user/elden-vosk-bridge.service /usr/local/bin/elden-vosk-bridge
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 systemctl --user daemon-reload
rm -f /tmp/elden-vosk-bridge.log /tmp/vosk-client-test.py /tmp/real-key-test.sh /tmp/pos-speech-test /tmp/pos-speech-test.out
# 仓内
git rm --cached -r packaging/elden-userland/extra/usr/lib/systemd/user/elden-vosk-bridge.service  # 或直接删两件
```
无残留：pulse null-sink 模块已 `unload`、默认源已还原为 `alsa_input.platform-sound.HiFi__Mic__source`（实测 `pactl get-default-source`）。
`/var/lib/elden/voice/` 未新增文件（桥的临时 wav 走 `tempfile` 并在 finally 删）。

## 7. 后续（不在本轮白名单内）

- `scripts/deploy-desktop-shell.sh` 新节（幂等安装两件 + sha 比对 + 设备 `--selftest`）：本轮写入白名单只有 `extra/` 两路径与报告，**未改该脚本**。
- 级③（面板点键）：需在 completion 模式靶子上做 tap；可行路径 = 解锁后开一个 GTK 输入框 → grim 定位 completion bar 里
  `audio-input-microphone-symbolic` 图标 → `ydotool` 点击 → 看 journal 是否出现 `连接建立`。留给下一轮（需要用户放行解锁/点屏）。
- 中文 partial（边说边出字）：whisper 非流式，本桥只发 `{"partial":""}` 清 preedit；要真 partial 需 VAD 分块 + 每块转写，设备 RTF≈1.15 会打满 CPU，未做。
