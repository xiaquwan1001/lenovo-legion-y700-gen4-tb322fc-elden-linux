# MANIFEST — y700-elden abrupt 整机复位（零内核输出，无 panic/无 shutdown）

- **时间**：2026-12-11 22:44:47 CST 之后（最后一条 journal 22:44:47.463000；串口 relay `serial closed` 22:45:16；
  新 boot `btime` = 22:45:31 ⇒ 复位窗口 ≈ 44 s；USB 22:45:43 重新枚举回来）
- **项目**：y700-elden（TB322FC/elden，SM8750P）；内核 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`
  （镜像 vk205，`#4 SMP PREEMPT Fri Dec 11 10:05:35 CST 2026`）
- **boot**：死前 `d5e3eb7b-d324-46f8-8ec9-7115a61fca82`（10:08:58 起，uptime **12 h 35 m** / 45324 s）→ 现 `4585b543-…`
- **现象（一句话）**：设备在无任意内核输出的情况下整机 abrupt 复位；复位前 1 分钟内用户态日志正常（iio-sensor-proxy 50 Hz
  持续刷到 22:44:47.7），串口 `console=ttyGS0` relay 里既无 `Kernel panic`/`Oops`/`BUG`/watchdog bark，也无 systemd shutdown；
  pstore 空（`record_size=0`）。用户侧感知为「卡死然后重启」。
- **上交者**：y700-elden agent（2026-12-11 22:5x，用户口头报「刚刚设备卡死重启」后取证）
- **是否阻塞主线**：否（可继续）；但**同族第 4 次**，且**同内核当天已两次**（见下「同型事件」）

## 原始证据（本目录）

| 文件 | 内容 |
|---|---|
| `serial-before-reset.log` | 主机串口 relay（`/var/log/elden-serial/ttyACM0.log` 行 1118–1160）复位前后切片：22:43:11 开流 → ttyGS0 getty 正常 → `serial closed 22:45:16` → `serial open 22:45:43`（新 boot 头）。**崩点零内核行** |
| `journal-prevboot.log` | 设备 `journalctl -b -1` 最后 300 行：末尾是 iio-sensor-proxy / NetworkManager / droidloom-applications 的正常轮询，**无 shutdown 序列** |
| `dmesg-prevboot-kernel.log` | 设备 `journalctl -b -1 -k` 最后 150 行：最后一条内核行 22:44:11 `input: elden-back … input332`，之后仅用户态日志 |
| `host-usb-slice.log` | 主机 journal 22:42:40–22:46:00 的 USB/ModemManager 切片（见「复位前 2 分钟」） |
| `identity.txt` | 现 boot 身份：内核串、boot_id、btime、`journalctl --list-boots` 末 4 条、ramoops 全部参数、`watchdog` 两行 |

## 已核事实 / 已排除

1. **不是 panic 类**：串口 relay（在役 `elden-serial-logger` §49 通道，同窗口 22:43–22:44 有 getty 输出可证通道活着）
   零 panic/Oops/BUG/watchdog 行；journal 零 shutdown；`console-ramoops` 无新记录。
2. **不是可用的 pstore 取证**：`record_size=0`（只有 console_size/pmsg_size 各 2 MiB）、`max_reason=2`；
   `/var/lib/systemd/pstore/` 里只有 **2026-11-05** 的一份旧 `console-ramoops-0`（15 KB）。同 #733/#855/#859 的老结论。
3. **APSS 硬看门狗在启动时即被禁用**：`watchdog: NMI not fully supported` + `watchdog: Hard watchdog permanently disabled`
   ⇒ 硬挂不会 bark、也不会留下 backtrace。
4. **不是热/电当场异常**：`/var/lib/elden/suspend-resource.tsv` 最后一条（22:23:56，复位前 21 min）
   = 70 %、4.310 V、41.3 °C、Charging；无 thermal trip 日志。复位后 thermal 全在 62–68 °C。
5. **不是脚本原语触发**：22:30–22:45 期间仓库内无 `device-ctl` 调用（`out/device-ctl/` 无对应时间目录）、无 droidloom apply。
6. **同内核当天已两次同型**：boot `ff6ec3b6-…` 于 10:07:00 起、**10:08:32 死**（uptime 99 s，串口零行，`serial closed 10:08:32`
   → 26 s 后回来）；本次 12 h 35 m 后再死。两次都是零标记 abrupt。

