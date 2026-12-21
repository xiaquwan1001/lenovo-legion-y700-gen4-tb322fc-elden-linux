# PLAN: 2026-12-09 第七十一轮 — ATL/PiliNara、Turnip 上游、审阅者风格矩阵、其他待办

拍板（L0，2026-12-09 19:3x）：用户四条交办并行派发，四条 lane 全主机侧（无设备写、无外发）。

**L0 现查读数（开工）**：HEAD 工作树 clean（`git status --porcelain` 空）；在机内核未动（本轮不需要设备）；
网关 `ustc-pool status` = green/health 200/429 零；`host-load` = BUSY（建议 -j10，派子代理不受限）。

## 1. lane 表

| lane | 域 | 标签 | 允许写 | gate | 依赖 |
|---|---|---|---|---|---|
| **a** | ATL 服务面补完 + 用 ATL 跑安卓版 PiliNara；ATL 能否替代 droidloom 跑 limbus | worker | `reports/atl-*r71*.md`、`out/atl-r71/**`、`patches-userland/atl-r71-*/**`、新前缀 `~/.local/atl-r71*` | `gate.sh --lane a` | 无设备；`vscreen`；`build-slot`/`mem-slot` |
| **b** | Mesa/Turnip（freedreno Vulkan）上游跟踪 | researcher | `reports/turnip-upstream-r71-20261209.md`、`out/turnip-r71/**`；只**追加**`TASKS/next/T89.md` 末节 | `gate.sh --lane b` | 只读网络 |
| **c** | 真人审阅者「AI 辅助回复」风格/格式偏好矩阵 + 本轮回信草稿 | mail-io | `reports/reviewer-style-matrix-r71-20261209.md`、`out/mail-r71/**` | `gate.sh --lane c` | 只读收发；**不实发** |
| **d** | 其他待办：r70 仓库整理遗留（7 处过时构建命令/入口漂移）+ 文档机检 | worker | `scripts/**`（仅点名 4 文件）、`reports/hygiene-r71-20261209.md` | `gate.sh --lane d` | 无设备 |
| **e** | 设备 phosh 自动旋转失效：定位断在传感器哪一层 + 找出既有「驱动/服务完整性」加固脚本 | physical-exec | `reports/sensor-autorotate-r71-20261209.md`、`out/sensor-r71/**` | `gate.sh --lane e` | **独占设备**；先只读 |

**禁止面（全部 lane）**：不 `git commit`/`push`；不改 `INDEX.md` / `TASKS/README.md` / `TASKS/UPSTREAM.md` /
`PITFALLS/**` / `versions/**`（lane b 对 `TASKS/next/T89.md` 只允许**追加末节**）；不实发任何邮件/MR/issue
（草稿只落 `out/`）；不在 `:0` 建窗（一律 `vscreen`）；不碰设备（本轮无设备 lane）；不删 `build/` `out/` 既有产物。

## 2. lane a 任务书（ATL）

用户原话：「at相关的服务功能继续补完，使用 atl 运行安卓版 pilinara；调研 droidloom 无法启动 limbus 能否用 atl 实现」。

A1. **ATL 服务面继续补完**：接 r69 判词（`reports/atl-gap-r69-20261209.md` §2 = flower_finder 的 androidx
`Restarter` / Lifecycle 时序缺口）。做法 = 先按该报告建议加**只打日志的探针**（反射读 APK 侧
`ComponentActivity.getLifecycle().getCurrentState()`），拿到真实 State 与事件序列后**再**决定是否实现；
硬凑（伪造 `INITIALIZED`）= 禁止。允许 1 处最小语义实现，前提是 16 枚语料零回归（至少默认档 5 枚 + spic + flower）。
A2. **安卓版 PiliNara**：取 APK（`Starfallan/PiliNara` releases；下载走 aria2c 多连接，禁单流 curl；
落地 `out/atl-r71/apk/`），用现成前缀跑（`~/.local/atl-gap-r69` 或新前缀），记录
`stage`/`attribution`/窗口标题/`atl.log` 关键行与截图（`vscreen` profile）。判词要能区分
「Flutter/Impeller 引擎面墙」vs「ATL 桩层缺签名」vs「native .so 缺符号」。
A3. **limbus（Limbus Company）能否用 ATL 替代 droidloom**：读 `reports/limbus-verdict-r69-20261209.md`、
`reports/limbus-appsealing-static-r49-20261208.md`、`reports/limbus-howto-*`，给**判词 + 推翻条件**；
静态面（APK 侧 anti-cheat/PI 依赖、native .so、Unity/IL2CPP、需求 API 面）用现有取证复算，**不必**真跑通。

判据（逐条带原始输出）：APK sha256 与版本、前缀路径、`verdict.txt`、日志 10 行、截图路径、
「阴性对照」（无该补丁时同 APK 的归因）。

## 3. lane b 任务书（Turnip 上游）

读 `TASKS/next/T89.md`（adreno 830 chip id `0x44050001` vs Mesa `…0000`）与
`reports/t89-turnip-upstream-prep-20261208.md`；核 **Mesa 主线现状**：`freedreno_devices.py` 是否已收
`0xffff44050001`、Turnip 对 a8xx 的 WSI/geometry 支持、`TU_DEBUG` 与 KGSL/DRM 路径差异、
相关 MR/issue 状态（freedreno/mesa GitLab + mesa-dev 列表）。产出 = 「我方 1 行 device table 补丁是否还需
自维护」的现查判词 + 上游可投路径（**不投**）+ 每条带 URL/commit/日期。

## 4. lane c 任务书（风格矩阵 + 草稿）

