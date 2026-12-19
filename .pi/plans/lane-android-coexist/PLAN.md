# PLAN: lane-android-coexist — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D4`
> （报告注：与 G2 `C5`/`C9` 同族，见 §3；本文件按报告指名的 `lane-android-coexist` 建档）。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

共存契约冻结（Linux 零改动）；a 槽三次失败已排 H3/H4/H5；根因排序 **H6 > H7 > H1 > H2**；
droidloom 源码已本地克隆并编译通过（`/home/xuqianhui/src/droidloom`，`main@572e1c5`，aarch64 交叉缺 wayland-server:arm64）。

## 2. 开放项清单

- ① 三个最小单变量实验（BCB 清零纪律先行）。源：`TASKS/dim/D4.md` L7 开放项①。
- ② KSU 件已备未上机（`out/android-root-20261119/`）。源：同 L7 开放项②。
- ③ slim v3 首启判据。源：同 L7 开放项③。
- ④ Waydroid `C5` 剩 App 预览 / `C8` 书面结论 / `C9` 打分表的**工程片归属**：`C5`（U7 预览/前后摄切换）→ `lane-waydroid-camera`；
  `C9`（5 维打分表出数）→ `lane-compat-scorecard`；`C8` = 书面结论且 `D21` 已裁定「不做、不进日常线」＝归档，无工程余项。
  本 lane 不重复承载三者（源：同 L7 开放项④ + 报告 §3 两行）。
- ⑤ deb 化（Ubuntu/Debian 无打包分支 ⇒ 只能照社区 Fedora spec 形状自写；源 `archive/20261219-reports-old/droidloom-source-build-20261125.md`）。
  该条属本 lane 的工程动作，**不是**上游对象（社区线索 = issue #25）——上游面由 A 台账承载。

## 3. 判据

- ① 的判据：单变量实验每次只改一个变量，BCB 清零纪律先行；结果按 `archive/20261219-reports-old/android-boot-audit-20261122.md` 的口径记录。
- ③ 的判据：slim v3 首启成功（口径见 `archive/20261219-reports-old/android-slim-v3-20261119.md`）。
- 设备窗纪律：每次上机前 `bash scripts/device-lock.sh -w <秒>`；改动后可回滚（回滚件 sha 逐字节核对）。
- ② 的判据：KSU 件上机后 root 面可用且 Linux 侧零回归。

## 4. 指针

- 源：`TASKS/dim/D4.md`（L7 开放项①–④）；同族 `TASKS/G2.md` C5 行（L14）/ C9 行（L18）、`TASKS/dim/D21.md`（C8 的继承者）。
- 报告：`archive/20261219-reports-old/android-boot-audit-20261122.md`、`archive/20261219-reports-old/android-slim-v3-20261119.md`、`archive/20261219-reports-old/droidloom-source-build-20261125.md`；
  `TASKS/README.md` §2/§6（需求期口径，只读引用）。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D4 行）、§3（C5/C9 行）。
- 未决（不由本文件裁定）：报告 §1 与 §3 对同族给出两个 lane 名（`lane-android-coexist` / `lane-waydroid-camera` / `lane-compat-scorecard`），
  合并还是并存待 L0 裁决；本文件按点名建档并只保留 ①②③⑤。
