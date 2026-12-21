# 语音桥段内 partial（纯主机侧）—— 实现与自测

日期：2026-11-30 ｜ 作者：叶级 worker（y700-elden） ｜ 状态：**主机侧完成，待上机验证**
改动文件：仅 `packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge`（+247 行量级，无其它文件）
设备/systemd unit/commit：**均未动**（任务红线）。

---

## §0 一页结论

### 设计选择（与派工单建议的差异及理由）

| 选择 | 值 | 理由 |
|---|---|---|
| 总开关 | `ELDEN_VOSK_PARTIAL`，默认 `0` | 不改变现网行为；`--print-config` 可核对 |
| partial 用多长音频 | 只跑段内**最近 `ELDEN_VOSK_PARTIAL_PREFIX`=5.0 s**（环形截断的前缀缓冲） | 采纳建议形状。encode 与音频长度基本无关（5.5 s 与 22 s 同量级，见 threads8 报告），但 decode+整段落盘随长度涨；长段（如 20 s 独白）全量重跑每 1.5 s 一次会明显拖慢主机，截到 5 s 让 partial 延迟有上界（≈1.0–1.2 s，按 small-q5_1、5.5 s 音频 total 3.4 s 折算） |
| partial 最小间隔 | `ELDEN_VOSK_PARTIAL_INTERVAL`=1.5 s | 端侧单次 partial ≈1 s+，间隔小于它只会排队/互相顶掉，无信息增量 |
| 首个 partial 的最小段长 | `ELDEN_VOSK_PARTIAL_MIN_DUR`=0.8 s | 太短的前缀 whisper 输出不稳，且与 VAD `min_seg`=0.4 s 拉开，避免半音节幻听进 preedit |
| 单次 partial 的超时/取消 | **懒取消**：每帧音频都检查；到 interval 点若上一个 partial 任务还没完，先 `task.cancel()` 再排新的（新音频=更完整前缀，旧的没价值）。**不排队堆积**——任意时刻最多 1 个 pending 任务。`_finish`（段终）时 cancel 并 **await 它退出**后才发 result | `asyncio.to_thread` 的线程杀不掉，但 await 取消点保证结果被丢弃、不发送；自测 ⑮ 证明同时最多 2 个线程在飞（1 个被弃 + 1 个在跑），有界 |
| 文本去重 | 与上一次 partial 同文不重发；空文本不发 | 避免 preedit 抖动 |
| 段终 result 一致性 | partial 路径与 result 路径完全解耦：result 仍走原 `_finish`（同一 transcriber、同一分段、同一 `_result_json`）；partial 前缀快照只是读副本，不改 `Segmenter` 状态；`_seg_done` 门 + `_finish` 里先 cancel/await partial 再发 result ⇒ **result 之后绝无 partial，result 字节与现网逐字一致** | 自测 ⑬b/⑭ |
| `ELDEN_VOSK_PARTIAL_MODEL` | 设了但文件不存在 ⇒ **自动禁用 partial 并 warn**（不影响 result）；设了且存在 ⇒ partial 用小模型跑（单独 `WhisperTranscriber` 实例） | 采纳建议；缺模型降级安全 |

参数默认值：`partial=0 / model="" / prefix=5.0 s / interval=1.5 s / min_dur=0.8 s`（均 env 可覆盖）。

### 自测结果

`--selftest` **16/16 PASS**（原 11 条 + 新 5 条，连跑 3 次稳定；注入假 transcriber，不依赖 whisper/音频设备）：

- ⑫ partial=0 ⇒ 推流 1.5 s 除段首空串外零 partial（现网行为不变）
- ⑬ partial=1 ⇒ 段内收到 `['', '大家好这是桥自检']`，≥1 个非空 partial
- ⑬b partial=1 ⇒ reset 后 result 文本仍正确
- ⑭ result 之后 0.6 s 静默窗内零帧（partial 不再发）
- ⑮ 慢 transcriber（0.35 s）+ 连续推流 ⇒ `partial_cancelled=2`、同飞线程峰值 2 ≤2、result 正确（懒取消生效、不堆积）

### 待上机项（本报告未验证，诚实边界见 §2）

1. 真机上 partial 实测延迟：`ELDEN_VOSK_PARTIAL=1` + small-q5_1，听 preedit 跟手程度；若 1.5 s 间隔仍嫌钝，试 `ELDEN_VOSK_PARTIAL_MODEL=ggml-base-q5_1`（若已部署）。
2. 中文 whisper 流式前缀的稳定性：5 s 前缀在句中截断可能产生与前文不通顺的 partial 文本（质量而非功能问题）。
3. 长按说话 >5 s 的场景：partial 固定显示最近 5 s 的识别结果，段终 result 是全段的——两者文本可能「跳变」，需真人确认观感。
4. 8 核占用：partial 与段终 whisper 可能短暂并发（partial 线程 + to_thread 段终），上机看 `top` 是否可接受；必要时把 partial 线程数单独压低（当前共用 `-t` 主线程数，未单独暴露）。

---

## §1 代码位置与自测输出

### diff 摘要（`elden-vosk-bridge`，单文件）

