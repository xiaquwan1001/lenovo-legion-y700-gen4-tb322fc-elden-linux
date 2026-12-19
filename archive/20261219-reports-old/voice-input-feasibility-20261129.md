# 输入法语音输入（voice → text）可行性与 PoC —— lane G 报告（2026-11-29）

> 仓内新主题（此前零记录）。类型 = 只读调研 + 主机侧交叉编 PoC + 设备只读自测。
> 未装任何 apt 包、未写设备系统目录、未改 `TASKS/`·`INDEX.md`、未投递任何上游件。
> 配套件：`tools/voice-stt/{voice-stt.sh,README.md}`；产物目录 `build/voice-20261129/`（`build` = 到 `~/elden-cache/build` 的软链 ⇒ 仓外，另 `/build` 已在 `.gitignore`）。

## 0. 一句话结论

**宿主 OSK 加语音键 = 唯一正解且上游已经做了**（stevia 0.59.0 `pos-speech-input.c`，底噪=vosk server）；
本机 0.46 树 0 命中 ⇒ 要么 backport（+GStreamer/libsoup 依赖），要么先走「独立 STT + 剪贴板粘贴」这条**已实测能出中文**的临时链路；
**droidloom 里用 Android Gboard 语音不可行**（IME 无头 = 恒 `onShowInputRequested() false`，语音面板属于 IME 窗口）；
引擎选型：**交叉编 PoC 用 whisper.cpp（25 s 编出 aarch64 件、GLIBC 2.38、中文 1 字错/20 字），产品化建议对齐上游用 vosk（模型 41.9 MB，是 whisper 的 1/4.5）**。

---

## 1. 三条通路现查

### 1a. Android 侧 IME 语音（Gboard / Google 语音）—— 判定：**不可行**

内容级证据（本机 `build/droidloom-52-src`，我逐行复核过）：

| # | 证据 | 位置 | 结论 |
|---|---|---|---|
| 1 | `/** No Android keyboard window: the host owns the input panel. */` | `android/framework/droidloom-ime/src/com/android/droidloom/ime/HostInputMethod.java:20` | IME **设计上无窗口** |
| 2 | `onEvaluateInputViewShown() { return false; }` | 同上 `:47` | 连 input view 都不评估 |
| 3 | `onShowInputRequested(int,boolean)` … `return false;` | 同上 `:48–59` | 恒拒显示 ⇒ IME 窗口（含语音面板）没有宿主 surface |
| 4 | 「It never draws an Android keyboard or requests fullscreen IME mode」 | `docs/contracts/text-input-v1.md`（Host text input） | 契约级承诺，不是当前 bug |
| 5 | 文本只走 `InputConnection`：`commit`→`connection.commitText()`、`preedit`→`setComposingText()` | `HostInputMethod.java:194–217`（`apply()`） | IME 只做**文本转交**，不做 UI |
| 6 | 本轮 `grep -n "T32" TASKS/NEXT.md` = **0 命中**（只有 T38/T43/T44/T55） | — | 「T32 既有结论」在台账里不存在；**等价结论在 T38**（见下） |

T38 的既有实测（`archive/20261219-reports-old/t38-keypad-rootcause-20261128.md`）：headless IME 下 `showSoftInput` 在 Android 侧 `onFailed`（恒 false）⇒ `start input restarting=true` ⇒ IMMS 收掉 IME ⇒ `droidloom-wayland` `disable()`。**同一根因**决定了「任何依赖 IME 窗口的语音 UI 都起不来」。

附带（不是否决项，但会二次拖住）：Gboard 语音还要求 GMS + Google app，本机 droidloom 无 GMS（`TASKS/ANDROID-COMPAT.md` 线未推进 GMS 登录）；`droidloom-audio` 的**麦克风侧反而是通的**（`allow_capture = !deny_capture && DROIDLOOM_AUDIO_CAPTURE != "0"`，audio policy 声明 `AUDIO_DEVICE_IN_BUILTIN_MIC`）——即「音频进 Android」不是瓶颈，「IME 画面板」才是。

> 判定：**不可行**（不是「没配好」）。唯一假设性出路 = 换 AOSP 镜像让 `onShowInputRequested` 走真值（`TASKS/NEXT.md` T38 残留已写明「根治需重编 AOSP 镜像 ⇒ 用户 2026-11-28 裁决需求下移」），代价与收益不成比例。

