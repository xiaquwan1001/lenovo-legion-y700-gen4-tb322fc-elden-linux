# 语音模型按设备实测换件：终稿 small-q8_0（快 2.1×）、partial base-q8_0（单次 0.6 s）（2026-11-30）

> 设备 `ssh elden`，`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`nproc` = 8。
> 前置：`archive/20261219-reports-old/voice-models-bench-20261130.md`（主机侧 bench + k 因子换算）、`archive/20261219-reports-old/voice-bridge-partial-device-20261130.md`（partial 上机与并发塌陷）。
> **本报告的要点 = 主机排名与设备排名不一致**，因此换件必须设备实测。

## §0 一页结论

| 用途 | 件 | 设备单次 total（-t 8，3–5 次） | 文本（与参考句比对） |
|---|---|---|---|
| **终稿（已换）** | `small-q8_0`（264 MB） | **1597 / 1646 / 1672 / 1670 / 1691 ms** | `欢迎大家来体验打磨院推出的语音识别模型`（**逐字对**） |
| 终稿（原） | `small-q5_1`（190 MB，原 `model.bin`） | **3598 ms**（同窗口对照） | `…打墨院…`（错 1 字） |
| **partial（已换）** | `base-q8_0`（82 MB），5 s 前缀 | **577 / 597 / 608 ms** | `…打摩院…`（partial 级，preedit 用） |
| partial（原） | `base-q5_1`（60 MB），5 s 前缀 | **900 / 963 / 960 ms** | `…打莫远…`（更差） |
| 参考 | `small-q8_0` 同一 5 s 前缀 | 1669 / 1726 / 1689 ms | `…打磨院…`（**前缀截短不会更快**：encode 与长度无关） |

**主机 vs 设备（同一 q8_0/q5_1 对比）**：主机 q8_0 只比 q5_1 快 **25%**（1079 vs 1298 ms），设备快 **2.1×**（1670 vs 3598 ms）
⇒ 原因是 **q8_0 走 int8 dot-product**（设备 `system_info` 有 `DOTPROD = 1`），q5_1 的反量化在 ARM 上明显更贵。
**结论：模型选型只看设备数，主机 bench 只能用来筛掉明显更慢的件。**

**端到端现态（live service、真实 125 ms/帧推流、5.55 s 语音）**：3 个 partial + 终稿
`result` 在 **7.26 / 7.32 / 7.33 s** 到达（= 说完话后 **≈1.6 s**；换件前 8.95 s / ≈3.3 s）。
`partial_sent` 每段 3 个、`errors=0`；每段 1 个 `partial_cancelled` = reset 时把在飞的那次 kill（预期）。

## §1 落地（user unit）

`packaging/elden-userland/extra/usr/lib/systemd/user/elden-vosk-bridge.service`：

```
Environment=ELDEN_VOSK_PARTIAL=1
Environment=ELDEN_VOSK_PARTIAL_MODEL=/var/lib/elden/voice/base-q8_0.bin
Environment=ELDEN_VOSK_MODEL=/var/lib/elden/voice/small-q8_0.bin
Environment=ELDEN_VOSK_PARTIAL_INTERVAL=1.2
```

设备侧件：`/var/lib/elden/voice/{small-q8_0.bin,base-q8_0.bin}`（新增）、`base-q5_1.bin`（保留作对照）、
`model.bin` **未动**（回退件）。回退一条命令：
`sudo sed -i '/ELDEN_VOSK_MODEL=/d;/ELDEN_VOSK_PARTIAL_INTERVAL=/d' /usr/lib/systemd/user/elden-vosk-bridge.service && systemctl --user daemon-reload && systemctl --user restart elden-vosk-bridge`。

## §2 原始读数

```bash
# 终稿（5 次）
ssh elden 'for i in 1 2 3 4 5; do /var/lib/elden/voice/whisper-cli -m /var/lib/elden/voice/small-q8_0.bin \
  -f /var/lib/elden/voice/fixture-zh1.wav -l zh -t 8 | grep "total time"; done'
#  1597.44 / 1645.58 / 1722.73 / 1669.74 / 1691.13 ms
# 对照 q5_1 = 3598.46 ms
# partial 前缀（5 s 截取到 /tmp/prefix5.wav）
#  base-q5_1: 899.70 / 962.68 / 959.53 ms
#  base-q8_0: 576.58 / 596.68 / 607.71 ms
# 端到端（live）
ssh elden 'for i in 1 2 3; do python3 /tmp/wscli2700.py | tail -1; done'
#  ELF 7.255 / 7.316 / 7.332 result [...]
# 内存余量：available 11895 MB（264 MB 模型无压力）
```

## §3 诚实边界

- 单句 fixture（5.55 s）上的字级差异（`打磨院` vs `打墨院`）**不足以证明 CER**；lane 的主机 CER（q8_0 1/19、q5_1 2/19）只作旁证。真实中文准确率仍要真人多句口述（已延后项）。
- partial 文本仍是 base 级（`打摩院`）——preedit 会被终稿替换；观感是否可接受需真人确认。
- 长段（30 s 上限）下 q8_0 的 decode 会随长度增长（encode 固定）；本报告只测 5.5 s 与 5 s 前缀。
- 设备实测只在 vk199 内核 + 当前固件上做；换内核/换 SoC 要重测（`DOTPROD` 是有无 SIMD 路径的关键）。
