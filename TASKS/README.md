> 会话进度见本目录 `sessions/`；本文件为该角度策展 SSOT。
# 任务拆解与进度（TASKS）

> 本角度文件夹的策展 SSOT（`README.md`）；`sessions/` 存以会话为单位的进度。标准见 `INDEX.md` §2。
> **本文件是唯一任务台账**：所有 ID、状态、下一步只在这里维护；专题文档只放过程与证据。
> 纪律：worker 只报「命令 + 原始日志」，编排者**独立复跑**；每步留回退；设备锁串行、主机侧并行。

---

## 0. 进度总览（数字）

| 目标 | 已完成 | 进行中 | 未开始 | 完成度 |
|---|---|---|---|---|
| **G1** 完整 Linux + 上游化 | **🔒 需求期封账 36/38（历史快照，2026-12-08 定格）** | — | — | **36/38**（封账快照，口径见下注） |
| **G1 阻塞项速览**（**本行只列 ID**；状态/样本数/口径唯一权威 = §5 的 Q 行） | — | 🟢 **Q28/Q32 已结项 =「已规避」**（2026-10-24，用户裁决不补样本）；⛔ **Q24 已关闭**（2026-10-24，根因已指名） | — | — |
| **G2** 安卓容器（可用性 + 风控/完整性等级） | **🔒 需求期封账 10/13（历史快照，2026-12-08 定格）** | — | — | **10/13**（封账快照，口径见下注） |
| **G3** x86 模拟（Steam 载体） | 2（①**Alpine 期** Box64+Wine PoC（2026-10-02，宿主 musl 1.2.6，环境已从设备清除、Debian 根未复现）；②**Debian sid 期**官方 ARM64 原生 Steam 起到登录界面（2026-10-28，**3 轮运行** `WaitingForCredentials` 全过 = **已证**，**窗口截图 = 未证实**，**客户端已从设备删除 = 现不可复现**），证据 `archive/20261219-reports-old/g3-steam-20261028.md` + 审计 `archive/20261219-reports-old/g3-claim-audit-20261129.md`） | 1（x86 游戏端到端：FEX/box64 层待接，与「起客户端」已解耦；前提 = 先重建环境） | Steam 游戏端到端（图形/音频/性能） | PoC ✅（历史 / 环境失效）/ Steam 登录界面 ✅ **日志级已证**（截图未证实、现不可复现） |
| **拓展** UEFI 间接引导 · Gunyah VM | 1（UEFI **两种形态都通**（2026-11-10 深夜，真根因 = `dtbo_a`，`archive/20261219-reports-old/uefi-dtbo-a-rootcause-20261110.md`）；Gunyah =「有条件重启」不等已结项，`archive/20261219-reports-old/gunyah-restart-assessment-20261111.md`） | 0（UEFI 剩余仅菜单交互目视 + `boot_a` 冷起回归，非阻塞） | 0 | ⬜ 非主线 |
| 运维/资产 | **在机状态与资产快照一律只读 `DEVICE/README.md` §1.1 / `RESOURCES/README.md` §3（本行不再记快照与 sha）**；**验证面口径（2026-11-19，行数已按 2026-12-08 r63 门读数订正）**：`build/` 内核树与 `geekidos-linux/` 已被清理 ⇒ §5d 内核身份表 23 行「暂不可核」（身份表 158 行，另 31 项已登记例外；r63 现查 = `reports/gate-health-r63-20261208.md` L34；登记 `versions/kernel-src-archive.tsv`、恢复命令见 `versions/layout.tsv` 注释），影响与处置 = `reports/disk-cleanup-20261119-validation-impact.md` | — | — | — |

> **封账口径（2026-12-08）**：§1/§2 数字 = **需求期封账快照**，不再随行内标记更新（「改数字只改行内标记」纪律封账后不再适用）；明细/证据在 `TASKS/G1.md` / `TASKS/G2.md`，未完成项清点见 `reports/paradigm-migration-inventory-20261208.md`，现役上游化台账只读 §7。现状：**G1 36/38**、**G2 10/13**（`check-progress-counts.sh --selftest` 断言此快照）。

---

## 章节路由（§N → 文件；2026-11-26 拆分，正文逐字节原样搬运）

> **本文件 = 任务台账的唯一索引**：§0 状态数字 + 本路由表 + 维护纪律；**正文在下列章节文件**。
> 仓库里历史写法 `TASKS/README.md §7` / `§4` / `§5`（INDEX/AGENT-OPS/PITFALLS/报告里很多）一律按本表解析，
> **不改写历史文档**；要改任务内容就去对应章节文件。

