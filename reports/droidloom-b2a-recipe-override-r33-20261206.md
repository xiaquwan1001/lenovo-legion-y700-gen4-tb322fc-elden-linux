# 第三十三轮：b2a 的根因是「升级不合并 recipe 的覆盖项」，b2b 的因果被判伪

- 轮次：2026-12-06 第三十三轮（设备取证 + 机制自证；承接第三十二轮 `reports/droidloom-b1-composer3-hal-symbol-break-20261206.md` §5「未闭合项」）
- 工具（本轮入仓）：`scripts/droidloom-cell-override.sh`（`--dry-run` / `--diff-recipe` / `--apply` / `--rollback` / `--status` / `--selftest`）
- 产物：`out/droidloom-r33-20261206/`（`exp-b2a-mechanism-55.log`、`exp2-positive-negative.log`、`recipe-vs-device.txt`、`restart55-vold-check*.log`）
- 设备终态：`release=55`、`cell.json` md5 `2fe597f2a811a5a06c6ae09e673565cf`（= 本轮开工时）、`runtime/lib64` 20 件、`Android is ready`、`systemctl --failed=0`、`boot_id` 未变（全程无主机重启）

## 0. 结论行

1. **b2a 不是上游缺件，是我们升级路径的数据缺口**：droidloom **61 的发布包 recipe 自带** `lib64/libgui.so -> /system/lib64/libgui.so`（`packaging/cell-spec-arm64.json:171-172`，x86_64 版同）。
   设备 `/etc/droidloom/cell.json` 是 2026-12-02 由**当时那版** recipe 生成的；我们的 6 个 `droidloom-*-upgrade.sh` 只 `cp` 文件 + 换 `package.json`，**从不重新生成/合并 `cell.json`** ⇒ 新版本 recipe 里新增的覆盖项**永远装不上**。
   现查差异 = **2 条**：`bin/installd`、`lib64/libgui.so`（§1.2）。⇒ 61 档 `surfaceflinger` 解析不到 `writeLaneGrant` 是这条漏项的直接后果。
2. **机制在 55 态已零风险自证**：把 61 的 `libgui.so` 放进 55 的 `runtime/lib64`（x9 已证无害）+ 加一条覆盖项 ⇒ cell 内 `/system/lib64/libgui.so` 与源件 **sha256 完全一致**（`5045d33d…`）、`writeLaneGrant` 定义数 1、cell 正常 ready、`surfaceflinger/composer3/zygote64` 都在；回滚后 `cell.json` md5 复原、`boot_id` 未变（§2）。⇒ 这条通路（`android_file_overrides`）是可用且可回滚的。
3. **b2b 的因果被判伪**：`vold: Failed to open default fstab` / `Error getting bootctrl v1.0` / `init: Service vold has 'reboot_on_failure' … shutting down system` **三行在 55 健康态的每次 cell 启动都会出现**（本轮 14:21:06 实测，随意重跑一次即可复现）；其后果是 **cell 级 init re-exec**（紧接着 `init second stage started!`），不是主机重启。
   14:00:10 那次主机重启在 boot −1 末尾**没有任何 shutdown/panic 标记**（abrupt），与这三行没有可证的因果链（§3）。

## 1. b2a 根因：recipe 有、cell.json 没有

### 1.1 机制（代码面，61 源码）

`droidloom-supervisor` 在 cell 启动、`pivot_root` **之前**逐条把覆盖项做「只读可执行文件 bind」：

| 位置 | 作用 |
|---|---|
| `runtime/droidloom-supervisor/src/development.rs:188` | 启动前校验：每条 `source` 必须是存在且可执行的**普通文件** |
| `development.rs:831` | 逐条 `bind_mount_read_only_executable(source, target)` |
| `development.rs:1156` | 该函数本体 |
| `development.rs:861` | 目标必须是 base 分区里**已存在**的普通文件/目录（`is not an existing Android partition`） |
| `runtime/droidloom-supervisor/src/linux_plan.rs:529` | 同语义的 `LinuxOperation` 形态（`MountKind::FileBind`） |

