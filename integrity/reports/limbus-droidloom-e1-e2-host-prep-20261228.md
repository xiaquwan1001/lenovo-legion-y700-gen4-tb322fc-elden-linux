# Limbus droidloom cell 20059：E1 `/sys/module` 暴露 + E2 app environ 宿主泄漏清理（主机侧备料）— 2026-12-28

- 任务：taskboard `t-20261228-f67137`（`[droidloom][host] 备料 E1 /sys/module 暴露 + E2 app environ 干净化（E0a/E0b 后，主机侧补丁/构建/自测）`）
- 来源：`integrity/reports/limbus-droidloom-e0a-e0b-20261228.md`（E0b 实读 app environ 40 项 + `/sys/module` ENOENT）、`integrity/reports/limbus-droidloom-20059-rootcause-static-20261228.md`（§4 P0 E1/E2）
- 基础产物与源码：在役 74 产物 `device/out/droidloom-74/runtime-bins/`（sha 见 §4）；74 源码树 `/tmp/droidloom-74-build` = `droidloom-source-0.1.0-74.tar.gz`（sha256 `012e348f…e50e701`）+ local `droidloom-67/{0002,0003}`（只改 `graphics/droidloom-wayland`）；上游 release 源包解出树 / `/tmp/droidloom-74-pristine` / `out/droidloom-74-preflight/src` 中 `runtime/droidloom-supervisor` 源逐字节一致（`development.rs` pristine sha `c54a9537…97fa50`）
- 边界（全部遵守）：**零设备动作**（未 ssh/adb/fastboot/qdl/droidloomctl）；**零外发**（无 push/MR/comment/邮件）；**零 git push/commit/stage**；未改在役源码树、未覆盖 `device/out/droidloom-74/` 产物、未改历史报告/证据/台账；新增物仅在 `droidloom/local-patches/patches/droidloom-e1e2-20261228/`、`droidloom/scripts/droidloom-e1e2-static-check.sh`、`integrity/reports/`、`integrity/evidence/droidloom-e1e2-20261228/`、`device/out/droidloom-74-e1e2/`（gitignored）与 `/tmp` 隔离树
- **状态总账**：20059 根因 **未解**；E1/E2 是否触发 20059 **未证实**；E1/E2 所有设备实验 **未上机 / 未部署 / 需批准**；本报告仅主机侧备料（补丁/构建/自测/A-B）

## 0. 结论（数字先行）

1. **E1 可落盘补丁已产出**：`droidloom/local-patches/patches/droidloom-e1e2-20261228/0001-e1-expose-sys-module.patch`（sha256 `b3b7b967…460d6`）。单变量改动只在 `runtime/droidloom-supervisor/src/development.rs`：`mount_proc_and_sys`（74 行 `1407`；`/sys` tmpfs `1432-1454`）末尾追加 `expose_module_sysfs(&sys)?`，把宿主 `/sys/module` 以 `bind,ro,nosuid,nodev,noexec` 绑定到合成 `/sys/module`；`/sys` 其它投影（block/power_supply/cpu/render-node）与最终 `remount(&sys,"ro,nosuid,nodev,noexec")` 不变。可应用性：pristine 74 `git apply --check` **rc=0**、74+0002/0003 **rc=0**、E1+E2 同时 **rc=0**。
2. **E2 可落盘补丁已产出（选定“清理宿主泄漏变量”最小安全单变量）**：`0002-e2-clean-cell-environment.patch`（sha256 `a3c6e3af…63691`）。在 `exec /init second_stage`（74 行 `944-957`）前抽出 `configure_cell_init_environment`（`env_clear()` 后仅保留显式契约：`DROIDLOOM_CELL=1`、`PATH`、`ANDROID_ROOT/DATA/STORAGE`、`ASEC_MOUNTPOINT`、`LOOP_MOUNTPOINT`、`LD_PRELOAD=ANDROID_SELINUX_COMPAT_PRELOAD` 及图形后端分支；原 3 个 `env_remove` 被覆盖并删除）；新增宿主单测 1 条。**E2 不摘 `DROIDLOOM_CELL`/`LD_PRELOAD`**：二者由 Android 侧与 interposer 消费链硬依赖，supervisor 层单变量摘除有明确不可行依据（§3.1/§3.2）。
3. **E2 预期读数（代码口径，未上机）**：E0b 基线 app environ **40 项** = 19 Android 标准 + 1 `DROIDLOOM_CELL` + 1 `LD_PRELOAD` + 8 宿主 systemd/host + 11 宿主 locale（逐一分类见 `environ-40-breakdown.tsv`）。E2 目标：**40 → 21**（摘 19；保留 21）。**未上机/未证实**。
4. **aarch64 可部署件已产出到新目录（不覆盖在役 74）**：`device/out/droidloom-74-e1e2/{baseline,e1,e2}/{droidloom-supervisor,droidloomd}` + `SHA256SUMS` + `ARCH.txt`。同源配对两件同批换（`PITFALLS #630`）；`droidloom-wayland` 不动。主件 sha256：
   - 重建基线 `supervisor 4e89799a…afd3` / `droidloomd d81e3fcd…ce4e5`
   - **E1** `supervisor 22376319…a4fde` / `droidloomd e95a532f…b35cd`
   - **E2** `supervisor ebff69a7…53c80a` / `droidloomd 29296038…9330d8f`
   - 全部 `ELF64 aarch64 PIE`、`NEEDED=libgcc_s.so.1 libc.so.6`、max **GLIBC_2.39 ≤ 设备 2.41**、not stripped。构建 rc=0（6.02/6.25/8.58 s，rustc **1.93.0** + trixie arm64 sysroot）。
