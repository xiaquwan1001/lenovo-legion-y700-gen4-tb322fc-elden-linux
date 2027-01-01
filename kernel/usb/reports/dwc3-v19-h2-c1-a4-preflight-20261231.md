# H2-C1 A4.1：UFS 同核对照离线准入（2026-12-31）

**0/2 可计入的 UFS C0/C1，0 次新增上机，禁止由本次审查转真机。** 7 项清单、1516 项模块名册、11 项源码和脚本文本钉住；[A3.4 虚拟机](../../../forensic/reports/h2-c1-a3-ufs-pair.md)三轮复核 ARM/GO 3/3，串口与严格 LINE 2/2，另一次保留 ARM。合成回归 8/8 组。没有重新读取镜像、模块、分区或访问设备；**该 2026-12-31 审查基线没有新跑 QEMU**。H2-C1 根因未证实，未部署。普通稳定上机放行不覆盖下述实验性存储关机改动。

## 夜间接力补充（2027-01-01；仍是离线证据，未改变放行结论）

- **UFS late 变体 QEMU：5/5 PASS**。使用当前 `device/out/h2-ufs-late/k/arch/arm64/boot/Image` 与 bundle 中 `h2_blk_late.ko`，新建独立工作目录和 virtio-blk 文件；`restart` 2/2 取得独立 PL011 `reboot: Restarting system` 并通过 `guest-reset`，`command`/`poweroff`/`no-time` 负臂按预期无 LINE，分别通过 `guest-reset`、`guest-shutdown`、`guest-reset` 判据。证据：[late-qemu.txt](../../../forensic/reports/artifacts/h2-c1-ufs-late-20270101/late-qemu.txt)、[inputs.sha256](../../../forensic/reports/artifacts/h2-c1-ufs-late-20270101/inputs.sha256)。
- **同 Image UEFI/GRUB full-chain：4/4 PASS**。`device/scripts/qemu-full-chain-smoke.sh --keep` 以该 Image 和 `device/out/initramfs-slim.cpio.gz` 复核 Linux version、EFI-stub、`/init`、ramfb fbcon 四条判据；证据：[fullchain.txt](../../../forensic/reports/artifacts/h2-c1-ufs-late-20270101/fullchain.txt)。这只是启动链对照，不是 UFS 变体准入。
- **宿主离线回归：8/8 + 40/40 PASS**。`h2-ufs-late-verify-test.py` 8/8，`hs-mux-h2-a4-preflight-test.py` 8/8，`hs-mux-h2-ufs-late-test.py` 40 isolated cases；`bash -n`/ShellCheck 亦通过。`hs-mux-h2-a4-preflight.py` 仍按设计返回 `rc=1`：`VETO: no reviewed UFS C1 delta, healthy-control runner or recovery rehearsal`。命令与结果索引：[commands.txt](../../../forensic/reports/artifacts/h2-c1-ufs-late-20270101/commands.txt)、[result.txt](../../../forensic/reports/artifacts/h2-c1-ufs-late-20270101/result.txt)。
- **真机只读基线**：经 `dev-lease --mode read` 复核，设备仍为生产 vk189、active `_b`、pstore 0、port0 单伙伴、UDC configured/high-speed、`h2_hold` absent；未部署、未写盘、未重启。期间发现过 stevia 任务的短暂仓库锁，重新查询已为 free；没有接管或干预该任务。

上述新增 QEMU 和主机回归只能补强夹具/启动链证据，不能把 A4.1 变成 A4.C 放行，也不能替代同机同容量 GPT 双表及专用 pstoredump 备份、健康编排、人工救援演练或逐轮授权。**不得自动进 A4.C、A4.F 或 timeout1。**

[A4.7 健康对照回放](../../reliability-next/usb-recovery/reports/h2-c1-ufs-healthy-20270101.md)另按 ufs2 钉点联验探针、双链路、关机观察与块见证导出。只演练合成配对，不改变本页 ufs1 抽核和否决结论。

## 跳过，不是延后补调

