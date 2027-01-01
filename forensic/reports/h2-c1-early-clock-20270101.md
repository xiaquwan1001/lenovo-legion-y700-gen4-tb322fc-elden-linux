# H2-C1 B11：udevd 激活是否晚于同一次启动的 journal 尾（2027-01-01）

**3/3 普通轮在读完早期日志尾条后才激活 udevd，0/3 晚于最终导出的尾条；1/1 迟到轮只能回读。** 同一轮换一个截止位置，答案就不同。把首个后样当作激活时刻，3/3 普通轮都会误判为激活晚于自身 `Started` 日志。这里测的是**活系统中的两次读取和两次离线裁尾**，没有制造掉电或丢日志。另有[普通、迟到各一次复核](artifacts/h2-c1-early-clock-20270101/review.txt)，结论一致。全部客体无盘，真机操作 0 次，未部署。不能给[真机回退轮](../../kernel/usb/reports/dwc3-v19-h2-c1-a4-boot-evidence-20270101.md)补上缺失的事件，也不能据 8.628183 s 定位复位。

## 4 份可复算记录

全部为客体单调微秒，只在同一行内比较。J 取 `__MONOTONIC_TIMESTAMP`，E 取 PID 1 的 `ActiveEnterTimestampMonotonic`；读尾返回时间和后样开始时间来自 `CLOCK_MONOTONIC`。`#` 后是本次序列域内的十进制序号，不是文件行号。

| 记录 | flush 统计 J #328 | 早读尾 J #331 / 读毕 | 有效前样结束 | E | udevd Started J #385 | 首后样开始 | 末读尾 J #388 |
|---|---:|---:|---:|---:|---:|---:|---:|
| [普通 1](artifacts/h2-c1-early-clock-20270101/run1.txt) | 7,075,290 | 7,250,915 / 7,302,617 | 11,650,774 | 11,889,124 | 11,889,928 | 11,901,359 | 12,629,032 |
| [普通 2](artifacts/h2-c1-early-clock-20270101/run2.txt) | 8,005,964 | 8,315,977 / 8,380,615 | 12,909,138 | 12,967,529 | 12,970,146 | 13,160,358 | 13,811,750 |
| [普通 3](artifacts/h2-c1-early-clock-20270101/run3.txt) | 8,038,797 | 8,226,129 / 8,300,349 | 12,320,752 | 12,454,256 | 12,454,663 | 12,571,405 | 13,247,421 |
| [迟到](artifacts/h2-c1-early-clock-20270101/late.txt) | 6,592,503 | 6,778,074 / 6,802,021 | 无 | 11,065,064 | 11,065,933 | 13,004,542 | 13,765,637 |

1. **两次真实尾读。** [并发读者](../scripts/h2_early_clock.sh)等 `/run/systemd/journal/flushed` 出现，在唯一的 `system.journal` 上用 [sd-journal](../scripts/h2_early_clock.c) 定位最后一条，记 UUID、序列域、序号、J 及读取区间。没有把 `flushed` 当作持久化回执。4/4 第一次读到的是 `systemd-journal-flush.service` 的 Finished，不是统计行。3 个普通轮都满足**早读结束 < 有效前样开始 < E**，不只比较了两个时间戳。采样后写入三个校时标记，再导出日志并重开读尾，4/4 读到 #388，与导出末条一致。两次读取之间日志继续增长，不是归档后读回。
2. **两个裁尾反例。** 在导出中分别截到 #328 和 #385，均含该条。普通轮的 E 全部晚于 #328，但 #329 空间统计与 #328 的 J **4/4 相同**；只按时间过滤无法还原两个前缀。[普通 1 的两行](artifacts/h2-c1-early-clock-20270101/run1.txt#L122)相邻不等于同时写盘。另一个前缀里，#385 比 E 晚 804 / 2,617 / 407 µs，首个后样反而比 #385 晚 11,431 / 190,212 / 116,742 µs。后样是**读到了**激活，不是**发生了**激活。迟到轮只延后查询 7 s，首样已经 active，四个截止位置全部降为回读。
3. **不混时钟。** 四轮 #326 都是 kmsg 路径的 `Started systemd-journald`，其 `_SOURCE_MONOTONIC_TIMESTAMP` 比 J 大 15,146–37,189 µs；#330 则来源时间小于 J。不得据此用来源时刻替换 J、估计固定偏移，或用墙钟、打印顺序合并不同通道。12/12 条采样后标记经原生 journal 路径读回，核发送 PID、顺序及消息内的发送前单调时间，J 晚 1,631–7,259 µs。它们是同轮交叉检查，不是 journald 的误差上限或延迟保证。

