# Limbus droidloom cell 1.122.0：AppSealing 1.122.0 判定线程 ftrace 读集（含返回值）— 2026-12-30

- 来源/续作：用户「反作弊 Limbus 游戏存活线请你继续研究」；承接 `integrity/reports/limbus-droidloom-20059-rootcause-static-20261228.md` §4 P0/P1（cell 1.122.0 无 ftrace 的同设备读集缺口）、`limbus-droidloom-e1-e2-device-20261228.md`（E1/E2 阴性）、`limbus-droidloom-e0a-e0b-20261228.md`。
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who` 在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；boot_id `33fd6cfa-52d0-4286-8e77-0ca9653f6978` 全窗不变。
- cell：`cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；droidloom release 74；Limbus `com.ProjectMoon.LimbusCompany` 1.122.0（versionCode 514，3 splits 在位）。
- 边界：**零系统配置改动**（未改 supervisor/内核/cell.json/属性/GPT/分区/boot/固件；未切槽/未重启主机）；仅 host tracefs 临时 syscall 事件（用后清理）+ 1 次基线 launch（app 自建 `.sealing_reports` 只读哈希/取样，未写删）；不 ptrace/Frida/LD_PRELOAD；全程 `device-lock.sh` 整窗单次持锁，远端全经 `device-ctl ssh/put/get`；零外发、未 commit/push。
- 证据根：`integrity/evidence/cell-ftrace-20261230/`（`scripts/`、`device-results/`、`app-events.tsv`、`summary.{txt,json}`、`logs/`、`restore/`）。

## 0. 结论（数字先行）

1. **设备窗口成功（零写基线 launch + 宿主 syscall trace）**：tracefs 临时启用 `syscalls` 的 7 对 enter/exit（openat/openat2/faccessat/faccessat2/newfstatat/statx/readlinkat），`buffer_size_kb` 7→16384→还原 7，事件 enable 全 0、`kprobe_events` 0 B、`tracing_on` 回 1；原始 trace **242,353 行 / 1.3 MB(gz)**；app 线程配对事件 **8,687 条**（`malformed=0`），unique path 1,181。
2. **基线仍红**：logcat `Kill Process [20059]` **1 条**（10:50:49.718，t0 后 **+0.302 s**，与 trace 首个 app 事件 2309.248687→Thread-3 末 2309.550906 的 302 ms 完全对齐）；`.sealing_reports` 新出 `2026-12-30AM105049.ro`（89 B，`ErrCode=20061`）与 `2026-12-30AM105049.so.hkr`（164 B，`ErrCode=20059`）；主进程 49.416 起、52.759 死（signal 14 Alarm clock，存活 ~3.34 s <60 s）。**本轮主 `.hkr`（779 B，含 `Root_Detection`）未落盘**（与 12-28 轮不同；原因**未证实**，仅记录）；本轮判据以 `Kill Process [20059]` + `.so.hkr ErrCode=20059` + 存活 <60 s 判红。
3. **判定线程读集完整闭合**：AppSealing 判定线程 **`Thread-3`（host tid 70063）共 276 条事件 / 223 unique paths**（faccessat 150、newfstatat 29、openat 97），时间窗 **2309.398200–2309.550906（152.7 ms）**；另 `n.LimbusCompany` 线程 70053 在 2309.412690–… 对 `/proc/2227/status`、`/proc/2228/status`… 批量 openat **21 次（全 +83 成功）**，`Thread-5`（tid 70069）在判定后反复扫 `/proc/self/task/<tid>/status` 与 `/proc/self/fd/*` 至 2312.4（看门狗期）。
4. **与 ZUXOS 12-25b 首代 Thread-3 路径集对照**：ZUXOS early-batch Thread-3（pid 28542）**139 unique paths 全部在 cell 出现（139/139，0 缺失）**；cell 多 84 条（56 条 `/dev/__properties__` backing + 6 `/proc/*` + 6 `/system/*` + 3 `/data/user/0` + 3 `/sdcard/*` + 9 other）。⇒ 1.122.0 的首代检查清单本身在 cell 完整执行，没有「某检查被跳过」的迹象。
5. **root/emulator 路径结果（Thread-3，含返回值）**：150 条 faccessat / 29 条 newfstatat + openat 里，**唯一非 ENOENT 的 root/hook 路径是 8 条 EACCES**：
   - `/data/adb/.boot_count`、`/data/adb/magisk`、`/data/adb/magisk_simple`、`/data/adb/magisk.db`、`/data/adb/magisk.img`（5 条，`/data/adb` 存在但 uid 10105 无权穿越）；
   - `/cache/magisk.log`、`/cache/.disable_magisk`、`/cache/su`（3 条；ZUXOS Enforcing 同期也有 `/cache` avc denied，支持「EACCES 非 cell 特有」）。
   其余 su/magisk/Superuser/libsupol/emulator 路径 **全部 -2 ENOENT**；PATH 各目录 `su`（`/system/bin/su` 等）也是 **ENOENT**（E0a 已只读确认 cell 无任何 PATH `su`）。本轮**未发现任何 root 路径实体**。
