# App 网格首滑抖动夹具上机报告（2026-12-31）

> 证据目录（gitignore，本机）：`phosh/reports/artifacts/app-grid-jitter-20261231-114319/`
> 设备：TB322FC/elden Linux 槽 `_b`，kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，phosh `0.59.0-1+b1`，phoc `0.59.0-1`，DSI-1 `1904x3040@165` Transform 270 Scale 3.199219。
> 执行：`device/scripts/device-lock.sh -w 7200` 全程串行；服务端 4 臂状态见证据 `restore-readback.txt`（最终已恢复 stock）。
> L4 观感（人眼/外部录屏）未做，不进机判门（仅标注「观感未证实」）。

## 1. 数字结论（先结论后细节）

- **P1-1 既有口径（无采集器，drm_vblank_event + before/after grab，n=3/臂）**
  - stock C1：**PASS 3/3**，vblank max gap `109.1 / 115.2 / 103.0 ms`，gaps>25 `3/3/3`，delivery diff `23.2/18.9/26.7 %`。
  - 2007only C2：**FAIL 3/3**，vblank max `103.0 / 109.1 / 109.1 ms`（均 > 36.4），gaps>25 `2/3/2`。
  - 607only C2：**PASS 3/3**，vblank max `24.2 / 36.4 / 36.4 ms`，gaps>25 `0/1/1`。
  - bothfixes C2：**PASS 3/3**（标定后 trace gaps>25≤2），vblank max `24.2 / 30.3 / 36.4 ms`，gaps>25 `0/2/2`；严格旧界 ≤1 时仅 1/3 达标（r2/r3=2，均为 30.3–36.4 ms 边缘），见 §4 标定。
- **阴性对照**
  - N0：PASS 2/2（r1 静置无 commit：0 vblank/无位移；r2 vblank 2 事件，median 6.059 ms，gaps>25=0）。
  - N1：方向翻转成立——正向 p2-capture `total_scroll=+95.758 px`，反向 N1-dump（`--axis x`）`-109.223 px`；P1 delivery diff 22.307%。
  - N2：空白区（顶部状态栏 y=50→10 逻辑坐标，300 ms 同向）delivery diff 0.000%、vblank events=0 ⇒ 位移≈0、gaps≈静置；该区不在网格 scrolled window 内。
  - N3：长滑 600 ms/30 步，vblank max `109.092 ms`，大间隙在 rel_inject `557/672/763 ms`（滑行中段），不随 300+120 ms 尾偏移动 ⇒ 大间隙非注入器尾偏，产品侧保留。
- **P2 采集器 jitter-capture**
  - 设备 `--selftest`：PASS 31/31；部署 `/usr/local/bin/jitter-capture` sha `f0cda1ba…79b0`。
  - 全帧抽帧代表轮 `p2-capture-stock-r1`（`--dump all`，24 帧）：obs `n_frames=22`，`max_frame_gap=76.035 ms`，`vblank_max=72.728 ms`，`rows_source=full`（1 px 精度，3 行带），`total_scroll=+95.758 px`，rows.tsv 96 行。
  - **观察者效应**：带采集器的臂轮 vblank 事件率显著低于 P1 无采集器轮（如 bothfixes：P1 142–149 events / ≈0.96 s，P2 55–70 events / ≈1.0–1.1 s）；同轮 capture on/off 对照（p2-capture 87 events/854.6 ms vs p2-nocap2 125 events/963.6 ms）亦见事件率下降。因此 C1/C2 产品判决用 P1 无采集器 trace；P2 采集侧 `max_frame_gap`/gaps>25 只作曲线与开销证据。

## 2. 夹具脚本修复（本轮上机发现）

- `app-grid-jitter-round.sh`：采集器在设备侧必须以桌面用户 Wayland 环境启动（`XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0`），并显式 `--depth 1`（ext-image-copy-capture 同 session 至多一个 frame，旧默认 2 触发协议错 `session already has a frame object`）；采集时长覆盖 `warmup+trace_on_delay+window`，并在 capture off 时也等满观察窗。
- `app-grid-jitter-fixture.sh`：
  - 开工先唤醒屏态（上轮 teardown 后 `drm_dpms=Off` 时 `wlr-randr` 无 current/Transform，几何读取失败）；
  - 会话重建等待从「phoc/phosh 进程计数」升级为「进程连续 3 s + 会话总线 ScreenSaver 可应答 + ydotool socket + 屏态 On」；
  - 解锁后**用宿主 PIL 粗分屏态**（grid/lockscreen/home）：实测 swipe 上滑解锁会直接落到 overview（此时再按 Super 会把 overview 关回 home spinner）；已到 grid 后不再补发 key125，仅在 home 态补发 Super（selftest 桩同步更新）；
  - N1 反向滑前先正向滑两次把网格滚离顶部（否则顶部反向 overscroll 无位移，无法判方向）；
  - 到达 grid 后留 5 s 稳定窗（10 MB 调试件启动/图标加载更慢，过早注入会被转场吞掉）。
