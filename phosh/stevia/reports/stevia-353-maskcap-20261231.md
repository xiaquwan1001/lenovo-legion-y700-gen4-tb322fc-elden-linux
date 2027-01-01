# Stevia !353 单屏 A/C：遮罩撤下、首个正确画面与采集扰动（2026-12-31）

**本窗口只用合成输出采集器（ext-image-copy-capture，1904×3040 raw buffer，`CLOCK_MONOTONIC`）观察可见单屏 A/C；8 轮有效（每臂 2×采集关 + 2×采集开）：A 的 `normal→90`、`180→270` 两处遮罩黑屏实测 3.100–3.130 s 才撤下，C 同两处 0.488–0.536 s；`90→normal`、`270→180` 两臂均约 0.60–0.65 s 撤罩，`normal→180`、`180→normal` 不升罩约 42–64 ms 到正确帧。每臂每次采集开/关的 Phoc 超时与断言均为 A 2/2、C 0/0，采集开/关配对未改变 A 复现；逐帧指纹分类未发现错向帧，6 步全部有帧，采集失败 0、漏采 0。未上机证据边界：这是合成输出取样，不是实体面板逐帧呈现；未做逐像素键位 OCR 或物理录像。**

原始日志与采集原件留在私有 `device/out/stevia-353-20261231T125148Z/data/`（不入库）；入库表与证据如下。产物：[逐轮](artifacts/stevia-353-maskcap-20261231/runs.tsv) · [逐步](artifacts/stevia-353-maskcap-20261231/steps.tsv) · [逐帧](artifacts/stevia-353-maskcap-20261231/frames.tsv) · [Phoc 事件](artifacts/stevia-353-maskcap-20261231/events.tsv) · [稳定朝向指纹](artifacts/stevia-353-maskcap-20261231/refs.tsv) · [判定摘要](artifacts/stevia-353-maskcap-20261231/summary.txt) · [恢复读回](artifacts/stevia-353-maskcap-20261231/restore/) · [租约释放](artifacts/stevia-353-maskcap-20261231/lease-after.json) · [中止窗口记录](artifacts/stevia-353-maskcap-20261231/aborted-windows.txt)。

## 1. 输入版本与授权/互斥

| 输入 | SHA256 / 版本 |
|---|---|
| 设备 | TB322FC/elden；内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；boot `4e839044-3b33-470a-bb93-1111a25d6208`；active 槽 `_b` |
| A：Stevia main `cd4d168b` | `build-A/src/phosh-osk-stevia` `9c260d4143aacf68bdd193c4fbdad7a3b2e2cd53e0e242a5427f6cfa63002412` |
| C：A + 一行 `queue_draw` | `build-C/src/phosh-osk-stevia` `cdacaa47782b1223e31b68b6adebc6a15711193e72a2ab0a0428e8a03badf86c` |
| 共用 stock Phoc | `/usr/bin/phoc` `0f2b6bd8f46276631332b63a9c587f29c5004ef83365a0f98ba165651b6ec882`（0.59.0-1） |
| 共用 schema / 运行栈 | `gschemas.compiled` `3b782f270552176faca6ddd30a85be7c96ef4e9379723c1084e08691fa558103`；GTK 3.24.52-3；libwayland 1.26.0-1；原 OSK `/usr/bin/phosh-osk-stevia` `13b74d18…`（全程未替换） |
| 采集器 | 交叉编译 `device/out/tools/jitter-capture` `e9280c967e1f0af03f44786e510c3e45d659c11b1e4b5d534cdbf4a71157f0fc`（`--depth 1`、逐帧 transform/尺寸、`CLOCK_MONOTONIC`；本批 `--sha fingerprint --dump none`） |