| 原节 | 文件 | 内容 | 章节标题（逐字保留，机器解析依赖） |
|---|---|---|---|
| §1 | `TASKS/G1.md` | G1 任务分解（Linux 功能完整 + 原厂固件；34 KB） | `## 1. G1 任务分解…` |
| §2 · §3 | `TASKS/G2.md` | G2 任务分解 + 已作废/合并的旧任务线（23 KB） | `## 2. G2 任务分解…` |
| §4 | `TASKS/NEXT.md` + `TASKS/dim/` + `TASKS/next/` | 下一步与「维度总表」短表（体积现查 `wc -c TASKS/NEXT.md`）；24 个维度的现状/开放项/需设备/指针在 `TASKS/dim/D##.md`（拆分前原行逐字，索引 `TASKS/dim/README.md`）；§4.0a 开放项原行逐字在 `TASKS/next/T##.md`（索引 `TASKS/next/README.md`），已收口行在 `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` | `## 4. 下一步…` |
| §5 | `TASKS/GAPS.md` | 查漏补缺（GAPS / Q 表；32 KB） | `## 5. 查漏补缺…` |
| §6 | `TASKS/ANDROID-COMPAT.md` | G2 安卓兼容方案（ANDROID-COMPAT；14 KB） | `## 6. G2 安卓兼容方案…` |
| §7 | `TASKS/UPSTREAM.md` | 上游化任务（M 系列台账；26 KB） | `## 7. 上游化任务…` |

**机器消费入口（别手数）**：`scripts/check-progress-counts.sh` 读 `TASKS/G1.md` + `TASKS/G2.md` 的行内标记现算
⇒ `scripts/doctor/s16-tasks-counts.py` 与本文件 §0 手写数字比对；`scripts/check-doc-assets.sh` 默认扫描本文件 + 6 章 + `TASKS/dim/*.md`；
`scripts/doctor/s07-08-docs.py` 的入口/表格门同样覆盖 6 章。

## 维护纪律（拆分后不变）

- **状态数字只在本文件 §0**：改完成度 = 改章节文件里的行内 emoji 标记，再跑 `check-progress-counts.sh`（`--selftest` 断言封账快照 36/38、10/13）；手改 §0 数字必被 s16 判红。**G1/G2 已于 2026-12-08 需求期封账（见 §0 封账口径），本条对其不再适用**。
- **章节标题行必须逐字保留**（`## 1. G1` … `## 7. 上游化`）：计数门按前缀匹配，改标题即 `FAIL: 找不到章节标题`。
- **新增任务行写进对应章节文件**，不要往本文件塞正文（本文件目标 < 20 KB）。
- 拆分沿革与验收 = `.pi/plans/2026-11-26-TASKS拆分.md`；历史叙事继续下沉 `TASKS/sessions/`（本索引不承载过程）。