- **文件头注释**：新增 `ELDEN_VOSK_PARTIAL*` 五个 env 的说明。
- **`DEFAULTS`**（~L70）：新增 `partial / partial_model / partial_prefix / partial_interval / partial_min_dur`，全部读 env，默认关。
- **`_stats_for(pcm)`**（新函数）：给前缀快照造与 `Segmenter.take` 同形状的 stats。
- **`Bridge.__init__`**：新增 `partial_transcriber`（独立小模型时是另一实例）；每连接 partial 状态（`_prefix` 前缀缓冲、`_partial_task`、`_partial_last/_partial_started`、`_partial_last_text`、`_seg_done`）；stats 新增 `partial_sent / partial_cancelled`。
- **`_reset_partial / _stop_partial / _maybe_partial / _partial_once`**（新方法）：节流 + 懒取消 + 去重 + 发送；`_partial_once` 内 `asyncio.to_thread`，任何 STT 异常吞掉只计 errors。
- **`_finish`**：开头 `_stop_partial()` + await 退出 ⇒ result 之后零 partial。
- **`handler` 二进制帧分支**：段首 `_reset_partial()`；`cfg["partial"]` 时把帧追加进 `_prefix`（按 prefix 秒截断）并调 `_maybe_partial`。
- **`main`**：`ELDEN_VOSK_PARTIAL_MODEL` 校验，不在位 ⇒ `cfg["partial"]=False` + warn；构造 `partial_transcriber`。
- **`_selftest`**：主桥强制 `cfg["partial"]=False`（对环境变量免疫）；新增 `_push_and_collect`（边推帧边收 partial）、`_slow_stub_factory`（可计时假 STT，记 started/同飞峰值）；新增 ⑫⑬⑬b⑭⑮ 五条。

### 自测输出原文（末次运行）

```
PASS  ① 握手 + config 帧（原样抄自 pos-speech-input.c:270）
PASS  ② 段首回 {"partial":""}（客户端空串直接 return，安全）  [{"partial": ""}]
PASS  ③ 5 种脏 text 帧 + 100KB 帧 + 奇数/空二进制帧后连接仍活  [got='大家好这是桥自检']
PASS  ④ 语音 + {"reset":1} ⇒ result 文本 = '大家好这是桥自检'  [got='大家好这是桥自检']
PASS  ⑤ 纯静音 ⇒ {"result":[]}（客户端不 emit text）  [got='']
PASS  ⑥ 不发 reset、仅靠 0.9s 静音尾 ⇒ VAD 自动收段出文本  [got='大家好这是桥自检']
PASS  ⑦ 并发第二条连接被拒（close 1013 busy）  [code=1013 state=CLOSED]
PASS  ⑧ 拒掉第二条后第一条仍可用  [got='大家好这是桥自检']
PASS  ⑨ 前一连接断开后新连接可接入（busy 槽位释放）  [got='大家好这是桥自检']
PASS  ⑩ 统计自洽（connections=2 ≥1、rejected=1=1、segments=6 ≥4）
PASS  ⑪ result JSON → 客户端 g_strjoinv 复原逐字一致  [joined='大家好这是桥自检']
PASS  ⑫ partial=0 ⇒ 1.5 s 语音推送期除段首空串外零 partial  [partials=['']]
PASS  ⑬ partial=1 ⇒ 段内收到 ≥1 个非空 partial  [partials=['', '大家好这是桥自检']]
PASS  ⑬b partial=1 ⇒ reset 后 result 文本仍正确（partial 不干扰 result）  [got='大家好这是桥自检']
PASS  ⑭ result 之后不再发 partial（0.6 s 静默窗）  [extra=None]
PASS  ⑮ 懒取消生效：连续推流不堆积（cancelled=2、max_in-flight 线程=2 ≤2、result='大家好这是桥自检'）  [sent=1 cancelled=2 max_cur=2]
RESULT PASS 16/16
```

---

## §2 诚实边界

1. **未上机**：所有数字来自注入假 transcriber 的协议级自测；真 whisper partial 延迟、8 核占用、preedit 观感均未实测。派工单给的 3434–3682 ms/878 ms 是 threads8 报告的整段数字，我据此推算 partial≈1.0–1.2 s（5 s 前缀），**这是推算不是实测**。
2. **线程杀不掉**：`asyncio.to_thread` 取消只是丢弃结果，被弃线程会跑完这次 whisper。上界 = 同飞 2 线程（自测 ⑮ 证），最坏瞬时占 16 核（2×8 线程）几十毫秒到 1 s；若上机发现不可接受，需要换成 `asyncio.create_subprocess_exec` 才能真杀进程（本轮为复用同步 transcriber 接口未做）。
3. **partial 与段终可能撞核**：partial 到点 + VAD 同时收段时，两个 whisper 短暂并发；未做互斥（interval 1.5 s > min interval 设计上已少见），上机观察。
4. **去重是全文级**：前缀增量小（新增一两个字）时文本必然不同会重发，正常；但 whisper 对同一段前缀输出抖动（如多/少一个标点）会当成新文重发，preedit 可能闪。未做编辑距离级去重。
5. **`ELDEN_VOSK_PARTIAL=1` 但主 whisper 件也不在位**：partial 静默失败（errors 计数），result 走原有「件不在位回空」路径，行为不劣于现网。
6. 自测 ⑮ 依赖时序（0.35 s stub vs 0.3 s interval），慢机器上理论上可能 cancelled=0 而误报 FAIL；连跑 3 次稳定，若 CI 上偶发可把 stub 调到 0.5 s。