- **授权**：本任务的「本人确认范围 + 另批设备窗口」在 2026-12-31 12:39 UTC 由派发方 `eca97156…` 按用户「全部允许」解阻并派发 attempt=2（taskboard 事件 6266/6272；派发会话 12:39:25 报告确认设备窗口）；未据此外发、投递或部署。仅本地验证。
- **互斥与租约**：整窗用 `dev-lease run "y700-elden:stevia-353-maskcap-20261231" --serial y700 --mode exclusive --wait 0 --ttl 2700 -- …` 包住，内层沿用 `device-lock.sh`（同一 `/tmp/elden-device-root_192_168_7_1.lock` flock + fd 9）；`dev-lease` 期间记录见 [lease-during.json](artifacts/stevia-353-maskcap-20261231/lease-during.json)，窗口结束释放后 `leased=0 free=1`，项目锁 `free`（[lease-after.json](artifacts/stevia-353-maskcap-20261231/lease-after.json)、[lock-after.txt](artifacts/stevia-353-maskcap-20261231/lock-after.txt)）。首个设备动作是 `device-ctl who`（[who.txt](artifacts/stevia-353-maskcap-20261231/who.txt)），`lock-state.txt`=`state=no`。
- **窗口前曾遇互斥/设备态异常**：12:45:44 UTC 的窗口因另一设备任务 `t-20261226-81570a` 正在切槽/重启（`device-ctl who` SSH 不通，该任务未走同一 flock）而中止；随后两次窗口又因设备经 DPMS-off 唤醒后停在 Phosh 锁屏/应用网格，`foot` 无法激活而在采样前中止（均 `restore_bad=0`，`screen_teardown=PASS`）。正式窗口前以 `device-ctl swipe 475 520 475 80 300` 上滑解锁、`device-ctl key esc` 退出应用网格；`idle-delay=0`、`lock-enabled=false`。[中止窗口摘录与原件摘要](artifacts/stevia-353-maskcap-20261231/aborted-windows.txt)仅直接证明 SSH 不通及两次 `STOP: foot` 和清理结果；并发任务与锁屏归因来自现场记录。三轮不计入正式样本。
- **主机准入（窗口前重跑）**：同源 `preflight.sh` 5/5 哈希、A/C 全树 diff、schema、AArch64、22 依赖通过；QEMU `--menu-qmp --arm positive` J1–J4 与 Q-1..Q-3 PASS（[preflight.txt](artifacts/stevia-353-maskcap-20261231/preflight.txt)、[serial-assert.txt](artifacts/stevia-353-maskcap-20261231/serial-assert.txt)）；43 组客户端回放逐字节一致；`capture-verify.py` 重跑 5 帧 `transform 0→1→2→3→0`、尺寸恒 1904×3040、`CLOCK_MONOTONIC`、负面 `--depth 2` rc=2（[host-capture-verify/](artifacts/stevia-353-maskcap-20261231/host-capture-verify/)）。QEMU 只证 vk213 启动，不是本机 vk189 上的 OSK 实验。

## 2. 复现命令

```bash
set -euo pipefail
s=phosh/stevia/scripts/stevia-353
w=$PWD/kernel/cache/build/stevia-353-20261229

# 采集器交叉编译与主机逐帧元数据/负面复核
phosh/scripts/build-jitter-capture.sh --cross
out=$w/capture-verify-$(date -u +%Y%m%dT%H%M%SZ)   # 必须不存在
python3 "$s/capture-verify.py" "$w" "$out"

# 设备窗口（整窗独占租约 + 锁；需人工确认范围/窗口且设备 Linux 已解锁）
# 若设备此前被 fixture-screen-teardown 熄屏：先上滑解锁并退出应用网格，再开窗。
dev-lease run "y700-elden:stevia-353-maskcap-$(date -u +%Y%m%d)" \
  --serial y700 --mode exclusive --wait 0 --ttl 2700 -- \
  "$s/device-window.sh" capture "$w" device/out/boot-elden-vk213.manifest

# 从 device/out/stevia-353-<UTC>/data 生成脱敏表（负例 A 超时保留）
python3 -B "$s/maskcap-analyse.py" device/out/stevia-353-20261231T125148Z/data \
  phosh/stevia/reports/artifacts/stevia-353-maskcap-20261231
```

脚本改动（本地未提交）：`device-window.sh` 新增 `capture` 模式并投放/校验交叉编译采集器；`device-run.sh` 新增 `capture` 模式（每轮新 OSK 进程、无客户端 trace、A/C 交错、采集开/关配对、每步 4.2 s ≥4 s、输出 `capture/` 并在恢复中复制）；新增 `maskcap-analyse.py`（只读脱敏表分析）。设备侧恢复仍由原 EXIT trap 执行，另加停止采集单元。

## 3. 实验方法