## 指针
- **现态唯一入口 = `INDEX.md` §0**；逐轮回执在 `TASKS/sessions/`（最近：`2026-12-19-第134轮.md` r134 三 lane 零外发：GTK GDK 导航协议挂点补丁 / comm-monitor fd.o 面 / #343 Draft MR 本地备料包（复核 PASS-WITH-NOTES P0=0/P1=0/P2=7）；`2026-12-18-第132轮.md` r132：suspend 取证 / 邮件监控+ping-01 预检 / gaming 启动器 / phosh 红线清理2；`2026-12-18-第131轮.md` r131：分仓 6 个 armlinux 仓落地 / phosh!2005 第三轮变基重推 / pms#26 行 Comment / dwc3 v18 host-role 前置 / M8 v8 实发 4/4 250；`2026-12-17-第128轮.md` r128：droidloom 66→67 升级上机 PASS + ATL 剪贴板读路径 MR !377；`2026-12-17-第127轮.md` r127 五 lane：干净上游补丁门 G9 / ATL WebView 状态访问器 / droidloom 上游 v67 跟进 / a 槽 recovery 静态取证 / Limbus root 捕获基线；`2026-12-17-第126轮.md` r126 四 lane：ath12k 驱动内修复候选 / device tidy+T127 / comm monitor / ATL 桌面真音频；`2026-12-17-第125轮.md` r125 P40 5 GHz 热点端到端长窗口 PASS + unit 纳入 packaging；`2026-12-17-第122-123轮.md` r122–123 接手 T136 遗留（!838 现查 / 动画策略 / 设备延迟 A/B）+ P40 热点兜底 unit；`2026-12-17-第121轮.md` r121 三 lane：ATL WebChromeClient / 安卓 a 槽 N1 + 落 recovery / Limbus 捕获套件主机侧；`2026-12-17-第120轮.md` r120：T138 PMS gcc-panels 上机 PASS + issue 草稿；`2026-12-16-第119轮.md` r119：A 目视通过 + T136 底部 1/3 黑带定因修复（r119 `cc4052b7…` 在役）；`2026-12-16-第117轮.md` r117 上机实验：分栏 D5/D6 真机 PASS + T136 旋转动画 v2 在役；`2026-12-16-第116轮.md` r116 五 lane：ATL WebView 桥 / Limbus U1-U2-U4 / 分栏 D5-D6 / T136 调研 / ATL 上游 MR !376；`2026-12-16-第114轮.md` T134 fstrim 判否 + 两件外发；`2026-12-16-第115轮.md` T137 vk212 上机；`2026-12-16-文档进度整理.md` 文档整理）。
- 更早逐轮指针（原 41 行逐字原文，含全部报告路径）已下沉 → `TASKS/sessions/2026-12-16-README指针下沉.md`（只搬不删，判据 `scripts/doc-sink-verify.py`）。
- 分仓迁移说明（12-18 五个 armlinux-* 仓迁出入口与基线）：`reports/MOVED-TO-armlinux-phosh.md`、`reports/MOVED-TO-armlinux-atl.md`、`reports/MOVED-TO-armlinux-droidloom.md`、`reports/MOVED-TO-armlinux-waydroid.md`。
- 分仓迁移说明补第五仓（IME 新仓与基线）：`reports/MOVED-TO-armlinux-ime.md`。
- 安卓 a 槽专线流程退化复盘与归档件污染事故：`reports/android-aslot-process-regression-20261218.md`。
- 平板现有 Linux 系统被安卓恢复会话破坏的证据汇总（送门禁侧 E 门）：`reports/android-linux-destroyed-20261218.md`。
- Linux 根被覆盖后的重建路径、资产核对与最小化坑：`reports/linux-rebuild-plan-20261218.md`；Denial/phonewave/整机镜像生态评估与 PR 政策：`archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`。 Denial 路线分区/布局：`archive/20261219-denial-line/denial-layout-20261218.md`；Denial 路线目标与阶段：`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`；vk212+Debian trixie Denial 会话/硬件验收与收尾：`archive/20261219-denial-line/denial-mobile-elden-20261218.md`；Denial 中文输入法（fcitx5+Rime）实测与加固：`archive/20261219-denial-line/denial-ime-20261218.md`（入口 `scripts/denial-ime-harden.sh [apply|check]`）；Denial 传感器/自动旋转：`archive/20261219-denial-line/denial-sensors-20261218.md`；droidloom 67 补装：`archive/20261219-denial-line/denial-droidloom-20261218.md`；x86/Steam 通道：`archive/20261219-denial-line/denial-x86-20261218.md`；Vulkan 段错误根治（Turnip lazy-memory + VK_EXT_device_memory_report）：`archive/20261219-denial-line/denial-vulkan-fix-20261218.md`（补丁 `patches/userland/mesa-turnip-lazy-memory-report-20261218/`；前序取证 `archive/20261219-denial-line/denial-vulkan-20261218.md`）。
- Denial 2026-12-19 线：已提 issue 7 条记录 `archive/20261219-denial-line/denial-issues-20261219.md`；PR/issue 通道与合规备料 `archive/20261219-denial-line/denial-pr-prep-20261219.md`；K0/K1 端口与 25 枚 series `archive/20261219-denial-line/denial-k1-port-20261219.md`；r135 回滚 vk212 与 nohandoff 上机对照（仍挂死）`archive/20261219-denial-line/denial-step2-r135-20261219.md`。
- 三线接续（2026-12-19）：安卓线历史多次问题只读复盘 `reports/android-line-history-retrospective-20261219.md`；回到 phosh+mobian 的只读接续备料 `reports/phosh-mobian-return-prep-20261219.md`。
- 安卓线历史调研续篇（2026-12-20，只读）：12-19 事故复现映射（P5/R9/R10）+ 五条 E 门接线核对（仍 plan-only，selftest 47 cases）+ phosh+mobian 状态更新：`reports/android-line-history-followup-20261220.md`。
- 安卓线 E 门与证据复核（2026-12-19）：24 条事件复核（证实 19/需纠正 5）`reports/android-line-evidence-audit-20261219.md`；五门草案与草案脚本 `reports/android-line-gate-drafts-20261219.md`（脚本在 `reports/artifacts/android-gates-20261219/`）。
- Denial Step2 r136：回滚 vk212 后 `ARM64_FDT_HANDOFF=n` 对照件仍挂死（181 s 无枚举）、handoff 全段排除、下一发 pstore-fixed 或驱动/DTS 二分：`archive/20261219-denial-line/denial-step2-r136-20261219.md`。
- Denial Step2 r137：pstore 修复件上机仍挂死（180 s 零枚举，早于 early gadget/pstore late_initcall），转新树驱动/DTS 二分：`archive/20261219-denial-line/denial-step2-r137-20261219.md`；五条 E 门登记 cross-project-gate 回执（`cpg gates audit` 41/41 PASS，mode=plan-only）：`reports/android-gates-registration-20261219.md`。
- Denial Step2 r138：二分 s1（回退 arm-smmu preserve-boot-mappings 3 文件 -103 行）仍无屏幕/无 USB（观察至 114 s）⇒ arm-smmu 新码非单独充分原因；变更面盘点与下一刀（整枚 revert cbe971771 / DTS mdss / commit 组二分）：`archive/20261219-denial-line/denial-step2-r138-20261219.md`。
- Denial 线收束（2026-12-19 17:0x）：主线可复用经验 10 条逐条核验 + 离开 Denial Mobile（设备已恢复 vk212 `d7265948…`，14 s SSH，`uname -r`=7.4.0-rc6-…g0c176e8fd5eb）：`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`。
- Denial Mobile 线进度总账（2026-12-19 17:3x 收束记录：现状快照 / G-D1–D4 阶段表 / 能力实测 / Step2 r135–r138 取证链 / 资产 sha / 收束决策 / 交接 phosh+mobian）：`archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`。
- 完整 mobian+phosh r140（2026-12-19 17:4x）：Denial 设备只读备份（59,566,902 B sha `cc8d0d53…`，再生件不备）+ 在役件 manifest `versions/phosh-inservice-manifest-20261219.tsv` + build-rootfs fstab 门禁参数化；根重建待用户主终端 sudo 一条命令：`reports/mobian-phosh-rebuild-r140-20261219.md`（§3 已作废，见下行）。
- **事故记录（2026-12-19 18:0x）**：phosh+mobian 重建走错路（旧 minbase 镜像 #948 / 能 fastboot 却走 EDL #949 / 主机 qemu 全量装+overlay 失败 #950）；设备写后 `qdl reset` aborted 现不可达（需用户物理进 fastboot，本轮不再上机）；Denial 备份双份（本地+云盘 `pan:backup/os-images-20261219/denial/`）与 `boot_b`/GPT 未动；恢复顺序与现状封存 = `reports/incident-20261219-mobian-rootfs-mistake.md`；半成品 `/opt/elden/mobian-rootfs-20261219` 3.0 G（**2026-12-20 复核已不存在，作废**；幂等入口 `scripts/clean-mobian-rootfs-20261219.sh`）。
- Denial 主线经验报告复核（reviewer 只读二次核验 PASS-WITH-NOTES，P1=4/P2=7/补漏 16 条已并入）：`archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md`。
- 主线 Linux 上游化验收门禁脚本（L/G 可机检项落成 `scripts/gate-upstream-series.py`，其余收敛为 `--checklist` 人工清单，selftest 36/36 PASS；复核 PASS-WITH-NOTES P0=0/P1=0/P2=6）：`reports/mainline-upstream-gate-scripts-20261219.md`。
- 主线门禁脚本第二轮复核（reviewer 同一条门复跑 PASS-WITH-NOTES，P0=0/P1=0/P2=6，可提交）：`reports/review-mainline-upstream-gate-scripts-20261219.md`。
- 2026-12-18 设备在机非安卓待测项（H14/H5 PASS、H53 仍 FAIL、H55 负结果）：`reports/device-tests-r133-20261218.md`。
- 插件能力缺口证据（handoff/taskboard 执行与验收面，投递 owner 用）：`reports/plugin-exec-acceptance-gaps-20261218.md`。
- 第 132 轮与 129 轮收口记录、外发预检和任务板接线说明：`reports/round-132-summary-20261218.md`、`reports/mail-monitor-prep-20261218.md`、`reports/round-r129-20261217.md`、`reports/taskboard-wire-20261217.md`。
- 待人/待放行 = `TASKS/HUMAN.md`；未到期外发排期 = `out/mail-20261209/CALENDAR.tsv`；待办台账 = `.pi/pending/ledger.jsonl`；上游 M 系列 = `TASKS/UPSTREAM.md`。
- Agent 执行退化/干扰审计（2026-12-19：噪音、规则矛盾、插件干扰清单与已执行清理）：`reports/agent-degradation-audit-20261219.md`。
- 2026-12-20 路线 3 主机侧排线与执行（硬件解码 iris / GPU / 传感器；含 D22 阶段二 G4/G5 PASS）：`reports/route-plan-20261220-hw.md`、`reports/route-plan-20261220-zuxos.md`、`reports/hw-route3-exec-20261220.md`。
- 2026-12-20 pstore 取证修复与复核、dwc3 v18 复核：`reports/forensic-channel-pstore-fix-20261220.md`、`reports/review-forensic-pstore-20261220.md`、`reports/review-dwc3v18-20261220.md`。
- 2026-12-20 外发草稿复核、pms!418 评审、wayland scanner/#343 备件：`reports/review-external-drafts-20261220.md`、`reports/review-external-drafts-ime-20261220.md`、`reports/pms-mr418-guido-review-20261220.md`、`reports/wayland-343-scanner-upgrade-20261220.md`。