⇒ 修 b2a 只需一条**数据**（`cell.json` 里多一条），不需要改 Android 分区、不需要改代码。

### 1.2 现查差异（recipe vs 设备 cell.json）

`out/droidloom-r33-20261206/recipe-vs-device.txt`（61 的 `packaging/cell-spec-arm64.json` vs 设备 `/etc/droidloom/cell.json`）：

```
device entries: 51  61-recipe entries: 53

== 61 recipe 有、设备 cell.json 没有（升级漏项）:
  + /usr/lib/droidloom/current/bin/installd -> /system/bin/installd
  + /usr/lib/droidloom/current/lib64/libgui.so -> /system/lib64/libgui.so
```

### 1.3 为什么之前没人发现

- 覆盖项缺失的表现是**加载期**失败：`F linker: CANNOT LINK EXECUTABLE "/system/bin/surfaceflinger": cannot locate symbol …writeLaneGrant…`，每 5 s 一条；而 user journal 里没有对应错误行 ⇒ 看起来像「静默停」。
- 55 的 recipe **没有**这条（55 的 `runtime/lib64` 里没有 `libgui.so`），所以 55 一直健康；只有升到 61 才暴露。
- `droidloom-package-support` 的 `setup` 会**保留**用户态字段并**按新 recipe 重算** `android_file_overrides`（`runtime/droidloom-package-support/src/main.rs` 的 `configuration(recipe, Some(&previous), …)` 测试：`previous["android_file_overrides"] = []` 后仍应非空），但设备上 `setup` 从未重跑（`/etc/droidloom/package-state.json` 记 `release 54` 而在役 55，见第三十一轮旁证）。

## 2. 55 态机制自证（零风险，可回滚）

脚本：`out/droidloom-r33-20261206/exp-b2a-mechanism-55.sh`（设备侧跑），日志 `exp-b2a-mechanism-55.log`。

| 步 | 读数 |
|---|---|
| 基线 | `cell.json` md5 `2fe597f2…`、51 条、`runtime/lib64` 无 `libgui.so`、`boot_id 17ddc855-…` |
| 放入 61 libgui | `runtime/lib64/libgui.so` = 1947560 B，`writeLaneGrant` 定义数 **1** |
| `--dry-run` | **PASS**（源件定义符号 / 目标在 base 分区 / base 目标件缺该符号 / 无冲突） |
| `--apply` | 备份 `droidloom-celljson-20261206T062501Z.json` → `INSERTED` → 重启 cell |
| 独立复核 | `/proc/33254/root/system/lib64/libgui.so` sha256 = **`5045d33d120cc8f8b8515c06e028a776de34514b18e25c2e0f1bd54c2620ec1a`** = 源件；`writeLaneGrant` 定义数 **1**；`status` = `Android is ready` |
| 回滚 | `cell.json` md5 复原为 `2fe597f2…`、`libgui.so` 从 `runtime/lib64` 删除、`boot_id` 未变、`Android is ready`、`failed units=0` |

⇒ **覆盖项确实把件绑进了 cell 的 `/system/lib64`**（不是「写进只读分区」，也不是「改了宿主件」）。
本轮**没有**在 61 档验证 surfaceflinger 是否因此加载成功（纪律：61 档留到下一轮做，见 §5）。

## 3. b2b 判伪：那三行是每次 cell 启动的常态

### 3.1 55 健康态重跑（2026-12-06 14:21:06）

对 55 态做一次受控 `systemctl --user restart droidloom.service`，系统 journal 原文：

```
14:21:06 init: Service vold has 'reboot_on_failure' option and failed, shutting down system.
14:21:06 init: init second stage started!
14:21:07 vold: Failed to open default fstab: No such file or directory
14:21:07 vold: Error reading configuration... continuing anyways: No such file or directory
14:21:07 vold: Error getting bootctrl v1.0 module.
```