### 1b. 宿主 OSK 加「语音键」—— 判定：**成立，且上游 0.59 已实现（本机 0.46 没有）**

同口径关键词 `voice|speech|dictat|gstreamer|whisper|microphone|\bstt\b|vosk`，分两棵树实测：

| 树 | 命中数 | 说明 |
|---|---|---|
| 本机设备现役 **0.46.0** 源码（`/tmp/osks/phosh-osk-stub-0.46.0`） | **0** | （宽松 grep 会出 7 行，全是 `seMIColon`/`shortcut` 假命中；`src/` 无任何语音代码） |
| 上游 **stevia main**（`gitlab.gnome.org/World/Phosh/stevia`，HEAD `d78b8f3`） | **131** | 语音输入整套已合入 |

上游项目**已改名**：`World/Phosh/phosh-osk-stub` → **`World/Phosh/stevia`**（旧 URL 302 到登录页；`git ls-remote` 失败）。`NEWS` 头部逐字：

```
phosh-osk-stevia 0.59.0
-----------------------
Released November 2026
* Initial speech input support via vosk
```

关键件（stevia main，我均亲自 `grep -c`/`sed -n` 复核）：

| 文件 | 事实 |
|---|---|
| `src/pos-speech-input.c`（**503 行**） | `gst_parse_launch_full("pulsesrc name=mic ! …")` 录音（`:126`）；`soup_websocket_connection_send_binary/text` 上行（`:79`,`:109`）；`#define VOSK_SERVER_URL "http://127.0.0.1:2700"`（`:32`），`soup_session_websocket_connect_async`（`:293`） |
| `src/pos-input-surface.c` | GAction `speech-input`（`:2380`）、`self->speech_input = pos_speech_input_new()`（`:2464`）、`speech-input-visible`（`:2474`） |
| `src/pos-completion-bar.c` | 麦克风切换按钮（图标 `audio-input-microphone-symbolic`） |
| `tools/pos-speech-test.c` | 上游自带的独立测试工具 |

⇒ 上游的形态 = **OSK 内建麦克风键 → GStreamer pulsesrc 录音 → WebSocket 送本地 vosk-server（127.0.0.1:2700）→ 识别文本回填**。它对我们的两个场景**天然同时成立**（见 §1c 的落点分析）。

本机落地有两条代价路径：
- **backport**（推荐产品化）：把 `pos-speech-input.{c,h}` + 3 处接线搬到 0.46 系补丁链（现有 9 枚补丁，`patches-userland/zh-ime-rime-20261123/BUILD.md`），新增依赖 **GStreamer + libsoup3**（trixie 有包）与一个本地 STT server。风险：0.59→0.46 的 GAction/完成条 API 跨度较大，需一轮重编验证。
- **不重编的临时链路**：独立 STT 进程 + 剪贴板粘贴（§3、§4 已实测），今天就能「说话出字」。

### 1c. 独立 STT 进程 → 注入当前焦点 —— 设计 + 为什么它「最可行但要绕一步」

**关键协议事实（决定了设计形状）**：`zwp_text_input_v3` 是**每客户端**接口 —— 一个客户端只能为自己创建的 surface 收 `enter`/`commit` 事件，**第三方进程无法替别的客户端 `commit_string`**；而 `zwp_input_method_v2` 全 seat **只有一个持有者**，本机就是 `phosh-osk-stub`（抢槽会精确复现 `PITFALLS #716` 的双栈故障：`Input method unavailable` + layer surface `margin -200`）。
droidloom 侧的 IME 通道同理不对外开放：`docs/contracts/text-input-v1.md` 写明 socket 父目录 `0700`、只接受 Android system UID 1000、记录只在 IME 与 presenter 之间——**外部进程写不进去**（强行写还会破坏帧协议）。

所以「录音 → 本地 STT → 文本」之后真正的注入落点只有两个：

