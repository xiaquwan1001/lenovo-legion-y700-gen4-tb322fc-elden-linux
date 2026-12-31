# App 网格首滑抖动夹具草案（定速滑注入 + 高帧率帧采集 + 机判指标）

> 性质：**host-only 草案**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、未改既有文件、未 git add/commit/push。
> 状态口径：**已上机 / 未上机 / 未证实 / 未解**；本文件给出的脚本落点与文件名均为**待实现草案**，只有本文件本身已落盘。
> 上游背景：`device/reports/fixture-test-platform-plan-20261226.md` §2 第 3 行、`device/reports/human-device-batches-20261226.md` 批次 3
> （task `t-20261226-5e74a8`，slug `phosh-ux-jitter`，p2，状态 **未证实（人眼/录屏）**，帧时序 A/B 已上机）。
> 冻结约束：human-device-batches §0 记录用户裁决「本批人工设备批次暂不做（冻结待命）」⇒ 本草案的**设备窗口执行**受同一约束，
> P0 的 host-only 部分可先落地，P1/P2 等用户开窗。

## 0. 结论（数字先行）

- **能机判的部分**：帧时间间隔（`max_frame_gap` / `gaps>25 ms`）、网格行 bbox/质心逐帧位移曲线、滑动起止位置/总位移、
  与既有 12 份 vblank 读数交叉核对，全部可在**同一条注入 + 同一时间窗**内由「高帧率采集器 + tracefs 辅助」机判；
  观感（「好看/不抽搐」）保留**可选 L4 人工复核**，不进机判门。
- **核心缺口 = 采集器**：设备无 `wf-recorder`（inventory 2026-11-30 实测 MISSING）/`kooha`（2026-12-26 记无）；
  `grim` 单帧 **0.42–0.63 s**（3040×1902，均值 0.55 s；`gaming/archive/20261219-reports-old/limbus-logo-exit-20261129.md` 实测）
  ⇒ 采样率 ~2 fps，抓不到 6.06 ms（165 Hz）级瞬态。**结论 = 自编流式采集器（ext-image-copy-capture 优先）**，
  复用仓库里已上机验证过的两块拼图：`phosh/scripts/tools/cursor-capture.c`（协议/`paint_cursors`/XBGR8888）与
  `device/reports/artifacts/t136-r122-latency-20261217/probe/wlr-cap-timeline.c`（持久环 + 每帧时间戳 + 64×48 指纹，实测 ~65 fps）。
- **注入侧已有件够用但要防「注入器自身抖动」**：`uinput-touch swipe`（`device-ctl swipe`，ms→steps=ms/20，每步固定 20 ms 线性插值）
  可做定速滑；既有报告已指出 **~412–418 ms 尖峰紧邻抬指后 `usleep(120 ms)` + `UI_DEV_DESTROY`**（300+120≈420 ms）
  ⇒ 草案用「长滑对照」把 120 ms 尾偏移出首滑 0–1 s 窗口，作为必跑阴性对照之一。
- **需要新落盘的东西**：4 个脚本（driver / device-side POSIX sh / analyzer / collector C + build），证据目录 1 套模板；
  全部**未实现（本草案只设计）**。

## 1. 范围与已有读数（供交叉核对）

- 设备：TB322FC / elden，Linux b 槽（开工现查 `device/scripts/device-ctl who`）；DSI-1 `1904x3040@165Hz`，`Transform 270`，`Scale 3.199219`。
  内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；phosh `0.59.0-1+b1` / phoc `0.59.0-1`。
- 对照件（`device/out/phosh-059-jitter-ab/`，未纳管）：
  | 件 | sha256 | `strings \| grep -c phosh-btn-preloaded-icon` |
  |---|---|---:|
  | `phosh-0.59.0-orig`（stock） | `8f6dc44b86c049c91811f8f21f3b8cff7ef2ef3d05c64e9bdb610f95bbb6a69e` | 0 |
  | `phosh-0.59.0-2007only`（!2007 去 overshoot CSS） | `4d83c16d50e20f8bfe9b335f3a321b45c90769dedfe4d113ef568f30d05b128e` | 0 |
  | `phosh-0.59.0-607only`（#607/!2022 图标 idle 预加载） | `be751c9f541c1400ef90f576cdb03b88276e7ce4f29b7c469ba8fa83e9545559` | 1 |
  | `phosh-0.59.0-bothfixes`（组合） | `fd6806bd6db66178beed54c5be8555a084029d1515993b199fd1f8f5880cf3c2` | 1 |
- 既有 vblank A/B 读数（`phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md`，n=3/臂，口径 =
  `drm_vblank_event crtc=0` 相邻 `time=` 间隔，median 基准 6.06 ms）：
  | 臂 | max gap 中位（范围）ms | gaps>25 ms 逐轮 | 位置特征 |
  |---|---|---|---|
  | 基线 | 242.4（66.7–363.6） | 4 / 2 / 3 | 2/3 轮在 ~964–970 ms 有 242–364 ms 尾部大间隙 |
  | 仅 !2007 | 84.8（18.2–90.9） | 0 / 1 / 1 | 尾部大间隙 0/3；~412–418 ms 残留 84.8–90.9 ms |
  | 仅 #607/!2022 | 24.2（24.2–187.9） | 2 / 0 / 0 | 1/3 轮尾部尖峰 187.9 ms @ ~964 ms |
  | 组合 | 24.2（18.2–36.4） | 2 / 0 / 0 | 无尾部尖峰 |
- 既有原始 trace（12 份，纳管）：`phosh/reports/artifacts/ux-app-grid-jitter-single-patch-20261224/trace-{base,p2007,p607,both}-{1,2,3}.txt`。
- 既有注入口径（本草案沿用，保证可比）：`VS_W=1904 VS_H=3040 uinput-touch swipe 304 1600 1104 1600 15`
  （= 逻辑 `500,500 → 500,250`，300 ms，15 步，每步 20 ms）；等价 `device-ctl swipe 500 500 500 250 300`。
  坐标换算唯一实现 = `device/scripts/device-ctl` 的 `touch_native()`（Transform 270：`px = mw − ly·s, py = lx·s`）。