- **工况**：单 DSI-1 1904×3040、scale 3.199219、`xkb:us`、rotation-lock=true、Terminal 布局、独立 `foot`（只跑 `sleep`）、无真人输入；每轮新起 OSK 进程，`check_osk` 核对 active/PID/NRestarts/DBus/exe 哈希/进程数=1；两臂同 schema，`POS_DEBUG=force-completion`。为单独量采集扰动，本轮 `WAYLAND_DEBUG` 关闭（trace=0），无逐 serial/ack/commit 表。
- **序列**：每轮从 `normal` 起：`normal→90`、`90→normal`、`normal→180`、`180→270`、`270→180`、`180→normal`；每步动作起点间隔 4.2 s（≥4 s），末步后额外沉降；8 轮按 `A-off1, C-off1, A-on1, C-on1, C-off2, A-off2, C-on2, A-on2` 交错；每臂 2 轮采集关 + 2 轮采集开配对。
- **采集**：采集开轮在 OSK 稳定后以用户 `systemd-run` 启动 `jitter-capture --out-dir …/capture --duration 34 --sha fingerprint --dump none`，每帧写 `t_req/t_ready/t_present`（`CLOCK_MONOTONIC`）、`w/h`、`format`、`mean/blackfrac`、64×48 亮度指纹 sha256、`transform` 枚举、`frames-roi.bin`；动作时刻取 `/proc/uptime`，用同轮 `capture-meta.tsv` 的 `t_start_mono - t_start_uptime` 换算到同一 `CLOCK_MONOTONIC`（采集关轮用同轮 Phoc `Adjusting output scale` 日志与动作起点对齐，中位偏移 9–10 ms 量级）。每轮 `n_frames=frames.tsv 行数`、`failures=0`、无 `FAILED`、所有帧 `t_present` 有效。
- **判读**：以 C 采集开轮每步末的非遮罩稳定帧建立 4 个朝向的稳定指纹（`refs.tsv`：normal `b6734f5a…`、90 `38015fe9…`、180 `1e9d3cf5…`、270 `18eb6aca…`，两轮 C 全部一致；`e80232b4…` 为全黑遮罩帧）。逐帧做 Pearson 形状相关与亮度比：
  - `mask`：`blackfrac≥0.999`（mean=0），对应 Phoc `output-shield` 黑遮罩（Phoc 0.59 `phoc_output_shield` 为不透明黑 `PhocColor{0,0,0,1}`，变换/scale 触发 configure 时升起，layout transaction 结束或超时 abort 后 150 ms 淡出）。
  - `action→mask cleared`：遮罩帧之后首个非黑帧且目标朝向相关≥0.90、亮度≥目标稳定帧 95%。
  - `action→first stable`：首个与目标稳定指纹 sha256 完全一致、且其后同窗口非黑帧均仍为该指纹的帧（稳定）。
  - `错向帧`：动作后窗口内非黑帧中，与任一非目标朝向稳定指纹强相关（≥0.95）且亮度≤1.05 的帧数。
  - `漏采`：该步窗口内零帧的步数；另记 `FAILED` 行、`n_frames` 与行数不符、缺 `t_present`。
- **口径边界**：`action→mask cleared`/`first stable` 都是**合成输出帧**在采集器收到 `ready` 时的时刻（`t_ready`），不是实体面板发光时刻；`t_present` 为采集协议返回的呈现时间字段，逐步 `first_stable_present` 亦列于 [steps.tsv](artifacts/stevia-353-maskcap-20261231/steps.tsv) 供对照；`mask` 是输出帧为全黑的判据，不是物理屏照度。

## 4. 逐组结果

### 4.1 遮挡/撤罩与首个正确画面（采集开，每臂每转移 2 样本，单位 ms，相对动作起点）

| 转移 | 是否升罩 | 臂 | 遮罩撤下 `mask cleared` | 首个目标内容（含淡入） | 首个稳定正确帧 | 错向帧 | 漏采 |
|---|---:|---|---:|---:|---:|---:|---:|
| `normal→90` | 是 | A | 3100.5–3129.7 | 3075.6–3100.2 | 3145.4–3148.6 | 0 | 0 |
| `normal→90` | 是 | C | 488.0–521.6 | 414.2–447.5 | 542.2–575.8 | 0 | 0 |
| `90→normal` | 是 | A | 604.5–646.0 | 380.9–442.7 | 943.0–1004.1 | 0 | 0 |
| `90→normal` | 是 | C | 596.2–611.0 | 488.9–503.6 | 934.2–943.0 | 0 | 0 |
| `normal→180` | 否 | A | 42.0–47.1（无罩，直出） | 42.0–47.1 | 42.0–47.1 | 0 | 0 |
| `normal→180` | 否 | C | 42.4–44.9（无罩，直出） | 42.4–44.9 | 42.4–44.9 | 0 | 0 |
| `180→270` | 是 | A | 3104.7–3111.0 | 3061.0–3082.2 | 3151.9–3159.1 | 0 | 0 |
| `180→270` | 是 | C | 534.7–536.1 | 460.4–462.0 | 572.1–589.0 | 0 | 0 |
| `270→180` | 是 | A | 602.7–603.0 | 374.5–378.6 | 922.5–935.4 | 0 | 0 |
| `270→180` | 是 | C | 625.0–639.9 | 511.3–530.9 | 963.9–1033.0 | 0 | 0 |
| `180→normal` | 否 | A | 45.0–56.5（无罩，直出） | 45.0–56.5 | 45.0–56.5 | 0 | 0 |
| `180→normal` | 否 | C | 41.7–64.0（无罩，直出） | 41.7–64.0 | 41.7–64.0 | 0 | 0 |

