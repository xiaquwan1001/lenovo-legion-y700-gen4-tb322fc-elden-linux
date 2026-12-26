# Lenovo Legion Y700 (4th Gen) · TB322FC · SM8750P **"elden"** — Mainline Linux Bring-up

> 联想拯救者 Y700 四代（Lenovo Legion Y700 Gen 4 / 4th Gen）· 机型 **TB322FC** · 代号 **elden** ·
> SoC **Qualcomm SM8750(P) Snapdragon 8 Gen 4/Elite 系** —— 让它跑**功能完整的上游 Linux** 的公开研究工作区。

[![status](https://img.shields.io/badge/status-research%20%2F%20work%20in%20progress-orange)](#-状态诚实版)
[![target](https://img.shields.io/badge/SBC-TB322FC%20%2F%20elden-blue)]()

这是一个**仍在进行、且已知有未解决问题**的 bring-up 项目。我们把**代码、DTS/内核补丁、工具链、
证据日志、以及被推翻的结论**一起公开，方便同机型的人少走弯路，也方便上游评审挑错。

---

## 0. 一句话现状

主线 Linux 当前跟 **stable 点版本**（7.3.6）。这块板子上大多数子系统已经能工作（显示/GPU 硬渲、触屏、网络/蓝牙、音频、温控、串口、相机出流+拍照、传感器、安卓容器主链路…），日常已可日用。

**这个仓库不是“刷机教程”，是研究记录。** 刷机有变砖风险，责任自负。

---

## 1. 设备（关键词速查）

| 项 | 值（速查副本；权威口径用 `git log -3 -- device/docs/DEVICE/README.md` 复核） |
|---|---|
| 商品名 | Lenovo Legion Y700 第四代 / **Legion Y700 Gen 4** / 4th gen |
| 型号 | **TB322FC** |
| 项目代号 | **elden** |
| SoC | **Qualcomm SM8750(P)**（骁龙 8 至尊版 / 8 Elite，8 核 + Adreno 830） |
| 面板 | 8.8" 3K（1904×3040）**bonded 双 DSI + CPHY + DSC**，Novatek NT36536（CSOT PP8807HB1-1） |
| 存储/内存 | UFS 4.0，A/B 双槽（容量**按单元**不同；单元台账用 `git log -3 -- device/docs/DEVICE/README.md` 复核） |
| 目标 | **上游 Linux**（非 Android、非厂商内核），并**按模块向上游提交** |

> **SSOT**：机型规格的权威口径以 `git log -5 -- device/docs/DEVICE/README.md` 与仓内证据为准；本表只是公开门面的速查副本。
> 单元台账（U1/U2）与分区/槽位口径同样以 `git log -5 -- device/docs/DEVICE/README.md` 为准。

---

## 2. 目标（按优先级）

> **SSOT**：目标定义与逐项状态以 `git log -5 -- AGENTS.md` 与 taskboard 为准。
> **目标速览**：G1 完整 Linux + 上游化 · G2 安卓容器（主路线 droidloom，Waydroid 冷备）· G3 x86 模拟 · 拓展 UEFI/Gunyah

---

## 3. 当前状态

| 目标 | 状态 | 一句话 |
|---|---|---|
| G1 驱动 bring-up | 多数驱动已工作，日常线 stable 7.3.6 | 在机槽位用 `device/scripts/device-ctl who` 现查 |
| G2 安卓容器 | 主链路已通 | Waydroid 图形/内核/GAPPS/代理可用；音频、输入法、相机预览已验收；Play Integrity/Widevine 收口中 |
| G3 x86 模拟 | PoC 已失效；Steam 原生客户端曾到登录界面，当前不可复现 | 端到端未上机 |
| 拓展 UEFI 间接引导 | GRUB 菜单真机 PASS | p71 `fastboot boot` 进菜单并起 Linux；写盘形态未上机 |

**已工作**：显示/GPU 硬渲、触屏、WiFi/BT、USB、音频、温控、CDSP、DP、相机出流、持久根 + Phosh 自启、A/B 槽、容器传感器/音频/输入法/相机预览、桌面深色模式/亮度/自动旋转。

**未解决 / 正在查**：逐条证据见各主题的 `reports/` 与 `pitfalls/`（索引 `git log -3 -- device/pitfalls/PITFALLS-INDEX.md`；查询 `device/scripts/pitfall query`）。

---

## 4. 仓库地图（按主题分仓）

| 路径 | 内容 |
|---|---|
| `device/` | 怎么和设备打交道：设备/分区/槽位口径（`device/docs/`）、刷机/构建/设备控制脚本（`device/scripts/`）、踩坑（`device/pitfalls/`）、报告（`device/reports/`）、镜像产物（`device/out/`，不入库） |
| `distro/` | 设备上装什么：Linux 发行版根构建面（`distro/rootfs/`）、initramfs 真源（`distro/initramfs/`）、用户态固化包（`distro/packaging/elden-userland/`）、Mobian 下游打包与协作备料（`distro/mobian/`） |
| `kernel/` | 内核各子系统：`display/` `dts/` `audio/` `wifi-bt/` `camera/` `usb/` `power/` `thermal/` `haptics/` `sensors/` `storage/` `interconnect/` `virtualization/` `general/`；构建与配置 `kernel/build/`；上游投递 `kernel/upstream/` |
| `uefi/` | UEFI 固件与引导链（Project Mu/Silicium 补丁与配方、ABL 槽/GPT/BCB、ESP/GRUB、双系统菜单；入口 `uefi/README.md`） |
| `Android/` | 原生 Android（ZUXOS / 原厂 a/b 槽 / ABL/GPT / super / 双系统重部署，入口 `Android/README.md`） |
| `phosh/` | 桌面栈，按上游组件分 `shell/` `phoc/` `stevia/` `pms/` `gtk/` `ux/`，主题级构建/部署脚本在 `phosh/scripts/` |
| `droidloom/` | droidloom 安卓容器（主路线） |
| `waydroid/` | Waydroid 安卓容器（冷备）+ 网络/OTA 资源 |
| `atl/` | Android Translation Layer（ATL）用户态 |
| `ime/` | 中文输入法 / fcitx5 / rime / OSK 相关 |
| `gaming/` | x86 模拟 / Steam / Limbus / 游戏相关 |
| `upstream/` | 全仓上游修复跟进清单与下游退役棘轮（`upstream/README.md`、`upstream/scripts/upstream-watch*.py`）；投递礼仪/文风技能包在 `upstream/etiquette/` |
| `forensic/` | 取证通道（pstore / kexec / kdump / forensic-channel 报告与脚本；入口 `forensic/README.md`） |
| `hostnet/` | 主机侧网络/代理/时间基线脚本与证据（含 `hostnet/waydroid-proxy/`；入口 `hostnet/README.md`） |
| `integrity/` | 安卓容器鉴权/完整性（Play Integrity / Widevine / AppSealing / KSU / ZUXOS 风控面；入口 `integrity/README.md`） |
| `sensors-userspace/` | 传感器用户态（libssc / iio-sensor-proxy / sensorspd；内核态在 `kernel/sensors/`，入口 `sensors-userspace/README.md`） |

每个主题目录内约定：`patches/`（补丁与备料）、`drafts/`（未定稿/上游草稿）、`scripts/`（脚本）、
`reports/`（证据报告）、`pitfalls/`（踩坑条目）、`archive/`（归档），按需另有 `versions/` `reference/`。

---

## 5. 免责与安全

- 本仓库记录的是**研究过程**，镜像/脚本可能**变砖或丢数据**；刷写前务必备份（`device/backup/`）。
- `device/backup/` 下的部分内容对应**已解锁 BL** 的设备与出厂镜像证据，**不要**拿去做与本机型无关的操作。
- 内核/DT 补丁多来自 Linux 主线或社区，遵循其原始许可（多为 **GPL-2.0**）；脚本文档若无特别说明按 **MIT**（许可声明以本段为准）。
- 本仓库**不含**任何凭据、密钥、账号密码；历史中曾出现的一个被截断的网关 key **片段已清理**。

---

## 6. 快速开始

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
