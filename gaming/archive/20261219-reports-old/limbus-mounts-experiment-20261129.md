# Limbus mounts 假说判决实验（2026-11-29，lane I2 重派版）

工单约束：不碰 tracefs/kprobe/trace_pipe、不 pkill -f、ssh 一律 `timeout -k 5 60` 包裹（launch/strace 单独放宽，见各命令原文）。
**结果先行：步骤 2A 不可行 → 走 2B，假说判为「不可由宿主 bind 注入直接判决」，但拿到 ns 创建机制的确凿证据（见结论）。**

## 步骤 1：ns 关系证据（只读，已先行落日志）

```
$ readlink /proc/<pid>/ns/mnt
459  init              mnt:[4026531832]   # 宿主 init
1852 init              mnt:[4026533842]   # cell init
1917 init              mnt:[4026533842]   # cell 第二 init（等效，未单列）
1733 droidloomd        mnt:[4026531832]   # 宿主侧
1851 droidloom-appli   mnt:[4026531832]
1878 droidloomctl      mnt:[4026531832]

launch#1 (droidloomctl launch com.ProjectMoon.LimbusCompany) 后：
29065 n.LimbusCompany mnt:[4026533537]
29083 n.LimbusCompany mnt:[4026533537]
```

- 宿主 = 4026531832、cell init = 4026533842、app = 4026533537，**三者互不相同**。
- launch#2/#3 后 app ns inode 均不同且旧 inode 随进程消失（`/proc/29065` ENOENT）→ **app 每次 launch 新建 mnt ns ⇒ 分支 2B**。
- mounts 计数实测：宿主视角 `grep -c droidloom /proc/self/mounts` = **2**；cell init 视角 `grep -c droidloom /proc/1852/mounts` = **92**（工单预估 172 为宿主视角历史值，本次 cell 内实测 92）。

## 步骤 2B：可行性判定（不做 50 ms nsenter bind）

### 2B-1 strace 判据（宿主侧 strace，不碰 tracefs）

先排 droidloomctl 自身与宿主侧常驻进程（均 **0 命中**）：

```
$ timeout -k 10 250 strace -f -qq -e trace=unshare,clone,clone3,setns,mount,mount_setattr,openat \
    -o /tmp/limbus-strace.txt droidloomctl launch com.ProjectMoon.LimbusCompany
launched com.ProjectMoon.LimbusCompany
$ grep -cE "unshare|setns" /tmp/limbus-strace.txt   → 0
```

对 droidloomd(1733)、cell init(1852)、1917、1851、1735 逐个 `strace -f -p ... -e trace=unshare,clone,clone3,setns,mount,pivot_root` 同样 **0 行**（strace attach 本身可用：对 1733 试挂 5 s 有正常 ppoll 输出）。

最终命中：**zygote（app_process64，宿主可见 pid 2270，comm=`main`，所有 cell app 的父）**：

```
$ (timeout -k 5 60 strace -f -qq -e trace=unshare,clone,clone3,setns,mount,pivot_root -p 2270 -o /tmp/d7.txt &)
$ timeout -k 10 40 droidloomctl launch com.ProjectMoon.LimbusCompany   # 等待结束
$ head /tmp/d7.txt
74342 unshare(CLONE_NEWNS)              = 0
74342 mount("/mnt/user/0", "/storage", NULL, MS_BIND|MS_REC, NULL) = 0
74342 mount("tmpfs", "/data/data", "tmpfs", MS_NOSUID|MS_NODEV|MS_NOEXEC, "uid=0,gid=0,mode=0751") = 0
74342 mount("tmpfs", "/data/user", ...) = 0
74342 mount("tmpfs", "/data/user_de", ...) = 0
74342 mount("/data_mirror/data_de/null/0/com.ProjectMoon.LimbusCompany", "/data/user_de/0/com.ProjectMoon.LimbusCompany", NULL, MS_BIND|MS_REC, NULL) = 0
74342 mount("/data_mirror/data_ce/null/0/com.ProjectMoon.LimbusCompany", "/data/data/com.ProjectMoon.LimbusCompany", NULL, MS_BIND|MS_REC, NULL) = 0
...（tmpfs /data/misc/profiles/{cur,ref} + 两条 bind，全部成功）
```

**判据成立：droidloom 在 launch 时把 mnt ns 的创建完全交给 AOSP zygote 的 per-app specialization（`unshare(CLONE_NEWNS)` 在 zygote fork 出的子进程 74342 里、fork 之后才发生）**。宿主侧 droidloomd/ctl 全程无 unshare/setns/mount。

### 2B-2 droidloom 源码最小改动点（`build/droidloom-54-src/`）