- **遮罩行为实测**：升罩本身均在动作后约 27–56 ms（首黑帧）；`normal↔180` 与 `180↔normal` 因逻辑宽高相同、未产生 layer surface configure 而不升罩，变换后约 42–64 ms 直接出现目标稳定帧。凡升罩转移，遮罩黑帧持续到 layout transaction 结束（C）或 3000 ms 超时 abort（A 的 `normal→90`、`180→270`），随后按 150 ms 淡出（逐帧 `mean`/`shield_alpha_est` 见 [frames.tsv](artifacts/stevia-353-maskcap-20261231/frames.tsv)）。
- **A/C 差异仅出现在 A 的两个超时转移**：`normal→90`、`180→270` A 的遮罩撤下比 C 晚约 2.57–2.61 s；其余四个转移两臂同量级（`90→normal`、`270→180` 约 0.60–1.03 s；`normal↔180` 约 0.04–0.06 s）。
- **错向帧 0**：全部 395 个采集帧中，动作后可见帧未出现与旧朝向稳定指纹强相关的帧；A 超时后的淡出帧已与 C 同朝向稳定指纹一致（见 `frames.tsv` 的 `cls=target/fade` 与 `best_orientation`）。因此本窗口的 A 问题表现为**可见黑遮罩停留 3 s**，不是方向/键位错误的旧图帧；但该结论基于 64×48 亮度指纹，不等于逐像素键位校验。
- **漏采 0**：4 个采集开轮共 395 帧（A 98+93、C 104+100），6 步×4 轮=24 个步窗口全部有帧（每步 2–38 帧），`n_frames` 与行数一致、`failed=0`、`missing_present=0`。每步“最后正确帧之后无新帧”表示无新 damage，不是采集停止。

### 4.2 超时、断言与采集开/关配对扰动

| 臂 | 采集 | 轮数 | timeout / assertion（每轮） | OSK 单元 CPU Δ ms（范围，均值） | 时长 s |
|---|---:|---:|---:|---:|---:|
| A | 关 | 2 | 2/2、2/2 | 356.543–369.088（362.816） | 25.31 |
| A | 开 | 2 | 2/2、2/2 | 355.361–369.369（362.365） | 26.42–26.45 |
| C | 关 | 2 | 0/0、0/0 | 363.452–375.447（369.450） | 25.29–25.30 |
| C | 开 | 2 | 0/0、0/0 | 367.125–383.599（375.362） | 26.43–26.46 |

- **A 复现未被采集改变**：采集关/开各 2 轮均在同一两处触发 `Timeout (3000ms)`：`normal→90`（动作后 3.005–3.014 s）与 `180→270`（3.005–3.013 s）；对应 `phoc_layout_transaction_notify_layer_configured: assertion` 落在下一动作窗口（动作后约 0.33–0.48 s，由上一超时 abort 后迟到 commit 触发，按原始时间列于 [events.tsv](artifacts/stevia-353-maskcap-20261231/events.tsv)，未硬配到最近动作）。C 采集关/开全部 0 超时/0 断言。
- **采集扰动**：A 的超时/断言计数与发生转移在开/关间逐轮一致；C 均无新增超时/断言/断连；两臂 OSK `CPUUsageNSec` 开/关均值差约 −0.45 ms（A）与 +5.91 ms（C），均小于同条件两轮间波动（A 开 13.9 ms、C 开 16.5 ms），未见明显成本改变；采集是独立用户进程，OSK 单元 CPU 不含采集进程自身占用，整机 CPU/功耗未测。
- 采集开轮时长比对关轮多约 1.1 s，为采集启动/自然结束等待引入，不影响步间 4.2 s 计时。

## 5. 恢复读回、熄屏与释放

