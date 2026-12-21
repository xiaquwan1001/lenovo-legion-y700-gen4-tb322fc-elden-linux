# WCN7861 波特率取证（第十七轮 lane c，设备侧只读）

- 时间：2026-12-05 11:33–11:38 CST（03:33–03:38Z）；设备窗全程 `scripts/device-lock.sh` 持锁
- 设备：本机平板（TB322FC/elden，`root@192.168.7.1`）；现役内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`
  （`/proc/version`：`#1 SMP PREEMPT Fri Dec 4 06:44:56 CST 2026`；打包身份见 `out/boot-elden-736-chipid.manifest`，
  `kernel_git_head=a6726a2def8f`，树 `build/replay-20261129/pristine-7.3.6`）
- 原始日志：`out/wcn7861-evidence-20261205/`（`recon.txt` `facts.txt` `dmesg-before.txt` `btmgmt.txt`
  `dmesg-with-dyndbg.txt` `dmesg-with-dyndbg-filtered.txt` `round2-trace.txt` `final-check.txt` `cmdlog.txt` `run/`）
- **零写盘声明**：只读 + debugfs/tracefs 临时位 + `/tmp` 临时脚本（scp 到 /tmp 再 `sh`）。
  **未写任何分区/槽位/GPT/DTS/持久配置**，未 `rmmod`/未改 `/etc`，未 `fastboot`、未碰 `adb` 侧设备。

任务目标（PLAN §2 lane c / `reports/bot-review-sweep-20261205-b.md` §4 H1）：证明或推翻
「DT 写 `max-speed = <8000000>`、实际控制器与主机都落在 **115200**」。

---

## 1. 逐条命令与原文

完整流水 = `out/wcn7861-evidence-20261205/cmdlog.txt`；下文每条都标出处文件。

### 1.1 现态（`recon.txt` / `facts.txt`）

```
### uname
7.3.6-debug-vk189-suspend-ga6726a2def8f
### bluetooth class
lrwxrwxrwx hci0 -> ../../devices/platform/soc@0/8c0000.geniqup/898000.serial/898000.serial:0/898000.serial:0.0/serial0/serial0-0/bluetooth/hci0
### rfkill
0: hci0: Bluetooth  Soft blocked: no  Hard blocked: no
### debugfs
debugfs on /sys/kernel/debug type debugfs (rw,relatime)
### hci_qca dyn lines
32          （=p 计数 0，开工时全关）
### serial drivers
hci-ti  hci_uart_bcm  hci_uart_mrvl  hci_uart_qca
```

`btmgmt info`（`btmgmt.txt`）：

```
hci0:	Primary controller
	addr 22:22:62:9C:97:58 version 14 manufacturer 29 class 0x0c011c
	current settings: powered ssp br/edr le secure-conn wide-band-speech cis-central ...
	name elden
```

`hciconfig -a`：`UP RUNNING`，`errors:0`（收尾复核时仍 `errors:0`，`final-check.txt`）。

DT：

```
### DT max-speed
/sys/firmware/devicetree/base/soc@0/geniqup@8c0000/serial@898000/bluetooth/max-speed =     8000000
```

内核符号：`/proc/kallsyms` 含 `qca_soc_data_wcn7861`（本机内核已带 wcn7861 匹配项）。

### 1.2 开 dyndbg + 一次 bt 重新上电（`dmesg-with-dyndbg.txt`）

```
$ echo 'file hci_qca.c +p' > /sys/kernel/debug/dynamic_debug/control
enabled count now = 32
drivers/bluetooth/hci_qca.c:1635 [hci_uart]qca_set_speed =p "%s: Set UART speed to %d\n"
drivers/bluetooth/hci_qca.c:2783 [hci_uart]qca_serdev_probe =p "UART will pick default operating speed\n"
$ btmgmt power off ; sleep 2 ; btmgmt power on
hci0 Set Powered complete, settings: powered ...      （power-on rc=0）
```

`dmesg` 增量（滤掉 IBS 逐包噪声，`dmesg-with-dyndbg-filtered.txt`）关键行：

```
[19721.793580] Bluetooth: hci0: setting up wcn7850
[19724.173859] Bluetooth: hci0: QCA Product ID   :0x00000021
[19724.173890] Bluetooth: hci0: QCA SOC Version  :0x40210200
[19724.173955] Bluetooth: hci0: QCA ROM Version  :0x00000200
[19724.173995] Bluetooth: hci0: QCA Downloading qca/brhbtfw20.tlv
[19746.986974] Bluetooth: hci0: QCA Downloading qca/brhbtnv20.bin
[19747.324448] Bluetooth: hci0: QCA setup on UART is completed
```

