# T58 二阶段 —— 端侧 RTF 优化候选 + 「真 partial」可行性判定（2026-11-30，主机侧 lane）

> 范围：**纯主机侧**（x86 whisper.cpp 参数网格 + stevia 0.59 源码只读分析）。**未 ssh 设备、未改设备模型目录、未发信/评论/commit**。
> fixture = `build/voice-20261129/wav/zh1_16k.wav`（16 kHz/mono/s16/**5.547 s**，PCM 载荷与上游 `samples/asr_example_zh.wav` 逐字节相同，md5 `8b5b6fde…`；即 11-29/11-30 全部报告里那条 fixture，含 `e2e-fixture.wav` 同 md5 `e7a4c0c5…`）。
> 参考文本（19 字）：`欢迎大家来体验达摩院推出的语音识别模型`（whisper.cpp 仓库该样例句的公认转写；**只当相对比较基线**，本轮不做绝对精度结论）。
> 原始件：`reports/artifacts/t58-voice-rtf-20261130/`（`grid-3rep.tsv` = 24 配置 ×3 复跑全表；`length-and-load.log` = 长度扫描/各模型 load/encode 明细；`refine-5rep-and-conversion.txt` = 4 候选 5 复跑 + 换算三档；`stevia-partial-evidence.txt` = partial 判定的逐行源码证据；两枚 bench 脚本）。

## §0 结论

### 0.1 推荐候选（≤3，主机实测 + 换算，按「收益/风险」排序）

换算依据见 §0.3；端侧数字是**预测**（k 因子单点标定，诚实边界见 §2）。

| # | 配置 | 主机 total（中位） | 预测端侧 STT | 预测端侧 RTF | 相对现役 | 中文 CER（19 字） | 模型体积 | 风险 |
|---|---|---|---|---|---|---|---|---|
| **A** | **small-q8_0 `-t 8` `--vad`** | **1085 ms**（n=5） | **3.3–3.6 s** | **0.59–0.65** | **−45%** | **5%（1 字：打摩院）** | **264 464 607 B**（+74 MB） | 需换模型文件；ARM 上 q8_0 相对 q5_1 的优势**未在设备验证**（x86 上 q8_0 的 encode 快 27%，主因 AVX2 q8_0 kernel） |
| **B** | **small-q5_1 `-t 8` `--vad`**（模型不变） | **1426 ms**（n=5） | **3.9–4.3 s** | **0.71–0.78** | **−34%** | 11%（2 字：打磨院） | 190 085 487 B（**不变**） | 零新增体积/零换件；只是把 `-t 4` 改 `-t 8` |
| **C** | **base-q5_1 `-t 8` `--vad`** | **471 ms**（n=5） | **1.5–1.6 s** | **0.26–0.29** | **−74…−76%** | 21%（4 字：达莫远/运营） | **59 707 625 B**（−130 MB） | 精度掉到 base 级（专名/术语错），只适合「延迟优先」或 partial 预览 |

- 三者的**共同前置条件**：`--vad` 保留（**VAD 不省时**，见 §0.2 第 3 条；它的作用是挡幻觉，不是提速）。
- **不建议**把 `--no-prints` 当优化项：实测 `-np` 墙钟 1334/1359/1342 ms ≈ 内部 total 1262–1359 ms，**无可测收益**（encode 占 ~68%，打印占比 <1%）。
- 若允许动设备侧调用点：A/B/C 都是「换/不换模型文件 + 两个调用点的 `-t 4`→`-t 8`」（`/usr/local/bin/elden-voice-input`、`/usr/local/bin/elden-vosk-bridge` 的 `ELDEN_VOSK_THREADS` 默认 4）。**本轮未改设备**。

### 0.2 四条硬测量结论（可指回 §1 原始表）

1. **`-t 4`→`-t 8` 是免费的 1.6 倍**（small-q5_1：2294→1426 ms；small-q8_0：1706→1085 ms）。现役设备命令**不传 `-t`**，whisper.cpp 默认 `n_threads = min(4, hardware_concurrency)`（`src/examples/cli/cli.cpp:37`）⇒ 8 核设备**现在只用 4 线程**。
2. **small-q8_0 在 x86 上比 small-q5_1 快 ~25%（encode −27%），且精度不降**（t8 total 1085 vs 1426 ms；encode 650–683 vs 872–950 ms）。这是本轮最大的单点收益，但**是 x86 AVX kernel 特性，ARM 未证**。
3. **VAD 不是速度杠杆**：VAD 把音频从 5.55 s 截到 4.28 s（−22.8%），但 total 反而略升（small-q5_1 t8：1305 vs 1263 ms；VAD 探测本身 36 ms）。原因见下条。
4. **5.55 s→22.19 s 音频，encode 时间完全不变**（878 ms vs 878 ms），total 只从 1263 涨到 1853 ms；44.37 s 才翻倍（encode 1734 ms = 两个 30 s 窗口）。⇒ **encoder 成本按 30 s 窗口计，与真实语音长度无关**；对 6–8 s 一句话，「RTF」被固定成本放大，**绝对延迟才是验收口径**。推论：把录音时长从 6 s 加到 10 s 几乎不多花时间；相反 VAD 截短对 <30 s 音频无收益。

### 0.3 「预计端侧 RTF」换算依据（单点标定 + 开销分解）

反推因子 **k = 端侧CPU时间 / 主机CPU时间**：

```
anchor：端侧 small-q5_1 / 默认 4 线程 / --vad / 5.55 s ⇒ 墙钟 6.28–6.37 s（11-30 三轮，中位 6.325 s）
        主机 同一命令行（不传 -t = 默认 4 线程，--vad 同模型） ⇒ 内部 total 中位 2294 ms（n=5，min 2146 / max 2741）
k = (6325 − O) / 2294，O = 单次调用固定开销（ssh + su -l + 进程启动 + 190 MB 模型冷读）
```

| O 假设 | k | 说明 |
|---|---|---|
| 400 ms | 2.583 | 开销只有 ssh/su+进程启动，模型几乎全 page-cache（不现实） |
| **700 ms** | **2.452** | **取此值**：ssh+su+exec ≈0.25 s（对照 INJECT 段 0.67–0.73 s 覆盖 3 次 ssh + wl-copy + ydotool）；190 MB UFS 冷读 ≈0.35 s |
| 1000 ms | 2.321 | 模型冷读更慢（UFS 抖动 / 首次 fault） |

端侧预测 = `k × 主机 total + O(模型体积)`，`O(m) = 250 ms + m/500 MB·s⁻¹`：

| 配置 | 主机 (ms) | k×主机 (ms) | O (ms) | 端侧预测 (s) | 三档范围（O=400/700/1000） |
|---|---|---|---|---|---|
| small-q5_1 t4 --vad（现役，自检） | 2294 | 5625 | 630 | **6.26** vs 实测 6.28–6.37 ✅ | 5.96–6.56 |
| small-q5_1 t8 --vad | 1426 | 3497 | 630 | 4.13 | 3.94–4.31 |
| small-q8_0 t8 --vad | 1085 | 2660 | 779 | 3.44 | 3.30–3.58 |
| base-q5_1 t8 --vad | 471 | 1155 | 369 | 1.52 | 1.46–1.59 |

**注意这不是独立验证**：k 就是由这一行反推的，回代必然吻合（表中该行标「自检」= 一致性检查，不是预测检验）。唯一的外部旁证 = 11-30 deploy 报告里另一次同配置运行 `STT=6050 ms`，与 6.26 s 相差 +3.5%，该差异也落在 O 的估值区间内 ⇒ 只能说「不与实测矛盾」。真正的 k 验证要上机（§0.6 项 1）。

### 0.4 「真 partial」判定：**stevia 0.59 是流式 partial（不是整句一次识别）**，但我们这边缺「中途产出」

判据（源码逐行核实，`build/sync-stevia-20261129`，与 `/tmp/stevia-main` md5 一致 `33ed5944…`）：

| 环节 | 事实（文件:行） |
|---|---|
| 上行节奏 | 每攒满 `VOSK_CHUNK_SIZE 4000` B = **125 ms** 就 `soup_websocket_connection_send_binary`（`pos-speech-input.c:34,108-109`）。**不累积整句**。附注：`silence` 变量 `:90` 定义后**从未赋值**（恒 FALSE）⇒ 现在没有静音门控。 |
| 上行格式 | `pulsesrc ! audioconvert ! audioresample ! S16LE mono 16 kHz ! appsink`（`:126-130`，`max-buffers=2 drop=true`），裸 PCM 无包头 |
| 下行 partial | `{"partial": str}` → `g_set_str` 变化才 emit PARTIAL 信号（`:183-190`） |
| 下行 final | `{"result":[{"word","start","end"}…]}` → 逐词拼接 → emit TEXT（`:193-215`）；**不用** vosk 的 `"text"`/`"final"` 字段 |
| 结束条件 | 关闭麦克风 ⇒ 发 `{"reset" : 1}`（`:304-312`），**不发 close，连接保持**（注释逐字 "keeps the connection open"） |
| UI 落点 | TEXT ⇒ `send_string` + `" "`（`:2412-2414`）；PARTIAL ⇒ `send_preedit`（`:2432`）⇒ **preedit 天然是「替换」语义，不重复上屏** |
| 模式约束 | 两条路径都先判 `is_completion_mode`，否则 return（`:2408-2410`、`:2427-2429`）；麦克风键 = GAction `speech-input`（`:2462`）+ completion-bar `speech-input-visible` 绑定；不可用时强制关（`:2384-2392`） |
| gsettings | **无 speech 专用键**（`data/mobi.phosh.osk.gschema.xml` 共 **13 个 key**，`grep -n 'speech\|microphone\|vosk'` = **0 命中**）；只有 `mobi.phosh.osk completion-mode` 决定 completion bar 是否存在 |

**结论**：上游是「125 ms 一帧持续上行 + partial → preedit / final → commit」的**流式**设计，识别侧的时延完全由**服务端**（vosk-server）决定。

**我们这侧的缺口**：`packaging/elden-userland/extra/usr/local/bin/elden-vosk-bridge` 只**在段首发一次 `{"partial":""}`**（`:290-292`，客户端对空串直接 return，等于纯占位），段内**无任何 partial**，`reset` 时才回 `{"result":[…]}`（`:213-222`, `:315-317`）。⇒ 设备上现在点麦克风是「说完 0.9 s 静音尾后才一次性出字」。

### 0.5 把 partial 接进来的最小改动形状（不实装，仅形状）

| 改动点 | 文件 | 具体 | 体量 |
|---|---|---|---|
| ① 增量产出 | `elden-vosk-bridge`（唯一必改） | 在 `Segmenter.add()`（`:114-136`）之后加钩子：当 `seg.speaking` 且「距上次 partial ≥ `ELDEN_VOSK_PARTIAL_MS`（建议 1200–2000）」时，`snapshot = bytes(seg.buf)` 丢给**单飞 worker**（`asyncio.to_thread`，新请求覆盖旧请求），识别完 `await conn.send({"partial": text})`。文本未变则不发。**禁止在 recv 循环里同步跑 whisper**（一次 0.5–3.5 s ≫ 125 ms 帧周期）。 | ~40 行 |
| ② 收段顺序 | 同上 `_finish()`（`:235-255`） | 先 `{"partial": ""}` 再 `{"result":[…]}`；但**空串清不掉 preedit**（见 ③） | 2 行 |
| ③ ★清 preedit（必须，否则残留） | `src/pos-input-surface.c`（**我们的 backport 补丁链**，非上游） | `on_speech_input_text`（`:2404`）里，`send_string` 之前补一行 `pos_input_method_send_preedit(self->input_method, "", 0, 0, FALSE);` —— 这是**树内既有惯用法**（`:548-549` 同一写法）。原因：客户端对空 partial 提前 return（`:2425`），`{"partial":""}` 到不了 preedit 层；而 `pos_input_method_send_string(..., TRUE)`（`:2412`）只发 `commit_string` + `commit`，不清 pending preedit ⇒ 最后一段 partial 会留在输入框里。 | 1 行 |
| ④ gsettings | — | **不需要新键**。想调 cadence 就走桥自己的环境变量（如 `ELDEN_VOSK_PARTIAL_MS`，与现有 `ELDEN_VOSK_*` 一族同风格，`DEFAULTS` `:62-74`）。现有相关键只有 `mobi.phosh.osk completion-mode`（决定麦克风键是否可见）。 | 0 |
| ⑤ 协议要点（不改） | — | 收 `{"config":{"sample_rate":16000}}`、收 `{"reset":1}`、收裸 S16LE 16 kHz mono 二进制、`{"partial": str}` 小写字段、`{"result":[{"word","start","end"}]}`（客户端 `g_strjoinv(" ")` 复原）、连接不 close。 | 0 |

**但对「真 partial」的诚实判定 = 有条件成立**：whisper 系**非流式**，partial 只能「周期性对累计音频重跑一次整段识别」，每次成本 ≈ 一次完整识别（§0.2 第 4 条：encode 占大头且与语音长度无关）。所以：
- 若走 **C（base-q5_1 t8，端侧 ~1.5 s/次）** ⇒ partial cadence ≈ 1.5–2 s，**能出「隔一秒多刷一次」的预览**；
- 若走 **A（small-q8_0 t8，~3.4 s/次）** ⇒ cadence ≥3.4 s，预览比整句还慢，**partial 无意义**（此时就别做 partial，等 final）；
- 真正的 vosk 级（~200 ms）partial 需要**换识别引擎**（vosk small-cn 官方 aarch64 件在原 11-29 报告里已查过：二进制 2 367 582 B / 模型 43 898 754 B），这也是上游 `127.0.0.1:2700` 的原始形态 —— 属上游化路线（`TASKS/README.md` §7），不在本 lane。

### 0.6 待上机项（需一次设备窗；本轮禁动设备，全部未跑）

1. **标定 k**：设备跑现役命令行 3 次，取 `TIMING ms: STT=` 并抓 whisper 自身 `total time`（现报告只有墙钟）⇒ 把 k 从 2.45 收紧到 ±5%。命令形状见 §1.4，判据 = 预测/实测偏差 <10%。
2. **A/B/C 三档实测**（各 3 次）：`/tmp/voice-whisper-cli -m /tmp/<model> -t 8 -l zh -nt -sns --vad -vm /var/lib/elden/voice/vad.bin -f /tmp/voice-stt-fixture.wav`；判据 = small-q8_0 ≤3.6 s、small-q5_1 ≤4.3 s、base-q5_1 ≤1.6 s。
3. **ARM 上 q8_0 vs q5_1 相对速度**（§0.1 A 的唯一未证假设）：设备上同条件对比，判据 = q8_0 比 q5_1 快 ≥20% 才保留 A，否则降到 B。
4. **设备侧模型 load 时间**：`time` 一次 `whisper-cli --help`-级空转 vs 带模型；顺带验证 `whisper-server`（arm64 件已交叉编好：`build/voice-20261129/arm64/bin/whisper-server`，3 141 568 B）常驻能省多少 —— 常驻是 partial 的**前提**（否则每轮 +0.6–0.8 s 冷读）。
5. **partial 端到端**：先打 ③ 那个 1 行补丁 + ① 的桥钩子，再在 completion 模式真点一次麦克风（需人/解锁会话）。

## §1 测量原始表（命令 + 输出）

环境：宿主 x86_64，28 线程（`nproc`=28），2026-11-30 11:17–11:26 CST；whisper.cpp = `build/voice-20261129/x86/bin/whisper-cli`（whisper.cpp 1.9.6 源树，Release，GGML 默认后端 = CPU，`flash attn = 1`，`no GPU found`）。**未取 build-slot**（无编译、单进程 8 线程上限，未触发抢槽口径）。
测量口径：以 whisper 自身 `whisper_print_timings: total time`（`std::chrono::steady_clock`）为准；`wall_ms` 用 `date +%s%3N` 记录，本机期间发生过一次系统时钟回退（出现负值），**故墙钟只作旁证，结论一律用内部 total**。

### 1.1 网格（4 模型 × 线程 4/6/8 × VAD on/off × 3 复跑，取中位）

命令（脚本 `reports/artifacts/t58-voice-rtf-20261130/t58-bench.sh`）：

```sh
for m in base base-q5_1 small-q5_1 small-q8_0; do for t in 4 6 8; do for v in on off; do
  vf=""; [ $v = on ] && vf="--vad -vm /tmp/silero2.bin"
  whisper-cli -m models/ggml-$m.bin -t $t -l zh -nt -sns $vf -f wav/zh1_16k.wav
done; done; done    # ×3 复跑
```

| model | t4 off | t4 on | t6 off | t6 on | t8 off | t8 on | 模型体积 | RTF(5.55 s) @t8-on | CER |
|---|---|---|---|---|---|---|---|---|---|
| base (f16) | 598 | 643 | 466 | 511 | 431 | 449 | 147 951 465 B | 0.081 | 5% off / 21% on |
| base-q5_1 | 649 | 687 | 495 | 526 | **421** | **436** | 59 707 625 B | 0.079 | 16% off / 21% on |
| small-q5_1 | 2119 | 2209 | 1521 | 1625 | 1263 | 1305 | 190 085 487 B | 0.235 | 11% / 11% |
| small-q8_0 | 1675 | 1706 | 1236 | 1256 | 1041 | **1107** | 264 464 607 B | 0.200 | 11% off / **5% on** |

（单位 ms，n=3 中位；`off/on` = `--vad` 关/开。全表含 min/max 与每轮转写文本 = `artifacts/grid-3rep.tsv`）

转写文本（每配置稳定，3 复跑一致）：

| model | VAD off | VAD on |
|---|---|---|
| base | 欢迎大家来体验达**莫**院推出的语音识别模型（1 字） | …达**莫**院推出的**云食别**模型（4 字） |
| base-q5_1 | …**大魔**院推出的**遗音**识别模型（3 字） | …达**莫远**推出的**运营**识别模型（4 字） |
| small-q5_1 | …**打磨**院推出的语音识别模型（2 字） | 同左（2 字） |
| small-q8_0 | …打磨院推出的语音识别模型（2 字） | …**打摩**院推出的语音识别模型（**1 字**） |

> 观察：VAD 对 base 系**把精度打坏**（21% vs 5%）——截掉 22.8% 音频后上下文丢失；对 small 系基本无损。这是选 A（small-q8_0 + VAD）而不是 base+VAD 的第二个理由。

### 1.2 5 复跑收紧（4 个候选，命令同 1.1 加 `-t`，`--vad` 固定开）

| 配置 | 中位 | min | max |
|---|---|---|---|
| small-q5_1 -t4（现役 = anchor） | **2294** | 2146 | 2741 |
| small-q5_1 -t8 | **1426** | 1284 | 1652 |
| small-q8_0 -t8 | **1085** | 1077 | 1482 |
| base-q5_1 -t8 | **471** | 448 | 472 |

（宿主是共享 28 核机器，中位抖动 ≈ ±15%；三者相对关系在 3 复跑与 5 复跑中一致。）

### 1.3 长度扫描 + 各模型 load/encode 明细（`artifacts/length-and-load.log`）

命令：

```sh
for n in 2 4 8; do ffmpeg -y -stream_loop $((n-1)) -i wav/zh1_16k.wav -ar 16000 -ac 1 -c:a pcm_s16le /tmp/t58-x$n.wav; done
whisper-cli -m models/ggml-small-q5_1.bin -t 8 -l zh -nt -sns --vad -vm /tmp/silero2.bin -f <wav>
```

| 音频长度 | load | mel | encode | total | 说明 |
|---|---|---|---|---|---|
| 5.547 s | 70.2 / 70.5 / 70.8 | ~4.2 | 871–950 | 1262–1359 | 1 个窗口 |
| 11.093 s | （同） | ~6 | — | — | — |
| 22.187 s | 69–72 | 11.6–12.0 | **868–880** | 1807–1900 | **encode 与 5.5 s 相同** |
| 44.374 s | 70–73 | 18.4–19.3 | **1734–1779** | 4015–4259 | 2 个窗口 |
| 22.187 s（VAD off） | 71.6 | 11.8 | 878 | 1853 | 佐证 VAD 对 encode 无影响 |

各模型 load（`-t 8 --vad`，n=3）：base 55.3–56.8 / base-q5_1 32.5–33.8 / small-q5_1 68.6–71.6 / **small-q8_0 91.8–93.4 ms**（主机 page-cache 命中；设备冷读另计）。

`--no-prints` 开销（small-q5_1 -t8 --vad）：`-np` 墙钟 1334 / 1359 / 1342 ms，同条件内部 total 1262–1359 ms ⇒ **无可测节省**。

### 1.4 设备侧对照（**本轮未执行**，仅给形状；供下一轮上机用）

```sh
# 复现现役基线与标定 k（scripts 里已有等价实现：tools/voice-stt/voice-stt.sh e2e --wav <f> --device-local）
timeout -k 5 300 ssh root@<dev> "su -l xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 \
  /tmp/voice-whisper-cli -m /tmp/voice-model.bin -l zh -nt -sns --vad -vm /var/lib/elden/voice/vad.bin \
  -f /tmp/voice-stt-fixture.wav'"     # 注意：不要传 -t ⇒ 默认 min(4,hw)=4
# 推荐候选 A/B/C 只需在上面的命令行加 -t 8 并换 -m
```

### 1.5 本轮所有命令与产物的可复现清单

| 环节 | 命令 | 产物 |
|---|---|---|
| 取模型（新增 2 个到 gitignored `build/`） | `curl -sL -o models/ggml-{base-q5_1,small-q8_0}.bin https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-<同>.bin` | `ggml-base-q5_1.bin` 59 707 625 B、`ggml-small-q8_0.bin` 264 464 607 B |
| 网格 | `sh /tmp/t58-bench.sh` | `artifacts/grid-3rep.tsv` |
| 明细/长度 | `sh /tmp/t58-bench2.sh` | `artifacts/length-and-load.log` |
| 5 复跑 + 换算 | 内联（见 `artifacts/refine-5rep-and-conversion.txt` 头注） | `artifacts/refine-5rep-and-conversion.txt` |
| partial 源码证据 | 只读 `grep -n`/`sed -n` 于 `build/sync-stevia-20261129` | `artifacts/stevia-partial-evidence.txt` |
| CER/中位聚合 | 内联 python（Levenshtein 对齐，参考文本 19 字） | 见 §1.1 表 |

**未改设备、未改仓内受版本管理的文件**（本轮只新增 `reports/t58-*.md` 与 `reports/artifacts/t58-voice-rtf-20261130/`；`build/` = 仓外软链 `~/elden-cache/build`，已在 `.gitignore`）。

## §2 诚实边界（未闭环项）

1. **k 是单点标定**：唯一锚点 = 11-30 那次 small-q5_1/t4/VAD 的 6.28–6.37 s 墙钟，且墙钟含 ssh+su+冷读（O 只能估）。O 在 400–1000 ms 之间摆动 ⇒ 端侧预测带 ±5–8% 系统误差；叠加 ARM kernel 差异，A/B/C 的预测应按 **±20%** 读。
2. **q8_0 在 ARM 上的相对优势未证**（x86 上 good 是 AVX2 kernel 特性；ARM NEON + dotprod 下 q8_0 通常也优于 q5_1，但幅度未知）⇒ 候选 A 的排名**可能掉到与 B 持平**。
3. **设备 8 核是异构**（SM8750：2 prime + 6 perf）：`-t 8` 在 big.little 上收益常小于同构，预测里假设「4→8 线程 = 主机的 1.6×」属乐观；保守下界按 1.4× 读 ⇒ B ≈ 4.5 s、A ≈ 3.7 s。
4. **partial 的所有数字都是形状推算，没有一次实跑**；尤其「单飞 worker 期间 recv 循环是否会被 125 ms×累积 缓冲」未压测（`appsink max-buffers=2 drop=true` 由上游丢弃，但要实测会不会丢语音）。
5. **参考文本的权威性**：19 字基线来自 whisper.cpp 仓样例句公认转写，本轮未做人工听审；CER 只用于候选项之间横向比较。
6. 本轮**没有**跑 `check-doctor`、没动 `docs/STATUS.md`/`TASKS/`（lane 边界），也没把任何数字写回 T58 台账。
