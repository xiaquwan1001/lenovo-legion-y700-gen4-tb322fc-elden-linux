# Stevia !353 GTK3 `queue_draw` 单屏真机上机 — 2026-12-30

**真机可见单屏，每臂 55 转：A 共 14 次超时、14 次断言，C 均为 0。每臂 33 转开了协议追踪：A 的 9 次旋转 echo 均在下次 ack 前未提交；C 9/9 在 52.773–76.067 ms 内重新 attach 并提交全表面 damage，复用已 release 的同一 `wl_buffer`。未部署、未外发、未推送、未签署；B 未上机。**

[原包复核与下一步测试](stevia-353-audit-20261230.md) · [逐 echo 的 release、上一帧回调与首个 commit](artifacts/stevia-353-device-20261230/audit/echo.tsv)

## 0. 数字结论

| 项 | 读数 | 判据 |
|---|---:|---|
| 宿主预检（matrix/life 每窗重跑） | 5/5 哈希一致；43 组回放逐字节一致；QEMU 4/4 | [原包与回放](stevia-353-audit-20261230.md) · [输入哈希](artifacts/stevia-353-device-20261230/matrix/inputs.sha256) |
| 设备/启动 | TB322FC/elden；`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；boot `89588704-a674-40ca-8118-36107828986a`（matrix、life 同 boot） | [matrix/restore/pre.txt](artifacts/stevia-353-device-20261230/matrix/restore/pre.txt) |
| 固定栈 | phoc `0.59.0-1` `0f2b6bd8…`；GTK 3.24.52-3；libwayland 1.26.0-1；原 OSK `13b74d18…`（全程未替换 `/usr/bin`） | [运行栈](artifacts/stevia-353-device-20261230/matrix/restore/pre.txt) · [实验件](artifacts/stevia-353-device-20261230/matrix/files.sha256) |
| 显示 | DSI-1 1904×3040，scale 3.199219；测试从 `normal` 开始，原/收尾 `Transform=270`；rotation-lock=true；输入源 `xkb:us` | [matrix/restore/post.txt](artifacts/stevia-353-device-20261230/matrix/restore/post.txt) |
| A 无追踪基线（3.5 s，两轮交错） | 每轮 11 转，**3 timeout / 3 assertion**（两轮均复现） | [matrix/events.tsv](artifacts/stevia-353-device-20261230/matrix/events.tsv) |
| A 追踪正向 / 反向（3.5 s） | 均 **3 timeout / 3 assertion**；每轮 3 个 echo configure 为 `superseded`、无 commit | [matrix/serials.tsv](artifacts/stevia-353-device-20261230/matrix/serials.tsv) |
| A 追踪反向短间隔（1.5 s） | 11 转中 **2 timeout / 2 assertion**；仍有 3 个 echo configure 无 commit | [matrix/runs.tsv](artifacts/stevia-353-device-20261230/matrix/runs.tsv) |
| C 矩阵（基线两轮 + 正向/反向/1.5 s 追踪） | 每臂共 55 转，**0 timeout / 0 assertion**；仅 C 的 3 个追踪轮可核对各 14/14 configure committed | 同上 |
| C echo 补交 | 9/9 个 echo configure：ack→commit **52.773–76.067 ms**，attach=1、full=1，生效 `3800x1072@4`（950×268@4） | [matrix/serials.tsv](artifacts/stevia-353-device-20261230/matrix/serials.tsv) |
| 客户端异常 | A/C 共 14 个追踪轮：invalid=0、protocol=0、fallback=0；4 个无追踪基线不计入协议统计。正式窗口未见断连、核心或意外重启 | [matrix/runs.tsv](artifacts/stevia-353-device-20261230/matrix/runs.tsv) · [life/runs.tsv](artifacts/stevia-353-device-20261230/life/runs.tsv) |
| 隐藏→旋转→重映射→转回 | A/C 各两轮，0 timeout/0 assertion；每轮新 surface（maps=2），6/6 configure committed | [life/runs.tsv](artifacts/stevia-353-device-20261230/life/runs.tsv) |
| 按键 `e` ×8 | A/C 各两轮：OSK 侧 8/8 发出 `commit_string("e")`，foot 侧 8/8 收到；每轮 OSK 主面 attach=16、full=0（不含键帽子面） | [life/keys.tsv](artifacts/stevia-353-device-20261230/life/keys.tsv) |
| 重绘请求（不含 startup） | A 矩阵 9 次 full / C 12 次 full（每轮 +3）；life 中 A 3 / C 4（每组 remap 多 1 次 full）；keys 均 0 | [matrix/runs.tsv](artifacts/stevia-353-device-20261230/matrix/runs.tsv) |
| 设备收尾 | 原 OSK 哈希恢复、active、NRestarts=0、D-Bus 归属、count=1；phoc/phosh PID 不变；before/after 逐字节一致；`screen_teardown=PASS`、`bl_power=4`、`drm_dpms=Off`；宿主锁释放为原会话报告 | [matrix/restore/](artifacts/stevia-353-device-20261230/matrix/restore/) · [life/restore/screen-teardown.txt](artifacts/stevia-353-device-20261230/life/restore/screen-teardown.txt) |

**结论（限定在可见单屏）**：同一可见单屏工况下，A 的缺交可重复复现，C 补交了与既有尺寸匹配的 buffer，未观察到 timeout/assertion；C 的重绘请求数量与少量 CPU 增量已列明，视觉逐帧与 GPU 成本未证实。**边界需要本人确认**：本轮只证明可见单屏，不把双屏缺帧或撤屏重建结论带入 !353。

## 1. 构建、准入与窗口保护

被测 A = 上游 main `cd4d168b00187bdbc9cb702b6e3ee04ff9c53765`，二进制 SHA256 `9c260d4143aacf68bdd193c4fbdad7a3b2e2cd53e0e242a5427f6cfa63002412`；C = A + 一行 `gtk_widget_queue_draw`（`phosh/stevia/patches/stevia-353-queue-draw-20261229/queue-draw.patch`），SHA256 `cdacaa47782b1223e31b68b6adebc6a15711193e72a2ab0a0428e8a03badf86c`。两臂使用同一 `gschemas.compiled`（`3b782f27…`）。宿主预检核对 `readelf AArch64`，`device-run` 在设备上核对哈希、`ldd` 缺库为 0；两臂共用本窗口私有 `GSETTINGS_SCHEMA_DIR`，执行用户 `gsettings schema-migration=1`，避免启动迁移写入 dconf。

每个正式窗口前在宿主重跑 [preflight.sh](../scripts/stevia-353/preflight.sh)：5 项输入哈希、A/C 全树差异、schema、QEMU `--menu-qmp --arm positive` 4/4、43 组客户端回放逐字节一致（301 个 configure）。QEMU 是 vk213 启动正控，不是 vk189 上的 OSK 实验。两个原始窗口中的 `preflight.log`、`serial-assert.txt`、`replay.log` 留在本机，见[复核记录](stevia-353-audit-20261230.md)。

**设备与窗口**：TB322FC/elden，SSH 在线 Linux，active 槽 `_b`；`device-lock.sh -w 0` 包住整个窗口（含失败恢复），首个设备动作是 `device-ctl who`，`lock-state` 实测 `state=no`。原始文件全部在设备私有 `/tmp/stevia-353.XXXXXXXX/`，证据目录为 `device/out/stevia-353-<UTC>/`（不入库）。窗口脚本：[device-window.sh](../scripts/stevia-353/device-window.sh)、设备侧 [device-run.sh](../scripts/stevia-353/device-run.sh)；宿主汇总 [device-summary.py](../scripts/stevia-353/device-summary.py)。

**屏幕/锁屏门槛**：发现 `LockedHint=no` 不能排除 phosh 真锁屏；准备阶段有一次窗口因此停在锁屏、foot 无法获得焦点而在采样前中止。[中止窗口原行与摘要](artifacts/stevia-353-device-20261230/aborted/excerpts.txt)中的 `STOP: foot` 只能证明焦点检查失败，不能单凭这一行归因锁屏。另一次 `foot-unit-stop` 虽熄屏成功，但 `restore_bad=1 cleanup=0`，不计入正式轮。最终脚本在设置 active=false 后**必须再读 `ScreenSaver.GetActive=b false`**，否则 `STOP: locked`，不开始任何实验。测试使用屏（DSI-1）单输出、1904×3040、scale 3.199219；从 `normal` 起测，原朝向 270 在 restore 恢复。无真实屏幕像素抓取或逐帧录像，因此下文不写“已证实呈现/无闪动”。

## 2. 实验方法

- 只切换用户 `mobi.phosh.OSK.service`：在 `$XDG_RUNTIME_DIR` 新建本轮私有 lab 和唯一临时 drop-in，清空 `ExecStart=` 后只换 `A`/`C` 路径，保留原 `POS_DEBUG=force-completion`，两臂统一 `G_MESSAGES_DEBUG=pos-input-surface phosh-layer-surface`；`runs.tsv` 中 `trace=1` 的运行额外 `WAYLAND_DEBUG=client`。restore 删除且只删除本轮 drop-in 并重启原 OSK。未改 `/usr/bin`、系统 schema、包管理状态或 phoc；未重启 phoc/phosh/greetd。
- 每轮新起 OSK 进程，`check_osk` 核对 active、MainPID、NRestarts=0、D-Bus 所有权、`ps -eo comm | grep -cx phosh-osk-stevi`=1 和 `/proc/PID/exe` 哈希。每轮视觉条件核对 `wlr-randr` 单 DSI-1、`Visible=true`、焦点在独立 foot、OSK 日志 `Switched to layout 'Terminal'`、`Configured osk` 尺寸 `595x244`（初始）或 `950x268`（旋转后）；不录真实输入、不启动 shell，foot 只运行 `sleep 950`。
- 矩阵每轮 11 转：正向 `90 270 normal 90 normal 180 normal 270 90 180 normal`；反向 `180 90 270 normal 180 normal 90 normal 270 90 normal`。基线无追踪按 A→C、C→A 交错两轮；追踪按正向（A→C）、反向（C→A）、1.5 s 反向（A→C）。每步记录动作前 UTC 和日志字节边界、前后 `/proc/uptime` 与 journal cursor；相邻动作起点间隔实测 3.51–3.52 s（短间隔 1.51–1.52 s；末步后额外等 3.6 s 排空）。`steps.tsv` 从进程启动的字节 0 开始，最后记录 `stop`。
- 生命周期/按键：每臂两轮隐藏→旋转 90→重映射→转 normal；按键轮在 595×950、normal、Visible=true 下注入 OSK `e` 键 8 次（物理面板坐标 477,2489，来自逻辑 149,778 × scale 3.199219，对应 foot 文本输入）。只在 foot 无 shell 的测试窗输入。按键轮 foot 开 `WAYLAND_DEBUG=client` 并逐次读 `zwp_input_method_v2.commit_string("e")`（OSK 发出）和 `zwp_text_input_v3.commit_string("e")`（foot 收到）。
- 分析器：`python3 -B phosh/stevia/scripts/stevia-353/analyse.py --client-only RAW SUMMARY`；只对追踪运行使用。原始日志在 `device/out/.../data/<run>/`，归档只保留逐 serial 表、commit 表、事件表和汇总。汇总命令：`python3 -B phosh/stevia/scripts/stevia-353/device-summary.py DATA ARTIFACTS`。

历史窗口命令（仓根；仅记录实验入口，重跑须另行确认范围、依赖和独占租约，不直接照抄上机）：

```sh
w=$PWD/kernel/cache/build/stevia-353-20261229
phosh/stevia/scripts/stevia-353/device-window.sh matrix "$w" device/out/boot-elden-vk213.manifest
phosh/stevia/scripts/stevia-353/device-window.sh life   "$w" device/out/boot-elden-vk213.manifest
```

## 3. 结果

### 3.1 矩阵（每臂 55 转）

`runs.tsv` 的 `commits` 含启动，`attach`/`full` 不含启动；`timeout`/`assertion` 来自该轮 `phoc.log`，精确时刻见 [events.tsv](artifacts/stevia-353-device-20261230/matrix/events.tsv)。`ack_to_commit_ge_3s` 对所有 tracked 运行为 0：A 的缺交不是“提交晚了”，而是 ack 被后续 configure **superseded、没有 commit**。

| 运行 | 臂 | 追踪 | 转数 | timeout/assert | CPU Δ ms / 时长 s | configs | commits | attach | full | client rc |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A-base1 | A | 0 | 11 | 3/3 | 544.2 / 38.65 | - | - | - | - | - |
| C-base1 | C | 0 | 11 | 0/0 | 560.9 / 38.68 | - | - | - | - | - |
| C-base2 | C | 0 | 11 | 0/0 | 553.0 / 38.65 | - | - | - | - | - |
| A-base2 | A | 0 | 11 | 3/3 | 551.8 / 38.65 | - | - | - | - | - |
| A-forward | A | 1 | 11 | 3/3 | 549.1 / 38.66 | 14 | 44 | 9 | 9 | 1 |
| C-forward | C | 1 | 11 | 0/0 | 573.4 / 38.63 | 14 | 47 | 12 | 12 | 0 |
| C-reverse | C | 1 | 11 | 0/0 | 587.0 / 38.65 | 14 | 48 | 12 | 12 | 0 |
| A-reverse | A | 1 | 11 | 3/3 | 514.8 / 38.65 | 14 | 44 | 9 | 9 | 1 |
| A-fast | A | 1 | 11 | 2/2 | 518.2 / 16.69 | 14 | 44 | 9 | 9 | 1 |
| C-fast | C | 1 | 11 | 0/0 | 528.2 / 16.65 | 14 | 48 | 12 | 12 | 0 |

**A 的协议证据**：每个追踪轮有 14 个 configure（2 个启动 + 12 个旋转；11 转中 6 次尺寸变化产生双 configure），12 个旋转 configure 中有 3 个 echo（已提交 buffer 与 configure 同尺寸；启动另有 1 个 echo，不计入旋转）：
- forward：`0-90` serial 538、`3-90` serial 561、`7-270` serial 585；
- reverse：`1-90` serial 767、`6-90` serial 792、`8-270` serial 814；
- fast：`1-90` serial 843、`6-90` serial 868、`8-270` serial 890。

这 9 个 serial 在 A 均 `ack_configure` 后变为 `superseded`，即同一 surface 在下个 ack 前无 commit；其余每轮 11 个 configure committed。协议允许合并，不能据此判定客户端违规。A 基线没有客户端追踪，只能报告服务端 journal 的超时/断言，不用它推断 serial。A 所有非追踪基线两轮均出现相同 3 个 timeout/assertion 转换位置；3.5 s 追踪轮 timeout 均约在对应动作开始后 3.01–3.02 s；断言随后 0.9–4.5 s 才被记录（详见 `events.tsv`，不能把它简单配到最近一步）。A-fast 体现了短间隔边界：`1-90`、`6-90`、`8-270` 三个 echo 均未提交，但只记录到 2 次 timeout——分别发生在 monotonic 1372.795732（距 `1-90` 开始约 3.016 s，时间窗已落入 `2-270`）和 1383.398371（距 `8-270` 开始约 3.008 s，落入 `9-90`）；`6-90` 的 ack(868) 在 1.464984 s 后被 872 的 ack 覆盖，未观察到第三个 timeout；真机事务合并机制未证实。**因此“短间隔无 timeout”不等于已交齐。**

**C 的协议证据**：所有 3 个追踪轮 14/14 configure committed（无 superseded）；9 个 echo configure 的 ack→commit 为 52.773–76.067 ms（逐条：52773、53628、53915、56633、57141、59802、66626、66804、76067 µs）。这 9 次均 `attach=1`、`full=1`、有效 buffer `3800x1072@4`；3 个追踪矩阵轮共 A 132 / C 143 个 OSK commit（含 startup），本组追踪运行 invalid=0、protocol=0、fallback=0，逐次 `damage`/full 与 attach 列于 [matrix/commits.tsv](artifacts/stevia-353-device-20261230/matrix/commits.tsv)。A 同条件的 full 为 9（不含 startup），C 为 12：C 每个旋转 echo 多一次全表面 damage 请求，不等于测得一次 GPU 全面重画。

**C 的未追踪基线**同样 0 timeout/0 assertion（两轮），但因未开 `WAYLAND_DEBUG`，不对基线作逐 serial 断言；协议结论基于 3 个追踪轮。全部 C 运行无断连、无核心、无进程意外重启；每个运行内 PID 不变（`identity`/`pid` 列）。

### 3.2 隐藏→旋转→重映射→转回 与按键

所有 life/key 运行均开客户端追踪；8/8 通过，**0 timeout / 0 assertion**，全部 serial response=committed（无 superseded、无 invalid/protocol/fallback）。

| 运行 | 臂 | 步数 | maps | configs | commits | attach | full | typed（OSK 发出） | CPU Δ ms / 时长 s |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| A-life1 | A | 4 | 2 | 6 | 60 | 3 | 3 | 0 | 338.0 / 14.07 |
| C-life1 | C | 4 | 2 | 6 | 61 | 4 | 4 | 0 | 325.6 / 14.05 |
| C-life2 | C | 4 | 2 | 6 | 63 | 4 | 4 | 0 | 287.1 / 14.06 |
| A-life2 | A | 4 | 2 | 6 | 60 | 3 | 3 | 0 | 310.6 / 14.07 |
| A-keys1 | A | 8 | 1 | 2 | 61 | 16 | 0 | 8 | 124.1 / 9.72 |
| A-keys2 | A | 8 | 1 | 2 | 60 | 16 | 0 | 8 | 152.4 / 9.73 |
| C-keys1 | C | 8 | 1 | 2 | 60 | 16 | 0 | 8 | 123.7 / 9.75 |
| C-keys2 | C | 8 | 1 | 2 | 60 | 16 | 0 | 8 | 163.0 / 9.72 |

life 每轮重建后的新 surface/role 均收到 configure 并 ack/commit（初始 surface 50/role 54 → 重映射 surface 55/role 56，见 [life/serials.tsv](artifacts/stevia-353-device-20261230/life/serials.tsv)）；重映射 echo 在 A/C 的首个 commit 均带 margin 变化、无 attach。C 额外的 full-damage + attach 是**后一次** commit（C life 每轮 full 4 vs A 3）。按键每轮 `keys.tsv` 的 8 行 `sent=1..8, seen=1..8` 全匹配；无真实输入、无 shell，故只证明该测试窗的输入/补交链路。

### 3.3 CPU 与重绘成本（样本口径）

CPU 为 systemd `CPUUsageNSec` 在 `launch` 完成布局后到末动作结束时之差（含步间等待，不含启动布局和末尾 3.6 s 排空），时长同段单调时钟；单次样本、非 GPU 帧时，不可当作“显存/呈现无损”。矩阵 38.65 s 轮次：A 基线 544.2/551.8 ms，C 基线 560.9/553.0 ms；A 追踪 514.8–549.1 ms，C 追踪 573.4/587.0 ms（fast 短轮 A 518.2、C 528.2 ms）。C 的 full-damage commit 数量均高于 A（矩阵每轮 +3，life 每组 +1）；keys 两臂同为 0 full、16 attach、8 typed。CPU 差异为几十毫秒量级且每条件只有 1–2 样本，**是否有观感/GPU 成本回归未证实**；已证明的确定成本是确定发生的额外 attach/full-damage commit。无逐帧呈现、遮罩或动画耗时证据，故不宣称“无闪动/无抢交帧”。

## 4. 停止条件、恢复与设备读回

**停止条件的执行范围**：各步抽查焦点、输出、`LockedHint`、可见性及 PID；`watch` 查日志中的协议错误和 C 超时/断言；`check_osk` 在轮首尾检查哈希与 D-Bus。正式运行均正常结束。`ScreenSaver.GetActive` 在窗口开始时检查，核心计数在恢复阶段读取，逐提交的 buffer/scale 整除性在追踪轮离线核对。这些不是连续监控或全部实时停机条件。

**恢复与读回**（[matrix/restore/](artifacts/stevia-353-device-20261230/matrix/restore/)、[life/restore/](artifacts/stevia-353-device-20261230/life/restore/)）：
- 删本轮 foot unit、临时 drop-in、私有 lab；`daemon-reload` 并重启原 OSK。恢复后 `/usr/bin/phosh-osk-stevia`=`13b74d18fac4bbea222f15818aafdfd3e4551ae9e222335d4828acac853fc909`，`active`，NRestarts=0，`/proc/PID/exe` 哈希同，D-Bus `sm.puri.OSK0` owner=`u PID`，`ps -eo comm | grep -cx phosh-osk-stevi`=1；DropInPaths 只剩原 `override.conf`；`/usr/bin/phoc`=`0f2b6bd8…`。
- `before`/`after` 比对逐字节一致（boot_id、phoc/phosh PID、foot 原进程数、包/包文件哈希、unit 文件与配置、输入源、rotation-lock、toplevel 列表、divert/hold、failed units）。phoc PID 1545、phosh PID 1771 全程不变；仅 OSK 用户单元按设计重启（PID 按窗口改变）。
- 屏/锁：restore 后 `Transform=270`、`Scale=3.199219`、rotation=true、`visible=false`；随后 `fixture-screen-teardown.sh` 返回 `screen_teardown=PASS`、`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`。[matrix/lock-final.txt](artifacts/stevia-353-device-20261230/matrix/lock-final.txt) 的 `state=no` 是锁屏探针，不是宿主互斥锁释放证明。两窗 `window.log` 末尾为 `window_rc=0 cleanup=1`；原会话另报 `free` 和无残留，未在此表中独立记录。
- 任务板 `t-20261229-5bda9c` 的 `device:1` 自动资源检查在本机报 `dev-lease unavailable`；因为设备操作实际是在仓库唯一 `device-lock.sh` 整段互斥下完成，报告落盘后将该任务 `promote` + `claim --force` + `done --gate pass` 结单（约束缺口如实保留，不表示 dev-lease 已可用）。窗口内只使用设备私有 `/tmp/stevia-353.*` 与用户私有运行时目录，正式运行均清理。

## 5. 判据边界：未解 / 未证实 / 未上机 / 未部署

| 项 | 状态 | 说明 |
|---|---|---|
| 可见单屏 A 复现、C 补交 | 实测结论 | A 两轮基线 3/11、forward/reverse 3/11（fast 2/11 timeout 但 3/11 echo 缺交）；C 同条件 55 转 0/0，9/9 echo commit 52.773–76.067 ms。只覆盖可见单屏、DSI-1、scale 3.199219、us 输入源、Terminal 布局、A/C 同款固定构建。 |
| 服务端逐 serial receipt/current/实际事务结束 | **未证实** | 未开启 phoc debug（避免重启现役 phoc 污染样本），仅用 journal 的 `Timeout (3000ms)`、`phoc_layout_transaction_notify_layer_configured` 断言与客户端 trace 相互印证；没有服务端逐事务 ack/current/结束时间表。 |
| 实际呈现、闪动、遮罩撤下时序、逐帧/GPU 时长 | **未证实** | 未做有时间基准的录像/帧抓取；`ack`、`frame.done`、`commit`、事务缺省与静态属性都不能单独证明像素呈现。只证明协议补交、客户端有效 buffer、命令计数和 CPUUsageNSec；不能声称“无闪动/无视觉回归”。 |
| 双屏/被遮挡缺帧、撤掉承载输出后的重建、`Input surface gone` 断言 | **未上机** | 这些是主机已见的独立问题（与 !353 一行改动分开）；本机只有一个实体 DSI-1，本轮未制造多输出/拔屏条件，也未把主机负例算作设备结论。 |
| B（!353 原始直接 commit）真机风险 | **未上机** | 按操作单只作隔离主机对照，不在真机重放危险 scale 切换；本轮真机只测 A/C。 |
| 跨 scale #1050/#1171、split/swipe、长会话、动画/连续打字成本 | **未上机** | 设备只做单屏常规布局、8 次 `e` 点按与旋转/隐藏；无跨整数 scale、split/swipe、长输入/动画观感样本。GTK4 `7ca443` 按原条件未触发。 |
| 既有双屏缺帧与撤屏重建根因 | **未解** | 沿用主机报告，不因本轮单屏通过而关闭。 |
| 向 Phosh/GTK/上游外发或投递修改 | **未部署 / 未外发** | 未改远端、未发帖/邮件、未签署；现有 Draft 的审阅材料待本人确认“接受仅可见单屏验证范围”后再准备。 |

**判读**：在任务允许的单屏可见范围内，C 是有效的本地候选（可补交、无新 timeout/assertion/协议错误；代价为每个旋转 echo 多一次全表面 damage 提交，CPU 增量已列明且需更细呈现证据）。不把本报告写成跨屏安全或最终投递结论；是否进入本人审阅/上游材料准备，由本人确认单屏边界后决定。