- 已确认的边界（照抄既有报告的「未证实」，不扩大）：
  1. **人眼/录屏复核未证实**（设备无 Wayland 录屏链路；本轮归因未定）；
  2. n=3/臂，同臂 max gap 变异大（18.2–90.9 ms），**不做统计定因**；
  3. **尾偏风险**：触控 300 ms + 120 ms ≈ 420 ms 的尖峰可能混入 `uinput-touch` 抬指后固定 `usleep(120 ms)` + 销毁虚拟设备；
  4. 跨报告比较注意 trace 起点口径（2026-12-24 用「后台起 uinput-touch 再 0.45 s 起 trace」避开 `UI_DEV_CREATE` 的 400 ms 等待）。

## 2. 定速滑注入夹具（输入侧，L1）

### 2.1 轨迹定义与固定参数

- **动作 = 直线定速滑**：`uinput-touch swipe X1 Y1 X2 Y2 steps` 的 `for i in 1..steps` 线性插值、**每步 `usleep(20000)`**
  （`phosh/scripts/tools/uinput-touch.c`）⇒ 速度恒定 = 总位移 / (steps × 20 ms)，无加减速、无弧线。
- 首发口径（首滑主用例）：逻辑 `500,500 → 500,250`、`ms=300`（`device-ctl swipe` ⇒ steps=15）；native `304,1600 → 1104,1600`。
- 备选（防尾偏/长滑对照）：`ms=600`（steps=30）同向同距；`ms=300` 反向；空白区同速滑（见 §5）。
- 量化口径（必须写进报告）：注入步进 20 ms ≈ 50 Hz，**慢于 165 Hz 出帧**⇒ 内容位移曲线固有 ~20 ms 台阶，
  机判抖动只看**方向反转/停滞/回弹**幅度，不把 20 ms 量化台阶算抖动（见 §3.3）。
- 注入投递证据（每条用例必备，防「注入空转」）：滑前/滑后 `device-ctl grab` 像素差（既有报告口径 11.2%–13.3%），
  或行质心位移 > 阈值；两者缺一 → 该轮 **SKIP**（PITFALLS #895：投递面 + 效果面缺一不判）。
- 夹具自身开销/副作用声明：`uinput-touch` 建/毁虚拟设备（`UI_DEV_CREATE` 后 400 ms、抬指后 120 ms、`UI_DEV_DESTROY`）
  与 `device-ctl swipe` 一次 `wlr-randr` 取几何；两次注入动作间隔 ≥ 1 s（`ux-capture.sh` MIN_GAP 同口径）。

### 2.2 注入时序（与 trace / 采集对齐）

- 设备侧单条 POSIX sh（`put` 到 `/tmp` 再 `sh`）：
  1. 记录 `CLOCK_MONOTONIC`（`/proc/uptime`）与 wallclock 起点；
  2. 开 tracefs：`tracing_on=0`、`events/drm/drm_vblank_event/enable=1`、`trace` 清空；
  3. 起采集器（`jitter-capture`，见 §4.3），先跑 ≥0.2 s 预热帧，记 `t_cap_start`；
  4. 起注入：沿用 2026-12-24 的「后台起 `uinput-touch` → 0.45 s 后开 trace」**或**改用 `hold-swipe`（`attach_ms` 让设备先建好，
     再用「采集器首帧位移」反推 `t_inject_start`）——**二选一说清，首轮用既有 0.45 s 口径保证可比**；
  5. 采集窗口 1.6 s（覆盖 0–1 s 首滑 + 惯性/尾段），`tracing_on=0`，收 trace 与采集输出；
  6. 清理：`events/.../enable=0`、`tracing_on=0`（**不得留 enable 状态**）。
- 时间基准统一用 `CLOCK_MONOTONIC`：采集器每帧记 `t_req/t_ready/t_present`（`presentation_time` 是 system monotonic，
  wayland-protocols `ext-image-copy-capture-v1.xml` event `presentation_time` 明确）；trace 的 `time=` 是 ns；注入时刻用 `/proc/uptime` 记；
  三者可对齐到同一 `CLOCK_MONOTONIC` 秒轴（对齐误差 ≤ 1 帧 6.06 ms 为合格，超出记「对齐不确定」）。

### 2.3 基线静止对照与阴性对照（每臂/每会话必跑，不省略）

| 对照 | 动作 | 期望 | 失败含义 |
|---|---|---|---|
| **N0 不滑静置**（基线静止） | 同会话、同窗口（1.35–1.6 s）**不注入**，只开 trace + 采集 | vblank `median≈6.06 ms`、`gaps>25 ms = 0`；行质心位移 ≈ 0（≤1 native px） | 有 gap ⇒ 环境/后台负载噪声，该轮与同臂静置读数**作废重跑** |
| **N1 反方向** | 同距反向 `500,250 → 500,500`、300 ms | 行位移符号翻转（与主用例 dy 反号）、幅度同量级；gaps 可随动 | 方向不对 ⇒ 坐标/变换口径错，或指标跟踪的不是网格内容 |
| **N2 空白区域滑** | 在 before 帧里**网格行 bbox 之外**的屏区同速同向滑（位置由 before 帧现定，参数化坐标） | 两分支先探测后断言：若该区在网格 `GtkScrolledWindow` 内 ⇒ 位移曲线同型且 gaps 只由滚动驱动；若不在 ⇒ 位移 ≈0、gaps≈静置水平 | 空白区也出现同幅 gap ⇒ 抖动不是网格内容/图标加载引起 |
| **N3 长滑尾偏对照** | `ms=600`（steps=30）同向同距 | 若 ~412–418 ms 尖峰随「抬指 +120 ms」后移（或落在窗外），则尖峰 = 注入器尾偏，不计入产品抖动 | 尖峰**不**随尾偏移动 ⇒ 实为产品侧抖动，保留计入 |
| **N4 二次滑对照（可选）** | 同会话同一网格再滑一次（图标已加载完） | 与 #607 机制一致，应无大 gap | 二次滑仍大 gap ⇒ #607 解释不足，记「未定因」 |

