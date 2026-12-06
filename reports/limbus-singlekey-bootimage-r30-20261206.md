# limbus 单键实验（第三十轮 lane b）：`ro.bootimage.build.fingerprint` 存在性

**结论：NEGATIVE（键真生效，判据未变）** —— 部署后 `getprop ro.bootimage.build.fingerprint` 非空且与
`ro.build.fingerprint` 逐字符相同（自我证 16b），AppSealing 仍以 `Root_Detection=1` / `ErrCode=20059` 杀进程
（3.61 s 首个空 pidof，t+70 pidof 空，kills=3），回滚后阴性对照同型（20059，3.60 s）。设备已逐字节回滚。

> 三笔运行（同一 lane 内，审计行全部留档）：
> | 笔 | 时间 | 取值段 | 结果 |
> |---|---|---|---|
> | run1 | 12:47–12:50 | 照 lane 原文「从 `ro.build.fingerprint=` 行取」 | **INVALID-1**：product prop 里没有该行 ⇒ 一个键都没写进去（非「init 不认」，不能当机制证据）。件 = `out/limbus-bootimage-r30-20261206/run1-invalid1/` |
> | run2 | 12:57–13:01 | 8 键推导（name 键源写错） | **INVALID-1**：`ro.product.name` 不在 product prop（init 从 `ro.product.<partition>.name` 派生）⇒ 缺键不写。件 = `run2-invalid1-name/` |
> | run3 | 13:02–13:07 | 8 键推导 + name 回退到 `ro.product.product.name` | **NEGATIVE**（本报告主体） |

## 1. 判据（run3，同一 device-lock 窗 13:02:45–13:07:26 CST，281 s）

| 项 | 基线（在役 0f175d5c…） | 实验件（483f87d4…） | 阴性对照（回滚后） | 阳性标准 |
|---|---|---|---|---|
| `.hkr Root_Detection` | 1 | **1** | 1 | 0 |
| `.hkr ErrCode` | 20059 | **20059** | 20059 | ≠20059 |
| `.hkr hackingDetectedTimeFromLaunch` | 78 ms | **81 ms** | 82 ms | — |
| `E AppSealing: Kill Process [20059]` 计数 | 4 | **3** | 3 | 0 |
| 首个空 `pidof` | 5.89 s | **3.61 s** | 3.60 s | >60 s |
| t+70 s `pidof` | 空 | **空** | 空 | 非空 |
| `getprop ro.bootimage.build.fingerprint` | 空 | **非空 = `ro.build.fingerprint`** | 空 | 必须非空（否则 INVALID） |

判据件：`05/06-*`、`20/21-*`、`33/34-*`。launch 用的都是 `droidloomctl launch com.ProjectMoon.LimbusCompany`
（task=180 基线 / 181 判据 / 182 阴性对照；每窗 AppSealing 在 ~20059 杀后由 AM 重新拉起，故每窗 3–4 条 kill 行，
逐秒 pidof 序列已落 20/33 文件）。

## 2. 键真生效的自证（这是本笔与 run1/run2 的分水岭）

- `16a-value-precheck.txt`（部署前静态预证）：`props=` / `getprop_baseline=` 两行逐字符相同。
  8 键来源：`ro.product.brand=Lenovo`、`ro.product.product.name=aosp_cf_arm64_only_phone`（`ro.product.name`
  在本 image 不存在，由 init 从分区 name 派生）、`ro.product.device=droidloom`、`ro.build.version.release=17`、
  `ro.build.id=CP2A.260605.016`、`ro.build.version.incremental=15885347`、`ro.build.type=user`、`ro.build.tags=release-keys`。
- `16b-value-selfcheck.txt`（部署后）：`props=` = `getprop=` = `getprop_bootimage=` =
  `Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys`，`selfcheck = match`。
- `17-getprop-diff.txt`：滤噪后**可见键变化 3 行**——目标键（空 → 值）、`ro.boottime.*`、reboot reason
  （后两者是重启噪声）；`FINAL: NEGATIVE`。

结论：**「键在 Android 属性面可见、且值正确」已成立**，本轮否证的正是「补上这个键能过判定线程」这一条，
不是「键注入不进去」。

## 3. 改动与 ABI 差分（`10-edit.diff` / `13-abidiff.tsv`）

