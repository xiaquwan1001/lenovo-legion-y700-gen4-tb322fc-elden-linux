# 语音桥线程 4→8：端侧 STT 6.4 s → 3.5 s（−44%），已上机（2026-11-30）

> 来源：T58 lane `archive/20261219-reports-old/t58-voice-rtf-partial-20261130.md` 的主机侧预测（small-q5_1-t8 端侧 3.94–4.31 s）；
> 本报告是**父代理上机实测 + 落地**，判据全部是设备原始输出。
> 设备 = `ssh elden`，`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk199），`nproc` = **8**。

## §0 一页结论

| 项 | 改前 | 改后 | 判据 |
|---|---|---|---|
| whisper.cpp 端侧 `total time`（fixture-zh1 5.5 s） | 6375 / 6476 / 6492 ms（`-t 4`） | **3434 / 3620 / 3682 ms**（`-t 8`） | 设备上 `whisper-cli … -t {4,8}` 各 3 次，`whisper_print_timings: total time` |
| 端侧 RTF | 1.15 | **0.62–0.66** | total ÷ 5.547 s 音频 |
| 桥端点到端（WS 推 5.5 s PCM + 0.02 s/帧 pacing） | 未测 | **4.173 / 4.233 / 4.318 / 4.328 s** | `python3 /tmp/wscli.py` 4 次，取「result 到达」墙钟 |
| 识别文本 | — | `欢迎大家来体验打磨院推出的语音识别模型`（4/4 逐字一致） | 同上 |
| partial 路径 | — | 首帧 `{"partial": ""}` 在 0.919 s 到达（逐帧 125 ms 上行的真实流式） | 同上 |

**根因**：whisper.cpp 自身默认线程 = `min(4, hw)`（`cli.cpp:37`），8 核机上只用 4 线程；桥把 `-t` 显式传给
whisper（`elden-vosk-bridge:180`），但默认值写死 4。

**落地**：`packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge` 的默认改为
`THREADS_DEFAULT = ELDEN_VOSK_THREADS or min(8, os.cpu_count() or 4)`（env 仍可覆盖）；设备 `/usr/local/bin` 已换件
（sha `dd435994de83ecc…`，与仓内逐字同），`systemctl --user restart elden-vosk-bridge` 后 `--selftest 11/11 PASS`。

## §1 原始读数

```bash
ssh elden 'nproc'                                  # 8
# 原始 whisper（不经桥）
for t in 4 8; do for i in 1 2 3; do whisper-cli -m model.bin -f fixture-zh1.wav -l zh -t $t \
  | grep "total time"; done; done
#  t4: 6375.11 / 6475.59 / 6491.97 ms
#  t8: 3434.02 / 3620.14 / 3681.65 ms
# 桥端点（/tmp/wscli.py：connect 127.0.0.1:2700 → {"config"} → 4000 B/帧 → {"reset":1} → 读 {"result"}）
for i in 1 2 3; do python3 /tmp/wscli.py | tail -1; done
#  ELF 4.233 / 4.318 / 4.328 s  result [{'word': '欢迎大家来体验打磨院推出的语音识别模型', 'start': 0.0, 'end': 5.55}]
# 首次带 partial 打印：ELF 0.919 partial '' → ELF 4.172 result [...]
```

`sleep(0.02)` × 44 帧 ≈ 0.9 s 是测试客户端的 pacing，不是桥的开销；旁证 = 单次 `-t 8` 原生 3.43–3.68 s。

## §2 诚实边界

- 只测了 **small-q5_1 现役模型**；lane 报告里的 small-q8_0（主机 −25% 且 CER 1/19）与 base-q5_1（−74% 但精度掉级）
  **未上机**，换件需另一次上机窗。
- 线程 8 与 UI/渲染同核竞争：本次测量时桌面空闲（load 0.0x）。重载场景（phoc/浏览器忙）未测，不承诺同等收益。
- 没做「真口述一句」的端到端（需真人，属已延后项）；本报告的 E2E 是**协议级 + 真音频文件**，不代替人手验收。
