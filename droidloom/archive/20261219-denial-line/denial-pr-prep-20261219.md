# Denial（denialwm）elden 开箱即用支持：PR/issue 备料整理（2026-12-19）

> 范围：只整理（只读调研 + 资产清点 + 合规清单 + 工作分解），**未改上游、未提交、未外发**。
> 前序：`archive/20261219-denial-line/denial-ecosystem-findings-20261218.md`（生态/PR 政策）、`archive/20261219-denial-line/denial-line-elden-plan-20261218.md`（路线）、
> `archive/20261219-denial-line/denial-layout-20261218.md`（分区/根）、`archive/20261219-denial-line/denial-mobile-elden-20261218.md`（已上机能力）、
> `archive/20261219-denial-line/denial-issues-20261219.md`（12-19 已提 6 条 issue）。

## 0. 结论（先看数字/矩阵）

- **投递通道矩阵**：`linux-perpetua` **device PR**（perpetua/v7.3）→ 合入后才提 `phonewave` **devices/elden PR**（main）；
  `denial` **只收 issue**（CONTRIBUTING 明文不接受 PR）；`denial-apps`/`website` 可 issue/PR；`droidloom` 只 issue。
- **账号/权限**：`gh` 登录 = `xiaquwan1001`（scopes: repo）；对两仓均 `push=false` ⇒ 必须 **fork 后提 PR**。
- **本地克隆**（均干净，2026-12-19 现查）：`~/src/denial/linux-perpetua` @ `3f760a095`（`perpetua/v7.3`，Makefile 7.3.7）；
  `~/src/denial/phonewave` @ `3567e4b`（`main`）。
- **参考内核树**：`out/kernel-r102/wt` @ `0c176e8fd`（pristine 7.4-rc6 `a2a317968` + 18 枚 elden commit；设备在役 vk212）；
  delta 共 **160 文件（26 新增 / 134 修改）**，其中**新增件 17 个在 perpetua 中 MISSING**、**9 个已 PRESENT**（用上游的）。
- **缺口**：`sm8750-lenovo-elden.dts` 与 `devices/elden/` 在 perpetua 为 0；DTS 现**无 `/chosen/fdt-handoff`**（`chosen{}` 为空，只有强制节点占位）；
  refer 核 7.4-rc6 vs perpetua 7.3.7 有版本差，134 个 shared 修改必须逐条 triage，不得整批搬。
- **设备/固件资产齐**：`backup/stock-elden/dtb/`（14 个 stock dtb + `dtbo.img`）、`backup/official-rom-15.10.259/`
  （`boot.img`/`vendor_boot.img`/`dtbo.img`/`init_boot.img`/`vbmeta*.img`）、`out/denial-rootfs/`、`scripts/denial-*.sh`；
  设备当前 `ssh root@192.168.7.1` 可连（7.4.0-rc6-vk189，`systemctl --failed=0`）；根在 LUN0 `denial`（386.11 GiB），boot 链 = LUN4 `boot_b`/`init_boot_b`（adapter = `android-gki`）。

## 1. 上游规范（必须遵守的硬条目）

### 1.1 `denialwm/linux-perpetua`（`.github/CONTRIBUTING.md` + `devices/README` + `.claude/skills/add-device/SKILL.md`）

- 目标分支 `perpetua/v<version>`（现 `perpetua/v7.3`）；**不直接 merge**，维护者把 commits 重排进各 topic 的 series（保留作者）。
- 布局：`devices/elden/{device,kernel.config}`；DTS = `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts`；
  root compatible 入 `Documentation/devicetree/bindings/arm/qcom.yaml`（`lenovo,` 前缀已在 `vendor-prefixes.yaml:978`）。
- **commit 顺序**：① upstream backports（`git cherry-pick -x`）→ ② SoC dtsi（与板级分开）→ ③ bindings 然后 drivers（每 driver 带 binding+Kconfig）→
  ④ 板 DTS，然后每 feature 一枚 → ⑤ 配置片段（`arm64: configs: <soc>: ...` / `devices: <codename>: ...`）。
  每 commit 过 `scripts/checkpatch.pl`；**不需要 SoB**。
- **禁入**：vendor stacks（vendor audio/thermal/charger/sensor 框架、`drivers/*/vendor`）、out-of-tree modules、
  `of_machine_is_compatible()`、文本 include（`#include "x.c"` / `.inc`）、开硬件的模块参数。硬件写进 DT + binding。
