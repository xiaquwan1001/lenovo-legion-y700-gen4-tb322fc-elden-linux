# USB 恢复（B）

本叶保存 USB 停机、隔离失败、负例与恢复读回的原件；附件、脚本、补丁和硬件验收记录仍留在原路径，不复制。

| 报告 | 内容 |
|---|---|
| [H2-C1 UFS 离线准入 A4.1](../../usb/reports/dwc3-v19-h2-c1-a4-preflight-20261231.md) | [帧回放](../../usb/reports/dwc3-v19-h2-c1-a3-frame.md)与[配对实验](../../../forensic/reports/h2-c1-a3-ufs-pair.md)是取证对照，不能替代真机健康轮或救援演练 |
| [H2-C1 UFS 同核对照 A4.2](reports/h2-c1-ufs-bundle-decision-20270101.md) | 两份 v2 镜像只差 32 B，核对模块、依赖与 QEMU 启动；跳过存储关机，禁止无人值守上机 |
| [H2-C1 UFS 补调关机 A4.3](reports/h2-c1-ufs-deferred-shutdown-20270101.md) | 0002 补丁：commit 后补调 deferred shutdown，QEMU 5/5；真机 0 次、未部署 |
| [H2-C1 UFS2 包离线复核 A4.4](reports/h2-c1-ufs2-bundle-20270101.md) | ufs2 本地包 7/7、模块 1513、full-chain 4/4；真机 0 次、未部署、未授权 |
| [H2-C1 QEMU UFS-PCI A4.5](reports/h2-c1-ufs-pci-20270101.md) | 两版均能写 LINE 并复位，WLUN 关机 ufs1 0/5、ufs2 5/5；另组复跑一致，未上机 |
| [H2-C1 UFS 跨启动恢复 A4.6](reports/h2-c1-ufs-recovery-20270101.md) | QEMU 两组各 4/4：正常与中断后恢复、相邻或末字节变化时零写入；未上机 |
| [H2-C1 UFS2 健康对照 A4.7](reports/h2-c1-ufs-healthy-20270101.md) | 旧核两轮回放一致，16/16 冲突拒收；本项只做离线回放及 UFS2 合成配对，真机另计 A4.C |
| [H2-C1 QEMU ACM 断开与重绑 A4.8](../../../forensic/reports/h2-c1-ufs-acm-20270101.md) | 先导 5 个客体 4 个复位、1 个截止仍为 ARM；定时配对延到 165 s 后 2 个 sham 仍为 ARM、2 个 bind 恢复写入并复位，服务路径分 Started 与 timeout/SIGKILL；追加 6 轮 PTY 探针中 4 轮默认配置见成功 TIOCCONS 与 PID1 写余量归零，2 轮 `plymouth.nolog` 无 TIOCCONS 且经超时清理后复位。QEMU 对照，真机根因未证实 |
| [H2-C1 UFS2 真机健康对照 A4.C](../../usb/reports/dwc3-v19-h2-c1-a4-c-device-20270101.md) | 截至 17:05：C0 恢复读回 4/4，严格 LINE 2/4，全项合格 1/4；C1 探针前回退，合格 0 次，连续配对 0 对。生产未部署变体 |
| [H2-C1 派发与 C2 复核](../../usb/reports/dwc3-v19-h2-c1-a3-dispatch-20261231.md#2027-01-01-第二批取证与-c2-复核) | 4 次恢复仅 1 次全过，暂不重开健康配对；C1 回退与 C0 晚期打印分开调查 |
| [B2 后继 ABL](../../usb/reports/dwc3-v19-h2-c1-a4-abl-20270101.md) · [B4 RAM 快照](../../usb/reports/dwc3-v19-h2-c1-a4-snapshots-20270101.md) | 后继均报 PSHOLD；96 轮仅回退轮缺 dmesg，不能定位复位 |
| [B3 早期见证](../../usb/reports/dwc3-v19-h2-c1-a4-early-20270101.md) · [B5 私有接口](../../../forensic/reports/h2-c1-early-unit-20270101.md) · [B6 真实 udevd](../../../forensic/reports/h2-c1-early-udevd-20270101.md) | 跨核 pstore 后端不同；两组隔离 QEMU 各 3/3 取得激活前后样、2/2 迟到仅回读，B6 不测跨启动留存 |
| [B7 独立文件](../../../forensic/reports/h2-c1-early-file-20270101.md) · [B8 采样复算](../../../forensic/reports/h2-c1-early-samples-20270101.md) · [B9 共块与恢复](../../../forensic/reports/h2-c1-early-ext4-20270101.md) | 2 轮正常卸载后读回真实激活记录，1 轮迟到只认领；未证实突断留存或真机复位来源 |
| [B10 未卸载双视图](../../../forensic/reports/h2-c1-early-cut-20270101.md) | 36 个隔离客体。ordered 同步 2/2 原件已有事件，跳过同步 2/2 恢复后仍仅准备槽；另设数据日志对照 2/2 仅恢复后见事件。未证实介质断电留存 |
| [B11 同轮 journal 尾与 udevd 激活](../../../forensic/reports/h2-c1-early-clock-20270101.md) | 无盘 QEMU 普通轮 3/3 激活晚于早读尾，0/3 晚于末读尾；迟到 1/1 仅回读，不补真机回退轮 |
| [B12 宿主消费账](../../../forensic/reports/h2-c1-early-ledger-20270101.md) · [B13 双阶段切根](../../../forensic/reports/h2-c1-early-handoff-20270101.md) | 可信单机账 16 次读回后均拒绝重发；无盘 QEMU 直接移交 2/2 有回执，覆盖 `/run` 后 0/2。真机留存未证实 |
| [B14–17 切根、父 LUN 与缓存标识](../../../forensic/reports/h2-c1-early-root-20270101.md) · [B7.HW](../../../forensic/reports/h2-c1-early-file-20270101.md#b7hw-后续上机) | B11–17 普通与优化各 53/53，三启动真机归属 0 组。[B18 生产实读](../../../forensic/reports/h2-c1-early-cache-device-20270102.md)仅 EUI，合格 NAA 0；早期 `t-20270101-906553` 不再按 B17 推进，晚期 `t-20270102-5e941e` 另审包，均不重开 A4.C |
| [K2 诊断增量](../../usb/reports/dwc3-v19-h2-c1-a4-tail-debug-20270101.md) · [K3 QEMU](../../../forensic/reports/h2-c1-tail-qemu-20270101.md) | 只多读非末命中后的第一条，2 组各 9/9；诊断仍拒收，未部署 |
| [H2-C1 B1 启动回退取证](../../usb/reports/dwc3-v19-h2-c1-a4-boot-evidence-20270101.md) | 两次 C1 实参相同；回退轮日志至 8.628183 s，后继有 EXT4 恢复和 journal 异常关闭记录。支持非正常收尾，复位源未证实 |
| [H2-C1 K1 晚期诊断帧](../../usb/reports/dwc3-v19-h2-c1-a4-tail-20270101.md) | C0 #3、#4 都命中重启行但不是末条。旧帧未记录命中位置或下一条，无法确定后继条数与写者；仅提出诊断扩展，不改变严格 LINE |
| [Held-C VBUS 反例](reports/dwc3-v19-h2-held-c-20261229.md) | 单口注入下 VBUS 撤销与通知合并的反例 |
| [DD 模型（12-30）](reports/dwc3-v19-h2-dd-model-20261230.md) | 58 例 DD 轨迹检查，保留 S1 重叠拒绝 |
| [普通断开对照](reports/dwc3-v19-h2-single-20261229.md) | 12 次单伙伴实机停机与重启 |
| [Held-A 原型](reports/dwc3-v19-h2-held-a-20261229.md) | 宿主用例、ARM64/QEMU 准备，不含实机 held |

[DD 接口夹具](../../mainline-next/usb/reports/dwc3-v19-h2-dd-interface-20261229.md) 与 [12-29 的 39 例旧模型](../../mainline-next/usb/reports/dwc3-v19-h2-dd-model-20261229.md) 归主线替换证据，留在 `mainline-next/usb`。Held-B 的 [60 轮实机对照](../../usb/reports/dwc3-v19-h2-held-b-20261229.md) 因未完成硬件任务与脚本仍引用，**原位保留**，未完成验收前不搬。

任务板 `t-20261230-3c2850`（HW-01）和 `t-20261230-835364`、`t-20261230-c65589`（HW-02/05）按旧文件名记验收入口，未改运行任务；本 README 是旧路径到现件的唯一对应表。迁移只改 Markdown 链接，不改变这些报告中的未解结论、证据哈希或硬件验收状态。
