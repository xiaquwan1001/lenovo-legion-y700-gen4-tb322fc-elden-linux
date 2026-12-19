# Denial Mobile 线暴露的「主线 Linux 内核可复用经验」逐条核验 + 离开 Denial Mobile（2026-12-19）

> 范围：只整理/核验**这次 Denial 上游化暴露、且对主线 Linux 内核上游化有复用价值**的经验；Denial 私有契约（fdt-handoff、devices/check、phonewave 等）单列不核验。
> 主线依据取本机 `~/src/qcom-for-next`（v7.4-rc1 基线，commit `1745cacf8`）内的 `Documentation/` 与 `scripts/` 原文；行号均现查。
> 设备动作 = §4（离开 Denial Mobile：恢复 vk212，已实测）。

## 0. 结论（先看数字）

- **候选 10 条**：直接成立 **2**（L1 提交拆分、L10 SoB/DCO）；**需改述后成立 8**（L2–L9：主线条文比 Denial 宽或有特定口径，不能照搬 Denial 的"零 warning / known 豁免 / 功能清单"格式）；**完全不成立/仅 Denial 特有 0**（但 L4/L9 的若干子项被判定为维护者评审惯例而非成文硬条，且 L9 的 Denial 身份门部分不可带走）。
- **Denial 特有、不核验**：`/chosen/fdt-handoff`、`devices/check` identity/disjoint、`dt-schema.known` 豁免、`phonewave` device.toml、社区 PR 政策、本轮挂死二分结论（§3）。
- **离开 Denial Mobile 已执行**：设备从挂死内核恢复 vk212（`uname -r` 实测见 §4）；`linux-perpetua` `elden-port` 25 枚保持本地未 push；phosh 根仍不存在（下一步 = `reports/phosh-mobian-return-prep-20261219.md`）。

## 1. 候选经验清单（来自本次暴露，限主线相关）

| 编号 | 经验主张 | 本次暴露来源 |
|---|---|---|
| L1 | 一逻辑改动一 commit；binding 独立且排在 driver 前；SoC dtsi 与板 DTS 分开；config 片段单独 | 首版 20 枚 26 条 checkpatch warning（binding 未拆、杂项混提） |
| L2 | 逐 commit 跑 checkpatch，ERROR 清零、WARNING 逐条处置 | 同上，第二轮才拆成 25 枚并清零 |
| L3 | 新板 DTS 不得引入新的 `dtbs_check` warning；不能靠 known 豁免兜底 | Denial 允许 `dt-schema.known` 登记已有 finding，主线口径不同 |
| L4 | 禁 vendor stacks / out-of-tree / `of_machine_is_compatible()` / 文本 include / module_param 开硬件 | 自研 18 枚含本地触摸驱动、WCN7861 私有 pwrseq、`force_hz` module_param、camera 私件 |
| L5 | 新设备先最小可启动级再逐 feature，不整批搬大系列 | 25 枚整体替换上机首启即挂死 |
| L6 | 基线版本差（7.3.7 vs 7.4-rc6）逐条 triage，不整批搬 | 134 个 shared 修改需逐条分类 |
| L7 | 上机前保证可观测性（panic timeout / pstore / earlycon）；对照件单变量 | 新树 `PANIC_TIMEOUT=0`、pstore 未编入、挂死仅背光，5 轮烧物理按键 |
| L8 | 诚实标注功能清单与未实测面 | PR 草稿「Step 2 boot pending」过时后改稿 |
| L9 | 多设备共享 SoC 时设备身份必须可区分 | `identity differs from erhai` Gate 1 唯一 FAIL |
| L10 | 主线提交必须有 Signed-off-by（DCO） | Denial 明文不要 SoB，与主线相反 |

## 2. 逐条核验（主线原文 → 判定）

