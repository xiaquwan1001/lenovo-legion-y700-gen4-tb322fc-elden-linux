# T82 音频/iommu 债收口：`preserve-boot-mappings` 下 SMR mask 定宽 —— 上机 = PASS（SMR 越界 22→0）（2026-12-04 06:4x CST）

> 前置：`archive/20261219-reports-old/t82-0002-smmu-smr-20261204.md`（0002 定性：`SMR mask 0x80 out of range for SMMU (0x2)` 的真因不是 DT 写法，
> 而是 fork 的 `qcom,preserve-boot-mappings` 让 `arm_smmu_test_smr_masks()` 整段跳过）、`archive/20261219-reports-old/t82-preserve-mask-20261204.md`（lane I 出件）。
> 设备：TB322FC / `HA2EXB0E`，起点 = 生产 boot_b（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）。手法 = 零写盘 `fastboot boot`，结束已回生产 boot_b。

## 0. 一句话

本机 fork 打开 `qcom,preserve-boot-mappings` 后 `smr_mask_mask` 只剩固件 SMR OR 出来的 `0x2`，于是**基线就**有 11 个 fastrpc cb + q6apm-dai 的
`iommus`（mask `0x40/0x20/0x80`）被判越界并**整台丢 IOMMU 附件**（22 行）。lane I 的 fork-local 补丁（只在**空 SMR 槽**上写/读回 `SMR[30:16]`、
`VALID` 恒 0、写回原值、不碰 `streamid_mask`/S2CR/CB/sCR0/TLB）把带宽测出来之后：

| 判据 | 基线（生产 vk199） | 本轮件 |
|---|---|---|
| `dmesg \| grep -c "SMR mask .* out of range"` | **22** | **0** |
| `Adding to iommu group` 行数 | 26 | **34** |
| fastrpc `compute-cb@N: Adding to iommu group` | 11 个 cb 被打挂（0 行） | **15** |
| `q6apm-dai … SMR mask` 告警 | 有（0002 那轮实测） | **无**（`q6apm-dai` 行 0 条） |
| `Unhandled context fault` | 0 | **0** |
| 显示 | `card0-DSI-1 connected` | `card0-DSI-1 connected` |
| `phoc` / `--failed` | 1 / 0 | **1 / 0** |
| `device-regression.sh` | 7P/0F/3S | **7P/0F/3S** |

## 1. 件与自证

```
$ sha256sum out/boot-elden-t82-preserve-mask-20261204.img
4947b447b399ec97f0c353ccfaa294b9e17dbb5520a71d82366462c78761cff5   (85,848,064 B)

# 父代理用 scripts/mkbootimg.py read_image() 自拆三段：
kernel  21,087,099 B  7525da06b5805cd05a273ea4…   （本轮新编，只有 preserve-mask 一枚补丁）
ramdisk 64,595,425 B  3282ae6c0c4dbf2de55ad1be…   == out/ramdisk-vk189-extracted.cpio.gz（生产同代）
dtb        153,136 B  8d1468a4d6e0b29a1bd9e9f7…   （生产 DTB，未打 0003）

UTS = 7.3.6-debug-vk189-suspend-ga6726a2def8f（= 在机 /lib/modules 目录名）；assert-kernel-sane rc=0
补丁 = patches-userland/arm-smmu-preserve-mask-20261204/0001-iommu-arm-smmu-measure-smr-mask-width.patch（fork-local，不作上游件）
```

## 2. dmesg 关键对照（原文）

```
# 本轮件
778: [6.374195] platform 6800000.remoteproc:glink-edge:gpr:service@3:dais: Adding to iommu group 16
943: [10.044259] platform 6800000.remoteproc:glink-edge:fastrpc:compute-cb@3: Adding to iommu group 26
# 基线（out/t82-coldboot-20261203-124301/dmesg.txt）
932-955: N×  compute-cb@…: SMR mask 0x40/0x20 out of range for SMMU (0x2)     ← 共 22 行
957:     platform 6800000.remoteproc:glink-edge:fastrpc:compute-cb@3: Adding to iommu group 17
```

## 3. 结论与影响

1. **这是 fork 侧既有债的治本**（不是 0002 的替代）：22 行越界告警归零、11 个 fastrpc cb 恢复 IOMMU 附件（ADSP/CDSP 场景的 fastrpc 映射面因此恢复常态）。
2. **0002 仍不做**（其前提「删覆盖」在这一层修好之后才**可能**重新评估，但那是另一件事：要另证 dtsi 的 `0x80/0x20` mask 语义是否本就该跟上游一致）。
3. 补丁是 **fork-local**；上游没有 `preserve-boot-mappings` 这条 ABI，因此不作为上游件，也不影响 §7 的 M 系列台账。
4. 保留回归：本轮件**不含** 0003/0004（单变量），所以显示路径仍是 DPU master（`context fault` 0 与基线一致）。

## 4. trial 与回程

| 项 | 值 |
|---|---|
| trial | `reports/trials/20261203T224851Z-t82-preserve-mask-20261204.json`（**PASS**）+ 日志目录同名 |
| 回程 | `echo b > /proc/sysrq-trigger` ⇒ 新 boot `11fd6dc8-b267-4d4e-948d-be491b35adbc`，`slot_suffix=_b` |
| 生产态复核 | `SMR mask out of range` 回到 **22**（= 生产件应有行为）、`context fault` 0、`phoc` 1、`--failed` 0 |

## 5. 复跑命令

```sh
sha256sum out/boot-elden-t82-preserve-mask-20261204.img
SER=HA2EXB0E scripts/to-bootloader.sh && fastboot -s HA2EXB0E reboot-bootloader
fastboot -s HA2EXB0E boot out/boot-elden-t82-preserve-mask-20261204.img
scripts/device-ctl wait-ssh 240
ssh root@192.168.7.1 'dmesg | grep -c "SMR mask .* out of range"; dmesg | grep -c "Adding to iommu group"'
scripts/device-regression.sh
```
