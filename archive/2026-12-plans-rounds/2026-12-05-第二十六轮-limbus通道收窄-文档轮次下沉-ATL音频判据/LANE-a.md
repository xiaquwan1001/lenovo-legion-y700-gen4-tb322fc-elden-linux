# LANE a — limbus 反作弊：把「未观测通道命中」收窄成可判决矩阵（设备只读，2026-12-05 第二十六轮）

## 目标（一句话）
在**零写盘**前提下，把 r24 抓到的 4 类非属性通道逐条判成 `in-window / out-of-window / undecided`，
并补齐三类原始件（`/proc/self/fd` readlink 目标、`ptrace` 自瞄子进程归属、`inotify` watch 路径），
让下一轮「要不要投一条单变量」有据可依；**不给「哪条触发 20059」的结论**。

## 第一件事
`cd /home/xuqianhui/y700-elden && git rev-parse --show-toplevel`（不符零改动退出）；
再读 `PITFALLS/README.md` 的 **#840/#843/#844/#845/#846** 与 `reports/limbus-syscall-r24-20261205.md`（**必读，别从零重推**）。

## 已知事实（不要重做）
- 判据 = AppSealing `Root_Detection=1` + `ErrCode 20059` + `Kill Process`；死亡 ≈ 判定后 3.1 s（SIGALRM 自看门狗），
  `.hkr` 的 `hackingDetectedTimeFromLaunch` 历史 **81–132 ms** ⇒ 判定窗 ≈ launch 后 0.1 s 级。
- 属性面**已结案**：r19–r22 把 product.name / device / flavor / fingerprint-brand / build.version.incremental
  全部单变量否证；`libbinder` 内容面用等长替换会**打崩 cell**（不可用该法测）。
- r24 命中（3 个完跑样本，族 147 tid）：`/proc/self/maps` openat 19、maps fd 复读 1130/1181、
  `ptrace` 3（自瞄 fork 子进程）、`inotify_init1/add_watch` 1+1、`/system/build.prop` 0（属性走 `/dev/__properties__`）；
  另有 `unshare(CLONE_NEWNS)` 2 + `mount` 15、`/proc/self/fd` 全表枚举（3270 readlinkat）、`/system/etc/hosts` 10。
- **#843 事故**：ftrace 每 CPU 环缓冲 256 MB ⇒ 设备硬复位（run5 报废）。本轮 buffer 必须 ≤ 8 MB/CPU 或按需 buffersize，
  且整段套 `timeout -k`。
- 线程号口径**不复现**（`Thread-3` 只有 10 个 syscall）⇒ 一律按**进程族**看。

## 交付物（缺一不算）
- `reports/limbus-channels-r26-20261205.md`：结论先行、每数字指回原件、含锁窗 + 零写盘声明 + 边界声明
  （必须出现原句：`不给「哪条触发 20059」的结论`）。
- `out/limbus-r26-20261205/channels.tsv`：表头含 `channel syscall count target verdict`，
  **≥4 行**、`verdict` 只许 `in-window|out-of-window|undecided`，且至少一条非 `undecided`。
- `out/limbus-r26-20261205/fd-readlink-targets.*`、`ptrace-child.*`、`inotify-watch.*`（三份中至少两份非空）。
- `out/limbus-r26-20261205/hkr-*`：本轮 `.hkr`/`.sealing_reports` 原件（用于时间轴对齐）。
- `out/limbus-r26-20261205/neg.tsv`：同窗阴性对照（`hits\t0` 或 `status\tSKIP` + 非空 `reason`），写清对照进程是谁。
- `TASKS/next/T57.md` 追加一节（标题含 `第二十六轮`），≤25 行，只写读数与指针，不写计划书。

## 边界
- **只读**：不写分区、不改镜像/前缀/supervisor、不重启；需要写的一律**不写**，改为在报告里写「需要父代理裁决」。
- 设备串行：`scripts/device-lock.sh` 持锁；adb 一律 `-s <serial>`；不碰 `MDX5T…`（P40N/他人机）。
- 不动 `INDEX.md`/`TASKS/README.md`/`TASKS/NEXT.md`；除上面 `TASKS/next/T57.md` 追加节外只写本 lane 白名单。
- 零外发。

## 回执（四段，缺一视为未交付）
```
结论：<一句话 + PASS/FAIL/未证实>
产物：<路径列表，自己 ls -l 验证>
关键数字：<通道行数 / 各类计数 / hackTime 区间 / NEG 读数 / 锁窗时间>
复现：<最小命令序列 + 原始日志路径（out/ 下）>
```

## 升级条件
出现以下任一，停手落盘并回父代理：设备不在 Linux/不可连、ftrace 不可用、单次采集 <30 s 或 >10 min、
任何需要写盘的判定、或「通道全 undecided」——后者要如实写、不许硬凑判决。