## 判读规则和限制

- [宿主](../scripts/h2_early_clock.py)使用 [B6 同一套输入](artifacts/h2-c1-early-udevd-20270101/inputs.txt)、UFS2 Image、原版 systemd/udev 263-1。在 B6 客体加入**同一份 deb** 的 journald、journalctl、两服务和两 socket 及原有 `.wants` 链接。PID 1 改为 `journal-or-kmsg`，在 tmpfs 根上创建 `/var/log/journal`；未加观察器与被测单元之间的顺序边。没有网络、块盘、公共总线或整套 Debian 用户与组；每轮窗口里都有 50 条 udev 规则组名解析失败，不能把时延或启动图外推到真机。没有测量无观察器时的扰动基线。
- 切根前 PL011 的启动 UUID 匹配 hvc0、两次 `sd_journal_get_monotonic_usec` 和每条 JSON 的 `_BOOT_ID`。观察前后核 PID 1、观察端和采样后 journald 的时间命名空间；两端挂起成功、失败计数均为 0；`CLOCK_MONOTONIC` 分辨率报告 1 ns，夹在两次单调读数之间的 `CLOCK_BOOTTIME` 不越界。这些检查只用于本夹具，不校准绝对时间。B6 采样由 [B8](h2-c1-early-samples-20270101.md) 另算前后样，对照 PID 1 的作业消息与实际 udevd 进程的同一调用 ID。先验完整对照，再用不需要未来行的 `classify` 判前缀；不能把对照中的后续消息补进短前缀。
- [复算器](../scripts/h2_early_clock_check.py)按序号处理，拒绝异轮、异序列域、跳号、逆序、调用冲突或时间倒退。此处新系统日志单文件，要求连续；不据真机系统日志跳号直接认定丢页。仅当前后样成立、前缀不含本调用完成消息且 **E > 尾 J + 2 µs**，才报 `beyond`。两端各预留一整个微秒量化单位，不含调度、事件循环或写回延迟。`not-established` 不等于服务未启动；`beyond` 也只比给定前缀，不证明日志何时停止写入。只有另有真实早读结束时间时，才能进一步直接检验 E 是否晚于这次读取。
- 每份记录保留构建输入、PL011 选行、hvc0 和从 `Journal started` 到末条的连续 JSONL 窗口。宿主当场核客体全导出摘要和 #1–388，归档仅保留 #323–388，每轮 66 条，另核窗口摘要。四份共 **264/264** 条对上 cursor 中的启动、序列域、序号和 J；仅按这版工具交叉核对，不把 cursor 格式当 ABI。`B11 early` 由并发读者先写进 `/run`，观察结束后才输出，换行位置不是时间坐标。4 次开发先导不计入表，复核两轮仅留选行。外部冻结的预期用于归档回归，不代替 [B7.HW](h2-c1-early-file-20270101.md#b7hw-后续上机) 的单次消费账、备份或救援门槛。

## 仓根复跑

[7 组回归](../scripts/test-h2-early-clock.py)只用 Git 文本，普通与 `-O` 各通过 7/7。含同 J 不同序号、2 µs 边界、保留完成消息、删改时间与调用、错轮和重放等反例。实跑另需 B6 本地输入；本次 Python 3.14.4、QEMU 10.2.1、aarch64-linux-gnu-gcc 15.2.0。只在宿主执行 Python，不直接执行客体脚本。

```bash
set -euo pipefail
s=forensic/scripts
python3 -B "$s/test-h2-early-clock.py" -v
python3 -B -O "$s/test-h2-early-clock.py"
shellcheck -s sh "$s/h2_early_clock.sh"
for n in 1 2 3; do python3 -B "$s/h2_early_clock.py"; done
python3 -B "$s/h2_early_clock.py" --late
```

输出 `cuts=` 顺序是实际早读、裁至 flush 统计、裁至 udevd Started、实际末读。首批普通为 `beyond,beyond,not-established,not-established`，迟到为四个 `readback-only`。新轮须看各自读到的序号、调用和时刻，不能把首批编号或先后关系硬套上去。若完整对照不成立则退出非零，不从退出码推断真机进展。