| 落点 | 机制 | 中文 | 宿主应用 | droidloom 内 Android 应用 |
|---|---|---|---|---|
| **A. 合成按键** | `ydotool type`（uinput）/ `wtype`（virtual-keyboard） | ❌ 只能 ASCII 键码 | ✅ 实测 | 取决于 droidloom 键路由（`#74`/`#75`、补丁 `0004`） |
| **B. 剪贴板粘贴** | `wl-copy` + `ydotool key ctrl+v` | ✅ 实测 | ✅ 实测 | 剪贴板桥在（`droidloom-wayland/src/clipboard/`「Clipboard synchronization for ordinary Wayland compositors and Android」）；**Ctrl+V 是否被 Android 应用接受未实测** |
| **C. commit_string** | 由 OSK（input-method 持有者）提交 | ✅ 天然 | ✅ | ✅ 走 droidloom text bridge → `InputConnection` |
| （D. 直写 droidloom IME socket） | — | — | — | ❌ 0700 + 鉴权 + 破坏协议 |

⇒ **最小可行链路（本 lane 已实测各段）= B**：
```
pw-record(16 kHz mono) → wav → whisper.cpp → 文本 → wl-copy --paste-once → ydotool key ctrl+v
```
⇒ **产品化正解 = C，且必须由 OSK 内建**（= §1b 的上游形态）。这也解释了「为什么 b 与 c 最终合流」：`commit_string` 一旦由 OSK 发出，droidloom 的 text bridge 会把它送进 Android 应用的 `InputConnection`（`HostInputMethod.apply()`），一处实现两个场景通吃。**不依赖 Android、离线、复用现有 text-input 通路**三条都满足。

---

## 2. 引擎选型（判据 = 交叉编可行性 / 中文效果 / 体积内存 / 许可证）

| 引擎 | aarch64 交叉编 | 中文效果（本机唯一实测样本） | 模型/内存（实测或官方头） | 许可证 | 上游一致性 |
|---|---|---|---|---|---|
| **whisper.cpp**（选用做 PoC） | ✅ **源码交叉编 25.2 s**，零三方依赖，产物 2 826 744 B | base **2 错/20 字**（大魔院/运营识别）、small-q5_1 **1 错/20 字**（打磨院） | base 147 951 465 B / RSS 283 MB；small-q5_1 190 085 487 B / RSS 472 MB | MIT（代码与权重） | 无 |
| sherpa-onnx（paraformer-zh-small） | ⚠️ 需先交叉编 onnxruntime（本轮未做，工时不可控） | 未实测 | 分发件 77 920 048 B（HEAD `content-length`） | Apache-2.0 | 无 |
| vosk（small-cn 0.22） | ⚠️ 源码编 = kaldi+openfst（重）；✅ 但有**官方预编 aarch64** 件 `vosk-linux-aarch64-0.3.45.zip` = 2 367 582 B | 未实测 | 模型 43 898 754 B（**最小**） | Apache-2.0 | ✅ **上游 stevia 选的就是 vosk** |

选择与理由：
- **PoC 用 whisper.cpp**：唯一能在本 lane 里**从源码**编出 aarch64 件并逐条过门禁的（25 s、零依赖、单二进制），且许可证最松。
- **产品化建议 vosk**：模型 41.9 MB（whisper small-q5_1 的 1/4.5）、内存占用远低于 whisper（472 MB RSS）、与上游 `pos-speech-input.c` 的 `127.0.0.1:2700` WebSocket 形态**直接兼容**（上游就是为 vosk-server 写的）。若坚持 whisper，则需给 OSK 接一个 whisper 的 HTTP/WS 薄壳——多一层自造件。
- 三个候选中，sherpa-onnx 中文潜力最好但**交叉编成本最高**，且我们没有任何设备侧跑分支撑，本轮不选。

### 2.1 交叉编实测（可复现命令与判据）

宿主无 `aarch64-linux-gnu-g++`（只有 gcc；硬边界 = 不装 apt 包）⇒ 改用 **clang 21 + trixie arm64 sysroot**（Ubuntu 自带交叉 glibc 是 **2.43 > 设备 2.41**，必须 `--sysroot` 指 trixie，否则产物在设备上跑不起来）。

