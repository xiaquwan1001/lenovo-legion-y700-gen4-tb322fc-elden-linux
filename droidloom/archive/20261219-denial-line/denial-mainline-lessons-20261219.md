# Denial Mobile 线暴露的「主线 Linux 内核可复用经验」逐条核验 + 离开 Denial Mobile（2026-12-19）

> 范围：只整理/核验**这次 Denial 上游化暴露、且对主线 Linux 内核上游化有复用价值**的经验；Denial 私有契约（fdt-handoff、devices/check、phonewave 等）单列不核验。
> 主线依据取本机 `~/src/qcom-for-next`（v7.4-rc1 基线，commit `1745cacf8`）内的 `Documentation/` 原文；行号均现查。
> 复核：`archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md`（reviewer，PASS-WITH-NOTES，P0=0/P1=4/P2=7，补漏 16 条已并入 §2.1）。
> 设备动作 = §4（离开 Denial Mobile：恢复 vk212，已实测并归档 `out/denial-step2-20261219/r139/verify-vk212.log` + `reports/trials/20261219T084456Z-denial-step2-rollback-vk212-r139.json`）。

## 0. 结论（先看数字）

- **候选 10 条**：直接成立 **2**（L1 提交拆分、L10 SoB/DCO，均加限定）；**需改述后成立 8**（L2–L9：主线条文比 Denial 宽或有特定口径，不能照搬 Denial 的"0 warning / known 豁免 / 功能清单"格式）；**漏项 16 条**（G1–G16，全部有主线原文依据，见 §2.1）。
- **Denial 特有、不核验**：`/chosen/fdt-handoff`、`devices/check` identity/disjoint、`dt-schema.known` 白名单文件、`phonewave` device.toml、社区 PR 政策、本轮挂死二分结论（§3）。注意：pstore/blk 参数行为是**主线内核事实**，已从"不带走"提回 G16。
- **离开 Denial Mobile 已执行**：设备恢复 vk212，只读核验已归档（`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，`boot_b` 读回 sha `d7265948…`）；`linux-perpetua` `elden-port` 25 枚保持本地未 push；phosh 根仍不存在（下一步 = `reports/phosh-mobian-return-prep-20261219.md`）。

## 1. 候选经验清单（来自本次暴露，限主线相关）

| 编号 | 经验主张 | 本次暴露来源 |
|---|---|---|
| L1 | 一逻辑改动一 commit；binding 独立且排在 driver 前；SoC dtsi 与板 DTS 分层；defconfig 改动与 driver/DTS 分开 | 首版 20 枚 26 条 checkpatch warning（binding 未拆、杂项混提） |
| L2 | 逐 commit 跑 checkpatch，ERROR 清零、WARNING 逐条处置 | 同上，第二轮拆成 25 枚：0 error/0 warning + 5 条新文件 MAINTAINERS advisory |
| L3 | 新板 DTS 不得引入**自身**新的 `dtbs_check` 警告；不能照搬 Denial `dt-schema.known` 白名单 | Denial 允许 `dt-schema.known` 登记已有 finding，主线口径不同 |
| L4 | 禁 vendor stacks / out-of-tree / `of_machine_is_compatible()` / 文本 include / module_param 开硬件 | 自研 18 枚含本地触摸驱动、WCN7861 私有 pwrseq、`force_hz` module_param、camera 私件 |
| L5 | 新设备先最小可启动级再逐 feature，不整批搬大系列 | 25 枚整体替换上机首启即挂死 |
| L6 | 基线版本差（7.3.7 vs 7.4-rc6）逐条 triage，基于最新树开发 | 134 个 shared 修改需逐条分类 |
| L7 | 上机前保证可观测性（panic timeout / pstore / earlycon）；对照件单变量 | 新树 `PANIC_TIMEOUT=0`、pstore 未编入、挂死仅背光，5 轮烧物理按键 |
| L8 | 诚实标注功能清单与未实测面 | PR 草稿「Step 2 boot pending」过时后改稿 |
| L9 | 多设备共享 SoC 时设备身份必须可区分（主线=compatible 唯一/具体/已文档化） | `identity differs from erhai` Gate 1 唯一 FAIL |
| L10 | 主线提交必须有 Signed-off-by（DCO），且必须由人类提交者加 | Denial 明文不要 SoB，与主线相反；25 枚是 agent 写的 |

## 2. 逐条核验（主线原文 → 判定）

| 编号 | 主线依据（file:line） | 核验结论 / 应改述口径 | 判定 |
|---|---|---|---|
| L1 | `Documentation/process/submitting-patches.rst:168-196`（"Separate each **logical change** into a separate patch"，168-171）；`Documentation/devicetree/bindings/submitting-patches.rst:13-16`（Documentation/include/dt-bindings 单独 patch）、`:57-58`（binding 在实现代码之前）、`:68-73`（DTS 单独 posting/放系列末尾，否则 series 不可 bisect）；`Documentation/process/maintainer-soc.rst:181-183`（driver/defconfig/dt 拆**分支**，该段是给 SoC 子维护者 PR 的规则） | 成文硬规则直接照做；**降级**：①「config 片段单独」是 Denial 布局（主线 `arch/arm64/configs/` 只有 `defconfig/hardening.config/virt.config`，无按 feature 拆的片段），不带走；②「SoC dtsi 与板 DTS 分开提交」主线无成文条文（`maintainer-soc.rst:143-157` 只规定命名分层），归维护者惯例 | **直接成立（范围收窄）** |
| L2 | `submitting-patches.rst:201-227`（checkpatch 三级 ERROR/WARNING/CHECK；"You should be able to justify all violations that remain"）；`submit-checklist.rst:66-69`（checkpatch + justify） | 主线不要求字面 0 warning，但要求 **ERROR 清零、剩余 WARNING 逐条能解释**；"逐 commit 跑"是方法（系列级掩盖单枚坏 commit）。本次实测结果措辞：**0 error / 0 warning + 5 条 MAINTAINERS advisory**（advisory 非硬项） | **需改述** |
| L3 | `Documentation/process/maintainer-soc.rst:164-173`（`make dtbs_check` 不得加新 warning）；`maintainer-soc-clean-dts.rst:18-22`（W=1 严格面；**因 include 的 DTSI 产生的 warning 视为既有**；跨树系列以 linux-next 为判据）；`maintainer-devicetree.rst:29`（DTS 必须过 schema 或至少不新增 warning） | 主线是「不得新增**自身** warning」；**继承自 included DTSI 的 warning 主线明确视为既有**（对应本次 2 条继承 SoC finding）→ 带走的应是「warning 按归属分类」的方法，不是 Denial `dt-schema.known` 白名单文件。`W=1` 强制面按 `MAINTAINERS` 的 `P:` 引用生效（现为 Samsung/Tesla FSD/Google Tensor；ARM64 QCOM 条目未引用） | **需改述** |
| L4 | 成文面：`Documentation/process/1.Intro.rst:126-176`（out-of-tree 是 false economy）；`submit-checklist.rst:52`（新 module_param 需 `MODULE_PARM_DESC()` 文档化）；`bindings/writing-bindings.rst:21-22`（binding 应描述硬件而非 OS/driver 支持）。**非成文硬条**：`of_machine_is_compatible()`、文本 include、"module_param 控硬件" 在主线 `Documentation/` 中 0 命中（维护者评审惯例） | 「out-of-tree / binding 写 OS 语义 / 无文档 module_param」有成文依据；其余按维护者评审惯例表述 | **需改述（部分成文）** |
| L5 | `submitting-patches.rst:168-196`（一逻辑一 patch、可独立审阅、系列依赖顺序、bisect）；`bindings/submitting-patches.rst:57-73`（顺序影响 bisect） | 无「必须先最小可启动级」的成文条文；由一逻辑一 patch + 可 bisect 推出，方法成立 | **需改述（推导/方法）** |
| L6 | `submitting-patches.rst:28-42`（获取当前树、基于主线/子系统树开发）；`submit-checklist.rst:135-137`（用最近 linux-next tag 测） | 无「逐条 triage」成文规则；"基于最新树开发、避免整批搬旧树修改"有依据（linux-next 只在 submit-checklist，不在 submitting-patches） | **需改述（方法）** |
| L7 | `Documentation/admin-guide/pstore-blk.rst`、`ramoops.rst`、`serial-console.rst`；`Documentation/admin-guide/kernel-parameters.txt:1407`（`earlycon=`）；`submit-checklist.rst:116-135`（要求 runtime test，但无固定"必须 pstore/panic timeout"条文） | 主线不强制设备配置必须带 pstore；但 runtime test 需可观测日志是工程前提。反面教训（`PANIC_TIMEOUT=0`、pstore 未编入、挂死仅背光）作为**流程纪律**成立 | **需改述（流程纪律）** |
| L8 | `submitting-patches.rst:45-83`（描述问题/影响/改动）、`:550-553`（`Tested-by:` 仅用于已测）；`submit-checklist.rst:116-135`；`Documentation/process/coding-assistants.rst:46-56`（先读整篇 process 文档）、`:57-65`（非平凡 bug 先给 reproducer、找到必须写 fix）、`:70-72`（必须明说未做到/未上机测的） | 主线要求写清测试边界，没有「功能清单」固定模板；但 AI 助手规则里「未上机测必须明说」是 **MUST** 强度（不只是精神一致） | **需改述** |
| L9 | `bindings/writing-bindings.rst:51-71`（compatible 具体、SoC-specific + fallback、禁通配/族名）；`bindings/submitting-patches.rst:60-66`（DTS 用到的 compatible 必须已文档化）；`Documentation/devicetree/bindings/arm/qcom.yaml:1385`（Board compatibles go above）及 enum 列表 | 主线等价规则 = **board compatible 唯一、具体、已文档化**；Denial 的 `stock-bootargs/model` 身份/disjoint 判定是本项目私有，**不可带走** | **需改述（砍掉 Denial 身份门）** |
| L10 | `submitting-patches.rst:396-443`（DCO 1.1 + `Signed-off-by:` 必须，`git commit -s`）；`Documentation/process/coding-assistants.rst:34-41`（**AI agents MUST NOT add Signed-off-by**；只能人类提交者加）、`:66-67`（不要加 SoB 但要带 Fixes tag）；`generated-content.rst:72-83`（cover letter/changelog 里如实披露 AI 参与：工具/输入/哪些部分/如何测试） | 主线强制人类 SoB；Denial 明文不要 SoB。我们 25 枚是 agent 侧写的、`checkpatch --no-signoff` 跑法（`denial-k1-port` §6）⇒ 给主线投时 **SoB 只能由人类加**，agent 自行加会直接违成文规则 | **直接成立（加 AI 限制）** |

### 2.1 补漏核验（reviewer 查漏，16 条全部现查成立）

| 编号 | 可复用经验 | 主线依据（现查 file:line） | 本次暴露来源 |
|---|---|---|---|
| G1 | 新/改 binding 必须过 `make dt_binding_check`（`dtbs_check` 会静默跳过有错的 schema） | `bindings/submitting-patches.rst:35-42`；`bindings/writing-schema.rst:218-225,232-234,238` | 门禁只有 `devices/check`（含 dt-schema），L3 只写 `dtbs_check` |
| G2 | 新 binding 必须双许可 `GPL-2.0-only OR BSD-2-Clause` | `bindings/submitting-patches.rst:47-48` | 本次新写 5 个 binding（`denial-k1-port` §6） |
| G3 | binding 内 example 过 `scripts/dtc/dt-check-style` strict 无 warning；新代码 relaxed 零 warning、strict 多数处理 | `bindings/submitting-patches.rst:44-45`；`maintainer-soc.rst:173-175` | 只报了 `Image modules dtbs` 0 warning |
| G4 | AI/agent 不得自行加 SoB；AI 生成内容披露是成文义务 | `coding-assistants.rst:34-41,66-67`；`generated-content.rst:72-83`（`:51` 把 `checkpatch.pl --fix` 也列 in-scope） | `denial-k1-port` §6 的 `--no-signoff`；`denial-pr-prep` 的 AI 披露 |
| G5 | AI 助手 MUST：先读整篇 process 文档、非平凡 bug 先给 reproducer、找到就写 fix、必须明说没做到/未上机测 | `coding-assistants.rst:46-56,57-65,70-72` | L8 原只引 submit-checklist，漏 MUST 条文 |
| G6 | 修 bug 提交带 `Fixes:` 标签（≥12 位 hash + 标题） | `submitting-patches.rst:146-151,604-611`；`coding-assistants.rst:66-67` | `cbe971771`（clk/iommu/backlight fixes）无 Fixes |
| G7 | backport 用 `git cherry-pick -x` 保留上游 commit id | `backporting.rst:73,31-32,57` | commit 顺序 ① 已写 `cherry-pick -x`（`denial-pr-prep`） |
| G8 | 系列一次 ≤15 枚，其余等评审；多枚要 cover letter | `submitting-patches.rst:196-197`；`:865-871`（`format-patch --base=auto --cover-letter`） | 本次 series = 25 枚，直接撞线 |
| G9 | 基于非主线/子系统树的系列要带 `base-commit:` trailer | `submitting-patches.rst:841-889` | 系列基于 `origin/perpetua/v7.3` `538e1ecdc` |
| G10 | binding patch subject 前缀 `dt-bindings: <binding dir>: ...`、不写 Documentation/doc/YAML/binding、80 字符 | `bindings/submitting-patches.rst:13-29` | 5 枚 binding commit 命名 |
| G11 | binding 是对外 ABI（非 Linux 项目也用），节点名不可当 ABI，改既有 binding 要额外谨慎 | `bindings/submitting-patches.rst:84-86`；`writing-bindings.rst:34-36` | #18「dt-bindings: describe what the SM8750 tablet uses」改既有 qcom/mdss/q6apm binding |
| G12 | 继承自 included DTSI 的 warning 主线视为既有；跨树系列以 linux-next 判 | `maintainer-soc-clean-dts.rst:18-22` | #20 的两条继承 SoC finding |
| G13 | Kconfig：不打乱菜单、非例外默认 off、必须有 help 文本 | `submit-checklist.rst:28-39` | 新 Kconfig 符号 + `devices/elden/kernel.config` |
| G14 | 收件人用 `scripts/get_maintainer.pl`，Cc DT 维护者并发 devicetree 邮件列表 | `submitting-patches.rst:237-240`；`bindings/submitting-patches.rst:50-55` | 我们只走 `upstream-gate --placement` |
| G15 | 跨维护者树的依赖要显式说明；缺 `include/dt-bindings/` 头会让 DTS 分支 `make dtbs` 失败 | `maintainer-soc.rst:109-121` | 134 shared 修改/版本差 triage 正属此类 |
| G16 | `pstore/blk` 内核事实：`=y` 时 `best_effort` 默认 false（不传 `pstore_blk.best_effort=Y` 不 attach）；内建路径只认 `PARTLABEL=`/整设备，不认 `/dev/disk/by-partlabel/…` | `fs/pstore/blk.c:55-57,291`；`block/early-lookup.c:236,248` | r135–r137 三轮 pstore 诊断 |

## 3. 不带走清单（离开 Denial 即失效；已按复核修正）

- `/chosen/fdt-handoff`、`fdt_handoff_own_tree`/`setup_fdt_handoff`、`devices/handoff/test` 三向契约（`linux-perpetua` 私有）。
- `devices/elden/{device,kernel.config}`、`devices/config`、`devices/check` 的 `identity/disjoint`、`devices-N-elden` release 布局、`dt-schema.known` 白名单文件、`arch/arm64/configs/*.config` 按 feature 片段化（Denial 布局）。
- `phonewave` 的 `device.toml`、`boot/tail/*`、`stock-firmware.conf`、整机镜像模型。
- Denial 社区政策（denial 不收 PR、droidloom 只 issue、fork、upstream-gate 4h receipt）；AI 披露的 **Denial 格式**不带走，但披露**义务**在主线成文（G4）。
- 本轮二分结论（handoff 全段排除、arm-smmu s1 无效、剩余候选 clk/DTS/dwc3/基线）与设备侧局部状态（`slot-attr.py`/`partlun.py` 缺件、GPT 16 项上限、phosh 根被删）；**pstore/blk 参数行为不在此列**（是主线内核事实，已提回 G16）。
- 已提上游 issue 台账口径：`archive/20261219-denial-line/denial-issues-20261219.md` 记「拆 7 条」，其中 **6 条**已 `upstream-gate record` 写入 records.tsv（原报告口径，不合并成 7）。

## 4. 离开 Denial Mobile — 执行记录（2026-12-19 17:0x CST）

- **决策**：停止 Denial Mobile 上游化推进（`linux-perpetua` 设备 PR 不投、fork 不 push）；Denial 线仅留档（本报告 + `archive/20261219-denial-line/denial-*.md` + 已提 issue 台账）；回到 phosh+mobian 重建路线（`reports/phosh-mobian-return-prep-20261219.md`）。
- **前置状态**：r138 结束时设备停在 s1 挂死内核（`boot_b`=`a22fbf08…`）；本轮会话开始时现查 `fastboot devices` = `HA2EXB0E fastboot`（设备已在 BL，物理进入动作发生在会话前）。
- **设备恢复 vk212（本会话执行，已归档只读核验）**：
  - 刷前核本地回滚件：`out/denial-step2-20261219/boot_b-rollback-vk212.img` sha256 = `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`。
  - `scripts/device-lock.sh` + `scripts/lib-fastboot.sh`：`fastboot flash boot_b` → `Sending 98304 KB OKAY 2.253s / Writing OKAY 0.043s` rc=0（同轮控台回显；**当次 flash 日志未落盘归档**，本次恢复的归档证据 = 下面只读核验与 trial record）。
  - `fastboot reboot` → 本会话轮询 **14 s** SSH 上线（未归档为日志；r135/r136/r137 有归档回滚实测分别 21 s / 25 s / 12 s）。
  - 事后只读核验（`out/denial-step2-20261219/r139/verify-vk212.log`，`2026-12-19T08:44:51Z` 现查）：`uname -r` = `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；设备侧 `dd if=/dev/disk/by-partlabel/boot_b bs=1M count=96 iflag=direct | sha256sum` = `d7265948…`（与回滚件一致）；`fastboot devices` 空；`/etc/os-release` = Debian 13 trixie。
  - `systemctl --failed` = **1**（`kdump-load.service`），来源同 `verify-vk212.log`；与 r135–r137 同镜像读数 0 不同（需 `scripts/kdump-load.sh --deploy` 重装部署件，非本轮引入，未修）。
  - trial record：`reports/trials/20261219T084456Z-denial-step2-rollback-vk212-r139.json`（PASS，`log_dir=out/denial-step2-20261219/r139`）。
- **保留资产**：Denial 根留在 LUN0 `denial`（386.11 GiB，LABEL=`linux`），主机镜像 `out/denial-rootfs/rootfs-denial-trixie-20261218.ext4.img`（sha `5d7af0fc…`）、tar `out/denial-rootfs/elden-rootfs-20261218.tar.zst`（12-18 21:20）；`~/src/denial/linux-perpetua` `elden-port` 25 枚（HEAD `232ef1ad5`）仅本地保留、未 push；`~/src/denial/phonewave` `devices/elden/` 5 件草稿未 commit；`slot-attr.py`/`partlun.py` 欠账未修。
- **下一步（非本报告执行）**：按 `reports/phosh-mobian-return-prep-20261219.md` §2.3：先备份 Denial 根设备侧增量 → 主机重建 phosh+mobian 根（`ROOTSPEC=LABEL=linux`）→ 覆盖写 `denial`；注意该文件 §2.3 的「零写盘优先」与 `fastboot boot` 警告仍有效。
