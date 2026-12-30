# Y700 / elden：从 vk214 新基线到日常候选的验收派单

**24 张卡：13 张主机、10 张真机、1 张独立复核。** 目标是新构建的候选追平 vk212，保留 v3 和内核 BTI；不是把原 vk214 刷入生产槽。先验收，再由用户另行决定是否常驻。以下次数、超时和容差是本批拟采用的验收标准，不是历史实测值。

## 父会话使用

从仓根运行 [派单助手](../scripts/daily-acceptance.py)；只读文本，不启动子代理、不碰设备、不自动签收。`RUN` 为本批唯一短名，不是 vk 号。

```bash
plan=kernel/build/scripts/daily-acceptance.py
RUN=elden-$(date -u +%Y%m%dT%H%M%SZ)
python3 -B "$plan" check
python3 -B "$plan" list
python3 -B "$plan" ready --run "$RUN"
python3 -B "$plan" prompt H00 --run "$RUN"   # stdout 整段交给一个子代理
```

- 只派 `ready` 给出的卡。`H00` 先行；`H01–H07` 与 `H09` 可并行，按磁盘、内存和构建槽限流，建议最多 2 个内核工作树同时编译。`H08` 汇总板级。`B01 → B02 → Q01` 单线；`D00` 还需 `H09`。所有 D 卡全程串行，即使同时 ready 也只派一个。`R00` 用未参与构建/上机的 reviewer。`D09` 仅作性能收益评估，不阻塞日常资格；**发现真实回退仍须报告，不得隐去**。
- 子代理写 `result.md`，父会话逐项核原始证据、阴性对照、恢复记录及候选身份。**仅父会话**在全部满足后，才运行下段登记该卡；不签收失败、空报告、未上机或待人工观察的必测项。`accepted.tsv` 仅用于本批编排，不是签署、上线授权或替代人工判断。修改已签收的报告会使助手拒绝继续；先由父会话撤销该卡和所有下游签收。换候选、配置、DTB、模块、关键用户态或改标准需开新 RUN，不能混用通过记录。

```bash
A=kernel/build/reports/artifacts/daily-$RUN
ID=H00  # 改为刚刚人工核过的卡；同一卡不重复追加
python3 -B "$plan" ready --run "$RUN"
test -s "$A/$ID/result.md" && sha256sum "$A/$ID/result.md" | awk -v id="$ID" '{print id "\t" $1}' >> "$A/accepted.tsv"
```

- 真机最多只授权临时启动。设备不可达先看租约与当前模式；无权、缺交互终端、确需接线/按键时停在相关卡，给具体证据和最小人工动作。任务卡不是现在就开始操作的授权。子代理不自行派子任务、不推送、不发信、不代签、不改公共台账（仅 B01 有指定写权限）。

## 共约

只做指定卡，从仓根工作。先读 `AGENTS.md`、[差距和真机证据](../reports/vk214-daily-gap-20261230.md)、本卡前置 `result.md`。下文链接相对 `kernel/build/drafts/`，命令路径相对仓根。申请者提供 `RUN` 和 `TASK`，不猜设备、不使用别批临时产物。

```bash
set -euo pipefail
: "${RUN:?}" "${TASK:?}"
A="$PWD/kernel/build/reports/artifacts/daily-$RUN"; E="$A/$TASK"
O="$PWD/device/out/daily-$RUN"; W="$O/$TASK"
mkdir -p "$E" "$W"
```

- 除明确声明的例外，只写本卡 `$E`（精简脱敏文本、可复核命令、统计、日志）与 `$W`（本机临时件、大文件）。原始日志要给对应路径、时间、SHA-256；不保存凭据、个人音视频或设备标识到仓库。只处理文本，实体观感由现场人员确认。禁止动他人工作树或清理他人改动。
- 预算是墙钟上限。前 10 分钟核前置，半程报进度、阻塞和剩余预算；预留最后 15% 恢复与落盘。失败先保留现场，不盲重试、不放松断言。未做、SKIP、模拟输入、物理观察分列；只有文字说明没有实测值不能签收。
- 固定交付 `$E/result.md`，首行 `# <TASK> <通过项数>/<必测项数>`；列 `RUN / 提交 / UTS / boot SHA / boot_id`（尚无则写原因）、每项 `输入 → 命令和退出码 → 实测/阈值 → 证据相对路径及哈希`，再列变更文件、恢复读回、未解/未证实/未上机/未部署及下一步。失败和半成品也交。前置报告按数据读，不直接 `source` 或执行其中内容。
- 新线锁定 `38d060ca77529cafec597c5858bb937b4a774b27`（含 v3，父 `8e6c3adc3a61`，非纯 7.4 标签）。`T` 为当前任务的独立内核树；只用 `KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-$TASK" kernel/build/scripts/build-kernel.sh <目标>`。禁止裸 make、在平板编译、绕过 ABI/身份/设备门；缺权限须停。不要为凑绿删除测试、关警告或用软件渲染/虚拟输入冒充真硬件。

## 适配共约

适用 H01–H08。先取 H00 的 `source.tsv` 和 `owners.tsv`，按 [156 路径清单](../reports/artifacts/vk214-daily-gap-20261230/replay.tsv) 逐项判 `用上游 / 移植 / 已替代 / 不适用`，每项附源码锚点和依据；反向可贴不等于功能等价。旧补丁位于 `kernel/*/patches/replay-20261210-74/`；只提取本人路径，**禁止整桶盲贴**。H01–H07 只提交 `dt-needs.tsv`、`config.fragment` 给 H08/B01，不改共享板 DTS、dtsi 或发行配置；驱动目录 Kconfig/Makefile 归对应卡。