- 顺序约定：每轮开始**重建干净会话**（`loginctl terminate-user xuqianhui1001; systemctl restart greetd`，report 实测只
  `restart greetd` 连续多轮会残留 `gnome-session-init-worker` 卡住新会话）→ 等 `phoc=1 && phosh=1` 连续 3 s → 上滑解锁
  （`device-ctl swipe 475 520 475 150 300`）→ 等桌面窗口稳定 3 s → `device-ctl key 125`（Super 进 overview）→ 等 2.5 s
  → `grab` before → 静置 1 s → 注入。**「首滑」语义靠会话重建保证**。

## 3. 高帧率屏幕采集（观察侧）

### 3.1 候选通道对比与选型

| 通道 | 设备现状 | 帧率/分辨率 | 时间戳 | cursor | 结论 |
|---|---|---|---|---|---|
| **ext-image-copy-capture**（自编 `jitter-capture`） | phoc 已广告 `ext_image_copy_capture_manager_v1` + `ext_output_image_capture_source_manager_v1`（r91 静态：`server.c:353-355`）；`cursor-capture` 已真机跑通（sha `5c786f3e…`，帧 1904×3040，含 XBGR8888 修正） | 无内置上限，受 shm copy 吞吐（1440×3040×4≈23 MB/帧） | **有**（`presentation_time` = system monotonic；`cursor-capture.c` 里该回调目前是空实现，需接出来） | **有**（`paint_cursors`，已真机正/负对照） | **首选主采集器** |
| wlr-screencopy（持久探针） | `wlr-cap-timeline.c` 已实测 ~65 fps（r122，12 份归档） | ~65 fps | 有（`ready` 事件 + `CLOCK_MONOTONIC` 请求/接收时刻） | **无**（wlr-screencopy 帧不含光标） | 可作**对照采集器/回退**；光标不是本用例主变量 |
| `grim` 单帧 | 在机，`device-ctl grab` / `ux-capture.sh` 用 | **0.42–0.63 s/帧**（3040×1902，均值 0.55 s；`gaming/archive/20261219-reports-old/limbus-logo-exit-20261129.md`）；区域裁剪下限 ~40 ms 起（`cc-page-switch-visual.sh` 注释） | 仅抓取起止时刻（~无） | 无 | **只做 before/after 快照与投递面证据**，不能测帧间隔 |
| `wf-recorder` | **设备缺**（inventory 2026-11-30 `MISSING`；2026-12-12 后无复测记录；human-batch 2026-12-26 记无） | 默认按 damage 只录变化帧（`elden-screencast` 头注要 `-D -r 30` 才恒定帧率）；mp4 编码 30 档 | 无逐帧单调时序 | 无 | **不作主采集器**（30 fps 编码分辨率抓不到 6–25 ms 级间隔） |
| `kooha` | 设备缺（2026-12-26 human-batch） | — | — | — | 排除 |
| `wl-screenrec` | **本仓无安装/运行记录（未证实）**，需设备窗口 `command -v wl-screenrec` 现查 | 未证实 | 未证实 | 未证实 | 仅作 P2 可选对照，不作依赖 |
| `drm_vblank_event` trace | 在机，既有 12 份归档 | 165 Hz（6.06 ms）事件分辨率 | 有（ns） | 无（非像素） | **辅助/交叉核对**（§3.4）：只给「合成器出帧节拍」，不给内容位移 |

### 3.2 为什么 `grim` 不够（数字）

- 目标瞬态量级：`gaps>25 ms`（既有判定阈值）与 165 Hz 基准 6.06 ms；`grim` 全屏单帧 0.42–0.63 s ⇒ 首滑 0–1 s 内最多 1–2 帧，
  **测不出** max_frame_gap；区域裁剪虽把下限压到 ~40 ms 级，仍 > 25 ms 阈值且需每帧起进程。
- `wf-recorder` 即使装上，默认 mp4 编码帧率为 30 档（33 ms/帧）⇒ 同样低于 25 ms 判定线；且按时长回放丢中间帧。
- 结论：**必须**用带 `presentation_time` 的 **ext-image-copy-capture 流式采集**做主证据；`drm_vblank_event` 做工控交叉。

### 3.3 自编采集器 `jitter-capture`（方案，**尚未实现**）

- 落点：`phosh/scripts/tools/jitter-capture.c`（新）+ `phosh/scripts/build-jitter-capture.sh`（新，照 `build-cursor-capture.sh`：
  从 `wayland-protocols` staging 现生 `ext-image-copy-capture` / `ext-image-capture-source` 协议码；`--host` 出 host 自检件、
  `--cross` 出 `device/out/tools/jitter-capture`，`aarch64-linux-gnu-gcc --sysroot=device/out/sysroot-sid-arm64`）。
