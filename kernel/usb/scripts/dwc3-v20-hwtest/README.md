# dwc3 v20 WP3 一次性部署与自主上机采集指南

面向 `kernel/dwc3/usb/drafts/dwc3-v20-20270102/`（4 枚 v20 候选补丁 + 路线 C + 单活口互斥 `-EBUSY`）的真机硬件测试工具链。

核心设计：**一次部署 → 用户自主决定插拔节奏与时间（全程无需主机 SSH 在线）→ 重启回生产核后一键回收并自动评分**。零刷写 boot/GPT/固件；采集服务通过 `ConditionKernelVersion=<v20-UTS>` 与脚本内 UTS 双重门禁，**绝不影响生产内核**。

## 文件组成

- [dwc3-v20-hwtest.sh](../dwc3-v20-hwtest.sh)：主机端统一入口（`prepare` / `deploy` / `boot` / `status` / `collect` / `cleanup`）
- [dwc3-v20-hwtest-collector.sh](../dwc3-v20-hwtest-collector.sh)：设备端 systemd 常驻采集器（POSIX `sh`，落盘 `/var/tmp/dwc3-v20-hwtest/<boot_id>/`，含 `systemd-inhibit` 防电源键/休眠、14 路 kprobe + 3 路 kretprobe 捕获 `-EBUSY = -16`、过滤噪声 dmesg、实时覆盖率看板）
- [dwc3-v20-hwtest-eval.py](../dwc3-v20-hwtest-eval.py)：离线权威判定器（输出 `report.md`、`verdict.json`、`cover-letter-snippet.txt`）
- [dwc3-v20-hwtest-selftest.py](../dwc3-v20-hwtest-selftest.py)：离线单测与沙箱回归（`sh -n`/`bash -n`/`shellcheck` + 采集器沙箱 + 判定器 10 场景矩阵）
- [board-dts-4282ca89.patch](board-dts-4282ca89.patch) / [hwtest.fragment](hwtest.fragment)：WP3 测试专用板级 DTS 与 Kconfig 片段（不进入上游 4 枚系列）

## 极简三步操作

> 若 `device/out/dwc3-v20-hwtest/bundle/` 已由 `prepare` 生成，可直接从第 1 步开始；如需重建候选包，先运行：
> ```bash
> kernel/usb/scripts/dwc3-v20-hwtest.sh prepare
> ```

### 第 1 步：一次性部署（在生产 Linux 下运行，零写盘、不影响日常使用）

```bash
kernel/usb/scripts/dwc3-v20-hwtest.sh deploy
```

该命令在 `device-lock` 保护下完成：
1. 将整套同版 `/lib/modules/<v20-UTS>` 原子部署到平板并读回校验 SHA256；
2. 安装 `/usr/local/lib/dwc3-v20-hwtest/collector.sh` 与 `dwc3-v20-hwtest.service`（绑定 `ConditionKernelVersion=<v20-UTS>`，在当前生产核上不会启动）。

若想部署后立刻 RAM 启动进测试核，可直接加 `--boot --serial <FASTBOOT_SN>`（如 `HA2EXB0E`）。

### 第 2 步：随时启动测试核并自主插拔

当您方便上机时执行（必须显式传序列号，走 b 槽闸 `fb-boot.sh` 零刷写 RAM 启动）：

```bash
SER=HA2EXB0E kernel/usb/scripts/dwc3-v20-hwtest.sh boot
```

等待约 20 秒测试核启动完成（无显示栈**黑屏属预期，请勿按电源键**；服务已自动阻断短按电源键与休眠），此后**可随时拔掉电脑线缆、完全按自己的节奏与顺序完成以下插拔**（每步停留约 5–10 秒，纯拔出停约 3 秒）：

1. **长边 device**：电脑线插长边（约 10 秒）
2. **短边 device（兼测 L→S 顺次换口）**：拔长边 → 停 ~3 秒 → 插短边（约 10 秒）
3. **S→L 顺次换口**：拔短边 → 停 ~3 秒 → 插回长边（约 10 秒）
4. **长边 host**：拔线 → 插 OTG 外设（U 盘/键盘）到长边（约 10 秒）
5. **短边 host**：拔外设 → 停 ~3 秒 → 插 OTG 外设到短边（约 10 秒）
6. **双伙伴重叠 `-EBUSY` 与不自动交接**：
   - 先插稳一个口作为当前活动口（如长边接电脑线或 OTG）；
   - **同时**将第二个伙伴插入另一口（保持 ~5 秒，触发 `usb_hs_mux_set_role() -> -EBUSY` 且不打断活动口）；
   - 保持第二个伙伴不拔，**先拔掉原活动口**（保持 ~5 秒，验证等待口**不会**自动抢占交接）；
   - 再拔掉第二个伙伴（停 ~3 秒）→ **重新插入第二个伙伴**（约 10 秒，验证独立拔插后成功接管）。

可选：测试期间若通过 USB 或 WLAN 连通，可随时只读查看实时勾选进度：
```bash
kernel/usb/scripts/dwc3-v20-hwtest.sh status [--target root@<WLAN_IP>]
```

### 第 3 步：重启回生产核，一键回收与自动评分

测试完成后正常重启回生产内核（例如插长边后执行 `ssh root@192.168.7.1 'sync; systemctl reboot'`），待生产系统重新上线后运行：

```bash
kernel/usb/scripts/dwc3-v20-hwtest.sh collect
```

脚本自动拉取 `/var/tmp/dwc3-v20-hwtest/<boot_id>/` 到 `device/out/dwc3-v20-hwtest/runs/<ts>/`，并生成：
- `report.md`：逐条验收报告（`V0` / `C1L` / `C1S` / `C2L` / `C2S` / `C3` / `C4L2S` / `C4S2L` / `C5a` / `C5b` / `C5c` / `C6` / `C7`）
- `verdict.json`：机器可读判据结果
- `cover-letter-snippet.txt`：全部通过后可直接审阅并填入 `v20-0000-cover-letter.patch` 的 `@@V20_HWTEST_PENDING@@` 实测段（未全绿则显式输出 `BLOCKED` 与缺项列表）

### 测完清理（可选）

确认日志已回收并归档后，一键清理设备上的临时采集服务与 v20 模块目录（加 `--purge-logs` 可一并清设备端日志）：

```bash
kernel/usb/scripts/dwc3-v20-hwtest.sh cleanup
```