- **Handoff**：DTS `/chosen/fdt-handoff`（`stock-compatible` + `stock-model`/`stock-bootargs`，需要时 `keep-initrd`）；
  票 `devices/handoff/test` 必须：本机 dtb×本机 stock tree → rc=0；本机 dtb×其他 stock tree → rc=2；其他 dtb×本机 stock tree → rc=2。**stock tree 作为 PR 附件**。
  设备长期只跑 Linux ⇒ 按 skill Step 0.4 的**重建路径**（读 `vendor_boot_b`/`dtbo_b` + `/proc/cmdline` + `/sys/firmware/fdt` 的 memory/chosen，标 "reconstructed"）。
- **Gate 1**：`devices/config elden OBJDIR` → `Image modules dtbs`（无新 warning）→ `devices/check elden OBJDIR BASE`（含 dt-schema；新 finding 只能补 binding/改节点，或进 `dt-schema.known` 并写明理由）→ `devices/handoff/test` 三向 → checkpatch。
- **PR description 必须含**：设备/SoC/stock 固件版本；`devices/config`、构建、`devices/check ... BASE` 输出；`handoff/test` 结果；
  功能清单（display/touch/storage/USB/Wi-Fi/BT/audio/charging/battery/sensors/thermal/suspend…各标 works/partly/does not，各一行缺什么）；
  是否充电；**AI 模型名+版本 + 哪些部分未上机测**（允许用 AI，作者负责）。
- **只含内核**；userspace（Phonewave 包、boot 镜像打包、Droidloom）等内核合入后另提 PR。

### 1.2 `denialwm/phonewave`（`devices/README.md`）

- `devices/<codename>/`：新建设备**最少只要 `device.toml`**（事实，不写配置）；有东西要装才加 `rootfs/`（打包路径 `/usr/lib/...`，别用 `/etc`）；
  boot 镜像走 `boot/build-boot.sh N`（内核 release `PERPETUA_BUILD/releases/devices-N-<codename>/`）+ `boot/tail/`（`phone.conf`、`stock-firmware.conf`、`steinerd/` 等）+ `README.md`。
- `device.toml` 字段参考 `devices/iceland/device.toml`（`chassis`/`soc`/`dtb`/`[display]` panel+resolution+refresh/`[touch]`/`[rtc]` 事实）。
- 参考模板 = `devices/iceland/`（同 1904×3040、NT36536/Novatek、`sensors=adsp`、`rtc-offset=on`）与 `devices/erhai/`（同 SM8750，`android-gki`）；
  `devices/iceland/README.md` 结构（分区/boot 链/display/video/audio/sensors/安装）可直接照抄改事实。

### 1.3 投前门禁（全局规则 42）

- 任何 issue/PR 前 `upstream-gate check --channel github --kind pr|issue --repo ...` 出 receipt（rc=0，留 `~/.pi/agent/state/upstream-gate/receipts/` + `record` 写台账）。
- U1–U25 关键项：`--placement`、`--motivation`、`--channel-evidence`（`upstream-gate probe`）、`--dedup-evidence`、`--flood-evidence`、
  `--files-changed-list`、`--env`、`--repro`、`--changes`、`--require-disclosure`；`--profile y700-kernel` 时多枚系列需 cover、msg-style 检查。
- denial 仓 12-19 已提 6 条（`archive/20261219-denial-line/denial-issues-20261219.md`，records.tsv 6/6 已记）→ 本次 PR 不重复提同题 issue。

## 2. 本地资产清点（可直接复用）

| 资产 | 位置 | 现状/备注 |
|---|---|---|
| 参考内核树 | `out/kernel-r102/wt` | 7.4-rc6 `a2a317968` + 18 枚 elden commit（`99353c885..0c176e8fd`）；160 文件 delta |
| 板级 DTS | `.../qcom/sm8750-lenovo-elden.dts` | 3178 行；`compatible = "lenovo,elden", "qcom,sm8750"`；`chassis-type = "tablet"`；`chosen{}` 空（**无 fdt-handoff**）；`memory@a0000000` 写死 stock map |
| 硬件节点（DTS 事实） | 同上 | panel `csot,pp8807hb1-1`/`novatek,nt36536`（L2412）；touch `novatek,nt36536-ts`（L2691）；haptics `awinic,aw86937` ×2（L2101/2115）；audio `awinic,aw88461` ×2；`willsemi,wl2868c`；`nxp,ptn3222`；`awinic,aw99706`；`qcom,wcn7861-pmu`/`qcom,wcn7861-bt` |
| 缺失件（新增 17 项 MISSING） | 见 §2.1 | 需按 CONTRIBUTING 顺序导入 |
| 固件/stock 树 | `backup/stock-elden/dtb/`（14 dtb）、`backup/stock-elden/dtbo.img`、`backup/official-rom-15.10.259/`（boot/vendor_boot/dtbo/init_boot/vbmeta） | Step 0 重建 fixture 的原料；**没有已存的 stock `/sys/firmware/fdt`** |
| 根/会话脚本 | `out/denial-rootfs/`（ext4 镜像 + device/ 部署树）、`scripts/denial-rootfs-build.sh`、`scripts/denial-*.sh`、`packaging/elden-userland/` | 当前根是 Debian trixie + Denial 0.7.4（不是 Arch 整机镜像），phonewave 设备 PR 只放硬件事实/tail；不搬 Debian 私货 |
| 设备现态 | `ssh root@192.168.7.1` | 7.4.0-rc6-vk189；`systemctl --failed`=0；LUN0 `denial` 386.11 GiB、LUN4 `boot_b`/`init_boot_b`（`android-gki` 形状） |

