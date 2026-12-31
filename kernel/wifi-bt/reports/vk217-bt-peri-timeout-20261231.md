# vk217：WCN7861 首轮 PERI 超时（2026-12-31）

**5 次 vk217 RAM 启动，4 次完成两轮蓝牙 setup，1 次首轮在 489.289 ms 后返回 `-ETIMEDOUT`。** 失败在 HCI 读版本和主蓝牙固件下载之前，不是配置地址后等待第二次下载超时。驱动直接断电返回，跳过通用重试。到底是哪个短等待超时、为何超时仍未证实。D01 `elden-20261231T033007Z` 保留 0/3，未补跑。

## 先后关系

[本次两轮 dmesg、健康检查与退出码摘录](artifacts/bt-peri-vk217-20261231/pair.txt) · [时间表](artifacts/bt-peri-vk217-20261231/boots.tsv#L64-L74)（µs；同列多次按时间逗号分隔，冒号后为阶段或返回码，`-` 表示没看到该事件）。

| 启动 | 驱动开始 → 第一个关键信号 | 此后 |
|---|---|---|
| `f6b9abf1` | 0.414664 → 0.901557 s 读出 Product ID | 23.935623 s 第一次完成；24.805539 s 确认缺地址，24.811038 s 再 setup，48.260142 s 第二次完成，48.956248 s 地址匹配且上电 |
| `91b48517` | 0.390962 → 0.880251 s `Peripheral setup failed: -110` | 4.177456 s 才执行 `/init`；约 6.403 s 启动 provision，65.979 s 退出 66。没有 Product ID、`brhbtfw20.tlv` 下载、重试、缺地址确认或完成行；180 s 健康检查 72，恢复 0 |

- [地址脚本](../scripts/elden-bt-provision.sh#L25-L60) 与本次夹具 SHA 一致。66 是初始 60 次轮询未满足板载节点和 MGMT 配置条件，**还没有执行 `public-addr`**；没有记录每次查询结果，不能据此断言 sysfs 节点消失。旧 [vk216 的 68](../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/result.md) 是已设置地址、二次下载尚未结束的另一条路径。延长 45 s 等待或重复写地址均不针对本次失败。
- 失败启动中 `bluetoothd` 5.88 仍在约 6.404 s 报管理接口初始化。内核 `net/bluetooth/hci_core.c:1020–1057` 的 `hci_power_on()` 若打开失败，会在清 `HCI_SETUP` 和 `mgmt_index_added()` 前退出；`hci_sock.c:1701–1707` 对 setup 中索引返回无效。这解释了服务能运行而没有可用控制器；不是实读内部标志。
- 同一启动中约 4 s 的 `ath12k` MHI `-110` 是另一条错误，5/5 都有，5/5 后来都有 Wi-Fi `FW_INIT_DONE`。不能拿它当 BT 超时，也不能据此排除更早的共用电源时序影响。

## 驱动能限定到哪里

核对 Linux `304cfe78173c`、原镜像 SHA `361f0e78…`。[H04 调用点](../patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L813-L822) 证明 `qca_power_on()` 已返回成功；失败来自 `qca_peripheral_setup()`。其非零分支复位 PERI 状态并 `qca_power_off()` 后直接返回，不到 `hci_qca.c:2488–2504` 的 `out:`（最多再试 3 次）。运行期 IBS 重发定时器也不负责这里的单发唤醒。不能把没有重试当作三次都已用尽。

[短等待](../patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L601-L623) 和 [两次唤醒](../patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch#L694-L789) 都被同一条错误日志覆盖。489.289 ms **包含上电及此前所有步骤**，不可能耗尽这里的 3000 ms 命令回复或异步通知等待。明示的短超时有三处：

| 诊断标签 | 对应的等待 |
|---|---|
| `wake-version` | 初次发 IBS WAKE_IND，等 WAKE_ACK 100 ms |
| `baud-drain` | 切 8 Mbaud 前轮询 TX 队列空、SENDING 清、无半发 skb，100000 µs；后面的 `serdev_device_wait_until_sent()` 不返回错误码 |
| `wake-tme` | 外设补丁完成或仲裁报告已打补丁后、请求 TME 前的第二次 WAKE_ACK，100 ms |

普通成功样本到 Product ID 耗时 486.893、487.153、488.086、760.636 ms。只比总时长不能反推第二次唤醒丢 ACK。外部函数错误也可能透传。相同 ramdisk 中 5 个所需文件都在：PERI FW/NVM 19884/741 B、TME 56752 B、BT FW/NVM 219296/13319 B。无缺件 `-2` 行；不证明该次已读到具体文件。

## 样本与复核

- 生产 `ada329a2`、active=b 下持独占租约只读回查 journal；97 个 boot 条目中 96 有 Linux 版本事件、73 有目标 setup 事件。按完整 boot ID 分组，截短前检查前缀冲突。其余不计成功。内核用 `_SOURCE_MONOTONIC_TIMESTAMP`，**不用** journal 接收时钟（本例会把起止压成 5.494598→5.498094 s）；用户态用 `__MONOTONIC_TIMESTAMP`。两个查询范围归并结果逐字节相同。vk217 两个 RUN（020934Z 三轮、033007Z 两轮）10 份 60/180 s dmesg 的摘要与各 `events.tsv` 一致，BT 关键事件时间与 journal 一致，不能算 10 次启动。
- [全表](artifacts/bt-peri-vk217-20261231/boots.tsv)：生产 `g0c176e8fd5eb` 63/63、vk215 3/3、vk216 2/2、vk217 4/5 至少一次 UART 完成；不等于配对可用。生产开始于 3.826–4.016 s，驱动标记也不同，不能当作同条件对照。vk215–217 的 `hci_qca.o`、WCN pwrseq 对象分别字节相同。vk216→217 Linux 树只改 `dpu_encoder.c`，没有证据把这一次失败归因为显示改动。原始 7.5 窗口 `f69035c81d74` 的 `hci_qca.c` 没有这套下游 PERI 实现。
- [时间表生成器](../scripts/bt-setup-timeline.py) 的 `--grep` 输出供 `journalctl -g` 过滤。用 `-o json --output-fields=MESSAGE,_BOOT_ID,_SOURCE_MONOTONIC_TIMESTAMP,_TRANSPORT`，限定内核、对应 `elden-vkNNN-bt.service` 的 `_SYSTEMD_UNIT` 和 `UNIT` 三类记录，再把 JSONL 从标准输入送给生成器。私有原始记录不入库。
- [构建与 QEMU 摘要](artifacts/bt-peri-vk217-20261231/checks.txt)：原版 vk217 Image + slim 全链 4/4，只作启动对照。生产设备未重启、未改服务，`bluetoothctl show` 仍为 Powered，租约 free=1。

## 下一次取证

[诊断增量](../patches/candidate-wcn7861-peri-timeout-diag.patch) 只在三处短等待超时时打印标签、队列和 serdev 累计字节快照，不记录载荷，不改变等待、重试或成功判据。快照不是线上的收发证明。独立租约树沿用原 `.config`，`build-kernel.sh drivers/bluetooth/hci_qca.o` 交叉编译、正反试贴及 checkpatch（不查署名）通过。未打包、未上机、未部署，不在正式序列中。

[主机对照](artifacts/bt-peri-vk217-20261231/control.sh) 从原版和诊断版 `hci_qca.c` 提取 arm/request/wake/setup，替换传输、锁、下载与完成等待为[桩](artifacts/bt-peri-vk217-20261231/peri-control.c)。[14/14](artifacts/bt-peri-vk217-20261231/control.tsv) 返回码符合预期，三个短等待仅在诊断版各出一个正确标签，正常、两种长等待、缺件均不误报。不模拟真机时序。复跑：`sh kernel/wifi-bt/reports/artifacts/bt-peri-vk217-20261231/control.sh "$BASE/drivers/bluetooth/hci_qca.c" "$DIAG/drivers/bluetooth/hci_qca.c"`。

需上机：下一独立诊断窗使用新 UTS、全套模块、同一 DT/ramdisk 与夹具；重过成品和 QEMU 门，从生产经 b 槽闸临时启动。首个失败保留标签及原始日志后恢复生产。不在本轮 D01 续跑。若是唤醒，验证有界 WAKE_IND 重发及迟到 ACK；若为发送未排空，先查 serdev TX/流控，不能直接重发波特率命令。若仍只有汇总错误，转查长等待或下层透传。未取得标签前不改地址服务、不笼统整段重放固件。
