# Limbus rootcap — 完整游戏数据 + 已登录基线捕获（2026-12-25 第二轮）

> 设备：本机平板 `HA2EXB0E`（TB322FC / a 槽 ZUXOS 1.5.10.259 / Android 16 / 6.6.118-android15-8 / KSU root uid=0）。
> 前置（用户完成）：平板登录 Google 账号（`xuqianhui0476@gmail.com`）、安装代理并走 vivo 热点、游戏 1.122.0+19GiB 资源可进标题页。
> 本轮性质：只读捕获 + 临时 tracefs 探针（已清）；未改 SELinux（Enforcing）；未 ptrace/Frida；未写/删 `.sealing_reports`；未碰 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`。
> 证据根：`device/out/limbus-rootcap-20261225b/`（下称 `OUT`，不入 git）。

## 0. 结论（数字）

| 项 | 读数 |
|---|---|
| 游戏版本/资源 | Limbus 1.122.0（versionCode 514，3 splits 含 1.45 GB `UnityDataAssetPack`）+ 从 vivo 只读复制的 19 GiB `/data/media/0/Android/data/...` |
| 进游戏实测 | 启动后 70 s 仍在前台标题页（截图 `r3r4/17-screen-70s.png`，显示 Google 账号已登录、版本 1.122.0）；进程 pid 28481 + 线程 28534 存活 |
| `Kill Process` | **0**（`r3r4/19-kill-count.txt`） |
| `.sealing_reports` | 目录存在但**空**（启动前空 → 运行 70 s 后仍 0 文件；无 `.str/.ro/.hkr`；与 1.118 轮的 ErrCode=70036 `.str/.ro` 不同） |
| R3 ftrace | 原始 539,375 行 rcap；归一后 `verdict=OK`、`malformed_rows=0`、`app_rows=65,113`、`in_window=79`、`dump_window=885`、`out_of_window=64,149`、`non_app=474,262`（`r3r4/parse-summary.txt`） |
| R4 snapshot | `WINDOW_OK elapsed=0.18`、`TracerPid=0`、snapshot 6 件齐（`r3r4/r4b-out/snapshot/`）；全量 dump 仍按设计 RED（maps_plan 2.47 GiB > 256 MiB cap） |
| R4 定向 dump | 9 region / 12.5 MiB（`libcovault-appsec.so` 4 段 + `base.apk` 5 段，`r3r4/r4-directed/`），strings 扫描 6/9 HITS（`r3r4/strings-region_*.tsv`） |
| 清场 | `TRACE_CLEANED`（`tracing_on=0`、kprobe/uprobe 0 B、`buffer_size_kb=16387`）、`/tmp/limbus-rootcap` 已删、`stay_on_while_plugged_in=0`、Limbus 已 force-stop |

## 1. 反作弊读取面（本轮抓到什么）

1. **root 扫描（Thread-4，pid 28535，同一进程）两轮**：
   - 第 1 轮 rel **+5.572 s**：39 条 hook 路径 `faccess`（`/data/adb/.boot_count`、`/system/addon.d/99-magisk.sh`、`/magisk/xposed/...`、`/cache/magisk.log`、`/cache/.disable_magisk`、`/data/adb/magisk{,_simple,.db,.img}`、`/sbin/magisk*`、`/sbin/su`、`/system/bin/su`、`/system/xbin/su`、`/su`、`/data/local/{su,bin/su,xbin/su}`、`/data/su`、`/cache/su`、`/dev/su`、`/system/bin/.ext/su`、`/system/usr/we-need-root/su`、`/data/app/Superuser.apk`、`/system/app/SuperUser.apk` 等）。
   - 第 2 轮 rel **+10.382 s**：38 条路径 `faccess` + 4 条属性 `pget`：`supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`。
   - SELinux（Enforcing）对 `/cache` 的 `read lnk_file` 反复 `avc: denied`（audit 每 ~5 s，根源是上述 faccess 尝试读 `/cache/*`）。
2. **早期窗口（0…2.8 s）**：`in_window` 79 行几乎全是 `rcap_pserial` 噪声；最早真实文件事件 rel +0.066 s `openat2/faccess libil2cpp.so`；+0.080 s 批量 `openat2 /proc/<pid>/status`（该进程每个线程一次）；+0.086 s `base.apk`、+0.088 s `split_config.arm64_v8a.apk`、`/data/user/0/.../files/splitcompat/514/native-libraries/`。
3. **持续行为**：`/proc/self/task/<tid>/status` 每线程重复 ~24 次；`/dev/random` 50 次；`/system/etc/hosts` 在 +5.4…+14.6 s 每 ~0.31 s 打开一次（持续）；`split_UnityDataAssetPack.apk` 485 次（资源加载）。
4. **内存字符串（`libcovault-appsec.so` rw 区）**：`/proc/self/maps`、`/system/build.prop`、`.sealing_reports`、`.sealing_reports_info`、`Root_Detection`、`hackingDetectedTimeFromLaunch`、`Insufficient memory, Kill Process ...`、`com/inka/appsealing/AppSealingApplication`、`assets/AppSealing/*.sPK` 等；`base.apk` rodata 带 `/system/xbin/su`（与 1.118 轮一致）。
5. **未观察到**：本轮 trace 窗口（~0.07…10.6 s）未见 `/proc/self/mounts`、`/proc/modules`、`/proc/kallsyms`、`/sys/module` 读取；`/proc/self/status` 有 1 次（out_of_window）；未见 `ro.boot.veritymode`/`ro.debuggable` 属性读取。

## 2. 与 12-25 第一轮（1.118.0，无资源/未登录）的差异

| 项 | 12-25 第一轮 | 本轮（完整数据+已登录） |
|---|---|---|
| APK | 1.118.0（2 splits，缺 UnityDataAssetPack） | 1.122.0（3 splits，来自 vivo 只读拉取） |
| `.sealing_reports` | 每次 launch 生成 `.str`+`.ro`（ErrCode **70036** `PackageManager2 size: 1 (RO)`，hackTime 350–425 ms） | 启动前后均**空目录**，0 文件 |
| 存活 | >5 min，Kill=0 | 70 s 存活在前台标题页，Kill=0 |
| root 扫描 | 两轮 +5.51 / +10.25 s，49 条 faccess + 4 prop | 两轮 +5.57 / +10.38 s，77 条 faccess + 4 prop（同一套 ~38 路径表） |
| 内存定向 dump | 11.57 MiB，8 region | 12.5 MiB，9 region（同 6 类 hit） |

**未解**：70036 为何在 1.122.0+完整数据下消失且无 `.hkr`（候选：版本差异 / 首次无资源时走了不同分支 / 报告仅在检测命中时写；未做单变量，不下结论）。

## 3. 证据索引（`device/out/limbus-rootcap-20261225b/`）

| 路径 | 内容 |
|---|---|
| `r3r4/11-trace-raw.txt` / `11-trace-rcap-norm.txt` | ftrace 原始（539k 行）/ 归一（task 空格→`_`） |
| `r3r4/parse-summary.txt`、`r3-buckets.tsv` | 解析摘要 + 全量分桶 |
| `r3r4/03-place.log`、`04-enable.log` | probes place（kprobe 2 / uprobe 7）与 enable |
| `r3r4/r4b-out/` | window-timing、snapshot/*、dump-plan、dump.log |
| `r3r4/r4-directed/`、`strings-region_*.tsv` | 定向内存区 + strings 扫描 |
| `r3r4/18-logcat-appsealing.txt`、`19-kill-count.txt` | AppSealing logcat / Kill Process 计数 |
| `r3r4/17-screen-70s.png` | 70 s 后游戏标题页截图（Google 账号、1.122.0） |
| `r2/` | 第一发 launch 的 sealing 空目录/黑屏截图（未唤醒屏，作废） |

## 4. 次轮（R2/R3/R4）已知缺陷复现（沿用第一轮清单，未改仓）

- `device-window-sampler.sh --run` 需传 `n.LimbusCompany`（comm 截断名）；`maps_plan` 仍因 Unity 2.47 GiB > cap RED，定向 dump 需手工脚本。
- `device-preflight.sh` 仍因无 `events/syscalls` 组 FAIL 3 条（本轮跳过 preflight，直接 `--place` + 手工 `enable=1`）。
- `host-parse-trace.py` 仍需先把 task 名空格归一化。

## 5. 本轮设备写面（自报）

- 唤醒屏幕 + `wm dismiss-keyguard`、临时 `stay_on_while_plugged_in` 0→2→0（已还原）。
- tracefs 临时探针 kprobe 2 + uprobe 7（已 `--cleanup`，0 字节）。
- 启动 Limbus 两次（第一发后 force-stop）并最终 force-stop；`/tmp/limbus-rootcap` 临时脚本已删。
- 对 `.sealing_reports` 只读 tar 拷出（0 文件），未写/删。
- 未 git commit。