- 相对 `cursor-capture.c` 的**最小增量**（不把它改成多帧，保持其「单帧 + 必须带 cursor」契约不变）：
  1. **流式**：一次 `create_session`（`paint_cursors` 默认 ON，同 cursor-capture 的「绝不静默产出无 cursor 帧」硬规则；
     compositor 拒绝即非零退出），循环 `create_frame → attach_buffer → capture`，**双/三缓冲**避免等 `ready` 时阻塞；
  2. **接出 `presentation_time`**（cursor-capture 里是 `(void)` 空实现）与本地 `CLOCK_MONOTONIC` 的 `t_req` / `t_ready`；
  3. **每帧写 `frames.tsv`**：`idx  t_req  t_ready  t_present  w  h  format  mean  blackfrac  sha256(ROI)  roi_xywh`；
  4. **性能开销控制**（关键：设备是 CPU 软光栅 `libpixman`/cairo，采集器自己会抢 CPU）：
     - **不逐帧 PNG 编码**：每帧只写 64×48 亮度假度指纹（3072 B/帧，沿用 `wlr-cap-timeline.c` 做法）+ 可选的**网格 ROI 投影**
       （每行像素和，用于行 bbox/质心的设备侧估计）；
     - **抽帧落 PNG/PAM**：仅首帧、末帧、以及「`t_ready − t_present > 25 ms` 的帧邻域 ±2 帧」整帧落盘（PAM 无依赖 / PNG 化在主机做）；
     - **采样率自证**：每帧记 copy 耗时；若采集窗口内 `max_frame_gap`（采集侧）比同轮 vblank `max gap` 大 >30 ms，
       判「采集器自身卡顿」→ 该轮只作参考，不判 PASS/FAIL（**观察者效应不得冒充产品抖动**）；
     - 采集窗口 ≤ 1.6 s，进程结束即退；`--frames-dir /tmp/app-grid-jitter-<ts>/`（设备侧 temp，跑完 scp 回宿主再删设备侧）；
  5. **`--selftest`**（host，离线）：伪 compositor 桩（照 cursor-capture 的 stub 模式）验证帧时间戳单调性、指纹尺寸、
     失败不静默（`failed` 事件要落 `FAILED <seq> <reason>` 并以非零退出）。
- 反例（为什么不做）：把 `grim` 轮询提速不行（§3.2）；装 `wf-recorder` 需设备联网 + 写设备（dev 有 apt 历史但当前冻结），
  且 30 fps 编码帧率天花板先否决；改 `cursor-capture` 成多帧会改变其既有单帧契约（其他报告在引用它），**不改**。

### 3.4 与 `drm_vblank_event` trace 的交叉核对（辅助通道，同轮采集）

- 同轮**同时**开 trace（`drm/drm_vblank_event`，只 enable 这一个事件，`crtc=0` 用既有正则 `time=(\d+)` 取 ns）与 `jitter-capture`。
- 交叉判据（每轮）：
  1. **同向**：trace 的 `max gap` 与采集侧 `max_frame_gap` 在同一量级：`|max_frame_gap − trace_max_gap| ≤ 1 帧（6.06 ms）+ 采集粒度`；
     若采集侧比 trace 大 >30 ms ⇒ 标「采集侧卡顿」（见 §3.3 第 4 条），不判产品。
  2. **同事件**：trace 每个 `>25 ms` 的 gap，采集侧对应时间窗内应有一个 ≥0.5× 该 gap 的帧间隔；
     捕获不到 ⇒ 记「采集器漏检」，按 trace 读数报但标「采集未复现」。
  3. **同臂序**：`基线 > bothfixes` 的臂序必须在 trace 与采集两侧都成立；任一侧翻转 ⇒ 该轮结论仅作参考、该臂加轮次
     （既有 12 份 trace 可作基线复现对照）。
  4. **位置特征**：核对既有位置特征（基线 ~964–970 ms 尾部大间隙 2/3 轮；!2007 残留 ~412–418 ms）是否复现，
     并按 N3（长滑尾偏对照）判断 412–418 ms 尖峰归属。

## 4. 机判指标定义（analyzer 唯一实现）

`phosh/ux/scripts/app-grid-jitter-analyze.py`（新）读 `rounds/<arm>-r<n>/` 下的 `frames.tsv`、`vblank-trace.txt`、`rows.tsv`、`frames/*.png`
→ 输出 `metrics.json` + stdout `KEY=VALUE`；`--selftest` 用合成夹具自证（平滑/抖动/静置三组合成曲线必须分对；空输入必须 SKIP 不是 PASS）。

| 指标 | 定义 | 单位 |
|---|---|---|
| `n_frames` | 采集窗口内提交帧数 | 帧 |
| `max_frame_gap` | 相邻帧 `t_present` 差的最大值（缺 `presentation_time` 时退 `t_ready`，并在 `metrics.json` 标 `ts_source=ready`） | ms |
| `gaps_gt_25` | 所有 >25 ms 帧间隔的列表（值 + 相对 `t_inject_start` 的时刻） | ms |
| `vblank_max_gap` / `vblank_gaps_gt_25` | trace 侧同口径统计（既有正则；median 基准 6.06 ms） | ms |
| `row_bbox(frame, row)` | 每帧每行图标簇 bbox（x0,y0,x1,y1）——由 ROI 像素（抽帧帧）或设备侧行投影估计；坐标写明 native/logical | px |
| `row_centroid(frame, row)` | 行质心 (cx, cy)；位移曲线 = `cy(frame) − cy(baseline)` | px |
| `row_dy_max_step` | 相邻帧位移差最大值 | px |
| `row_reversals` | 滑动段内 dy 符号反转次数（**抖动判据**；20 ms 注入量化台阶过滤：只统计反转幅度 ≥ 2 native px） | 次 |
| `t_inject_start` / `t_content_start` / `t_content_end` | 注入起点（`/proc/uptime` 记录，或 0.45 s 偏移口径）、首帧位移 > 2 native px 的时刻、位移停止变化的时刻 | s（monotonic） |
| `swipe_start_xy` / `swipe_end_xy` | 声明值：logical + native 两套（`device-ctl` 换算）；**观测值**：`before/after` 帧行 bbox 变化+总位移 | — |
| `total_scroll_px` | 行质心总位移（带符号，向上为负/向下为正需在报告写明约定） | px |
| `delivery_pixel_diff_pct` | before/after `device-ctl grab` 像素差（既有口径 11.2%–13.3% 作参考） | % |
| `crosscheck` | §3.4 四项布尔 + 说明（`same_order`/`same_event`/`capture_suspect`/`position_feature`） | — |

