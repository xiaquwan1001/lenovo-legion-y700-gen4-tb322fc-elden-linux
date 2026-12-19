# Limbus 线下一步：SELinux enforcing 单变量 —— 结论 = 本栈上不可行，无宿主侧开关（2026-11-29）

> 任务 = T57 的下一动作：把 cell 从 permissive/Disabled 切到 enforcing，看 `Root_Detection` 是否还 =1。
> **结果：实验未执行。** 步骤 2（找开关，只读）阶段即判死：**没有宿主侧开关**，且本栈三个层面都堵死了 enforcing，不是「找不到入口」而是「这条路在本设备上不存在」。按任务边界（找不到开关就停下写清楚、不要瞎试），不做任何改动。

## 1. 实验前基线（只读取证，未改任何东西）

| 项 | 实测值 | 命令 |
|---|---|---|
| cell 状态 | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready` | `droidloomctl status` |
| droidloomd | 存在（`ps -eo comm \| grep -cx droidloomd` = 1） | 同上 |
| `systemctl --failed` | 空 | `systemctl --failed --no-legend` |
| `ro.boot.selinux`（cell 内） | `permissive` | `adb shell getprop ro.boot.selinux` |
| `getenforce`（cell 内） | `Disabled` | `adb shell getenforce` |
| `/sys/fs/selinux` | 不存在 | `ls /sys/fs/selinux` |
| 宿主内核 | `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty` | `.hkr` KERNEL_VER 字段 |
| 最近一份 `.hkr`（2026-11-29AM052935.hkr，770 B） | **`Root_Detection$%^1`、`ErrCode$%^20059`、`Emulator_Detection$%^`（空）、msg="[20059] Launching the App on rooting device is not allowed."** | `strings <.hkr>` |
| 既有报告 | `archive/20261219-reports-old/limbus-appsealing-20261129.md` §9、`archive/20261219-reports-old/limbus-logo-exit-20261129.md`、`archive/20261219-reports-old/limbus-prop-experiment-20261129.md` | 只读 |

## 2. 开关定位（只读，三层判死）

### 2.1 宿主侧无开关
- `droidloomctl --help` 全部动词（install/backup/restore/update/start/stop/restart/status/wait/logs/crashes/launch/applications/dpi/gpu/window-mode）**无任何 selinux/permissive 相关项**。
- `/etc/droidloom/cell.json` 全键核对：只有 `android_file_overrides`/`android_init`/`data_dir`/`graphics_backend`/`host_uid`/`image_dir`/`render_node` 等，**无 selinux 键**。
- droidloom 源码 `build/droidloom-54-src/runtime/droidloom-supervisor/src/development.rs`：
  - `bind_boot_parameters()`（:2161–2185）把 `androidboot.selinux=permissive ` 写进 **`concat!` 常量串**（:2170），无配置项、无环境变量分支；全 supervisor 源码树 `selinux` 运行时命中只有 compat shim 装载逻辑（:48–54, :878–890, :1023）。
  - 即：**写死在 `droidloom-supervisor` 二进制里**。设备上实测确认：
    `strings /usr/bin/droidloom-supervisor | grep -o 'androidboot.selinux=[a-z]*'` → **唯一命中 `androidboot.selinux=permissive`**（无 enforcing 备选串）。

### 2.2 就算改了 cmdline，Android init 也起不来 enforcing
- cell 是宿主命名空间容器（bind-mount + 子 uid），SELinux enforcing 需要宿主内核有 selinuxfs 与 LSM 挂钩。实测在机内核 vk189：
  `zcat /proc/config.gz | grep -E '^CONFIG_SECURITY_SELINUX|^CONFIG_LSM'` →
  `CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,ipe,bpf"`，**无 selinux**；`grep -c CONFIG_SECURITY_SELINUX=y` = **0**。`/sys/fs/selinux` 不存在。
- 即 cmdline 传 `androidboot.selinux=enforcing` 后，init 挂载 selinuxfs / 加载策略会直接失败 → 这正是任务步骤 5 预期的「cell 起不来」，且不是可回滚的小风险，是必然失败。

