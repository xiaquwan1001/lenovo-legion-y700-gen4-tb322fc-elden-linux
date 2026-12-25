# 安卓线历史复盘：为什么安卓线历史上多次出问题（2026-12-19，只读整理）

> **2026-12-20 续篇**：`reports/android-line-history-followup-20261220.md`（12-19 事故对 8 类模式的复现、五条 E 门接线核对、phosh+mobian 状态更新）。
>
> 性质：**纯只读整理**，不碰设备、不改代码、不外发。边界：本文件为唯一新写产物。
> 口径：`[事实]` = 本仓报告/脚本/规则有直接行号或路径证据；`[推断]` = 由事实推出、无单独样本；`[未证实]` = 证据不足，不得当结论。
> **沿用 2026-12-18 已裁定口径**：a 槽流程退化「与模型切换无关，两后端同一模型，不得把模型当因果」（`reports/android-aslot-process-regression-20261218.md:4,6`）。本复盘的归因分层**只分技术根因 / 流程-工具-门禁 / 方案前提变化**三类，不设「模型」类。

---

## 回执（≤1 页）

- **事件计数**：时间线共 **24 条**（11-16 → 12-18）；可归为 **8 类反复模式**，其中 **6 类 ≥2 次**、2 类仅 1 次直接证据。
- **反复模式 top（按发生次数）**：
  1. **写盘/线刷覆盖非 Android 分区（`linux17`/ESP）** —— **3 次**（11-17 全量回原厂、11-18 `fastboot -w`、12-18 `t2-stock-lun45.sh`+`fastboot -w`）。
  2. **`fastboot --set-active` 搬 type GUID 造成半完成态/砖** —— **2 次**（11-20 22:35 翻到 b 侧、11-21 15:21–16:39 `ValidateSlotGuids` 砖；底因是同一缺陷，注释里此前已记）。
  3. **把出厂/旧 logfs 段当「本次启动」证据，归因做反** —— **≥3 次**（11-20 报告 §3.1、11-21 laneC、12-15 r110）。
  4. **槽属性/BCB confound 污染整轮样本** —— **≥3 次**（11-18 `boot_a` UNBOOTABLE、11-19 BCB 2/3 发、11-20 11:35、12-15 r110）。
  5. **管道/截断把失败判成成功（SIGPIPE / rc 被 `tee` 吞）** —— **≥2 次**（#584 截断 fastboot 响应；12-18 `tee` 吞 `exit 4` rc=0）。
  6. **证据采集窗口依赖人工物理动作、没设卡点，证据当场丢** —— **≥2 次**（11-21 09:17 丢 logfs seg0；12-18 交接链把未收口推迟到「物理复位后」）。
  7. **收尾门禁不在执行链里（doctor/commit/trial record = 0）** —— 12-18 三会话实证（对照 r128 有 7/10/1）。
  8. **归档件被原地改写工具污染（`fsck.f2fs -l`）** —— 1 次直接证据（12-18 两个硬链接件同被改坏）；`PITFALLS #513` 页缓存口径是同类「读/写工具反作用」旧案。
- **最硬根因（一句话）**：**「会覆盖什么 / 写没写对 / 做完算不算收尾」三件事全无机械判据——破坏性写操作只靠叙述里的 preflight 通过就放行、失败 rc 会被管道吞、收尾和交接不检查脏工作区/门禁/记录，于是同类的「覆写非 Android 分区 + 半完成态 + 证据读反 + 收尾无限推迟」反复发生。**
- **报告路径**：`reports/android-line-history-retrospective-20261219.md`

---

## 1. 事件时间线

> 证据列格式 `文件:行号`；节号表示该文件内 §。

