# patches-userland/limbus-rootcap-r121-20261217 — R1–R4 补充件（带 root limbus 反作弊捕获，r121 lane C）

性质：**备料增量**，叠加在 r109 设备包 `patches-userland/limbus-rootcap-20261215/` 之上（r109 包**未改**，
本目录只补 r121 新增/修正件）。目标 = 本机 TB322FC 的 **a 槽 stock 259 + `out/android-root-20261119` KSU 套件**
（设备等价，不按 SN/物理机区分；禁写 vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849`）。
执行单（命令/判据/清理/回滚）= `out/limbus-rootcap-r121-20261217/RUNBOOK.md`。

> 本目录所有脚本 = **POSIX sh**；部署规范 = 整目录推到 `/tmp/limbus-rootcap`（与 r109 包同目录）后 `sh` 执行。
> 设备侧脚本只在设备上跑；主机侧 `--self-test` 可离线跑（本轮已跑：preflight 11/11 PASS、sampler 16/16 PASS）。

## 文件

| 文件 | 侧 | 作用 |
|---|---|---|
| `device-preflight.sh` | 设备（root，只读） | R3/R4 前置门：uid 0 / 内核 `6.6.118` / `/sys/kernel/tracing` 四个控制文件可写 / 三个 `sys_enter_*` enable 在位 / kprobe 符号 `do_sys_openat2·do_faccessat·vfs_statx` 在 `available_filter_functions` / 环缓 ≤ 65536 KiB（`PITFALLS #843`）/ **libc sha256 == stock 259 构建**（`62aaee6b…`）/ `.sealing_reports` 仅报告（不写）。输出 `PREFLIGHT_OK` 或 `PREFLIGHT_RED`（rc=2） |
| `device-window-sampler.sh` | 设备（root，只读采样） | R4 **窗内**采样：轮询 `/proc/*/comm`（app comm 被内核截成 15 字节 `com.ProjectMoon`）→ 立刻在同一 `su` 调用里调 `device-mem-dump.sh --snapshot` + `--dump-mem` → 用 `/proc/uptime` 记 `t_seen/t_snap/t_dump`，按 `WIN_END=2.8` 输出 `WINDOW_OK`/`WINDOW_MISSED`。退出码：0 OK / 2 RED 参数 / 3 `NO_PID_TIMEOUT` / 4 `WINDOW_MISSED` / 5 `SAMPLE_RED`（TracerPid≠0、进程已死、内存读失败） |
| `probes-stock-r121.spec` | 数据 | R3 探针说明书（7 个 bionic uprobe 偏移来自 stock 259 libc sha `62aaee6b…`；kprobe 参数位已修正为 `$arg2`，并给出 `pt_regs` 备选行）。**由** `out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh` 生成；离线 `--plan` 已验 |
| `SHA256SUMS` | — | 本目录 4 文件校验和 |

## 与 r109 的关系（勿互相覆盖）

- r109 包（`patches-userland/limbus-rootcap-20261215/`）：`device-ftrace-rootcap.sh`、`device-mem-dump.sh`、`fixtures/`、
  `probes-stock-template.spec` —— **原样使用、未改**。
- 推送时两包都进设备同一个 `/tmp/limbus-rootcap/`：r121 的 `probes-stock-r121.spec` 取代 r109 模板里的
  `u:` 占位偏移；`device-ftrace-rootcap.sh --place <spec>` 由 host-r1/RUNBOOK 指定路径调用，不依赖文件名。
- 已知修正（r121 发现，写进新 spec，不改 r109 脚本）：
  1. r109 模板 `k:rcap_openat2 … path=+0($arg1)` / `k:rcap_faccess … +0($arg1)` / `k:rcap_statx` 的
     `$arg1` 是 `dfd`；6.6 `fs/open.c` 里 `filename` 是 **第 2 个参数**（`+0($arg2)`），已在 r121 spec 修正；
     `vfs_statx` 取 `struct filename *`（首词是 `name` 指针）且可能被 GKI LTO 内联 ⇒ spec 里降为注释备选；
     另给 `__arm64_sys_*` 的 `pt_regs`（`+8($arg1)`）备选行。
  2. r109 的 `host-parse-trace.py` 默认 `--app-match LimbusCompany` 在 stock Android 上会漏（app comm 是
     `com.ProjectMoon`）⇒ RUNBOOK 的解析命令显式传 `--app-match 'com\.ProjectMoon|LimbusCompany|AppSealing'`
     与 `--app-pid <tgid,tid…>`（脚本未改，白名单不许改 `scripts/limbus-rootcap/**`）。

## 清理/回滚

```sh
adb -s "$SERIAL" shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --cleanup"'   # TRACE_CLEANED
adb -s "$SERIAL" shell 'su -c "rm -rf /tmp/limbus-rootcap"'                                    # 只删我们推的 /tmp 目录
```
`.sealing_reports` 全程只读（不写/不删）；采样只落 `/tmp/limbus-rootcap/<outdir>` 与主机 `out/limbus-rootcap-r121-20261217/run-*/`。

## 边界

- 不刷写 / 不切槽 / 不重启 / 不改镜像；不 ptrace / 不用 gcore·Frida；不写 `.sealing_reports`。
- R5/R6（单变量注入 / droidloom 环境修）**不在本包**，需父/用户裁定后才做。
