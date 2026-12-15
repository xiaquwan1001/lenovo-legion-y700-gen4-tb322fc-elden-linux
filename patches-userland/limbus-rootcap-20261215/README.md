# patches-userland/limbus-rootcap-20261215 — 设备侧脚本包（limbus 反作弊探测点位捕获，r109 lane C）

性质：**备料**（不是已上机件）。对应主机侧套件 `scripts/limbus-rootcap/`、方案
`reports/limbus-rootcap-plan-20261215.md`、runbook `reports/limbus-rootcap-kit-20261215.md`。
目标设备：**仅 U1 `HA2ABH62`**（TB322FC，a 槽 stock 259 已 root：SUSFS 6.6.118 + ReSukiSU 4.2.0-rc3 + ZN + PIF）。
**禁止**对 vivo `10AF5J0FHQ0039G` / P40 Pro `MDX5T20730009849` 做任何操作。

## 包内容

| 文件 | 说明 |
|---|---|
| `device-ftrace-rootcap.sh` | ftrace kprobe/uprobe 布点与清理（`--plan` 离线校验 / `--place` / `--anchor` / `--cleanup`）；环形缓冲硬上限 4096 KiB/CPU（默认 2048，`PITFALLS #843`）；窗口 0.2–2.8 s |
| `device-mem-dump.sh` | 非 ptrace 内存 dump（`/proc/<pid>/mem`，page 对齐 `dd`）+ `/proc/<pid>/*` 快照（`TracerPid==0` 判据）+ `.sealing_reports` 只读全枚举/拷出 |
| `probes-stock-template.spec` | stock U1 探针说明书模板（uprobe offset 必须在目标机 `readelf` 重算后再解注释） |
| `fixtures/` | `--self-test` 合成夹具（含阴性对照） |
| `SHA256SUMS` | 本包文件校验和 |

## 部署与使用（人接 U1 USB 后）

```sh
# 0) 主机侧：确认 U1 在线（只认 HA2ABH62），持设备锁
scripts/device-lock.sh -w 600
timeout -k 10 30 adb devices -l | grep -E '^HA2ABH62[[:space:]]+device'

# 1) 整文件推到设备 /tmp（POST 规范：POSIX sh + 整文件 scp/推 + sh 执行）
adb -s HA2ABH62 push patches-userland/limbus-rootcap-20261215/device-ftrace-rootcap.sh /tmp/
adb -s HA2ABH62 push patches-userland/limbus-rootcap-20261215/device-mem-dump.sh /tmp/
adb -s HA2ABH62 push patches-userland/limbus-rootcap-20261215/fixtures /tmp/limbus-rootcap-fixtures
# 脚本目录结构：/tmp/device-ftrace-rootcap.sh 期望同目录 fixtures/；按 runbook §R3 把 fixtures 放同目录
#   adb -s HA2ABH62 shell 'mkdir -p /tmp/limbus-rootcap && cp -r /tmp/limbus-rootcap-fixtures /tmp/limbus-rootcap/fixtures ...'

# 2) 设备端自测（离线，不碰 tracefs）
adb -s HA2ABH62 shell 'sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --self-test'
adb -s HA2ABH62 shell 'sh /tmp/limbus-rootcap/device-mem-dump.sh --self-test'

# 3) R3 布点前先 --plan 校验（不写设备）
adb -s HA2ABH62 shell 'sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --plan /tmp/limbus-rootcap/probes-stock.spec'
```

## 清理/回滚（每次采完必做）

```sh
adb -s HA2ABH62 shell 'su -c "sh /tmp/limbus-rootcap/device-ftrace-rootcap.sh --cleanup"'
# 预期输出结尾：TRACE_CLEANED <time>；tracing_on=0；kprobe_events_bytes=0；uprobe_events_bytes=0
```
临时件只在 `/tmp`（不落 `/data`，不改系统分区）；`.sealing_reports` 只读、不删不写。

## 边界

- 不刷写 / 不切槽 / 不重启 / 不改镜像；不 launch limbus（launch 由 runbook R2/R3 步骤按需控制）。
- 内存读取非 ptrace（不设 `TracerPid`）；采样后核对 `status_check`。
- 无 root 环境（droidloom cell）不适用本包（T57 已证无 su）。
