# LANE d — limbus 反作弊启动调查（researcher，设备只读）

> 账 = `.pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/`。判据 = `PLAN.md` §2 lane d + `gate.sh --lane d`。
> 必读：`TASKS/next/T57.md`（全文）、`archive/20261219-reports-old/t57-r1-mounts-20261130.md`、`archive/20261219-reports-old/limbus-syscall-20261129.md`、`archive/20261219-reports-old/t57-mounts-next-experiment-20261130.md`。

## 已否证的（不要重做）
模拟器检测、`ro.debuggable`、release-keys、`/dev/goldfish*`、`/dev/qemu_pipe`、USB 调试、调试器 hook、`/data/adb`、SELinux（宿主内核无 `CONFIG_SECURITY_SELINUX`，`is_selinux_enabled` 恒 0）、**mounts 文本（R1 阴性，`grep -c droidloom` 92→31 仍 20059）**。

## 本轮只做「启动调查」= 只读取证三件 + 单变量实验设计
1. **属性面（bionic，syscall 不可见）**：cell 内读 `/dev/__properties__` 原始区（`strings` + 偏移表）与 `getprop` 全量；列出含 `droidloom`/`aosp_cf`/`cuttlefish` 字样的键与值；判定 app 进程与 `getprop` 是否同一 property area（同源判据 = 同一 `/dev/__properties__` inode/mount + 同一 trie 偏移）。
2. **maps 面**：静态清点 cell 内 app 依赖链上的 `.so` 里含品牌串的库（`grep -al droidloom`），给「谁会被 map 进 app」的判据；能抓到活进程 `/proc/<pid>/maps` 就抓（判定窗口 80–130 ms，可以循环抢占），抓不到就写明为什么（并给下次需要的钩子）。
3. **子进程面**：只读 tracing（debugfs kprobe，`sched_process_fork`/`execve`/`do_execveat_common`）归因到 app pid，判「判定线程有没有 fork/popen 子进程」。
4. **单变量实验设计**：先只改 `ro.product.name` 一个键；**前置门 = `resolve-activity` 能解析 limbus launcher**（上次六键同改导致 PM 层不可解析，副作用必须先修）；判据 = `.hkr` `Root_Detection` 翻 0 ∧ 存活 >60 s ∧ 阴性对照（无关键）仍 kill。矩阵与判据写成可执行步骤（命令序列），**本轮不执行**。

## 硬线
- **零写盘**：不写分区、不 `pm clear`、不重装、不改 cell root；debugfs 临时位用完写回（`echo 0 > …/dynamic_debug/control` 或重启自然恢复）。
- 入口：`ssh elden`（`root@192.168.7.1`）→ `adb -s <serial>`；**adb 一律带 `-s`**；`adb devices` 里的 `MDX5T…` = P40pro 他人机，**禁碰**。
- 设备锁：开工先 `bash scripts/device-job.sh`（或按脚本 `--help` 的用法整笔持锁），报告写明锁的时间窗与释放；设备侧查进程用 `ps -eo comm | grep -cx`。
- 不改 `TASKS/**`/`INDEX.md`；不 commit。

## 产出
- `out/limbus-t57-20261205/`：getprop 全量、`/dev/__properties__` strings、maps/so 清点、kprobe 原始日志（≥2 件）。
- `reports/limbus-t57-next-20261205.md`：三件读数（命令 + 原文摘录）、每条候选「削弱/加强 + 判据」、单条下一步。

## 验收
`bash .pi/plans/2026-12-05-第十八轮-精简-文档核实-ATL-与-limbus/gate.sh --lane d` → rc=0（报告 ≥2000 B、≥3 行真实 `[key]: [value]`、含设备入口命令、证据件 ≥2、明确「下一步只做一条」）。