| # | 日期（2026） | 事件 | 直接原因 | 后果 | 证据 |
|---|---|---|---|---|---|
| 1 | 11-16 夜~11-17 18:53 | **GPT-minimal 表**：`super→elden-super`、`userdata→elden-data` | 我方 Linux 布局改分区名/类型，未回原厂 | ABL 级 `Device Error`，Android/Linux 都起不来 | `reports/android-gpt-audit-r111-20261215.md:35`（§1 行 4）、`:114`（D1）；`archive/20261219-reports-old/bl-stuck-20261118-forensics.md:12` |
| 2 | 11-17 19:2x | **T1**：只写 88 KiB GPT（LUN0+LUN4 主备）回原厂 | 单变量对照（固件 39/39 未变） | 现象变「ABL 真启动」；根因 = **非原厂 GPT** | `reports/android-gpt-audit-r111-20261215.md:36,130`；`archive/20261219-reports-old/bl-stuck-20261118-forensics.md:16` |
| 3 | 11-17 20:02–20:04 | **整包原厂线刷 + `fastboot -w`** → Android 完全启动 | 为排除硬件做全量线刷 | ✅ `boot_completed=1`；**但 `linux17`/ESP 被覆盖**（Linux 首次被毁） | `reports/android-gpt-audit-r111-20261215.md:37`；`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90` |
| 4 | 11-18 19:0x | v1 `super_min` + **旧（未 wipe）`/data`** | 精简包上机 | ✅ 两发 `sys.boot_completed=1`（唯一成功样本） | `reports/android-gpt-audit-r111-20261215.md:39`；`archive/20261219-reports-old/android-boot-audit-20261122.md:13` |
| 5 | 11-18 ≤19:35 | **wipe `/data` 后首启 → 卡 ZUXOS 动画** | `/data` 状态变化（同表同镜像） | 首次失败；成为后续全部失败的分水岭 | `reports/android-gpt-audit-r111-20261215.md:40`；`archive/20261219-reports-old/android-boot-audit-20261122.md:20` |
| 6 | 11-18 | **`fastboot -w` + recovery factory reset** | `userdata` 被 patch0 扩到 449.7 GiB | **覆盖 `linux17` 区间 + discard 归零**（Linux 第二次被毁，数据确认丢失，11-19 重建） | `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:91,94`；`reports/android-linux-destroyed-20261218.md:109-110` |
| 7 | 11-18 20:09 | EDL 写 `gpt_post-surgery_main0.bin` 回 LUN0 | 恢复 Linux 双轨布局 | `userdata` 449.748→256.748 GiB + 新增 `linux17`；`vbmeta_system` type 换边 | `reports/android-gpt-audit-r111-20261215.md:42` |
| 8 | 11-19 19:5x–21:3x | v3 slim 上机 3 发 | 2 发被 BCB=`boot-recovery`/`bootonce-bootloader` 污染；1 发卡动画 | 3 发未进桌面（2 发不算有效样本） | `reports/android-gpt-audit-r111-20261215.md:43`；`archive/20261219-reports-old/android-boot-audit-20261122.md:21` |
| 9 | 11-20 11:35 | S1：清 BCB + 修 `boot_a` 属性 + 切槽 | `boot_a` 属性长期 `unbootable=1/retry=0`（#672） | 失败回落 `_b`；**新登记前置条件 = 先修槽属性** | `archive/20261219-reports-old/android-a-slot-attempt-20261120.md:24,40,55` |
| 10 | 11-20 22:30–22:38 | `fastboot --set-active` 半完成 → 只补 active 位 | `--set-active` 搬 type GUID 中途没走完 | LUN4 type GUID 翻到 b 侧，**a 侧按 ABL 判据非法**（持续到 12-15） | `reports/android-gpt-audit-r111-20261215.md:45`（§0 #5、`:18`） |
| 11 | 11-21 09:17 | S1 复测 | — | 落 recovery；**logfs seg0 未当场取，证据丢失** | `archive/20261219-reports-old/android-boot-audit-20261122.md:23`；`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:33` |
| 12 | 11-21 14:19–14:2x | **H5 三发**（原厂/自签 vbmeta × ext4/f2fs 空 `/data`） | 单变量对照 | 三发现象逐字相同 → 排除 H5、H6a；H6b/H7/H2 存活 | `archive/20261219-reports-old/a-slot-h5-three-way-20261121.md:10-16,48-52` |
| 13 | 11-21 15:21–16:39 | 又调 `fastboot --set-active` → **砖** | 半完成态：GUID 在 b 侧、active 位在另一侧 | ABL `ValidateSlotGuids: BootableSlot _b does not have valid guids` → 掉 fastboot | `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:1-28,39-41` |
| 14 | 11-21 晚 / 11-22 | 机制重判 + 证据链审计 | 发现 `logfs` 只写 seg0，seg1+ 是**出厂遗留** | 此前「ABL 走 recovery_a」「EBS 13311 同族」等推断**全部作废**（H1 归无样本） | `archive/20261219-reports-old/android-a-slot-laneC-20261121.md:15-29`；`archive/20261219-reports-old/android-boot-audit-20261122.md:32-40` |
| 15 | 12-15 16:06–16:23 | r110 E1/E3 两发（含 `console=ttyGS0`） | a 槽启动失败；a 尝试期 **USB 零枚举** | 两发失败回落 `_b`；串口通道也拿不到 a 槽输出；H7 存活 | `reports/android-a-slot-r110-20261215.md:6-9,22-25` |
| 16 | 12-15 17:02 | r111 GPT 对账 | 只读 | 定位出 a 侧 GUID 非法、userdata 缩小为共变项 | `reports/android-gpt-audit-r111-20261215.md:14-21` |
| 17 | 12-17 r121 | KSU 套件 + `vbmeta_a_root` + `init_boot_ksu` 刷 a 槽 | 目标 = root Android | +35 s 落 recovery（adbd 在 user build 上结构性死路）；**a 槽 Android 启动把 `metadata` 写坏**（`df4843e3→a4a7b81a`） | `reports/android-aslot-root-r121-20261217.md` §0；`reports/android-aslot-rawdump-rootcause-20261218.md:20-21` |
| 18 | 12-17 r127 | recovery 静态取证 | 只读 | 钉死 adbd `shell_service.cpp:380` 死因；确认恢复未消费 retry 属另一路径 | `reports/android-boot-recovery-r127-20261217.md:5,11-19` |
| 19 | 12-17 r128 | **E-A**：`--set-active=a` 后 boot | ABL 确实尝试 a 槽 normal boot，Android 侧内核/init 崩溃 | logfs 9 次 `_a` + 无 recovery；ABL retry 7→0 + UNBOOTABLE 后回落 `_b`；**否证「ABL 直走 recovery」** | `reports/android-aslot-ea-r128-20261217.md` §0 表、§2 |
| 20 | 12-18 13:31–16:14 | **三会话（92bee1be/dc9b123e/9a8602ec）流程退化** | 交接 brief 无结构、taskboard 无验收、无收尾闸 | 新写 7 sh+1 py；EDL 替代 fastboot；`getvar all \| head` 致 ABL USB 栈挂死需物理复位；**归档 metadata 被 `fsck.f2fs -l` 原地改坏**；doctor FAIL=7/无 commit/无 trial record | `reports/android-aslot-process-regression-20261218.md:11-19,29-32,34-39` |
| 21 | 12-18 13:38–16:14 | E-F/E-G/E-H/E-I | rawdump 找到 Android panic；E-H 钉出 ROM 包 capex 损坏 | 修 metadata/vbmeta 后 crash loop 消失但卡动画；E-I 写入后设备离线，**结果未取得** | `reports/android-aslot-rawdump-rootcause-20261218.md:4-8,33-38,70-79,83-88` |
| 22 | 12-18 17:14–17:23 | **`t2-stock-lun45.sh` 原厂全量线刷 + `fastboot -w`** | `patch0.xml` 把 `userdata` 扩到 449.75 GiB；只备份 GPT 表、preflight 只核原厂表 | **`linux17` 193 GiB 被 100% 吞并并被 mke2fs 元数据覆盖**（Linux 第三次被毁）；`rc=0` 被 `tee` 吞掉仍继续写 | `reports/android-linux-destroyed-20261218.md:9-14,44-57,82-85,104-107` |
| 23 | 12-18 17:36–17:52 | 交接单把「全量线刷已完成」当既定事实，下一会话继续写设备 | brief 无卡人项；无收尾闸 | `411aa5ce` 继续 `--set-active`+EDL+BCB wipe，直到用户质询才停 | `reports/android-linux-destroyed-20261218.md:26-28,114-119` |
| 24 | 12-18 19:2x | Linux 重建方案（只读） | 现无可用 Linux | 定位为重建非恢复；列出资产与 S1–S7 | `reports/linux-rebuild-plan-20261218.md:3-9,22-45,116-120` |

