# Limbus/AppSealing cell 20059：E9（`/proc/self/mounts` 内容清洗）与 E10（`/proc/self/maps` 内容清洗）host-only 证据对比 + 备料设计 — 2026-12-30

- 任务：为候选 **E9（mounts 内容清洗）** 与 **E10（maps 内容清洗）** 做 host-only 证据对比与单变量投臂备料设计。
- 边界（全部遵守）：**零设备动作**（未 ssh/adb/fastboot/qdl/droidloomctl，未 launch，未切槽）；**零 git commit/push/stage**；**未改任何既有报告/证据/源码/二进制**；本轮只新增本文件。
- 上游依据：`integrity/reports/limbus-droidloom-ftrace-20261230.md`、`integrity/reports/limbus-droidloom-uprobe-20261230.md`、`integrity/reports/limbus-droidloom-20059-rootcause-static-20261228.md`、`integrity/reports/limbus-droidloom-e1-e2-device-20261228.md`、`integrity/reports/limbus-droidloom-e1-e2-host-prep-20261228.md`；原始读数取自 `integrity/evidence/` 下既有目录。
- **状态总账**：20059 根因 **未解**；E9（mounts 内容）与 E10（maps 内容）**未证实 / 未上机 / 未部署**；本文件是备料，不是实验结论。

---

## 0. 结论（数字先行）

### 0.1 mounts

| 量 | cell（release 74，1.122.0 app uid 10105） | ZUXOS（1.5.10.259，12-25 collect） | 状态 |
|---|---:|---:|---|
| `/proc/self/mounts` 行数 | **340**（31,603 B，sha256 `cdd17c4d…a2c0c`，5 时点一致；app 与 cell shell 同 sha ⇒ app 与 cell init 同 mount ns） | **154**（`integrity/evidence/zuxos-risk-20261225/collect/mounts.txt`，采集于 2026-12-25T18:40:26+08:00）；报告另记「ZUXOS 同版 app mounts 164 行」——该 app 快照**原始件未留存**（`device/out/limbus-rootcap-20261225b/` 不在仓） | cell 340 **已实证**；ZUXOS 154 **已实证（原始件在仓）**、ZUXOS 164 **未留存** |
| `droidloom` 串行数 | **94**（= 源字段 61 + 目标路径 33） | **0** | 已实证 |
| ↳ 源字段 `droidloom-u1001`（synthetic sysfs 超块名） | **61** | 0 | 已实证 |
| ↳ 目标路径含 `droidloom` | **33** | 0 | 已实证 |
| `/dev/sda17` 行 | **98**（ext4 rw，宿主 `/data` 分区被 bind 进 cell） | **0**（ZUXOS 用 `/dev/block/dm-*` 64 行） | 已实证 |
| `overlay` 行 | **0** | 0 | 已实证 |
| `hwasan` 行 | **1**（`mounts:262` 单文件 bind：`/dev/sda17 /system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so ext4 rw,noatime,stripe=128 0 0`） | 0 | 已实证 |
| `seclabel` 挂载选项 | **0** | **134** | 已实证 |
| 12-30 ftrace：AppSealing 判定线程 `Thread-3`（tid 70063）`openat("/proc/self/mounts")` 成功 | **×3**：`2309.398916`(+84)、`2309.399288`(+84)、**`2309.550906`(+80，判定末尾)** | —（12-25b 全窗 app 0 次 open mounts/mountstats，报告口径） | 已实证（cell） |
| 12-30 ftrace：`/proc/self/mountstats` | **-13 EACCES ×2**（`2309.399277`/`2309.399283`，同线程） | — | 已实证 |
| 12-30 ftrace：app 家族 mounts openat 总数 | **4**（Thread-3 ×3 + `sCompany_zygote` 70204 ×1，`2310.055618`） | — | 已实证 |
| 历史 R1（1.118.0，2026-11-30，已回滚） | `grep -c droidloom` **92 → 31**、总行 **327 → 316（−11 masks）**、源字段 `droidloom-u1001` **61 → 0**；三判据仍红（`Root_Detection=1/ErrCode=20059/hackTime=87 ms`，`Kill Process=3`） | — | 已实证（历史轮，**不能**外推为「mounts 全净阴性」） |

- **R1 遗留未测面（口径必须写清）**：R1 只做了 (O1) sysfs 源字段中性化 + (O2) PATH 去 `/system/xbin` + (O3) 摘 11 条 `compat/removed-app` mask；清洗后**仍留 31 条 `droidloom` 目标路径**（16 `/dev/sda17` + 13 `tmpfs` + 2 `/dev/block/loop30`）与 **98 行 `/dev/sda17`**，且 `mountstats` 内容从未中性化。⇒ 「mounts 文本被排除」只在 1.118 版 + 该三改束的语义下成立；1.122.0（`.text` 差 99,446 B）且判定末尾又 open mounts 一次，**E9 未证实 / 未上机**。
- **74 版现态与 R1 的差异**：当前 cell 的 mounts 中 `removed-app` 命中 **0**（74 已无该批 mask），所以 R1 的 O3 在 74 上**无对象**；74 的 94 条 = 61 源字段 + 33 目标路径。

### 0.2 maps

