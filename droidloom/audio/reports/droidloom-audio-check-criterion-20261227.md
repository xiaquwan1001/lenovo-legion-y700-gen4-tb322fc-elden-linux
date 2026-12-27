# droidloom check-audio-output 判据收紧（2026-12-27，主机侧）

任务：`t-20261226-47d19c`。来源：`droidloom/external/projects/armlinux-droidloom/reports/droidloom-67-redeploy-20261220.md` §15.1 / `droidloom-67-audio-pcm-20261220.md` §6。
脚本：`droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh`（+ 同目录 README）。

## 改动

- 单文件默认 `--min-rms`：**100 → 300 LSB**（≈ -40.8 dBFS），依据 = 干净底噪臂实测 B2=113.52 / B3=77.70 / B4=86.13，旧阈值 100 会让 B2 假 PASS；起播臂 A3=970.16 / A2=2416.42 仍留 3.2×以上余量。
- 新增成对 A/B 判据：`--pcm A --baseline B [--min-ratio 5]`，要求 `rms_A ≥ min_rms` **且** `rms_A ≥ ratio × rms_B`；报告 §6 建议的成对口径落地。
- 显式 `--min-rms N` 仍可覆盖默认；`--selftest` 扩到 8 条（新增 B2-like 本底必红、成对正控/反控）。

## 离线复跑读数

命令：`sh droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh --selftest` → `ok=8 bad=0` rc=0。

真实 12-20 录音（`droidloom/external/projects/armlinux-droidloom/reports/artifacts/droidloom-audio-pcm-20261220/raw/*.raw.gz`，解到 /tmp）默认阈值 300：

| 臂 | rms | 单文件 rc | 成对判据（A vs B） |
|---|---|---|---|
| B2 | 113.52 | **FAIL(1)** | B2 vs B3：ratio 1.46× < 5 ⇒ **FAIL(1)** |
| B3 | 77.70 | **FAIL(1)** | — |
| B4 | 86.13 | **FAIL(1)** | — |
| A3 | 970.16 | **PASS(0)** | A3 vs B3：ratio 12.49× ⇒ **PASS(0)** |
| A2 | 2416.42 | **PASS(0)** | A2 vs B2：ratio 21.29× ⇒ **PASS(0)** |
| pcm1 | 574.59 | **PASS(0)** | — |

## 边界

- 纯主机侧离线改动；未上机、未改动 raw/报告原始读数。
- 成对判据需同窗口采集 A/B 两臂；单文件默认 300 已能挡住当前本底，但仍建议按报告 §6 配合 node state / 时间局部性判读。