---

## 2. 归因分层

### 2.1 技术根因（设备/固件/OS 侧）

- **T1 GPT 改名/类型不符 → ABL `Device Error`** `[事实]`：11-16~11-17 GPT-minimal；`reports/android-gpt-audit-r111-20261215.md:114`。
- **T2 双轨布局下 `userdata` 与 `linux17` 的覆盖关系依赖具体 GPT 形态** `[事实]`：原厂 recovery.fstab 的 wipe 作用域只含 metadata/userdata，在双轨表下安全；一旦回原厂表，`userdata` 扩到盘尾就吞掉 `linux17`（`reports/android-linux-destroyed-20261218.md:49-57,110-113`）。`patch0.xml` 的 `NUM_DISK_SECTORS-6` 是机械推手（`:57`）。
- **T3 槽位/ABL 机制与工具语义错配** `[事实]`：`--set-active` 会搬 type GUID，未走完留半完成态（`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:6,39-41`）；`slot-attr.py` 与 `qbootctl -u` 的槽位语义不同（`PITFALLS #677/#487`）；`--set-active=a` **不写** BCB（`reports/android-aslot-ea-r128-20261217.md` §2）。
- **T4 AVB / vbmeta_system 尺寸与 slim super 不匹配** `[事实]`：原厂 `vbmeta_system_a` 的 hashtree 按 11.25 GiB 算，机上是 v1 slim 5296 MiB `system_a` ⇒ dm-verity `Hash device is too small`（`reports/android-aslot-rawdump-rootcause-20261218.md:7,22,26`）。
- **T5 `/data`+`/metadata` 状态/初始化路径（H6b）** `[事实]`：唯一贯穿成败的差异变量，但未上机证实（`archive/20261219-reports-old/android-boot-audit-20261122.md:26,37,72`）。r121 的 a 槽启动把 metadata 写坏 → r128 9 连崩中的 `Failed to read root inode`（`reports/android-aslot-rawdump-rootcause-20261218.md:20-21,27`）。
- **T6 观测黑盒 / 日志通道缺位（H7）** `[事实]`：a 槽失败只有目视、USB 零枚举、pstore 空；`logfs` 只写 seg0（`reports/android-a-slot-r110-20261215.md:9,25`；`archive/20261219-reports-old/android-boot-audit-20261122.md:38`）。
- **T7 原厂 ROM 包内 `com.android.ondevicepersonalization.capex` 损坏** `[事实]`：deflate 流全零段 = rawprogram 14 扇区空洞 → apexd 未挂载 → `BOOTCLASSPATH` 50 vs 51 → zygote `NoClassDefFoundError` 循环（`reports/android-aslot-rawdump-rootcause-20261218.md:74-79`）。
- **T8 recovery adbd 在 user build 上结构性不可用** `[事实]`：`shell_service.cpp:380` SIGABRT（`reports/android-boot-recovery-r127-20261217.md:11-19`）。