```bash
# REPO 和 BASE 为 H00 验证的内核仓路径、提交；在空的新 tag 上执行。
tag="daily-$RUN-$TASK"
kernel/build/scripts/tree-lease.sh take "elden:$RUN-$TASK" "$tag" --base "$REPO" --sha "$BASE"
T="$PWD/kernel/cache/trees/active/$tag"
test "$(git -C "$T" rev-parse HEAD)" = "$BASE"
cp kernel/build/patches/config-pstore-blk-20261214 "$T/.config"
```

按本卡启用所需符号；重编相关 `.o`/子目录或 dtbs，检查实际生成物、配置和新增诊断，不能把仅 `apply --check` 算编译。交 `$E/{decisions.tsv,dt-needs.tsv,config.fragment,series.tsv,build.log}`；无需求写有理由的空清单。正式补丁从树导出到 `kernel/<主题>/patches/daily-$RUN/<TASK>/`，`series.tsv` 逐行记相对仓根路径、sha256 和顺序，删除旧实现也要列理由。禁止重复包含 v3 或 Signed-off-by 代签。交付后父会话验可重放再释放本卡树，不删 B01 树。

## 真机共约

适用 D00–D09。**需上机**。仅在父会话明确给了该卡的设备窗口、H09 主机执行器、B01 身份单、B02/Q01 合格记录后开始。先读 `device-lease` skill 和实际调度脚本，`dev-lease devices`、`dev-lease run --help`，按指定别名解析 `SER`，不得硬编码。H09 定义 `window.sh` 契约。卡中命令都是该执行器内的步骤，不能在租约外单独运行。

```bash
: "${TARGET:?父会话指定设备别名}" "${TTL:?大于卡预算并覆盖恢复，最多24h}"
export SER="$(dev-lease serial "$TARGET")" RUN TASK A E O W
: "${SER:?}"
dev-lease run "elden:$RUN-$TASK" -s "$SER" --mode critical --ttl "$TTL" -- \
  bash "$O/H09/window.sh" "$TASK"
```

- 同一前台命令内先 `device/scripts/device-ctl who`，核 Linux、active=b、生产 `uname -r`、boot_id、`boot_b` 全分区 SHA、GRUB cfg SHA、供电、空闲、恢复通道。D00 建基线，后续和 D00 比。不符即停，不切槽。仅允许预部署新 UTS 完整模块、临时文件、临时启动和本卡可逆测试；禁止写分区、boot、GPT、固件、ESP、修改 GRUB、全局装包、EDL、kexec、真机 panic 注入、真机故意重叠 DTB。用 `device-ctl`/既有锁入口；新设备侧脚本 POSIX sh，整文件 `device-ctl put` 到 `/tmp` 再 `sh`。检查设备进程用 `ps -eo comm | grep -cx`。
- D00 只用生产核。其余每卡从生产出发，先复核 B01 制品 SHA、新模块目录文件和 vermagic；缺整套或不一致不启。`device-ctl --yes boot-bootloader` 走软路径，`device/scripts/fb-boot.sh --check` 后仅 `device-ctl fb-boot "$IMG"` 临时起候选；`device-ctl wait-ssh 180`。确认新 boot_id、预期 UTS、实载 DT 关键属性、cmdline；启动后至少 60 秒及 180 秒各采一次 dmesg、failed units、设备节点、服务与 deferred probe，不用早期快照断言永久缺失。`D01` 要求的启动健康线适用于每次进入候选。禁止嵌套申请 dev-lease 或手造锁标志。
- 各卡启动前先准备本卡测试脚本及清理处理，父会话复核后放到 `$W/probe.sh`，由执行器调用；测试超时、失败也先留日志并恢复。恢复用户态、音量、亮度、网络、线缆等；普通重启回生产，核新 boot_id、原 UTS、active=b、boot_b/GRUB 哈希不变、失败单元无新增；`device/scripts/fixture-screen-teardown.sh --out "$E"` 读回熄屏。租约结束再查 `dev-lease status -s "$SER"`。恢复失败优先报告最后模式、证据，按 critical 隔离规则处理，不能强解锁或换机。未恢复不得签收。

## 任务卡

### H00 冻结比较对象和路径归属
域：主机 · 预算：30 min · 前置：-

**执行**：核 `kernel/cache/trees/active/pstore-v3-20261230` 的 HEAD、父提交、clean、`git diff --name-only HEAD^ HEAD` 和 v3 补丁反向检查；用 `git rev-parse --path-format=absolute --git-common-dir` 找到可建工作树的主仓。核 `config-pstore-blk-20261214`、两份 initrd（测试 slim 与生产 `ramdisk-vk181-working.cpio.gz`）、交叉工具、可用空间和构建槽。用 [离线门](../scripts/check-elden-daily-image.py) 对 `device/out/boot-elden-vk213.img` 和 `vk214.img` 做正负对照。按下列卡分解 0001–0012 的 156 路径，0013–0016、0017/18 语义、0019、PON/pstore_blk/no-map 另列。跨卡路径只有一名最终写者，未列项由 H05 主持明确归属，不得静默遗漏。

