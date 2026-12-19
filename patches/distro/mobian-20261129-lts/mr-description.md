# MR: `mobian-sm8750-7.2` — Lenovo Y700 Gen 4 (TB322FC / "elden", Qualcomm SM8750)

> **状态：备料，未投递。** 投递仍需用户/账号放行（T41 未批；外发三前提照项目口径）。
> 目标仓库：`salsa.debian.org/Mobian-team/devices/kernels/qcom-linux`（镜像 `gitlab.com/mobian1/qcom-linux`）。
> 分支命名先例：`mobian-sdm670-7.3` / `mobian-sc7280-7.3` / `mobian-sm6350-7.2` ⇒ 本分支 `mobian-sm8750-7.2`。

## 0. TL;DR

为 Mobian qcom-linux 新增 SM8750（Snapdragon 8 Elite）设备 **Lenovo Y700 Gen 4（TB322FC）** 的 7.2 LTS 内核分支
`mobian-sm8750-7.2`：基于 **v7.2.15**， carrying elden 使能面（板级 DTS + DRM/MSM DSI + iris vdec + ath12k + wl2868c
regulator + camss csiphy 2.4 + haptics + coresight 等，162 files / +16334 −719），附 Mobian 风格 `debian/` 打包
（Source: linux，二元包 `linux-image-7.2-sm8750` / `linux-headers-7.2-sm8750`，arm64，交叉构建已验证出件）。

## 1. 分支形状

- 基点：**v7.2.15**（kernel.org，tar.xz sha256 `d0f6b1d7324c937ccaeb5c4ca7084bfcf71db2edb3e2d3a31f0ad83a681809ab`）
- 使能 payload：与 `freeze-lts` HEAD `b3cf537fb` 同树（commit 史：pristine import → payload v2（8 处冲突逐条裁决）→ DSI PLL → dirty-16 → iris 7.2.15-API 适配 4 文件）
- 打包 commit：`debian: add Mobian-style packaging for sm8750 (7.2.15-1)`
- `debian/` 模板依据：Mobian `qcom-linux` 分支 **`mobian-sdm670-7.3`** HEAD **`3c1fc08f4`**（"d/changelog: release version 7.3.6-1"，salsa，只读 clone 于 `external/qcom-linux-sdm670-7.3/`），改点：
  - `KVER=7.2`、`KVENDOR=sm8750`；`Source: linux`（本 MR 备料口径；Mobian 先例是 `linux-7.2-sm8750`，一行 sed 可切回）
  - 二元包：`linux-image-7.2-sm8750`、`linux-headers-7.2-sm8750`（arch arm64，`Provides: wireguard-modules`）
  - `debian/config/arm64/config.elden` = 设备 config 片（在机 `.config` 全量，`olddefconfig` 收敛）
  - `debian/patches` 只留 Debian 无线 regdb 证书件（`0122`）；**使能 payload 直接在树内**（因为它是本项目 replay 树的产物；sdm670 分支是把补丁放 `debian/patches/sdm670/`——两种形态都可，若维护者要求 quilt 形态可把 162 文件 diff 拆成 patch 系列）
- 上游 7.2.15 里 SM8750 已有面：SoC dtsi 骨架、SM8750 平台/时钟/generate 面（`dpu_12_0_sm8750.h`、`msm_mdss` sm8750 compatible、dispcc 等）；本分支补齐 USB/显示/GPU 摄像头等的 v7.0–v7.4 使能块。

## 2. 驱动清单（diff vs v7.2.15，按目录聚合）

| 面 | 文件数 | 内容 |
|---|---|---|
| drivers/media | 31 | camss csiphy 2.4、camss SM8750 面、iris vdec（7.2.15 API 适配） |
| drivers/gpu | 25 | drm/msm：mdss/dpu/DSI（含 DSI PLL、bonded-cmd 晚使能）、adreno a8xx |
| drivers/usb | 14 | dwc3 mux-controls 机制、QMP combo/HS PHY 配套 |
| drivers/net | 10 | ath12k（WCN7861） |
| drivers/clk | 5 | camcc/videocc 等 SM8750 时钟 |
| drivers/input | 4 | aw869xx haptics |
| drivers/regulator + power | 6 | wl2868c、smbx/充电 |
| drivers/iommu | 3 | msm iommu 适配 |
| drivers/bluetooth | 3 | WCN7861 BT |
| drivers/phy | 2 | SM8750 PHY 面 |
| 其它 | ~14 | hwtracing(coresight)、leds、pci、pmdomain、firmware(qseecom 面) 等 |
| DTS | 3 | `sm8750-lenovo-elden.dts`（板级）、`sm8750.dtsi`、`Makefile` |
| 打包 | 22 | `debian/`（见 §1） |