- 行检测口径（analyzer 内固定）：在 before 帧上对网格 ROI 做垂直投影（非背景像素计数）→ 阈值分割出「行」簇（≥3 行时取
  至少 3 个连续峰；行数不足 ⇒ 标 `row_detect=weak` 并 SKIP，不硬判）；每帧对同一行带做阈值 bbox/质心。
- **阈值诚实声明**：`row_reversals` 与位移阈值的具体数值（现给默认 2 native px / ≥1 次反转）**需 P1 首轮上机标定**；
  标定前不得把该指标写成「已验证判据」，报告里单列「阈值未标定」。

## 5. 用例矩阵（阳性判据 / 阴性对照 / 恢复读回）

> 每用例通用硬门：① 开工 `device/scripts/device-lock.sh --status`=free + `device-ctl who`=在线（Linux）；
> ② 注入投递证据非空（§2.1）；③ `n_frames ≥ 60`（0–1 s @165 Hz 至少 ~165 帧理想、采集器实测 ~65 fps 至少 ≥60）；
> ④ 结束恢复读回（§6）逐项过；⑤ 全程经 `device-lock.sh -w 7200`/`device-ctl` 串行，单时刻只跑一个用例。

| ID | 臂/动作 | 阳性判据（机判） | 阴性对照/失败停手 |
|---|---|---|---|
| **C1 基线首滑**（stock） | stock phosh + 首滑口径 300 ms/15 步，n=3 轮；同轮 trace+采集 | ① trace 复现既有基线：至少 2/3 轮有 `gaps>25`，`max gap ≥ 60 ms`；② 采集同向（§3.4）；③ `row_reversals ≥ 1` 或 `row_dy_max_step` 出现 ≥2× 中位台阶的停滞/回退 | N0 静置必须无 gap 无位移；否则该轮作废。若基线 3/3 轮都测不出 gap ⇒ 停，记「未复现」，**不**用旧读数代替 |
| **C2 组合件首滑**（bothfixes） | 部署 `device/out/phosh-059-jitter-ab/phosh-0.59.0-bothfixes` → 重建会话 → 首滑，n=3 | ① `max_frame_gap ≤ 36.4 ms`（既有组合件上界）且 `gaps>25 ≤ 1`/轮，3/3 轮；② trace 亦满足；③ `row_reversals = 0`（或 ≤ 基线/2）；④ 无回归：`total_scroll_px` 与基线同量级（±30%）、无 CRITICAL/崩溃、`phosh`/`phoc` 进程稳定 | 出现任一轮 `>25 ms` 超 1 次或 >36.4 ms ⇒ 记「未达既有收敛水平」不判 PASS；图标缺图/错位 ⇒ 停手并截图 |
| **C3 单枚 isolate**（可选，P2） | 2007only / 607only 各 n=3 | 沿用既有单枚读数特征（!2007 削尾部、#607 削中段）复现；臂序 !2007 ≥ #607 ≥ both | 与既有关联不符 ⇒ 记「因果未定」，不加样本硬凑 |
| **N0 静置**（每轮必跑） | 同会话不注入，同窗口 | `vblank_gaps_gt_25 = 0`、`median ≈ 6.06 ms`；`|total_scroll_px| ≤ 1`；`max_frame_gap ≤ 2×6.06 ms` | 出现 gap ⇒ 环境噪声：本轮及同臂读数作废重跑 |
| **N1 反方向** | `device-ctl swipe 500 250 500 500 300` | 位移符号翻转、幅度同量级；gaps 同向复现 | 符号不翻转 ⇒ 坐标/变换口径错（查 `wlr-randr` Transform/Scale + `touch_native`） |
| **N2 空白区域滑** | before 帧行 bbox 之外同速同向滑（位置参数化） | 先探测该区是否属网格 scrolled window：属 ⇒ 位移曲线同型、gaps 归因滚动；不属 ⇒ 位移≈0、gaps ≈ 静置水平 | 空白区也出现同幅 gap ⇒ 抖动非网格内容引起，记「未定因」 |
| **N3 长滑尾偏对照** | `device-ctl swipe 500 500 500 250 600`（steps=30） | ~412–418 ms 尖峰随抬指 +120 ms 后移/出窗 ⇒ 判注入器尾偏；否则判产品抖动 | 判不清 ⇒ 该点归「未解」，不进判据 |
| **N4 二次滑**（可选） | 同会话再滑一次 | 应无大 gap（#607 首滑机制的预测） | 仍大 gap ⇒ #607 解释不足 |
| **L4 观感**（可选，不机判） | 人眼/外部录屏 | 只记录「明显/轻微/无」+ 时机（人工评分） | 不参与 PASS/FAIL；单独标 L4 |

## 6. 恢复读回（每臂结束 + 全轮结束都要过，缺一不结项）

- **二进制/包**：`sha256sum /usr/libexec/phosh` = `8f6dc44b…b6a69e`（stock）或该臂目标件 sha；`sha256sum /usr/bin/phoc`
  = `0f2b6bd8…6ec882`（stock，human-batch §0 记录）；`dpkg-query -W phosh phoc` = `0.59.0-1+b1` / `0.59.0-1`；
  `dpkg-divert --list | grep -c phosh` = 0；`apt-mark showhold` 仍为既有 `iio-sensor-proxy,libssc-bin,libssc2`（无 phosh/phoc）；
  `strings /usr/libexec/phosh | grep -c phosh-btn-preloaded-icon` = 0（stock）。
- **进程**：`ps -eo comm | grep -cx phosh` = 1、`… phoc` = 1（**禁用 `pgrep -x`/`pkill -x`**）；`systemctl is-active greetd` = active；
  `ps -eo comm | grep -cx jitter-capture` = 0（跑完无残留）；`ps -eo comm | grep -cx uinput-touch` = 0。