## 复位前 2 分钟的时间线（唯一异常的窗口）

| 时刻 | 事件 |
|---|---|
| 22:42:54 | `charge-icl-fix` ×3：`input_current_limit → 900000 uA`（USB-C / 充电器重协商） |
| 22:43:04.298 | 主机侧 `usb 1-7: USB disconnect`（**平板自己的 gadget 被拆掉**，NCM+ACM 消失 → ttyGS0 getty 退出） |
| 22:43:04 | 平板侧同时 `dwc3-qcom a600000.usb: request … was not queued to ep3in`；xHCI 重新注册，**以 host 身份枚举到一个 USB CD-ROM**（`CD-ROM Linux File-CD Gadget`，`usb 1-1`，6 s 后断开、xHCI 注销） |
| 22:43:10 | 主机侧平板重新枚举（idVendor 1d6b:0104，`SerialNumber HA2EXB0E`）→ NCM/ACM 回来 |
| 22:43:53 / 22:44:08 | 主机侧 **P40 Pro（HUAWEI ELS-AN00，`MDX5T20730009849`）两次重新枚举**，22:43:53 那次带 `sr 8:0:0:0` = **CD-ROM 模式**；22:44:08 换成 RNDIS(108a) |
| 22:44:11 | 平板侧 `input: elden-back`（边缘返回手势注入器，短生命周期 uinput） |
| 22:44:47.463 | 最后一条 journal；随后整机复位（零内核行） |

⇒ 复位前唯一的事件簇 = **USB-C 角色/充电重协商 + 插拔 P40 Pro**（平板短暂进 host 模式、枚举到 CD-ROM LUN；
「那台 CD-ROM 就是 P40 Pro」属**推断**（product string 同族、时间相邻），未直接取证）。
22:43:04 的 dwc3 端点报错在 22:17:37 也出现过一次（那次没复位）。

## 判读（本机能下的）

- 与 **#855 / #859 / #737** 同族：**静默整机复位**，APSS 侧无痕。按 #737 的实测，这类复位发生在「Linux 之外」
  （PMIC/引导层看门狗或安全监控强制复位）或 DSP 侧故障的静默路径上，**仅靠 APSS 日志（内核/串口/pstore）不可判因**。
- 本次**无 ADSP/PDR/remoteproc 报错行**（boot -1 的 `crash detected|PDM:|fatal error` 零命中），
  所以没有 ADSP 断言这个「显式」证据；不能排除静默的 DSP/固件侧故障（#737 已证明静默路径存在）。
- 幂等的相关候选（未证）：USB-C role-switch / dwc3 重新绑定期间的电源面扰动（当时在充电、电流限制刚被拉到 900 mA）。

## 建议的下一手（按性价比）

1. **问用户当时的观感**（判别力最高的免费证据）：屏幕图像是否静止可辨（还亮着？）／触摸有没有反应／
   是否有声音或 SSH 还通 —— 区分「显示管线挂」与「整机挂」。
2. **通电复现实验（零写盘）**：充电状态下 USB-C 插拔 P40 Pro / 触屏唤醒 10 个循环，每循环前后记 `boot_id`；
   一旦复位即算命中该相关。反向对照：静置 2 h 不做任何插拔。
3. **补采集**（改 DTS 才生效，需用户批准）：`ramoops` 加 `record_size=0x100000`（现 0）⇒ 至少 panic/Oops 类能落盘；
   并把 `Hard watchdog permanently disabled` 的现状写进已知限制（arm64 无 pseudo-NMI ⇒ 无硬锁检测）。
4. 若判定为硬件/供电面：转为 hw-stability 挂账（本目录即证据），主线继续。

## 参考

- PITFALLS `#737`（ADSP 静默硬复位、串口零行、「复位在 Linux 之外」与后续修订）、`#855`（cell teardown 伴随 abrupt、零标记）、
  `#859`（停 cell 后色带 → 整机复位，6 组对照 0 复现）、`#733`（DDR 不跨复位）。
- 上一次同族证据包：`~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`。