6. **成功打开/stat 的差异面（都是 AppSealing 1.122.0 真读到的）**：
   - `/proc/self/mounts`：**openat 成功 ×3**（fd 84/84/80；2309.398916、2309.399288、**2309.550906=判定末尾**）；
   - `/proc/self/mountstats`：**openat -13 EACCES ×2**；`/proc/self/environ`：**openat -13 EACCES ×1**；
   - `/proc/self/maps`：**openat 成功 ×2**（+0x52/+0x50，2309.541346、2309.548620）；`/proc/2227/maps` 成功 ×1（2309.514397）；
   - `/proc/modules`：**openat 成功 ×9**（2309.497595–2309.497797）；`//sys/module`：**openat -2 ENOENT**（E1 已单变量证实单靠暴露 `/sys/module` 阴性）；
   - `/selinux_version`：**openat -2 ENOENT ×2**（2309.399285/.399287）；`/sys/fs/selinux/load`：**newfstatat -2 ENOENT**（**2309.550537，紧贴判定末尾**）；`/selinux_version` + `selinux` 面无任何成功读；
   - 59 次 `/dev/__properties__/u:object_r:*_prop:s0` openat 成功（属性区 file backing；含 `build_bootimage_prop`/`fingerprint_prop`/…，bionic 属性读取路径）。
7. **新线索（**未证实**）：1.122.0 判定线程明确探测 SELinux 文件面（`/selinux_version`、`/sys/fs/selinux/load`），且预加载 `libdroidloom_selinux_compat.so` 对 `is_selinux_enabled`/`security_getenforce` 恒返回 0。历史 T57 R0（1.118 时代）的「SELinux 文件读面 0 命中」**不能直接外推到 1.122.0**（静态已证 `.text` 差 99,446 B）。C1(SELinux) 候选应**复活为 P1**（不必先重建内核：可先做 interposer/伪文件外观单变量；**未上机/需批准**）。
8. **其余候选排序（全部未证实/未上机）**：trace 证明 AppSealing 1.122 在判定前真读且成功的是：`/proc/self/mounts`、`/proc/self/maps`、`/proc/modules`、属性区。已阴性：E1（`/sys/module` 暴露）、E2（清 19 项宿主泄漏环境变量；但保留 `DROIDLOOM_CELL`/`LD_PRELOAD` 且 maps 未变）、C3 配置层（`android_file_overrides` 被覆盖）、C1/C2/C4 历史若干阴性（旧版本/部分变量）。仍需投的 top：**E8 SELinux 外观**（新）、**E9 mounts 残留/全净**（R1 1.118 旧轮只洗 source 字段并仍留 31 条 droidloom 目标路径 + 98 行 `/dev/sda17`；1.122 判定末尾又 open mounts）、**E10 maps 内容**（hwasan/LD_PRELOAD 3 段 + `DroidloomFrameworkDisplayOverlay.apk`；ZUXOS maps 无 hwasan）、**E3 属性组（6 键一致性）**。
9. **状态总账**：20059 根因 **未解**；E7（本轮 ftrace）**已上机**但只取读集/返回值，不判定因果；E8/E9/E10/E3 与 E2-B1/B2/B3 **未上机/未部署/需批准**；E1/E2 与 C3 配置层已阴性（因果**未证实**）。

## 1. 设备窗口与边界读数