### 2.1 新增件在 `perpetua/v7.3` 的存在性（机器比对 `git diff --name-status 99353c885^..0c176e8fd` × 上游树）

- **MISSING（须导入或重写，17）**：
  - binding 5：`novatek,nt36536-ts.yaml`、`galaxycore,gc08a8.yaml`、`giantec,gt9764.yaml`、`samsung,s5kjns.yaml`、`willsemi,wl2868c.yaml`
  - driver 6：`novatek-nvt36xxx-spi.c`、`gc08a8.c`、`gt9764.c`、`s5kjns.c`、`camss-vfe-gen4.c`、`wl2868c-regulator.c`
  - 其它 6：`sm8750-lenovo-elden.dts`、`include/linux/pwrseq/qcom_wcn.h`、10 个 `arch/arm64/configs/*.config`（qcom-battery/bluetooth/camera/power/sensors/tablet-input/containers/f2fs-rootfs/ntsync/android-userdata）
- **PRESENT（用上游的，9）**：`panel-novatek-nt36536.c`、`drivers/input/touchscreen/nt36536/`（`CONFIG_TOUCHSCREEN_NT36536_SPI`，**不要导本地 novatek-nvt36xxx 版**）、`aw88461.c`、`camss-csid-980.c`、`qcom,sm8750-camss.yaml` 等。
- **134 个 modified shared 文件**：分类见 §3 K3（很多在 7.3.7/7.4 上游已修，或属 vendor 修复；只留 step-3 实证项）。

## 3. 工作分解（建议 lane 与顺序；K 线先于 P 线）

| lane | 内容 | 门/验收 |
|---|---|---|
| **K0 · Step 0 取证/record** | 补全 add-device record：设备身份/恢复路径/boot 链标注（`android-gki`）；**重建 stock tree fixture**（`vendor_boot_b`/`dtbo_b` + `fdtoverlay` + `/proc/cmdline` + `/sys/firmware/fdt` 的 memory/chosen）；`/proc/iomem` 内核物理范围；参考核 delta patch+sha256+`.config`+loaded modules；参考核 feature matrix | record 落 `.pi/` 或 `reports/`；fixture 可过 `devices/handoff/test` 自检 |
| **K1 · DTS 移植 + 注册** | 把 `sm8750-lenovo-elden.dts` 移到 perpetua 7.3.7 的 `sm8750.dtsi` 上；加 `/chosen/fdt-handoff`（`stock-compatible`/`stock-bootargs`，按重建树选词）；补 `qcom.yaml`；写 `devices/elden/{device,kernel.config}`（`boot=android-gki`，`soc=sm8750`，`CONFIG_BUILTIN_DTB_NAME`、driver 片段） | `devices/config` + `dtbs` 编译；`dt-schema` 新 finding 逐条处理 |
| **K2 · 缺失驱动/binding 导入** | 6 driver + 5 binding：先查 upstream/mainline/linux-next `cherry-pick -x`，否则按参考核重写；touch 若上游 `nt36536/` 已支持则该本地件不导 | 每 commit `checkpatch.pl`；W=1 无新 warning；`devices/check ... BASE` |
| **K3 · 134 shared 修改 triage** | 逐条对 perpetua 7.3.7 现有代码：已在上游 → 丢；upstream 已修 → 丢/改写；确需 → 单独 commit 且必须在 step-2 boot 证坏（CONTRIBUTING「fix only what that boot shows broken」）；vendor stack 一律不进 | 分类表（文件→class：upstream-present / step3-candidate / vendor-drop）落盘 |
| **K4 · Gate 1** | 构建 `Image modules dtbs`（`slots run` 持槽）、`devices/check elden OBJDIR BASE`、`devices/handoff/test` 三向、checkpatch；其它设备 regression（若改了共享文件） | 全绿读数进 PR 描述 |
| **K5 · Step 2 上机** | 写 `boot_b`（+ 必要时 `init_boot_b`）**保 vk212 回滚**；起机取证（`uname -r`、`chosen/linux,fdt-handoff` 空、ssbd 检查）；失败按 record 恢复；step-3 一次一修 | 设备在役可回滚；SSH/系统启动读数 |
| **P1 · phonewave devices/elden** | `device.toml`（tablet/1904×3040/165 Hz/panel csot,pp8807hb1-1+touch novatek,nt36536-ts/rtc 事实）、`boot/tail/{phone.conf,stock-firmware.conf,...}`、`README.md`、`boot/build-boot.sh` 适配 | 依赖 K 线合入；过 phonewave 现有 `image/tests` 或等价构建 |
| **P2 · services 可选** | `haptics/hapticd`（AW86937 evdev/sysfs）、`clock/rtc-offset`（若 RTC 不可设）等按现需要最小加，别做一次性大 PR | 单主题 PR |
| **D1 · denial issue 线** | 只 issue，不提 PR；OOTB 相关新缺陷（如移动壳平板默认/键盘/挂起键）在 K5 期间收集，先查已有 #460/#461/#392 等避免重复 | 每条过 `upstream-gate check --kind issue` |
| **D2 · denial-apps（可选）** | 仅确有平板默认缺失（如 #16/#17 已提，不再重复） | 过门禁 |