5. **宿主自检 PASS**：静态自检 `droidloom/scripts/droidloom-e1e2-static-check.sh` → **32 项 PASS / rc=0**（产物/sha/aarch64/GLIBC/符号/字符串/补丁 apply/在役 74 sha 未变）。宿主单测 `cargo test --locked --offline -p droidloom-supervisor --lib`：baseline **170 passed** / E1 **170 passed** / E2 **171 passed**（含新测 `cell_init_environment_does_not_inherit_host_environment ... ok`）；三臂均为 **2 failed + 2 ignored**，失败两项是既有 unshare 用例因宿主禁止非特权 userns（`unshare --user --map-root-user --mount`: `/proc/self/uid_map: 不允许的操作`，`rc=1`），与补丁无关（baseline 同失败）。
6. **A/B 可指认**：同环境重建基线 vs 补丁件：E1 仅新增符号 `development::expose_module_sysfs`（0x338）+ 3 条新字符串（`stat host module sysfs`、`host /sys/module is not a directory`、`create synthetic module sysfs directory`）；E2 仅新增 `development::configure_cell_init_environment`（0x1bc）并移除 `std::sys::process::env::CommandEnv::remove`；两件均保留 `DROIDLOOM_CELL`/`LD_PRELOAD`/hwasan 路径，NEEDED/GLIBC 不变。
7. **上机窗口步骤/回滚/三判据/阴性对照/风险表已备**（§5–§6）：每臂单变量、单次只换同源 pair 两件（备份全量 `/usr/bin/droidloom*` + sha）、只经桌面属主 user unit 真重启（`systemctl --user stop/start droidloom.service`，`PITFALLS #920`），读回 true-restart + `Android is ready` 双绿，三判据 = `.hkr Root_Detection=0` ∧ logcat `Kill Process=0` ∧ 存活 >60 s；回滚旧件后复跑仍 `Root_Detection=1/20059` 为阴性对照。**全部未上机/未部署/需批准**。

## 1. E1 备料：只读暴露 `/sys/module`

### 1.1 74 源码定位（行号见 `source-locations-74.txt`）

| 位置 | 内容 |
|---|---|
| `development.rs:1407` | `fn mount_proc_and_sys(spec, root)`：cell `/proc` 与合成 `/sys` 的唯一组装点 |
| `development.rs:1432-1434` | `let sys = root.join("sys"); mount_tmpfs(&sys, "mode=0755,nosuid,nodev,noexec")` |
| `development.rs:1435-1443` | 合成 `fs/cgroup`、`fs/bpf`、`fs/fuse/connections` 空挂点（`cgroup2`/`bpffs` 由 Android init 自己挂） |
| `development.rs:1448-1452` | `project_loop_sysfs` / `project_power_supply_sysfs` / `project_cpu_sysfs` / `publish_render_node_sysfs_metadata`（全部只投影“只读识别元数据”，注释明确不暴露宿主 sysfs 设备树以免 ueventd coldboot） |
| `development.rs:1454` | `remount(&sys, "ro,nosuid,nodev,noexec")` |
| `development.rs:1149-1155` | `bind_mount(source,target,read_only)`：`mount(NULL,target,NULL,MS_BIND,...)` 后 `remount(target,"bind,ro,nosuid,nodev,noexec")` |
| `development.rs:1874-1877` | **既有且无条件**读取宿主 `/sys/module/loop/parameters/max_part`（cell 每次启动都读，失败即 `DevelopmentError`）⇒ 当前能启动的 cell 证明宿主 `/sys/module` 存在（**已实证（代码路径+历史 cell 启动）**；本轮零设备未复测） |
| `development.rs:1042-1044` | `make_mounts_private()`：`mount(NULL,"/",NULL,"rprivate")`，宿主 `/` 传播已私有，bind 不会外溢到宿主 |

### 1.2 最小单变量补丁（`0001-e1-expose-sys-module.patch`）

- 在 `publish_render_node_sysfs_metadata(&sys,&render_metadata)?` 之后、`remount(&sys,...)` 之前加 `expose_module_sysfs(&sys)?;`。
- 新增 `expose_module_sysfs`：`fs::metadata("/sys/module")` 必须存在且是目录（否则 `InvalidInput("host /sys/module is not a directory")`，fail-loud，不静默空跑）；`create_dir_all(sys.join("module"))`；`bind_mount(Path::new("/sys/module"), &target, true)`。
- 不改 `/sys` 其它投影、不改 `/proc`、不改设备节点、不改 `cell.json`、不需要内核/镜像改动；**patch 只 1 个文件 +21/-0 行**。

### 1.3 机制/只读传播/权限/启动影响评估（主机侧静态推理；设备实测 **未上机**）

