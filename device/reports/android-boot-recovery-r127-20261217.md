# 安卓 a 槽落 recovery：静态取证与下一步（r127 lane D · ANDROID-BOOT-RECOVERY，2026-12-17）

> 载体 = U2 `HA2EXB0E`（TB322FC/elden）。**本轮零设备动作**（无 ssh/adb/fastboot/qdl/reboot），只读主机静态分析：r121 拉回件 + 官方 ROM 解包件 + AOSP android15-release / GKI android15-6.6 源码。
> 结论先行（一行）：**r121 的 a 槽确认跑的是原厂 `recovery.img` 的 ramdisk（sha 逐字节相同）；recovery adbd 的 `adb shell` 在 user build 上是「结构性死路」——`selinux_setprocattr("current")` 第一步要的 `adbd self:process setcurrent` 不在机上策略里（只有 userdebug/eng 才给），所以每条 shell 都在 `shell_service.cpp:380` abort；而 a 槽落 recovery 本身**不是** BCB 污染、也不是 retry 被消费的失败重启（起机后 `slot-retry-count:a` 仍=7），最可能是 `fastboot --set-active=a` 触发的 ABL 走 recovery 路径。**

---

## 0. 一页读数：本轮钉死/新增的 8 条事实

| # | 事实 | 证据（路径 / sha / 行号 / offset） | 来源 |
|---|---|---|---|
| F1 | **r121 运行的 /default.prop 就是原厂 recovery.img ramdisk 的 `prop.default`**（逐字节） | `62208f81c84e08c3b0528e3f27d6fb3742c944077043abfe8c61599e999f010c` = `out/android-boot-r127-20261217/x/recovery_stock/prop.default`（31408 B，`default.prop -> prop.default`）= `backup/android-aslot-root-r121-20261217/post-a-recovery/pull/_default.prop` | 本轮 sha 对照 |
| F2 | **r121 拉回的 /etc/recovery.fstab = recovery ramdisk `/system/etc/recovery.fstab`**（且 `/etc -> /system/etc`） | `f33724894d7814c0dc8837a10418feebb235a0d6ec7bbe20ddbe68f0e894bec6` ×3（解包件 / `pull2/_etc_recovery.fstab` / `pull2/_system_etc_recovery.fstab`） | 本轮 sha 对照 |
| F3 | recovery.img 是 **kernel_size=0 的纯 ramdisk 镜像**（GKI：kernel 取 boot_a，recovery_a 只供 ramdisk）；boot.img 是纯 kernel（无 ramdisk） | recovery：`kernel_size=0 ramdisk_size=16034315` @0x1000 → lz4-legacy → 35069184 B cpio；boot：`kernel_size=36731392 ramdisk_size=0` | `reports/artifacts/r127/ANDROID-BOOT-RECOVERY/01-unpack.log` |
| F4 | 机上 recovery 策略 = **recovery 变体（recovery_only 已编入）但 user build**：`allow adbd shell:process dyntransition` 在；**`adbd self:process setcurrent` 不在**；`adbd su:process` 全无 | avtab 探针（宿主 libsepol 3.9）：`adbd->adbd:process` 权限位 = fork sigchld sigkill sigstop signull signal getsched setsched getsession getpgid setpgid getcap setcap getattr setrlimit（**无 setcurrent**）；`adbd->shell:process` = transition signal noatsecure siginh rlimitinh **dyntransition**；`adbd->su:process` = NO allow | `02-sepol-probe.log` |
| F5 | **shell 失败的根因链（代码级）**：adbd 因 `ro.secure=1`+`ro.debuggable=0` 降到 uid 2000 且留在 `u:r:adbd:s0` → fork 子进程走 `#ifdef __ANDROID_RECOVERY__` 分支 → `selinux_android_setcon("u:r:shell:s0")` → `setcon()` 写 `/proc/self/attr/current` → 内核 `selinux_setprocattr` 先查 `avc_has_perm(mysid,mysid,PROCESS__SETCURRENT)` → EACCES → `LOG(FATAL)` @`shell_service.cpp:380` → abort | `shell_service.cpp:371/379/380`；`libselinux.so` `selinux_android_setcon`@0x166ec → `setcon`@0x13a8c（"current" 串@0x423b）；GKI `security/selinux/hooks.c:6492`（自 6517 行 SETCURRENT 检查）；adbd `daemon/main.cpp:63-90`（should_drop_privileges）、`:120-141`（AID_SHELL）、`:169-175` | 本轮反汇编+源码 |
| F6 | **SIGABRT 是 adbd 的 fork 子进程**（父 adbd 存活）：9 次尝试 pid 依次 484/488/492/496/500/504/508/512/516，且 `shell_service.cpp:380` 在 fork 后的子进程分支（381 行起就是 `execle`） | 9 个 195 B「失败捕获件」全部 = 该两行文本；`03-r121-consistency.log` §[6] | 本轮核对 |
| F7 | **recovery 起机后 ABL 没有消费 retry**：`slot-retry-count:a` 仍 =7、`slot-unbootable:a: no`、`slot-successful:a: no`（读点 = recovery 起机后、刷 revert 件之前） | `reports/artifacts/android-r121-20261217/recover-linux.log:11,17,19`（对照 `n1-setactive-flash-gpt.log:21,23,25,27` 起机前 = a/no/7/no） | 本轮核对 |
| F8 | KSU 对 init_boot 的改动只有 2 个条目（`init.real` + `kernelsu.ko`，`init` 换壳）；ramdisk 其余同 stock | `diff` 结果 `4a5,6 > ./init.real > ./kernelsu.ko`；`03-r121-consistency.log` §[8] | 本轮解包 |