合计 vs v7.2.15：**184 files / +41197 −719**（含 debian/ 22 files +24863；纯内核 payload = 162 files +16334 −719）。

## 3. 构建证据（本机交叉，arm64）

- 命令：`dpkg-buildpackage -a arm64 -b -Pcross,nocheck -us -uc -d -j10`（交叉 profile：`ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`）
- 产物（`build/replay-20261129/`）：
  - `linux-image-7.2-sm8750_7.2.15-1_arm64.deb` — 40856456 B，sha256 `71824ba640b00d1d123c511559e4445182b224284867e5e3ae94a48806535e54`（含 `boot/vmlinuz-7.2-sm8750` 20780418 B、1494 个 .ko、`usr/lib/linux-image-7.2-sm8750/qcom/sm8750-lenovo-elden.dtb` 149098 B）
  - `linux-headers-7.2-sm8750_7.2.15-1_arm64.deb` — 9391856 B，sha256 `4428c0b6cbbe8355c4f9ba900895eb2880e1dfb5d8d8cc9f7365e7164458ebe6`
  - `linux_7.2.15-1_arm64.buildinfo` / `.changes`
- 已知打包坑（已在分支修复/规避）：`dtbs_install` 在高并行下有 `install: cannot create directory` 竞态，`scripts/package/builddeb` 是 `set -eu` ⇒ 直接出废包；**打包段用 `-j1`（`DEB_BUILD_OPTIONS=parallel=1`）跑 binary-arch**。若 Mobian CI 遇到同样问题，值得在 rules 或上游 Makefile.dtbinst 修。
- 构建依赖：`debhelper-compat (=13)`（本机无 sudo，以 `apt-get download debhelper libdebhelper-perl` + `dpkg-deb -x` 用户态解包进 PATH/PERL5LIB 临时解决；Mobian CI 无此问题）。

## 4. 如何复现

```bash
git clone -b mobian-sm8750-7.2 https://salsa.debian.org/Mobian-team/devices/kernels/qcom-linux.git   # 投递后
cd qcom-linux
dpkg-buildpackage -a arm64 -b -Pcross,nocheck -us -uc -rfakeroot   # 见 README.source 交叉段
# 打包段若遇 dtbs_install 竞态：DEB_BUILD_OPTIONS=parallel=1 fakeroot debian/rules binary-arch
```

设备侧验收（Y700 Gen 4）：`dpkg -i linux-image-7.2-sm8750_*.deb` → `uname -r` = `7.2-sm8750`；
屏/触屏/USB/WiFi(BT)/振动/扬声器走 Mobian phosh 会话。

## 5. 差异面 vs Mobian 现有分支（维护者关心点）

1. **payload 在树内而非 `debian/patches/`**（162 files vs sdm670 的 122 枚 patch）——理由：payload 来自项目 replay 树（`archive/20261219-reports-old/kernel-lts-replay-20261129.md`，含 8 处冲突裁决 + iris 7.2.15 API 适配）；可按维护者偏好改 quilt 系列。
2. **Source: linux**（非 `linux-7.2-sm8750`）；二元包名仍带 `7.2-sm8750`。
3. config 用**全量设备 config**（`config.elden`）而非「Debian fragment + Mobian fragment + 设备 fragment 叠加」——debian/debian.arm64/mobian 三个 fragment 仍随包提供（拼接在 elden 之前），`olddefconfig` 下 elden 值收敛。
4. 7.2 LTS 口径：日常线走最新内核，LTS 分支只为 MR 稳定面；上游化主线（7.3/7.4）在项目侧另线推进。

## 6. 未做 / 需上机

- 本 deb **未上机启动**（本轮零设备）：首验走 `fastboot boot` 零写盘。
- ath12k 运行时、DSI 时序（dsi_manager 混合 bridge ops 是唯一手写适配）需真机验证。
- 固件不随内核包（droid-juicer / elden-firmware 线，`patches/distro/mobian-20261121/`）。
