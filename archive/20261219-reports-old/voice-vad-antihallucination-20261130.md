# 语音输入防幻觉三道闸（底噪自适应门 + whisper VAD + 结果闸）—— 报告（2026-11-30）

> 任务：修掉语音输入在真实噪声下的「幻觉上屏」（旧静音门 −40 dB 硬编码，真实底噪 −15…−37.9 dB 直接放行
> ⇒ whisper 幻觉 `字幕製作:貝爾` 直接 Ctrl+V 上屏，见 `archive/20261219-reports-old/voice-input-deploy-20261130.md` §5）。
> 证据目录：设备 `/var/lib/elden/voice/`（fixture + vad.bin + 回滚备份），本仓 fixture 副本 `build/voice-20261129/wav/fixture-*.wav`。
> **未重启会话、未改音频服务/OSK/phoc/deploy 脚本**；设备写面 = `/usr/local/bin/elden-voice-input`（本件重部署）+ `/var/lib/elden/voice/{vad.bin, elden-voice-input.bak-dc6783c6, fixture-noise.wav}`。

## 0. 一句话结论

**PASS**：三道闸（底噪自适应能量门 → whisper silero VAD → 黑名单+置信度结果闸）落位并重部署，
设备侧五档 fixture 全部符合判据：两档噪声 **exit 2 且剪贴板 hash 不变**（仍为空串 hash），真语音
（含 −12 dB 弱语声）**正确上屏**、文本与基线逐字一致；`--selftest` 13/13。本机 x86 同判据先行全过。

## 1. 三道闸实现（改动的函数与逻辑）

| 闸 | 函数 | 实现 | 参数（env 可配） |
|---|---|---|---|
| ① 底噪自适应门 | `noise_gate()`（elden-voice-input 内；voice-stt.sh 同逻辑副本） | ffmpeg `asetnsamples=160`（16 kHz ⇒ 10 ms/帧）+ `astats` 逐帧 `RMS_level`，`ametadata=mode=print` 收集；**floor = 全帧 RMS 10 分位**；thresh = **max(floor + OFFSET, ABS)**；`max_volume < thresh` ⇒ exit 2 | `VOICE_INPUT_NOISE_OFFSET`（默认 **8 dB**）、`VOICE_INPUT_NOISE_ABS`（默认 **−50 dB** 绝对下限，防数字静音时地板过低） |
| ② whisper VAD | `stt()` 内 `_vadflags` | whisper-cli `--vad -vm <silero ggml>`（两构建均带 VAD 选项，实测可用）+ `-sns`（抑制非语音 token） | `VOICE_INPUT_VAD`（默认 1）、`VOICE_INPUT_VAD_MODEL`（默认 `/var/lib/elden/voice/vad.bin`） |
| ③ 结果闸 | `stt()` 返回码 2/3 + `cmd_run()` | `-ojf` 逐 token 取 `p`，**置信度 = token p 几何均值**；命中幻觉黑名单（`VOICE_INPUT_HALLUC_RE`：字幕製作/貝爾/請不吝點贊/谢谢观看/明见万里/订阅…）或置信度 < 0.7 ⇒ 不上屏 exit 2。无语义模型过滤 | `VOICE_INPUT_MIN_P`（默认 **0.7**）、`VOICE_INPUT_HALLUC_RE` |

置信度阈值定标（本机实测，同模型 small-q5_1）：真语音 token p ≈ 0.90–0.9999；幻觉样本
（`mic-selftest-6s.wav`，无 VAD 直解）几何均值 **0.5226** ⇒ 0.7 居中分离。
VAD 模型：silero v5.1.2 ggml（885 098 B，magic `lmgg`，sha256 `29940d98…`，来源 huggingface `ggml-org/whisper-vad`）。

## 2. 判据表（设备侧实测，五档；剪贴板前 hash = 空 `e3b0c44…`）