### 2.3 droidloom 的 SELinux 面 = 兼容垫片，按设计返回「未启用」
- `build/droidloom-54-src/android/selinux-compat/selinux_compat.c`：
  `int is_selinux_enabled(void) { return 0; }`、`int security_getenforce(void) { return 0; }`（:63,:65）。
- 该 shim 以 `libdroidloom_selinux_compat.so` 经 cell.json override 进 vendor 并 LD_PRELOAD（development.rs:51, :1023）。即 **enforcing 在 droidloom 架构里本来就不是目标态**；`getenforce=Disabled` 是设计产物，不是漏配。

**结论**：无宿主侧开关；要碰 enforcing 需要 ①重编宿主内核加 `CONFIG_SECURITY_SELINUX`（违反「不要碰内核」边界），②重编 supervisor 改常量串，③准备完整 SELinux policy。三件都是独立立项级工作，且 ①与 G1 主线内核口径冲突。

## 3. 单变量实验：**未执行**
判据 A/B/C 未采集（无改动即无可对照的实验态）。基线 `.hkr` 判据现值：A = 死前出现 `Kill Process [20059]`、C = `Root_Detection=1`（见 §1）。

## 4. 回滚证据
**无需回滚**：本轮对设备只做了只读取证（status/getprop/getenforce/strings/find），`/root/` 下无备份目录（无改动即无备份）；报告写完后复跑 `droidloomctl status` = `Android is ready`、`systemctl --failed` 空（见 §6）。

## 5. 下一步建议（≤3 条，带判据）
1. **放弃 SELinux 这条嫌疑线，转 171 条宿主 bind-mount 单变量**（T57 剩余嫌疑的另一半）：在 supervisor 侧裁剪 file overrides 至最小集，判据 = launch 后 0 条 `E AppSealing: Kill Process [20059]`、`.hkr` `Root_Detection` 变空；前置门 = `resolve-activity` 可解析（沿用 `archive/20261219-reports-old/limbus-prop-experiment-20261129.md` 的教训）。
2. **逆向定 AppSealing 的 root 判据原语**：`libcovault-appsec.so` 明文无 getenforce（见 `limbus-logo-exit-20261129.md` §SELinux 行），说明 root 判据不走 SELinux API —— 用 frida/strace 抓它 `access/stat/open` 的目标路径清单，判据 = 列出全部被探测路径并与 cell 现值逐条对照。
3. **若仍要 enforcing**：只能立项「vk 内核加 `CONFIG_SECURITY_SELINUX` + droidloom-supervisor cmdline 改造 + policy 供给」三件套（上游化口径，`TASKS/README.md` §7 流程），不建议为本一个游戏单独立项；判据 = 内核 `zcat /proc/config.gz` 出现 `CONFIG_SECURITY_SELINUX=y` 且 cell 内 `getenforce=Enforcing` 后再谈游戏。

## 6. 可复跑断言（实跑贴输出）

```sh
# 1) ssh 一条：基线与无改动现状
timeout -k 5 20 ssh elden-root 'droidloomctl status; adb shell getenforce; zcat /proc/config.gz | grep -E "^CONFIG_LSM="; systemctl --failed --no-legend'
```
输出：
```
cell u1001 is running from /etc/droidloom/cell.json; Android is ready
Disabled
CONFIG_LSM="landlock,lockdown,yama,loadpin,safesetid,ipe,bpf"
（空 = --failed 为空）
```

```sh
# 2) logcat 一条：AppSealing kill 现况（本轮未 launch，应为 0 条新记录）
timeout -k 5 20 ssh elden-root 'droidloomctl logs com.ProjectMoon.LimbusCompany | grep -c "E AppSealing: Kill Process"'
```
输出：`0`

```sh
# 3) getenforce 一条 + 开关判死证据
timeout -k 5 20 ssh elden-root 'adb shell getenforce; strings /usr/bin/droidloom-supervisor | grep -o "androidboot.selinux=[a-z]*" | sort -u'
```
输出：
```
Disabled
androidboot.selinux=permissive
```

## 7. 边界遵守
不外发、不改 image、不改内核、不改 vk/任务台账；唯一新文件 = 本报告。