| 编号 | 主线依据（file:line） | 核验结论 / 应改述口径 | 判定 |
|---|---|---|---|
| L1 | `Documentation/process/submitting-patches.rst:168-196`（"Separate each **logical change** into a separate patch"，168-171）；`Documentation/devicetree/bindings/submitting-patches.rst:13-16`（Documentation/include/dt-bindings 单独 patch）、`:57-58`（binding 在实现代码之前）、`:68-73`（DTS 单独 posting/放系列末尾，否则 series 不可 bisect）；`Documentation/process/maintainer-soc.rst:182-186`（driver/defconfig/dt 拆分支） | 成文硬规则，直接照做；我们首版拆不干净正是这条被 Gate 1 挡下 | **直接成立** |
| L2 | `submitting-patches.rst:201-227`（checkpatch 三级 ERROR/WARNING/CHECK；"You should be able to justify all violations that remain"）；`submit-checklist.rst:57-61`（checkpatch + justify） | 主线不要求字面 0 warning，但要求 **ERROR 清零、剩余 WARNING 逐条能解释**；"逐 commit 跑"是方法（系列级掩盖单枚坏 commit） | **需改述**（0 warning 为自加严标准，可保留） |
| L3 | `Documentation/process/maintainer-soc.rst:164-173`（对新平台/新增内容，`make dtbs_check` 不得加新 warning；`W=1` 严格仅 RISC-V/Samsung）；`maintainer-soc-clean-dts.rst:14-23`（不得引入新的 `dtbs_check W=1` warning）；`maintainer-devicetree.rst:29`（DTS 必须过 schema 或至少不新增 warning） | 主线是「**不得新增 warning**」而非「零 finding」；主线**没有 known 白名单**豁免机制（Denial 的 `dt-schema.known` 不可带入）；`W=1` 强制面按平台 | **需改述**（与 L1/L3 合并理解） |
| L4 | 成文面：`Documentation/process/1.Intro.rst:126-176`（out-of-tree 是 false economy）；`submit-checklist.rst:52`（新 module_param 需 `MODULE_PARM_DESC()` 文档化）；`bindings/writing-bindings.rst:21-22`（binding 应描述硬件而非 OS/driver 支持）。**非成文硬条**：`of_machine_is_compatible()`、文本 include、"module_param 控硬件" 在主线文档中无专门禁令（维护者评审惯例，DTS/驱动分离会被要求改） | 「out-of-tree / 在 binding 里写 OS 语义 / 无文档 module_param」有成文依据；其余按维护者评审惯例表述，别写成主线成文规则 | **需改述（部分成文）** |
| L5 | `submitting-patches.rst:168-196`（一逻辑一 patch、可独立审阅、系列依赖顺序）；`bindings/submitting-patches.rst:57-73`（顺序影响 bisect） | 无「必须先最小可启动级」的成文条文；但它是一逻辑一 patch + 可 bisect 的自然推论，且我们自研 M 系列与 Denial 整体替换的成败对照支持它 | **需改述（推导/方法）** |
| L6 | `submitting-patches.rst:28-45`（获取当前树、基于主线/linux-next 开发）；`submit-checklist.rst:135`（用最近 linux-next tag 测） | 无「逐条 triage」成文规则；"基于最新树开发、避免整批搬旧树修改"有依据，逐条 triage 是方法 | **需改述（方法）** |
| L7 | `Documentation/admin-guide/pstore-blk.rst`、`ramoops.rst`、`serial-console.rst` 存在；`Documentation/admin-guide/kernel-parameters.txt:1407`（`earlycon=`）；`submit-checklist.rst:116-135`（要求 runtime test，但无固定"必须 pstore/panic timeout"条文） | 主线不强制提交者的设备配置必须带 pstore；但"runtime test 需可观测日志"是工程前提。本次反面教训（`PANIC_TIMEOUT=0`、pstore 未编入、挂死仅背光）作为**流程纪律**成立 | **需改述（流程纪律）** |
| L8 | `submitting-patches.rst:45-83`（描述问题/影响/改动）、`:550-556`（`Tested-by:` 仅用于已测）；`submit-checklist.rst:116-135`（测试清单） | 主线要求写清测试边界，但没有「功能清单」固定模板；"未实测必须写明"与主线精神一致，格式按子系统/维护者要求 | **需改述** |
| L9 | `bindings/writing-bindings.rst:51-71`（compatible 要具体、SoC-specific + fallback、禁通配/族名）；`bindings/submitting-patches.rst:60-66`（DTS 用到的 compatible 必须已在 binding 文档化）；`Documentation/devicetree/bindings/arm/qcom.yaml:1385`（Board compatibles go above）及 `enum` 列表 | 主线等价规则 = **board compatible 唯一、具体、已文档化**；Denial 的 `stock-bootargs/model` 身份/disjoint 判定是本项目私有，**不可带走** | **需改述（砍掉 Denial 身份门）** |
| L10 | `submitting-patches.rst:396-443`（DCO 1.1 + `Signed-off-by:` 必须，`git commit -s`） | 主线强制；Denial `CONTRIBUTING` 明文不要 SoB ⇒ 两套格式不可混用，给主线发补丁必须 `-s` | **直接成立** |