### 2.2 流程 / 工具 / 门禁缺口（执行与验收侧）

- **P1 交接 brief 自由文本、无验收/未收尾/门禁状态必填；taskboard 无 acceptance 字段且 `done` 默认 pass；与 handoff 零集成** `[事实]`：`reports/android-aslot-process-regression-20261218.md:36-37`；`reports/plugin-exec-acceptance-gaps-20261218.md:19-41`。
- **P2 会话链无收尾节点、三处（handoff / taskboard done / auto_switch off）都不检查脏工作区/门禁/record** `[事实]`：`reports/android-aslot-process-regression-20261218.md:38`；`reports/plugin-exec-acceptance-gaps-20261218.md:43-48`。
- **P3 高危写操作无机械覆盖比对 / 备份充分性 / rc 传播 / 写后判据 / 高危注册** `[事实]`（12-18 报告 §6 全为**建议**，未落地）：`reports/android-linux-destroyed-20261218.md:91-107,140-147`。
- **P4 规则只活在 AGENTS.md 文本里，不在执行链** `[事实]`：12-17 r128 有 doctor×7/commit×10 vs 12-18 全 0（`reports/android-aslot-process-regression-20261218.md:11-19`）；`trial.sh` record 0 条但报告里有 verdict（`reports/plugin-exec-acceptance-gaps-20261218.md:48`）。
- **P5 能用 fastboot/既有脚本却走 EDL、并在 `out/` 手写一次性写盘脚本** `[事实]`：12-18 三会话（`:29`、`:18`）；11-21 laneC 亦把「H5 fastboot 5 min」排在「EDL S3 30 min」之前（`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:61`）。
- **P6 管道/截断把失败判成成功** `[事实]`：`tee` 吞 `exit 4`（`reports/android-linux-destroyed-20261218.md:104-107`）；`fastboot getvar all | head` 截断致 ABL USB 栈不响应 OUT（`reports/android-aslot-process-regression-20261218.md:30`；`PITFALLS #584`）。
- **P7 归档/产物被原地改写工具污染** `[事实]`：`fsck.f2fs -l` 改坏两个硬链接 metadata 件（`reports/android-aslot-process-regression-20261218.md:31`）。