```sh
W=$PWD/build/voice-20261129
# 源与模型（不入库；build 是仓外软链）
git clone --depth 1 https://github.com/ggml-org/whisper.cpp.git $W/src
curl -L -o $W/models/ggml-base.bin      https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
curl -L -o $W/models/ggml-small-q5_1.bin https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin
# x86 版（先跑通 wav→文本）
cmake -S $W/src -B $W/x86 -DCMAKE_BUILD_TYPE=Release -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON
cmake --build $W/x86 -j6
# aarch64 版（工具链文件 $W/arm64-clang-trixie.cmake：CMAKE_SYSROOT=/tmp/trixie-sysroot/root, target aarch64-linux-gnu）
build-slot take y700-elden:voice-stt --jobs 6
cmake -S $W/src -B $W/arm64 -DCMAKE_TOOLCHAIN_FILE=$W/arm64-clang-trixie.cmake -DCMAKE_BUILD_TYPE=Release \
      -DBUILD_SHARED_LIBS=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON \
      -DGGML_NATIVE=OFF -DGGML_CPU_ARM_ARCH=armv8.2-a+dotprod+fp16
cmake --build $W/arm64 -j6            # real 0m25.213s / user 0m48.725s
build-slot drop <id>
```

判据实测（全部自己复跑，非子代理转述）：

| 判据 | 命令 | 结果 |
|---|---|---|
| 产物是 aarch64 | `file arm64/bin/whisper-cli` | `ELF 64-bit LSB pie executable, ARM aarch64, dynamically linked, interpreter /lib/ld-linux-aarch64.so.1` |
| max GLIBC ≤ 2.41 | `aarch64-linux-gnu-objdump -T … \| grep -o 'GLIBC_[0-9.]*' \| sort -uV \| tail -1` | **GLIBC_2.38**（另有 GLIBCXX_3.4.32；设备 libstdc++ 来自 GCC 14 ⇒ ≥3.4.33，够） |
| NEEDED 对照 sysroot 缺失 | 逐条 `find /tmp/trixie-sysroot/root -name <lib>` | **missing=0**（`libm.so.6`/`libstdc++.so.6`/`libgcc_s.so.1`/`libc.so.6` 全在） |
| 设备侧同批 lib 在位 | `ls /usr/lib/aarch64-linux-gnu/{libc,libstdc++,libm,libgcc_s,libpthread}*` | 5/5 在位（设备 glibc `2.41-12+deb13u4`） |
| 体积/依赖清单 | `du -b` | 二进制 **2 826 744 B**；4 个动态库依赖；无其它三方依赖 |
| 产物真能跑（不写设备） | `qemu-aarch64 -L /tmp/trixie-sysroot/root arm64/bin/whisper-cli -m models/ggml-base.bin -l zh -f wav/zh1_16k.wav -nt` | **输出与 x86 逐字相同**（`欢迎大家来体验大魔院推出的运营识别模型`）；total 143.1 s（＝QEMU 模拟，**不是**设备性能） |
| ARM 加速是否生效 | cmake 探测日志 | `Have_DOTPROD - Success`、`Have_FP16_VECTOR_ARITHMETIC - Success` |

x86 侧速度/内存（5.55 s 中文音频，`/usr/bin/time`）：base **0.63 s / RSS 283 148 kB**；small-q5_1 **2.15 s / RSS 471 652 kB**（RTF ≈ 0.11 / 0.39）。设备侧 RTF **未测**（本 lane 不写设备）。

---

## 3. 注入通路验证（设备只读 + 已有工具自测）

设备 `192.168.7.1` 在线（kernel `7.3.1-debug-vk189-suspend-g4da9a8f69fc8-dirty`），当场焦点 = Firefox 地址栏（OSK 已弹出，`sm.puri.OSK0 Visible=true`）。全部命令包 `timeout -k 5`，注入后逐次 `grim` 截图核对，并已复原（字段清空、剪贴板 `wl-copy --clear`）。
截图证据（裁切原图，随报告入库）：`reports/artifacts/voice-stt-20261129/`（`1-ydotool-type-ydok.png`、`2-wtype-wt2.png`、`3-clipboard-paste-zh.png`）。