- 源码：`runtime/droidloom-supervisor/src/development.rs` `bind_product_properties()`，**1 个 hunk**，
  只 append `ro.bootimage.build.fingerprint=<推导值>`；缺任一键不写、不硬编码、不从 getprop 取。
  `development.rs` 打后 sha256 = `dfeda290…`；产物 `483f87d4…` / 3 170 320 B（在役 `0f175d5c…` / 3 164 608 B）。
- `13-abidiff.tsv`：`.rodata` 大小 **相同**（114 108）；`strings -a` 含目标键的行 **0 → 1**（唯一新增语义字面量）；
  目标函数 `bind_product_properties` 指令数 370 → 705。
- **如实登记（残余混淆）**：操作数级比较显示 1 075 个共有函数"不同"，几乎全是 `.llvm.<hash>` 符号后缀
  重命名 + 由插入代码引起的地址/编码变化（`ldr`↔`ldur`、`adrp`+`add` 序列），另有 371/356 条 strings 行的
  合并重排。**本实验件不是「只差一条 prop」的字节级对照**；但键生效的判据走的是 `getprop` 面（16b 自证），
  判据结论不依赖这些未改函数。同样的元数据/布局连带效应在 r29 已记录（源码绝对路径进 `-C metadata`）。

## 4. 回滚逐字节

- `30-rollback-deploy.txt` / `32-rollback-verify.txt`：`install -m755` 回备份 → `systemctl --user stop/start`
  → `sha256sum /usr/bin/droidloom-supervisor` = `0f175d5c15cdaa…`，`cmp -s` 与备份 **identical**；
  `droidloomd` = `2f44f1b0…`（未动）。
- 回滚后 `ro.bootimage.build.fingerprint` 回到空；`droidloomctl status` = `…; Android is ready`。
- 源码树：`development.rs` 回 `536c1287…`，`git status --porcelain` 与开工逐行一致（`40-src-restore.txt`）。
- 终态：`41-final-state.txt`（`--json status` = running/ready）。

## 5. 时间线（锁窗）

| 时刻（CST） | 动作 |
|---|---|
| 13:02:45 | `scripts/device-lock.sh -w 900` 取锁，driver 起（window_start） |
| 13:02:46–13:04:09 | 前置门 / 备份 / 基线 launch（task=180）+ 基线 `.hkr` |
| 13:04:09 | 源码单 hunk 落盘（dfeda290），repro `--build`（缓存 target，4.8 s） |
| 13:04:16 | ABI 差分；部署实验件 483f87d4 → cell restart → ready |
| 13:04:27 | 16a/16b 自证 match；判据 launch（task=181） |
| 13:05:51 | 显式回滚 → 0f175d5c（cmp identical）；阴性对照 launch（task=182，13:06:03） |
| 13:07:26 | 源码还原、终态落盘、driver 退出（window_end） |

## 6. 边界与残余混淆

- 只写 `/usr/bin/droidloom-supervisor` 一个设备文件；未碰 `droidloomd`/vendor/images/分区/`pm clear`；无 tracefs 常驻探针。
- 每次 launch 都伴随 AM 重启（同窗 3–4 次 kill），"存活秒"取首个空 pidof（3.6 s 量级与历轮一致）。
- 判据三笔（基线/判据/阴性对照）**同型**，故排除「环境坏掉造成假阴性」。
- `.hkr` 的 `hackingDetectedTimeFromLaunch` 78/81/82 ms 三笔一致，说明判定线程读键面没有变化。
- 键生效只证到「product 分区 build.prop 注入 `ro.bootimage.*` 被 init 接受」；它是否被判定线程实际读取
  （r28 uprobe 观察到读 2 次）在本轮未重复取证（未开 trace 窗）。

## 7. T57 下一动作（一行）

`ro.bootimage.build.fingerprint` 由"本机空"补成正确值仍 20059 ⇒ 属性面**全部读过且可写的键**（含这一条）已全阴性，
T57 属性面结案；下一件不要再投属性键，只在 `maps fd 复读 1181` 逐事件时间戳补齐（父代理 2026-12-05 裁决暂缓）
或「libbinder/判定线程重编镜像」（超 2026-11-28 裁决）里二选一重新裁决。

## 8. 件

`out/limbus-bootimage-r30-20261206/`：`drive.sh`（整笔可复跑，含 trap 与 16a 预证）、`abidiff.py`、`selfcheck.py`、
`00…41` 判据件、`16a/16b` 自证件、`lock-window.txt`、`run-log.txt`、`run1-invalid1/`、`run2-invalid1-name/`；
补丁 `patches-userland/droidloom-single-key-bootimage-20261206/`。