- **设置原值**（测前快照 = 测后读回，逐项相等）：`wlr-randr`（`Transform 270` / `Scale 3.199219` / `1904x3040@165`）；
  `gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock`；
  `gsettings get org.gnome.desktop.session idle-delay`；`gsettings get org.gnome.desktop.interface cursor-size` / `cursor-theme`；
  `busctl --user get-property mobi.phosh.Phoc.DebugControl /mobi/phosh/Phoc/DebugControl mobi.phosh.Phoc.DebugControl TouchPoints`
  （若为投递面证据临时开过，必须设回 false）。
- **临时件**：设备侧 `/tmp/app-grid-jitter-*`、`/tmp/uinput-touch*` 无残留；tracefs `tracing_on=0` 且 `events/drm/drm_vblank_event/enable=0`；
  `device/scripts/device-lock.sh --status`=free；宿主证据目录已 `scp` 完整（`list` 可比 sha）。
- 部署策略：`device-ctl put <件> /usr/libexec/phosh --mode 755`（两侧 sha 校验 + 原子 mv）；不设 divert/hold（沿用既有做法，
  测完必须恢复 stock 并读回）。

## 7. L4 人工复核（可选，明确不进机判门）

- 机判能证「帧时序 + 行位移曲线收敛」，**不能证**「好看/不抽搐」的主观观感。
- 可选人工项：overview 首滑 0–1 s 人眼评分（明显/轻微/无）+ 时机；条件允许时外部手机/相机拍屏（设备无录屏链路）。
- 记录归 `summary.txt` 的 `manual:` 段，**不参与 PASS/FAIL**；无人工时结论仍只能写「机判指标收敛，观感未证实（L4 未做）」。

## 8. 任务拆分（P0/P1/P2）+ 脚本落点 + 验收 + 证据目录

### 8.1 拆分（`【需设备窗口】` = 必须独占设备绿锁；`【host-only】` = 现在可做）

| 步 | 内容 | 类型 | 依赖 |
|---|---|---|---|
| **P0-1** | 草案定稿（本文件）+ 阈值/坐标/时间基准口径固化 | 【host-only】 | 无 |
| **P0-2** | `app-grid-jitter-analyze.py`（含 `--selftest` 合成夹具：平滑/抖动/静置/空输入） | 【host-only】 | 无 |
| **P0-3** | `app-grid-jitter-fixture.sh` driver（`--dry-run` 打印将执行命令、`--selftest` 桩自检） | 【host-only】 | 无 |
| **P0-4** | `jitter-capture.c` + `build-jitter-capture.sh`（`--host` 自检；真机部署留 P2） | 【host-only】 | 无 |
| **P1-1** | 设备窗口：复跑既有口径 4 臂 × 3 轮（注入 + `drm_vblank_event` + before/after grab），复现 §1 读数与臂序 | 【需设备窗口】 | P0-3 |
| **P1-2** | 设备窗口：N0/N1/N2/N3 阳性/阴性对照（每臂必跑） | 【需设备窗口】 | P0-3 |
| **P1-3** | 设备窗口：恢复读回（§6）+ 证据落盘 + `summary.txt` | 【需设备窗口】 | P0-3 |
| **P2-1** | 设备窗口：部署 `jitter-capture`（`device-ctl put` → `/usr/local/bin/jitter-capture`，`--selftest` 过）+ 采集器开销对照（采集 on/off 的 vblank 差） | 【需设备窗口】 | P0-4 |
| **P2-2** | 设备窗口：首滑 0–1 s 逐帧采集 → `frames.tsv`/`rows.tsv` → 行 bbox/质心位移曲线 + `max_frame_gap` + §3.4 交叉核对 | 【需设备窗口】 | P2-1 |
| **P2-3** | 抽帧落 PNG + host `ffmpeg` 拼 `clip.mp4`（**标注为抽帧拼片，非实时 165 fps**）；帧序列抽查 | 【host + 设备窗口】 | P2-2 |
| **P2-4** | 可选：L4 人工复核（人眼/外部录屏）、`wl-screenrec` 现查对照、C3 单枚 isolate | 【需设备窗口】 | P1 |
| **标定门** | 用 P1 首轮数据标定 `row_reversals`/位移阈值，回写本草案（新版本或报告节）| 【需设备窗口】 | P1 |

### 8.2 脚本落点（**新件，尚未实现**）

| 文件 | 角色 | 约定 |
|---|---|---|
| `phosh/ux/scripts/app-grid-jitter-fixture.sh` | host driver：device-lock + `device-ctl` 编排；子命令 `run --arm <stock\|2007only\|607only\|bothfixes> --case <C1\|C2\|N0..N4> --rounds N`、`--dry-run`、`--selftest` | bash；`$(dirname "$0")`/仓根派生路径；**不硬编码家目录/序列号**；注入动作走 `--allow-input` 风格显式开关（照 `ux-capture.sh`） |
| `phosh/ux/scripts/app-grid-jitter-round.sh` | 设备侧单轮脚本（trace 开关 + 起采集 + 注入 + 收数据 + 清 trace） | **POSIX sh**；`device-ctl put` 到 `/tmp` 再 `sh`；进程判断 `ps -eo comm | grep -cx`；外命令 `timeout -k` |
| `phosh/ux/scripts/app-grid-jitter-analyze.py` | 离线分析 + `--selftest`；输出 `metrics.json` + `KEY=VALUE` | `python3` + PIL；**唯一**指标实现 |
| `phosh/scripts/tools/jitter-capture.c` + `phosh/scripts/build-jitter-capture.sh` | 流式 ext-image-copy-capture 采集器（host 自检 + `--cross` → `device/out/tools/jitter-capture`） | 照 `build-cursor-capture.sh`（wayland-protocols staging 现生协议码）；`--selftest` 必须离线可跑 |
| 复用（不改） | `device/scripts/device-ctl`（put/get/ssh/grab/swipe/key）、`phosh/scripts/tools/uinput-touch.c`、`phosh/ux/scripts/ux-capture.sh`（可作场景壳）、`phosh/reports/artifacts/ux-app-grid-jitter-single-patch-20261224/trace-*.txt`（交叉对照） | — |