| # | 命令（设备侧，`XDG_RUNTIME_DIR=/run/user/1001`） | 结果 |
|---|---|---|
| 1 | `ydotool type ydok` | rc=0，**截图命中**：地址栏出现 `ydok` + Bing 补全「ydok · 使用Bing搜索」 |
| 2 | `ydotool key 14:1 14:0` ×4（KEY_BACKSPACE） | rc=0，字段清空（删掉 4 字） ⇒ 与 `T55`「`ydotool key 14:1 14:0` 仍删」一致 |
| 3 | `wtype wt2` / `wtype aa1` | rc=0，**两次均命中**（`wt2`、`aa1` 上屏）；**但本次第一次 `wtype wtok` rc=0 而屏上无字**（见 §3.1） |
| 4 | `echo -n 你好世界 \| wl-copy; ydotool key 29:1 47:1 47:0 29:0`（Ctrl+V） | **中文命中**：地址栏出现 `你好世界` ⇒ 中文注入唯一的实测可用路径 |
| 5 | `ydotool type` 中文 | 未测（`ydotool`/`wtype` 只发键码，原理上不可能出 CJK；未花时间证伪） |
| 6 | droidloom text-input 通路（第三方进程直 commit） | **不做**：协议层不可能（§1c），droidloom IME socket 0700+鉴权 |

场景矩阵（结论）：

| 场景 | 可用通路 |
|---|---|
| **宿主 OSK / 宿主应用**（Firefox、GTK、终端） | ✅ 剪贴板粘贴（实测）；✅ `ydotool`/`wtype`（ASCII）；✅ OSK 内建 `commit_string`（上游形态，未在本机实现） |
| **droidloom 内 Android 应用** | ⚠️ 剪贴板桥在（`droidloom-wayland/src/clipboard/`），但 **Ctrl+V 是否被 Android 应用接受未实测**；✅ 唯一可靠 = OSK `commit_string` → text bridge → `InputConnection`（`HostInputMethod.apply()`，已由 T55 的逐键上屏实测侧面证实）；❌ 外部进程直写 IME socket 不可行 |

### 3.1 两个新踩到的坑（本轮实测，建议入 PITFALLS 候选）

1. **`wl-copy` 默认 fork 常驻并继承 ssh 的 stdout ⇒ ssh 永远等不到 EOF**：本轮脚本卡住 30 min（父代理终止）。规避 = 文本先落设备 `/tmp` 文件 + `wl-copy --paste-once < file >/dev/null 2>&1`；且该文件**必须以目标用户身份创建**（root 写的 `/tmp` 文件在 sticky 目录下用户删不掉：实测 `rm: 不允许的操作`）。
2. **`wtype` 首调丢字**：同一会话内第一次 `wtype wtok` rc=0 无字，随后 2 次全中；疑为 virtual-keyboard keymap 上传竞态（未做会话级复现，**未定因**，故只作提示不作结论）。
3. （旁证）**静音段 whisper 幻觉**：设备自录 5.82 s 静音（`mean_volume -55.5 dB`）被转写成 `哦` ⇒ 整链必须加能量门（`max_volume < -40 dB` 判无语音）或 `--vad`。

---

## 4. 「说话 → 出字」端到端 PoC（可执行步骤 + 一次设备窗）

### 4.1 链路参数

| 项 | 值 |
|---|---|
| 录音设备 | 设备 PipeWire source `alsa_input.platform-sound.HiFi__Mic__source`（48 kHz s16 2ch；实测可直接 `pw-record` 取 16 kHz 单声道） |
| 采样率/格式 | **16 kHz / 单声道 / s16le**（whisper 要求），命令 `timeout 8 pw-record --rate 16000 --channels 1 --format s16 /tmp/u1.wav` |
| 模型路径 | `build/voice-20261129/models/ggml-small-q5_1.bin`（190 MB，中文优先）；对照 `ggml-base.bin` |
| 可执行件 | 主机：`build/voice-20261129/x86/bin/whisper-cli`；设备侧备选：`build/voice-20261129/arm64/bin/whisper-cli`（2.83 MB + 4 库） |
| 注入命令 | `wl-copy --paste-once < /tmp/voice-stt.txt >/dev/null 2>&1; ydotool key 29:1 47:1 47:0 29:0` |
| 一键脚本 | `tools/voice-stt/voice-stt.sh e2e 8`（录 → scp → ffmpeg 16k → 转写 → 注入） |