### 2.3 方案前提变化（非缺陷，但改变了「什么算成功」）

- **S1 「a 槽可弃」前提**：`TASKS/ANDROID-COMPAT.md:70`、`archive/20261219-reports-old/android-compat-20261026.md:223`、`archive/20261219-reports-old/android-without-aosp-20261202.md:76` —— 安卓原生 a 槽从目标降为可弃/校准用，直接影响「a 槽起不来值不值得追」的判断。
- **S2 2026-11-28 路线裁决**：G2 主路线改 **droidloom**，Waydroid 冷备（`TASKS/ANDROID-COMPAT.md:5-16`；`archive/20261219-reports-old/android-compat-route-decision-20261128.md:21`），a 槽常驻不再是 G2 前置。
- **S3 12-18 新事实改变前提**：① 原厂包自带 capex 损坏（非我方写盘点）；② 原厂 `vbmeta_system` 与 slim super 尺寸天然不匹配；③ Linux 根 `linux17` 已被三次事故证明无备份可救 ⇒ 需要 GPT 护栏而非「回退到 a 槽」（`reports/android-aslot-rawdump-rootcause-20261218.md:26,77`；`reports/linux-rebuild-plan-20261218.md:9`）。

> **明确不归因模型**：12-18 复盘已裁定「与模型无关，两后端同一模型」；本复盘不列模型类，只把 12-17 vs 12-18 的对照当「门禁不在执行链」的证据（`reports/android-aslot-process-regression-20261218.md:4,6`）。

---

## 3. 反复出现模式（≥2 次）与触发条件

| 模式 | 发生次数 | 触发条件 | 代表证据 |
|---|---|---|---|
| **R1 写盘/线刷/`-w` 覆盖非 Android 分区（`linux17`/ESP）** | **3**（11-17、11-18、12-18） | 目标写区 vs 当前设备 GPT 无机械比对；只备份 GPT 表、不备份分区本体；`patch0` 扩 `userdata` 到盘尾 | `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90-91`；`reports/android-linux-destroyed-20261218.md:44-57,91-97` |
| **R2 `fastboot --set-active` 搬 GUID 留半完成态/砖** | **2**（11-20、11-21；同一缺陷连踩两次） | 重复/中断的 `--set-active`；无 GUID 判据前置；脚本注释早已记录但无门 | `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:39-41,55`；`reports/android-gpt-audit-r111-20261215.md:45` |
| **R3 logfs/出厂段被当「本次」证据，归因做反** | **≥3**（11-20、11-21、12-15） | `logfs` 只写 seg0（#703/#937），seg1+ 为出厂遗留；seg0 下一次启动即被覆盖 | `archive/20261219-reports-old/android-a-slot-laneC-20261121.md:15-29`；`archive/20261219-reports-old/android-boot-audit-20261122.md:32-40`；`reports/android-a-slot-r110-20261215.md:24` |
| **R4 槽属性/BCB confound 污染样本** | **≥3**（11-18、11-19、11-20、12-15） | `boot_x` byte6 UNBOOTABLE 位使 ABL 直接跳过（#672/#695）；recovery/`adb reboot bootloader` 会写 BCB（#702） | `archive/20261219-reports-old/android-a-slot-attempt-20261120.md:24,55`；`archive/20261219-reports-old/android-boot-audit-20261122.md:21` |
| **R5 管道/截断把失败判成成功** | **≥2**（#584 截断 fastboot 响应；12-18） | `cmd \| head`/`\| tee` 未开 pipefail；SIGPIPE 打断设备侧 bulk 通道 | `reports/android-aslot-process-regression-20261218.md:30`；`reports/android-linux-destroyed-20261218.md:104-107`；`PITFALLS #584` |
| **R6 证据窗口依赖人工物理动作且无卡点，证据当场丢** | **≥2**（11-21 09:17 logfs；12-18 收尾推迟） | 落 recovery 后需当场 `dd logfs` 否则被覆盖；每轮等用户物理复位/看屏才接力，收尾被无限推迟 | `archive/20261219-reports-old/android-a-slot-laneC-20261121.md:31-34`；`reports/android-aslot-process-regression-20261218.md:38`；`reports/android-linux-destroyed-20261218.md:114-117` |
| **R7 收尾门禁不在执行链** | 1 轮三会话 + 对照证据 | brief 无验收结构、done 默认 pass、无收尾闸 | `reports/android-aslot-process-regression-20261218.md:11-19,34-38` |
| **R8 归档件被原地改写工具污染** | 1 次直接（12-18）+ 同类旧案 #513 | 对归档 `.img` 直接跑 `fsck.f2fs -l`（会改写镜像）；硬链接使一坏坏两 | `reports/android-aslot-process-regression-20261218.md:31`；`PITFALLS #513` |