| 项 | 读数 | 证据 |
|---|---|---|
| 设备现态 | `device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active `_b ✓ Linux 槽` | `logs/06-who.log` |
| cell 现态 | `droidloomctl status` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；adb `10.177.0.2:5555 device`；Limbus 1.122.0/514 arm64-v8a | `device-results/cell-ftrace.log` |
| boot_id | `33fd6cfa-52d0-4286-8e77-0ca9653f6978`（start=end） | `device-results/cell-ftrace.log`、`logs/01-capture.log` |
| tracefs 前态/后态 | before `buffer_size_kb=7 tracing_on=1 kprobe_bytes=0`；after 同值；14 个事件 enable 全 0 | `device-results/cell-ftrace.log` |
| 自触发门 | `SELFTRIGGER_OK lines=898`（launch 前先 `ls /etc/hostname` 产 sys_faccessat/stat 事件，防空采） | 同上 |
| 启动 | `am start -n com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`；t0_utc `2026-12-30T02:50:49.386970484Z`；`first_seen_ms=133`；`dead_ms=7147`（uid 10105 进程族消失）；`alive_at_end=0` | `device-results/launch.txt`、`am-start.txt`、`pids.tsv` |
| logcat 判据 | `appsealing_lines=13`、`Kill Process` 1 行、`Kill Process …[20059]` 1 行（10:50:49.718）；主进程 `has died` 10:50:52.759（+3.34 s, signal 14） | `device-results/logcat/appsealing-extract.txt` |
| 屏态收尾 | `screen_teardown=PASS`（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`） | `restore/screen-teardown-cell-ftrace.txt`、`logs/05-screen-teardown.log` |
| 平板 `/tmp` 清理 | `TMP_REMAINING=0`；脚本/结果 tar 已删 | `logs/04-cleanup.log` |
| `.sealing_reports` | 前 25 文件；本窗只读哈希/取样，未写删；app 自建 2 件（`.ro` 20061、`.so.hkr` 20059）+ 稍后 10:51 再自建 `AM105100.ro/.so.hkr`（本轮 after 快照后才出现）；既有 `2026-12-28PM025358.so.hkr` 在 after 快照前消失（app 侧行为，**未证实**，非本任务删）；**主 `.hkr` 未落盘** | `device-results/sealing-{,before,after}.sha256`、`sealing/new-contents.txt` |

> 方法论注记：本轮 `pids.tsv` 的 `$pids` 多行未压成逗号（脚本已修）；分析时从 pids.tsv 取所有 ≥10000 的整数恢复 132 个 uid-10105 pid/tid，且 trace 中带 `LimbusCompany` 路径的 1,152 行做交叉；配对按 `(tid,syscall)` FIFO，`malformed=0`。qemu 对照不适用（非烧写/引导链动作；为读 trace 的单次基线 launch），按任务范围直接上机。

## 2. Thread-3（AppSealing 判定线程）阶段与精确返回

| 阶段（trace 秒） | 时长 | 行为（事件数） | 关键返回 |
|---|---:|---|---|
| 2309.398200–2309.399289 | 1.09 ms | 早期 hook/su/emulator 快扫（faccess/stat 33 条）+ `openat /dev/`×2、`/proc/self/mounts`、`/proc/self/mountstats`、`/proc/self/environ`、`/selinux_version`×2、`/proc/self/mounts` | root/emulator 全 ENOENT；`/proc/self/mounts` +84 成功；mountstats/environ **-13 EACCES**；`/selinux_version` ENOENT |
| 2309.497182–2309.498062 | 0.88 ms | 主扫（含 props backing 1 + emulator 路径 + `//system/priv-app` + `//sys/module` + `/proc/modules`×9 + 137 条 root/emulator faccess/stat） | `//sys/module` ENOENT；`/proc/modules` ×9 +80 成功；root/emulator 除 8 条 EACCES 外全 ENOENT |
| 2309.513916–2309.517538 | 3.6 ms | `/system/bin/` openat + 58 条 `/dev/__properties__` backing openat | `/system/bin/` **-13 EACCES**（Android 0751 目录对 app 不可读，预期同 ZUXOS）；属性 backing 全成功 |
| 2309.541346–2309.550906 | 9.6 ms | `/proc/self/maps` + linker64 + 写 `.sealing_reports`（.ro）+ `/proc/self/cmdline` + tz + `.sealing_reports` 目录/文件 + `/proc/self/maps` + libnativebridge + **stat `/sys/fs/selinux/load`** + 写 `.sealing_reports`（.so.hkr）+ **open `/proc/self/mounts`** | maps 全成功；`/sys/fs/selinux/load` **-2 ENOENT**；末条 `/proc/self/mounts` **+80**；末时刻与 logcat `Kill Process[20059]` 对齐（302 ms vs Start proc） |