**没有出现 `Set UART speed to ...` 的运行时命中**（该行只在第 18 行以「控制表回显」形式出现，不是 dmesg 事件）：
即 `qca_set_speed(hu, QCA_OPER_SPEED)` 这一次**根本没被调用**。`qca_serdev_probe` 的
`UART will pick default operating speed`（`oper_speed == 0` 才会打印）也没出现 ⇒ `oper_speed` 确实被 DT
的 `max-speed` 读成 8000000，只是 OPER 那次切换走了别的路径（见 §3 源码）。

### 1.3 tracefs 抓主机侧真实波特率（`round2-trace.txt`）

`qcom_geni_serial:geni_serial_set_termios` 的 `baud` 字段 = UART 驱动实际编程的分频结果：

```
$ echo 1 > /sys/kernel/debug/tracing/events/qcom_geni_serial/geni_serial_set_termios/enable
$ echo 'file hci_qca.c func qca_set_speed +p' （另加 serdev_probe/peripheral_setup/peripheral_request/uart_setup）
$ btmgmt power off ; sleep 2 ; btmgmt power on
### step6 trace: termios baud values
kworker/u35:0-90 19845.448804: geni_serial_set_termios: 898000.serial: baud=8000000 bpc=8 ...
kworker/u35:0-90 19845.448881: geni_serial_set_termios: 898000.serial: baud=115200  bpc=8 ...
kworker/u35:0-90 19845.557754: geni_serial_set_termios: 898000.serial: baud=115200  bpc=8 ...
kworker/u35:0-90 19845.557993: geni_serial_set_termios: 898000.serial: baud=115200  bpc=8 ...
kworker/u35:0-90 19845.565247: geni_serial_set_termios: 898000.serial: baud=115200  bpc=8 tx_trans=0x00000002 ...
kworker/u35:0-90 19847.601566: geni_serial_set_termios: 898000.serial: baud=8000000 bpc=8 tx_trans=0x00000002 ...
kworker/u35:0-90 19847.601688: geni_serial_set_termios: 898000.serial: baud=8000000 bpc=8 ...
```

读法：`115200` 只出现在 **19845.45–19845.57 的外设（Peach）固件下载阶段**（阶段内正常值）；
**19847.60 起主机侧就切到 8000000 并保持到收尾**（之后 `dmesg` 还完成了 `brhbtfw20.tlv` 214 KB 下载、
`brhbtnv20.bin`、`QCA setup on UART is completed`，说明 HCI 在该速率下是通的）。
若控制器仍停在 115200 而主机在 8 Mbps，这段下载与 HCI 版本读取必然全错——实际全绿。

---

## 2. 实得值汇总

| 项 | 实得值 | 依据 |
|---|---|---|
| DT `max-speed` | **8000000** | `/sys/firmware/devicetree/base/.../bluetooth/max-speed`（be32） |
| `qcadev->oper_speed` / `hu->oper_speed` | **8000000**（非 0） | `qca_serdev_probe` 的 `oper_speed==0` 提示行**未**出现 |
| `qca_set_baudrate()`（0xfc48）OPER 那次 | **未发送**（函数未被调用） | dyndbg `qca_set_speed` 无运行时命中 |
| `host_set_baudrate()` → serdev 实际值 | **8000000** | tracefs `geni_serial_set_termios: baud=8000000`（终态） |
| 控制器侧速率 | **8 Mbps（0x15 = `QCA_BAUDRATE_8000000`）** | 运行内核 `hci_qca.c:2159` `baud[]={...0x02,0x02,0x15}` + `:2178` `qca_peripheral_request(hu, baud, sizeof(baud), 8000000, true)` |
| 出现 `115200` 的地方 | 外设固件下载阶段的 4 条 termios | 同 §1.3（阶段值，非终态） |

---

## 3. 源码对照（运行内核 vs 已投补丁基线）

**运行内核**（`build/replay-20261129/pristine-7.3.6`，commit `a6726a2def8f`，`git show` 复核）：