| 项 | 评估 | 状态 |
|---|---|---|
| bind 传播 | `mount_syscall(MS_BIND)` 在已 `rprivate` 的 cell mount namespace 内；不向上传播。`/sys` tmpfs 先挂、`/sys/module` bind 在其下、最后 `remount(&sys,"ro,nosuid,nodev,noexec")` 只作用于 tmpfs 顶层 mount（非 `MS_REC`），子 mount（sysfs bind）保留自己的 `bind,ro,nosuid,nodev,noexec` | 静态推理，**未上机** |
| 只读性 | `bind_mount(..., true)` 执行 `MS_BIND|MS_REMOUNT|MS_RDONLY|MS_NOSUID|MS_NODEV|MS_NOEXEC`；宿主 `/sys/module/**/parameters/*`（如 loop.max_part）即使本身 0644 root 可写，cell 内也写不动 | 静态推理，**未上机** |
| 权限/信息面 | sysfs 常规 `root:root`；cell root 就是宿主 root（E0b 已读 `/proc/modules` 52 行且 app 命名空间 root 可见真实模块地址）；新增可见面 = 模块名（与 `/proc/modules` 52 行同源）+ `parameters/sections/notes/uevent` 等只读元数据；无写路径 | 静态推理，**未上机** |
| mounts 行数副作用 | 新增 1 条 mount（340 → **341** 行；mountstats 同步 +1），源名沿用 netns sysfs 超块名（E0b mounts 已有 61 行 `droidloom-u1001` sysfs bind 同形）；与候选 #9（mounts 文本，历史 R1 阴性、1.122.0 ZUXOS 0 次读 mounts）为潜在混淆项，写入风险表 | **未证实**（需窗口记录行数） |
| 启动影响 | `init.rc` override（image 74：`usr/lib/droidloom/runtime/compat/init-classpath-first-pixels.rc`，sha `5be0294b…e4cf4`）有 7 处 `/sys/module` 访问：`:73` `write /sys/module/dm_bufio/parameters/max_age_seconds`、`:77` `write /sys/module/dm_verity/parameters/prefetch_cluster`、`:471-474` chown/chmod `lowmemorykiller/parameters/{adj,minfree}`、`:1220` chown `sco/parameters/disable_esco`。这些命令当前在 `/sys/module` ENOENT 下已失败；改只读 bind 后若宿主存在同名模块，失败 errno 从 ENOENT 变 EROFS，Android init 记错继续（非 fatal）。窗口需读 journal/logcat 确认 cell ready；若 cell 不 ready → 回滚旧 pair | **未证实**（需上机验证） |

## 2. E2 备料：app environ 干净化

### 2.1 env 注入链定位（74 源码/74 包；行号见 `init-rc-evidence.txt`/`source-locations-74.txt`）