> 注：R2/R4 的「触发条件」不是假设——`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:40-41` 明写「`gpt-slot-flip-active.py` 注释里早已记『连续做两次会出现半完成态』」，属**已知缺陷未进门禁**；R4 的 #672 也在 11-18 已记（`TASKS/sessions/2026-11-18-…`）。

---

## 4. 每类模式的防复发判据（现有 vs 缺；已修/未修/未证实）

| 模式 | 已有门禁/脚本/规则 | 仍缺 | 状态 |
|---|---|---|---|
| **R1 覆盖冲突** | `scripts/gpt-preflight.py compare --allow-drop`（默认拒少分区）；`scripts/android-linux-coexist-check.py`（16 条目两两不重叠，只 `android-v3-bringup-walkthrough.sh:553-556` 调用）；`scripts/elden-gpt-guard.py`（12-18 后新建，比对 canonical LUN0 表，非写入前覆盖预测）；`AGENT-OPS §2` 12-18 补的硬判据；`RUNBOOK LINUX-STATE-REPRO:313-314` 铁律 | **E-GPT-COVERAGE fail-closed**（当前设备 GPT vs 目标 rawprogram/patch/fastboot 的逐 LBA 覆盖预测，触及 allowlist 外分区拒执行）；**E-BACKUP-SUFFICIENCY**（本体备份+容量核验）；把 `elden-gpt-guard.py`/`gpt-preflight.py compare` 接进 `t2-stock-lun45.sh` 与 `fastboot -w` 前置（当前 `t2-stock-lun45.sh` 头注仍只要求「先过 rawprogram-preflight + 六 LUN dump」，**不判冲突**） | **未修**（12-18 报告 §6 为建议） |
| **R2 GUID 半完成态** | `scripts/gpt-slot-flip-active.py` 头注警示；`slot-attr.py`；`slot-switch.sh`；`archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md:47-55` 判据 | 把 `ValidateSlotGuids` 判据做成写前/写后机检（读回 `boot_x.type` vs `abl_x.type` 并拒「半完成」）；禁用裸 `fastboot --set-active` 重复调用 | **未修**（判据在文档/源码记录里，但无自动门） |
| **R3 证据读反** | `PITFALLS #703/#937/#485`；恢复后立即 `dd logfs` 已进 `android-v3-bringup-walkthrough.sh` recovery 分支（`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:187`） | 把「只写 seg0 / 出厂遗留」写进判据脚本并 fail-closed；`S0` 强制取 cmdline/logfs 的执行卡点 | **部分已修**（脚本已机械化，但「recovery 里 by-name/logfs 是否可用」`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:189` **未证实**） |
| **R4 槽属性/BCB confound** | `PITFALLS #672/#695/#702/#677`；`slot-attr.py`；`t2-stock-lun45.sh:21-24` 写前先 `slot-attr.py show`；`--set-active` 不写 BCB 已实证（`reports/android-aslot-ea-r128-20261217.md` §2） | 每次 a 槽实验前的属性/BCB 机械前置检查接入脚本（现在靠人工抄命令） | **部分已修**（判据成文、脚本内有提示，但非强制前置） |
| **R5 管道/截断** | `PITFALLS #584`；`scripts/t2-stock-lun45.sh` 头注 11-18 已改 `PIPESTATUS`（`reports/android-linux-destroyed-20261218.md:105` 记其为历史） | **E-RC-PROPAGATION**：调用包装 `set -o pipefail` / 直接捕获子进程 rc；脚本自判「不得判成功」即阻断同批后续写操作（12-18 仍以 `bash … \| tee` 调用致 rc=0） | **未修**（12-18 事故直接证明） |
| **R6 证据窗口/交接卡点** | `AGENT-OPS §2` 12-18 补硬判据；`reports/plugin-exec-acceptance-gaps-20261218.md:50-55` 候选改动 | **E-POST-STATE**（写后判据不成立禁 next step/handoff）；handoff brief 把「未收口/风险项」设卡人项；`taskboard acceptance` 字段 + `done` 默认为 `unverified` | **未修**（已投递 `~/pi-plugins` peer，待裁定；`reports/android-aslot-process-regression-20261218.md:52`） |
| **R7 收尾门禁** | `scripts/check-doctor.sh`；`scripts/trial.sh`；`scripts/close-txn.sh`；`AGENT-OPS §5`「收尾」定义 | 插件侧机械收尾闸：handoff/taskboard done/`auto_switch off` 三处检查脏工作区/门禁 rc/未建 record（`reports/plugin-exec-acceptance-gaps-20261218.md:46-48,52-54`） | **未修**（插件层无钩子） |
| **R8 归档件原地改写** | `AGENTS.md` 12-18 补「`out/`/`backup/` 下归档 `.img` 禁跑原地改写工具（`fsck.f2fs -l` 等）」；`reports/android-aslot-process-regression-20261218.md:47`；`PITFALLS #513` O_DIRECT 口径 | 机械护栏（`out/`/`backup/` 文件只读/哈希门；或把 `fsck.f2fs -l` 包一层拒绝归档路径） | **规则已修 / 机械门未修** |
| **高危动作注册（通用）** | `AGENT-OPS §2` 12-18 补「能用 fastboot 不进 EDL、一次性刷写脚本禁只落 `out/`、先查 `scripts/` 既有入口」 | **E-HIGHRISK-REGISTRY**：把 `t2-stock-lun45.sh`、`rawprogram*+patch*`、`fastboot -w`、`fastboot --set-active`、`qdl write` 注册为不可逆高危并自动引导阅读 + 回归夹具（阴性对照 = 该调用被拦） | **未修**（12-18 报告 §6 建议；`reports/android-linux-destroyed-20261218.md:147`） |