### 4.2 步骤（用户只需做一件事：**对着平板说一句话**）

1. **用户动作（唯一一次）**：在任意文本输入框（Firefox 地址栏 / 终端 / 备忘录）里点一下让光标在，然后**正常语速说一句中文**（建议 5–10 字，如「今天天气不错，帮我记一下」）。
2. 同时（或之后 8 s 内）主机执行：`tools/voice-stt/voice-stt.sh e2e 8`。
3. 脚本自动：`pw-record` 8 s → scp 回`build/voice-20261129/wav/e2e.wav` → `ffmpeg` 归一 → `whisper-cli -l zh` → 文本 → 设备剪贴板 + `Ctrl+V`。
4. 观察：文本是否落在步骤 1 的输入框里。

### 4.3 验收判据（全部可机读）

| 判据 | 通过线 |
|---|---|
| 录音非静音 | `ffmpeg -af volumedetect` 的 `max_volume > -30 dB` |
| 转写非空且非幻觉 | 输出字数 ≥ 3 且与实说句子**字错 ≤ 2/10 字**（人工判读一次） |
| 上屏 | 输入框内容 = 转写文本（`grim` 截图或 `uiautomator dump` 对照） |
| 无残留 | 结束后设备 `/tmp` 无 `voice-stt.txt`/`e2e.wav`；`wl-paste` = `Nothing is copied` |
| 不回归 | 宿主 OSK 仍能弹（`busctl get-property sm.puri.OSK0 … Visible`）、`ime-single-stack.sh --check` FAIL=0 |

### 4.4 回滚

零持久改动：设备只写 `/tmp`；不装包、不改 systemd/配置/内核；主机只写仓外 `build/voice-20261129/`。回滚 = `rm -rf build/voice-20261129`（脚本本身在 `tools/voice-stt/`，纯文本可留）。

### 4.5 后续（不在本 lane 范围，交父代理排期）

1. **ask 上游对齐**：把 stevia 0.59 的 `pos-speech-input.c` backport 到本机 0.46 补丁链（需 GStreamer + libsoup3 + 一个本地 STT server）——这一步做完，「droidloom 内 Android 应用也能语音输入」自动成立（`commit_string` → text bridge）。
2. **引擎替换**：若要体积/内存，把本地 STT server 换成 vosk small-cn（41.9 MB，与上游 `127.0.0.1:2700` 形态原生兼容）。
3. **两个 PITFALLS 候选**（§3.1 的 `wl-copy` 管道死锁、`wtype` 首调丢字）由父代理定编号。

---

## 5. 诚实边界（没做到的，逐条）

1. **「真人说一句 → 出字」整链未跑**：本 lane 硬边界是设备只读 + 已有工具自测，没有真人语音输入。已验证的是**各段**：设备麦克风录音（5.82 s，16 kHz 单声道，186 354 B）、主机转写（中文 1 字错/20 字）、设备中文粘贴上屏（`你好世界`）。缺的只是把三段接起来的那一次。
2. **设备侧 RTF/内存未测**：aarch64 件只在 QEMU 里跑通（143 s / 5.55 s 音频 = 模拟值，**不可当性能**）。真值需一次设备窗（把 2.83 MB 件 + 模型放 `/tmp` 跑一遍）。
3. **droidloom 内 Android 应用的粘贴/`Ctrl+V` 未实测**：剪贴板桥的文件线索在（`clipboard/mod.rs` 头注释 + `Droidloom clipboard: Android connected` 日志串），但「Android 应用是否吃 Ctrl+V」需要真手指聚焦 + 用户在场。
4. **sherpa-onnx 与 vosk 未做中文实测**：只核实了分发体积（77 920 048 B / 43 898 754 B）与预编件存在（`vosk-linux-aarch64-0.3.45.zip` 2 367 582 B，HTTP 200）。选型里「中文效果」一项对它们是**空白**，不是「更差」。
5. **`wtype` 首调丢字未定因**：只观察到 1 次，未做会话级复现；写进报告是提示，不是结论。
6. **上游 URL 已变更**：`World/Phosh/phosh-osk-stub` 302 到登录页，canonical 为 `World/Phosh/stevia`；本报告引用上游一律用 stevia。
