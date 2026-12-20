## #796 两个 whisper 进程并发 = 9× 塌陷（3.26 s → 29.5 s），partial 必须可 kill 且与终稿串行

**日期**：2026-11-30（语音桥段内 partial 上机时暴露，父代理实测）

### 事实

- 本机 8 核（SM8750）。同一 fixture（5.55 s，zh）单独跑：
  `small-q5_1 -t 8` = **3255 ms**、`base-q5_1 -t 8` = **990 ms**。
- **两个进程同时跑**（各自 `-t 8` = 16 线程抢 8 核）⇒ 小模型那次 **29 489 ms**（≈9×），大模型那次也被拖到 36 s。
- 直接后果：语音桥若用 `asyncio.to_thread(subprocess.run)` 跑 partial，`task.cancel()` **只丢结果、不杀进程**
  ⇒ 终稿 whisper 与 partial 子进程必然并发 ⇒ 一次收段从 3.2 s 变成 **36.4 s**，且 partial 一个都没发出去。

### 修法（已落地）

- partial 改 **asyncio 子进程**（`asyncio.create_subprocess_exec`），取消/超时 `proc.kill()` + `await proc.wait()`
  ⇒ 取消真的终止进程；`_finish` 先 cancel+await partial，再跑终稿 ⇒ **严格串行**。
- 节流参数必须大于一次 partial 的实际耗时：`interval` 1.5 s 时实测 `partial_sent=0 / cancelled=4`（每次都在跑完前被顶掉）；
  改 **2.5 s**（partial 单次 ≈1.0–1.3 s）后 `sent=2 / cancelled=0`。
- partial 单独用 `ELDEN_VOSK_PARTIAL_THREADS`（默认 8，因为此时终稿没在跑）；`min_dur` 0.8→1.5 s（太短前缀只出幻觉）。

### 判据（复跑）

```bash
ssh elden 'W=/var/lib/elden/voice;
 ($W/whisper-cli -m $W/base-q5_1.bin -f $W/fixture-zh1.wav -l zh -t 8 >/dev/null 2>&1 &);
 sleep 0.2; $W/whisper-cli -m $W/model.bin -f $W/fixture-zh1.wav -l zh -t 8 | grep "total time"'
# ⇒ 29489 ms（单独跑 3255 ms）
```

全账 = `archive/20261219-reports-old/voice-bridge-partial-device-20261130.md`；前序 = `archive/20261219-reports-old/voice-bridge-partial-20261130.md`（lane 主机侧实现与自测）。