本机「真人新回复」两条（L0 现查 2026-12-09 19:3x）：
- USTC：Konrad Dybcio `2026-12-09T10:50Z`，回我方 06:04Z 那封风格自陈：「Good, thank you. Your contributions
  are very welcome, but the untuned model was difficult to work with.」⇒ 属收尾性 ack，判「要不要回 / 回几句」。
- Outlook：Guido Günther (@agx) `2026-12-09T09:08:37Z` 在 wayland-protocols **#343**（note_3842962）反问
  「若应用真要逐帧动画手势反馈，为什么不干脆自己也跟踪手势？（非移动场景下应用可能不在边缘位置）」；
  另有 Fred Funk `2026-12-08T20:18:37Z`（note_3841524）表态愿意在 kwin 做示例实现 ——
  已有草稿 `out/wayland-343-20261209/reply-fredfunk.txt`（**先核是否已发**，未发则并入本轮）。

C1. 建**矩阵**（Markdown 表，一个真人一行）：对 AI 辅助的三条硬要求（披露/证据/逐条回应）之外，
各人**自己写过的**风格信号：句长/行数、是否用问候、引用方式（inline vs 顶部）、要不要「谢谢」、
接受/拒绝过的措辞、明示过的格式意见（例：Konrad 的「写给人看、不加无用东西」；Guido 的
`!2013` 里「put a human in the loop」；Krzysztof 的 schema/命令行长串意见）。每条**指回原始 MID/note/文件路径**。
C2. 每封只出**草稿**（`out/mail-r71/<slug>/reply.txt`）：`msg-style-check.py --reply` 绿、行数/字符硬线、
AI 披露行按各人偏好（该写就写、不啰嗦），**零实发**；`send-log.tsv` sha 必须不变。

## 5. lane d 任务书（其他待办）

D1. r70 仓库整理遗留：`reports/repo-hygiene-r70-20261209.md` §「过时构建命令」点名的现役 7 处/4 文件
（`scripts/deploy-v4l2loopback.sh:64` 裸 `-j26`、`scripts/rambuild.sh:244`、`scripts/gunyah-rm-bringup.sh:25`、
`scripts/gate-upstream-dtbs.sh:336/374/384`、`scripts/gate-board-dts-pure-upstream.sh:279`）——逐个改成走
`kbuild()`/`scripts/env-build.sh` 口径（或明确写成「非内核构建」并注明理由），改完**机检自证**：
再跑一次同一检查脚本，7 处 → 0 或逐条给豁免理由。
D2. `~/.pi/agent/bin/docs-health --brief` + `scripts/check-doctor.sh`（或项目门禁入口）读数落报告；
FAIL 必为 0，WARN 逐条归类（本轮修 / 已登记豁免）。
D3. 只做能自己判定的：需人（HUMAN 表）/需外发/需设备的项**不要碰**。

## 5b. lane e 任务书（自动旋转失效）

用户原话：「设备 phosh 没有 auto 自动旋转了，不知道是传感器哪一层出现问题——而且我记得之前写过加固脚本在早期检查驱动完整和服务完整，排查相关的路径」。

E1. **先找那支加固脚本**（用户记忆里的「早期检查驱动完整 + 服务完整」）：候选 = `scripts/deploy-ssc-sensors.sh --check`（15 项只读体检矩阵）、
`scripts/check-doctor.sh` 传感器/服务相关节、`scripts/device-regression.sh`、`RUNBOOK-BRINGUP/*`。
**判据 = 指到具体文件+节+命令行**，并把它**只读**跑一遍，输出落 `out/sensor-r71/hardening-check.log`。
E2. **分层定位**（每层给一条命令 + 原始输出 + PASS/FAIL）：
① 内核/DT（remoteproc adsp running、`/dev/fastrpc-adsp`、qrtr `svc 400`）；② 用户态守护（`hexagonrpcd*` 状态、`iio-sensor-proxy` active、
udev `81-libssc-elden.rules` 在不在、`libssc2/bin` 版本）；③ D-Bus 面（`busctl` HasAccelerometer / AccelerometerOrientation，
`monitor-sensor` 5 s 采样是否出数）；④ phosh 面（`gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock`、
phosh 版本/是否仍是我们的 dpkg-divert 件、rotation manager mode 是否 OFF）；⑤ 合成器面（DSI-1 当前 transform）。
**对照基线**：`archive/20261219-reports-old/triage-20261202.md` §2（12-02 实测链：HasAccelerometer=true、`orientation-lock=true` 是当时根因）⇒ 本轮要判
「同一处复发 / 新断点」。
E3. **处置边界（硬门）**：`TASKS/dim/D22.md` 明文挂起 —— **不得 enable/start/restart 任何 `hexagonrpcd*`**（#692 硬崩），
不得改内核/DTB/模块，不得重启会话（Q28）。可自主做的只在「无写盘风险」面：
`orientation-lock` 复位、`systemctl restart iio-sensor-proxy`（若它 active 但无数据且六项体检显示只在 proxy 层断）、
`udevadm trigger` 重载规则。**任何需要 hexagonrpcd 或重启的动作 = 出判词 + 一条命令草案，交给用户放行**。
E4. 设备纪律：`timeout -k` 套壳、`device-lock.sh` 整段持锁、POSIX sh 脚本整文件 `scp` 到 `/tmp` 再 `sh`、
`ps -eo comm | grep -cx` 查进程、零写盘优先；收尾必须回读 `systemctl --failed` 空 + `uname -r` 未变 + 锁 free。

## 6. 复核

L0 只核 4 锚点：`git status --porcelain` 越界 → `bash .pi/plans/2026-12-09-第七十一轮/gate.sh; echo $?` →
产物存在与 mtime → 抽样 read。L3 复核按需（lane a 的实现类改动另派 reviewer 独立重跑）。