## 4. 合规/投递流程（落地顺序）

1. **先完成 K0–K4 本地全绿**，不空投 draft PR。
2. Fork：`gh repo fork denialwm/linux-perpetua --clone=false` → 提交到 `xiaquwan1001:perpetua/v7.3` 的 topic 分支（或在 `perpetua/v7.3` 上拆 commit，按顺序）。
3. 写 PR 草稿（含 §1.1 的 7 项必填 + `--require-disclosure` AI 模型披露 + stock tree 附件），跑：
   `upstream-gate check --channel github --kind pr --repo denialwm/linux-perpetua --draft <file> --files-changed-list <file> --require-disclosure ...`（rc=0 出 receipt）→ `record`。
   投前 `upstream-gate flood --repo denialwm/linux-perpetua` / `probe` 取 `--channel-evidence`、`--flood-evidence`；全历史 `dedup` 取 `--dedup-evidence`。
4. 开 PR 后同轮写 `SENT.md`（链接/原始日志）并报备；等维护者反馈（可能 rebase/cherry-pick 改写），按回帖门禁 `--kind reply` 逐条回。
5. 内核合入后再开 phonewave PR（单主题 `devices/elden`）；phonewave flood/查重同上。
6. denial 只 issue（新题才提）；已有 6 条不重复。

## 5. 待决/风险（需用户或设备窗口）

- **设备窗口**：K5 起机要写 `boot_b`（保 `init_boot_b` 与 vk212 回滚镜像），且部分验收（手指触控/手感/画面）需用户在机旁；当前设备 Denial 在役（7.4.0-rc6-vk212）。
- **sensors**：当前 Denial 根因 `PITFALLS #692/#694`（hexagonrpcd attach ADSP 硬崩）**masked** ⇒ PR feature 清单必须诚实写 sensors = does not work（或 partly，若用 steinerd 替代路径另说），不要照抄 iceland 的 `sensors=adsp` 而不标缺口。
- **版本差**：参考核 7.4-rc6 vs perpetua 7.3.7；K3 triage 决定哪些 shared 修复在 7.3.7 还缺，可能需 `cherry-pick -x` 或等 7.4 基线。
- **boot 链**：`android-gki` 已存在且本机 LUN4 有 `init_boot_b`，预计无需新 adapter（需按 Step 0.3 对 `unpack_bootimg`/`avbtool info_image` 核实 header v3/v4 与 AVB 算法后确认）。
- **stock tree**：因设备长期跑 Linux，按 skill 「reconstructed」路径做 fixture，并在 record/PR 中如实标注 reconstructed 与所选 `stock-compatible`/`stock-bootargs` 的来源。
- **不把私货带进上游**：本地 GPT（`denial` 386 GiB、LUN4 保留安卓）、`elden-hapticd`、Debian 根脚本、vk212 调试补丁（pstore 调试等）**不进 kernel/phonewave PR**；进 PR 的只有内核设备支持与 phonewave 设备事实/最小 tail。