| 位置 | 事实 |
|---|---|
| `hci_qca.c:1434-1435` | `case 8000000: return QCA_BAUDRATE_8000000;` ⇒ 8 Mbps 映射**存在** |
| `hci_qca.c:2014` `qca_wcn7861_uses_current_baudrate()` | 按 (soc_id, rom_ver, product_id) 判定「Peach HAL 不发 SetBaudRate」；本机 `0x40210200 / 0x0200 / 0x21` **命中** |
| `hci_qca.c:2345-2352` | 命中时**跳过** `qca_set_speed(hu, QCA_OPER_SPEED)`（与 §1.2 实测一致） |
| `hci_qca.c:2156-2178` `qca_peripheral_setup()` | 用外设命令 `31 00 f1 ff 02 02 15` 让控制器选 8 Mbps，随后 `serdev_device_set_baudrate(8000000)` 并**校验返回值**（`ret != speed ⇒ -EINVAL`） |

**已投 v1 补丁基线**（`patches/upstream/wcn7861-bt-20261205/BASELINE.tsv` = mainline v7.4-rc5，blob `158f294c18902`）：
`qca_get_baudrate_value()` 的 case 到 `3500000` 为止（`git cat-file -p 158f294` 第 1341–1343 行），
`8000000` 落 `default: QCA_BAUDRATE_115200`；该基线**也没有**任何 `qca_peripheral_*` 代码。

---

## 4. 结论

1. **对「本机现役内核」：推翻。** 「DT 写 8000000、实际主机与控制器都落在 115200」**不成立**：
   主机侧实测终态 **8000000**（tracefs），控制器侧由外设命令收到 **0x15 = 8 Mbps** 且其后 214 KB TLV 下载与
   HCI 版本读取全部成功（若两侧不一致不可能走通）。`115200` 只是外设固件下载阶段的过路值。
   根因：本机内核是**本地 D07/Peach 形状**（`qca_peripheral_*` + `qca_wcn7861_uses_current_baudrate()`），
   **不是**已投的 v1 补丁形状。
2. **对「已投 v1 补丁 + mainline v7.4-rc5」：缺陷成立（源码级），但机器人给的形态（"静默停在 115200"）值得改口径。**
   基线映射表无 8 Mbps ⇒ `qca_set_baudrate()` 收到 `QCA_BAUDRATE_115200`(0)（控制器不动），
   紧接着 `host_set_baudrate(hu, 8000000)` 把主机切到 8 Mbps，且该函数**返回 void**（`hci_qca.c:1496` 附近，
   `serdev_device_set_baudrate()` 的 rc 被丢弃）⇒ **两侧速率指令不一致**。按此推断，干净 mainline 上更可能的
   形态是 `qca setup` **硬失败**（后续 HCI 解不出），而不是「仍能通、只是慢 69×」。
   ⇒ 标注：**推断，未上机**（要坐实需把干净 mainline 内核弄上机 = 写槽位，本 lane 只读，不做）。

---

## 5. 恢复 / 回滚（两道）

1. **第一道（已执行并复核）**：`echo 'file hci_qca.c -p' > /sys/kernel/debug/dynamic_debug/control`
   ⇒ `final-check.txt`：`dyndbg hci_qca enabled = 0`；tracefs `termios enable = 0`、`tracing_on = 0`。
2. **第二道**：debugfs/tracefs 位不持久，**重启即自然恢复**（无需任何额外动作）。
3. 收尾设备态与开工一致：`hci0 UP RUNNING`、`errors:0`、`btmgmt info` powered（`final-check.txt`）。

设备侧 `/tmp` 只留 5 个临时脚本（`out/.../run/` 有同一份），不涉持久配置。

---

## 6. 未做 / 残留

- 未上机验证「干净 mainline + v1 补丁」的真实失败形态（需写槽位，越界）。
- 未写 `scripts/trial.sh` record：本轮无部署、无复位（同一 boot 实例内的只读探测），不属 trial 口径；
  设备窗台账 = `scripts/device-lock.sh` 持锁 + 本目录原始日志。（父代理若坚持要 trial 记录，可离线
  `trial.sh record --probe none` 补一条，标签建议 `wcn7861-baud-probe`。）
- 交叉验证「TLV 下载耗时」**不可用于判速率**：`brhbtfw20.tlv` 219 296 B / 22.77 s ≈ 9.6 KB/s，
  由 IBS 逐段握手主导（每段 ~26 ms），与线速无关——已按此剔除，未当作证据。