**通过**：前三个内核文件仅 `fs/pstore/ram.c`、`include/linux/initrd.h`、`init/initramfs.c`；vk213 rc=0，原 vk214 rc=1 且 9 项命中；156/156 唯一归属，30 个 review 全列出；生产 ramdisk SHA-256 `3282ae6c0c4dbf2de55ad1be3b04f9a4ec1db9478ce2b8c6b1c5b38cf9b0706e`。vk212 断链不是回滚件；实机基线由 D00 取，不能用 vk213 替代。若拟换 7.4.y，停在此卡另批重算。

**交付**：`source.tsv`（REPO、BASE、父 SHA、输入路径及 SHA、工具版本）、`owners.tsv`、`controls.log`。只读，不分配 vk 号。

### H01 GPU、双 DSI 与时钟
域：适配 · 预算：120 min · 前置：H00

**执行**：负责 0002、0012 的 `drivers/clk`、0013 的 Adreno 部分。逐个处理 `dpu_kms.c`、`dsi_host.c`、`dsi_phy_7nm.c`、`msm_gem.c`、`msm_kms.c`；核 SM8750 3nm PHY、像素分频、双路命令主从、DSC 行宽与 DISPCC，保留已合入逻辑。检查 `a8xx_catalog.c` 和 `adreno_is_a830()`，给 H08 GPU/GMU、zap、DSI、背光、DPU IOMMU 需求。编译改过的 DRM/clk `.o` 和面板对象。

**通过**：5/5 冲突有取舍、GPU ID 两处一致 `0x44050001`，不回装旧 5000 workaround；主从时钟与 DMA 完成路径给出代码锚点，无新增编译错误/告警。显示效果交 D02。

**交付**：另附 `display.tsv`（每个旧症状→对应函数→真机日志匹配式），注明已存在与待测部分。

### H02 触屏和双马达
域：适配 · 预算：60 min · 前置：H00

**执行**：0005/0006，区分 NT36536 panel 与 SPI 输入。核固件加载、reset/IRQ、休眠恢复、AW86937 芯片识别和 RAM 波形；与 [0019 DT 改动](../../dts/patches/local/dts-audit-20261222/) 对齐。编 `drivers/input/touchscreen/novatek-nvt36xxx-spi.o` 和 `drivers/input/misc/aw86927.o`。

**通过**：两个驱动均内建，`TOUCHSCREEN_NOVATEK_NVT36XXX_SPI=y`、`INPUT_AW86927=y`；列触屏及两路马达的匹配、固件名与预期 input 接口；不以 fallback 字符串证明马达能振。

**交付**：另附 `input.tsv`，供 D02/D03 区分实体设备、虚拟输入和两路马达。

### H03 音频 Q6APM 与功放
域：适配 · 预算：90 min · 前置：H00

**执行**：0007，保留上游 AW88461；核 `audioreach.c`、`q6apm.c`、`q6apm-dai.c` 和 codec 四处差异。追踪 APM 客户端源端口从 GPR 注册到回包；核对服务 3 与常量 1 的差异，防止错改目标域或写死所有板为 3。核对双功放、WCD9395、麦克风、拓扑文件与 DAI 名。编译 QDSP6、SC8280XP 和 AW88461 相关对象。

**通过**：4/4 差异有判据，给出 elden 与默认路径对照、注册/注销时序及配置，驱动/绑定不重复注册；无声卡的唯一原因仍须 D03 实测。

**交付**：另附 `audio.tsv`（端口、路由、固件、期望 ALSA/PipeWire 名和负例）。

### H04 无线供电、Wi-Fi 和蓝牙
域：适配 · 预算：120 min · 前置：H00

**执行**：0008/0009 及 0011 的 PCIe、PCI pwrctrl、WCN 绑定和 PCIe PHY。核 WCN7861-PMU、PDC 时序、TME-L、MHI、MSI、ath12k `wifi7`、QCA BT 下载和休眠。处理无线 6+1 处 review，按目录编受影响对象，给 H08 PMU、PCIe、蓝牙兼容串/固件需求；不要把 Wi-Fi 8 注册失败直接判为本机 WLAN 故障。

**通过**：7/7 有决策，PMU 有真实驱动匹配，BT fallback 有代码依据，重试/超时有界，列明用户态 rescue 依赖；不删除必要固件初始化。

**交付**：另附 `radio.tsv`（供电→枚举→固件→关联各层的判据与错误串）。

### H05 USB、电池、平台与恢复路径
域：适配 · 预算：120 min · 前置：H00

**执行**：负责 0010、0011/0012 未划给 H01/H04/H06 的文件和 0013 LED 修正。核双口 DWC3/UCSI/roles、PTN3222、battmgr SM8750 电流极性与功率语义、温控、SMMU SMR 位宽、PSCI 移到 `drivers/firmware/arm/psci/` 后的 bootloader reason。给 H08 端口、电池和 reboot-mode 需求；以现树为准，禁止把实验性 mux 方案直接并入。编译改动对象。

**通过**：H00 分配项无遗漏；能定位电池反向处理和 bootloader 重启路径；SMR、NTC 保护与两端口角色行为有保留或等价证据；不得以关 IOMMU、关温控、永久禁用一端口绕过。

**交付**：另附 `platform.tsv` 和 D05 接线矩阵，标明切换时 SSH 丢失的独立恢复手段。