1. **supervisor → `/init`**：`development.rs:924-957`。`Command::new("/init")` 先 `env_remove` 3 个图形变量（927-931），按 graphics_backend 注入分支（932-940），再 `CommandExt::exec(init.arg("second_stage").env(...))`（944-957）：`:948` `DROIDLOOM_CELL=1`、`:949` `PATH=/system/bin:/system/xbin:/vendor/bin:/vendor/xbin`、`:950-954` `ANDROID_ROOT/DATA/STORAGE`、`ASEC_MOUNTPOINT`、`LOOP_MOUNTPOINT`、`:955` `LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（常量 `:51-52`）。supervisor 本身从 systemd 单元 `/usr/lib/systemd/system/droidloomd.service` 继承宿主环境（`RuntimeDirectory=droidloom` 等 ⇒ `RUNTIME_DIRECTORY`/`INVOCATION_ID`/`JOURNAL_STREAM`/`MEMORY_PRESSURE_*`/`SYSTEMD_EXEC_PID`/`USER`/`XDG_DATA_DIRS`；宿主会话 locale 11 项）。
2. **init → 所有 Android 服务/app**：Android init 把自身环境（含上述继承）传给服务；同时 image 74 的 init.rc override 在 `on early-init` **再次** `export DROIDLOOM_CELL 1`（`init-classpath-first-pixels.rc:26`；注释明说“Android init launches services from its exported environment, not the environment inherited by second-stage init itself”）。该 rc 经 `cell.json` 的 `android_file_overrides`（`cell-spec-arm64.json:98-101`，source `/usr/lib/droidloom/current/compat/init-classpath-first-pixels.rc` → target `/system/etc/init/hw/init.rc`）覆盖纯 AOSP `init.rc`。
3. **`LD_PRELOAD` 被谁用**：`development.rs:816-826` 把 `libdroidloom_selinux_compat.so`（cell-spec override `/vendor/lib64/libdroidloom_selinux_compat.so`）bind 到 hwasan 路径；interposer 源码 `android/selinux-compat/selinux_compat.c` + `exported.map.txt` 导出 `selinux_*`/`is_selinux_enabled`/`getcon/getpidcon/getpeercon`/`selinux_check_access` 等——是宿主内核无 SELinux 时 init/services/app 的全局兼容层。

### 2.2 三个候选变量的可行性与选择（含不可行依据）

| 候选 | supervisor 单变量可行性 | 依据（行号/风险） | 结论 |
|---|---|---|---|
| 摘 `DROIDLOOM_CELL`（supervisor `.env` 行 `948`） | **不可行（app 侧摘不掉 + 打断 cell 早启）** | ① app 的 `DROIDLOOM_CELL=1` 来自 init.rc override `:26` `export`（supervisor 不设也会被 init 重新 export）；② init 进程自身早启适配依赖 supervisor 传入的该变量：`android/init-compat/0001-droidloom-cell-namespace.patch:41`（`NeedsTwoMountNamespaces`）、`:71`（`SetMmapRndBitsAction`），删 supervisor 的 `.env` 会让 init 进入双挂载命名空间/mmap ASLR 写入分支；③ 服务/app 侧还有 11 处消费点：`binder-compat/0001:21`、`0002:30,53`、`0003:29,51`（`libbinder` 被 app 进程加载）、`0004:35`、`aosp-patches/0001:30,97`（netbpfload）、`0004:10`（libmeminfo）、`0006:18,93,161,203` 与 `0009:22`（netd）、`0020:40`（KeyMint）。要在 app 侧摘除必须改 zygote/framework 或 image（超 supervisor 边界） | **不改**；备选 E2-B1/E2-B2（§3.3，需另行批准） |
| 摘 `LD_PRELOAD`（supervisor 行 `955`） | **不可行（cell/app 依赖 interposer）** | `LD_PRELOAD` 是 `libdroidloom_selinux_compat.so` 唯一注入入口（`816-826` + `955`）；摘掉后 init/services/app 的 `selinux_*`/`getpidcon` 回落到宿主无 SELinux 的真实 libselinux 路径（/sys/fs/selinux 不存在）；且 app 进程 maps 已实证加载 hwasan 3 段（E0b §3.4）；app-only 摘除需要 zygote/framework/image 改动 | **不改**；备选 E2-B2/E2-B3 |
| **清宿主/系统泄漏变量** | **可行（最小安全单变量组）** | `env_clear()` 后重建显式契约，只影响 `/init` 子进程环境；Android 标准变量由 `init.environ.rc`（base 49 system.img `on early-init` export 10 项）与 init 自建提供（E0b 40 项中 19 项 Android 标准均不在 supervisor 注入列表）；基线 40 项里可摘的仅 8 systemd/host + 11 locale = 19 项，无一项是 Android/droidloom 消费点 | **采用**（`0002`） |

### 2.3 所选最小补丁（`0002-e2-clean-cell-environment.patch`）

- 行为：`exec /init second_stage` 前调用 `configure_cell_init_environment(&mut init, spec.graphics_backend)`：`init.env_clear()` 然后仅 `.env(DROIDLOOM_CELL,"1")` / `.env("PATH","/system/bin:/system/xbin:/vendor/bin:/vendor/xbin")` / `ANDROID_ROOT` / `ANDROID_DATA` / `ANDROID_STORAGE` / `ASEC_MOUNTPOINT` / `LOOP_MOUNTPOINT` / `LD_PRELOAD=ANDROID_SELINUX_COMPAT_PRELOAD`，再加原图形后端三条件（`vendor.minigbm.allocator=dma_heap_images` 非 Drm；`vendor.minigbm.vram=vulkan` Forwarding；`MESA_LOADER_DRIVER_OVERRIDE=zink` KgslDmaHeap）。原 `env_remove` 三条删除（`env_clear` 已覆盖）。
- 不改 `DROIDLOOM_CELL`/`LD_PRELOAD` 的值与存在性；app 仍从 init 继承/被 export 得到这两项；图形后端行为不变。
- 单测 `cell_init_environment_does_not_inherit_host_environment`：以 `/usr/bin/env` 子进程验证 `LANG`/`INVOCATION_ID`/自定义宿主变量/`MESA_LOADER_DRIVER_OVERRIDE` 缺席，`DROIDLOOM_CELL=1`/`LD_PRELOAD`/`PATH`/`ANDROID_ROOT` 在位（宿主实测 `ok`）。
- 预期 environ 变化（**未上机/未证实**）：40 → 21（摘 8 systemd/host + 11 locale）；保留 19 Android 标准 + `DROIDLOOM_CELL` + `LD_PRELOAD`。逐项见 `environ-40-breakdown.tsv`。
- 说明：本臂是“宿主泄漏变量类”成组单变量（19 项）；若上机阳性需再做 systemd 8 vs locale 11 的拆分归因（已列 §6/§7）。

## 3. E2 备选（本批**不投/未部署**，需另行批准）

- **E2-B1（高风险，非本批）**：改 image/runtime 的 init.rc override，删 `init-classpath-first-pixels.rc:26 export DROIDLOOM_CELL 1`（让服务/app 看不到 marker）。风险：11 个消费点（含 `libbinder` 在 app 进程内）在无 SELinux 宿主上行为改变 ⇒ 高概率 servicemanager/netd/app binder 异常、cell 不 ready；且需要重新分发 runtime/image 树或新增 cell.json override 源文件，超出 supervisor 补丁范围。
- **E2-B2（需 framework/image）**：在 zygote/framework 层只对 app 子进程 `unsetenv(DROIDLOOM_CELL)`/`unsetenv(LD_PRELOAD)`（同时保证 zygote/system_server 仍保留）；需改 AOSP framework 二进制/image 重建，**超本轮 host-only supervisor 边界**。
- **E2-B3（待验证低风险候选，未做）**：保留 interposer 但把 `LD_PRELOAD` 路径从 `/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so` 换到中性路径（如已完成 override 的 `/vendor/lib64/libdroidloom_selinux_compat.so`），只改 `ANDROID_SELINUX_COMPAT_PRELOAD` 常量（`development.rs:51-52`）；风险：Android linker 命名空间是否允许 init/services/app 从 `/vendor/lib64` 预加载 **未证实**，须先用 QEMU/设备只读验证；本批未落补丁。

## 4. 产物、sha/GLIBC、A/B、自检

### 4.1 可部署件（`device/out/droidloom-74-e1e2/`；不覆盖 `device/out/droidloom-74/`）

| 臂 | 文件 | sha256 | 大小 | 说明 |
|---|---|---|---|---|
| baseline（A/B 对照，同环境重建） | `baseline/droidloom-supervisor` | `4e89799a727c52c0b09b342017d193eda6452964cae3fa1951b41550e908afd3` | 3 243 184 | 未打补丁 |
| baseline | `baseline/droidloomd` | `d81e3fcd9a5bdd5c8adde05d637f83f6715b4a9dbe5e4aa04a66de1739cec4e5` | 6 388 576 | 未打补丁 |
| **E1** | `e1/droidloom-supervisor` | `223763198984eb250961e57cdc7dc3396e57834bb2bfc613379834d5e6fa4fde` | 3 244 544 | `+0.0014 MB`，`expose_module_sysfs` 0x338 |
| **E1** | `e1/droidloomd` | `e95a532fb9b8067a6d18f72618a0e478c0a23ba6179a68e013997b319a2b35cd` | 6 388 576 | 同 crate 配对（行为不变，metadata 哈希变） |
| **E2** | `e2/droidloom-supervisor` | `ebff69a7464a8276a47d16bb7286b6a615916acb034f09835fc02b3c8c53c80a` | 3 240 496 | `configure_cell_init_environment` 0x1bc；删 `CommandEnv::remove` |
| **E2** | `e2/droidloomd` | `29296038fe95da875cb66ca1868853678ac2be0a6d2fe2ddffca7e4ae9330d8f` | 6 388 576 | 同 crate 配对 |

在役 74（未动，仍为 `device/out/droidloom-74/runtime-bins/`）：`droidloom-supervisor 9ea1173c…efbc`、`droidloom-wayland 0227461c…410b`、`droidloomd e11034dd…3c3`。全部新件 `ELF64 aarch64 PIE`、`NEEDED=libgcc_s.so.1 libc.so.6`、max **GLIBC_2.39**（设备 2.41，r128 读数；本轮零设备未复核）。

> 重建基线 vs 在役基线差异：非匿名符号名/大小一致（3702 符号），仅符号哈希后缀/布局差异（`text +392 / bss −384`），本环境重建确定（重复构建同 sha）。A/B 用同环境重建基线，故差异只来自补丁。

### 4.2 A/B 读数（`ab-symbols-strings.txt`）

- 符号：E1 新增 `droidloom_supervisor::development::expose_module_sysfs`（0x338），`mount_proc_and_sys` 0xcbc→0xcd8；E2 新增 `configure_cell_init_environment`（0x1bc），`enter_development_cell` 0x1d80→0x1bd8，`CommandEnv::remove` 消失；两臂均保留 `DROIDLOOM_CELL`/`LD_PRELOAD`/hwasan 路径字符串。
- 字符串：E1 仅增 `/sys/module` 相关 3 条上下文串 + 符号名；E2 无新增字面串。
- 动态依赖/GLIBC 同上不变。

### 4.3 宿主自检（`static-selfcheck.txt`、`tests.txt`）

- `sh droidloom/scripts/droidloom-e1e2-static-check.sh` → **32 PASS / RESULT PASS / rc=0**（6 个二进制存在/aarch64/GLIBC≤2.41、`SHA256SUMS`、E1/E2 符号与字符串、E2 单测在 patch、3 个 patch apply check、在役 74 supervisor sha 未变）。
- `cargo test --locked --offline -p droidloom-supervisor --lib`（x86_64 宿主，1.93.0）：
  - baseline：170 passed / 2 failed / 2 ignored
  - E1：170 passed / 2 failed / 2 ignored
  - E2：**171 passed** / 2 failed / 2 ignored（新测 `cell_init_environment_does_not_inherit_host_environment ... ok`）
  - 2 failed 均为既有 `unshare --user --map-root-user --mount` 用例，宿主 userns 被禁（`unshare: 写失败：/proc/self/uid_map: 不允许的操作`）；与补丁无关（baseline 完全相同）。

## 5. 上机单变量实验步骤（**全部未上机 / 未部署 / 需批准**）

> 统一纪律：整笔设备窗持 `device/scripts/device-lock.sh`；远端调用经 `device/scripts/device-ctl ssh/put/get`；不写删 `.sealing_reports`（只读拷贝）；不 ptrace/Frida；不改 `/etc/droidloom/cell.json`；不动 GPT/分区/boot/固件；不 fastboot/EDL；收尾屏态 `fixture-screen-teardown.sh --mode blank` 并清 `/tmp`（沿用 E0a/E0b/74 升级口径）。**每臂之前先取当日基线 launch 三判据**（复用 `integrity/evidence/droidloom-e0a-e0b-20261228/scripts/e0b-capture.sh` 只读采集：`.hkr Root_Detection=1` + logcat `Kill Process …[20059]` + 存活 <60 s）。

### 5.0 公共窗口（每臂一次；约 10–15 min）

1. **设备现态**：`device/scripts/device-ctl who`（应 `_b ✓ Linux 槽` 在线）；记录 `cat /proc/sys/kernel/random/boot_id`、`systemctl --failed`、`droidloomctl status`（`timeout 20`）、`ls -l /etc/droidloom/cell.json`（**非 0 字节** + sha256，`PITFALLS #920`）、`ps -eo etimes,comm | awk '$2=="system_server"'`（重启前值）、`/usr/bin/droidloom*` 件数（10 件、0 个 0 字节）与三件 sha（应 = 74 在役）。
2. **备份（先于任何写，`PITFALLS #913`）**：`mkdir -p /root/droidloom-backup-e1e2-<UTC>`；`cp -a /usr/bin/droidloom* /root/droidloom-backup-e1e2-<UTC>/`（全量，含 droidloomctl/helper 等 10 件）；`sha256sum /usr/bin/droidloom* > /root/droidloom-backup-e1e2-<UTC>/SHA256SUMS.before`；核对 3 件在役 sha 与 `device/out/droidloom-74/runtime-bins/SHA256SUMS` 相等；记回滚路径。
3. **物料**：`device-ctl put` 把目标臂 `{droidloom-supervisor,droidloomd}` 下发 `/tmp/droidloom-e1e2/<arm>/`；设备侧 `sha256sum` 核对等于 `device/out/droidloom-74-e1e2/SHA256SUMS` 对应两行。
4. **停止**（真停启入口；`PITFALLS #920/#630`）：`su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop droidloom.service'`；`systemctl stop droidloomd.service`；确认 `ps -eo comm | grep -cx 'droidloom-super'` = 0（comm 截断 15 字符）。
5. **替换**：`install -m 0755 /tmp/.../droidloom-supervisor /usr/bin/droidloom-supervisor`；同法 `droidloomd`；**立即** `test -s` 两件 + `sha256sum` 读回必须逐字节等于物料（防 0 字节）；其他 `/usr/bin/droidloom*` 不动（wayland sha 仍 `0227461c…`）。
6. **启动**：`systemctl start droidloomd.service`；`su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user start droidloom.service'`；轮询就绪主信号（`journalctl --user -u droidloom.service -n 200 -o cat | grep -c 'Android is ready'` ≥1，或 `adb -s 10.177.0.2:5555 shell getprop sys.boot_completed` = 1；窗口）并 `timeout 20 droidloomctl status` 双绿（`PITFALLS #854`：ctl 单绿不算）。证明真重启：`system_server` etimes 变小 + `host_pid`/cell init pid 换新；`boot_id` 不变；`cell.json` sha 与 before 相等；记录 `journalctl --user -u droidloom.service -n 40 -o cat` 有无 `panicked/ABI N !=` 与 `/sys/module` 相关错误。
7. **若 cell 不 ready**：立即按步骤 9 回滚（不继续跑三判据）。