- `runtime/droidloom-supervisor/src/development.rs:1366`：已有 `libc::setns(namespace.as_raw_fd(), libc::CLONE_NEWNS)` 先例（droidloomd 具备进入任意进程 mnt ns 的机制与权限）。
- `runtime/droidloom-supervisor/src/development.rs`（另含 unshare(8) 拉起 netns 的封装）；`grep unshare` 其余命中为 gpu-server/manual.rs、cpu_placement.rs、storage_migration.rs，均与 app mnt ns 无关。
- `android/aosp-patches/` 是 droidloom 对 AOSP 的 patch 通道（如 `0008-vold-preserve-shared-storage-submounts.patch`），无现成 zygote ns patch。
- app ns 内的 mounts 内容 = cell root（supervisor 挂的 92 条 droidloom bind）+ zygote per-app 覆盖，**droidloom 自己的代码不生成 app 的 mounts 文本**。

### 判决结论

**假说「判定线程读 mounts 看见 droidloom 条目 → Root_Detection」本轮不可由宿主侧 bind 实验直接判决**，原因：
1. app mnt ns 每次 launch 由 zygote fork 后 `unshare(CLONE_NEWNS)` 新建（strace 证据如上），宿主在 launch 前没有任何可注入的既有 ns；
2. 判定线程在 launch 后 ~0.10 s 读 `/proc/self/mounts`（`archive/20261219-reports-old/limbus-syscall-20261129.md`），而 unshare 发生在 zygote specialization 期间、app 主线程启动之前——宿主要在 unshare 之后、+100 ms 之内进 ns 完成 bind，窗口不可靠（2B 明令不做）。

**要控制 app 的 mounts 视图，只能改 droidloom 侧**，最小改动点（二选一）：
- **A（推荐，纯 droidloom）**：droidloomd 加一个 spawn-watch hook：监听目标 uid 10105 / 包名的新 pid，复用 `development.rs:1366` 的 setns 进其 mnt ns，把过滤版 mounts 文件 bind 到该 ns 内 `/proc/self/mounts`，随后即可跑原 2A 判决实验（过滤条件沿用工单：删 `droidloom`/`libdroidloom`/`/usr/lib/droidloom`/`/home/xuqianhui1001` 行）。
- **B（AOSP patch）**：经 `android/aosp-patches/` 给 zygote specialization 加过滤逻辑——改动面大、要重打 AOSP，不推荐做单点实验。

## 对照数据（2B 轮次下基线不变）

- 本轮多次 launch（含 strace 下那次）最新 `.hkr`：
  `…/.sealing_reports/com_ProjectMoon_LimbusCompany/2026-11-29AM084840.hkr`：
  `Root_Detection=1`、`ErrCode=20059`、`msg=[20059] Launching the App on rooting device is not allowed.…`、
  `hackingDetectedTimeFromLaunch=132`、`KERNEL_VER=7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty` —— 与历史 23/23=1 基线一致。
- 进程结局：`droidloomctl crashes com.ProjectMoon.LimbusCompany` → `reason=2 (SIGNALED) status=14`（SIGALRM 自杀关闭，符合 20059 行为；strace 里同样看到 `SIGCHLD … si_status=SIGALRM`）。`droidloomctl logs | grep -c 20059` = 0（该码不走 logcat）。
- cell 全程 `Android is ready`；`/data/local/tmp/mounts.*` 未创建（2B 未到 bind 步），设备 `/tmp` 的 strace 产物已全部删除，仅余父代理既有文件（`/tmp/limbus-open-raw.txt` 等，未动）。

## 可复跑命令（实跑输出见上文）

1. **ns 判定**：`readlink /proc/459/ns/mnt /proc/1852/ns/mnt` + launch 后 `readlink /proc/<app_pid>/ns/mnt`（三方互异）。
2. **mounts 计数**：宿主 `grep -c droidloom /proc/self/mounts` = 2；cell `grep -c droidloom /proc/1852/mounts` = 92（app 视角需在其存活期读 `/proc/<app>/mounts`）。
3. **`.hkr` 字段**：`cat /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany/<最新>.hkr | tr '|*|' '\n' | grep -E "Root_Detection|ErrCode|hackingDetectedTimeFromLaunch"`。

## 下一步（≤2 条）

1. 落地 2B-A hook（droidloomd spawn-watch + setns + bind 过滤 mounts），然后补跑原 2A 判决实验拿假说的正反判定。
2. 判决实验前可先做更便宜的对照：把 92 条 cell bind 里的 A 类显眼条目（`/system/xbin`→README、`libdroidloom_*.so`）逐条临时摘除看 `.hkr` 是否翻 0——不动 ns、窗口风险为零，但改 cell root 需父代理裁决（本工单禁改 cell.json/image，未做）。

## 边界遵守声明

只写了本报告 + 设备 `/tmp`（已清理本轮产物）；未动 `TASKS/`、`scripts/`、其它 reports、tracefs、kprobe、`trace_pipe`、cell.json、image；未 `pkill -f`；所有 ssh 均带 timeout 包裹；无超时重试（strace 对 1733/1852/1917/1851/1735 的 0 行结果是**各一次**，未盲目重试，转而排查 zygote）。