---

## 5. 事实 vs 推断 / 未证实项与缺口

**事实（有直接证据）**
- 12-18 流程退化与模型无关，已由用户 12-18 裁定（`reports/android-aslot-process-regression-20261218.md:4,6`）。
- 三次 Linux 根被毁（11-17 / 11-18 / 12-18）机制均为「全量原厂线刷或 `fastboot -w` 在 `patch0` 扩 `userdata` 到盘尾后覆盖 `linux17`」；11-17/11-18 见 `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:90-91`，12-18 见 `reports/android-linux-destroyed-20261218.md:44-57`。
- 12-18 的 `rc=0`、归档 metadata 污染、doctor FAIL=7/无 commit/无 trial record 均有会话与产物证据（`:11-19,31-32,104-107`）。
- `logfs` 只写 seg0、seg1+ 为出厂遗留（`archive/20261219-reports-old/android-a-slot-laneC-20261121.md:15-17`；`PITFALLS #703/#937`）。
- ABL 确实尝试 a 槽，失败后消费 retry 并落 `_b`（`reports/android-aslot-ea-r128-20261217.md` §2；`reports/android-a-slot-r110-20261215.md:9,66`）。

**推断（由事实推出、无单独样本）**
- 「三次覆写同一根因」：11-17 与 11-18 当时是否有 pre-write 覆盖比对，报告未逐一记载；按 12-18 已证机制推断为同类（`reports/android-linux-destroyed-20261218.md:109-113` 把 11-17/11-18 列为同类历史事故）。
- 12-18 的 E-I「换入完好 capex」是否能进桌面：写入/读回成功，但观测到 +14 s 即中断，属**未完成实验**（`reports/android-aslot-rawdump-rootcause-20261218.md:85-88`）。

