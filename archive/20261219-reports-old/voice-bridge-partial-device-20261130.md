# 语音桥段内 partial 上机：发现并修掉 36 s 收段退化（并发塌陷），现已默认开（2026-11-30）

> 前情：lane 在主机侧实现了段内 partial（`archive/20261219-reports-old/voice-bridge-partial-20261130.md`，自测 16/16），
> 但明说「未上机、延迟是推算」。本报告 = 父代理上机实测 + 修掉上机才暴露的两个真问题 + 落地。
> 设备 `ssh elden` / `nproc` = 8 / 内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk199）。

## §0 一页结论

| 项 | 读数 |
|---|---|
| lane 原设计上机结果 | **收段从 3.2 s 退化到 36.4 s**，且 `partial_sent=0`（一个 partial 都没发出去） |
| 根因（实测可复现） | **两个 whisper 并发把 8 核打满**：同一 fixture，`base-q5_1 -t 8` 单独 0.99 s、`small-q5_1 -t 8` 单独 3.26 s；**两者同时跑，小的那个 29.5 s**（16 线程抢 8 核 + 内存带宽）。lane 用 `to_thread(subprocess.run)`，`task.cancel()` 只丢结果不杀进程 ⇒ partial 子进程与终稿必然并发 |
| 修法 | partial 改成 **asyncio 子进程**（`create_subprocess_exec`），取消/超时 **SIGKILL**；`_finish` 先 cancel+await 再跑终稿 ⇒ 两者严格串行 |
| 调参 | `PARTIAL_INTERVAL` 1.5→**2.5 s**（1.5 s 会在 partial 跑完前被顶掉：实测 `partial_sent=0 / cancelled=4`）、`PARTIAL_MIN_DUR` 0.8→**1.5 s**、`PARTIAL_THREADS` 默认 **8**、纯括号注释（`(笑)`）不上 preedit |
| 上机现态（live service，`--listen 127.0.0.1:2700`） | 5.55 s 语音：`{"partial":""}` → **`歡迎大家!`(+2.1 s)** → **`欢迎大家来体验大摩院推出的与`(+4.8 s)** → **final 3.3 s 正确**；`partial_sent=2 / cancelled=0`；连接→结果 **8.95 s** |
| 生效方式 | `packaging/elden-userland/extra/usr/lib/systemd/user/elden-vosk-bridge.service` 加 `Environment=ELDEN_VOSK_PARTIAL=1` + `PARTIAL_MODEL=/var/lib/elden/voice/base-q5_1.bin`，设备已 daemon-reload + restart（`systemctl --user show … -p Environment` 现查对得上） |

**关键数字（可复现）**：并发塌陷 3.26 s → 29.5 s（9×）；串行后终稿回到 **3.3 s**；partial 单次（base-q5_1，5 s 前缀，t8）**≈1.0–1.3 s**。

## §1 复现与读数

```bash
# ① 并发塌陷（决定性）
ssh elden 'W=/var/lib/elden/voice;
 ($W/whisper-cli -m $W/base-q5_1.bin -f $W/fixture-zh1.wav -l zh -t 8 >/dev/null 2>&1 &);
 sleep 0.2; $W/whisper-cli -m $W/model.bin -f $W/fixture-zh1.wav -l zh -t 8 | grep "total time"'
#  ⇒ total time = 29489.10 ms   （单独跑同一命令 = 3255 ms）
# ② lane 原实现上机（partial=1, interval 1.5）
#  ⇒ segment 日志 "whisper 36.4s"，stats partial_sent=0 partial_cancelled=1
# ③ interval 1.5 的节流自伤（partial 还没跑完就被下一个 tick 顶掉）
#  ⇒ partial_sent=0 partial_cancelled=4（服务端 4 次起跑、0 次发出去）
# ④ 修后 + 默认参数（live service）
#  ⇒ partial '' @0.9s / '歡迎大家!' @+2.1s / '欢迎大家来体验大摩院推出的与' @+4.8s / result @8.95s
```

测试客户端 `/tmp/wscli_real.py`：按真实 125 ms/帧（4000 B @16 kHz mono S16LE）推 5.55 s fixture，
收 partial/result 打时间戳；`/tmp/devtest2.sh` 用 env 覆盖在 2701 端口起临时实例做 A/B。

## §2 代码改动（`packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge`）

1. 新增模块级 `async def _partial_stt(cfg, pcm, stats)`：写临时 wav → `create_subprocess_exec`
   → `wait_for(communicate, max(8, dur*8+8))`；`CancelledError`/`TimeoutError` 走 `proc.kill()` + `await proc.wait()`。
2. `Bridge(..., partial_runner=None)`：生产传 `_partial_runner`（走 `_partial_stt`）；
   自测注入 stub 时回退线程池 runner（无真进程可 kill、也无真 CPU 争抢）。
3. 新增 `_is_annotation()`：`(笑)`/`[音乐]` 一类纯括号注释不上 preedit。
4. 默认值调优 + 注释写明「为什么必须可 kill」与并发塌陷实测数字。

## §3 诚实边界

- partial 文本质量 = `base-q5_1` 短前缀水平（示例里同音字明显，如「大摩院」vs「打磨院」）——**它就是 preedit**，
  终稿仍是 `small-q5_1 -t 8`（3.3 s）。若观感不可接受，换 `small-q8_0` 做 partial（主机快 25%、CER 1/19）要再上机测一次单次耗时。
- 未做真人观感验证（preedit 跳变/中文候选窗交互）——属已延后的人工项。
- 长段（>10 s）下 partial 前缀固定取最近 5 s，**不会**随段变慢；但也意味着长段前 5 s 的 partial 会被覆盖。
- 并发塌陷这条结论只在本机 8 核 + 这两个模型上测过；换成别的 SoC 要重测（原理是线程超订，不是模型问题）。