### 5.1 E1 实验（只换 `e1/` pair；变量 = 只读 bind `/sys/module`）

- **行为读回（cell shell / adb）**：
  - `adb -s 10.177.0.2:5555 shell 'ls -ld /sys/module; ls /sys/module | wc -l'` → 目录存在、项数 **>0**，且与宿主根 `ls /sys/module | wc -l` **相等**（宿主读用 root shell，同一时刻）；
  - `adb ... shell 'cat /sys/module/loop/parameters/max_part'` = 宿主同文件值；`stat /sys/module` rc=0；
  - `adb ... shell 'grep " /sys/module " /proc/self/mounts'` → 含 `ro,nosuid,nodev,noexec`（只读、不可写）；尝试只读性验证用 `adb ... shell 'test -w /sys/module; echo $?'`（应非 0）/ `ls -l /sys/module`，**不做写入实验**；
  - `adb ... shell 'grep -c droidloom /proc/self/mounts'` 与 `wc -l /proc/self/mounts`：预期 mounts **340 → 341**（+1 行 `/sys/module`）；把行数与 `droidloom` 行数记入证据；`/sys` 其它 6 项（block bus class dev devices fs）+ 新增 module 共 7 项；
  - app 视角（可选）：launch 后 read-only 快照 `/proc/<app-hostpid>/root/sys/module` 存在、项数一致（复用 E0b 只读采集脚本，不改脚本口径；注意 app 进程会因 20059 死亡，采样时机同 E0b）。
