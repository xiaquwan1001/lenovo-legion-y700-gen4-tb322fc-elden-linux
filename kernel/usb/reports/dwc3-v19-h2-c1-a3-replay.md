# H2-C1 A3.3：五轮 fenced 归档离线回放

**5/5 独立 RAM boot、5/5 pulse fenced -116；190 s 内自动回生产：F0 0/2，F1 2/2，nosplash 1/1。final 后双写等待有采样交集：F0 2/2，F1 0/2，nosplash 0/1。故障轮独立晚期原行 0/5，严格根因未证实，未部署。** 自动返回与等待消失支持控制台反压假设，不能代替旧内核 `reboot: Restarting system`。本次仅复核文本，未上机。

## 可复跑证据表

仓根执行 [回放](../scripts/hs-mux-h2-a3-replay.py) 和 [回归](../scripts/hs-mux-h2-a3-replay-test.py)：

```sh
python3 kernel/usb/scripts/hs-mux-h2-a3-replay.py
python3 kernel/usb/scripts/hs-mux-h2-a3-replay-test.py
```

下表时间单位为秒，脚本使用整数微秒。尾长指旧 boot 的 `last_monotonic - final`，不是自动返回耗时。GS/PID1 是 final 后、旧历史尾点以内各自符合完整特征的样本条数，不是交集里的条数。行链接直达对应采样；另列同轮窗口与历史。

| 轮 | 窗口 / 恢复 | final | 历史尾长 / Journal stopped | GS/PID1 | 交集跨度 | trace 终止 |
|---|---|---:|---|---:|---:|---|
| [F1-1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/samples.txt) | [自动 37](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/window.txt) | 114.545733 | [0.113586 / 有](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse1/sample-history.txt) | 0/0 | 0 | SIGTERM |
| [F0-1](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/samples.txt) | [190 内未回](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/window.txt)；[人工](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/manual.txt) | 105.125614 | [545.577982 / 无](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse1/manual/sample-history.txt) | 960/280 | 72.407676 | 采集超时 |
| [F1-2](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/samples.txt) | [自动 37](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/window.txt) | 95.827636 | [0.107966 / 有](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse2/sample-history.txt) | 0/0 | 0 | SIGTERM |
| [F0-2](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/samples.txt) | [190 内未回](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/window.txt)；[人工](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/manual.txt) | 100.759312 | [395.830052 / 无](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f0-pulse2/manual/sample-history.txt) | 739/276 | 72.581443 | 采集超时 |
| [nosplash-1](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/samples.txt) | [自动 37](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/window.txt) | 82.736191 | [0.138223 / 有](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/sample-history.txt) | 0/0 | 0 | SIGTERM |

### 如何判，哪些不能判