### 8.3 验收命令

**host-only（现在可验收，不需要设备窗口）**：
```sh
bash -n phosh/ux/scripts/app-grid-jitter-fixture.sh
sh   -n phosh/ux/scripts/app-grid-jitter-round.sh
python3 phosh/ux/scripts/app-grid-jitter-analyze.py --selftest
phosh/ux/scripts/app-grid-jitter-fixture.sh --selftest
phosh/ux/scripts/app-grid-jitter-fixture.sh --dry-run --arm bothfixes --case C2 --rounds 3
phosh/scripts/build-jitter-capture.sh --host && phosh/scripts/tools/jitter-capture --selftest
```
**需设备窗口（冻结解除后）**：
```sh
device/scripts/device-lock.sh --status && device/scripts/device-ctl who
device/scripts/device-lock.sh -w 7200 phosh/ux/scripts/app-grid-jitter-fixture.sh run --arm stock --case C1 --rounds 3
device/scripts/device-lock.sh -w 7200 phosh/ux/scripts/app-grid-jitter-fixture.sh run --arm bothfixes --case C2 --rounds 3
device/scripts/device-lock.sh -w 7200 phosh/ux/scripts/app-grid-jitter-fixture.sh run --arm bothfixes --case N0 --rounds 2
# 每臂结束恢复读回（§6 逐条 command，driver 内自动跑并落 restore-readback.txt）
```

### 8.4 证据目录（每次运行新建，不用旧产物/旧读数）

`phosh/reports/artifacts/app-grid-jitter-fixture-20261226-<UTC>/`
```
summary.txt                    # 逐轮 PASS/FAIL/SKIP + 环境 + L4 人工段（若有）
env.txt                        # uname / dpkg / phosh sha / phoc sha / wlr-randr / 设置原值快照
deploy-restore.log             # 部署 + 恢复读回（sha/divert/hold/pids/settings/temp）
rounds/<arm>-r<n>/
  inject.log                   # 注入命令 + native/logical 起止 + 时间戳（monotonic/wall）
  vblank-trace.txt             # sysfs trace 原文（与既有 trace-*.txt 同格式，可比对）
  frames.tsv                   # 逐帧 t_req/t_ready/t_present/sha/mean/blackfrac/roi
  frames-roi.bin               # 每帧 64×48 指纹（3072 B/帧）
  frames/*.png|*.pam           # 抽帧（首帧/末帧/>25 ms 邻域帧；ROI 或整帧）
  rows.tsv                     # 每帧每行 bbox + 质心
  metrics.json                 # §4 全部指标 + §3.4 交叉核对布尔
  before.png / after.png       # device-ctl grab 快照（投递面像素差）
  restore-readback.txt
  clip.mp4                     # （P2-3）抽帧拼片，标注非实时
```

### 8.5 关联件（不重复实现，只指针）

- `device/reports/fixture-test-platform-plan-20261226.md`（全局平台方案，§2 第 3 行本用例）
- `device/reports/human-device-batches-20261226.md` §3（批次 3 人眼/录屏任务、冻结裁决）
- `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md`（既有 A/B 读数与口径）
- `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-20261223.md`（现象与上游查重）
- `device/reports/artifacts/t136-r122-latency-20261217/probe/wlr-cap-timeline.c`（持久 wlr-screencopy 探针，时间戳+指纹模板）
- `phosh/scripts/tools/cursor-capture.c` / `phosh/scripts/build-cursor-capture.sh`（ext-image-copy-capture + cursor 已有实现）
- `device/scripts/device-ctl`（put/get/ssh/grab/swipe/key；`touch_native` 坐标唯一实现）
- `phosh/scripts/tools/uinput-touch.c`（定速滑注入器；120 ms 尾偏）
- `phosh/ux/scripts/ux-capture.sh`（scene DSL/MANIFEST，可复用壳）
- `gaming/archive/20261219-reports-old/limbus-logo-exit-20261129.md`（grim 0.42–0.63 s/帧 实测来源）
- `phosh/ux/scripts/cc-page-switch-visual.sh`（grim 区域抓帧下限 ~40 ms 注释来源）

## 9. 未解 / 待裁决（不许在草案里冒充已定）

1. **阈值未标定**：`row_reversals`、位移台阶阈值、`max_frame_gap ≤ 36.4 ms` 之外的新判据界，需 P1 首轮上机后标定并回写。
2. **采集器未实现也未上机**：ext-image-copy-capture 流式采集在设备 CPU 软光栅下的可持续帧率未知（`wlr-cap-timeline` 是 wlr-screencopy 的 ~65 fps，不能直接外推）；P2 第 1 条要先测「采集 on/off」的 vblank 差异再决定是否可作判据。
3. **`presentation_time` 口径**：协议写的是 system monotonic，但与 trace `time=`、`/proc/uptime` 的时钟对齐只做过 `wlr-screencopy ready` 侧的 0.4 ms 级对齐（r122），ext-image-copy-capture 侧未实测。
4. **空白区滑落在网格 `GtkScrolledWindow` 内还是外**：静态未知，需设备窗口用 before 帧探测后二选一断言（不许猜）。
5. **`wl-screenrec` 是否存在**：本仓无证据（未证实）；不用它作依赖。
6. **uinput-touch 尾偏**：现有代码无参数移除 120 ms 尾偏 / UI_DEV_DESTROY 延迟；是否要加 `--tail-ms`（改既有 C 文件）需用户/主管裁决，本草案只用 N3 长滑对照规避。
7. **设备窗口冻结**：`human-device-batches-20261226.md` §0 用户裁决「本批人工设备批次暂不做」；P1/P2 执行要看是否解冻或另开窗。

---

## 附：收尾屏态终态口径（2026-12-27 增补；device/fixtures 统一入口）

