# Lenovo Legion Y700 (4th Gen) · TB322FC · SM8750P **"elden"** — Mainline Linux Bring-up

> 联想拯救者 Y700 四代（Lenovo Legion Y700 Gen 4 / 4th Gen）· 机型 **TB322FC** · 代号 **elden** ·
> SoC **Qualcomm SM8750(P) Snapdragon 8 Gen 4/Elite 系** —— 让它跑**功能完整的上游 Linux** 的公开研究工作区。

[![status](https://img.shields.io/badge/status-research%20%2F%20work%20in%20progress-orange)](#0-一句话现状)
[![target](https://img.shields.io/badge/SBC-TB322FC%20%2F%20elden-blue)]()

---

## 0. 一句话现状

生产 Linux 可日用，候选内核单独验收。[1 月 2 日轮值复盘](device/reports/experiments-review-20261224.md) · [日用验收原表](kernel/build/drafts/vk214-daily-acceptance.md)。生产机的显示、触控、网络、音频和相机读数不能代替新批实测。

**这个仓库不是"刷机教程"，是研究记录。** 刷机有变砖风险，责任自负。

---

## 1. 设备（关键词速查）

| 项 | 值 |
|---|---|
| 商品名 | Lenovo Legion Y700 第四代 / **Legion Y700 Gen 4** / 4th gen |
| 型号 | **TB322FC** |
| 项目代号 | **elden** |
| SoC | **Qualcomm SM8750(P)**（骁龙 8 至尊版 / 8 Elite，8 核 + Adreno 830） |
| 面板 | 8.8" 3K（1904×3040）**bonded 双 DSI + CPHY + DSC**，Novatek NT36536（CSOT PP8807HB1-1） |
| 存储/内存 | UFS 4.0，A/B 双槽（容量**按单元**不同；单元台账用 `git log -3 -- device/docs/DEVICE/README.md` 复核） |

---

## 2. 仓库地图（按主题分仓）

| 路径 | 内容 |
|---|---|
| [device/](device/README.md) | 怎么和设备打交道：设备/分区/槽位口径（`device/docs/`）、刷机/构建/设备控制脚本（`device/scripts/`）、踩坑（`device/pitfalls/`）、[设备报告](device/reports/README.md)、[工作树整合记录](device/reports/repo-slim-audit-20261230.md)、镜像产物（`device/out/`，不入库） |
| [distro/](distro/README.md) | 设备上装什么：Linux 发行版根构建面（`distro/rootfs/`）、initramfs 真源（`distro/initramfs/`）、用户态固化包（`distro/packaging/elden-userland/`）、Mobian 下游打包与协作备料（`distro/mobian/`） |
| [kernel/](kernel/README.md) | 内核各子系统：`display/` `dts/` `audio/` `wifi-bt/` `camera/` `usb/` `power/` `thermal/` `haptics/` `sensors/` `storage/` `interconnect/` `virtualization/` `general/`；构建与配置 `kernel/build/`；上游投递 `kernel/upstream/` |
| [uefi/](uefi/README.md) | UEFI 固件与引导链（Project Mu/Silicium 补丁与配方、ABL 槽/GPT/BCB、ESP/GRUB、双系统菜单） |
| [Android/](Android/README.md) | 原生 Android（ZUXOS / 原厂 a/b 槽 / ABL/GPT / super / 双系统重部署） |
| [phosh/](phosh/README.md) | 桌面栈（[Stevia 单屏旋转复核](phosh/stevia/reports/stevia-353-maskcap-20261231.md)），按上游组件分 `shell/` `phoc/` `stevia/` `pms/` `gtk/` `ux/`，主题级构建/部署脚本在 `phosh/scripts/` |
| [droidloom/](droidloom/README.md) | droidloom 安卓容器（主路线） |
| [waydroid/](waydroid/README.md) | Waydroid 安卓容器（冷备）+ 网络/OTA 资源 |
| [atl/](atl/README.md) | Android Translation Layer（ATL）用户态 |
| [ime/](ime/README.md) | 中文输入法 / fcitx5 / rime / OSK 相关 |
| [gaming/](gaming/README.md) | x86 模拟 / Steam / Limbus / 游戏相关 |
| [upstream/](upstream/README.md) | 上游评审记录与邮件通道、修复跟进和下游退役 |
| [forensic/](forensic/README.md) | 取证通道（pstore / kexec / kdump / forensic-channel）、[QEMU 串口与 UFS 重启对照](forensic/reports/h2-c1-ufs-acm-20270101.md) |
| [hostnet/](hostnet/README.md) | 主机侧网络/代理/时间基线脚本与证据（含 `hostnet/waydroid-proxy/`） |
| [integrity/](integrity/README.md) | 安卓容器鉴权/完整性（Play Integrity / Widevine / AppSealing / KSU / ZUXOS 风控面） |
| [sensors-userspace/](sensors-userspace/README.md) | 传感器用户态（libssc / iio-sensor-proxy / sensorspd；内核态在 `kernel/sensors/`） |

**进度按轮次读。** 超过 14 天的读数、方案、补丁和脚本只说明当时做过什么。看设备以同机读回为准，看代码以当前构建和测试为准。分仓、复制或改索引不算复验。[轮换记录与取回方法](device/reports/rotation-decision-20270102.md) · [资产入口](device/docs/RESOURCES/README.md)

---

## 3. 免责与安全

- 本仓库记录的是**研究过程**，镜像/脚本可能**变砖或丢数据**；刷写前务必备份（`device/backup/`）。
- `device/backup/` 下的部分内容对应**已解锁 BL** 的设备与出厂镜像证据，**不要**拿去做与本机型无关的操作。
- 内核/DT 补丁多来自 Linux 主线或社区，遵循其原始许可（多为 **GPL-2.0**）；脚本文档若无特别说明按 **MIT**（许可声明以本段为准）。
- 本仓库**不含**任何凭据、密钥、账号密码；历史中曾出现的一个被截断的网关 key **片段已清理**。

---

## 4. 快速开始

```sh
# 目录
git ls-files 'device/docs/DEVICE/*'          # 设备/分区/槽位口径
git ls-files 'device/docs/RUNBOOK-BRINGUP/*' # 从解锁到起桌面的操作手册
git log -3 -- device/pitfalls/PITFALLS-INDEX.md # 动手前扫坑

# 内核构建（需 aarch64 交叉工具链 + ccache；见 device/scripts/env-build.sh）
kernel/build/scripts/build-kernel.sh
# 打包 boot.img
VERSION=<tag> device/scripts/build-boot.sh
```

---

## 5. 构建环境

[构建环境脚本](device/scripts/env-build.sh)读取[内核树指针](kernel/general/patches/current-tree)。宿主工具、源码树、缓存和设备上的服务不随 Git 检出；旧报告中的本机路径和工具版本不代表当前可用。