随后 `droidloomctl status` = `Android is ready`，`boot_id` 不变、`uptime` 不归零。
⇒ `reboot_on_failure` 在这里的语义是 **Android init 关掉 cell 并 re-exec**（第二次 stage 启动），**不是主机重启**。

### 3.2 逐 boot 计数（同一台机）

| boot | `Failed to open default fstab` | `reboot_on_failure` | `init second stage started` | 主机 kernel boot |
|---|---|---|---|---|
| 0（现役 55，健康） | 2 | **0** | 2 | 1 |
| −1（含 61 档实验） | 47 | **33** | 47 | 1 |
| −2（12-05） | 47 | 42 | 35 | 1 |
| −3 | 1 | 1 | 1 | 1 |

⇒ 这两个计数在**健康与非健康 boot 里都很大**，不能区分 61 档；把它当「61 独有死因」是判据宽度问题。

### 3.3 14:00:10 的主机重启仍无解释

`journalctl -b -1` 末尾（14:02:22–14:02:31，时钟在重启前不准，故与 boot 0 起点重叠）**没有** `systemd-shutdown` / `Reached target Shutdown` / `kernel panic` / `thermal` 标记，属 abruptly 断电类。
⇒ b2b 的下一步不是「修 vold 的 fstab」，而是**先给 61 档加死的观测**（pstore/ramoops、串口或 `pstore` 落盘、升级脚本记录 boot_id 序列），再谈成因；若复现仍无 shutdown 标记，按 `~/hw-stability/AGENTS.md` 走硬件面 = 与 61 无关。

## 4. 工具：`scripts/droidloom-cell-override.sh`

