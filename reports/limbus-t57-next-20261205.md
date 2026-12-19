# T57 第十八轮 lane d — limbus AppSealing 启动调查（属性面 / maps 面 / 子进程面，只读取证 + 单变量实验设计）

> 2026-12-05 13:17–13:20 CST。**零写盘**：未写分区、未 `pm clear`、未重装、未改 cell root、未改 image/cell.json；设备侧仅 debugfs/tracefs 临时位（已 `TRACE_CLEANED` 写回）+ `/tmp` 临时件（已删）；宿主侧只写本报告与 `out/limbus-t57-20261205/`。
> 设备锁：`scripts/device-lock.sh -w 300`（lib-device-lock fd 9，整笔持有），窗口 **2026-12-05 13:17:41 – 13:19:54 CST**，期间全部命令在锁内串行执行，结束自然释放。入口 = `ssh elden`（用户级）/ `ssh elden-root`（root）→ `adb -s 10.177.0.2:5555`（全程带 `-s`；`MDX5T…` 未触碰）。
> 派单 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/LANE-d.md`；前置 = `TASKS/next/T57.md`、`archive/20261219-reports-old/t57-r1-mounts-20261130.md`（mounts 已否证）、`archive/20261219-reports-old/limbus-syscall-20261129.md`（判定线程 Thread-3、~100 ms 窗口）、`archive/20261219-reports-old/t57-mounts-next-experiment-20261130.md`。

## §0 结论先行

1. **属性面（加强）**：cell 内 `/dev/__properties__` 原始区里品牌串**大量存在且 app 可见**——`ro.product.name=aosp_cf_arm64_only_phone`、`ro.build.flavor=aosp_cf_arm64_only_phone-user`、`ro.product.system_ext.model=Cuttlefish arm64 phone 64-bit only`、`ro.vendor.build.fingerprint=Droidloom/droidloom_arm64/...` 等约 25 个非 svc 键 + 40+ 个 `init.svc*/ro.boottime*` 的 droidloom 服务名键；app 进程与 `getprop` **确认同一 property area**（同一 `/dev/__properties__` 挂载、`property_info` 同 inode 307、app maps 里 `r--s` 映射同一批 area 文件）。⇒ 属性面是三个候选里**唯一既有「品牌串可被 app 读取」又有历史单变量证据**的候选，**加强**。
2. **maps 面（削弱，文本口径否证）**：launch 后实时抓到 app 主进程 414725 **及其 fork-only 子进程 414740** 的 `/proc/<pid>/maps`——两者 `grep -c droidloom` 均 **0**；app 依赖链上没有任何 `libdroidloom_*.so` 被映射（vendor 侧映射的是 `vulkan.freedreno.so`/`mapper.minigbm.so`/`libGLESv2_mesa.so` 等中性名）。⇒ 「AppSealing 扫 maps 文本看品牌串」**削弱**；残留 = `libbinder.so`（每个 app 必映射）**内容**含 `DROIDLOOM_CELL` / `u:r:droidloom_unconfined:s0` 串，属内存内容扫描面，成本高、优先级降。
3. **子进程面（削弱）**：sched tracepoint（fork+exec）全程 **0 次 `sched_process_exec`** ⇒ 判定线程 Thread-3（tid 414758，在主进程内）**没有 popen/execve 任何子进程**；但 app 在 launch+~0.18 s fork 了一个 **不 exec 的子进程 414740**（独立 4 线程，maps = fork 时父进程快照）——形态与 AppSealing 自守护子进程一致，但它的 maps 同样无品牌串 ⇒ 「popen 子进程拿 shell 输出判 root」在文本/执行面**均无证据**，削弱。
4. **单变量实验设计**：见 §4——先只改 `ro.product.name` 一个键，前置门 = `resolve-activity` 可解析；判据 = `.hkr` `Root_Detection` 翻 0 ∧ 存活 >60 s ∧ 阴性对照仍 kill。**本轮未执行**。

## §1 属性面（bionic 共享内存，syscall 不可见）

### 1.1 取证方法（权限说明）

`adb shell` 是 shell uid（`adbd cannot run as root in production builds`），无权列 `/dev/__properties__`。改走宿主 root 经 procfs：`ssh elden-root "ls -la /proc/2226/root/dev/__properties__/"`（2226 = cell init `droidloom-supervisor development-enter` 的 init）。打包取回：

```sh
ssh elden-root "tar czf /tmp/props-2226.tgz -C /proc/2226/root/dev/__properties__ ."
scp elden-root:/tmp/props-2226.tgz out/limbus-t57-20261205/   # 解包为 out/limbus-t57-20261205/props/（381 件）
ssh elden "adb -s 10.177.0.2:5555 shell getprop" > out/limbus-t57-20261205/getprop-full.txt   # 665 键
```

### 1.2 读数（原文摘录，`getprop-full.txt`）

```
[ro.product.name]: [aosp_cf_arm64_only_phone]
[ro.product.product.name]: [aosp_cf_arm64_only_phone]
[ro.product.system_ext.name]: [aosp_cf_arm64_only_phone]
[ro.product.system_ext.model]: [Cuttlefish arm64 phone 64-bit only]
[ro.build.flavor]: [aosp_cf_arm64_only_phone-user]
[ro.build.description]: [aosp_cf_arm64_only_phone-user 17 CP2A.260605.016 15885347 release-keys]
[ro.build.fingerprint]: [Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys]
[ro.product.build.fingerprint]: [generic/aosp_cf_arm64_only_phone/vsoc_arm64_only:17/CP2A.260605.016/15885347:user/release-keys]
[ro.vendor.build.fingerprint]: [Droidloom/droidloom_arm64/droidloom_arm64:17/CP2A.260605.016/eng.logix:user/release-keys]
[ro.product.vendor.brand]: [Droidloom]      [ro.product.vendor.model]: [Droidloom ARM64 cell]
[ro.hardware]: [droidloom]   [ro.boot.hardware]: [droidloom]   [ro.serialno]: [droidloom]
[ro.droidloom.device_name]: [elden]   [sys.droidloom.host_locked]: [1]   [sys.droidloom.credential]: [verified]
[ro.vendor.droidloom.surfaceflinger_direct]: [true]
```

含品牌键合计：`grep -icE 'droidloom|aosp_cf|cuttlefish'` = **68 行**（其中非 `init.svc/ro.boottime/svc_debug` 的「实键」约 25 个；全清单 = `getprop-brand-keys.txt`）。

### 1.3 同一 property area 判据（实测）

```sh
ssh elden-root "ls -i /proc/2226/root/dev/__properties__/property_info /proc/5178/root/dev/__properties__/property_info"
#   307 …/2226/root/dev/__properties__/property_info     307 …/5178/root/dev/__properties__/property_info   ← 同 inode
ssh elden-root "grep -c __properties__ /proc/5178/maps; grep __properties__ /proc/5178/maps | head -1"
#   62
#   ffff6bd7d000-ffff6bd9d000 r--s 00000000 00:54 660  /dev/__properties__/u:object_r:vendor_default_prop:s0   ← r--s 共享映射
```

5178 = `com.android.droidloom.home`（app uid 进程样本）。**同 inode + 同设备号 00:54 + `r--s` 共享映射** ⇒ app 进程读到的属性与 `getprop`（shell）**同一份 trie/area**，不存在「app 看到的是另一套属性」的可能。原始区 strings 命中（`props-strings-brand-hits.txt`，90 行）：`u:object_r:build_prop:s0` 里直接躺着 `aosp_cf_arm64_only_phone`、`Cuttlefish arm64 phone 64-bit only`、`generic/aosp_cf_arm64_only_phone/vsoc_arm64_only:...` 等。

### 1.4 候选判定：**加强**

- AppSealing 用 `__system_property_get/find` 读 `ro.build.fingerprint`/`ro.product.*`/`ro.build.flavor` 是业界通行做法；本 cell 这些键**明文含 cuttlefish 品牌串且 app 可读**（§1.2/1.3）。
- 历史：六键同改实验里属性真被改写时 kill 行为有变化（PM 层副作用），说明属性面**在因果链上**。
- 判据（下一步实验必须满足才算定罪）：只改 `ro.product.name` 单键 → `Root_Detection` 翻 0；改回 → 复发。

## §2 maps 面

### 2.1 静态清点（cell 内含品牌串的 .so）

```sh
ssh elden-root "grep -ral --include='*.so' droidloom /proc/2226/root/{system,vendor,product,system_ext}/lib64"
```

命中 17 件：`vendor/lib64/libdroidloom_{authentication,camera,composer,composer_aidl,denial_ipc,denial_protocol,device_protocol,haptics,minigbm,power,surface_bridge,syncobj,task_control,transport}.dylib.so`、`libdroidloom_selinux_compat.so`，以及 **`system/lib64/libbinder.so`**（串：`DROIDLOOM_CELL`、`u:r:droidloom_unconfined:s0`）、`system/lib64/libinputflinger.so`（`android::DroidloomInput::*` 符号）、`system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`（含 `libdroidloom_selinux_compat.so`/`DROIDLOOM_CELL`）。样例原文 = `so-brand-strings-sample.txt`。

**「谁会被 map 进 app」判据**：app 只 map 自己的 classloader 链 + framework 公共库 + GPU/HAL so。判定式 = app `/proc/<pid>/maps` 里出现路径含 `droidloom` 的行（文本面），或 app 必映射库（libbinder.so）**内容**含品牌串（内存面）。

### 2.2 活进程抓取（launch 抢跑，实测）

方法：`droidloomctl launch com.ProjectMoon.LimbusCompany`（task=140）同时在宿主 root 侧跑 3000 次无 sleep `pidof` 抢跑循环，**loop 0 即命中**（窗口在判定 kill 之前）。抓到两个 pid：

- **414725 = app 主进程**（54 线程，含 `Thread-3` tid 414758、`UnityMain`、Firebase 组）——与 lane H 的判定线程命名完全一致。
- **414740 = fork-only 子进程**（4 线程，全程未 exec，见 §3）。

### 2.3 读数（原文摘录，`limbus-maps-414725.txt` / `limbus-maps-414740.txt`）

```sh
grep -c droidloom limbus-maps-414725.txt   # → 0
grep -c droidloom limbus-maps-414740.txt   # → 0
grep vendor/lib64 limbus-maps-414725.txt | head -3
#   /vendor/lib64/hw/vulkan.freedreno.so   /vendor/lib64/hw/mapper.minigbm.so   /vendor/lib64/egl/...（全部中性名）
grep -c libbinder.so limbus-maps-414725.txt  # → 命中（/system/lib64/libbinder.so，每 app 必映射）
```

### 2.4 候选判定：**削弱（文本口径基本否证）**

- 判定线程活着时它的 `/proc/self/mounts` 视图里 mounts 含品牌串（R1 已否证），而 **maps 文本里没有任何 droidloom 路径**——「maps 文本匹配」与 R1 同命运，且本轮拿到了直接反证。
- 残留：`libbinder.so` 内容串 `DROIDLOOM_CELL` 在**每个 app 的地址空间里可读**；若 AppSealing 做库内容签名扫描可命中。判据 = 在真机指纹全改后仍 kill 才值得回头做内存面；优先级最低。

## §3 子进程面（sched tracepoint，只读 tracing）

### 3.1 采集（tracefs，已清理）

```sh
ssh elden-root 'T=/sys/kernel/tracing; echo 1 > $T/events/sched/sched_process_fork/enable; echo 1 > $T/events/sched/sched_process_exec/enable; echo 1 > $T/tracing_on'
ssh elden 'droidloomctl launch com.ProjectMoon.LimbusCompany'   # task=140
# ~10 s 后停采、关闭使能、清 buffer（输出 TRACE_CLEANED）；app 由 AppSealing 自杀，pidof 最终 no-limbus
```

原始件 = `t57-trace-limbus.txt`（launch 窗口 limbus 相关 fork 46 条）。

### 3.2 读数（原文摘录）

```
n.LimbusCompany-414725 … sched_process_fork: comm=n.LimbusCompany pid=414725 child_pid=414726…414733   # ART 线程组（Jit/HeapTaskDaemon/binder…）
n.LimbusCompany-414725 … sched_process_fork: comm=n.LimbusCompany pid=414725 child_pid=414740          # launch+~0.18 s：fork 子进程
n.LimbusCompany-414740 … sched_process_fork: comm=n.LimbusCompany pid=414740 child_pid=414743          # 子进程又 fork
grep -c sched_process_exec t57-trace-limbus.txt   # → 0
```

线程名单（`limbus-threads-414725.txt`）确认判定线程 **`414758 Thread-3` 在主进程 414725 内**；`limbus-threads-414740.txt` = 子进程 4 线程全名 `n.LimbusCompany`（未 exec ⇒ comm 不变）。

### 3.3 候选判定：**削弱**

- **0 次 execve** ⇒ 「Thread-3 popen/system 拉起 shell（如 `su -c id`、`getprop` 命令行）」**无证据**；黑名单文件探测（lane H）全部由进程内 access/stat 完成，本轮补上了 fork/exec 侧的空集。
- 新事实（记录，不定罪）：app fork 一个不 exec 的守护型子进程 414740，其 maps 无品牌串、uid 同为 10105，形态 = AppSealing 反篡改/看门狗子进程。若要进一步归因需 `sched_process_exit` + ptrace 级手段（本轮禁止）。
- 判据（若要复活该候选）：须证明判定线程 fork 后与子进程有数据交换——当前无任何证据。

## §4 单变量实验设计（本轮不执行）

**前置门（必须先过）**：PM 层 launcher 可解析。命令序列（每步 `timeout -k`，adb 全程 `-s`）：

```sh
# 门 0：基线可解析 + 基线 kill 记录
ssh elden "adb -s 10.177.0.2:5555 shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany"   # 必须 ≥1 行 activity，否则中止
ssh elden "droidloomctl launch com.ProjectMoon.LimbusCompany"  # 记基线 Kill Process / Root_Detection
# 步 1：只改一个键 —— development.rs bind_product_properties 单键实验（ro.product.name）
#   改动 = identity.rs/development.rs 仅 product.name 一处；编 droidloom-supervisor（注意：必须换 /usr/bin/droidloom-supervisor，PITFALLS/R1 报告 §1.2）
#   部署：备份两 bin → 停 cell → install → 起 cell → droidloomctl status = Android is ready
# 门 1：getprop 复核（只此键变化，其余 664 键 diff 为空） + resolve-activity 仍可解析（失败 = 立即回滚，本轮结束）
ssh elden "adb -s 10.177.0.2:5555 shell getprop ro.product.name"          # 预期 droidloom-test 之类新值
ssh elden "adb -s 10.177.0.2:5555 shell cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany"
# 步 2：判据 launch ×1
ssh elden "adb -s 10.177.0.2:5555 logcat -c"
ssh elden "droidloomctl launch com.ProjectMoon.LimbusCompany"
sleep 65; ssh elden "adb -s 10.177.0.2:5555 logcat -d | grep -c 'Kill Process'"        # 判据 A
ssh elden "adb -s 10.177.0.2:5555 shell pidof com.ProjectMoon.LimbusCompany"           # 判据 B（>60s 存活）
# 判据 C：新 .hkr —— Root_Detection 无/翻 0（取证面：/data/user/0/.../.hkr 或 reports_info 副本）
# 步 3：阴性对照（同改法改一个「无效键」如 ro.product.system_ext.model，或直接以改前基线为阴性）—— 阴性必须仍 kill
# 步 4：回滚 supervisor（备份 sha256 逐字节复核）+ resolve-activity 复解析 + 复跑一次确认环境未坏
```

**判据汇总**：阳性 = `Kill Process`=0 ∧ pidof 存活 >60 s ∧ 新 `.hkr` 无 `Root_Detection`/`ErrCode 20059`；阴性 = 阳性三项任一不满足且阴性对照仍 kill。矩阵：先 `ro.product.name` 单键；若阴性 → 下一键 `ro.build.fingerprint`（再下 `ro.build.flavor`）；每键独立走门 0–4。**下一步只做一条**：只做 `ro.product.name` 单键实验（含门 0/门 1 与回滚），其余键与 libbinder 内存面全部押后；**若三键全阴性 → 属性面整体否证，剩余唯一候选 = libbinder 内存内容面（低优先）。**

## §5 残留与不确定性

- trace 件仅覆盖 launch 后 ~1 s（buffer/窗口小），exec 空集的置信 = 「窗口内」；AppSealing 第二代（+3.25 s）未覆盖——但第一代即出 `hackingDetectedTimeFromLaunch≈87 ms`，判据在窗口内。
- 414740 守护子进程的用途未定罪（只读手段到此为止）。
- 属性面候选「加强」仍是**相关证据**，不是定罪；定罪只能靠 §4 实验。
- 本轮 launch ×1 属只读取证动作（与 lane H/R0 同口径），app 自行写 `/data` 的 `.hkr` 非 agent 写盘。

## §6 证据件清单（out/limbus-t57-20261205/）

| 件 | 内容 |
|---|---|
| `getprop-full.txt` / `getprop-brand-keys.txt` | cell getprop 全量 665 键 / 品牌键 68 行 |
| `props/` + `props-2226.tgz` | `/dev/__properties__` 原始区 381 件（property_info/properties_serial/各 context area） |
| `props-strings-brand-hits.txt` | 原始区 strings 品牌命中 90 行（build_prop area 内明文 aosp_cf/cuttlefish） |
| `props-dir-ls.txt` / `maps-home-app.txt` | 属性目录列举 / app 同 area 判据（同 inode 307 + r--s 映射） |
| `so-brand-strings-sample.txt` | 含品牌串 .so 清点样例（libbinder DROIDLOOM_CELL 等） |
| `limbus-maps-414725/414740.txt`、`limbus-threads-*`、`limbus-status-*`、`limbus-tasks-*` | 活进程 maps/线程/状态（≥2 件 kprobe/trace 原始日志之一面 + 抢跑抓取） |
| `t57-trace-limbus.txt` | sched_process_fork/exec tracepoint 原始日志 |