- **三判据（一次 launch Limbus 1.122.0）**：`.hkr Root_Detection=0`（且 `ErrCode` 无 20059）∧ logcat `Kill Process` 行 = 0 ∧ app 存活 >60 s（`alive_at_end=1`）；`.sealing_reports` 只读、前后 sha 对账；`boot_id` 对比。
- **判读**：三判据全绿 ⇒ `/sys/module` 缺失参与 20059 的**候选**（仍需排除 mounts +1 行混淆）；仍 `Root_Detection=1/20059` ⇒ E1 阴性（`/sys/module` 缺失单独不足以触发；转 E2）。
- **阴性对照**：(a) 回滚旧 pair 重启后复跑 Limbus 应仍 `Root_Detection=1/20059`（判据有牙、窗口未污染）；(b) 若 E1 阳性，追加控制臂：只把 bind 源换成不含 module 的无关只读宿主目录（同样 +1 mounts 行）应仍 20059（区分“模块元数据内容”vs“mounts 行数”）；此控制臂需另行批准/另备补丁，本批未做。

### 5.2 E2 实验（只换 `e2/` pair；变量 = 清 19 个宿主泄漏环境变量）

- **行为读回（app environ，只读；E0b 方法）**：cell ready 后一次基线 launch，在 +0.2/-0.5/-1.0/1.5/2.0 s 只读取 `/proc/<hostpid>/environ`（不改 ptrace/LD_PRELOAD；沿用 `e0b-capture.sh`）：
  - 预期 `environ` 项数 **40 → 21**；**不存在**：`INVOCATION_ID`、`JOURNAL_STREAM`、`MEMORY_PRESSURE_WATCH`、`MEMORY_PRESSURE_WRITE`、`RUNTIME_DIRECTORY`、`SYSTEMD_EXEC_PID`、`USER`、`XDG_DATA_DIRS`、`LANG`、`LANGUAGE`、9 个 `LC_*`；
  - **仍存在**：`DROIDLOOM_CELL=1`、`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`、19 个 Android 标准变量（含 `PATH`/`BOOTCLASSPATH`/`ANDROID_SOCKET_*`）；
  - maps 仍含 hwasan 3 段（interposer 预期未受影响）；cell ready、services 无异常（`systemctl --failed` = 0、`droidloomctl status` ready）。
