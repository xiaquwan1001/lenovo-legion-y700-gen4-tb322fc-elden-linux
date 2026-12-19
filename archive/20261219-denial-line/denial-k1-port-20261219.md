# Denial PR 线 K0/K1 进展：linux-perpetua elden 设备端口（2026-12-19）

> 本盘 = `archive/20261219-denial-line/denial-pr-prep-20261219.md` 的后续执行（用户 2026-12-19「允许 fork，可以开始」）。
> 范围：fork、Step 0 fixture 重建、`linux-perpetua` 本地分支 20 枚 commit、Gate 1 构建/检查；
> **未 push、未开 PR、未外发、未上机**。

## 0. 读数（先看数字）

- **fork**：`https://github.com/xiaquwan1001/linux-perpetua`、`https://github.com/xiaquwan1001/phonewave` 已建（`gh repo fork` rc=0）；
  克隆 remote 已加 `fork`（fetch 曾超时，push 时再取）。
- **本地仓库/分支**：`~/src/denial/linux-perpetua` 分支 `elden-port`，基于 `origin/perpetua/v7.3`（`538e1ecdc`），
  HEAD `cebc30376`，**20 枚 commit**（`origin/perpetua/v7.3..HEAD`），工作区 clean。
- **构建**（`/tmp/lp-build-elden`，`devices/config elden`）：
  - `ARCH=arm64 LLVM=1 make -j16 Image modules dtbs` **rc=0**；`Image` 50,153,984 B；**0 warning**（修复 2 个后复跑）。
  - `devices/check elden /tmp/lp-build-elden`：**38 ok / 1 FAIL / 5 skip**（`out/denial-pr-20261219/check5.txt`）。
    唯一 FAIL = `identity differs from erhai: both descriptions can match one bootloader tree`（见 §4）。
  - `devices/handoff/test`（`0xa8080000 0xac190000`）：本机 dtb × 本机 stock fixture → **rc=0**（`ready`，memory 14 ranges / 44 reservations，initrd 0xb0000000–0xb1000000）；
    erhai dtb × 本机 fixture → **rc=2**；本机 dtb × erhai dtb → **rc=2**。
  - `scripts/checkpatch.pl --no-tree --no-signoff`（全系列）：**0 errors / 26 warnings**（`out/denial-pr-20261219/checkpatch.txt`），
    warnings 主要是「DT binding 应与 driver 分 patch」+ 少量行长/块注释。
- **产物存档**：`out/denial-pr-20261219/{series.patch,elden-stock-fixture.dtb,check5.txt,checkpatch.txt,ref-dtsi-vs-74.diff}`。

## 1. Step 0 fixture（reconstructed，已落盘）

- 设备：TB322FC / elden / SM8750P，soc_id 639 (0x27f)、revision 2.0；恢复链路与 boot 链 = `android-gki`（`boot_b` + `init_boot_b`）。
- stock 树重建（设备长期跑 Linux、无 stock `/sys/firmware/fdt`）：
  - base = `backup/stock-elden/dtb/09_dtbdump_..._SunP_v2_SoC.dtb`（msm-id 0x27f 0x20000 匹配 soc ver 2.0），sha `42bc0973…`；
  - overlay = `backup/stock-elden/elden_overlay.dtb`（= `dtbo.img` entry 51，board-id 0x2000b），sha `edf3411b…`；
  - `fdtoverlay -i base.dtb -o merged.dtb overlay.dtb`（sha `2cd3a2f5…`）；
  - `/memory` 用本板 stock RAM map（15 ranges，取自参考 DTS 的 `memory@a0000000`）；
  - `/chosen/bootargs` 填真实 bootloader 词（含 `msm_drm.dsi_display0=qcom,mdss_dsi_elden_nt36523_csot_3k_dsc_vid:`、`hqsysfs.pcba_config=PRC`、
    `androidboot.slot_suffix=_b` 等），并补 `linux,initrd-start/end`（host test 需要；实机由 bootloader 写）；
  - 最终 fixture = `out/denial-pr-20261219/elden-stock-fixture.dtb`，sha `9b3933f7…`（标记 reconstructed）。
