# scripts/limbus-rootcap — 「带 root 安卓环境捕获 limbus 反作弊探测点位」捕获套件（r109 lane C）

承接 r108 方案 `reports/limbus-rootcap-plan-20261215.md`（实验矩阵 R0–R8）与 `out/limbus-rootcap/**`。
本目录是**备料**：可执行前置 + 设备侧 POSIX sh 脚本 + 主机侧解析脚本 + `--self-test` 合成夹具/阴性对照。
本套件不刷写、不重启、不 launch 任何 app；R1 脚本只发只读命令。
设备侧脚本包（拷贝 + SHA256SUMS）在 `patches-userland/limbus-rootcap-20261215/`。

## 文件

| 文件 | 侧 | 作用 |
|---|---|---|
| `device-ftrace-rootcap.sh` | 设备（POSIX sh, root） | ftrace 布点（kprobe/uprobe + syscall enable）与清理（`TRACE_CLEANED`）；环形缓冲硬上限 4096 KiB/CPU（默认 2048，`PITFALLS #843`）；窗口 0.2–2.8 s；`--plan` 离线校验/打印将执行命令 |
| `device-mem-dump.sh` | 设备（POSIX sh, root） | 非 ptrace 内存 dump（`/proc/<pid>/mem` + page 对齐 `dd`，不改 `TracerPid`）；`/proc/<pid>/{status,environ,maps,mounts,mountstats,cmdline}` 快照；`TracerPid==0` 判据；`.sealing_reports` 只读全枚举+拷出；总 dump 上限 256 MiB |
| `host-r1-readonly.sh` | 主机 | R1 只读基线：**硬白名单 serial `HA2ABH62`**（vivo `10AF5J0FHQ0039G` / P40 `MDX5T20730009849` 永不传给 adb）；U1 不在列表 → `BLOCKED_H56` 退出 3 |
| `host-parse-trace.py` | 主机 | trace → `in_window`（0…+0.2 s）/`dump_window`（+0.2…+2.8 s）/`out_of_window`（>2.8 s）/`non_app` 阴性通道；输出 TSV |
| `host-diff-props.py` | 主机 | 属性读取集 diff（T57 droidloom 基线 13 键 vs 捕获集）：common / only_baseline / only_captured |
| `host-scan-memory-strings.py` | 主机 | 内存 dump strings 关键词扫描（prop / root / detection 三类）；空/纯二进制输入必 RED |
| `run-selftests.sh` | 主机 | 跑全部 `--self-test`，原始日志落 `out/limbus-rootcap-r109-20261215/logs/` |
| `fixtures/` | — | 合成夹具（trace / probe spec / props / maps / status / memory strings / sealing reports） |

## 自测（主机，零设备动作）

```sh
scripts/limbus-rootcap/run-selftests.sh
# 或单个：
sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --self-test
sh scripts/limbus-rootcap/device-mem-dump.sh --self-test
sh scripts/limbus-rootcap/host-r1-readonly.sh --self-test
python3 scripts/limbus-rootcap/host-parse-trace.py --self-test
python3 scripts/limbus-rootcap/host-diff-props.py --self-test
python3 scripts/limbus-rootcap/host-scan-memory-strings.py --self-test
```

每个 `--self-test` 都是「正例 + 阴性对照」：坏值必红、空/纯垃圾夹具不得 PASS（退出非零 / `verdict=RED`）。
原始日志：`out/limbus-rootcap-r109-20261215/logs/<name>.selftest.log` 与 `selftest-summary.tsv`。

## 设备侧部署（要求人接 U1 USB 之后）

```sh
# 仅 U1（HA2ABH62），先持设备锁；整文件 scp 到 /tmp 再 sh（项目设备侧脚本规范）
scripts/device-lock.sh -w 600
scp patches-userland/limbus-rootcap-20261215/*.sh <U1_ADB_PUSH_PATH>/tmp/  # adb push 或经主机
```

设备侧脚本**只**依赖 POSIX sh 与 busybox/toybox 常见工具（`awk`/`sed`/`grep`/`dd`/`sha256sum`/`find`），
运行前先跑一次 `sh device-ftrace-rootcap.sh --self-test` 确认设备端 sh/awk 行为一致。

## 安全边界

- 不刷写、不切槽、不重启、不改镜像；不写 `.sealing_reports`（app 自身对它 inotify watch）——只读枚举+拷出。
- 内存读用 `/proc/<pid>/mem`（非 ptrace）；采样后必须核对 `/proc/<pid>/status` 的 `TracerPid: 0`。
- ftrace 缓冲上限 4096 KiB/CPU（默认 2048）；`--place` 后回读校验，超限即 `RED` 拒绝（`PITFALLS #843`）。
- U1 不在 adb 列表时，`host-r1-readonly.sh` 只打印 `BLOCKED: ... 卡 H56` 并退出 3，不向任何设备发命令。
- 捕获窗口：判定在 launch 后 47–132 ms 完成，进程约 +3.1–3.9 s 被 SIGALRM 杀 ⇒ trace 环形缓冲回看，
  内存 dump 在 **+0.2…+2.8 s** 做。