[补丁](../patches/h2-ufs-late/0001-h2-ufs-late-variant.patch)中条件包住了 `pm_runtime_get_noresume`、`pm_runtime_barrier`、`shutdown_pre` 和总线/驱动 `shutdown` 整段。置位后按 **driver 名 ufs_device_wlun 或 bus 名 virtio** 跳过，不只匹配目标分区，virtio 也不限于块设备。没有排队、保存待调设备或在 commit 后补调。`kernel_restart()` 在 `kmsg_dump` 后调一次 hook，直接走 `machine_restart`。不能说整个 UFS 栈都活着、没有并行 PM、或 poweroff 也会调用 commit。

[模块](../../general/drafts/h2-ufs-late/h2_blk_late.c)先解析 dev_t、写 ARM，后安装 hook 并置位，无卸载路径。`put_frame` 的 512 B 写、fsync 和立即复读不等于掉电持久化；晚期 `commit` 没把写失败反馈为复位失败。跨启动读到严格帧只证明该次可读，不证明旁路 shutdown 对其他 LUN、安全下电或后续写无影响。硬复位、卡住或 PM 竞态可只留下 ARM、诊断帧、残帧甚至无帧。**缺 LINE 不说明卡在哪，读到 LINE 不代表已复位。** 两个新臂都要启用同一见证；即使新臂配对成立，也不能拿它补原 C1 的缺行，不能把存储时序扰动当成串口效应。

## 输入钉点与缺口

[预检](../scripts/hs-mux-h2-a4-preflight.py) `IMAGE/MANIFEST/BOOT/PINS` 存放完整摘要；[A2 哈希账](../../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/hashes.txt)、[A3.4 输入](../../../forensic/reports/artifacts/h2-c1-a3-ufs-pair/inputs.json) 为独立交叉项。下表按本地 `device/out/h2-ufs-late/bundle/SHA256SUMS`（`fb2d80637de9f655dd8098d8d95bc4aa3e31957b34ff1d36cdb793147407a331`）逐项抄录，**只复算了两份文本清单自身**，未验证包内二进制。原始 [C1 清单](artifacts/dwc3-v19-h2-c1-20261229/pack.txt)和 [A2 nosplash 清单](artifacts/dwc3-v19-h2-c1-a2-20261231/pack.txt) 都不是这套输入。

| UFS 项 | SHA-256 |
|---|---|
| 未压缩 Image | `2bfa6a63203cbcef6270100ea48c2d80b3c03185cdb57a4bbe5989a62d433525` |
| readback/kernel | `9e325de4a3698a94fe8e4457037e8fcb16de629fe8b92c9afa2843cc4ce83189` |
| readback/ramdisk | `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e` |
| readback/dtb | `ef23db0dce49a2ab4bcb93b52b27ff8e688be6c6ac225fd8d32355e394304924` |
| boot-h2-ufs1.img | `42f0bc4ab3ff40a19af8a48258258d2e4286c65ab6c2c4aaf47f3818cb378424` |
| h2_blk_late.ko | `8d2414bd668efc8a2fd462b9bbd2e2cffc3dfad413f0cc49205b30c4f207a563` |
| modules-h2-ufs1.tar.gz | `2df02b9af63d47fa0330fad57619b87503284df18c9e2aaad48d79bfe5593480` |
| h2.sha256 | `b35fe12c625695d44bfb5b981dbdfe36591e8ecf3f47b651209f77e4b94d5643` |