- 内核物理范围（取自设备 `/proc/iomem`）：`Kernel code 0xa8080000–0xaaf5ffff`，`Kernel data 0xab400000–0xac18ffff`（host test 实参起 `0xa8080000` 止 `0xac190000`）。
- 参考核 pin：`out/kernel-r102/wt` @ `0c176e8fd`；`out/kernel-r102/obj/.config` sha `0bb07a1d…`；Image 50,153,984 B（vk189 系）。
- 待补 record 字段：完整参考核 delta patch+sha（可直接 `git -C out/kernel-r102/wt format-patch a2a317968..0c176e8fd` 生成）、loaded modules 清单、逐项 feature matrix 定稿（草稿见 §5）。

## 2. 已提交的 20 枚 commit（`elden-port`；**历史快照**，后续在 §6 整理为 25 枚 @ `232ef1ad5`，以 §6 为准）

| # | commit | 内容 |
|---:|---|---|
| 1 | `f44139619` | arm64: dts: qcom: sm8750: add the CX and MX power domains of GCC |
| 2 | `1c826945b` | arm64: dts: qcom: sm8750: mark the ADSP fastrpc context non-secure |
| 3 | `5b416563f` | arm64: dts: qcom: sm8750: give the TNC a primecell id |
| 4 | `4998c82ca` | dt-bindings: arm: qcom: document the Lenovo Legion Y700 Gen4 |
| 5 | `61eb96391` | arm64: dts: qcom: add the Lenovo Legion Y700 Gen4（含 `/chosen/fdt-handoff`） |
| 6 | `9a12b7587` | devices: add elden（`device` + `kernel.config`） |
| 7 | `a43263215` | input: aw86927: AW86937 + RAM waveform load（含 binding） |
| 8 | `edb2d7b4d` | drm/msm: support the Lenovo Legion Y700 Gen4 display（含 display bindings） |
| 9 | `bdbd99cc6` | media: qcom: iris: SM8750 video decode firmware |
| 10 | `710f2de35` | regulator: WL2868C + PTN3222/QMP PCIe/PMIC pwrseq + qca6390 binding（此处在后续 rebase 中曾带 wcn7861 binding 残留，已在 `5c1c390e4` 清理） |
| 11 | `aca1c97eb` | usb: dwc3: two connectors on one controller（含 binding） |
| 12 | `419e1080f` | sound: qcom: q6apm: GPR source port + payload size |
| 13 | `095ba861c` | arm64: dts: qcom: sm8750: static q6apm/q6prm GPR ports |
| 14 | `f2e30a733` | arm64: dts: qcom: sm8750-lenovo-elden: upstream drivers（NVT-ts/irq-gpios、WCN7860 PMU/BT、drop widgets） |
| 15 | `238c43715` | clk/iommu/backlight fixes（clk orphan reparent、SMMU preserve-boot-mappings、AW99706 enable 时序、coresight/media 小修） |
| 16 | `e459c4280` | arm64: dts: ...: drop flash battery limits |
| 17 | `7e1a77a79` | arm64: dts: ...: drop camera nodes（相机未入树，feature=list 记 not working / step-3） |
| 18 | `5c1c390e4` | dt-bindings: describe what the SM8750 tablet uses（mdss 2 power-domains、q6apm 4 iommus、touch pinctrl-1、tnoc primecell；revert qca6390-pmu wcn7861 重复键） |
| 19 | `888f65bfd` | arm64: dts: ...: drop camera pinctrl overrides |
| 20 | `cebc30376` | devices: elden: enable board drives + `dt-schema.known`（2 条继承 SoC finding） |

**未导入（有意跳过，见 §5）**：本地参考核的 camera（gc08a8/s5kjns/gt9764/camss 扩展）、WCN7861 专用 pwrseq/BT/ath12k（改用上游已支持的 WCN7860 路径）、flash-led 电池限流重写、PSCI vendor reset hack、ntsync selftest。触屏改用上游 `nt36536/` 驱动（`novatek,NVT-ts-spi`）。