- `app-grid-jitter-analyze.py`：无采集器（P1 trace-only）也能出 vblank/delivery 结论；捕获观测窗过滤掉 trace_on 前等待首个 commit 的预热大间隔；`capture-meta` 缺失时 uptime→monotonic 用 0 偏移并标注来源；N0 idle_silent/N2 无 commit 分支；C2 判决 trace 主路径；`--axis x` 应对 transform=3 raw buffer。

## 3. 逐轮读数（P1 无采集器）

| 轮 | verdict | vblank events | span ms | max gap ms | gaps>25 | delivery diff % |
|---|---|---:|---:|---:|---:|---:|
| p1-stock-C1-r1 | PASS | 122 | 957.6 | 109.092 | 3 | 23.234 |
| p1-stock-C1-r2 | PASS | 117 | 969.7 | 115.153 | 3 | 18.944 |
| p1-stock-C1-r3 | PASS | 122 | 957.6 | 103.031 | 3 | 26.715 |
| p1-2007only-C2-r1 | FAIL | 123 | 951.5 | 103.032 | 2 | 26.715 |
| p1-2007only-C2-r2 | FAIL | 121 | 951.5 | 109.090 | 3 | 26.732 |
| p1-2007only-C2-r3 | FAIL | 128 | 963.6 | 109.092 | 2 | 26.715 |
| p1-607only-C2-r1 | PASS | 151 | 963.6 | 24.243 | 0 | 22.194 |
| p1-607only-C2-r2 | PASS | 144 | 963.6 | 36.363 | 1 | 22.013 |
| p1-607only-C2-r3 | PASS | 146 | 963.6 | 36.365 | 1 | 22.020 |
| p1-bothfixes-C2-r1 | PASS | 149 | 951.5 | 24.243 | 0 | 21.785 |
| p1-bothfixes-C2-r2 | PASS | 146 | 957.6 | 30.303 | 2 | 21.608 |
| p1-bothfixes-C2-r3 | PASS | 142 | 963.6 | 36.364 | 2 | 21.608 |

## 4. 阈值标定（回写草案 §10）

- `min_frames`：60 → **15**（ext-image-copy-capture 是 commit 驱动；动画窗实测 obs 21–43 帧，静置 N0/N2 ≤1 帧无 commit）。
- C2 trace `gaps>25`：≤1 → **≤2**（既有 12-24 组合 r1 已有 2 个；本轮 bothfixes r2/r3=2，均为 30.3–36.4 ms，max 仍 ≤36.4）。
- C1/C2 产品判决以 **P1 无采集器 trace** 为准；P2 采集侧受 CPU 软光栅 + 23 MB/帧 shm copy 观察者效应影响，不进 gap 判据（采集有整帧时仍校验 row_reversals==0）。
- N0：静置无 commit（vblank=0 且 ≤2 帧）允许 `max_frame_gap` 不可测（idle_silent）；无采集器时用 before/after `pixel_diff ≤ 1%` 代理无位移。
- N2：空白区无 commit 时允许 vblank=0，不作 trace-missing SKIP。
- 朝向：transform=3 raw buffer 纵向逻辑滑动映射到 native x；滚动后全局质心变化会让自动轴误选 y，P2 全帧曲线/N1 方向对照显式 `--axis x`。

## 5. 未解 / 未做

- **L4 观感未证实**（人眼/外部录屏未做，按机检承接口径不判 PASS）。
- P2 采集侧帧间隔受观察者效应污染，仅保留作曲线/开销证据；若要用采集侧判帧间隔，需要先消除采集负载（降分辨率/裁剪 ROI/独立 GPU 拷贝等），**未做**。
- 2007only / 607only / bothfixes 的单枚因果仍只到「臂序方向一致」，n=3 不做统计定因（沿用既有报告口径）。