| 项 | 本轮核对与否决门 |
|---|---|
| 新核身份 | `7.4.0-rc7-h2-c1-ufs1+` ≠ `7.4.0-rc7-h2-c1-1229+`。ramdisk/DTB 摘要相同不够；新核 Image、压缩载荷、模块 tar、逐项清单、见证 ko 和 vermagic 必须另验。A4.0 `sha256sum -c SHA256SUMS` 只比包内自述，不能替代外部钉点。A2 哈希账中控制脚本、帧 CLI 是历史版，不是当前 `PINS`。 |
| C0/C1 参数 | 只有候选 C0，未见 UFS C1。`IGNORE_BOOT=None`，从不信任候选自报摘要。须另做 v2 窗外逐字节全等、窗内仅新增一个 `plymouth.ignore-serial-consoles`，独立复核后再固化。当前 `CMD` 取原 C1 参数预期，不声称读过 UFS 头。两轮实测平台尾也须一致；禁 `nosplash`、第二个开关或 console 变化。旧版[分类器](../scripts/hs-mux-h2-a1-check.py)不改。 |
| 健康对照 | [A4.0](../scripts/hs-mux-h2-ufs-late.sh)仅普通重启，非 [A1](dwc3-v19-h2-c1-a1-causal-plan-20261230.md) healthy held→正常 release。没有完整 observe/normal/high、独立采样/trace、同轮设备 GO、实测 cmdline；devfreq 状态仅打印。旧 [gate](../scripts/hs-mux-h2-lab-gate.sh)、[probe](../scripts/hs-mux-h2-lab-device.sh)、[trace 启动器](../scripts/hs-mux-h2-shutdown-trace.sh) 都锁旧 UTS，旧 [lab](../scripts/hs-mux-h2-lab.sh) control 分支也未启动独立 trace。不能串接两套 reboot/trap 或打开原白名单。 |
| 同轮观测 | 另需固定同一 sampler/drain 二进制、用户态与服务、同机同容量同宿主口和线序、port0 device/sink、port1 空、GPIO29 low、NCM 480 + WLAN。单次独立 challenge，ARM 联验后才可见 GO 与唯一 WLAN 请求；复位后 LINE 必须通过 [A3.2](dwc3-v19-h2-c1-a3-frame.md)，记录数 1–16、扫描 <5 ms、floor ≥ ARM.end。须有同 RAM 的 Plymouth 启动、final、reboot.service、reboot.target、journal-stopped、两类符号栈、trace 边界及新生产读回清理。不能把健康 release 的 DCTL 规则照搬成 fenced 全程 RS=0。 |
| 恢复 | 依 [A4.0 隔离表](dwc3-v19-h2-c1-a4-recovery-20261231.md)先核同机几何、GPT 双表、专用 pstoredump 125829120 B 全备、首扇区、回滚单。实写前后需独立复读；只有已归属帧、尾部全等、生产身份和备份仍匹配才可恢复，回读全量 SHA。禁止 GPT 写。190 s 自请求起算，失联不重发，人工回生产不计自动。任何不符保留私有原件、锁和 STOP，停自动操作；现无独立救援后恢复演练，不做风险轮。 |

## 离线复跑与下一步

从仓根进入主题，运行[测试](../scripts/hs-mux-h2-a4-preflight-test.py)：

```sh
cd kernel/usb
python3 -B scripts/hs-mux-h2-a4-preflight-test.py
python3 -B scripts/hs-mux-h2-a4-preflight.py --audit-only
python3 -B scripts/hs-mux-h2-a4-preflight.py  # 必须 VETO，rc=1
python3 -B scripts/hs-mux-h2-a4-preflight.py --pair ../../forensic/reports/artifacts/h2-c1-ufs-late-20261231/device  # 同样 rc=1
```

`--audit-only` 依赖当前本地清单、A1/A2 和 A3.4 文本，缺件返回非零。它只复核历史身份、串口和帧，不重算等待长度。回归不需要设备或二进制；初次 7/8，重复 GO 变异误用原序列，改成真正插入重复 GO 后 8/8。原包目录缺 UFS 清单、A2 普通轮缺成对导出，两者均拒绝。

`--pair` 是**拟议文本契约**，样本见测试 `fixture()`，不是现有采集器。合成正例仅在测试进程替换空钉点；检查清单混用、跨 UUID/历史身份、错序、缺采样、坏帧、缺备份回执、人工/超窗、链路漂移等。自报事件序列、摘要、恢复声明均不能证明原件存在、真实 GO 时序或终态，故即使补齐也不输出真机放行。下一项另做离线包字节复核与 UFS 专用健康编排夹具，核实实际探针与 lockdep、双链路、单次请求、模块/暂存清理、回生产 `_b`/pstore 0/Off/4/锁释放，并先解决跳过 shutdown 的存储风险。**不得自动进 A4.C、A4.F 或 timeout1。**