## 3. 环境/文件状态

- `~/src/denial/linux-perpetua`：branch `elden-port`，20 commits，clean；objdir `/tmp/lp-build-elden`（完整 Image+modules+dtbs 已编好）。
- `~/src/denial/phonewave`：仅 fork + remote，未改（下一阶段 P1）。
- 项目仓 dirty（未 commit）：`archive/20261219-denial-line/denial-pr-prep-20261219.md`、`reports/README.md`、`INDEX.md`、本报告、`out/denial-pr-20261219/`、`dedup-denial-osk.json`（前序遗留）。

## 4. 唯一 Gate 1 FAIL 与处置建议

- `devices/check elden` 的 `identity differs from erhai`：两者 stock-compatible 同为 `qcom,sun/sunp`；erhai 的 `stock-bootargs` 全是 `oplusboot.prjname=…`，
  本机是 `msm_drm.dsi_display0=qcom,mdss_dsi_elden_nt36523_csot_3k_dsc_vid:`，`devices/check` 的 `disjoint()` 只认「同 key 不同值」或双方都有不同 stock-model，故判不 disjoint。
- **行为面已证 disjoint**：`devices/handoff/test` 交叉三向实测 rc=2（§0）；实际 bootloader 树不可能同时带两家的 bootargs。
- 可选处置（需下一会话/用户裁）：
  1. 给本机加 `stock-model = "Lenovo Legion Y700 Gen4"`？——`disjoint` 需 erhai 也写 stock-model 才生效，需拿 erhai stock 树 model（我们无），不推荐擅自改 erhai。
  2. 修 `devices/check` 的 `disjoint()`（把不同 key 的 stock-bootargs 视作不可证明/或按 tool 语义扩展）——改上游 gate，风险中。
  3. 写进 PR 描述请求维护者裁定（我们保留交叉 `handoff/test` rc=2 证据）——低风险，下一会话可先按此准备。

## 5. 下一批 TODO（按顺序）

1. **整理 series（上游格式）**：
   - 拆出 binding-only commits（checkpatch：「DT binding docs should be separate patch」）：`a43263215`、`edb2d7b4d`、`710f2de35`、`238c43715`（以及 `f2e30a733` 中 sound binding 已在 `5c1c390e4`？核对）。
   - 清掉 `710f2de35` 里 wcn7861 遗留（`qca6390-pmu.yaml` 已在 `5c1c390e4` 修掉重复键；确认无残留 binding/代码）。
   - 修 checkpatch 剩余 warning（行长 >100、block comment `*/`）。
   - 为每枚 commit 补 `scripts/checkpatch.pl --no-tree` 复跑，记录 0 error / 0 warning（或逐条解释）。
2. **Gate 1 收口**：补 `devices/handoff/test` 对 erhai（或更多共享 SoC 设备）官方 stock 树的记录（若上游 PR 模板需要）；生成 `devices/check` 完整输出、构建输出、`devices/config` 输出供 PR 描述。
3. **上机 Step 2（设备窗口）**：
   - 产物：从 `/tmp/lp-build-elden` 按 `devices/README` 的 release 布局生成 `devices-N-elden`（`artifacts/Image`、`.dtb`、`.config`、`System.map`、`modules-root/`）+ manifest；
   - 部署模块到现有 Denial root（LUN0 `denial`），打包 `boot_b`（保留 vk212 回滚镜像），写 `boot_b` 上机；取证 `uname -r`、`/sys/firmware/devicetree/base/chosen/linux,fdt-handoff` 为空、ssbd、显示/触屏/USB/音频/触觉/WiFi/蓝牙/挂起/休眠；失败按 record 回滚。
   - 设备当前状态：`ssh root@192.168.7.1` 本轮中段超时（可能挂起/离网），需先 `scripts/device-ctl who` 确认/唤醒。
