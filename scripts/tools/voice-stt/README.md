# tools/voice-stt — 语音输入 PoC（录音 → 本地 STT → 注入当前焦点）

> 配套报告：`archive/20261219-reports-old/voice-input-feasibility-20261129.md`（通路判定 / 引擎选型 / 实测数字 / 诚实边界）
> 状态（2026-11-29）：链路**各段单独实测通过**；「一句真人话 → 上屏」的整链**尚未跑**（缺一次用户说话）。

## 1. 链路

```
设备麦克风 (PipeWire: alsa_input.platform-sound.HiFi__Mic__source)
   │  pw-record --rate 16000 --channels 1 --format s16   （6 s 实测 186 354 B ≈ 5.82 s）
   ▼
/tmp/<name>.wav ──scp──► 主机 build/voice-20261129/wav/<name>.wav
   ▼  ffmpeg -ar 16000 -ac 1
whisper.cpp（主机 x86 快跑 / aarch64 件 arm64/bin/whisper-cli）
   ▼  文本
设备：wl-copy --paste-once < /tmp/voice-stt.txt ; ydotool key 29:1 47:1 47:0 29:0   （Ctrl+V）
   ▼
当前焦点（宿主 GTK/Firefox 实测通过；droidloom 内 Android 应用未实测）
```

**为什么注入用「剪贴板 + Ctrl+V」而不是 `commit_string`**：`zwp_text_input_v3` 是**每客户端**协议，
第三方进程只能对自己创建的 surface 收事件，无法替别的客户端 commit；而 `zwp_input_method_v2`
全 seat 只有一个持有者（= `phosh-osk-stub`，抢槽会复现 `PITFALLS #716` 的双栈故障）。
所以「外部 STT 进程 → 任意焦点」只有两条合法落点：**合成按键**（wtype/ydotool，但出不了中文）
或**剪贴板粘贴**（本目录采用）。要真正走 `commit_string`，必须把语音做进 OSK 本身
——那正是上游 stevia 0.59 的 `src/pos-speech-input.c` 做法（见报告 §2b）。

## 2. 用法

```sh
# 0) 前提：build/voice-20261129 下已有 whisper.cpp 源树 + 模型（不入库，/build 已 gitignore）
#    src/ = ggml-org/whisper.cpp；models/ggml-small-q5_1.bin (190 MB) / ggml-base.bin (148 MB)

# 1) 主机 x86 版（一次性）
cmake -S build/voice-20261129/src -B build/voice-20261129/x86 -DCMAKE_BUILD_TYPE=Release \
      -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON && cmake --build build/voice-20261129/x86 -j6

# 2) aarch64 版（25 s 编完；工具链文件 arm64-clang-trixie.cmake 见报告 §3）
build-slot take y700-elden:voice-stt --jobs 6
tools/voice-stt/voice-stt.sh build
build-slot drop <take 返回的 id>

# 3) 各段
tools/voice-stt/voice-stt.sh transcribe build/voice-20261129/wav/zh1_16k.wav   # 主机：wav → 文本
tools/voice-stt/voice-stt.sh device-record 6                                   # 设备：录 6 s 并拉回
tools/voice-stt/voice-stt.sh inject "你好世界" --dry-run                        # 只打印不注入
tools/voice-stt/voice-stt.sh inject "你好世界"                                  # 注入当前焦点
tools/voice-stt/voice-stt.sh e2e 8                                             # 整链（需真人说一句）
```

## 3. 三个必须知道的坑（本轮实测踩到）

1. **`wl-copy` 默认 fork 常驻并继承 ssh 的 stdout ⇒ ssh 永远等不到 EOF**（本轮实测卡住 30 min，
   由父代理终止）。规避：文本先落设备 `/tmp` 文件，`wl-copy --paste-once < file >/dev/null 2>&1`，
   且该文件必须**以目标用户身份创建**（root 写的 `/tmp` 文件在 sticky 目录下用户删不掉：实测
   `rm: 不允许的操作`）。
2. **`wtype` 首调丢字**：本次第一次 `wtype wtok` rc=0 但屏幕无字，紧接着的 `wtype`（`wt2`/`aa1`）全部成功；
   疑为 virtual-keyboard keymap 上传竞态（未做会话级复现，未定因）。若要用 wtype，先发一个字符「预热」。
3. **静音段 whisper 会幻觉**（录 5.82 s 无语音 → 输出 `哦`）。整链必须加能量门（`ffmpeg volumedetect`
   的 `max_volume < -40 dB` 直接判「无语音」）或 whisper 自带 VAD（`--vad`），否则会把幻听粘进输入框。

## 4. 回滚

无持久改动：设备侧只写 `/tmp`（`e2e` 结束会 `rm`）、不改任何 systemd/配置/包；主机侧只在
`build/voice-20261129/`（gitignore）里放源树、模型与两套产物。回滚 = `rm -rf build/voice-20261129`。