- **三判据**：同 5.1（`.hkr Root_Detection=0` ∧ `Kill Process=0` ∧ 存活 >60 s）。
- **判读**：三判据全绿 ⇒ 宿主泄漏环境变量（至少 19 项组合）参与 20059 的**候选**；需后续拆 systemd 8 vs locale 11 归因。仍 20059 ⇒ 19 项宿主泄漏不是充分触发；`DROIDLOOM_CELL`/`LD_PRELOAD`/其余候选仍 **未证实**，下一步需另行批准的 E2-B1/B2/B3。
- **阴性对照**：回滚旧 pair 重启后复跑 Limbus 应仍 20059；另可在同一窗口不换件复跑一次确认基线判据稳定。

### 5.3 回滚（两臂同形；单变量、备份 sha 逐件核对；无需 EDL/fastboot）

1. `su xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop droidloom.service'`；`systemctl stop droidloomd.service`；
2. 从 `/root/droidloom-backup-e1e2-<UTC>/` **全量**恢复 `/usr/bin/droidloom*`（`PITFALLS #913`），逐件 `sha256sum` 对比 `SHA256SUMS.before`；确认非 0 字节；
3. `systemctl start droidloomd.service` + 桌面属主 user unit `start droidloom.service`；按 5.0 步骤 6 双绿 + 真重启核对；`/etc/droidloom/cell.json` sha 与 before 相等；`boot_id` 不变；
4. 回滚后复跑基线 Limbus：应 `Root_Detection=1/20059` + Kill + 存活<60 s（阴性对照）。
5. 清理：删设备 `/tmp/droidloom-e1e2*`、`fixture-*`；屏态 teardown；证据回拷到 `integrity/evidence/` 新目录。

## 6. 风险表（严重度 × 概率；缓解与读回）

| # | 臂 | 风险 | 严重 | 概率 | 缓解/判据 |
|---|---|---|---|---|---|
| R1 | E1 | init.rc 7 处 `/sys/module` write/chown/chmod 在只读 bind 下失败（若宿主有同名模块，errno ENOENT→EROFS）；若 init 因此异常导致 cell 不 ready | 中 | 低-中 | 只读 bind 不阻断 init 命令失败路径（非 fatal）；窗口读 journal/logcat；`Android is ready` 双绿前不投判据；失败立即回滚旧 pair |
| R2 | E1 | mounts/mountstats 340→341 +1 行，与候选 #9（mounts 文本）混淆 | 中（归因） | 确定存在 | R1 历史 mounts 文本阴性 + 1.122.0 ZUXOS 0 次读 mounts；记录行数；若 E1 阳性追加“无关目录 bind 对照臂”（§5.1 阴性对照 b，需另批） |
| R3 | E1 | 暴露宿主 `/sys/module` 只读元数据（参数/sections/notes 等） | 低 | 确定存在 | 只读 + `nosuid,nodev,noexec`；模块名已由 `/proc/modules` 52 行可见（E0a/E0b）；无宿主写路径；不暴露 `/sys/class|bus|devices` 其余设备树 |
| R4 | E1 | 宿主 `/sys/module` 不存在时 `expose_module_sysfs` 直接 fail-loud 导致 cell 启动失败 | 中 | 极低 | `development.rs:1874` 已无条件读 `/sys/module/loop/parameters/max_part` → 当前启动=宿主必有（代码实证）；失败即回滚 |
| R5 | E2 | `env_clear` 意外摘掉 Android 实际需要的宿主环境变量 → cell 不 ready | 中 | 低 | E0b 40 项已分类：19 项 Android 标准由 `init.environ.rc`/init 提供，仅摘 19 项宿主泄漏；窗口双绿 + `systemctl --failed` + journal；失败 5.3 回滚 |
| R6 | E2 | 本臂不清 `DROIDLOOM_CELL`/`LD_PRELOAD` ⇒ 若 20059 由它俩触发，E2 预期阴性（无法单窗口定因） | 中（信息量） | 中-高 | 已明确写为边界；阳性则继续拆 systemd/locale；阴性不排除二者，需另批 E2-B1/B2/B3（涉 framework/image/高风险 init.rc） |
| R7 | E2 | 19 项成组修改非单变量，阳性后归因需二次拆臂（systemd 8 vs locale 11） | 低-中 | 若阳性确定 | 已列后续拆分臂；本批只投“宿主泄漏类”最小安全集 |
| R8 | 两臂 | 只换 supervisor 不换 droidloomd 触发 `PITFALLS #630`（同 crate 两件） | 低 | 确定避免 | 产物每臂给 `supervisor+droidloomd` 同源 pair；部署脚本两件同批换 + sha 读回；`droidloom-wayland` 不动 |
| R9 | 两臂 | 重启假成功（`droidloomctl restart/stop` root 下假成功 #920）或 ctl 陈旧 ready（#854） | 中 | 中 | 只用桌面属主 user unit `systemctl --user stop/start droidloom.service` + `systemctl stop/start droidloomd`；就绪双绿（journal/adb 主信号 + ctl）；`system_server` etimes/host_pid 证真重启；每步复读 `cell.json` sha 非 0 |
| R10 | 两臂 | 重建件 vs 在役件非逐字节同（符号哈希/layout 差异） | 低 | 确定 | 仅 metadata/布局差异（非匿名符号名/大小一致、确定性重建）；A/B 用同环境重建基线；部署用 sha 读回逐字节核 |
| R11 | 两臂 | 上机窗口误触 `.sealing_reports` 写删或历史证据 | 高 | 低 | 全程只读拷贝 + 前后 sha 对账；不删不写；launch 产生的文件由 App 自建 |