## 3. 不带走清单（离开 Denial 即失效）

- `/chosen/fdt-handoff`、`fdt_handoff_own_tree`/`setup_fdt_handoff`、`devices/handoff/test` 三向契约（`linux-perpetua` 私有）。
- `devices/elden/{device,kernel.config}`、`devices/config`、`devices/check` 的 `identity/disjoint`、`devices-N-elden` release 布局、`dt-schema.known`。
- `phonewave` 的 `device.toml`、`boot/tail/*`、`stock-firmware.conf`、整机镜像模型。
- Denial 社区政策（denial 不收 PR、droidloom 只 issue、fork、upstream-gate 4h receipt、AI 披露格式）。
- 本轮二分结果（handoff 全段排除、pstore 路径、arm-smmu s1 无效、剩余候选 clk/DTS/dwc3/基线）与设备侧局部状态（`slot-attr.py`/`partlun.py` 缺件、GPT 16 项上限、phosh 根被删）。

## 4. 离开 Denial Mobile — 执行记录（2026-12-19 17:0x CST）

- **决策**：停止 Denial Mobile 上游化推进（`linux-perpetua` 设备 PR 不投、fork 不 push）；Denial 线仅留档（本报告 + `reports/denial-*.md` + 已提 7 条上游 issue 台账）；回到 phosh+mobian 重建路线（`reports/phosh-mobian-return-prep-20261219.md`）。
- **设备恢复 vk212（已执行并实测）**：
  - 刷前 `fastboot devices` = `HA2EXB0E fastboot`；`sha256sum out/denial-step2-20261219/boot_b-rollback-vk212.img` = `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`。
  - `fastboot flash boot_b`：`Sending 98304 KB OKAY 2.253s / Writing OKAY 0.043s` rc=0（`scripts/device-lock.sh` + `scripts/lib-fastboot.sh`）。
  - `fastboot reboot` 后 **14 s** SSH 上线；`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
  - 设备侧 `dd if=/dev/disk/by-partlabel/boot_b bs=1M count=96 iflag=direct | sha256sum` = `d7265948…`（与回滚件逐字节一致）。
  - 设备现状：`/etc/os-release` = Debian 13 trixie；`systemctl --failed` = **1**（`kdump-load.service`，需 `scripts/kdump-load.sh --deploy` 重装，非本轮引入）；`ip -4 addr` = `usb0 192.168.7.1/24`、`dlh1001 10.177.0.1/30`。
- **保留资产**：Denial 根留在 LUN0 `denial`（386.11 GiB，LABEL=`linux`），主机镜像 `out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img`（sha `5d7af0fc…`）、tar `out/denial-rootfs/elden-rootfs-20261218.tar.zst`（12-18 21:20）；`~/src/denial/linux-perpetua` `elden-port` 25 枚（HEAD `232ef1ad5`）仅本地保留、未 push；`~/src/denial/phonewave` `devices/elden/` 5 件草稿未 commit。
- **下一步（非本报告执行）**：按 `reports/phosh-mobian-return-prep-20261219.md` §2.3：先备份 Denial 根设备侧增量 → 主机重建 phosh+mobian 根（`ROOTSPEC=LABEL=linux`）→ 覆盖写 `denial`；注意该文件 §2.3 的「零写盘优先」与 `fastboot boot` 警告仍有效。