| 模式 | 行为 |
|---|---|
| `--dry-run`（默认） | 零写入：cell.json 合法性/条目数、源件存在+可执行+定义符号、base 目标件存在且当前缺符号、target 是否已被别的源件占用、（给了 `--from-recipe` 时）recipe 漏项清单 |
| `--diff-recipe F` | 只读：发布包 `cell-spec-*.json` vs 设备 cell.json 的漏项，`0`=无差异 `1`=有漏项 |
| `--apply` | 备份 `cell.json` → 注入/合并 → 重启 cell → **就绪判据** → 取证；未就绪/超时/**`boot_id` 变化（主机重启）** ⇒ 自动恢复 `cell.json` 并重启复验 |
| `--apply --from-recipe F` | 同上，但按 recipe **合并全部漏项**（升级路径的正解；61 档用这个） |
| `--rollback` | 用最近备份恢复并重启复验 |
| `--status` | 只读：条目/目标占用/备份清单/boot_id/cell init pid |
| `--selftest` | 零设备、纯夹具：插入幂等、同 target 冲突默认拒绝（`--replace` 才换）、还原逐字节一致、坏 JSON 不写坏、recipe 漏项/合并/幂等 |

三态退出码 `0 PASS / 1 FAIL / 3 SKIP`。

**正/负两路自证**（`out/droidloom-r33-20261206/exp4-final-pair.log`，同一台机、全程 `boot_id` 未变）：

| 路 | 条件 | 结果 |
|---|---|---|
| D 正路 | 默认 300 s 窗口 + 覆盖项 | `apply rc=0`；`ready: 新 cell init pid=66323（旧 61169）+ adb sys.boot_completed=1`（10 s）；`writeLaneGrant` 定义数 1；`surfaceflinger/composer3/zygote64` 各 1；随后 `--rollback rc=0`，`cell.json` md5 回到基线 |
| E 负路（阴性控制） | `READY_TIMEOUT_S=5`（< 真实重启耗时） | `apply rc=1`；日志有 `回滚：恢复 /root/droidloom-celljson-20261206T063930Z.json`；**`cell.json` md5 自回基线**；10 s 后 `adb sys.boot_completed=1`；`failed units=0` |

**过程诚实记录**：E 的前两次尝试（`exp2`/`exp3`）没成立 —— 当时的就绪判据（`droidloomctl status`）在重启后 **1 s** 就假绿，
所以「强制超时」根本没触发，`exp3` 还留下了带覆盖项的 `cell.json`（已按备份恢复，md5 对回 `2fe597f2…`）。
这正是下面两条判据修正的由来。
**就绪判据（本轮修正两次）**：本机 release 55 的**用户单元 journal 里根本没有 `Android is ready` 这行**（一次完整重启只有 `started cell u1001` / `Android connected` 等），`droidloom-*-upgrade.sh` 用的那条 journal 主信号在本机等于恒假；改认 `droidloomctl status` 之后又发现它在重启后 **1 s** 就假绿（`exp3` 实测）。最终判据 =「**cell init pid 变化** + **地面真相 `adb -s 10.177.0.2:5555 shell getprop sys.boot_completed` = 1**」，status 只作 WARN 读数；无 adb 时才退化到 status（并记 WARN）。
**进程判据（本轮修正）**：`ps -eo comm` 只有 15 字符，`android.hardware.graphics.composer3-service.droidloom` 永远匹配不上 ⇒ 改按 `/proc/<pid>/cmdline` 前缀计数（顺带避免 `ps | grep` 自匹配）。

## 5. 下一轮第一件事

1. ~~把「合并 recipe 覆盖项」接进升级路径~~ **本轮已落**：`droidloom-61-upgrade.sh` 的 `--apply` 在 `install_new` 之后、
   `start_all` 之前调用 `merge_cell_overrides()`（= `droidloom-cell-override.sh --merge-recipe <recipe>`，带备份、不重启、幂等）；
   静态门 = `scripts/doctor/48-cell-overrides.sh`（doctor §48：接线 + 定义/调用都在 + 工具接口 + `--selftest` + 反作弊摘调用必须判红），
   61 脚本自检 11/11（新增 `cell_override_merge` 用例）。
   仍要做：recipe 物料要进物料清单 —— image 树里没有（`find` 已确认），要从源码树 `build/droidloom-61-src/packaging/cell-spec-arm64.json` 拷到 `/tmp/droidloom-61/`；缺件只 WARN（由「cell 起不来 → 自动回滚」兜住）。
2. **61 档首跑**（有守卫）：先 `--diff-recipe` 确认漏项 = 0，再 `droidloom-61-upgrade.sh --apply`；由于 b2b 未定因，进 61 前先让 `boot_id` 守卫在位（本工具 `--apply` 自带），并把 `pstore`/串口落盘接上，避免又一次「重启后什么都没留下」。
3. b2a 关单判据（机器可读）：61 档 `--apply` 后 ① `dmesg` 无 `'surfaceflinger' exited 4 times before boot completed`；② `logcat -b crash` 无 `CANNOT LINK EXECUTABLE "/system/bin/surfaceflinger"`；③ `count_proc surfaceflinger` = 1、`count_proc …composer3-service.droidloom` = 1；④ `droidloomctl status` = `Android is ready`。

## 6. 未闭合项

- **61 档未验**：本轮只证机制（55 态），没碰 61。
- **b2b 成因空**：三行日志判伪后，14:00:10 的主机重启仍无证据（缺 shutdown 标记），需 pstore/串口或硬件面取证。
- **`bin/installd` 漏项**：同一机制、尚未评估影响（61 的 `installd` 是覆盖件；55 的 `system/bin/installd` 是 base 分区原厂件，功能面未核）。
- **`droidloom-package-helper setup` 从未重跑**（`package-state.json` 记 54 而在役 55）：本轮的 `--from-recipe` 是绕开 setup 的最小修法；要不要在升级末尾恢复「跑 setup」属于产品决策，未定。
