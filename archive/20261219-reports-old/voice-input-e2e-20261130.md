# 语音输入端到端（无人验证）+ 设备侧一键入口 —— lane 报告（2026-11-30）

> 任务：把语音输入链做成「可无人验证的端到端」（fixture wav，不需要真人说话）+ 设备侧一键入口。
> 配套：`tools/voice-stt/voice-stt.sh`（本轮增强）、`archive/20261219-reports-old/voice-input-feasibility-20261129.md`（链路判定）。
> 设备侧只写了 `/tmp`；未重启会话、未改音频服务、未动 phosh/OSK 二进制、未改 TASKS/。

## 0. 一句话结论

**整链 PASS（无人）**：fixture wav → 静音门 → 设备本地 aarch64 whisper-cli（6.3 s / 5.5 s 音频，RTF≈1.15）
→ `wl-copy` → `wl-paste` 读回**逐字一致**；真注入（Ctrl+V）同批实测 rc=0。
两个**实测新事实**更正了 11-29 报告的假设：①本机 wl-clipboard 2.2.1 的 `--paste-once` 是坏的；
②`su -l` 登录环境给 `WAYLAND_DISPLAY=wayland-1`，实际 socket 是 `wayland-0`。

## 1. 新增能力（tools/voice-stt/voice-stt.sh）

| 能力 | 用法 | 实测 |
|---|---|---|
| fixture 直跑（跳录音） | `voice-stt.sh e2e --wav <file> [--dry-run]` | PASS（§2） |
| 设备本地 STT | `… e2e --wav <f> --device-local` | PASS（§2；推 cli+模型+wav 到 /tmp，设备跑 aarch64 whisper-cli） |
| 静音幻觉门 | 任何进 STT 的 wav 先过 `ffmpeg volumedetect`，`max_volume < -40 dB`（`VOICE_STT_SILENCE_DB` 可调）⇒ **exit 2、不转写、不上屏** | 静音 wav（-91 dB）⇒ exit 2；fixture（-1.5 dB）⇒ 放行 |
| 剪贴板无人读回 | `voice-stt.sh clipboard-verify <文本>`；`e2e` 尾部自动执行 | 读回与转写**逐字一致**（§2） |
| 三段耗时 | 每轮打印 `TIMING ms: STT= XFER= INJECT=` | §2 |

原录音路径（`device-record` / 默认 `e2e [秒]`）不变。

## 2. 无人端到端实测（fixture，无真人说话）

- fixture：仓库既有 `build/voice-20261129/wav/zh1_16k.wav`（5.5 s 中文，`espeak-ng` 主机未装，不现装）。
  期望文本（11-29 报告人工判读）：`欢迎大家来体验大魔院推出的运营识别模型`
  本次转写（small-q5_1）：`欢迎大家来体验打磨院推出的语音识别模型`
  → **字差 4/20**（打磨院↔大魔院、语音↔运营，同音字级），与 11-29「1 字错/20 字」量级一致，判可接受。
- 主机 x86 STT：`STT=3097 ms`（RTF 0.56）。
- 设备本地（--device-local，三次重复稳定）：
  **STT=6.28–6.37 s / XFER=5.55–5.60 s（含 190 MB 模型+2.8 MB cli，≈270 Mbps USB）/ INJECT=0.67–0.73 s**
  设备 RTF ≈ 6.3/5.5 = **1.15**（8 核 small-q5_1；比 QEMU 模拟值 143 s 快 ~23×，首次真机数字）。
- 读回判据：`CLIPBOARD OK: [欢迎大家来体验打磨院推出的语音识别模型]` ⇒ `E2E VERIFY: PASS`。
- 真注入：INJECT≈0.7 s rc=0（沿用 11-29 已实测的 Ctrl+V 通路）。

### 两个实测更正（推翻 11-29 的假设）