| 量 | cell（1.122.0 app，baseline-pre-e1 @2000 ms） | ZUXOS（同版 1.122.0） | 状态 |
|---|---:|---:|---|
| `maps` 行数 | **4,506**（sha256 `805cc627…3747`；e0b 5 时点 3187→4370 增长） | **3,457**（报告口径） | cell **已实证**；ZUXOS **未留存**（原始快照不在仓，只有报告数字） |
| `libclang_rt.hwasan-aarch64-android.so` | **3 段**（`maps:2991/2993/2995`，`/system/lib64/bootstrap/…`，inode 7127052 = interposer 同 inode） | **无 hwasan**（报告口径） | cell 已实证；ZUXOS 未留存（报告口径） |
| `DroidloomFrameworkDisplayOverlay.apk` + idmap | **3 行**（`maps:4171/4172` apk 2 段 + `maps:4181` idmap） | 报告未记 | cell 已实证；ZUXOS 未留存 |
| `android-droidloom_dynamic_0` idmap | **1 行**（`maps:3641`，`/data/resource-cache/data@resource-cache@android-droidloom_dynamic_0-lXbj.frro@idmap`） | 报告未记 | cell 已实证；ZUXOS 未留存 |
| `libcovault-appsec.so` | 4 段（含 `rwxp` 代码段，`maps:924-928`） | 4 段（报告口径，同） | 两侧同形（报告） |
| `libclang_rt.ubsan_standalone-aarch64-android.so` | **4 段** | 报告未记 | **未证实**（ZUXOS 侧无原始件可比） |
| `cuttlefish_overlay_nfc.apk` + idmap | **3 行** | 报告未记 | **未证实**（ZUXOS 侧无原始件） |
| `libbinder.so` | 10 行（只有路径，无内容串） | 报告同形 | 已实证（文本面） |
| `(deleted)` 行 | **43** | 报告未记 | cell 已实证 |
| 敏感关键词 `magisk|supol|xposed|frida|substrate|kernelsu|riru|zygisk` | **0** | 0（e0b 报告） | 已实证 |
| 12-30 ftrace：Thread-3 读 maps | **`/proc/self/maps` ×2**（`2309.541346` +82、`2309.548620` +80）+ **`/proc/2227/maps` ×1**（`2309.514397` +80） | — | 已实证（cell） |
| 12-30 ftrace：app 家族 maps openat 总数 | **23**（`/proc/self/maps` 18 + `/proc/2227/maps` 5；含 `n.LimbusCompany` 70067 ×8、`sCompany_zygote` ×4、`UnityMain` ×1） | — | 已实证 |

- **E10 的可清洗边界（关键结论）**：maps 文本由内核按进程 VMA 生成，**用户态无法改写其内容**。可动的只有「映射本身/路径名」两类：
  1. `hwasan` 3 段的**路径串**可用 `ANDROID_SELINUX_COMPAT_PRELOAD` 改名（= 既有 **E2-B3** 候选，`development.rs:51-52` 常量 + `:810-819` bind 目标）消掉 `hwasan` 字样——但 **3 段映射仍然存在**（只是名字变了；若改成含 droidloom 的名字反而更差）。
  2. 要**真正去掉** hwasan 3 段，必须让 app 不预载 interposer ⇒ 走 **E2-B2**（zygote/framework `unsetenv`，需重建 image/framework，超 supervisor 边界）。
  3. `DroidloomFrameworkDisplayOverlay.apk` / idmap 路径名在 **vendor 镜像内容物**（`droidloom_arm64.mk:52` 的 `PRODUCT_PACKAGE_OVERLAYS` 包名）；改名 = vendor 镜像/包名改动 ⇒ 超本轮边界。
  ⇒ **E10 的「内容清洗」在 host-only 单变量口径下基本不可行**；现实可投的只有 E2-B3（换路径名，不改段数），且它同时是 interposer 注入入口，风险中-高。

### 0.3 总判词

- **E9**：mounts **读得到且读得成功**（Thread-3 3 次，末次紧贴判定末尾）；cell/ZUXOS 差异巨大（94 vs 0 条 droidloom、98 vs 0 条 sda17、0 vs 134 条 seclabel）。**未证实 / 未上机 / 未部署**；本文件给出三条实现路径 + 一个前置门（uprobe 判 libc 覆盖）。
- **E10**：maps **读得到且读得成功**（Thread-3 3 次含 `/proc/2227/maps`）；差异面 = hwasan 3 段 + droidloom overlay/idmap 3 行 + dynamic idmap 1 行。**未证实 / 未上机 / 未部署**；且「内容清洗」不可行，只能做路径名级的弱变量。

---

## 1. 证据来源（精确路径与口径）

| 面 | 路径 | 读数/口径 |
|---|---|---|
| cell app mounts | `integrity/evidence/droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-2000/mounts`（lines 1-340） | 340 行；`droidloom` 94（源字段 61 见 lines 198+；目标路径 33 见 lines 136/312 等）；`/dev/sda17` 98；`hwasan` 1（line 262）；`seclabel` 0；`removed-app` 0 |
| cell app maps | `…/baseline-pre-e1/app/2338241-2000/maps`（lines 1-4506） | 4506 行；hwasan 3 段（2991/2993/2995）；overlay+idmap 3 行（4171/4172/4181）；dynamic idmap 1 行（3641）；appsec 4 段（924/925/927/928） |
| cell 其他窗口同值 | `…/baseline-post-e1/app/2347129-*/mounts`、`…/baseline-post-e2/app/2356095-*/mounts`（各 340）、`…/e2-capture/app/2351617-*/mounts`（340）、`…/e1-capture/app/2342694-*/mounts`（**341** = E1 臂 +1 行 `/sys/module`） | 5 时点 × 5 臂一致性 |
| ZUXOS mounts（原始） | `integrity/evidence/zuxos-risk-20261225/collect/mounts.txt`（lines 1-154） | 154 行；`droidloom` 0；`/dev/block/dm-*` 64；`seclabel` 134；`sda17` 0；`overlay` 0；`hwasan` 0；含 `selinuxfs /sys/fs/selinux` |
| ZUXOS maps | **未留存**（`device/out/limbus-rootcap-20261225b/` 不在仓；`integrity/evidence/zuxos-risk-20261225/` 下无 maps 件） | 只能引用报告数字（3457 行、无 hwasan、libcovault-appsec 4 段）⇒ 标 **未留存/未证实** |
| 12-30 syscall 读集 | `integrity/evidence/cell-ftrace-20261230/app-events.tsv` | mounts 行 523/529/819（Thread-3）+ 1750（zygote）；mountstats 524/526（-13）；maps 257/259/260/261/470/576/586/743/800/811/1042/1043/1733/1735/1736/1737/1739/1741/1743/1744/2109/5590/5595 |
| 12-30 uprobe | `integrity/reports/limbus-droidloom-uprobe-20261230.md` §0.5–0.6 | Thread-3 属性 6 键×10 + root 键 4×1 + `getenv("TZ")`×9；无 mounts/maps 上层 API 证据（uprobe 未打 open/fopen） |
| 历史 R1（1.118） | `device/archive/20261219-reports-old/t57-r1-mounts-20261130.md` §0/§1.4/§2 | 92→31、327→316、源字段 61→0、仍 20059（hackTime 87 ms）；**已回滚**；§2 边界声明不可外推 |
| 历史 maps 内容面 | `droidloom/external/projects/armlinux-droidloom/reports/limbus-maps-content-20261205.md` §2③/§3 | 3 代 × 主/子 6 份 maps 全文：`Droidloom` 9 行 / 3 唯一路径；小写 `droidloom` 0（大小写敏感口径 pitfall） |
| supervisor 挂载/覆盖实现 | `droidloom/external/src/droidloom/runtime/droidloom-supervisor/src/development.rs`（行号为该 52 版树：`mount_proc_and_sys` 1431-1474；override 循环 850-895；`ANDROID_SELINUX_COMPAT_PRELOAD` 51-52；bind interposer 810-819；`.env("LD_PRELOAD", …)` 950。**74 版树的对应行号**见 `integrity/reports/limbus-droidloom-e1-e2-host-prep-20261228.md` §1.1：`mount_proc_and_sys` 1407、`/sys` tmpfs 1432-1454、`.env` 944-957、`ANDROID_SELINUX_COMPAT_PRELOAD` 51-52） | 决定 E9/E10 的实现点可行性 |
| cell.json 覆盖清单 | `droidloom/external/dl-droidloom-67/cell-spec-arm64.json` | `android_file_overrides` 53 项（含 droidloom 字样 target **13** 项）、`android_runtime_directories` 3 项（`/droidloom/{ime,classpath-compat,wifi}`） |
| interposer | `droidloom/external/src/droidloom/android/selinux-compat/selinux_compat.c`（165 行）+ `exported.map.txt` | 已 `LD_PRELOAD`，已导出/覆盖 `readlink`/`getfilecon` 等 |
| AppSealing 导入面 | `readelf -Ws --dyn-syms integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so` | 导入 `open`、`fopen`、`read`、`fdopen`、`opendir`、`readlink`、`access`、`stat`、`fstat`、`lstat`、`syscall`、`dlopen`、`dlsym`、`getenv`、`environ`；**无 `openat`** |