**未证实项 / 缺口（不得当结论）**
1. **a 槽失败的真根因仍未闭环**：H6b（`/data` 初始化路径）、H2（super 内容）、H7（观测黑盒）、H1（ABL 槽位机制）在 11-22 审计里 4 项存活（`archive/20261219-reports-old/android-boot-audit-20261122.md:32-38,72-76`）；12-18 又叠加 capex 损坏/zygote 崩溃（`reports/android-aslot-rawdump-rootcause-20261218.md:74-79`），但目前无任何一发 a 槽成功进桌面的完整样本。
2. **`linux17` 无全量 rootfs 归档**（唯一硬缺口，`reports/linux-rebuild-plan-20261218.md:9`；`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:313-314`）；主机可用 67 GiB 容不下 193 GiB 备份（`:13`）。
3. **12-18 E-I 之后设备态未判**（`reports/android-aslot-rawdump-rootcause-20261218.md:87`）；`slot-attr.py` 缺 `partlun.py` ⇒ `mark-successful b` 失败（`INDEX.md:23`）。
4. **`fastboot getvar all | head` 致 ABL USB 栈挂死**的机制只写到「截断响应→不响应 OUT」（`reports/android-aslot-process-regression-20261218.md:30`），未独立复现；与 `PITFALLS #584` 同族但未合并登记。
5. **11-16 夜间 GPT-minimal 精确写入时刻**未取证（`reports/android-gpt-audit-r111-20261215.md:151`）。
6. **12-18 报告 §6 的五条 E 门**（E-GPT-COVERAGE / E-BACKUP-SUFFICIENCY / E-RC-PROPAGATION / E-POST-STATE / E-HIGHRISK-REGISTRY）均**未落地**（全文检索仅出现在 `reports/android-linux-destroyed-20261218.md:140-147` 建议段）。
7. **插件侧（handoff/taskboard）验收与收尾闸**待 `~/pi-plugins` owner 裁定（`reports/android-aslot-process-regression-20261218.md:52`），本仓无实现。
8. **`android-linux-coexist-check.py` 只被 `android-v3-bringup-walkthrough.sh` 调用**，未被 `t2-stock-lun45.sh`/`rawprogram-preflight.py`/`gpt-preflight.py` 串起床（`grep` 结果仅 `scripts/android-v3-bringup-walkthrough.sh:42,553-556` 等），覆盖冲突校验在执行链上**不完整**。

---

## 6. 来源清单

- `reports/android-aslot-process-regression-20261218.md` — 12-18 流程退化复盘（模型无关裁定、对照指标、根因三条、已补条款）。
- `reports/android-linux-destroyed-20261218.md` — 12-18 Linux 被毁全证（写前/写后 GPT 对照、`fastboot -w` 覆盖面、6 条门禁缺口、E 门建议）。
- `reports/android-aslot-rawdump-rootcause-20261218.md` — rawdump 找到 Android panic、dm-verity 尺寸、metadata 写坏、capex 损坏、E-F~E-I。
- `archive/20261219-reports-old/android-boot-audit-20261122.md` — 11-22 证据链审计（H1–H7 台账、成功/失败样本、E1–E3 实验）。
- `archive/20261219-reports-old/android-a-slot-attempt-20261120.md` / `archive/20261219-reports-old/a-slot-h5-three-way-20261121.md` / `archive/20261219-reports-old/android-a-slot-laneC-20261121.md` — 11-20/11-21 a 槽实验与机制重判。
- `reports/android-gpt-audit-r111-20261215.md` — 19 行历史时间线 + GPT 逐字段对账（label/size/GUID）。
- `archive/20261219-reports-old/bootloader-slotguid-brick-20261121.md` — `--set-active` 半完成态砖的源码级证据。
- `reports/android-a-slot-r110-20261215.md` / `reports/android-boot-recovery-r127-20261217.md` / `reports/android-aslot-ea-r128-20261217.md` / `reports/android-aslot-root-r121-20261217.md` — 12 月 a 槽各轮实验。
- `archive/20261219-reports-old/android-compat-route-decision-20261128.md` / `TASKS/ANDROID-COMPAT.md` / `TASKS/G2.md` — 方案前提变化（droidloom 主路线、a 槽可弃）。
- `reports/linux-rebuild-plan-20261218.md` — 重建路线（只读核对）。
- `reports/plugin-exec-acceptance-gaps-20261218.md` — 插件侧验收/收尾缺口证据。
- `RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md` — 11-17/11-18 历史事故与两条铁律。
- `PITFALLS/README.md`（#513/#598/#669/#672/#673/#675/#677/#695/#701/#702/#703/#706/#707/#584/#937）+ 对应 `PITFALLS/sessions/`。