- 全 276 条返回值分布：`-2 ENOENT 172 / +82 58 / +80 28 / -13 EACCES 12 / +84 4 / +0 2`。
- 其余 app 线程：`n.LimbusCompany` 70053 在 2309.412690 起批量检查 `/proc/<cell_tid>/status`（2227→2253 附近共 **21 次**，全成功）——与 ZUXOS 12-25b 首代的 21 次 status 扫描同型（当时 pid 28532）；`Thread-5` 70069 在 2309.478 起（判定前后）扫 `/proc/self/fd/*` 并以 ~0.3 s 周期重复打开 `/proc/self/task/<tid>/status` 直到 2312.404（看门狗存活期）。`UnityMain`/`Measurement`/`Firebase` 等为正常 App 线程。

## 3. 与 ZUXOS 对比的读集闭合（同版 1.122.0）

- ZUXOS 12-25b `early-batch.tsv` Thread-3（pid 28542，139 unique paths，窗口 +0.0795..+0.0812 s）**全部 139 条在 cell Thread-3 出现**，cell 0 缺失；cell 额外 84 条中 56 条是 `/dev/__properties__/*` backing（属性区 file open，ZUXOS 静态采集只过 kprobe `do_sys_openat2`/`do_faccessat` 且窗口仅 2.2 ms，不能据此推 ZUXOS 未读；**未证实**），非属性 28 条含 `/proc/self/mounts`、`/proc/self/mountstats`、`/proc/self/environ`、`/proc/self/maps`、`/proc/2227/maps`、`/selinux_version`、`/sys/fs/selinux/load`、`/system/bin/`、`/dev/vphone_pipe`、`/system/lib{64,}/lib{supol?,substrate,riru}...`、`/sdcard/Redfinger*`、`/share/vpgg*`、`/ueventd.titan.rc`。
- 口径：ZUXOS 静态 early-batch 的 2.2 ms 窗口**不能**当作「ZUXOS 全读集」；1.122.0 的 `.text` 与 1.118 不同（99,446 B diff），1.118 时代 `limbus-syscall-20261129`（cell 1.118）曾见 mounts/mountstats/su/maps 检查，与本轮 1.122 cell 同向。**未证实**：cell 独有 28 条是否也在 ZUXOS 本次 0.3 s 全窗出现（ZUXOS 原始 trace 已不在仓，无法回查）。

## 4. 对现有候选面的影响（更新矩阵）

| 候选 | 本轮新证据 | 判词（只用状态词） |
|---|---|---|
| **C1 SELinux** | 明确 `openat("/selinux_version")`×2 ENOENT + `newfstatat("/sys/fs/selinux/load")` ENOENT（紧贴判定末尾）；interposer 使 `is_selinux_enabled()/security_getenforce()=0` | **未证实**（1.122 线索复活；旧 T57 R0 只覆盖 1.118 文件面，不可外推）；可做不重建内核的外观单变量（E8，**未上机**） |
| **mounts（C4/U5）** | `/proc/self/mounts` 成功 ×3，末次在判定末尾；cell 340 行含 94 条 droidloom + 98 行 `/dev/sda17`；`/proc/self/mountstats` EACCES | **未证实**；R1（1.118 旧轮）只洗 source 字段与 11 masks，仍留 31 条 droidloom 目标路径/98 条 sda17 ⇒ 不能外推「mounts 全净阴性」；E9 **未上机** |
| **maps（U2/新增）** | `/proc/self/maps` 成功 ×2 + `/proc/2227/maps` 成功；cell maps 有 ZUXOS 无的 `libclang_rt.hwasan-aarch64-android.so`(3 段)/`DroidloomFrameworkDisplayOverlay.apk` | **未证实**；E2 未改 maps；E10 **未上机** |
| **E1 `/sys/module`** | `//sys/module` openat ENOENT（当前） | **已阴性**（12-28 单变量暴露仍 20059；因果 **未证实**） |
| **E2 environ 泄漏** | `/proc/self/environ` 对 app **EACCES**（读不到文件）；但 `.so` 导入 `environ`+`getenv`，内存 environ 仍含 `DROIDLOOM_CELL=1`/`LD_PRELOAD=...hwasan...` | E2 19 项清理**未证实**参与；`DROIDLOOM_CELL`/`LD_PRELOAD`/E2-B1/B2/B3 **未上机** |
| **E3 属性组** | 59 条属性 backing openat 成功路径可见（含 fingerprint/build_bootimage 等）；6 键同包/一致性仍未测 | **未证实**；E3 **未上机** |
| **PATH→su 分支** | cell PATH `su` 全 ENOENT；static `getenv("PATH")`→`access("%s/su")` 无命中对象 | 期望低（**未证实**）；E4 仍不投 |
| **C2 seccomp** | E0a/E0b 已证 app 侧 Seccomp 2/1 与 ZUXOS 同值 | **未证实**（低优先） |