---

## 2. mounts：cell vs ZUXOS 细表与样例

### 2.1 可疑行分类（cell 340 行的 94 条 `droidloom`）

| 类别 | 行数 | 样例（原文） | host-only 可清洗性 |
|---|---:|---|---|
| 源字段 `droidloom-u1001`（synthetic sysfs sb 名） | 61 | `droidloom-u1001 /sys/devices/virtual/block sysfs ro,nosuid,nodev,noexec,relatime 0 0`（`mounts:198`） | **可**（R1 O1 已实证：`umount2("/sys",MNT_DETACH)`+重挂 `sysfs` ⇒ 61→0） |
| `/dev/socket/droidloom[-/]*` tmpfs | 15 | `tmpfs /dev/socket/droidloom/audio tmpfs rw,…,mode=700,uid=1001,gid=1001 0 0`（`mounts:136`） | **不可**（目标路径被 Android 服务/rc 消费；改名=多变量+rc 改动） |
| `/vendor/lib64/libdroidloom_*.dylib.so` bind | 10 | `/dev/sda17 /vendor/lib64/libdroidloom_composer.dylib.so ext4 ro,nosuid,nodev,noatime,stripe=128 0 0`（`mounts:312`） | **不可**（vendor 镜像内 target） |
| `/vendor/etc/init/droidloom-*.rc` | 2 | `/dev/sda17 /vendor/etc/init/droidloom-composer.rc ext4 ro,… 0 0` | **不可**（同上） |
| `/vendor/bin/hw/android.hardware.graphics.composer3-service.droidloom` | 1 | — | **不可** |
| `/apex/com.android.hardware.audio.droidloom(@1)` | 2 | `/dev/block/loop34 /apex/com.android.hardware.audio.droidloom ext4 ro,dirsync,nodev,noatime 0 0` | **不可**（apex 包名） |
| `/droidloom/{ime,classpath-compat,wifi}`（runtime dirs） | 3 | `tmpfs /droidloom/ime …` | **不可**（cell.json `android_runtime_directories` + rc 消费；cell.json 不在写白名单） |
| 非 droidloom：`/dev/sda17`（宿主 `/data` 分区） | 98 | `/dev/sda17 /apex/….ext4 ro,nosuid,nodev,noatime,stripe=128 0 0`（`mounts:5`） | **不可**（要换源需 loop/tmpfs，涉及数据面与掉电风险） |
| 非 droidloom：`/dev/loop0`(erofs apex) 25 + `/dev/block/loop34` 2 | 27 | — | 非品牌项（与 ZUXOS 的 `/dev/block/dm-*` 形态不同，记差异，但不可单变量改） |

- ZUXOS 侧：154 行，**0 条**命中 `droidloom`/`sda17`/`overlay`/`hwasan`；`/dev/block/dm-*` 64 行；`seclabel` 134 行；有 `selinuxfs /sys/fs/selinux`（cell 无 ⇒ 与 E8-F 相关，本文件不展开）。

### 2.2 12-30 ftrace 的读侧证据（AppSealing 真读到）

```
app-events.tsv:523  2309.398916 Thread-3 openat /proc/self/mounts   ret 84
app-events.tsv:529  2309.399288 Thread-3 openat /proc/self/mounts   ret 84
app-events.tsv:819  2309.550906 Thread-3 openat /proc/self/mounts   ret 80   ← 判定末尾
app-events.tsv:524  2309.399277 Thread-3 openat /proc/self/mountstats ret -13 EACCES
app-events.tsv:526  2309.399283 Thread-3 openat /proc/self/mountstats ret -13 EACCES
app-events.tsv:1750 2310.055618 sCompany_zygote openat /proc/self/mounts ret 69
```
- 口径：ftrace 只给 **openat 系统调用**（fd 号 84/84/80），**不给**读了多少字节/是否 `read()` 完整；`openat` 成功 ≠ 内容被解析（**未证实**）。
- 与 ZUXOS 口径差异：12-25b 全窗 app 对 mounts/mountstats 读取 **0 次**（kprobe 口径，报告），1.122.0 cell 是 3 次 ⇒ 两侧读集不同（**未证实**归因：库版本 / 探针口径 / 分支）。

