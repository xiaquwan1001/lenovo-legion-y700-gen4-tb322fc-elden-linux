# PLAN: lane-limbus-appsealing — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §2 行 `T57`
> （报告注：与 G2 `C9` 同源、可合并一个 lane；本文件按报告点名的 `lane-limbus-appsealing` 建档）。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

Limbus Company 1.118.0 在 droidloom 现形态启动 0.1–0.2 s 被 kill（`E AppSealing: Kill Process [20059]`）；
**真判据 = `Root_Detection=1` + `ErrCode 20059`**（`Emulator_Detection` 42 次全空已证伪）；
14 行通道矩阵 = **6 in-window / 7 out-of-window / 1 undecided**；
**2026-12-07 第四十轮 L0 处置：T57 收口（🟢 取证完成、无可行过法），不再投新采集窗**。

## 2. 开放项清单

- **停产状态（本 lane 的现行状态）**：属性面（product.name / fingerprint 前两段 / flavor / product.device / bootimage.build.fingerprint）、
  内核串面（`CONFIG_LOCALVERSION` A/B 两臂）、mounts 文本面（R1 切片）、SELinux 面（无可达开关）、syscall 面（未观测通道命中）、
  maps 面（唯一 undecided 行已判掉）**全部阴性**。源：`TASKS/next/T57.md`「★2026-12-07 第四十轮 L0 处置」节。
- **重启触发条件（任一命中才恢复本 lane）**：① 用户给新判定面线索；② 上游 droidloom 改 identity 生成方式；
  ③ 新样本 `.hkr` 出现 mount·device·bind 类键。源：同节「推翻条件」。
- **不投的三格（保持不投，勿重启）**：① uname 版本数值段（`7.3.6`）= 改整核版本号，成本 ≫ 判决价值；
  ② `maps fd 复读 1181` = 需逐事件时间戳的新采集（父代理 2026-12-05 已裁暂缓）；③ `libbinder` / 判定线程重编镜像 = 超 2026-11-28 用户裁决。
  源：同节「剩下的三格都不投」。
- 口径纪律：通道命中 ≠ 判据（历轮反复声明）；品牌/路径判据一律 `-i`（`PITFALLS #840`）；线程号口径不复现，判定按**进程族**看。源：r24/r26/r23 各节。

## 3. 判据

- 过法判据（源：`TASKS/next/T57.md` 原行判据列）：launch 后 **0 条** `E AppSealing: Kill Process`、进程存活 >60 s、`grim` 出游戏画面；
  阴性对照 = 只改「`ro.debuggable` 类无效项」应**仍**被 kill。
- 单变量实验纪律：每条都走「前置门（`resolve-activity` 可解析）→ 单键 → `.hkr` 三判据 → 回滚逐字节」；回滚件 sha 必须回基线。
- 在役件可复现门：`scripts/droidloom-supervisor-repro.sh --check`（rust-lld vs GNU ld 决定件大小；差链接器即混淆实验）。
- 取证零写盘纪律：只 debugfs/tracefs 临时位（用完 `TRACE_CLEANED`）+ `/tmp`；设备锁 `scripts/device-lock.sh -w <秒>`。
- 方法学两条（源：r36 内核 A/B 报告）：`droidloomctl launch` 会空发（有效 = pid 抓到 + 新报告 mtime > launch）；
  完整 `.hkr` 延迟 ~60 s 才落盘（窗内只有 164 B `.so.hkr`）。

## 4. 指针

- 源：`TASKS/next/T57.md`（L5 原行 + R0/R1 两轮 + 第十八至三十二轮各 ★ 节 + 第四十轮收口节）；同源 `TASKS/G2.md` C9 行（L18）。
- 报告：`archive/20261219-reports-old/limbus-appsealing-20261129.md`、`archive/20261219-reports-old/limbus-prop-experiment-20261129.md`、`reports/limbus-r1-mounts-20261130.md`、
  `reports/limbus-singlekey-20261205.md`、`reports/limbus-keys3-20261205.md`、`reports/limbus-libbinder-surface-20261205.md`、
  `reports/limbus-channels-r26-20261205.md`、`reports/limbus-singlekey-bootimage-r30-20261206.md`、`reports/limbus-r36-localversion-ab-20261206.md`。
- 件：`patches-userland/droidloom-*`、`out/limbus-*/`、`scripts/droidloom-supervisor-repro.sh`、`scripts/limbus-localversion-ab-arm.sh`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §2（T57 行）、§3（C9 行）。
