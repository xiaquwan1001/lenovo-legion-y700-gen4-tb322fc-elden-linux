## #795 whisper.cpp 默认只开 `min(4, hw)` 线程：8 核机上端侧 STT 白慢 44%

**日期**：2026-11-30（T58 lane 主机侧发现，父代理上机实测 + 落地）

### 事实

- whisper.cpp 自身默认线程 = `min(4, hw)`（`cli.cpp:37`）⇒ 本机 8 核桌面只用 4 线程。
- 我们自己的语音桥 `elden-vosk-bridge` 把 `-t <threads>` 显式传给 whisper，但默认值写死 **4**。
- 上机实测（设备 `nproc` = 8，fixture-zh1 5.55 s，各 3 次 `whisper_print_timings: total time`）：

| 线程 | total time | 端侧 RTF |
|---|---|---|
| `-t 4` | 6375 / 6476 / 6492 ms | 1.15 |
| `-t 8` | **3434 / 3620 / 3682 ms** | **0.62–0.66** |

- 桥端到端（WS 直推 5.5 s PCM，`{"reset":1}` 后读 `{"result"}`）：**4.17 / 4.23 / 4.32 / 4.33 s**，文本 4/4 逐字一致；
  首帧 `{"partial": ""}` 在 0.919 s 到达（Stevia 的 125 ms 逐帧上行是真流式，缺口在桥上而非 Stevia）。

### 判据（复跑）

```bash
ssh elden 'for t in 4 8; do for i in 1 2 3; do /var/lib/elden/voice/whisper-cli \
  -m /var/lib/elden/voice/model.bin -f /var/lib/elden/voice/fixture-zh1.wav -l zh -t $t \
  | grep "total time"; done; done'
```

### 处置（已落地）

`packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge`：
`THREADS_DEFAULT = int(ELDEN_VOSK_THREADS or "0") or min(8, os.cpu_count() or 4)`（env 仍可覆盖）。
设备 `/usr/local/bin` 已换件（sha `dd435994de83ecc…`），`systemctl --user restart elden-vosk-bridge` 后 `--selftest 11/11 PASS`。

### 边界

只测现役 small-q5_1；small-q8_0（主机快 25%、CER 更好）与 base-q5_1（快 74%、精度掉级）**未上机**。
重载场景（phoc/浏览器忙）未测。全账 = `archive/20261219-reports-old/voice-bridge-threads8-20261130.md`、
主机侧候选表 = `archive/20261219-reports-old/t58-voice-rtf-partial-20261130.md`。