其他核对（r121 报告 ↔ 产物一致）：`/sys/fs/selinux/enforce` = `1`（`pull2/_sys_fs_selinux_enforce` 1 B）；`boot_id` = `a4232661-1a16-46cb-b83e-6fc5def32d28`（`pull/_proc_sys_kernel_random_boot_id` 37 B）；`_proc_mounts` **17 行**（报告写"只有 rootfs/tmpfs + binder/config/adb/fastboot"属实，**无 `/data` `/metadata` `/system` `/vendor`**；报告正文概述未写行数，17 行与内容一致）；
`prop.default` 关键行：`:48 ro.build.type=user`、`:80 ro.build.fingerprint=…ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、`:265 ro.secure=1`、`:267 ro.adb.secure=1`、`:269 ro.debuggable=0`、`:434 ro.build.ab_update=true`；
`+35 s` 到 adb recovery：`n1-setactive-flash-gpt.log:151`（`[11:50:23] +35s … HA2EXB0E recovery … 18d1:d001`）。
`adb pull` 被拒（`/proc/cmdline`、`/tmp/recovery.log`、`/dev/block/**` 等）与 F5 自洽：adbd 是 **uid 2000（AID_SHELL）+ u:r:adbd:s0**，不是 root；`adb pull` 走 file-sync 服务（不 spawn shell）所以活着，`adb shell/exec-out` 走 shell 服务所以每条都死。

---

## 1. 事实表（路径 / sha / 行号-offset）

### 1.1 r121 关键件（只读核对）

| 件 | 路径 | sha256 | 备注 |
|---|---|---|---|
| recovery ramdisk prop | `out/android-boot-r127-20261217/x/recovery_stock/prop.default` | `62208f81…f010c` | = r121 pull `_default.prop` |
| recovery ramdisk fstab | `out/android-boot-r127-20261217/x/recovery_stock/system/etc/recovery.fstab` | `f3372489…4bec6` | = pull2 ×2 |
| 原厂 recovery.img | `backup/official-rom-15.10.259/recovery.img` | `3807dd63ac74f1a090f554ef2958d12f0c4e093a8c5f05809d93b81ef59553eb` | r110/r121 记在机 `recovery_a` 同值 |
| 原厂 boot.img | `backup/official-rom-15.10.259/boot.img` | `b428a31d…9898f20` | = `boot_a` 现态（纯 kernel，cmdline 空） |
| 原厂 init_boot.img | `backup/official-rom-15.10.259/init_boot.img` | `e8206b81…5c25033` | 机上是 revert 后的 |
| KSU init_boot | `out/android-root-20261119/init_boot_ksu.img` | `e30ce75d…c88b` | ramdisk +`init.real`/`kernelsu.ko` |
| 原厂 vbmeta / vbmeta_system / dtbo | `backup/official-rom-15.10.259/` | `55929c15…` / `910e013b…` / `45f51790…` | — |

### 1.2 代码/策略证据（file:line / offset）

| 项 | 位置 | 内容 |
|---|---|---|
| adbd recovery shell 分支 | `packages/modules/adb/daemon/shell_service.cpp:371-380`（android15-release） | `#ifdef __ANDROID_RECOVERY__` → `getcon()=="u:r:adbd:s0"` 时 `selinux_android_setcon("u:r:shell:s0")`；`<0` → `LOG(FATAL) << "Could not set SELinux context for subprocess"`（:380） |
| 该分支在 fork 后子进程 | 同上，`:381` 起为 `execle(_PATH_BSHELL,…)` | 与 pid 每次递增、父 adbd 存活一致 |
| `selinux_android_setcon` | `x/recovery_stock/system/lib64/libselinux.so` `0x166ec`（符号 `T selinux_android_setcon@@LIBSELINUX_R`） | 直接 `bl setcon`；成功才 `__system_properties_init` |
| `setcon` | 同 `.so` `0x13a8c` | 拼 `/proc/self/attr/current`（串 `"current"` @`0x423b`）写入 |
| 内核写 `current` 的前置权限 | GKI android15-6.6 `security/selinux/hooks.c:6492`（`selinux_setprocattr`），`:6517` `PROCESS__SETCURRENT` | `avc_has_perm(mysid, mysid, SECCLASS_PROCESS, PROCESS__SETCURRENT, NULL)` **先于** `security_context_to_sid` 与 `DYNTRANSITION` 检查 |
| 降权判据 | adbd `daemon/main.cpp:63-90` | `drop = ro_secure`；`ro_debuggable && service.adb.root` 才不降；本例 `ro.secure=1`/`ro.debuggable=0` |
| 降权结果 | 同 `:120-141` | `minijail_change_uid/gid(AID_SHELL)` → adbd 主进程 uid 2000，域仍是 init 给的 `u:r:adbd:s0` |
| `--root_seclabel` 分支走不到 | 同 `:168-175` | 仅在 `!drop`（root）时 `selinux_android_setcon(root_seclabel)`；也因 F4 `adbd→su` 无 allow 而必死 |
| recovery init 服务定义 | `x/recovery_stock/system/etc/init/hw/init.rc:96-100` | `service adbd /system/bin/adbd --root_seclabel=u:r:su:s0 --device_banner=recovery`，`seclabel u:r:adbd:s0`，`user root` |
| AOSP 策略源 | `system/sepolicy/private/adbd.te:10-11`（userdebug_or_eng: `allow adbd self:process setcurrent` + `adbd su:process dyntransition`）；`:18-20`（recovery_only: `domain_trans(adbd, rootfs, shell)` + `adbd shell:process dyntransition`） | 解释了 F4 的「recovery_only 在 / userdebug 段不在」 |
| recovery 策略构建标志 | `system/sepolicy/Android.bp:679-711` | `recovery_sepolicy.conf`：`target_recovery: true` + `recovery: true` |
| 编译好的机上策略 | `x/recovery_stock/sepolicy`（1 357 692 B） | policyvers=30, mls=1, types=3575, classes=106, te_avtab nel=76908 |

### 1.3 r121 时间线要点（日志行号）

| 时刻 | 读数 | 行号 |
|---|---|---|
| 11:49 前 | `current-slot: b`；`slot-unbootable:a: no`；`slot-retry-count:a: 4`；`slot-successful:a: no` | `n1-setactive-flash-gpt.log:9-15` |
| 11:49 `--set-active=a` 后 | `current-slot: a`；`slot-unbootable:a: no`；`slot-retry-count:a: 7`；`slot-successful:a: no` | `:21-27` |
| 11:49 写 GPT 后 | `boot_a=20117f86… ≠ abl_a=bd6928a1…`；`boot_a 0x3f→0x7f`、`boot_b 0x7a→0x78` | `:48-95` |
| 11:50:23 | `+35s` → `adb devices` = `HA2EXB0E recovery`；`lsusb` `18d1:d001` | `:151` |
| 11:54:52 回退时（仍未刷 revert） | `current-slot: a`；`slot-retry-count:a: 7`；`slot-unbootable:a: no` | `recover-linux.log:11,17,19` |

---

## 2. 静态分析 A：a 槽为什么落在 recovery

**已钉死的部分**：落在 **recovery 环境**，跑的是原厂 `recovery.img` 的 ramdisk（F1/F2/F3）。`/proc/mounts` 17 行 = recovery 的 rootfs/tmpfs 布局（`/mnt/installer`、`/mnt/androidwritable`、`/linkerconfig`、`/apex`、`/tmp`、binder/config/adb/fastboot functionfs），与 `init.rc` 的 `on early-init/on init/on fs` 逐项吻合（`init.rc:8-52` 的 `copy /system/etc/ld.config.txt /linkerconfig/ld.config.txt`、`mount tmpfs /tmp`、`mount binder binder /dev/binderfs`…）——**不是** Android normal boot 的第二阶段。

**尚未钉死的部分**：ABL 为什么选 `recovery_a` 而不是 `boot_a`+`init_boot_a`。三条候选与各自判据：

| 候选 | 支持 | 反对/缺口 |
|---|---|---|
| **G1：`fastboot --set-active=a` 之后 ABL 直接走 recovery_a**（切换流程/ABL 自己置的恢复态），a 槽 normal boot 根本没发生 | ① F7：起机后 `slot-retry-count:a` 仍=7、`unbootable:no` ⇒ 没记过失败尝试（对照 r110 E1：ABL 试过 a 槽失败后把 `boot_a` 写成 `0x82`、retry 归 0）；② `PITFALLS #702`（11-21 实测：清 BCB 后 `--set-active=a`+reboot 仍落 recovery）；③ r121 pre `misc` 头 4 KiB = 全 0（`ad7facb2…`）⇒ 不是用户态 BCB 污染 | BCB 是否被 `--set-active` 自己写成 `boot-recovery` 未取证（r121 的 `adb reboot bootloader` 已把 misc 头覆盖成 `bootonce-bootloader`，#702） |
| **G2：a 槽 normal boot 起了、init 第一阶段失败 → panic/重启 → ABL 落 recovery** | 11-21 三发里"崩漰警告→黑屏→BL 警告→掉电"的目视现象与 a 槽起不来自洽（H6b 主推：空 `/data`） | F7 的 retry=7 未消费与之冲突（若 ABL 记了一次失败就会减）；且 35 s 内要装下两次 ABL+内核启动 |
| **G3：ABL 在 `slot-successful=no` 下认为新切换的 a 槽需先过 recovery（类似 boot_control 确认路径）** | 与 G1 同源（r121 `slot-successful:a: no` 起机前后都不变） | 无独立证据；无法与 G1 区分（同一实验即可分） |

**r110 对比 → 哪段被排除**：

- r110（`reports/android-a-slot-r110-20261215.md`）：`qbootctl -s a`（**不搬 type GUID**，当时 `boot_a.type == abl_a.type == 77036cd4…`）→ a 槽尝试期 **60 s USB 零枚举** → 回落 `_b`，`boot_a` 被 ABL 写 `0x82`(retry0/unbootable)。⇒ 失败段在 **ABL 选槽/`ValidateSlotGuids` 之前或之中**（r111 D4/N1 判据）。
- r121：`--set-active=a` 搬家 GUID 后 **`boot_a.type ≠ abl_a.type`** → **+35 s 直接到 adb recovery**（且 recovery 是原厂 recovery_a ramdisk）。⇒ **r110 的「ABL 拒启 a 槽 / USB 零枚举」段被排除**（N1 是真实门槛之一，与 r121 报告一致，本轮从 F7/F1 双向确认）。
- 因此当前「卡点」从「ABL 不肯选 a」前移到「**选 a 后落 recovery（或根本没跑 a normal boot）** + recovery 无 shell」。
- 同时仍未排除（与 r110 报告同口径）：H2 `super` 内容（v1 slim 在机）、H6b `/data` 空 f2fs（H6a fs 类型已排除、H4 metadata、H5 vbmeta flags、H3 BCB 均已有单变量对照除外）。**注意 H3（BCB）与 G1 不冲突**：G1 的 BCB 写者若是 `--set-active` 本身，则"BCB 干净时曾失败"仍能自洽（11-21 清 BCB 是清在 `--set-active` 之前）。

---

## 3. 静态分析 B：recovery adbd `shell` 失败根因（可复核的整条链）

1. recovery 的 `prop.default`：`ro.secure=1`（:265）、`ro.debuggable=0`（:269）、`ro.build.type=user`（:48）。
2. `init.rc:96-100` 以 `user root` + `seclabel u:r:adbd:s0` 起 adbd，并带 `--root_seclabel=u:r:su:s0`。
3. `daemon/main.cpp:63-90`：`drop = ro_secure`（true）；`ro_debuggable && service.adb.root` 不成立 → **降权**（`:120-141` 到 AID_SHELL=2000）。所以 `:168-175` 的 root-seclabel 分支**不执行**；adbd 的 SELinux 域保持 `u:r:adbd:s0`。
4. 每条 `adb shell/exec-out`：adbd fork 子进程，在子进程里 `shell_service.cpp:371` 的 `__ANDROID_RECOVERY__` 块 `getcon()` 得 `u:r:adbd:s0` → `:379` 调 `selinux_android_setcon("u:r:shell:s0")`。
5. `selinux_android_setcon`（libselinux.so `0x166ec`）= `bl setcon`；`setcon`（`0x13a8c`）写 `/proc/self/attr/current`（串 `"current"` @`0x423b`）。
6. 内核 `selinux_setprocattr`（GKI 6.6 `hooks.c:6492`）对 `"current"` **先**要 `avc_has_perm(mysid, mysid, SECCLASS_PROCESS, PROCESS__SETCURRENT)`（`:6517`）；之后再校验 context 合法性、`DYNTRANSITION`、ptrace、单线程。
7. 机上 recovery 策略（F4 探针）：`adbd self:process` **无 `setcurrent`**（AOSP 只在 `userdebug_or_eng` 给，`adbd.te:10`；user build 不编）；`adbd shell:process dyntransition` 有（`recovery_only`，`adbd.te:19-20`）但**轮不到**；`adbd su:process` 无 allow。
8. ⇒ 第 6 步即返回 EACCES → `setcon` 返回 -1 → `:380` `LOG(FATAL)` → 子进程 abort（SIGABRT），父 adbd 继续服务。9 次尝试 pid 484…516 逐个出现，与「每次都新 fork 一个子进程、子进程死」完全一致（F6）。

**被这条链排除的候选**（任务里点名的那几项）：

| 候选 | 判读 |
|---|---|
| 「recovery 只读挂载 / 缺 file_contexts」 | ✗ 与失败点无关：失败发生在内核 `setprocattr` 的**权限检查**，不是栈/文件可达性；而 `getcon()` 成功（否则会打另一条日志 `Failed to get SELinux context`，`shell_service.cpp:385`） |
| 「缺 /system 导致 context 文件不可读」 | ✗ 同上；而且 recovery ramdisk **有** `/system/etc`（405 项 + `plat_file_contexts` 46 130 B、`plat_service_contexts`、`vendor_file_contexts` 等都在 ramdisk 根，见 §4 解包清单） |
| 「策略不是恢复版（缺 shell 域）」 | ✗ `shell` 类型在（value 1514），`adbd→shell dyntransition/transition` 在（recovery_only 已编入） |
| 「adbd 是 root 所以走 `--root_seclabel=u:r:su:s0`」 | ✗ `ro.secure=1` 必降权；且 `adbd→su` 无 allow（即使 root 也会在 `main.cpp:170` 死） |
| **正解** | ✅ policy 缺 `adbd self:process setcurrent`（user build 的 `userdebug_or_eng` 段缺失）+ `ro.debuggable=0` 迫使 adbd 一直走 `u:r:shell:s0` 那条恢复分支 |

**结论口径**：在这块板子的**原厂 user-build recovery** 上，`adb shell/exec-out` **无解**（不是配置错、不是权限没给够、不是临时故障）；能用的通道只有：`adb pull`（file-sync，不 spawn shell；受 uid 2000 + adbd 域读权限限制，root-only 件被拒）、`adb reboot bootloader`（r121 实测成功）、EDL 只读（qdl）。要 recovery 内 shell 只能改 `recovery_a` ramdisk（写面）或让策略带 userdebug 段（写面，且会与 vbmeta/AVB 互动）。

---

## 4. 解包产物清单（便于复核）

`out/android-boot-r127-20261217/`：

- `unpack_images.py`（v4 头解析 + lz4-legacy 帧解码）、`unpack/*.ramdisk.cpio`、`unpack/headers.txt`
- `x/recovery_stock/`（490 项；含 `prop.default`、`sepolicy`、`plat_file_contexts`、`system/etc/recovery.fstab`、`system/bin/{adbd,init,recovery,minadbd}`、`system/etc/init/hw/init.rc`、`init.recovery.qcom.rc`、`system/lib64/libselinux.so`）
- `x/init_boot_stock/`（18 项：`init` 3 194 920 B、`system/{bin,etc}`）、`x/init_boot_ksu/`（20 项：多 `init.real`、`kernelsu.ko`）
- `x/vendor_boot_stock/`（1 项 `first_stage_ramdisk/fstab.qcom`）
- `sepol_probe.c` / `sepol_probe`（avtab 探针，宿主 libsepol 3.9 静态库）

`reports/artifacts/r127/ANDROID-BOOT-RECOVERY/`：`01-unpack.log`、`02-sepol-probe.log`、`03-r121-consistency.log`、`receipt.md`。

---

## 5. 下一步矩阵（假说 × 判据 × 区分实验 × 风险 × 回滚 × 人按键）

> 排序 = 判别力 ÷ 代价。**本轮不执行任何设备动作**；下表全部留给下一设备窗由父会话批准后跑。

| # | 假说 | 若成立预期读数 | 区分实验（命令级见 §6） | 风险 | 回滚 | 需人按键？ |
|---|---|---|---|---|---|---|
| **E-A（首选，低写面）** | **「`--set-active=a` 让 ABL 直接走 recovery_a（且 BCB 是否被它改写）」** | 起 a 后**不** `adb reboot bootloader`，改 `adb reboot edl`（或已无人交互风格：先在 fastboot 里做 `--set-active=a` → `fastboot flash misc` 4 KiB 零 → `fastboot reboot`），EDL 只读：`misc` 头 4 KiB 若含 `boot-recovery`（或 `logfs` seg0 含 `Recovery:1`/`Booting Into Recovery Mode`）⇒ G1+G3 成立；若落 normal boot（`adb device` 非 recovery / 或回落 `_b` 且 `boot_a` 被写成 `0x82`）⇒ **不是 `--set-active` 的锅**，转 E-B | 写面：GPT 属性（`--set-active=a`）+ 可选 `fastboot flash misc` 4 KiB 零（= 清 BCB，`#702` 认可的唯一 fastboot 侧清法）+ `adb reboot edl`；**device-state 回滚件现成**：`out/android-aslot-root-r121-20261217/restore/lun4-pre_{main,backup}.bin` + `05-recover-linux.sh` 同款流程 | 低-中（EDL 只读 `misc`/`logfs` 零写；两次 fastboot 写均已有读回 sha 验证的先例） | `fastboot --set-active=b` → `oem edl` → `linux-gpt-apply --lun 4 --gpt restore/lun4-pre_main.bin --backup restore/lun4-pre_backup.bin --apply --reset` → 25 s 回 Linux `_b` → `dd` 清 misc 头 4 KiB（r121 §4 全流程，脚本 `05-recover-linux.sh` 现成） | 否（纯软：`to-fastboot.sh` / `adb reboot edl`）。**若 `adb reboot edl` 在 recovery 被拒**则需人按进 BL（边界见 §6）|
| **E-B（次选，控制变量：切槽路径）** | **「a 槽本身能/不能 normal boot」**（把 G1 与 H6b/H2 分开） | `--set-active=a` 后**从 Linux `_b`** 走 `qbootctl -s a` 再 `systemctl reboot`（此时 GUID 已 a-合法、active=a、BCB 已清）→ 若 `adb device` 正常起（`sys.boot_completed=1`）⇒ a 槽能起，之前的 recovery 纯是切槽路径；若回落 `_b` 且 `boot_a→0x82` ⇒ ABL 试过 a、a 槽 normal boot 失败 ⇒ 失败点回到 init/`/data`/`super` | 写面：GPT active 位（`qbootctl -s`，r110 已多次用）+ BCB 清 4 KiB；**与 r110 E1 的差别 = 仅 GUID 合法性**（r121 已修） | 中（与 r110 E1 同量级；已有两轮无事故先例） | 同 E-A 回滚；属性复位件 `slot-attr.py` | 否 |
| **E-C（观测通道，造日志）** | 「a 槽 normal boot 失败点需要串口/kmsg 才能定位」 | 在 E-B 形态上换成 `boot-ttygs0-boot.img`（r110 E3 现成件，sha `0dad04f1…`）+ `console=ttyGS0`；主机 `/var/log/elden-serial/ttyACM0.log` 出现 first-stage init/mount 日志 ⇒ 直接读出失败分区（`/data`? `/metadata`? super logical?） | 写面 = `boot_a` 单分区（r110 E3 同款，100 MB 写 + 读回 sha 核验）；**注意 r110 E3 在 GUID 非法态下测的「串口零输出」不能代表正常选槽后的情形**（那是 ABL 没跑内核） | 中（写 boot_a；回退件 = 原厂 `boot.img` `b428a31d…` 现成） | `fastboot flash boot_a backup/official-rom-15.10.259/boot.img`（读回 sha `b428a31d…`）+ 属性复位 | 否 |
| **E-D（H6b，需批准+人按键）** | **`/data` 空 f2fs 未初始化是 a 槽进不了 Android 的直接原因** | stock recovery 菜单 *Wipe data/factory reset*（recovery.fstab 的 `formattable` 仅 `metadata`/`userdata`(+/`lenovocust`/`qmcs`/`spunvm`)）→ 重启 a 后 `sys.boot_completed=1`、`ro.boot.veritymode=disabled` | 需**人按键**在 recovery UI 上操作（H57/E2 边界，r110 §5 已写人项步骤）；或 BCB `--wipe_data`（r110 列为待批准）。**注意**：r121 已证明确实能起 recovery，且 recovery 菜单可触屏/按键，这条路比 r110 时更顺 | 高（写 `userdata` + `metadata`；r121 已记录 `metadata` 被 a 槽 Android 侧改过一次 sha） | **无逐字节回退**（`metadata` 仅存头 8 KiB `df4843e3…`/`a4a7b81a…`；`userdata` 仅头 8 KiB `37a7bba8…`）→ 必须先补全分区级备份（EDL 读 450 GB 不现实 ⇒ 至少先取 `metadata` 整分区 16 384 blk 级备份与 `userdata` 头若干 MiB） | **是（人按键）** |
| **E-E（纯只读，0 写面，可随窗顺手）** | 「recovery 里的可读面还有没有漏拿的」 | `adb pull`（不经 shell_service）可试：`/etc/recovery.fstab` 已拿；另可拉 `/system/etc/init/hw/init.rc`、`/vendor/etc/...`?（rootfs 只有 ramdisk 文件 = 我们已解包，无新信息）；`/proc/last_kmsg`、`/proc/pstore/*`、`/sys/fs/pstore/*`（若存在可给 panic 证据）、`/proc/bootconfig`、`/proc/device-tree/.../serial-number`、`/proc/version`（r121 被拒：uid 2000 → 仍会拒） | 只读、无写、无重启 | 无 | 无可回滚 | 否（可并进任一窗的第一步） |

**判别力排序说明**：E-A 一次读（misc 头 4 KiB + logfs seg0）就能把 G1/G3 与 G2 切开，且它同时回答「BCB 是不是被 `--set-active` 写的」这个 #702 悬案 ⇒ 排第一。E-B 把「切槽路径」与「a 槽内容」切开 ⇒ 排第二（若 E-A 证明是 ABL 直走 recovery，E-B 就是唯一能把 a 槽真正推去 normal boot 的路）。E-C 是 E-B 失败时的观测通道。E-D 是 H6b 的直接检验但写面最大、需人按键，应放最后。

---

## 6. 下一设备窗 runbook（命令级；只读 vs 需批准；H57/E2 边界）

> 全部 `timeout -k 5`、`scripts/device-lock.sh -w 1800` 持锁、设备 = `HA2EXB0E`；**开工三件事**：`device-ctl who`（应在 Linux `_b`）、`git status` 无脏写、EDL 件在读。任何一步的产物落 `reports/artifacts/r127/…` 同名目录或下一轮目录。

### 6.0 领门槛（只读，先做）

```sh
# R0-a 开工只读基线（纯只读，无写）
ssh root@192.168.7.1 'cat /proc/cmdline; qbootctl -a; qbootctl; uname -r; cat /proc/sys/kernel/random/boot_id'
ssh root@192.168.7.1 'sha256sum /dev/disk/by-partlabel/boot_a /dev/disk/by-partlabel/vbmeta_a /dev/disk/by-partlabel/init_boot_a /dev/disk/by-partlabel/recovery_a' | head
ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum'   # 应 = ad7facb2…（全 0）
# R0-b 判据：misc 头 4 KiB 全 0 且 Linux _b 在线；否则先按 05-recover-linux.sh 回安全态
```

### 6.1 E-A（只读取证 + 1 次 GPT 属性写；**需父会话批准写面**）

```sh
# A1 软进 fastboot（r121 路径，只读优先）：scripts/to-fastboot.sh   （或 ssh … systemctl reboot --reboot-argument=bootloader）
# A2 批准后：fastboot --set-active=a  → fastboot getvar current-slot,slot-retry-count:a,slot-successful:a,slot-unbootable:a
# A3 关键分叉（两个亚变体，按批准时裁一个）：
#    A3-1（判 BCB 是否被 --set-active 写）：fastboot flash misc <4KiB 零文件>   → fastboot reboot
#    A3-2（零额外写，最干净）：直接 fastboot oem edl → qdl 只读 misc 头 4 KiB + logfs seg0
#          （即：--set-active=a 之后立刻在 EDL 里读 misc/logfs，看 ABL 尚未 boot 时的 BCB）
```
- **只读点**：`qdl read`（misc 4 KiB、logfs 64 KiB）；**写点**：`--set-active=a`（GPT attr / type GUID）；A3-1 多一次 `flash misc`（4 KiB 零）。
- **判据**：misc 头 4 KiB == `boot-recovery`（或 `bootonce-*`）⇒ `--set-active` 会写 BCB（G1 的具体机制）；仍全 0 ⇒ ABL 决策不靠 BCB（G3/ABL 内部逻辑）。boot 后再按 A4。

```sh
# A4 起机后观测（≤120 s，每 5 s）：
#   adb devices -l  → recovery（35 s 量级） / 非 recovery / 回落 Linux _b
#   [若 recovery] 先抓可读面：adb -s HA2EXB0E pull /proc/mounts /etc/recovery.fstab /default.prop（不 spawn shell）
#   [若 recovery] 立刻 adb -s HA2EXB0E reboot edl   ← 不要用 reboot bootloader（#702：会把 misc 写成 bootonce-bootloader）
#   [EDL] qdl 只读：misc 头 4 KiB、logfs seg0 64 KiB → 存档 + sha
#   [判读] logfs seg0 出现 `Recovery:1`/`Booting Into Recovery Mode/Recovery Mode via Boot` ⇒ ABL 直接选 recovery（G1）
#          出现 `Booting from slot (_a)` + `Mission Mode`/`Recovery:0` ⇒ ABL 走的是 normal（否定 G1）
```

### 6.2 E-B（E-A 若否定 G1，或要做「切槽路径 vs a 槽内容」对照；需批准）

```sh
# 前置：Linux _b 在线，GUID a-合法（若在 b 非法态，先 --set-active=a 搬一次 GUID，再 --set-active=b? 见 §7）
ssh root@192.168.7.1 'qbootctl -s a && qbootctl -a'                   # 写面：GPT active 位
ssh root@192.168.7.1 'dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync; sync; reboot'
# 观测：boot_id 变化判据（不要用 ssh 可达）；adb devices；回落则立刻读 qbootctl / slot-attr / misc head4k / logfs seg0
```

### 6.3 E-C（E-B 显示 ABL 试 a 后失败/回落；需批准写 boot_a 单分区）

```sh
fastboot flash boot_a out/android-v3-bringup-20261120/boot-ttygs0-boot.img   # sha 0dad04f1…；读回 sha 核验
# 主机侧：tail -F /var/log/elden-serial/ttyACM0.log（offset 先记）；重启 a 后看 first-stage init 日志
# 结束：fastboot flash boot_a backup/official-rom-15.10.259/boot.img  → 读回 sha b428a31d…；属性复位
```

### 6.4 E-D（H57/E2 边界：**需人按键 + 父会话明确批准写 `userdata`/`metadata`**；本轮不批准）

- 前置（必须，否则不可逆）：EDL 只读 `metadata` 整分区（`linu4?` 分区大小 8 MiB 档：`block_count 16384` → 8 MiB）备份；`userdata` 至少头 8 MiB + 记录 pre sha。**`userdata` 全分区 450 GB 无法主机侧备份** ⇒ 批准文本须写明"接受 userdata 被 recovery 格式化"。
- 步骤：a 槽起 → recovery（`adb devices` = recovery）→ **人按键**在 recovery 菜单选 *Wipe data/factory reset*（H57/E2 的原始人项）→ 重启 → `adb devices` 看是否变 `device`、`getprop sys.boot_completed`、`ro.boot.veritymode`。
- 边界：`recovery.fstab`（F3）的 `formattable` 只有 `metadata`、`userdata`（+`lenovocust`/`qmcs`/`spunvm`）；**`super`/`boot_a`/`vbmeta_*` 不在可格式化面**，但本 lane 也绝不碰。
- 回退：`metadata`/`userdata` 不可逐字节回退 ⇒ 只能靠备份件回写；本 lane 不执行。

### 6.5 每条命令的「需批准」标记汇总

| 动作 | 读/写 | 批准 |
|---|---|---|
| `device-ctl who` / ssh 只读 cat / sha256sum / dd 读 | 只读 | 不需（照常）|
| `qdl read`（misc 4 KiB / logfs 64 KiB / 分区只读） | 只读 | 不需（EDL 只读已有先例）|
| `adb pull`（file-sync，不经 shell） | 只读 | 不需 |
| `fastboot --set-active=a` / `qbootctl -s` / `slot-attr.py` | 写 GPT attr/GUID | **需批准**（回滚件现成：`restore/lun4-pre_*`）|
| `fastboot flash misc` 4 KiB 零 | 写 misc 头 4 KiB | **需批准**（`#702` 认可的 BCB 清法）|
| `fastboot flash boot_a`（E-C）| 写 boot_a | **需批准**（回退件 = 原厂 boot.img）|
| recovery 菜单 *Wipe data/factory reset* / BCB `--wipe_data`（E-D）| 写 userdata+metadata | **需批准 + 人按键（H57/E2）** |
| 任何物理键（进 BL / recovery 菜单） | 物理 | **人按键边界：H57/E2**（本 lane 不代按、不假定可按）|

---

## 7. 回退 / 降级

- **标准回退（r121 §4 已验证流程，逐字节回开工态）**：`adb reboot bootloader` → `fastboot flash vbmeta_a out/android-root-20261119/revert/vbmeta_a_259stock.img`（`55929c15…`）+ `fastboot flash init_boot_a …/init_boot_a_259stock.img`（`e8206b81…`）→ `fastboot --set-active=b` → `fastboot oem edl` → `scripts/linux-gpt-apply.sh --lun 4 --gpt out/android-aslot-root-r121-20261217/restore/lun4-pre_main.bin --backup …/restore/lun4-pre_backup.bin --apply --reset` → 25 s 回 Linux `_b` → 在 Linux 上 `dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync`（清 `bootonce-bootloader`）。脚本：`out/android-aslot-root-r121-20261217/05-recover-linux.sh`。
- **降级路径（若 E-A/E-B 反复失败）**：
  1. 停手回 Linux `_b`（上条），保留「a 槽落 recovery」为已证事实；
  2. 转 **E-D（H6b）** 等待人按键批准；或
  3. 转"改 `recovery_a` ramdisk 造 shell/日志通道"（写 `recovery_a` + 需处理 AVB：`vbmeta_a` 有 `recovery` chain descriptor，`8fcb864f` 签；r121 报告 MANIFEST 已述链 key 不可改，故改 recovery 必须先解决 AVB 描述符/签名 —— **属新写面，需单独批准与设计**，本轮只登记不动）。
- **不可逆面提醒**：E-D 的 `userdata`/`metadata` 无全分区备份 ⇒ 不可逆；其余写均有逐字节回退件。

---

## 8. 诚实边界（未取证项，逐条）

1. **ABL 选 `recovery_a` 的机制未定**（G1 vs G2 vs G3）：r121 的 `misc` 头 4 KiB 在 `adb reboot bootloader` 时被覆写成 `bootonce-bootloader`（#702），起机当时的 BCB 与 logfs seg0 都没拿到（`logfs-seg0-64k.bin` 195 B = shell 报错文本，不是转储；`reports/android-aslot-root-r121-20261217.md` §3 自注已承认）。F7（retry 仍 7）只是**强反证 G2**，不是 G1 的直接证据。
2. **`/proc/cmdline`、`/proc/version`、`/tmp/recovery.log`、`/dev/block/**` 未取证**：adbd uid 2000（F5）⇒ 被拒；因此 `ro.boot.slot_suffix`/`veritymode`/`force_normal_boot` 的 recovery 侧读数缺失（不能从 recovery 侧确认它自认 `_a`）。
3. **a 槽 if normal boot 的失败点未取证**：H2（`super` v1 slim）/H6b（空 `/data`）都未被本轮任何读数区分；无 a 槽的 `init` 日志/串口样本（E-C 才有）。
4. **`--set-active=a` 是否写 `misc`** 未静态可判（ABL 闭源），只能由 E-A 的 A3-1/A3-2 读回定。
5. 本报告的策略结论基于「recovery ramdisk 的 `sepolicy` = 机上加载的策略」这一推断：`getcon()` 返回 `u:r:adbd:s0` 说明策略已加载且含 `adbd` 类型；但**机上加载的是否就是 ramdisk 根 `/sepolicy`（而不是 init 从别处读）未逐字节验证**（recovery 无 /system 可挂，init 的 selinux_setup 只能走 ramdisk 根，这是推断）。
6. 源码引用基于 `android15-release` / `android15-6.6` 上游分支，与 OEM（Lenovo ZUXOS 1.5.10.259 / 2026-06 构建）可能有轻微差异；但失败点（`shell_service.cpp:380` 文本、`setcon` 行为、AVC 语义）与实测字符串/策略位完全对得上。
7. r110 报告 §0.1 的「`boot_a` guid ≠ `abl_a` guid ✅」仍错（r111 已订正为相等）；本轮未改 r110 报告（白名单外）——台账纠正仍待父会话。
8. 网络取证（AOSP 源码）走代理 `http://127.0.0.1:7890`；抓回的源文件未落盘到本 lane 白名单（只在 `/tmp`），报告里给的是 `file:line`，可复核（`curl` 命令见 receipt 复现段）。

---

## 9. 产物清单

| 产物 | 绝对路径 |
|---|---|
| 本报告 | `/home/xuqianhui/y700-elden/reports/android-boot-recovery-r127-20261217.md` |
| 回执 | `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/receipt.md` |
| 日志 | `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/{01-unpack.log,02-sepol-probe.log,03-r121-consistency.log}` |
| 解包脚本 | `/home/xuqianhui/y700-elden/out/android-boot-r127-20261217/unpack_images.py` |
| 解包产物 | `/home/xuqianhui/y700-elden/out/android-boot-r127-20261217/{unpack/,x/}` |
| 策略探针 | `/home/xuqianhui/y700-elden/out/android-boot-r127-20261217/{sepol_probe.c,sepol_probe}` |
