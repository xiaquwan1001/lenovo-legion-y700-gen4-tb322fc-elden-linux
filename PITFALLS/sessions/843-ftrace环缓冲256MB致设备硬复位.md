# #843 ftrace 每 CPU 环缓冲提到 256 MB ⇒ 设备硬复位（无关机序列、pstore 空，归因未证）

> 发现：2026-12-05 第二十四轮 lane a（`reports/limbus-syscall-r24-20261205.md` §8）。设备 = 本机平板 TB322FC/SM8750P。
> 关联全局规则 12（疑似硬件稳定性致因不在项目里深挖）。

## 现象

同一套 `sys_enter_*` 全量跟踪脚本，四次采集的环缓冲设置与结果：

| run | 每 CPU 缓冲 | 结果 |
|---|---|---|
| run2/run3/run4 | 64 MB（65538 KB） | 全部跑完（2.2M–3.0M 行） |
| run5 | cpu5 = **256 MB**（262144 KB）、cpu4 = 128 MB | 开始约 **1 s** 后设备**硬复位** |

复位前上一 boot 的 journal 末行是 `Droidloom SurfaceFlinger bridge disconnected: peer closed the protocol connection`，
之后**无关机序列**（`journalctl -b -1` 无 shutdown/reboot 记录），`/sys/fs/pstore` 空 ⇒ 硬复位而非软重启。
复位后设备自愈（`systemctl --failed`=0、cell `Android is ready`、内核未变）。

## 归因

**未证**。候选（按可能性）：① 单 CPU 256 MB 环缓冲的内存/锁压力（唯一变量）；② 全 syscall 跟踪本身的负载；③ 既有电源/过热不稳定史。
本轮按「不重试大缓冲」处置，改用 64 MB + 双 run 交叉。

## 规则

- 设备侧 ftrace 采集**不要**为了消 overrun 就把 `buffer_size_kb` 成倍放大（64 MB/CPU 已是本机跑完过的上限）；overrun 用「缩短窗口 / 只挂目标 tid / 多 run 交叉」解决。
- 采集前后都留 `01-device-state.txt` / `60-device-after-reboot.txt`：硬复位与软重启必须能区分（journal 关机序列 + pstore）。
- 若同类随机硬复位再出现，按全局规则 12 落 `~/hw-stability/evidence/inbox/`，不在项目里深挖。