- 正式窗口 `window_rc=0 cleanup=1`；`experiment_rc=0 restore_bad=0`；[脚本](../scripts/stevia-353/device-run.sh)生成的 `before`/`after` 不变量快照各 1295 B，原件 `cmp` 一致（[两份 SHA-256](artifacts/stevia-353-maskcap-20261231/restore/invariants.sha256)，原件不入库）：boot id、phoc PID 1530、phosh PID 1739、原 `foot` 2666、`/usr/bin/{phoc,phosh-osk-stevia}` 与 `/proc/PID/exe` 哈希、OSK 用户单元 FragmentPath/DropInPaths/NRestarts/ExecStart、配置哈希、rotation-lock、输入源、toplevel 列表、divert/hold、failed units 一致；仅用户 OSK 单元按设计重启（原 exe `13b74d18…`、active、NRestarts=0、DBus owner=PID、进程数=1，PID 由 2337 变 39952）。
- [pre.txt](artifacts/stevia-353-maskcap-20261231/restore/pre.txt) / [post.txt](artifacts/stevia-353-maskcap-20261231/restore/post.txt) 另含时间与输出，不要求逐字节相同：pre `Transform=270 Scale=3.199219`、`DSI-1 Enabled=yes`、`phoc/phosh` 同 PID；post 原状恢复（`Transform=270`、visible=false）后由 `fixture-screen-teardown.sh` 熄屏：`screen_teardown=PASS`、`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`（[screen-teardown.txt](artifacts/stevia-353-maskcap-20261231/restore/screen-teardown.txt)）。
- 任务板绑定心跳核验在开工前通过（`heartbeat … expires=2026-12-31T13:09:17Z`）；设备窗口租约见 [lease-during.json](artifacts/stevia-353-maskcap-20261231/lease-during.json)，释放后 `lease-after.json`=`leased:0 free:1`、`lock-after.txt`=free。
- 未部署、未外发、未推送、未代签；未改 `/usr/bin`、系统 schema、包管理或 Phoc/Phosh 进程；未上 B。

## 6. 未证实 / 未解 / 未上机

| 项 | 状态 | 说明 |
|---|---|---|
| 实体面板逐帧呈现、无闪动、真实用户可见时延 | **未证实** | 本批只有 `ext-image-copy-capture` 合成输出帧（`t_ready`/协议 `presentation_time`）与亮度指纹；没有物理屏同步录像/照度或 GPU 扫描出时序。遮罩帧=输出全黑帧，不等于面板实测黑场时长。 |
| 逐像素键位/方向正确性 | **未证实** | 仅 64×48 指纹口径； 以 64×48 亮度指纹与 C 稳定帧 sha256 匹配判朝向/稳定；未做 OCR、逐键坐标或像素级差异图；0 错向帧在此口径下成立，不能外推到任意键位/局部错误。 |
| 服务端逐 serial ack/current/事务结束 | **未证实** | 本窗口为采集扰动对照关闭了客户端 `WAYLAND_DEBUG`，未重启现役 Phoc 开 debug；仅有现役 Phoc journal 的 `Timeout (3000ms)` 与断言及视觉帧，不能把超时归到具体 serial/commit。A 缺交的协议证据沿用前窗口报告，不在本批新证。 |
| A 在 3 s 超时前已显示的目标内容 | **未解** | 仅合成输出实测； 帧显示 A 超时淡出后指纹与 C 同朝向稳定帧一致，说明本工况可见问题是黑遮罩停留而非错向旧图；具体是首个尺寸匹配 commit 已交还是超时 abort 后补画，未开 trace，**未解决**。 |
| 采集器自身 CPU/GPU 占用、整机功耗 | **未证实** | 只测 OSK 用户单元 `CPUUsageNSec` 与 Phoc 事件计数；采集进程与合成器额外拷贝成本未量化。 |
| 样本量与工况 | **未上机** | 每臂每条件 2 轮、单次 boot、单设备、单朝向前提、`xkb:us`、Terminal 布局、无真人输入、单层 DSI-1；未测双屏、撤屏、跨 scale、连续打字/动画、GTK4、B。 |
| 锁屏/唤醒互斥流程 | **未解** | DPMS-off 后 Phosh 锁屏会让 `foot` 无法激活且 `ScreenSaver.GetActive=false` 仍不消失；本窗口靠人工 `swipe`+`esc` 进入正式工况，后续复现需保留该前置或改进判据。 |
| 向 Phosh/GTK/上游外发或投递 | **未部署** | 仅本地验证与报告落盘；外发/签名/推送仍须本人二次核对。 |