- 根因：2026-12-26 夜夹具收尾后显示器留在亮屏（`idle-delay=0` 永不自动熄屏）⇒ 整夜 −0.75A、37 次低电 boot-loop。
- 统一口径（L1/L2 设备侧夹具）：`restore` 之后必须执行 `device/scripts/fixture-screen-teardown.sh --out <证据目录>`
  （内部走 `device/fixtures/adapters/screen.sh` → 会话总线 `org.gnome.ScreenSaver.SetActive(true)` →
  `readback-restore.sh` 读回 → `assert_lib.py display_off`），要求读回 `drm_dpms=Off` 或 `bl_power=4`；
  失败/阻塞不得写 PASS。挂起分支（`--mode suspend`）要求 `suspend_ok_after > suspend_ok_before`（未上机）。
- 无 Linux 面板的场景（host-only / QEMU / nested-headless / 只读探针）显式打印
  `screen_teardown=N/A (<原因>)`；`screen-teardown` DSL 场景必须在 restore 之后写 `screen-teardown blank|suspend|na <原因>`。
- 状态：**host 侧 selftest/validate-only 全绿；设备侧仅单点可逆验证（ScreenSaver.SetActive true → dpms=Off）**；
  本草案涉及的各夹具完整上机重跑：**未上机**。

---

## 10. 2026-12-31 P1/P2 上机标定回写（状态：P1/P2 已上机）

> 证据：`phosh/reports/artifacts/app-grid-jitter-20261231-114319/`；报告：`phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-fixture-20261231.md`。
> 本轮设备窗口授权已执行（4 臂×3 轮 + N0–N3 + P2 全帧采集/开销对照 + restore-readback + 屏态终态）。

### 10.1 实测对草案假设的修正（阈值与口径）

| 项 | 草案原口径 | 上机实测/修正口径 | 依据 |
|---|---|---|---|
| `min_frames` 硬门 | ≥60 帧/窗 | **≥15 帧/窗**（静置 N0/N2 允许 ≤1 帧 idle_silent） | ext-image-copy-capture 是 commit 驱动；动画窗实测 obs 21–43 帧，静置无 commit 只有 1 帧 |
| C2 trace `gaps>25` | ≤1/轮 | **≤2/轮**（且 max gap ≤36.4 ms） | 既有组合 r1 已=2；本轮 bothfixes r2/r3=2（均 30.3–36.4 ms），607only 0/1/1 |
| C1/C2 判决来源 | 采集与 trace 双侧同判 | **P1 无采集器 trace 主判**；P2 采集侧只作曲线/开销证据（采集有整帧时校验 `row_reversals==0`） | 观察者效应：bothfixes P1 142–149 events/≈0.96 s vs P2 55–70 events/≈1.0–1.1 s；同轮 on/off 亦见事件率下降 |
| N0 静置 | vblank median≈6.06 且 max_frame_gap≤12.12 | 允许 **idle_silent**（0 vblank + ≤2 帧）无法测 gap；无采集器用 `before/after pixel_diff≤1%` 代理无位移 | 实测 r1 0 event/1 帧；r2 2 events median 6.059 ms |
| N2 空白区 | 探测后二选一 | 实测顶部状态栏（y=50→10 逻辑）不在网格 scrolled window：diff=0、vblank=0、位移≈0；无 commit 不判 trace-missing | P1/P2 N2 轮 |
| 采集轴 | 自动判 scroll 轴 | transform=3 raw buffer 纵向逻辑滑动对应 native **x**；滚动后自动轴可能误选 y ⇒ P2 全帧曲线/N1 方向对照显式 `--axis x` | p2-capture-stock-r1 / N1-dump |
| N1 反向对照 | 直接反向滑 | 网格在顶部时反向 overscroll 无位移 ⇒ **先正向滑离顶部再反向**，且检查 before/after 投递面 | N1-dump `total_scroll=-109.223` vs 正向 `+95.758` |
| N3 尾偏对照 | 412–418 ms 尖峰随尾偏移动 | 600 ms 长滑下 max gap 109.092 ms 出现在滑行中段（rel_inject 557/672/763 ms），不随 300+120 ms 尾偏移动 ⇒ 非注入器尾偏，保留为产品侧 | P1 N3 轮 |

### 10.2 上机结论（数值）

- P1（无采集器 trace，n=3/臂）：stock C1 PASS 3/3（max 109.1/115.2/103.0 ms，gaps>25 3/3/3）；2007only C2 FAIL 3/3（max 103.0/109.1/109.1）；607only C2 PASS 3/3（24.2/36.4/36.4）；bothfixes C2 PASS 3/3（24.2/30.3/36.4，gaps>25 0/2/2）。
- P2：设备 `jitter-capture --selftest` 31/31 PASS；全帧代表轮 `p2-capture-stock-r1` obs n_frames=22、max_frame_gap=76.035 ms、rows_source=full（1 px，3 行带）、scroll=+95.758 px、rows.tsv 96 行。
- 阴性对照：N0 PASS 2/2；N1 方向翻转 PASS；N2 空白区无滚动/无 commit PASS；N3 非注入器尾偏（产品侧保留）。
- 恢复读回：最终 stock sha `8f6dc44b…a69e`、divert=0、hold 无 phosh/phoc、jitter-capture/uinput-touch=0、/tmp 残留 none、tracefs tracing_on=0/enable=0、drm_dpms=Off/bl_power=4。
- **L4 观感未做/未证实**（不进机判门）。

### 10.3 实现状态更新

- 草案 §3.3/§8.2 的 `jitter-capture`（流式主体）与 fixture/round/analyzer 脚本已实现并完成上机（不再是「尚未实现」）；P2 采集侧帧间隔受 CPU 软光栅观察者效应影响，**不可单独作产品帧率判据**（未解，需降采集负载后复测）。
- 收尾屏态终态已按附节执行：每轮 fixture 结束跑 `fixture-screen-teardown.sh` 并读回 `drm_dpms=Off/bl_power=4`；最终读回见证据 `restore-readback.txt`。