### H06 相机、供电与 Iris
域：适配 · 预算：120 min · 前置：H00

**执行**：0003/0004、0011 的 WL2868C、0012 的 media、0015/0016。保留上游 regulator，逐项处理 CAMSS 8 处及 WL2868C 两处 review，核 `client_info` 签名与内部调用；检查 Iris 帧序和格式变更。给 H08 [板级供电和 Iris 固件要求](../../dts/reports/dts-hardware-audit-20261222.md#L63-L77)。编 CAMSS、三个 I²C 驱动、WL2868C 及 Iris 对象。

**通过**：10/10 有依据；CAMSS、`gc08a8`、`s5kjns`、`gt9764` 及 Iris 可生成目标，保留电源异常返回；给出前后摄 media 链路预期。不将模块加载写成出帧。

**交付**：另附 `media.tsv`（模块→DT→实体名→硬解固件）。

### H07 取证与启动保护
域：适配 · 预算：60 min · 前置：H00

**执行**：核 [v3 原补丁](../../general/drafts/pstore-ram-initrd-overlap-v3-20261230/0001-local-hardening-v3.patch) 已在基线；审 [PON](../patches/local/pon-reason-export-20261214/) 与 [pstore_blk](../patches/local/pstore-blk-panic-write-20261214/) 相对生产的行为，特别是 panic 上下文能否安全写；不能因可贴就承诺 panic 落盘。编相关对象。给 H08 ramoops 默认禁用、ADSP no-map 要求，给 B01 无 guard 对照构建指令。

**通过**：v3 仅一份、无 v2 混入，PON/blk 保留或差异有明确处置；`PSTORE_RAM=y`、`PSTORE_BLK=m`、`KEXEC_FILE=y`、`CRASH_DUMP=y`；有风险的功能差异交父会话，不擅自豁免。

**交付**：另附 `forensics.tsv`（正常引导、冲突拒绝、非冲突注册、kdump 四种期望）。

### H08 板级 DTS 合并与配置归一
域：适配 · 预算：100 min · 前置：H01,H02,H03,H04,H05,H06,H07

**执行**：唯一板级写者。聚合 H01–H07 的 series 和需求清单，应用到独立树，核冲突；负责 0001、0014、0017/18 语义和 0019/0019.1 板级变更。保留上游已有节点，禁止复制旧 SoC GPU 块。合并 config fragments，检查同键冲突及生效值；同树 `dtbs`，用 `fdtget`/`dtc` 回读编译结果，跟旧生产 DT 做属性级对照。只导出本卡独有增量。

**vk215 复核**：板级禁用 [APSS watchdog](../reports/vk215-apss-wdt-boot-20261230.md)；复核 [CPU 的 OPP/ICC 与 SCMI](../reports/vk215-cpufreq-regression-20261230.md)，不得以“上游新增”代替兼容性判断。与 H04 落定[本机 BT 地址来源](../reports/vk215-bt-regression-20261230.md)，共享 DTS、补丁及报告不写个人地址。

**通过**：`lenovo,elden`、A830 5001 + GMU enabled、`qcom/sm8750/gen80000_zap.mbn`、双 DSI/触控、两功放/两马达、q6apm、WCN、双 USB、相机和 WL2868C 五路供电、Iris 板级固件均可逐项定位；ADSP 12 MiB `no-map` 无 `reusable`；`ramoops@c2000000` 4 MiB `disabled`，record/console/pmsg=1/2/1 MiB；无重复节点或新增未解释的 dtc 诊断。旧 DT 差异与配置冲突全部有结论。

**交付**：`dt-readback.tsv`、`merged.config`、`integration.tsv`（含 H01–H08 全部补丁顺序、哈希、预期内核 tree hash，引用 BASE 一次），B01 可从空树复建。

### H09 准备单设备窗口执行器和离线故障演练
域：主机 · 预算：100 min · 前置：H00

**执行**：只写 `$W/window.sh`、测试桩及真机探针接口说明，不接真机。接口 `window.sh Dxx`，只允许 D00–D09；从 `B01/identity.tsv` 按白名单读纯数据、核制品哈希和 Q01/B02 签收，外层唯一 dev-lease 由 D 卡持有。实现本清单“真机共约”的前检、临时启动、60/180 秒采样、调用每卡 `$O/$TASK/probe.sh`、失败保留退出码和 trap 恢复；D00 不起候选，D01 支持三轮独立启动，D09 支持 A/B；每轮暴露 `PHASE=baseline|candidate`、`ROUND`、`E`、`W`、`IMG`、`UTS`、`TAB` 给探针，按轮隔离日志。不得照抄旧 pstore 实验脚本的槽位、序列号或成功判断。

**通过**：桩跑正常 D00、三轮 D01、A/B；active=a、错 SHA、模块不齐均在启动前拒绝；候选错 UTS/boot_id、SSH 超时、探针失败、恢复哈希变更、熄屏失败分别非零，不能吞错；对不明模式不盲重启。用桩记录实际 argv，0 次真实设备调用，0 条刷写/切槽操作；`bash -n` 通过。父会话审代码后方可用于 D 卡。

**交付**：`interface.md`、`mock.tsv`、`window.sh` 文本副本及其 SHA，写明恢复路径、D 卡如何填充探针、掉线超时与 critical 异常处理。可复用脚本另提父会话收编，不改共享入口。

### B01 从空树构建候选与同基线对照
域：主机 · 预算：180 min · 前置：H08

**执行**：唯一集成人。按 H00 的 BASE 在独立租约树 `T` 重放 H08 的有序清单并核 tree hash，复制 `merged.config`，用 `device/scripts/vk-alloc.sh alloc "daily-$RUN" 'elden daily candidate'` 一次分配新号 `VK`，不预占固定号码。给候选单独 UTS，不得覆盖生产或旧候选模块目录；从 clean 提交构建。下方 `RD` 为 H00 核准的生产 ramdisk，`CMDLINE` 为 vk213/214 成品解包核对过的完整命令行，必须含 `elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M`，不含试验开关。禁止覆盖 `boot-elden.img`。

```bash
B="$T/arch/arm64/boot"; DT="$B/dts/qcom/sm8750-lenovo-elden.dtb"
IMG="$PWD/device/out/boot-elden-$VK.img"; test ! -e "$IMG" && test ! -L "$IMG" || exit 2
KDIR="$T" BUILD_SLOT_OWNER="elden:$RUN-B01" kernel/build/scripts/build-kernel.sh Image.gz dtbs modules
KDIR="$T" kernel/build/scripts/assert-kernel-sane.sh "$B/Image.gz"
UTS=$(<"$T/include/config/kernel.release"); test -n "$UTS"
KDIR="$T" kernel/build/scripts/deploy-modules.sh --from "$T" --uts "$UTS" --stage "$W/stage"
BUNDLE="$W/stage/modules-$UTS.tar.gz"
args=(--header_version 2 --pagesize 4096 --kernel "$B/Image.gz" --dtb "$DT" --ramdisk "$RD" --cmdline "$CMDLINE" -o "$IMG")
python3 -B device/scripts/mkbootimg.py "${args[@]}"
KDIR="$T" RAMDISK_FILE="$RD" CMDLINE="$CMDLINE" MKBOOTIMG_ARGS="${args[*]}" kernel/build/scripts/build-manifest.sh "$VK" "$IMG"
python3 device/scripts/odirect-sha.py --tsv --require-odirect "$IMG" "$B/Image" "$B/Image.gz" "$DT" "$RD" "$BUNDLE" > "$E/assets.tsv"
python3 kernel/build/scripts/vk-identity.py --update
```

另建隔离树，仅撤 H07 核实的 v3（三文件），保留相同有效配置和其他补丁，用构建入口编 `Image` 作 `NEG`，仅 QEMU，禁止部署。配置、补丁与构建身份不能只存在于易失树。

**通过**：两个构建成功，无未解释的新增诊断；提交、UTS、配置摘要、Image/DTB、模块数量及 tar、boot、ramdisk、cmdline、manifest 同源可复验，NEG 除 v3 和构建身份外无差异。身份门 `--check`/`--gate` 分开保存历史与新增项；新件不可核、重复 UTS、dirty 或打包错配交父会话处理，禁写豁免。不得改动旧版本记录。

**交付**：`identity.tsv` 每行 `键<TAB>值`，含 `VK BASE HEAD TREE UTS IMG IMAGE DT RD SLIM BUNDLE NEG CMDLINE MODULE_COUNT`，各路径为相对仓根路径，文件各加 `_SHA256`；另交 `assets.tsv`、构建和门禁日志、最终 `.config` 及 `series.tsv`。只写新 manifest 和脚本管理的版本账。

### B02 成品反解和负例门
域：主机 · 预算：35 min · 前置：B01

**执行**：不从树内产物推断成品。读取 `identity.tsv`，先 O_DIRECT 核 SHA。`IMAGE` 是未压缩 Image，`DT` 是本次编译 DTB。检查入包文件和内嵌配置，不改 B01 原件。

```bash
python3 -B device/scripts/mkbootimg.py --unpack "$IMG" --unpack-dir "$W/unpacked"
gzip -dc "$W/unpacked/kernel" | cmp - "$IMAGE"
cmp "$W/unpacked/dtb" "$DT"; cmp "$W/unpacked/ramdisk" "$RD"
python3 -B kernel/build/scripts/check-elden-daily-image.py "$IMG"
kernel/build/scripts/check-abi-config.sh "$A/B01/.config"
tar -tzf "$BUNDLE" > "$E/modules.txt"
```

**通过**：成品 0 项，原 vk214 仍 9 项；在临时副本分别改 A830 ID、去 zap、禁用触屏，三次必须命中各自检查，不依赖只数失败数。另用 vk215 原件作 APSS watchdog 负例，须命中该项；禁止启动负例。用 `IKCFG_ST` 解压核对成品配置：`ARM64_BTI_KERNEL`、Rust Binder、PSTORE/CRASH_DUMP 及 H08 必需项；核 `cmdline` 全文、DT 属性和全部 `.ko` 的模块名、UTS/vermagic、必要依赖、相机/解码/FastRPC 等必需模块。模块数以新配置为准，不用 1519/1520 判绿。

**交付**：`image-check.log`、`negative.tsv`、`modules.txt`、`config-diff.tsv` 和反解件属性对照表。若检查器误判，给最小反例，禁止修改脚本放行本批。

### Q01 QEMU 引导、pstore v3 与 kdump 对照
域：主机 · 预算：55 min · 前置：B02

**执行**：取 B01 已核 SHA 的 `IMAGE`、`NEG`、`SLIM`；每臂用空目录和独立串口日志，不能让旧日志命中。先跑：

```bash
Q=kernel/general/scripts/pstore-ram-initrd-v3/qemu-ab.sh
bash device/scripts/qemu-full-chain-smoke.sh --keep "$IMAGE" "$SLIM"
bash "$Q" guard "$IMAGE" "$SLIM" "$W/root"
bash "$Q" guard "$IMAGE" "$SLIM" "$W/reserved" 0x4ff00000 reserved
bash "$Q" nonoverlap "$IMAGE" "$SLIM" "$W/separate" 0x4fc00000 reserved
EXTRA_CMDLINE=retain_initrd bash "$Q" guard "$IMAGE" "$SLIM" "$W/retain"
bash "$Q" expect-fail "$NEG" "$SLIM" "$W/negative"
IMAGE="$IMAGE" SRC_INITRD="$SLIM" CRASH_ARG=crashkernel=640M CRASH_SIZE_BYTES=671088640 OUT="$W/kdump" bash kernel/power/scripts/qemu-kdump-crashkernel.sh
```

补 [边界页与 bootconfig 尾部](../../general/reports/artifacts/pstore-initrd-v3-qemu-20261230/summary.md) 两臂：以 `0x50000000 + 实际字节数` 动态计算末端。分别让 ramoops 起点在 byte-end 后同页、仅与对齐后的合法 bootconfig 尾部相交；前者保证有页内余量，后者启用 `EXTRA_CMDLINE=bootconfig` 并验证解析成功。无 guard 阴性只在虚机跑，普通启动不得注入冲突。

**通过**：全链 4/4 且 UTS 匹配；5 个 guard 臂均拒绝、未注册、进 `/init`；非重叠仅正常注册；以上无 panic/Oops/解包失败。NEG 有可归因的解包失败，任意超时或其他 panic 不算；kdump 正例 671088640 字节且 iomem 有保留，负例 0/无。列明显示、功耗、外设均需上机。

**交付**：`matrix.tsv`，每臂输入 SHA、地址、cmdline、判据计数及串口日志；缺一不放真机。

### D00 生产基线与恢复预演
域：真机 · 预算：45 min · 前置：H09,Q01

**执行**：先审 H09 的 `interface.md`，本卡只在生产 vk212 上运行，不进 bootloader、不部署模块。记录启动身份、`/proc/cmdline`、`/proc/sys/kernel/random/boot_id`、`/dev/disk/by-partlabel/boot_b` 与 `/boot/grub/grub.cfg` SHA、slot、根挂载、内核日志、失败单元、firmware/Mesa/Phosh 版本、SOC/温度、模块和可用空间。用以下 quick、[变频与蓝牙只读检查](../scripts/check-elden-daily-runtime.sh)及 D02–D08 的只读清点建立同机对照；需物理附件的对照在对应卡候选启动前补做。

```bash
export ATSPI_PROBE="$PWD/phosh/ux/scripts/atspi-probe.sh"
DEVICE_REGRESSION_OUT="$W/quick" bash device/scripts/device-regression.sh --quick --json > "$E/quick.json"
```

**通过**：UTS 末 `g0c176e8fd5eb`，active=b，boot_b SHA 为 `d726594870b5e9cc626294ebab032e02b0e99430830c6901b6f631d866e46b41`，无新增失败单元、确有 Adreno 渲染和音卡；核可靠恢复路径、设备电量及授权窗口。漂移停下重认基线，不擅改判据。记录所有 SKIP，后续不得继承为通过。

**交付**：`baseline.tsv`（含完整 UTS、boot_id、slot、boot_b/grub SHA、用户态/固件版本和恢复条件）、`quick.json`、差异和外设预约清单。

### D01 预部署、三轮独立 RAM 启动与恢复
域：真机 · 预算：75 min · 前置：D00

**执行**：唯一允许预部署的卡。生产核内确认 `UTS` 是新的、非运行及非生产，`TAB` 对准租约设备且空间够。首次运行 `DEPLOY_ANY_UTS=1 kernel/build/scripts/deploy-modules.sh --bundle "$BUNDLE" --uts "$UTS" --target "$TAB" --lock`。独立核对远端全目录与 B02 的 `.ko` 集合和逐文件哈希、`modules.dep` 与 vermagic；失败不启。三轮均从生产经槽闸起同一镜像，分别回生产。每轮按 D00 跑 quick；D00 及每轮候选在 180 秒采样时，按真机共约运行[变频与蓝牙只读检查](../scripts/check-elden-daily-runtime.sh)，保存输出及退出码。第 3 轮另跑 `--ui --json`，按轮换输出目录。

**通过**：3/3 候选不同 boot_id、每轮 180 秒内到 SSH、`Run /init`、无解包错、无新增 panic/Oops/WARNING、clk/DSI/vblank/SMMU fault、固件崩溃或模块拒载；候选 `systemctl --failed` 为空，`phoc/phosh/phosh-osk-stevia` 各 1、render、ALSA、FastRPC 就绪。两簇均为 SCMI（0–5、6–7），无新增 OPP/变频注册失败，BlueZ 有上电控制器，三轮只读检查均 rc=0；不能用 UART 完成行或 hci0 目录代替。quick 无 FAIL，`session/failed-units/screenshot/a11y/audio` 不跳过，UI 行激活通过，其他 SKIP 逐条给原因和替代证据；3/3 恢复读回。失败即止，不拿补跑冲抵。这是 ABL 临时启动，不宣称断电冷启或 GRUB 已验。

**交付**：`deploy.tsv`、`rounds.tsv`、3 组 pre/candidate/post、各自 JSON、故障词计数及原句。后续卡沿用该模块目录且每次重验。

### D02 GPU、内屏、触控和桌面
域：真机 · 预算：60 min · 前置：D01

**执行**：图形会话下 `eglinfo -B`、`vulkaninfo --summary` 加实际 EGL/Vulkan 各一个渲染负载，核渲染进程使用的设备；`wlr-randr` 记录面板模式、亮度低中高三档。参考 [DPMS 脚本](../../display/scripts/g1-22-dpms-test.sh) 用实际 DSI connector 做 20 次 Off→On，记录每次 DPMS 与背光读回。`/proc/bus/input/devices` 找 SPI 物理 event，`evtest` 配合实体触摸四角、中心、双指、滑动，开键盘输入再收起。现场观察色带、闪烁、半屏；无观察者单列未证实。

**通过**：EGL/Vulkan 选中 Adreno 830，不是 llvmpipe/lavapipe；两负载各运行 ≥60 秒、0 GPU reset/GMU timeout；20/20 实际灭亮、0 新 PLL/像素时钟/vblank 错误；三档读回和方向一致；五点各 2 次无漏报，2 个真实 slot 同时变化，桌面键盘可用，观感有人或实体夹具核实。虚拟 tap 与截图不能签实体项。

**交付**：`renderer.txt`、`dpms.tsv`、`touch.tsv`、实体观察记录与测试前后 dmesg 差分。

### D03 声学链与触觉
域：真机 · 预算：45 min · 前置：D01

**执行**：`/proc/asound/cards`、`aplay -l`、`arecord -l`、`wpctl status` 核真实卡与默认路由。无人占用、同意短促测试音及录音后，先 `bash kernel/audio/scripts/audio-path-verdict.sh --selftest`，再 `OUT_ROOT="$W/audio" bash kernel/audio/scripts/audio-path-verdict.sh --go`，独立三轮。低音量单独验左右输出；按 H02 的两个物理输入设备分别触发短振，核驱动和实体反馈。恢复静音、路由、音量。

**通过**：3/3 数字侧、麦克风声学侧、静音负例均满足脚本原阈值；左右扬声器均发声、录音非 monitor、无持续 `GPR: Port(1)`/ADSP 崩溃，2/2 马达各两次可区分。不用虚拟 sink 或播放退出码替代。

**交付**：`routes.txt`、`acoustic.tsv`、`haptics.tsv`、恢复读回；只留数值，不入库录音。

### D04 无线、蓝牙与重连
域：真机 · 预算：50 min · 前置：D01

**执行**：预备已授权测试 AP、局域网对端和 BT 外设；不读取或输出口令。按 H04 分层记录 `lspci -nnk`、`iw dev`、`ip route get`、`bluetoothctl show`、固件加载和 rescue 活动。做 3 次断开重连；每次用 Wi-Fi 接口绑定对端测 30 包并实际传输 10 MiB 文件对哈希，禁止经 USB NCM。BT 已授权配对、两次重连并各实际传输或输入，测一次双无线并发。

**通过**：相同 AP 与对端，3/3 关联获址、每轮 ≥29/30 应答、文件全相等，BT 2/2 真实数据可用；无固件 crash、MHI 卡死、反复复位；区分原生与用户态兜底。休眠重连交 D08。

**交付**：`wifi.tsv`、`bt.tsv`、`coexist.log`、恢复原连接证据；MAC/SSID 脱敏。

### D05 充放电、温控、双口 USB 与 DP
域：真机 · 预算：75 min · 前置：D01

**执行**：先在生产核记录两个接口的能力矩阵。独立控制链路连通后才拔数据线；按 [交叉口参考](../../usb/reports/dwc3-v19-hwtest-result-20261229.md#L91-L155) 逐端口、双方向、设备/Host 模式和相互切换，每个生产支持组合做两次；用 NCM 传输或真实 Host 外设验证。支持 DP 的口热插拔外屏两次，核物理出图和拔出后内屏。正常 SOC 下断电源、接合规格充电器，稳定后各采 12×5 秒 `status/current_now/voltage_now/charge_counter`（或 energy）、USB online、电源角色和温度；只读限流与温控策略，遇过温/欠压立即终止。

**通过**：同机能力矩阵无降级，角色读回与实际数据一致，DP 支持口 2/2；无 UCSI 超时、卡角色、意外复位；充放电各至少 10/12 样本方向与净能量趋势相符，温度读数有效、无新增 thermal critical。未接附件、SOC 达充电阈值或无法独立控制时不签该项。

**交付**：`ports.tsv`、`power.tsv`、`thermal.tsv`、拔插时间线和恢复布线读回。

### D06 相机出帧与视频硬解
域：真机 · 预算：60 min · 前置：D01

**执行**：核 WL2868C 供电、Iris 加载的板级固件、`media-ctl -p` 和实际 video 节点，确认相机空闲、使用无隐私测试图。先 `bash kernel/camera/scripts/camera-frame-gate.sh --selftest`，再分别 `bash kernel/camera/scripts/camera-frame-gate.sh --check --host "$TAB" --sensor "$SENSOR" --video "$NODE" --count 1`，`SENSOR=s5kjns`、`gc08a8` 各 3 次独立开关流；保存数值、清除本轮临时帧并恢复 media 图。用同一自制测试片，ffmpeg 显式 `h264_v4l2m2m`、`hevc_v4l2m2m` 各取 24 帧，与同输入软解统一尺寸、像素格式、顺序后比 framemd5。

**通过**：6/6 帧大小、非零率、方差均过，实体对应正确；硬解设备确为 Iris，24/24 × 2 哈希匹配、0 fallback、0 PAS/IOMMU 异常。仅枚举或取错摄像头均不算。

**交付**：`media.txt`、`capture.tsv`、`decode.tsv`、两个编解码器的帧摘要与恢复读回，禁止提交照片。

### D07 传感器、Binder、存储与取证服务
域：真机 · 预算：55 min · 前置：D01

**执行**：核 ADSP heap `nomap non-reusable`、FastRPC、`elden-sensorspd`、`iio-sensor-proxy`，`monitor-sensor` 记录四方位实际旋转两轮、遮挡/放开光感三次；对照真实 Phosh 响应。核 Rust Binder、binderfs、`droidloomd`，在已有环境启动无敏感数据测试应用两次验证 Binder 调用；只读核根 UFS、生产可用的 microSD 测试卡文件校验。查 `/proc/cmdline`、`/sys/kernel/kexec_crash_size`、`/sys/kernel/kexec_crash_loaded`、`/proc/iomem`、pstore 注册与 PON 原因。经软路径回 bootloader 验证一次再由受控普通重启恢复，不切槽。

**通过**：8/8 实体方向正确，光感 3/3 可逆，0 ADSP 重启/服务崩溃；设备侧 Binder 2/2，存储无新增 I/O 错误；`crashkernel=640M`，预留 ≥640 MiB 且 loaded=1，ramoops 默认未注册，pstore_blk 可用，PON 可读；恢复通道有效。禁止声称已验证 panic 写入，禁止用替身覆盖 SSC 实测。

**交付**：`sensors.tsv`、`binder.tsv`、`storage.tsv`、`forensic.txt` 和软重启时间线。

### D08 真挂起与唤醒
域：真机 · 预算：90 min · 前置：D02,D03,D04,D05,D06,D07

**执行**：先约好物理按键或已验证的唤醒夹具；不得假定 RTC 能唤醒。做 5 轮真 s2idle（各 ≥60 秒），每轮核 `suspend_stats` 成功增量、`PM: suspend entry/exit`、同 boot_id，唤醒后检查触控、渲染、音卡、Wi-Fi 重连、BT、旋转和摄像头。不能用亮屏空置、DPMS 或 SSH 失联代替挂起。

**通过**：5/5 短轮均真实进出、无意外唤醒或复位、无 EBUSY、panic、ADSP 崩溃或新增失败单元；唤醒后 180 秒内功能回归。若仅熄屏，挂起未证实。

**交付**：`cycles.tsv`、`wake-checks.json`、前后内核和服务日志摘要。单独列意外唤醒、掉线等失效样本。

### D09 性能收益 A/B（非阻断）
域：真机 · 预算：80 min · 前置：D02,D05

**执行**：同一设备、用户态、温度起点差 ≤3°C、同电源与亮度，两核各预热一次、至少 3 轮同输入 CPU 和 GPU 负载。参考 [bench-run](../../../device/scripts/bench-run.sh) 的只读负载，禁裸盘写、安装新包或调频。记渲染器、温度、频率、每轮耗时或 FPS、可得时帧时间 P95。比较中位数和离散范围。

**通过**：每项两边 ≥3 有效样本，硬件渲染、无热保护触发；相对回退 >10% 须复测并交 R00 裁决；缺样本不下性能结论。此卡不衡量游戏兼容性，也不替代 D08。

**交付**：`perf.tsv`、条件记录、命令和原始摘要；未运行时 R00 写性能未证实。

### R00 独立复核和放行建议
域：复核 · 预算：50 min · 前置：H00,H01,H02,H03,H04,H05,H06,H07,H08,H09,B01,B02,Q01,D00,D01,D02,D03,D04,D05,D06,D07,D08

**执行**：只读核各卡签收摘要、必要证据文件与哈希、候选 UTS/boot SHA/配置/模块一致性、按 boot_id 去重、数字分母和恢复状态；重跑成品静态门，逐项复算 D01/D08，抽查每卡一条阴性或失败对照。检查本批 D09 是否在途或有异常，未做标未证实。逐项区分保留生产能力、恢复 vk214 回归、确有新增收益和仍未证实事项。

**通过**：22 张必需前置全部签收，物理项无缺证、0 未解释失败/回退、0 混版本证据，生产回读一致；否则首行列阻断卡号、缺哪个读数和最小重测动作。只给“可提交常驻评审”或“不建议替换 vk212”，不得把临时启动说成已部署。真正刷写、备份覆盖分区及 GPT 双表、回滚与冷启读回另行批准和派单。

**交付**：`matrix.tsv`（卡号、候选身份、预期、实测、证据、恢复、缺项）和 `result.md`。若发现证据不一致，交父会话撤销受影响签收，不代改原报告。