4. **phonewave devices/elden PR（P1，内核合入后提）**：`device.toml`（tablet/1904×3040/165Hz/panel csot,pp8807hb1-1/触控 novatek,NVT-ts-spi/rtc 事实/alias）、`boot/tail/phone.conf`（`sensors=adsp` 但需诚实评估 #692/#694）、`stock-firmware.conf`（`partition=modem`、`target=qcom/sm8750/lenovo/elden`）、`README`、adsp/wcn 固件 tail；模板 `devices/iceland/` + `devices/erhai/`。
5. **投递**：`upstream-gate check --channel github --kind pr --repo denialwm/linux-perpetua ...` 出 receipt（全局规则 42），PR 描述含功能清单/AI 模型披露/构建与检查输出/stock tree 附件；`record` 写台账；推 fork 分支并开 PR；同轮写 SENT 报备。
6. **denial issue 线**：仅新发现（OOTB 相关）才提；已有 #460/#461/#392 等不重复。

## 6. 第二批（2026-12-19 13:2x–13:4x CST：series 整理 / Step2 产物 / phonewave 草稿 / PR 草稿 + receipt）

> 全部离线主机侧；**未 push、未开 PR、未写设备、未外发**。

- **series 已整理为 25 枚 commit**（`~/src/denial/linux-perpetua` `elden-port`，HEAD `232ef1ad5`，基于 `origin/perpetua/v7.3` `538e1ecdc`，工作区 clean）：
  - 4 处 binding 拆成独立提交（aw86927 / msm 显示 / WL2868C+板级电源 / dwc3 / clk+iommu；共 5 枚 binding commit 在对应 driver 之前）；
  - 去掉 `710f2de35` 的 `qcom,qca6390-pmu.yaml` WCN7861 增改（及 `5c1c390e4` 的对应回退，净零）；`willsemi,wl2868c.yaml` maintainer 由占位 `Elden Mainline Agent` 改为作者；
  - 移除 `panel-novatek-nt36536.c` 的 `force_hz` module_param（`devices/check ... BASE` 因新增 module_param 判 FAIL）；
  - 修 board DTS 行宽（mbhc 阈值、bootargs/stock-bootargs 用 `\` 续行且 cpp 后逐字节同原串、中文注释按 UTF-8 字节 <100）、block comment 结束行、给 `qcom.yaml` / `devices: elden` 提交补 body；
  - 逐 commit `checkpatch.pl --no-tree --no-signoff`：**0 error / 0 warning**（仅 5 条新文件 MAINTAINERS advisory）。
- **构建/检查（`/tmp/lp-build-elden`，`LOCALVERSION=-devices1-elden`）**：
  - `devices/config elden` rc=0；`make Image modules dtbs` **rc=0 / 0 warning**；`Image` **50,153,984 B**；release `7.3.7-devices1-elden`。
  - `devices/check elden /tmp/lp-build-elden origin/perpetua/v7.3`：**42 ok / 1 FAIL / 5 skip**；唯一 FAIL = 已知 `identity differs from erhai`（§4，请求维护者裁定，未改 erhai/gate）。
  - `devices/handoff/test`：elden dtb × fixture **rc=0**（14 memory ranges / 44 reservations）；elden dtb × erhai dtb **rc=2**；erhai dtb × elden fixture **rc=2**。
- **Step2 离线产物**：`out/denial-step2-20261219/releases/devices-1-elden/`（77 MiB，标准布局：`manifest.json {"release":"7.3.7-devices1-elden"}`、`artifacts/{Image,elden.dtb,kernel.config,System.map,Module.symvers,modules.sha256}`、`modules-root/lib/modules/7.3.7-devices1-elden/`）；上机/打包命令、回滚与设备门见 §5.3（设备仍不可达，未写）。
- **phonewave 草稿**（`~/src/denial/phonewave` 仅新增 `devices/elden/`，未改其他设备、未 commit）：
  `device.toml`（tablet/sm8750/dt `qcom/sm8750-lenovo-elden.dtb`/panel `csot,pp8807hb1-1`/1904×3040/refresh 24–165 Hz/touch `novatek,NVT-ts-spi`/haptics AW86937 ×2/rtc `qcom,pmk8350-rtc` settable=false）、
  `boot/tail/phone.conf`（`rtc-offset=on`；诚实注释未启 `sensors=adsp`）、`boot/tail/stock-firmware.conf`（modem / `Pakala.LA.1.0.r1-01129-STD.PROD-1` / `qcom/sm8750/lenovo/elden`）、`stock-firmware.sha256`（adsp/cdsp 4 件 sha256）、`README.md`。
  `image/tests/{phonewave-tail,stock-firmware-lp,phonewave-system-programs}` 全绿（rc=0）。
- **PR 草稿 + receipt 已落盘**（未投递）：
  - 草稿 `out/denial-pr-20261219/pr-linux-perpetua.md`（1942 字符 / 28 行；含 CONTRIBUTING 7 项：设备/stock、构建与 check/handoff 输出、功能清单、是否充电、AI 披露 `DeepSeek V4.1 Flash` 与「全系列未上机」）；
  - `upstream-gate check` **rc=0 / FAIL=0 / WARN=4 / SKIP=0**（WARN：U1 落点措辞、U4 另起线、U7 长度超软线 1200、U10 GitHub 无 SoB；U20 文件级查重 12 处重叠已给 `new:` 决策）；receipt = `out/denial-pr-20261219/upstream-gate-receipt-linux-perpetua.json`（TTL 4h）；
  - 证据副本同目录：`devices-config.log` / `build.log` / `devices-check.log` / `handoff-*.log` / `checkpatch-commits.txt` / `dedup-evidence.json` / `channel-evidence.json` / `flood-evidence.json` / `files-changed.txt` / `series.patch`。
- **未做（下一会话/设备窗口）**：Step2 上机（设备 SSH 仍不可达；不自行写盘）；identity FAIL 的维护者裁定；推 fork 分支、开 PR、`upstream-gate record`、写 SENT 报备；phonewave PR（待内核合入）。

## 7. 第三批（2026-12-19 14:0x CST：设备在 fastboot；Step2 boot.img 已备好；kexec 挂死离线归因）

- **设备现态**：用户物理重启后进入 fastboot（`HA2EXB0E fastboot`，devnum 29，`18d1:d00d`）。首条 `getvar all` 成功（battery-soc-ok、unlocked:yes）；
  随后 fastboot bulk 通道无响应（`fastboot getvar`/`reboot` 均超时；strace 显示 `USBDEVFS_SUBMITURB` 后 `REAPURB` 无回）。
  期间发现宿主机 Wine `winedevice.exe` 曾持有 `/dev/bus/usb/001/029`（已 KILL 释放，游戏进程存活；`usbreset` 端口复位无效）。
  → **需用户再物理重启到 BL**（长按电源 10s 关机 → 音量下+电源进 fastboot）。
- **Step2 boot.img 已构建/签名（该时点未刷；15:2x 已刷官方件/调试件，结果与现态见 §8）**：
  - `out/denial-step2-20261219/boot-elden-step2-v7.3.7-devices1-elden.img`（83,107,840 B，v2 header）；
  - `out/denial-step2-20261219/boot_b-elden-step2-signed.img`（100,663,296 B，AVB 同钥 `1e54e86e…`，sha **`d59774ef2710eaa275cee0df60205f243360da07862cb0fb81235f38a4c6e33a`**）；
  - 载荷实测：kernel `Image.gz` sha `b0b03369…`（18,335,440 B）、ramdisk `out/ramdisk-vk181-working.cpio.gz` sha `3282ae6c…`（64,595,425 B）、dtb sha `f8f880b2…`（166,481 B）；
    cmdline 与 vk212 manifest 逐字相同（含 `elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M`）。
  - **回滚基线**：`bootslot-b/boot_b.img` = `out/denial-rootfs/readback-lun4/boot_b.img`，sha **`d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`**（§7 时点未动；后续被 `flash-b.sh` 覆盖，回滚件已另存 `out/denial-step2-20261219/boot_b-rollback-vk212.img`（sha 同），见 §8）。
- **kexec 挂死离线归因线索（待上机验证）**：
  - arm64 `kexec_file_load` 的 `--dtb` 是空操作：内核 `load_other_segments()` 用 `of_kexec_alloc_and_setup_fdt()` 从**活内核的 DT** 重建 DTB 并接管 cmdline/initrd
    （`arch/arm64/kernel/machine_kexec_file.c`）；本次活内核 DT 无 `/chosen/fdt-handoff` 且 root compatible `lenovo,elden`，
    `fdt_handoff_match()` 判 NOTFOUND → `fdt_handoff_own_tree()` 判 NOTFOUND → 退回 stock 树启动（handoff 不触发，非 `while(true)` 路径）。
  - 旧坑复现：kexec 目标继承 dwc3/显示活态（`mask=1` 跳 `device_shutdown`）⇒ 无 UDC/无显示/无网络；目标首次枚举 UFS 盘根曾实测 ~130 s（>180 s 等待窗口），
    且目标 cmdline `panic=15` 只在 panic 时回；无回滚证据。→ 结论：**kexec 臂不作为 Step2 通道**，改用 v2 boot.img 写 `boot_b`。
- **下一步**：等 fastboot 通道恢复（用户物理重进 BL）→ 确认 `boot_b` 现值与回滚 sha 一致 → `fastboot flash boot_b out/denial-step2-20261219/boot_b-elden-step2-signed.img`
  → 读回校验 sha → 重启等 SSH 上线 → 做 Step2 取证（uname -r=`7.3.7-devices1-elden`、模块/驱动/显示触屏 USB 音频触觉 WiFi BT、`systemctl --failed`；失败用回滚镜像恢复）。

## 8. 第四批（2026-12-19 14:0x–15:5x CST：Step2 首次上机失败 + 调试内核 + 子代理归因 + 交接插件报告）

> 现态一句话：**设备仍停在调试内核（仅背光、无 USB/SSH），`boot_b` = debug 签名件（sha `eafb1595…`），待用户物理长按电源进 BL 后可用回滚件 `out/denial-step2-20261219/boot_b-rollback-vk212.img`（sha `d7265948…`）刷回 vk212**。

### 8.1 写盘与起机结果（全部有日志）

- **回滚备份**：`out/denial-step2-20261219/boot_b-rollback-vk212.img`（= `out/denial-rootfs/readback-lun4/boot_b.img`，sha `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`）。
  `flash-b.sh` 会重签并覆盖 `bootslot-b/boot_b.img`，故不许再把它当唯一回滚件。
- **官方 Step2 件（15:25:30 写入）**：未签名 `boot-elden-step2-v7.3.7-devices1-elden.img` 83,107,840 B → `flash-b.sh` 重签后写 `boot_b`，读回 sha = **`e17853d04f353dc9364f76e44473e54bcfbb6330e16d289ee37d2f52383985c5`**（`flash-b.log`）。
  重启后 **15:25:34–15:31:30 共 6 分钟宿主机无任何 USB 枚举**（vk212 对照 14 s），设备**仅背光**、SSH 180s 不回；`flash-b` 的 `mark-successful b` 失败（设备缺 `/usr/local/sbin/partlun.py`，`slot-attr.py` 本身坏）。
- **回滚**：用户物理进 BL 后 `fastboot flash boot_b boot_b-rollback-vk212.img`（rc=0，Writing OKAY）→ `fastboot reboot` → 10 s 内 SSH 回 `7.4.0-rc6-…g0c176e8fd5eb`（vk212）。
- **调试内核（15:33 构建、随后写入）**：
  - 在 `/tmp/lp-build-elden/.config` 打开 `CONFIG_PSTORE_BLK=y`（`PSTORE_BLK_KMSG_SIZE=256`、`PMSG=1024`、`CONSOLE=2048`、`BLKDEV="/dev/disk/by-partlabel/pstoreblk"`——该 BLKDEV 写法后被子代理证明内建路径解析不出，应为 `PARTLABEL=pstoreblk`）；官方配置另存 `.config.step2-official`（sha `4df374f3…` = release 里 `kernel.config`）。
  - `Image` 50,158,080 B（仍 `7.3.7-devices1-elden`）→ `out/denial-step2-20261219/Image-debug-pstore.gz`（18,347,047 B）。
  - `out/denial-step2-20261219/boot-elden-step2-debug-earlygadget.img`：cmdline 合入 `elden_early_gadget=1 pstore_blk.blkdev=/dev/sda18 pstore_blk.best_effort=Y`；`flash-b.sh` 签后写 `boot_b`，读回 sha = **`eafb15954fb3d3bad9f7dd8a28dfb991ebef986f9014d0c1d858d208c6da587d`**（`flash-b-debug.log`）。
  - 重启结果：**依然仅背光、无 USB 枚举、SSH 不回**（说明连 RAM 阶段 `elden_early_gadget` 都没跑到，或 UDC/dwc3 未就绪）。

### 8.2 子代理只读归因（`out/denial-step2-20261219/rootcause-analysis.md`，已由父会话复核并追加 §E 校正）

- **宿主机 OOM（用户记得的「占内存过大被杀」）**：全天 `journalctl -k` 0 条内核 OOM；`15:17:53 systemd-oomd` 杀了 Steam/Proton scope（17.3 G / 16 进程），比 15:25:30 刷机早 8 分钟 ⇒ **与本事故无关**。
- **Wine 占 USB 已否证**：`kill -KILL winedevice` 释放 `/dev/bus/usb/001/029` + `usbreset 18d1:d00d ok` 后 `fastboot getvar` 仍 rc=124；卡的是设备侧 ABL fastboot bulk（14:03–14:08 的另一件事）。
- **配置/DTS 差异**（新刷机版 `.config.step2-official` vs vk212 `out/kernel-r102/obj/.config`）：
  `ARM64_FDT_HANDOFF=y` / `BUILTIN_DTB_NAME` / `CMDLINE=""`；`PSTORE_BLK` **未设置**（vk212 `=m`）、`PANIC_TIMEOUT=0`（vk212 10）、`PANIC_ON_OOPS` 未设（vk212 =y）；
  新树 `arm-smmu/dwc3-qcom/ucsi` 大改；DTS 新增 `/chosen/bootargs`+`fdt-handoff`，`&mdss` 去 `iommus` delete-property、改为 `MDSS_GDSC + MDSS_INT2_GDSC` 两个 power-domain；触屏换 `novatek,NVT-ts-spi` 等。
- **pstore/blk 三个硬事实（源码 `fs/pstore/blk.c` + `block/early-lookup.c`）**：
  1) `=y` 时 `best_effort` 默认 false，cmdline 无 `pstore_blk.best_effort=Y` 就什么都不 attach；
  2) 内建路径 `early_lookup_bdev` 解析不出 `/dev/disk/by-partlabel/pstoreblk`，必须 `PARTLABEL=pstoreblk`（或 `/dev/sda18`）；
  3) `late_initcall` 只跑一次、与 UFS 异步扫描有竞态。vk212 之所以好用是因为 `=m` + `pstore-catch.sh` 等 120 s 再 modprobe。
- **父会话校正（报告 §E）**：报告 §B4「fdt-handoff 把 boot.img cmdline 整条换掉」在 elden-b 槽**不成立**——
  在机 live FDT（`out/n5-gmu-20261205/live-fdt-20261205.dts:7-8`）root `compatible = "lenovo,elden", "qcom,sm8750"`，
  PITFALLS #600/#601：ABL 传的是 boot.img 里我们的 DTB（`dtbo_b` 全 0，overlay 不生效）再追加 cmdline；
  `fdt_handoff_match()` 必先 NOTFOUND → `fdt_handoff_own_tree()` 返回 stock 副本（bootargs 保留，`devices/handoff/test` 实测 ready 且回显 stock bootargs）。
  ⇒ 后续排查优先序改为：① `fdt_handoff_own_tree` + `setup_fdt_handoff()`（fixmap clear/remap + 2MiB 静态输出）真机首跑；
  ② 新树独有 arm-smmu / mdss-GDSC+iommus / dwc3-ucsi 早期 probe；③ 其它 built-in probe。
- **另记欠账**：设备 `/usr/local/sbin/slot-attr.py` 因缺 `partlun.py` 无法运行 ⇒ `mark-successful b` 从未生效（独立问题，待补 `partlun.py` 或修脚本）。

### 8.3 交接插件负向干扰报告（已交 plugin 侧）

- 报告：`/home/xuqianhui/pi-plugins/.pi/plans/handoff-interference-20261219/REPORT.md`；已通过 `mailbox-send` 投递给 pi-plugins 审计会话（pid 2349598 / session `d2a1f029`）。
- 要点：人工门对话被交接打断（05:57:46 请物理恢复→05:58:05 换会话→05:59:40 用户答复落到新会话）；过期 `state/auto/next/bfe91ed6.json`（K0/K1）被自动重复注入且与 brief/taskboard 矛盾；
  acceptance 假阴性（正文已有验收仍报缺）；手写 brief 路径 `human` 不进 closing/审计；脏工作区跨批次重复噪声；pointer 文案「先规划、规划完再读唯一记录」矛盾。

### 8.4 下批（需用户一次物理动作）

1. 用户：长按电源 10 s 关机 → 音量下+电源进 BL。
2. 主机：`fastboot flash boot_b out/denial-step2-20261219/boot_b-rollback-vk212.img` → `fastboot reboot` → 回 vk212 SSH。
3. 回 vk212 后先查 `/var/log/pstore/` + `/sys/fs/pstore/`：debug 内核若在 `late_initcall` 前没挂，则无记录；若挂了但 console 抓到部分日志可读出最后位置。
4. 离线准备下一版诊断内核：修 `PSTORE_BLK_BLKDEV="PARTLABEL=pstoreblk"`（或走 `=m`+`pstore-catch` 路径），
   再考虑 `ARM64_FDT_HANDOFF=n` 对照构建（隔离 own_tree/setup_fdt_handoff）或恢复 vk212 的 cmdline/DTS 关键项做二分；每次上机前先保 `boot_b-rollback-vk212.img`。
5. PR 投递/phonewave PR 仍顺延到 Step2 通过后；当前不得 push/外发。

### 8.5 离线备料（15:4x CST，未上机）：`no-handoff` 对照件

- 目的：隔离「`fdt_handoff_own_tree`+`setup_fdt_handoff()` 换树路径」与「新树驱动/DTS」两类挂点（不需改内核代码/重编）。
- 做法：从官方 DTB 反编译后删掉 `/chosen/fdt-handoff` 节点再 `dtc` 编回（`out/denial-step2-20261219/elden-nohandoff.dtb`，sha `8d88c906…`，166,239 B；其余节点/root compatible 不变），
  配官方 `Image`（`Image-official.gz` sha `b0b03369…`）+ `ramdisk-vk181-working.cpio.gz` + cmdline 同行官方件但加 `elden_early_gadget=1`。
  `devices/handoff/test` 对（官方 dtb × nohandoff dtb）实测 `not this device` rc=2（阴性对照符合预期）。
- 产物：`out/denial-step2-20261219/boot-elden-step2-nohandoff.img`（83,107,840 B）；
  签名件 `out/denial-step2-20261219/boot_b-elden-step2-nohandoff-signed.img`（sha `e5b6732174acd352451f522881d2cc70b55e1d0267910d94878d81c21f04c410`，未刷）。
- 判读：BL 回滚件恢复 vk212 后可先刷此件——
  - 起得来（USB/SSH 上线）⇒ 挂点就在 handoff own_tree/setup_fdt_handoff，回看 `arch/arm64/kernel/setup.c:174-204` + `fdt-handoff.c:730-760`；
  - 仍仅背光无 USB ⇒ 与 handoff 无关，转参 arm-smmu/mdss-GDSC/dwc3-ucsi/built-in probe 二分（下一个对照：`ARM64_FDT_HANDOFF=n` 构建，隔离整个 handoff 代码；再否则回退 7.3.7 base 上逐 commit 二分）。