1. **`wl-copy --paste-once` 在本机（wl-clipboard 2.2.1）立即退出且不服务任何 paste**（fork/`--foreground`/
   后台均复现；普通 `wl-copy` fork 常驻工作正常，stdout 重定向后 ssh 能正常等到 EOF）。
   ⇒ 脚本已改用普通 `wl-copy`；验证完以 `wl-copy --clear` 收尾。11-29 报告「必须 --paste-once」的结论在本机不成立。
2. **`su -l` 登录环境 `WAYLAND_DISPLAY=wayland-1`，实际 socket `wayland-0`** ⇒ 不显式覆盖则 wl-copy/wl-paste
   连不上（表现为 "Nothing is copied"）。脚本统一 `WAYLAND_DISPLAY=${VOICE_STT_WL:-wayland-0}`。

## 3. 静音门判据读数

| 样本 | max_volume | 结果 |
|---|---|---|
| 4 s 纯静音（ffmpeg anullsrc） | **-91.0 dB** | **exit 2**，打印 `SILENT … ⇒ 不转写、不上屏`，未注入（设备侧同判 exit 2） |
| fixture（真语音） | -1.5 dB | 放行，正常转写注入 |
| 阈值 | `VOICE_STT_SILENCE_DB`，默认 -40 dB（11-29 实测自录静音 -55.5 dB 会被幻觉成「哦」，被本门拦住） | |

## 4. 设备侧一键入口件

| 件 | sha256（前 8 位） | 说明 |
|---|---|---|
| `packaging/elden-userland/extra/usr/local/bin/elden-voice-input` | `a92a18a9` | POSIX sh；`--selftest` **13 条全绿**（设备实测 13/13）、`--dry-run`、`--wav`、`--seconds`、`--clear`；退出码 0/1/2（2=静音不上屏） |
| `packaging/elden-userland/extra/usr/share/applications/elden-voice-input.desktop` | `5d264476` | 应用网格入口；`desktop-file-validate` 通过 |
| `tools/voice-stt/voice-stt.sh` | `d45280f9` | 本轮增强 |
| `scripts/deploy-desktop-shell.sh` | 新增 §22 | 判据：两件 sha 与仓内一致 + .desktop validate + **设备上 `--selftest` 绿**；`--check` 模式已实测（未部署时报 4 MISS，符合预期） |

设备上验证（件暂放 `/tmp/elden-voice-input`，sha 与仓内一致）：
`--selftest` 13/13 PASS；`--wav /tmp/voice-stt-fixture.wav --dry-run` 过门并出文本；`--wav /tmp/sil.wav` exit 2。
**未执行正式部署**（写 `/usr/local` 超出本轮设备边界）⇒ 正式落位 = 跑 `deploy-desktop-shell.sh`（真跑模式），
其 §22 会安装两件并跑 selftest。测试副本 `/tmp/elden-voice-input`、`/tmp/voice-{whisper-cli,model.bin,voice-stt-fixture.wav}`
留在设备 /tmp 供下一轮使用（重启即消失，无需清理）。

## 5. 回滚

- 仓内改动均为新增/追加，`git checkout -- tools/voice-stt/voice-stt.sh scripts/deploy-desktop-shell.sh`
  + 删除 `packaging/elden-userland/extra/usr/local/bin/elden-voice-input` 与 `extra/usr/share/applications/elden-voice-input.desktop` 即回到本轮前。
- 设备侧零持久改动（全在 /tmp）；`deploy-desktop-shell.sh` 正式部署后的回滚 = `rm /usr/local/bin/elden-voice-input /usr/share/applications/elden-voice-input.desktop && update-desktop-database /usr/share/applications`。

## 6. 残余边界

1. **droidloom 内 Android 应用的 Ctrl+V 仍未实测**（11-29 已列，需真人聚焦）；本链对宿主 GTK/Firefox 已两轮实测。
2. 设备 RTF 1.15（small-q5_1）意味着 6 s 录音约 7 s 等待；要更快可换 base 模型（主机 RTF 0.11）或后续 vosk。
3. fixture 是 TTS 合成腔的既有样本，非真人；「真人一句 → 上屏」仍待一次用户在场验证（判据同 11-29 §4.3）。