## 5. 下一步（全部 **未上机 / 未部署 / 需批准**）

1. **E8 SELinux 外观单变量（新 P1，不重建内核路径）**：改 `libdroidloom_selinux_compat.so` 让 `is_selinux_enabled`→1、`security_getenforce`→1、`getcon/getpidcon`→`u:r:untrusted_app:s0` 类标签；并在 cell synthetic `/sys/fs/` 与非 `selinux` 位置提供 `/selinux_version` + `/sys/fs/selinux/load` 只读占位（或验证 AppSealing 只看 stat/open 返回值）。需先备份 interposer/相关 runtime 件并确认 AOSP init/services 不因标签变化 break；风险中-高。先做宿主静态/构建与离线自检。
2. **E9 mounts 全净**：在 app 命名空间把 mounts 中 droidloom 目标路径与 `/dev/sda17`/`/dev/loop0` 双挂载一并中性化（需 supervisor/zygote setns 或 AOSP specialization 钩子；R1 只做了 source 字段）；单变量对照 = 只摘 mount 文本；判据三口径 + 阴性对照。风险中-高。
3. **E10 maps 内容**：单变量隐藏 `libclang_rt.hwasan-aarch64-android.so`（仅 app 侧 LD_PRELOAD 变体或换路径）或去掉 `DroidloomFrameworkDisplayOverlay.apk` 映射；注意 E2-B3（换路径）不能消 maps 里 hwasan 段，若只换路径仍阴性可排除「路径串」，阳性则直指 hwasan。风险中-高（LD_PRELOAD 是 selinux interposer 注入入口）。
4. **E3 属性组（6 键一致）**：延用 12-28 prep；与 E8 有重叠（SELinux 关闭 + 身份不一致都可能是 root 判定组合），建议先 E8 再 E3。
5. **零写加强取证（下一窗可选）**：uprobe 在 `libdroidloom_selinux_compat.so` 导出函数（`is_selinux_enabled`/`security_getenforce`/`getcon`/`getpidcon`/`selinux_check_access`）+ cell libc `getenv`/属性读入口，抓 AppSealing 1.122 是否调 SELinux API/`getenv("LD_PRELOAD")`/具体属性键（当前 trace 只覆盖 syscall，不覆盖进程内 uprobe）。此窗只读、低风险，可作为 E8 前置。
6. **不投**：C2 seccomp（口径已反转低优先）、E4 PATH su（无命中对象）、`/sys/module`（E1 已阴性）。

## 6. 复跑入口与证据索引

```sh
cd <repo-root>
# 整窗（单次持锁；~15 s）：upload→capture→tar→get→cleanup→屏态 teardown→who
device/scripts/device-lock.sh -w 600 bash integrity/evidence/cell-ftrace-20261230/scripts/run-window.sh
# 主机解析（读 device-results/trace-raw.txt.gz）
python3 integrity/evidence/cell-ftrace-20261230/scripts/parse-trace.py
```

| 路径 | 内容 |
|---|---|
| `scripts/{run-window.sh,cell-ftrace.sh,parse-trace.py}` | 宿主驱动 / 平板侧 syscall trace 采集 / 主机配对解析（selftest = 语法 + 本轮实跑） |
| `device-results/trace-raw.txt.gz` | 原始 ftrace（242,353 行；压缩 1.3 MB） |
| `device-results/{pids.tsv,launch.txt,am-start.txt,cell-ftrace.log}` | 采样到的 uid 10105 pid/tid、t0/存活、tracefs 前后态 |
| `device-results/logcat/{appsealing-extract.txt,logcat-dump.txt}` | AppSealing 判定行（Kill Process 20059）与 logcat 全量 |
| `device-results/sealing-{,before,after}.sha256`、`sealing/new-contents.txt` | `.sealing_reports` 前后哈希、新建件只读内容（`.ro` 20061 / `.so.hkr` 20059） |
| `app-events.tsv`、`summary.{txt,json}` | 8,687 条配对事件（tid/comm/syscall/path/ret_raw/ret_dec/ret）与汇总 |
| `logs/`、`restore/` | 每步原始日志、屏态收尾读回 |

> 未 commit/push（与工作区既有未提交改动并存）。