- **身份与分组**：[A2 实测命令行](artifacts/dwc3-v19-h2-c1-a2-20261231/nosplash1/ram-cmdline.txt) 含唯一 `nosplash`，不含 ignore-serial。逐字节保留空白和末尾换行，仅删除该词或替换成 `plymouth.ignore-serial-consoles`，两种 SHA-256 分别匹配 A1 各两轮的 `ram-cmdline.sha256` 和 `raw.sha256` 中对应行。再核每轮窗口两次 boot 镜像哈希及 [A2 清单](artifacts/dwc3-v19-h2-c1-a2-20261231/inputs.sha256)，不采用 A2 误印的 `ignore-serial` 标签。A1 未留实测全文；这是哈希交叉验证，不是重读镜像或重验 1516 个模块。A1 四轮前后生产身份连续；A2 另起，宿主 USB 端口由 1-7 变为 1-1，单列排除臂，不补成 F1 第三轮。
- **触发与恢复**：复用 [LAB](../scripts/hs-mux-h2-lab-check.py) 的 observe/normal/high、[C1](../scripts/hs-mux-h2-c1-check.py) 的 gate、lockdep、pulse trace-only 与自动 recovery；另核 WLAN held 与设备 final 的 owner/gen、`role_lost=0`、RS=0/HLT=1 和宿主窗口。单次 WLAN 请求、SSH rc=0、CLEAN-STOP 或失联均不算恢复。自动须在原窗口 190 s 内出现不同的新生产 boot 并过恢复门；人工须有原窗口超时及独立 `manual/` 读回、生产门和屏态。F0-2 从 BL 返回的 27 s 不计入。采集器 timeout 不是注入 timeout。
- **跨 boot 读回**：[A1 fault_files](../scripts/hs-mux-h2-a1-check.py) 核对独立采样和跟踪的启动、头、长度、SHA-256、时钟和回执；再核清理回执、旧 RAM → 新生产两段历史及列举顺序、读取返回码与尾点。只取旧段的 `final-target` 和里程碑。F0 两轮 final 后历史仅有内核日志，F1 和 nosplash 均记录 reboot-service-finished → reboot-target → journal-stopped。五轮 trace 覆盖内各一次 DCTL 停写，不能推断观察器退出后 DWC3/PM 做了什么。
- **交集**：`plymouthd S wait_woken write ttyGS0 blocking` 和 PID 1 `S wait_woken writev console` 都要求栈含 `wait_woken,n_tty_write`，后者另须 `redirected_tty_write`。在 final 后取起始时间，先见 daemon 再见 PID 1；两序列首末跨度取交集，交集内每侧至少两点、无反例点、含边缘的相邻间距不超过 1 s，否则证据不足。不是同时采样，也不把阻塞外推至历史末尾。F1 有两类进程的短时符号栈；nosplash 没有 daemon 样本，0 表示未采到，不是等长负对照。
- **晚期原行**：逐轮检查归档 `.txt`，无 `kernel-restart`、原行或独立 ARM/LINE。旧核没有这条晚期通道；发现额外文本或异轮标记就拒收，不凭文本提升判据。[QEMU 串口](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/ignore-serial.serial.txt) 不是真机；[正常重启 ARM](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device/arm.txt)、[请求](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device/reboot-request.txt)与 [LINE](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device/line.txt) 属同一**其他** RAM boot，仅用于排除，未读二进制帧。无记录不等于没有执行。回放退出 0 只表示证据链复核完成，绝不表示根因通过。

回归 12/12：含实际五轮数值、重复 RAM/断生产链、误标签与跨组哈希、跨轮历史/采样及回执、人工冒充自动、超窗、错误 fence、日志读取失败、缺清理、挪用或改标原行、稀疏/中断/不相交样本。负例仅改独立临时目录副本。

## 最小追加实验与停线

沿用 [A1 判据](dwc3-v19-h2-c1-a1-causal-plan-20261230.md) 与 [A2 通道边界](dwc3-v19-h2-c1-a2-routes-20261231.md)：若能给原 C1 增加不改核的独立晚期见证，仍须重跑至少两次 fresh F1，不能把新原行补到旧 UUID。若用 UFS 延后**新核**，必须在同一新 Image、模块、观察器、布线与块策略下重建正常 C0/C1 和至少两对独立 F1/F0（建议先 F1）；既有普通重启仅验通道，旧核四轮不拼入新配对。每轮先过离线/QEMU、安全预检、专用块备份与回滚准备、人工救援确认及单轮授权。F1 需同轮 ARM、请求、精确 LINE 绑定同一 RAM UUID、独立 challenge、序号窗口、原文及帧完整性，并有完整里程碑和自动返回；F0 仍须复现长期等待，缺 LINE 本身不是卡死证据。

身份、状态、日志覆盖、块读回/恢复或安全门任一不符即停；失联不重发，190 s 无新生产 boot 停自动化、保留证据，转已授权独立救援。F1 也卡、F0 不复现或出现不同栈，停止按原假设累加；单列反例或证据不足。未修改生产、镜像、模块、分区和既有记录。