### 2.3 历史 R1 的可用与不可用部分

| 项 | R1（1.118，2026-11-30） | 74/1.122 现态 |
|---|---|---|
| 总行 | 327 → 316 | 340（无 `removed-app` mask，O3 无对象） |
| `droidloom` 串 | 92 → 31 | 94（61+33） |
| 源字段 `droidloom-u1001` | 61 → 0 | 61（未中性化） |
| 剩余 `droidloom` 目标路径 | 31（16 sda17 + 13 tmpfs + 2 loop30） | 33（15 socket + 10 vendor lib + 2 rc + 1 bin + 2 apex + 3 /droidloom） |
| `/dev/sda17` 行 | 98（未变） | 98（未变） |
| `mountstats` 内容 | 未动（R1 §2.6 自认遗留） | 未动 |

⇒ R1 已否证「**源字段 + masks**」这两个结构特征；**未**否证 droidloom 目标路径 33 条与 sda17 98 行。E9 的价值正在这两块 + mountstats。

---

## 3. maps：cell vs ZUXOS 差异与可清洗边界

### 3.1 差异清单（cell 有 / ZUXOS 报告口径）

| 路径 | cell 行数 | ZUXOS | maps 原文样例 |
|---|---:|---|---|
| `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` | 3 | 无（报告） | `ff8f85cc1000-ff8f85cc2000 r--p 00000000 103:01 7127052 /system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（`maps:2991`，r-xp 在 2993、再 r--p 在 2995） |
| `/vendor/overlay/DroidloomFrameworkDisplayOverlay.apk` | 2 | 报告未记 | `… r--s 00000000 07:03 254 /vendor/overlay/DroidloomFrameworkDisplayOverlay.apk`（`maps:4171/4172`） |
| `/data/resource-cache/vendor@overlay@DroidloomFrameworkDisplayOverlay.apk@idmap` | 1 | 报告未记 | `maps:4181` |
| `/data/resource-cache/data@resource-cache@android-droidloom_dynamic_0-lXbj.frro@idmap` | 1 | 报告未记 | `maps:3641` |
| `/system/lib64/libclang_rt.ubsan_standalone-aarch64-android.so` | 4 | 报告未记（**未证实**） | — |
| `/product/overlay/cuttlefish_overlay_nfc.apk` + idmap | 3 | 报告未记（**未证实**） | — |
| `libcovault-appsec.so` | 4 | 4（报告，同） | `maps:924-928`（含 `rwxp`） |
| `(deleted)` | 43 | 报告未记 | jit-cache/memfd |
| 敏感 root/frida 关键词 | 0 | 0（报告） | — |

> 口径注：`grep -c Droidloom` = **3** 行（2 apk + 1 idmap）；小写 `grep -ci droidloom` = **4** 行（多 1 条 `android-droidloom_dynamic_0` idmap）。历史 T57 R2 只用小写 grep 漏掉 3 行（pitfall「大小写敏感」）。两侧都按 `-i` 口径报数才安全。

### 3.2 可清洗 / 不可清洗边界（结论）

| 目标 | host-only 单变量可行？ | 依据 |
|---|---|---|
| 去掉 `hwasan` 字样（路径串） | **可**：改 `ANDROID_SELINUX_COMPAT_PRELOAD`（`development.rs:51-52`）+ 对应 bind 目标（`:810-819`）+ LD_PRELOAD（`:950`）⇒ 需同源重建 supervisor pair | 仅改文本串；**3 段映射仍在**；选名不得含 `droidloom` |
| 去掉 hwasan 3 段本身 | **不可**（supervisor 边界内）；须 E2-B2（zygote/framework `unsetenv("LD_PRELOAD")`）⇒ 需重建 framework/image | interposer 是 `LD_PRELOAD` 唯一注入入口（e1e2-host-prep §2.2） |
| 去掉 `DroidloomFrameworkDisplayOverlay.apk` 映射 | **不可**：路径/包名在 vendor 镜像（`droidloom_arm64.mk:52`）；idmap 名由包名派生（`/data/resource-cache/…@idmap`） | 需 vendor 镜像/包名重编 |
| 去掉 `android-droidloom_dynamic_0` idmap | **不可**（supervisor 边界内）：`/data/resource-cache` 运行时缓存，来源未追（**未证实**：删除后会被重建？） | 需只读预查（见 §3.3） |
| **改写 maps 文本内容**（过滤行） | **不可**：maps 由内核按 VMA 生成，用户态不能伪造；只有内核 procfs 补丁能做到（不做） | 见 §1 `development.rs`/内核能力 |
| 改 maps 段 flags/permissions | **不可**（随 .so 映射语义） | — |

### 3.3 可零写闭合的预查（host-only 清单，全部未上机）

1. 读 `device/out/…/system.img`（若在盘）或 AOSP 源码确认 `android-droidloom_dynamic_0` 的**来源包/产物**；若在 vendor 侧，与上表同判「不可」。
2. 确认 ZUXOS 侧 `ubsan_standalone` / `cuttlefish_overlay_nfc.apk` 是否存在——**原始件未留存**，只能在下一只读窗补采（需批准）。
3. 读 `libcovault-appsec.so` 反汇编，确认读 `/proc/self/maps` 的调用点走 `open`/`fopen` PLT 还是 `syscall()`（决定 E9-C/E10 的 hook 覆盖）。

---

## 4. E9 单变量投臂设计（mounts 内容清洗）

> 前置：**全部未上机 / 未部署 / 需批准**。纪律沿用 E1/E2 窗口（e1e2-device §2.1/§2.4）：整笔 `device-lock.sh`；远端经 `device-ctl ssh/put/get`；设备侧 POSIX sh 落 `/tmp`；不删不写 `.sealing_reports`（只读 + 前后 sha 对账）；不动 GPT/分区/boot/固件/cell.json；收尾屏态 teardown + `/tmp` 清理。

### 4.1 cleanup 规范（cleanup spec；先写死，装不上机）

对 app 可见的 `/proc/self/mounts`（以及可选 `/proc/self/mountinfo`、`/proc/self/mountstats`）定义**清洗后的目标词法**：

| 规则 | 动作 | 覆盖行数（74 现态） |
|---|---|---:|
| R-A 源字段品牌中性化 | 把 `droidloom-u1001` → `sysfs`（保留其余字段/flags/顺序） | 61 |
| R-B 目标路径品牌中性化 | 把 `droidloom` 目标路径改名到中性名（需同步 rc/服务/cell.json） | 33（**本轮不做**，需 image/cell.json 批准） |
| R-C 宿主块设备源中性化 | `/dev/sda17` → 中性源名（需换挂法，风险高） | 98（**本轮不做**） |
| R-D 行过滤（白名单/黑名单） | 服务端生成清洗副本，逐行过滤掉含品牌/droidloom 的行 | 可选（服务端生成时一并做） |
| R-E 保持语义 | 挂载顺序、flags、fstype、0 0 后缀不变；`mountstats` 同步同规则 | — |

**判读口径**（必须先写死，避免事后解释）：清洗后的副本要过 3 条自检：
1. 行数、`sha256`、`grep -ic droidloom`、`grep -c /dev/sda17` 记入证据；
2. 与原始 `/proc/self/mounts` 做 `diff` 断言「只有预期行被改/删，其余逐字节相同」；
3. app 侧读到的 fd/内容自检（`/proc/<hostpid>/fd`、或窗口内 `cat` 对照）可比对。

### 4.2 实现点评估（核源码可行性）

| 实现点 | 做法 | 可行性 | 主要障碍 |
|---|---|---|---|
| **E9-A supervisor 结构减行**（`development.rs`） | 复刻 R1 O1：`neutralize_sysfs_superblock_source()`（`umount2("/sys",MNT_DETACH)` + `mount("sysfs","/sys",…)`），在 `make_mounts_private()` 后调用 | **可（单变量，源码在位）**：`development.rs` 有 `make_mounts_private()`；R1 补丁 `droidloom/local-patches/patches/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch` 可参考（要按 74 树重建） | 只消 61 行 ⇒ 剩 33 条目标路径 + 98 条 sda17，**不是「全净」**；对 1.122 是否有信号未知 |
| **E9-B `android_file_overrides`** | 用 cell.json 覆盖 `/proc/self/mounts` | **不可行（代码实证）** | ① override 循环（`development.rs:850-895`）先 `symlink_metadata(target)` 且要求 `target` 是已存在的「文件/目录」（`!is_file() && !is_dir()` → `InvalidInput`）；`/proc` 是 `mount_proc_and_sys()`（1431）**之后**才挂的，override 时 `root/proc` 都还不存在；② `/proc/self/mounts` 是 procfs 生成的魔名，非普通文件，bind 覆盖还要求 source/target 类型相同；③ 即便可行，pull 一方还要 cell.json 改动（不在写白名单） |
| **E9-C interposer 内容过滤**（`selinux_compat.c` → `libdroidloom_selinux_compat.so`，已 `LD_PRELOAD`） | 在 interposer 里 hook `open`/`openat`/`open64`/`fopen`/`fopen64`，对 path == `/proc/self/mounts`（并 `/proc/<pid>/mounts`、`/proc/thread-self/mounts`）重定向到 supervisor 预生成的中性副本（如 `/dev/__clean_mounts`，0444）；同时可 hook `readlink`（已在该文件）。**不新增 maps 条目**（同 inode） | **部分可行（需同批改 supervisor + interposer 两件）** | ① AppSealing 导入 `syscall` ⇒ 若它用 `syscall(__NR_openat,…)` 直呼会**绕过** PLT hook（**未证实**，需 vsyscall 反汇编/或 uprobe 前置）；② bionic 内部 `fopen→__openat` 走 hidden 符号（不共享 PLT），需按具体 libc 版核对（**未证实**）；③ 语义面扩大（对 app 家族所有进程读 mounts 生效）；④ 要把「清洗副本」放进 cell root 需 supervisor 写文件（`/dev` 是 `create_private_dev`） |
| **E9-D 内核 procfs 过滤** | 内核补丁改 `/proc/*/mounts` 输出 | **不做**（需重建内核 + boot，验证成本/风险大） | — |
| **E9-E mountstats** | `mountstats` 在 cell app 侧是 EACCES（12-30 ftrace ×2），但 app 可 `openat` 返回 -13 …  | 低优先（读不到的文件无需清洗） | 若后续放行读再补 |

**结论（备料）**：E9 的 host-only 可落地只有两条：
- **E9-A1**（单变量·结构）：supervisor 复刻 R1 O1（源字段 61→0）——最便宜，但只把 94 条品牌降到 33 条，属「缩面」不是「全净」。
- **E9-C1**（组合·行为）：interposer 把 `/proc/self/mounts` 读重定向到中性副本（`droidloom`/`sda17` 行全去掉）——才是真正「全净」，但要 supervisor+interposer 同批两件改动，且必须先闭合「AppSealing 是否用 `syscall()` 直呼读 mounts」这个前置门（**E9-P0**）。

### 4.3 前置门（E9-P0，零写或只读一窗，未上机）

- **E9-P0-a（host-only，可立刻做）**：反汇编 `libcovault-appsec.so` 搜 `syscall` 调用点，并与 12-30 ftrace 的 `openat` 事件对齐（Thread-3 读 mounts 的 3 个 fd 号 84/84/80 对应的是哪个调用点）；若走 libc PLT，E9-C1 覆盖有基础，否则 E9-C1 直接降级。
- **E9-P0-b（只读上机窗，需批准）**：在 cell libc 的 `open`/`openat`/`fopen`/`syscall` 上做第二种 uprobe（沿用 `cell-uprobe-20261230` 的两窗脚本），采一次基线 launch，看 Thread-3 读 `/proc/self/mounts` 时命中的是哪个函数。不出常驻改动。

### 4.4 E9 投臂设计（E9-A1 / E9-C1）

#### E9-A1（supervisor 源字段中性化，单变量）

- **改动**：`development.rs` 在 `make_mounts_private()` 之后加 `neutralize_sysfs_superblock_source()`（R1 O1，按 74 树重做补丁；只此一处）。
- **预期读数**：`grep -c '^droidloom-u1001' /proc/self/mounts` 61→0；`grep -c droidloom` 94→33；总行 340 不变；`grep -c /dev/sda17` 98 不变；`mountstats` 同步 61→0。
- **产物/校验**：`droidloom/local-patches/patches/droidloom-e9-20261230/0001-e9a1-neutralize-sysfs-source.patch`；`device/out/droidloom-74-e9/{baseline,e9a1}/{droidloom-supervisor,droidloomd}` + `SHA256SUMS`；构建（rustc 1.93.0 + trixie arm64 sysroot，`cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor`）；`cargo test --locked --offline -p droidloom-supervisor --lib`（宿主 x86_64 预期同 baseline：170 passed / 2 failed(unshare userns EPERM 既有) / 2 ignored）；静态自检脚本（32 项口径，见 e1e2-static-check）。
- **部署**：同源 pair 两件同批换（`PITFALLS #630`）+ `/usr/bin/droidloom*` 全量备份到 `/root/droidloom-backup-e9-<UTC>/`（先于任何写 `PITFALLS #913`），`sha256sum -c` 读回；`systemctl --user stop droidloom.service` + `systemctl stop droidloomd.service`；`ps -eo comm | grep -cx 'droidloom-super'` = 0；`install -m 0755`；`test -s` + sha 逐字节；只走桌面属主 user unit 真停启（`PITFALLS #920`），就绪双绿（journal `Android is ready` + `droidloomctl status`）+ `true_restart=1`。
- **上机判据（三判据，与 E1/E2 同）**：`.hkr Root_Detection=0`（`ErrCode` 非 20059） ∧ logcat `Kill Process` = 0 ∧ app 存活 > 60 s（`alive_at_60s=1`）。
- **行为读回**：`grep -c '^droidloom-u1001'` = 0、`grep -c droidloom` = 33、`wc -l` = 340、`grep -c '/dev/sda17'` = 98（与清洗规范自检 3 条）。
- **阴性对照**：回滚旧 pair → 重启 → 复跑 Limbus 应仍 `Root_Detection=1/20059` + Kill≥1 + 存活<60 s（判据有牙、窗口未污染）；同窗不换件重跑一次确认基线稳定。
- **回滚**：从备份全量恢复 `/usr/bin/droidloom*` → 逐件 sha 对比 `SHA256SUMS.before` → 真停启 + 双绿 + `true_restart=1` → 复跑基线阴性对照。
- **风险**：中（改 cell 入口二进制的挂载编排；`/sys` 重挂若失败 cell 不 ready；立即回滚）；不影响 app 数据面。

#### E9-C1（interposer 读重定向，目标「全净」）

- **改动两件（同批）**：
  1. `selinux_compat.c` 新增只读 `open`/`openat`/`open64`/`fopen`/`fopen64` hook：当 `path` 命中 `/proc/self/mounts`（含 `/proc/<pid>/mounts`/`/proc/thread-self/mounts`）且当前进程是目标 app（建议 `getuid()==10105` 或 env `DROIDLOOM_CELL` + cmdline 含 Limbus）时，改为 open `/dev/__droidloom_clean_mounts`；其它路径走真实 `syscall(__NR_openat,…)`（该文件已有「不递归、直呼内核」的既有写法可依，见 `selinux_compat.c:31-40` 的 `readlink`）。
  2. `development.rs`（`create_private_dev` 附近）在 cell 启动时把**清洗副本**写入 cell root 的 `/dev/__droidloom_clean_mounts`（按 §4.1 R-A/R-D 规则由原始 `/proc/self/mounts` 生成；mode 0444；`ro,nosuid,nodev,noexec`）。
- **预期读数**：app 视角 `cat /proc/self/mounts`（经 hook）= 清洗副本：`droidloom` 0、`/dev/sda17` 0（或 R-C 未做时仍 98，需在规范里写明目标）、seclabel 仍 0；`sha256` 记录；**非 app 进程（init/zygote/vold）读到的仍是真 mounts**（hook 只在 uid 10105 生效）⇒ `droidloomctl status`/`systemctl --failed` 应无回归。
- **风险（中-高）**：① hook 覆盖面不足（`syscall()` 直呼）⇒ 可能假阴性；② `fopen` 内部调用路径（bionic hidden 符号）⇒ 必须先用宿主交叉 stub/needs 核对，且在设备侧用「fd 号变化」做读回自检；③ 副本与真实 mounts 时间点不一致（生成于 cell 启动，后续 Android 又会挂载/卸载 mount 点，如 vold 挂载 `/storage/emulated`）⇒ 副本会**陈旧**（需要 app 侧 hypertime/二次刷新方案；这是 E9-C1 最大技术障碍，**未证实**能否接受）；④ 若 app 还读 `/proc/self/mountinfo` 也需同规则（12-30 ftrace 无 mountinfo 事件 ⇒ 可先不做）。
- **上机判据/阴性对照/回滚**：同 E9-A1；额外加**机制阴性对照**：把 hook 打开但返回**逐字节相同**的副本（identity transform）→ 应仍 20059（排除「换机制本身」而非「内容」的子变量）；回滚 = 恢复 `libdroidloom_selinux_compat.so` + supervisor pair 两件（备份含 usr/lib 下 interposer 件与 `/usr/bin/droidloom*`，sha 登记）。

#### E9 建议臂序（**未上机**）

`E9-P0-a（host 反汇编）→（若走 libc PLT）E9-P0-b（只读 uprobe）→ E9-A1（最便宜单变量）→ 若 A1 阴性且 P0-b 支持 hook 覆盖 → E9-C1`
（不建议：E9-B `android_file_overrides`、E9-D 内核、E9-E mountstats、R-B/R-C 改名）

---

## 5. E10 单变量投臂设计（maps 内容清洗）

> 前置：**全部未上机 / 未部署 / 需批准**。

### 5.1 cleanup 规范

maps 由内核生成，没有「内容清洗」的合法用户态入口；能定义的只有「**映射集/路径名清洗**」：

| 规则 | 动作 | 影响行数 | 可行性 |
|---|---|---:|---|
| M-A 预载路径中性化 | 把 `LD_PRELOAD` 指向的 interposer 挂到不带 `hwasan` 的中性路径（改 `ANDROID_SELINUX_COMPAT_PRELOAD` + bind 目标 + `:950`） | 3（路径串变，段数不变） | 可（= 既有 **E2-B3**） |
| M-B 去掉 3 段 hwasan | app/zygote `unsetenv(LD_PRELOAD)`（E2-B2） | 3 段消失 | **不可**（supervisor 边界外，需重建 framework/image） |
| M-C 去 overlay 路径 | 改 vendor 镜像的 `DroidloomFrameworkDisplayOverlay` 包名/路径 + idmap 名 | 3 | **不可**（vendor 镜像） |
| M-D 去 dynamic idmap | 追源后定（**未证实**是缓存还是产物） | 1 | 未证实 |
| M-E 通用内容过滤 | 内核 procfs 打补丁 | 全体 | **不做** |

### 5.2 实现点评估

| 实现点 | 源码/位置 | 可行性 | 备注 |
|---|---|---|---|
| supervisor 换 preload 路径（M-A） | `development.rs:51-52`（常量）+ `:810-819`（bind 目标）+ `:950`（`.env("LD_PRELOAD", …)`）；另 `cell-spec-arm64.json` 有 target `/vendor/lib64/libdroidloom_selinux_compat.so`（override 源匹配），改路径需同名对齐 | **可（单变量）** | 需要「新的路径名已被 override 覆盖/或能自建」；使 `maps` 出现一个新名字的 3 段 .so（**不减轻段数**）；须核对 linker namespace 是否允许 app 预加载（E2-B3 已经标注**未证实**） |
| zygote/framework `unsetenv`（M-B） | AOSP framework / libnativeloader / zygote（需 image 重建） | **不可（超 supervisor 边界）** | 同时会打断 interposer 的 SELinux 兼容层（app 侧 4 次 `getfilecon` 是通用初始化路径，e0b 证据）⇒ 可能引入 cell/app 启动风险 |
| vendor overlay 改名（M-C） | `droidloom_arm64.mk:52` / `device/.../framework-display-overlay/Android.bp:6` | **不可（需 vendor image 重建）** | 且 idmap 名派生 ⇒ 同一个变量包含三处 |
| 内核 maps 过滤（M-E） | 内核 `fs/proc/task_mmu.c` 类 | **不做** | 需内核重建 + boot |

### 5.3 E10 投臂设计（仅 M-A = E2-B3，作为弱变量）

- **变量**：只把 interposer 的预载路径从 `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` 移到中性名（建议 `/system/lib64/bootstrap/libdroidloom_selinux_compat.so` 会自带 droidloom 字样，**不选**；建议中性 `/system/lib64/bootstrap/linker_compat.so` 或 `/system/lib64/linker_compat.so`，实际名字 **需批准后定**）。
- **预期读数**：app maps `grep -ic hwasan` 3→0（3 段新名字仍在，段数不变）；`grep -ic droidloom` 4 条（overlay 2 + 2 idmap）不变；maps 行数不变；`environ` 的 `LD_PRELOAD` 值变。
- **判据**：三判据；**阴性对照**：回滚旧 pair → 仍 20059；策略上先做 E9-A1 与 E10-M-A 的**先后分开**（两者都动 supervisor 但互不相同；不能同批投）。
- **风险（中-高）**：linker namespace 是否允许该路径预加载（**未证实**）；若 namespaces 拦截预载 ⇒ init/services 可能起不来（cell 不 ready）⇒ 立即回滚；`E2-B3` 本已在 `e1e2-host-prep §3` 列为「待验证低风险候选，未做」。

### 5.4 不建议

- 不要投「maps 内容过滤」类（M-E 内核、或任何声称能改 maps 文本的方案）：**不可行** + 高风险。
- 不要在 maps 上期待「全净」：即便 M-A 做了，hwasan 3 段的名字可换但段仍在；`DroidloomFrameworkDisplayOverlay` 3 行不可在 supervisor 边界内改（M-C）；`android-droidloom_dynamic_0` 来源 **未证实**（需先只读追源）。
- 与 E9 的排序：**E9-A1 优先于 E10-M-A**（mounts 有明确 3 次成功读 + 末次贴判定末尾 + 历史 R1 只否证了源字段/masks 部分；maps 侧 ZUXOS 原始件未留存，差异归因更弱）。

---

## 6. 状态分档（只用 未解 / 未证实 / 未上机 / 未部署）

| 分档 | 内容 |
|---|---|
| **未解** | droidloom cell Limbus 1.122.0 `Root_Detection=1/20059` 根因 |
| **未证实** | E9（mounts 内容清洗）是否使三判据翻绿；E9 中「1.122 判定末尾读 mounts」是否进入判定分支（只知 openat 成功）；AppSealing 读 mounts 是否走 libc PLT（`syscall()` 可绕过 interposer hook）；bionic `fopen` 是否走共享 PLT（需按 libc 版核对）；E10（maps 内容/路径）是否参与 20059；`libclang_rt.ubsan_standalone` 4 段与 `cuttlefish_overlay_nfc.apk` 3 行是否在 ZUXOS 也同形（**原始件未留存**）；`android-droidloom_dynamic_0` idmap 来源；ZUXOS app maps 3457 行/无 hwasan 的**原始件未留存**（仅报告口径） |
| **未上机** | E9-P0-b（只读 uprobe 门）；E9-A1（supervisor 源字段中性化）；E9-C1（interposer 读重定向 + 副本）；E10-M-A（preload 路径中性化）；所有阴性对照与回滚演练 |
| **未部署** | 零常驻改动：未改 `/usr/bin/droidloom*`、未改 interposer、未改 cell.json、未改 image/vendor/kernel/槽位/分区/boot/固件；未新建设备文件 |
| **需批准** | 任何设备只读/写窗与 `device-lock`；换同源 pair（supervisor+droidloomd）并重启 cell；换 interposer（`/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so` 或其打包件）；E10-M-A 的目标路径名；若走 M-B/M-C ⇒ 需 image/vendor 重建与另行批准 |

---

## 7. 证据索引与最小复现（全部 host-only）

```sh
cd /home/xuqianhui/y700-elden
# 1) cell mounts 分类（94 = 61 源 + 33 目标；sda17 98；hwasan 1；seclabel 0）
M=integrity/evidence/droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-2000/mounts
wc -l < $M; grep -c droidloom $M; grep -c '^droidloom-u1001' $M; grep -c '/dev/sda17' $M; grep -ci overlay $M; grep -c hwasan $M
grep -n '^droidloom-u1001' $M | head -1     # 198
grep -n hwasan $M                            # 262
# 2) ZUXOS mounts 对照
Z=integrity/evidence/zuxos-risk-20261225/collect/mounts.txt
wc -l < $Z; grep -ci droidloom $Z; grep -c seclabel $Z; grep -c '/dev/block/dm' $Z
# 3) cell maps 差异面
P=integrity/evidence/droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-2000/maps
wc -l < $P; grep -n libclang_rt.hwasan $P; grep -n Droidloom $P; grep -ni droidloom $P
# 4) 12-30 ftrace 读侧
T=integrity/evidence/cell-ftrace-20261230/app-events.tsv
grep -n '/proc/self/mounts\|/proc/self/mountstats' $T    # 523/524/526/529/819/1750
awk -F'\t' '$6 ~ /\/maps$/' $T | wc -l   # 23（self 18 + /proc/2227 5）
# 5) AppSealing 导入面（判断 interposer hook 覆盖）
readelf -Ws --dyn-syms integrity/evidence/uprobe-recon-20261230/bin/libcovault-appsec.so | grep UND | grep -E ' (open|fopen|read|syscall)$'
```

| 路径 | 内容 |
|---|---|
| `integrity/evidence/droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-2000/{mounts,maps}` | cell app mounts 340 行 / maps 4506 行（class baseline 快照） |
| `integrity/evidence/droidloom-e0a-e0b-20261228/e0b/app/2241308-{200,500,1000,1500,2000}/{mounts,maps}` | 5 时点（maps 3187→4370 增长） |
| `integrity/evidence/droidloom-e1e2-20261228-device/device-results/e1-capture/app/2342694-*/mounts` | E1 臂 341 行（+1 `/sys/module`） |
| `integrity/evidence/zuxos-risk-20261225/collect/mounts.txt` | ZUXOS mounts 154 行（**maps 无对应件：未留存**） |
| `integrity/evidence/cell-ftrace-20261230/app-events.tsv` | 8,687 配对事件；mounts/mountstats/maps 读侧原始行 |
| `device/archive/20261219-reports-old/t57-r1-mounts-20261130.md` | 历史 R1（1.118）数字与边界 |
| `droidloom/external/src/droidloom/runtime/droidloom-supervisor/src/development.rs` | E9/E10 的实现点（`mount_proc_and_sys`、override 循环、preload 常量/bind、`LD_PRELOAD` env） |
| `droidloom/external/dl-droidloom-67/cell-spec-arm64.json` | `android_file_overrides` 53 项（13 项 droidloom target）、`android_runtime_directories` 3 项 |
| `droidloom/external/src/droidloom/android/selinux-compat/selinux_compat.c` | E9-C1 的 interposer 载体（已 `LD_PRELOAD`、已用 `syscall(__NR_readlinkat)` 的反递归写法） |
| `droidloom/local-patches/patches/droidloom-r1-mounts-20261130/0001-r1-mounts-cleanup.patch` | R1 O1/O2/O3 参考补丁 |

---

## 8. 残留风险与开放问题

1. **ZUXOS maps 原始件未留存**：所有 ZUXOS maps 的差异结论只来自报告数字（3457 行、无 hwasan、appsec 4 段），**未证实**；`ubsan_standalone`、`cuttlefish_overlay_nfc` 的 ZUXOS 侧存否完全未知。
2. **AppSealing 读 mounts 的字节级行为未知**：ftrace 只见 `openat` 成功（fd 84/84/80），看不到读了哪些行/是否解析（是否 `std::ifstream` 全量、或 `fgets` 首行）；E9-C1 若清洗不彻底（例如只换源字段）可能没有任何效果。
3. **E9-C1 的「陈旧副本」问题**：清洗副本若在 cell 启动时生成，Android vold 后续挂载/卸载 mount 点（如 `/storage/emulated`）会导致副本与真实 mounts 不一致；是否被 AppSealing 检测（例如 `statfs` 与 mounts 交叉校验）**未证实**；方案需评估（或改为每次 open 时从真实 mounts 过滤——但需要 read 流式替换，复杂度更高、风险更大）。
4. **interposer hook 覆盖不完整**：`libcovault-appsec.so` 导入 `syscall`；若 mounts 读取走 `syscall(__NR_openat,…)`，E9-C1 会假阴性。必须先做 E9-P0（反汇编/uprobe）。
5. **E10-M-A 的 linker namespace 风险**：`LD_PRELOAD` 路径从 `/system/lib64/bootstrap/…` 移到另一个路径，是否仍允许 init/services/app 预加载**未证实**；失败即 cell 不 ready，须立即回滚。
6. **E9-A1 信息量有限**：只把 94 条品牌降到 33 条（+ 98 条 sda17 仍在），若阴性也不能排除「目标路径 33 条」参与 20059；阳性也不能直接归因（因为可能同时改变了 `/sys` 超块名被 AppSealing 用于识别）。→ 建议 A1 阳性时追加**无关源名对照**（把 sysfs sb 名换成别的非 `droidloom` 值，应同样阳性）才能定因。
7. **未做的对照**：QEMU 对照（本任务范畴为 host-only 备料，不涉烧写/引导链；上机前若需 QEMU 对照按 `AGENTS.md` 补一条只读挂载对照或由批准窗裁定）。
8. **口径提醒**：`grep -c droidloom` 在 maps 上小写只命中 4 行中的 3 行（漏 `Droidloom*`），后续所有统计必须用 `-i`（pitfall 大小写敏感）。

---

> 本轮未 commit/push/stage；未改任何既有文件；未做设备操作。