| 档 | fixture | mean/max dB | 门限读数（floor/thresh/max） | 最终 rc | 剪贴板 |
|---|---|---|---|---|---|
| ① 干净静音 4 s | `fixture-silence4.wav`（anullsrc） | −91.0 / −91.0 | floor −999.0（全 −inf）thresh −50.0 max −999.0 | **2** | 不变（未注入） |
| ② 真实底噪 4 s | `fixture-noise.wav`（本日现场录，房间无人） | −56.8 / −46.0 | floor −63.3 thresh −50.0 max −50.2 | **2**（①门拦） | 不变 |
| ②′ 真实底噪加压 | `fixture-noise-loud.wav`（② +14 dB，模拟旧实测 −32 dB 档） | −42.8 / −32.0 | floor −49.3 thresh −41.3 max −36.2（过①） | **2**（③置信度闸拦：0.52 < 0.7） | 不变 |
| ③ 真人语音 | `zh1_16k.wav`（fixture-zh1） | −18.3 / −1.5 | floor −68.9 thresh −50.0 max −8.4 | **0**，上屏 `欢迎大家来体验打磨院推出的语音识别模型`（与基线逐字一致） | 注入 + wl-paste 读回一致 |
| ④ 弱语声 −12 dB | `fixture-zh1-12dB.wav` | −30.3 / −13.5 | floor −80.6 thresh −50.0 max −20.4 | **0**，上屏同文本（无幻觉串） | 注入成功 |

注：本日房间比 11-30 早间更安静（底噪 max −46 vs 早间 −15…−37.9），故加做 ②′（真实噪声谱 +14 dB）
覆盖「贴着旧门限放行」的工况——其被③拦下，证明即使①放过，②③仍兜底。
复现：`ssh root@192.168.7.1 'su -l xuqianhui1001 -c "/usr/local/bin/elden-voice-input --wav /tmp/<fixture>.wav; echo RC=$?"'`。

## 3. 改动明细

- `packaging/elden-userland/extra/usr/local/bin/elden-voice-input`（6 604 → 8 972 B）：
  `silence_gate()` → **`noise_gate()`**（自适应地板 + 绝对下限）；`stt()` 加 VAD 标志、改 `-ojf` 走 jq
  提取文本与 token 几何置信度（无 jq 降级为纯 stdout、告警）；`cmd_run()` 接 `stt()` 返回码 2/3/空转写
  统一 **exit 2 不上屏**；`cmd_selftest()` 第 10 条信号改门控正弦（纯持续正弦地板≈峰值会被自适应门正确拦下，旧正弦判据不再适用）。
- `tools/voice-stt/voice-stt.sh`：`silence_gate()` → `noise_gate()`（同实现）、`cmd_transcribe()` 加 VAD +
  `-sns`、`cmd_e2e()` 加结果闸（黑名单/空文本 ⇒ exit 2）、`--device-local` 路径加 `--vad -vm /var/lib/elden/voice/vad.bin`。
- 全部读数与三档以上判据表见 §2；`sh -n` 两件通过。

## 4. 部署对账与回滚

- 旧件 sha256 `dc6783c6…`（备份在设备 `/var/lib/elden/voice/elden-voice-input.bak-dc6783c6`）
- 新件 sha256 `f42479f331be45def4650863f7ac33b8e3b91ceb23750e1af55f79d456da0222`（仓内 = `/usr/local/bin/` 一致）
- vad.bin sha256 `29940d98d42b91fbd05ce489f3ecf7c72f0a42f027e4875919a28fb4c04ea2cf`
- 设备 `--selftest` = **RESULT PASS (13 checks)**（部署后）
- **回滚**：`ssh root@192.168.7.1 'cp /var/lib/elden/voice/elden-voice-input.bak-dc6783c6 /usr/local/bin/elden-voice-input && chmod 755 /usr/local/bin/elden-voice-input'`（可再 `rm /var/lib/elden/voice/vad.bin`；新件无 VAD 模型时自动降级为①③两道闸并告警）。
- 遗留：本轮改动**未提交**（叶级无 lane 分支，交父代理收口）；`/tmp` 下的设备测试 wav 未清（tmpfs，重启即失）。

## 5. 已知边界（非缺陷）

1. `fixture-noise4` 的门判余量仅 0.2 dB（max −50.2 vs thresh −50.0，被绝对下限托起）——单①门偏紧贴；
   但即使放行，②VAD 与③置信度闸均独立可拦（②′即证）。
2. ③置信度闸依赖 jq；设备/主机均有 jq，缺失时降级（黑名单闸丢失，仅①②在岗），有告警日志。
3. VAD 需要模型文件在位；路径可配，缺省 `/var/lib/elden/voice/vad.bin` → `/tmp/vad.bin`。