## 7. 未解 / 未证实 / 未上机 / 未部署 / 需批准 分档

| 分档 | 内容 |
|---|---|
| **未解** | droidloom cell Limbus 1.122.0 `Root_Detection=1/20059` 根因 |
| **未证实** | E1（`/sys/module` 只读可见）是否使三判据翻绿；E1 的只读 bind 对 cell 启动（init.rc 7 处 `/sys/module` 访问）的实际影响；mounts +1 行的混淆大小；E2（清 19 宿主泄漏变量）是否使三判据翻绿；`DROIDLOOM_CELL`/`LD_PRELOAD` 是否参与 20059；`E2` 后 app environ 是否确为 21 项（预期非实测）；E2-B3 换 `LD_PRELOAD` 路径的 linker namespace 兼容性；设备 glibc 2.41 本轮未上机复核（引用 r128） |
| **未上机** | E1/E2 全部设备实验（含基线复测、环境/挂载读回、三判据、阴性对照、回滚演练）；QEMU 对照亦未跑（本任务边界 host-only 备料；上机前按 `AGENTS.md`“上机先过 QEMU”补一条只读/挂载对照或由批准窗裁定） |
| **未部署** | 本批零设备写：未替换/安装任何设备二进制、未改 `/etc/droidloom/cell.json`、未重启 cell、未动内核/镜像/分区/槽位/固件；未在设备创建任何文件 |
| **需批准** | 任何设备只读/写窗口与 `device-lock`（E1/E2 实验步骤 §5）；替换 `/usr/bin/droidloom-supervisor`+`droidloomd` 并重启 cell；E1 阳性后的无关目录 bind 对照臂；E2 阴性后的 E2-B1（init.rc 删 export，高风险）/E2-B2（zygote/framework/image，超本轮边界）/E2-B3（预加载路径换名，需先验证 linker namespace）；任何外发（本批零外发） |

## 8. 证据索引与最小复现

### 8.1 新增文件

| 路径 | 内容 |
|---|---|
| `droidloom/local-patches/patches/droidloom-e1e2-20261228/README.md` | 补丁说明/apply/构建/部署要点 |
| `droidloom/local-patches/patches/droidloom-e1e2-20261228/0001-e1-expose-sys-module.patch` | E1 单变量补丁（sha `b3b7b967…460d6`） |
| `droidloom/local-patches/patches/droidloom-e1e2-20261228/0002-e2-clean-cell-environment.patch` | E2 单变量补丁（sha `a3c6e3af…63691`，含新单测） |
| `droidloom/scripts/droidloom-e1e2-static-check.sh` | 宿主静态自检（32 项 PASS，零设备） |
| `device/out/droidloom-74-e1e2/{baseline,e1,e2}/{droidloom-supervisor,droidloomd}` + `SHA256SUMS` + `ARCH.txt` | aarch64 可部署件（gitignored；未覆盖既有 74） |
| `integrity/evidence/droidloom-e1e2-20261228/patch-apply.txt` | patch sha + pristine/74+0002/0003 apply check |
| `integrity/evidence/droidloom-e1e2-20261228/build-and-shas.txt` | 构建日志 + 6 件 sha/size/GLIBC/NEEDED + 在役 74 对照 |
| `integrity/evidence/droidloom-e1e2-20261228/ab-symbols-strings.txt` | 符号/函数大小/字符串 A/B |
| `integrity/evidence/droidloom-e1e2-20261228/tests.txt` | 三臂宿主单测汇总 + 2 失败根因（userns EPERM） |
| `integrity/evidence/droidloom-e1e2-20261228/init-rc-evidence.txt` | init.rc override 行号/sha、`DROIDLOOM_CELL` 11 消费点、LD_PRELOAD/interposer 链 |
| `integrity/evidence/droidloom-e1e2-20261228/environ-40-breakdown.tsv` | E0b 40 项逐变量分类（kept 21 / removed 19） |
| `integrity/evidence/droidloom-e1e2-20261228/source-locations-74.txt` | 74 源码定位行号表 |
| `integrity/evidence/droidloom-e1e2-20261228/static-selfcheck.txt` | 静态自检原始输出（RESULT PASS） |

### 8.2 最小复现（宿主，零设备）

```sh
cd /home/xuqianhui/y700-elden
P=droidloom/local-patches/patches/droidloom-e1e2-20261228
# 1) 应用检查（pristine 74 树 / 74+0002+0003 树均可）
cd /tmp/droidloom-74-pristine
git apply --check "$P"/0001-e1-expose-sys-module.patch
git apply --check "$P"/0002-e2-clean-cell-environment.patch
# 2) 构建（E1/E2 各自单独 apply→build→拷贝→reverse；工具链/env 见 patches README）
#    cargo build --release --locked --offline --target aarch64-unknown-linux-gnu -p droidloom-supervisor
# 3) 宿主单测（x86_64；2 个 unshare 用例在本宿主因 userns 禁而失败，三臂同）
RUSTUP_TOOLCHAIN=1.93.0 cargo test --locked --offline -p droidloom-supervisor --lib
# 4) 静态自检
sh droidloom/scripts/droidloom-e1e2-static-check.sh
```

> 备注：本批全部设备实验 **未上机/未部署/需批准**；任何上机前须重新取当日基线三判据、按 §5.0 备份/读回、只读 `.sealing_reports`、屏态 teardown 与 `/tmp` 清理；不跨容量档、不写 GPT/分区/boot/固件。
